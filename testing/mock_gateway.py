#!/usr/bin/env python3
"""Mock of the Relay `serve` gateway (PROTOCOL.md v2) for simulator UI tests.

JSON lines on stdin/stdout. All data is invented. Python 3 stdlib only.

Environment:
  MOCK_DIR   state and control directory (default /tmp/relaymock)

Control files in $MOCK_DIR/control (the UI tests or the CI script create them):
  offline        new connections end at once with an error; running ones are cut
  kick           running connections end (the file is removed by the first one)
  trigger_<n>    emit a live event once: finish_busy, new_input, notice, jarvis_say (a notice with kind jarvis_say: the
                 chief's later result for the Jarvis chat), rueckfrage, rueckfrage_pc (R1 answered at the
                 PC: rueckfrage_resolved), send_request, pc_detach, pc_attach,
                 cloud, desktop_sleep, location, end_session, routine_run,
                 phone_command, phone_command_2, late_reply (an answer in "API Refactoring"; left in the control
                 directory while offline, the next connection emits it), desk_to_tmux ("Skript ohne tmux" now runs in tmux)
  routines_off   the team is not configured: routines, routine_run, routine_set, team_send answer enabled: false
  inbox_off      a gateway without inbox and calendar: inbox_feed, inbox_search, inbox_mail, inbox_mail_suggest and
                 calendar answer "unknown rpc" (inbox_put stays: it is the phone bridge)
  chief          the chief answers the Jarvis field: jarvis_context names it with hand_over, jarvis_reset asks it to
                 hand over (without the file both answer "unknown rpc", as before)
  inbox_empty    inbox_feed and inbox_mail_suggest answer without items, calendar without events, inbox_drafts without drafts
  mail_act_missing  inbox_mail_send, inbox_draft_save and inbox_mail_delete answer "mail actions not found" (a PC without
                 the send program)
  draft_conflict inbox_draft_save answers "conflict: …" (the draft was changed at the PC meanwhile)
Logs: $MOCK_DIR/rpc.jsonl (every request received), $MOCK_DIR/mock.log (text).
"""
import base64, json, os, struct, sys, threading, time, zlib, hashlib, re

DIR = os.environ.get("MOCK_DIR", "/tmp/relaymock")
CTL = os.path.join(DIR, "control")
HERE = os.path.dirname(os.path.abspath(__file__))
os.makedirs(CTL, exist_ok=True)
STATE = os.path.join(DIR, "state.json")
OUT_LOCK = threading.Lock()
ST_LOCK = threading.Lock()
NOW0 = time.time()


def log(msg):
    try:
        with open(os.path.join(DIR, "mock.log"), "a") as f:
            f.write(f"{time.strftime('%H:%M:%S')} [{os.getpid()}] {msg}\n")
    except OSError:
        pass


def out(o):
    line = json.dumps(o, ensure_ascii=False)
    with OUT_LOCK:
        sys.stdout.write(line + "\n")
        sys.stdout.flush()


def fixture(name):
    with open(os.path.join(HERE, "fixtures", name + ".json")) as f:
        return json.load(f)


# ---------------------------------------------------------------- virtual files

def make_png(w=640, h=360):
    rows = b""
    for y in range(h):
        row = bytearray([0])
        for x in range(w):
            stripe = ((x // 40) + (y // 40)) % 2
            r = int(40 + 180 * x / w)
            g = int(60 + 150 * y / h)
            b = 200 if stripe else 120
            row += bytes((r, g, b))
        rows += bytes(row)

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b""))


def make_pdf(text="Relay Testbericht"):
    objs = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        b"<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
        b"<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>",
        None,
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    ]
    stream = f"BT /F1 24 Tf 72 760 Td ({text}) Tj 0 -40 Td /F1 12 Tf (Dies ist eine erfundene PDF-Datei fuer den UI-Test.) Tj ET".encode()
    objs[3] = b"<< /Length %d >>\nstream\n" % len(stream) + stream + b"\nendstream"
    buf = b"%PDF-1.4\n"
    offs = []
    for i, o in enumerate(objs, 1):
        offs.append(len(buf))
        buf += b"%d 0 obj\n" % i + o + b"\nendobj\n"
    x = len(buf)
    buf += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objs) + 1)
    for o in offs:
        buf += b"%010d 00000 n \n" % o
    buf += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (len(objs) + 1, x)
    return buf


W = "/home/dev/workspace/webapp"
README = f"""# Webapp

Kleine **Beispiel-App** fuer den Relay-Test.

## Aufbau

- `src/main.py` startet den Server
- `docs/diagramm.png` zeigt die Architektur
- [ ] Tests ergaenzen
- [x] Lizenz pruefen

| Modul | Zeilen | Status |
|---|---|---|
| main | 120 | ok |
| bench | 64 | in Arbeit |

```python
def main():
    print("hallo")
```
""".encode()
MAIN_PY = b'''import sys

def main(argv):
    """Startet den Server."""
    port = int(argv[1]) if len(argv) > 1 else 8080
    print(f"lausche auf {port}")
    return 0

if __name__ == "__main__":
    sys.exit(main(sys.argv))
'''
FILES = {
    f"{W}/README.md": (README, "text/markdown", "text"),
    f"{W}/src/main.py": (MAIN_PY, "text/x-python", "text"),
    f"{W}/notes.txt": (b"Notizen\nZeile 2\nZeile 3\n", "text/plain", "text"),
    f"{W}/docs/diagramm.png": (make_png(), "image/png", "image"),
    f"{W}/docs/bericht.pdf": (make_pdf(), "application/pdf", "pdf"),
}


def file_obj(path):
    d, mime, kind = FILES[path]
    return {"path": path, "name": os.path.basename(path), "size": len(d), "mime": mime, "mtime": NOW0 - 3600, "kind": kind}


def resolve_path(p):
    p = p.replace("~/", "/home/dev/").replace("~", "/home/dev")
    if p in FILES:
        return p
    q = os.path.join(W, p)
    return q if q in FILES else None


# ---------------------------------------------------------------- data

ACCOUNTS = [
    {"alias": "c1", "tool": "claude", "label": "Claude #1", "home": "~/.claude", "logged_in": True},
    {"alias": "x1", "tool": "codex", "label": "Codex", "home": "~/.codex", "logged_in": True},
]
BASE = "claude:c1:"
K = {
    "busy": BASE + "11111111-aaaa-4000-8000-000000000001",
    "idle": BASE + "22222222-aaaa-4000-8000-000000000002",
    "ask": BASE + "33333333-aaaa-4000-8000-000000000003",
    "asks": "codex:x1:44444444-aaaa-4000-8000-000000000004",
    "exited": BASE + "55555555-aaaa-4000-8000-000000000005",
    "hib": BASE + "66666666-aaaa-4000-8000-000000000006",
    "closed": BASE + "77777777-aaaa-4000-8000-000000000007",
    "bg": BASE + "88888888-aaaa-4000-8000-000000000008",
    "menu": BASE + "99999999-aaaa-4000-8000-000000000009",
    "perm": BASE + "aaaaaaaa-aaaa-4000-8000-00000000000a",
    "panel": BASE + "bbbbbbbb-aaaa-4000-8000-00000000000b",
    "form": BASE + "cccccccc-aaaa-4000-8000-00000000000c",
    "pc": BASE + "dddddddd-aaaa-4000-8000-00000000000d",
    "desk": BASE + "eeeeeeee-aaaa-4000-8000-00000000000e",
}

QUESTION = {
    "question": "Welchen Tarif soll die Abrechnung verwenden?", "header": "Tarif",
    "options": [{"label": "Basis", "description": "guenstigster Tarif"}, {"label": "Plus", "description": "mit Support"},
                {"label": "Pro", "description": "alle Funktionen"}],
    "multi": False, "count": 2,
    "questions": [
        {"question": "Welchen Tarif soll die Abrechnung verwenden?", "header": "Tarif",
         "options": [{"label": "Basis", "description": "guenstigster Tarif"}, {"label": "Plus", "description": "mit Support"},
                     {"label": "Pro", "description": "alle Funktionen"}], "multi": False},
        {"question": "Welche Zusatzoptionen brauchst du?", "header": "Optionen",
         "options": [{"label": "Rechnung per Mail", "description": ""}, {"label": "Sammelrechnung", "description": ""},
                     {"label": "Export als CSV", "description": ""}], "multi": True},
    ],
}


def session_defs():
    n = time.time()
    return {
        K["busy"]: dict(title="Bench-Skript reparieren", cwd=f"{W}", state="busy", alive=True, attachable=True,
                        tmux_session="c1-webapp-3fa1", last_activity=n - 20, last_message="Ich laufe gerade die Benchmarks durch und fasse die Ergebnisse gleich zusammen.",
                        context={"tokens": 120000, "window": 1000000, "pct": 12, "level": "ok", "model": "claude-opus-5-5"}),
        K["idle"]: dict(title="API Refactoring", cwd=f"{W}", state="idle", alive=True, attachable=True, tmux_session="c1-webapp-7b2e", pc_attached=False,
                        last_activity=n - 600, last_message="Fertig. Die API ist umgebaut, alle 42 Tests laufen durch.",
                        context={"tokens": 310000, "window": 1000000, "pct": 31, "level": "large", "model": "claude-opus-5-5"}),
        K["ask"]: dict(title="Abrechnung einrichten", cwd="/home/dev/workspace/billing", state="needs_input", alive=True, attachable=True,
                       tmux_session="c1-billing-90cd", last_activity=n - 120, last_message="Ich brauche zwei Entscheidungen von dir.",
                       question=QUESTION),
        K["asks"]: dict(title="Datenbank migrieren", cwd="/home/dev/workspace/db", state="idle", alive=True, attachable=True,
                        tool="codex", alias="x1", label="Codex", tmux_session="x1-db-1a2b", last_activity=n - 1800,
                        last_message="Die Migration ist vorbereitet. Soll ich sie jetzt auf der Testdatenbank ausfuehren?",
                        asks=True, asks_text="1. Soll ich die Migration jetzt auf der Testdatenbank ausfuehren?"),
        K["exited"]: dict(title="Altes Experiment", cwd="/home/dev/workspace/lab", state="exited", alive=False, attachable=False,
                          tmux_session=None, last_activity=n - 86400 * 2, last_message="Experiment beendet."),
        K["hib"]: dict(title="Logs aufraeumen", cwd="/home/dev/workspace/ops", state="exited", alive=False, attachable=False, tmux_session=None,
                       last_activity=n - 86400, last_message="Ich habe die alten Logs gefunden.", hibernated=True, closed=True, closed_reason="idle"),
        K["closed"]: dict(title="Dokumentation pruefen", cwd="/home/dev/workspace/docs", state="exited", alive=False, attachable=False, tmux_session=None,
                          last_activity=n - 7200, last_message="Die Doku ist konsistent.", closed=True, closed_reason="user"),
        K["bg"]: dict(title="Nachtlauf Index", cwd="/home/dev/scratch", state="exited", alive=False, attachable=False, tmux_session=None,
                      last_activity=n - 5000, last_message="Index gebaut.", background=True),
        K["menu"]: dict(title="Modell wechseln", cwd=f"{W}", state="idle", alive=True, attachable=True, tmux_session="c1-webapp-m0de",
                        last_activity=n - 900, last_message="Waehle ein Modell im Menue."),
        K["perm"]: dict(title="Freigabe: Bash-Befehl", cwd=f"{W}", state="needs_input", alive=True, attachable=True, tmux_session="c1-webapp-pe4m",
                        last_activity=n - 60, last_message="Bash command: echo relay-probe > probe.txt"),
        K["panel"]: dict(title="Einstellungen offen", cwd=f"{W}", state="idle", alive=True, attachable=True, tmux_session="c1-webapp-pan1",
                         last_activity=n - 1500, last_message="Ein Dialog ist offen."),
        K["form"]: dict(title="Formular im Terminal", cwd=f"{W}", state="needs_input", alive=True, attachable=True, tmux_session="c1-webapp-f0rm",
                        last_activity=n - 300, last_message="Welche Groesse?"),
        # ein Terminal am PC zeigt die Sitzung gerade (pc_attached): die App zeigt das Symbol „Am PC offen“
        K["pc"]: dict(title="Nachtlauf planen", cwd=f"{W}", state="idle", alive=True, attachable=True, tmux_session="c1-webapp-pcpc",
                      last_activity=n - 2400, last_message="Der Plan steht, ich warte auf dein Zeichen.", pc_attached=True),
        # am PC in einem Terminal ohne tmux: send wird abgelehnt (die App sendet seit 0.3.16 kein move mehr)
        K["desk"]: dict(title="Skript ohne tmux", cwd=f"{W}", state="idle", alive=True, attachable=False, tmux_session=None,
                        last_activity=n - 3000, last_message="Das Skript laeuft im Terminal am PC."),
    }


SCREENS = {"menu": "model", "perm": "permission-prompt", "panel": "v308-usage", "form": "form", "ask": "question-multi"}


def full_session(key, d):
    parts = key.split(":", 2)
    s = {"key": key, "tool": d.get("tool", parts[0]), "alias": d.get("alias", parts[1]), "id": parts[2],
         "label": d.get("label", "Claude #1"), "cwd": d["cwd"], "title": d["title"], "state": d["state"], "alive": d["alive"],
         "attachable": d["attachable"], "tmux_session": d["tmux_session"], "last_activity": d["last_activity"],
         "last_message": d["last_message"], "duplicates": 1}
    for k in ("context", "question", "hibernated", "closed", "closed_reason", "background", "asks", "asks_text", "pc_attached"):
        if k in d:
            s[k] = d[k]
    return s


# ---------------------------------------------------------------- transcripts

def tmsg(i, role, text, tools=None, files=None):
    m = {"id": f"m{i}", "role": role, "text": text, "tools": tools or [], "ts": NOW0 - 7200 + i * 30}
    if files:
        m["files"] = files
    return m


RICH = [
    ("assistant", "## Zusammenfassung\n\nIch habe die **API** umgebaut. Die wichtigsten Punkte:\n\n1. Neue Route `/v2/items`\n2. Alte Route bleibt *deprecated*\n3. Tests ergaenzt\n\n> Hinweis: Die Datenbank wird nicht angefasst.\n\n- [x] Routen umgebaut\n- [ ] Doku ueberarbeiten\n\n---\n\nWeitere Infos stehen in der [Dokumentation](https://example.com/docs) und auf https://example.org/blog.",
     [{"name": "Read", "summary": "README.md", "path": f"{W}/README.md"}], [file_obj(f"{W}/README.md")]),
    ("user", "Zeig mir den Code und eine Tabelle der Laufzeiten.", None, None),
    ("assistant", "Hier der Startcode in `src/main.py`:\n\n```python\ndef main(argv):\n    port = int(argv[1]) if len(argv) > 1 else 8080\n    print(f\"lausche auf {port}\")\n    return 0\n```\n\n| Lauf | Dauer | Ergebnis |\n|---|---|---|\n| kalt | 1,8 s | ok |\n| warm | 0,4 s | ok |\n| Last | 3,2 s | langsam |\n\nDie Datei liegt unter `/home/dev/workspace/webapp/src/main.py:3`. Das Diagramm ist `/home/dev/workspace/webapp/docs/diagramm.png` und der Bericht `~/workspace/webapp/docs/bericht.pdf`.",
     [{"name": "Edit", "summary": "src/main.py", "path": f"{W}/src/main.py"}, {"name": "Bash", "summary": "pytest -q"}],
     [file_obj(f"{W}/src/main.py"), file_obj(f"{W}/docs/diagramm.png"), file_obj(f"{W}/docs/bericht.pdf")]),
    ("user", "Danke. Und was steht in den Notizen?", None, None),
    ("assistant", "In `notes.txt` stehen drei Zeilen. Ausserdem habe ich lange Zeilen getestet: Lorem ipsum dolor sit amet, consectetur adipiscing elit, sed do eiusmod tempor incididunt ut labore et dolore magna aliqua, ut enim ad minim veniam, quis nostrud exercitation.",
     [{"name": "Read", "summary": "notes.txt", "path": f"{W}/notes.txt"}, {"name": "Grep", "summary": "TODO"}], [file_obj(f"{W}/notes.txt")]),
]


def transcript_for(key, extra):
    msgs = []
    short = key in (K["exited"], K["hib"], K["closed"], K["bg"])
    n = 8 if short or key not in (K["idle"], K["busy"]) else 130
    for i in range(n):
        if i % 2 == 0:
            msgs.append(tmsg(i, "user", f"Frage {i // 2 + 1}: Bitte pruefe Schritt {i // 2 + 1} im Projekt."))
        else:
            tools = [{"name": "Bash", "summary": f"make step{i // 2 + 1}"}] if i % 4 == 1 else []
            msgs.append(tmsg(i, "assistant", f"Schritt {i // 2 + 1} ist erledigt. Ergebnis: alles in Ordnung.", tools))
    if key == K["idle"]:
        base = len(msgs)
        for j, (role, text, tools, files) in enumerate(RICH):
            msgs.append(tmsg(base + j, role, text, tools, files))
        msgs.append(tmsg(base + len(RICH), "system", "Kontext wurde automatisch gekuerzt."))
    elif key == K["busy"]:
        msgs.append(tmsg(len(msgs), "assistant", "Ich laufe gerade die Benchmarks durch.", [{"name": "Bash", "summary": "python bench.py --all"}]))
    else:
        msgs.append(tmsg(len(msgs), "assistant", "Waehle bitte eine Option." if key != K["ask"] else "Ich brauche zwei Entscheidungen von dir."))
    msgs.extend(extra)
    return msgs


# ---------------------------------------------------------------- state

def default_state():
    return {"seq": 100, "events": [], "sent": [], "extra_msgs": {}, "overrides": {}, "removed": [], "new": {}, "pinned": [],
            "profile": {"full_name": "Erika Mustermann", "first_name": "Erika", "last_name": "Mustermann", "city": "Musterstadt",
                        "postcode": "12345", "street": "Beispielweg", "house_number": "7", "country": "DE", "emails": ["erika@example.com"]},
            "config": {"overview": {"alias": "c1", "model": "haiku", "effort": "low"}, "poll_fallback_s": 15},
            "vocab": [["klaut", "Claude"]], "dirs": [], "fired": [], "uploads": {}, "closed_keys": {}, "asked": {}, "asked_again": [],
            "drafts_gone": [], "drafts_new": []}


def load_state():
    try:
        with open(STATE) as f:
            s = json.load(f)
        d = default_state()
        d.update(s)
        return d
    except (OSError, ValueError):
        return default_state()


def save_state(s):
    tmp = STATE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(s, f)
    os.replace(tmp, STATE)


def mutate(fn):
    with ST_LOCK:
        s = load_state()
        r = fn(s)
        save_state(s)
        return r


def add_event(typ, payload, persist=True):
    def f(s):
        ev = {"type": typ, "ts": time.time(), **payload}
        if persist:
            s["seq"] += 1
            ev["seq"] = s["seq"]
            s["events"].append(ev)
            s["events"] = s["events"][-200:]
        return ev
    ev = mutate(f)
    out(ev)
    return ev


def current_sessions(include_dormant=False, include_background=False):
    s = load_state()
    defs = session_defs()
    for k, v in s["new"].items():
        defs[k] = v
    for k, v in s["overrides"].items():
        if k in defs:
            defs[k].update(v)
    res = []
    for k, d in defs.items():
        if k in s["removed"] and not d.get("closed"):
            continue
        dormant = not d["alive"]
        if dormant and not include_dormant:
            continue
        if d.get("background") and not include_background:
            continue
        res.append(full_session(k, d))
    res.sort(key=lambda x: -x["last_activity"])
    return res


def find_session(key):
    for s in current_sessions(True, True):
        if s["key"] == key or (s.get("tmux_session") and key in ("tmux:" + s["tmux_session"],)):
            return s
    return None


# ---------------------------------------------------------------- rpc

class RpcError(Exception):
    pass


class Swallowed(Exception):
    """An rpc the mock takes without any answer or progress line: a link that is dead without the phone knowing."""


WATCH = set()
LAST_SEND_TEXT = {}


def ts_now():
    return time.time()


def rpc_ping(p):
    return {}


def rpc_list_sessions(p):
    return {"sessions": current_sessions(bool(p.get("include_dormant")), bool(p.get("include_background")))[: int(p.get("limit", 100))]}


def rpc_accounts(p):
    return {"accounts": ACCOUNTS}


def rpc_transcript(p):
    key = p.get("key", "")
    s = find_session(key)
    if not s:
        raise RpcError("unknown session")
    st = load_state()
    msgs = transcript_for(s["key"], st["extra_msgs"].get(s["key"], []))
    if "from" in p:
        start = int(p["from"])
        end = int(p["before"]) if p.get("before") else len(msgs)
        page = msgs[start:end][:2000]
        return {"messages": page, "before": str(start) if start > 0 else None}
    end = int(p["before"]) if p.get("before") else len(msgs)
    lim = int(p.get("limit", 50))
    start = max(0, end - lim)
    r = {"messages": msgs[start:end], "before": str(start) if start > 0 else None}
    if not p.get("before"):
        r["context"] = {"tokens": (s.get("context") or {}).get("tokens", 90000), "model": "claude-opus-5-5"}
    return r


def rpc_transcript_search(p):
    q = str(p.get("query", "")).lower()
    if len(q) < 2:
        raise RpcError("query too short")
    s = find_session(p.get("key", ""))
    if not s:
        raise RpcError("unknown session")
    st = load_state()
    msgs = transcript_for(s["key"], st["extra_msgs"].get(s["key"], []))
    hits = []
    for i, m in enumerate(msgs):
        t = m["text"]
        if q in t.lower():
            at = t.lower().index(q)
            hits.append({"id": m["id"], "index": i, "role": m["role"], "ts": m["ts"], "snippet": t[max(0, at - 30): at + 60].replace("\n", " ")})
    hits.reverse()
    return {"matches": hits[: int(p.get("limit", 100))], "total_messages": len(msgs)}


def rpc_search_transcripts(p):
    q = str(p.get("query", "")).lower().split()
    hits = []
    for s in current_sessions(True, True):
        st = load_state()
        msgs = transcript_for(s["key"], st["extra_msgs"].get(s["key"], []))
        for m in reversed(msgs):
            if m["role"] in ("user", "assistant") and q and all(w in m["text"].lower() for w in q):
                at = m["text"].lower().index(q[0])
                hits.append({"session_key": s["key"], "tool": s["tool"], "alias": s["alias"], "role": m["role"],
                             "snippet": m["text"][max(0, at - 20): at + 80].replace("\n", " "), "ts": m["ts"]})
                break
    return {"hits": hits[:20]}


def rpc_screen(p):
    key = p.get("key") or p.get("target", "")
    s = find_session(key)
    if not s:
        raise RpcError("tmux session is gone")
    name = None
    for short, fx in SCREENS.items():
        if K[short] == s["key"]:
            name = fx
    menu = None
    if name and p.get("menu", True):
        menu = fixture(name)
        if name == "question-multi":
            menu = menu
    text = ("\x1b[1m╭─ Claude Code ─╮\x1b[0m\n> " + s["title"] + "\n\nDies ist ein erfundener Terminalinhalt.\n"
            "$ pytest -q\n.......... [100%]\n10 passed in 0.31s\n\n❯ ")
    if not p.get("escapes", True):
        text = re.sub(r"\x1b\[[0-9;]*m", "", text)
    return {"text": text, "menu": menu}


def rpc_running(p):
    s = find_session(p.get("key", ""))
    if s and s["key"] == K["busy"]:
        n = time.time()
        return {"running": [
            {"id": "t1", "kind": "agent", "label": "Benchmarks auswerten", "since": n - 200, "background": False, "activity": "Edit bench.py"},
            {"id": "t2", "kind": "shell", "label": "python bench.py --all", "since": n - 90, "background": True},
            {"id": "t3", "kind": "monitor", "label": "Logdatei beobachten", "since": n - 400, "background": True}],
            "state": "busy", "status": {"verb": "Computing", "elapsed": "1m 20s", "tokens": "4.2k tokens", "preview": ""}}
    return {"running": [], "state": s["state"] if s else "idle"}


def rpc_send(p):
    key = p.get("key") or p.get("target", "")
    s = find_session(key)
    if not s:
        raise RpcError("tmux session is gone" if key.startswith("tmux:") else "unknown session")
    force = bool(p.get("force"))
    text = p.get("text")
    if s["alive"] and not s.get("tmux_session") and not p.get("target"):  # am PC in einem Terminal ohne tmux
        raise RpcError("this session is open in a Desktop terminal outside tmux: reply there, or close it there and send again from the phone (it then resumes here)")
    if text and s["state"] == "busy" and not force and not p.get("target"):
        raise RpcError("session is busy")
    if not (text or p.get("keys") or p.get("steps")):
        raise RpcError("nothing to send: give text and/or keys")
    cid = p.get("client_id")

    def rec(st):
        st["sent"].append({"key": s["key"], "text": text, "keys": p.get("keys"), "steps": p.get("steps"), "client_id": cid, "ts": time.time()})
        if cid and any(x.get("client_id") == cid and x is not st["sent"][-1] for x in st["sent"]):
            st["sent"].pop()
            return False
        return True
    fresh = mutate(rec)
    if not fresh:
        return {"how": "duplicate"}
    if text or p.get("steps"):
        shown = text or " ".join(x if isinstance(x, str) else x.get("text", "") for x in p["steps"])
        threading.Thread(target=reply_to, args=(s["key"], shown), daemon=True).start()
    return {"how": "tmux %" + s.get("tmux_session", "0") if s.get("tmux_session") else "resumed in tmux c1-resumed"}


WIND_DOWNS = {}  # job -> {"done", "items": {key: item}}
WD_PHASES = ["sending", "writing", "closing", "closed"]


def rpc_wind_down(p):
    keys = p.get("keys")
    if not isinstance(keys, list) or not keys or len(keys) > 50:
        raise RpcError("keys: 1-50 session keys")
    job = "wd%d" % (len(WIND_DOWNS) + 1)
    items = {}
    for k in keys:
        s = find_session(k)
        items[k] = {"key": k, "title": s["title"] if s else "", "alias": s["alias"] if s else "", "tool": s["tool"] if s else "",
                    "phase": "queued" if s else "error", "detail": "" if s else "no such session: " + k, "handover": "", "since": time.time()}
    WIND_DOWNS[job] = {"job": job, "done": False, "started": time.time(), "wait_s": int(p.get("wait_s") or 600), "items": items, "summary": ""}
    threading.Thread(target=wind_down_run, args=(job, p.get("text") or ""), daemon=True).start()
    return wind_down_view(job)


def wind_down_view(job):
    w = WIND_DOWNS[job]
    return {**w, "items": list(w["items"].values())}


def wind_down_run(job, text):
    w = WIND_DOWNS[job]
    for k, it in w["items"].items():
        if it["phase"] == "error":
            continue
        s = find_session(k)
        phases = (["waiting"] if s and s["state"] == "busy" else []) + WD_PHASES
        for ph in phases:
            time.sleep(0.5)
            it["phase"], it["since"] = ph, time.time()
            if ph == "closing":
                it["handover"] = "~/notes/%s.md" % it["title"].replace(" ", "-")
                mutate(lambda st: st["sent"].append({"key": k, "text": text, "wind_down": job}))
            if ph == "closed":
                def f(st, key=k):
                    st["overrides"].setdefault(key, {}).update(alive=False, state="exited", closed=True, closed_reason="user", tmux_session=None, attachable=False)
                    st["closed_keys"][key] = time.time()
                mutate(f)
            add_event("wind_down", {"job": job, "key": k, "title": it["title"], "phase": ph, "detail": it["detail"], "handover": it["handover"]})
    good = sum(1 for i in w["items"].values() if i["phase"] == "closed")
    w["summary"] = "%d von %d Sitzungen sauber beendet." % (good, len(w["items"]))
    w["done"] = True
    add_event("wind_down_done", {"job": job, "summary": w["summary"]})


def rpc_wind_down_status(p):
    job = p.get("job") or (next(reversed(WIND_DOWNS)) if WIND_DOWNS else None)
    if not job or job not in WIND_DOWNS:
        raise RpcError("unknown job")
    return wind_down_view(job)


def reply_to(key, text):
    def add(st):
        arr = st["extra_msgs"].setdefault(key, [])
        n = 1000 + len(arr)
        arr.append(tmsg(n, "user", text))
        return n
    n = mutate(add)
    emit_append(key, [tmsg(n, "user", text)])
    time.sleep(1.2)

    def add2(st):
        arr = st["extra_msgs"].setdefault(key, [])
        m = tmsg(1000 + len(arr), "assistant", f"Verstanden: {text[:80]}\n\nIch kuemmere mich darum.")
        arr.append(m)
        ov = st["overrides"].setdefault(key, {})
        ov.update(state="idle", last_message=m["text"][:200], last_activity=time.time())
        ov.pop("question", None)
        return m
    m = mutate(add2)
    emit_append(key, [m])
    s = find_session(key)
    if s:
        add_event("session_state", {"session": s, "prev_state": "busy", "reason": "hook:Stop", "origin": "user"})


def emit_append(key, msgs):
    if key in WATCH:
        out({"type": "transcript_append", "session_key": key, "messages": msgs})


def rpc_watch(p):
    WATCH.add(p.get("key", ""))
    return {}


def rpc_unwatch(p):
    WATCH.discard(p.get("key", ""))
    return {}


def rpc_close(p):
    key = p.get("key", "")
    s = find_session(key)
    if not s:
        raise RpcError("unknown session")

    def f(st):
        st["overrides"].setdefault(key, {}).update(alive=False, state="exited", closed=True, closed_reason="user", tmux_session=None, attachable=False)
        st["closed_keys"][key] = time.time()
    mutate(f)
    return {"closed": {"key": key}}


def rpc_reopen(p):
    key = p.get("key", "")
    if not find_session(key):
        raise RpcError("unknown session")

    def f(st):
        st["overrides"].setdefault(key, {}).update(alive=True, state="idle", closed=False, hibernated=False, tmux_session="c1-reopened-01", attachable=True)
        st["overrides"][key].pop("closed_reason", None)
    mutate(f)
    s = find_session(key)
    add_event("session_started", {"session": s})
    return {"tmux_session": "c1-reopened-01", "target": "tmux:c1-reopened-01", "alias": "c1"}


def rpc_kill(p):
    key = p.get("key", "")
    mutate(lambda st: st["removed"].append(key))
    s = find_session(key)
    return {}


def rpc_set_pinned(p):
    mutate(lambda st: st.__setitem__("pinned", p.get("keys", [])))
    return {"pinned": len(p.get("keys", []))}


def rpc_session_done(p):
    key = p.get("key", "")
    mutate(lambda st: st["overrides"].setdefault(key, {}).update(asks=False, asks_text=""))
    add_event("session_done", {"session_key": key})
    return {"cleared": True}


def rpc_session_seen(p):
    return {}


DIRS = [("/home/dev/workspace/webapp", True), ("/home/dev/workspace/billing", True), ("/home/dev/workspace/db", True),
        ("/home/dev/workspace/docs", False), ("/home/dev/workspace/ops", False), ("/home/dev/scratch", False)]


def rpc_recent_dirs(p):
    return {"dirs": [{"path": d, "last_used": time.time() - 3600 * (i + 1), "tools": ["claude"]} for i, (d, _) in enumerate(DIRS)]}


def rpc_find_dirs(p):
    terms = str(p.get("query", "")).lower().split()
    st = load_state()
    allp = [d for d, _ in DIRS] + st["dirs"]
    res = [{"path": d, "display": d.replace("/home/dev/", "~/"), "is_git": dict(DIRS).get(d, False), "recent": False}
           for d in allp if all(t in d.lower() for t in terms)]
    return {"dirs": res[: int(p.get("limit", 50))], "indexed": len(allp), "building": False}


def rpc_list_dirs(p):
    path = str(p.get("path", "~")).replace("~", "/home/dev")
    st = load_state()
    allp = [d for d, _ in DIRS] + st["dirs"]
    kids = {}
    for d in allp:
        if d.startswith(path.rstrip("/") + "/"):
            name = d[len(path.rstrip("/")) + 1:].split("/")[0]
            kids[name] = path.rstrip("/") + "/" + name
    dirs = [{"name": n, "path": pth, "is_git": dict(DIRS).get(pth, False)} for n, pth in sorted(kids.items())]
    parent = None if path == "/" else (os.path.dirname(path.rstrip("/")) or "/")
    return {"path": path, "parent": parent, "dirs": dirs}


def rpc_mkdir(p):
    path = str(p.get("path", ""))
    if not path.startswith("/"):
        path = "/home/dev/" + path.lstrip("~/")
    mutate(lambda st: st["dirs"].append(path))
    return {"path": path}


def rpc_launch(p):
    alias = p.get("alias", "c1")
    if alias == "auto":
        alias = "c1"
    cwd = str(p.get("cwd", "/home/dev"))
    n = hashlib.md5(f"{time.time()}".encode()).hexdigest()
    tool = "codex" if alias == "x1" else "claude"
    key = f"{tool}:{alias}:{n[:8]}-new0-4000-8000-{n[8:20]}"
    tmux = f"{alias}-{os.path.basename(cwd)}-{n[:4]}"
    title = p.get("name") or (str(p.get("prompt", ""))[:40] or "Neue Sitzung")
    d = dict(title=title, cwd=cwd, state="idle", alive=True, attachable=True, tmux_session=tmux, last_activity=time.time(),
             last_message="Sitzung gestartet.", tool=tool, alias=alias, label="Codex" if tool == "codex" else "Claude #1")
    mutate(lambda st: (st["new"].__setitem__(key, d), st["sent"].append({"launch": {k: p.get(k) for k in ("alias", "cwd", "prompt", "name")}})))
    add_event("session_started", {"session": full_session(key, d)})
    return {"tmux_session": tmux, "target": "tmux:" + tmux}


def rpc_memory(p):
    base = {"total_mb": 31800, "available_mb": 9800, "swap_total_mb": 8192, "swap_used_mb": 1200, "cpu_pct": 23.5, "load1": 1.8, "cpus": 12}
    if p.get("summary"):
        return {**base, "summary": True}
    st = load_state()
    sess = []
    for s in current_sessions():
        sess.append({"key": s["key"], "title": s["title"], "alias": s["alias"], "tool": s["tool"], "cwd": s["cwd"], "state": s["state"],
                     "closable": s["state"] != "needs_input", "mb": 300 + (hash(s["key"]) % 900), "swap_mb": 0 if s["state"] == "busy" else 40, "pids": [1000 + len(sess)]})
    closed = [{"key": K["hib"], "title": "Logs aufraeumen", "alias": "c1", "tool": "claude", "id": K["hib"].split(":")[2], "cwd": "/home/dev/workspace/ops",
               "closed_at": time.time() - 3600, "mb": 410, "reason": "idle", "idle_h": 14, "swap_mb": 100},
              {"key": K["closed"], "title": "Dokumentation pruefen", "alias": "c1", "tool": "claude", "id": K["closed"].split(":")[2], "cwd": "/home/dev/workspace/docs",
               "closed_at": time.time() - 7200, "mb": 260, "reason": "user"}]
    return {**base, "sessions": sess, "others": [{"name": "firefox", "mb": 2100, "swap_mb": 300, "count": 14}, {"name": "node", "mb": 850, "swap_mb": 0, "count": 3}], "closed": closed}


def rpc_usage(p):
    n = time.time()
    return {"accounts": [
        {"alias": "c1", "tool": "claude", "label": "Claude #1", "plan": "Max 20x", "error": "usage helper unavailable: claude-pool not found", "checked_at": n,
         "windows": [],
         "extras": {"as_of": n, "cloud_credit": {"limit": 100.0, "used": 37.5, "left": 62.5, "currency": "USD", "expires_at": n + 86400 * 20, "locked": False},
                    "extra_usage": {"enabled": True, "currency": "EUR", "used": 12.3, "limit": 50.0, "balance": 37.7, "auto_reload": False, "reason": ""},
                    "by_product": [{"name": "Claude Code", "pct": 41, "resets_at": n + 86400 * 3}, {"name": "Claude Design", "pct": 4, "resets_at": n + 86400 * 3}],
                    "scoped": [{"name": "Opus", "pct": 52, "resets_at": n + 86400 * 3}]}},
        {"alias": "x1", "tool": "codex", "label": "Codex", "plan": "Pro", "error": "", "checked_at": n,
         "windows": [{"name": "5h", "pct": 62, "resets_at": n + 7200, "forecast": {"runs_out_at": n + 3600}},
                     {"name": "Woche", "pct": 35, "resets_at": n + 86400 * 4, "forecast": {"unused_at_reset_pct": 28}}]},
    ]}


def rpc_cloud_sessions(p):
    return cloud_payload()


def cloud_payload():
    n = time.time()
    return {"sessions": [
        {"id": "cs1", "alias": "c1", "title": "Release vorbereiten", "repo": "dev/webapp", "branch": "main", "state": "waiting",
         "question": "Soll ich den Changelog automatisch schreiben?", "detail": "", "cost_usd": 1.84, "model": "opus", "created_at": n - 7200, "last_at": n - 300, "unread": True, "url": "https://claude.ai/code/session_demo1"},
        {"id": "cs2", "alias": "c1", "title": "Linter-Warnungen beheben", "repo": "dev/billing", "branch": "fix/lint", "state": "running", "question": "", "detail": "Aendert 4 Dateien", "cost_usd": 0.42, "model": "sonnet", "created_at": n - 3600, "last_at": n - 60, "unread": False, "url": "https://claude.ai/code/session_demo2"},
        {"id": "cs3", "alias": "c1", "title": "Typo-Korrektur", "repo": "dev/docs", "branch": "docs/typo", "state": "done", "question": "", "detail": "", "cost_usd": 0.1, "model": "haiku", "created_at": n - 86400, "last_at": n - 80000, "unread": False, "url": "https://claude.ai/code/session_demo3"}],
        "checked_at": n}


def rpc_digest(p):
    n = time.time()
    return {"title": "Das war los", "text": "In den letzten 12 Stunden: 2 Sitzungen fertig, 1 wartet auf dich.",
            "data": {"since": n - 43200,
                     "finished": [{"key": K["idle"], "title": "API Refactoring", "alias": "c1", "at": n - 600, "last_message": "Fertig. Alle Tests laufen.", "now": "idle"},
                                  {"key": K["asks"], "title": "Datenbank migrieren", "alias": "x1", "at": n - 1800, "last_message": "Migration vorbereitet.", "now": "idle"}],
                     "waiting": [{"key": K["ask"], "title": "Abrechnung einrichten", "alias": "c1", "since": n - 120, "question": "Welchen Tarif?"}],
                     "closed": [{"key": K["hib"], "title": "Logs aufraeumen", "alias": "c1", "reason": "idle", "mb": 410, "at": n - 3600}],
                     "usage": [], "memory": {}}}


def rpc_session_tokens(p):
    n = time.time()
    sess = []
    for i, (k, t) in enumerate([(K["idle"], "API Refactoring"), (K["busy"], "Bench-Skript reparieren"), (K["ask"], "Abrechnung einrichten")]):
        sess.append({"key": k, "alias": "c1", "id": k.split(":")[2], "title": t, "cwd": W, "member": None, "calls": 120 - i * 30, "subagent_calls": 10,
                     "input": 90000 - i * 20000, "cache_read": 4_200_000 - i * 1_000_000, "cache_write": 310000, "output": 52000 - i * 10000,
                     "weighted": 1_800_000 - i * 500_000, "last_at": n - 600 * (i + 1), "alive": True})
    tot = {"calls": 300, "input": 200000, "cache_read": 9_000_000, "cache_write": 700000, "output": 100000, "weighted": 3_600_000}
    return {"days": int(p.get("days", 7)), "since": n - 7 * 86400, "generated": n, "count": len(sess), "sessions": sess, "accounts": {"c1": tot}, "members": {}, "all": tot}


def rpc_ask(p, rid=None):
    """`ack: true` -> the line `received` at once (the message is at the PC); `status: true` -> `taken` (the lead works
    on it). A `client_id` seen before gets the first call's answer and both lines again, nothing is asked twice
    (hello_ok's `ask_once`, `ask_ack`). Control file ask_silent: the next `ask` is swallowed (no line, no result), as
    on a dead link; the phone then reconnects after 10 s and sends the same client_id again."""
    q = str(p.get("text", ""))
    cid = p.get("client_id") if isinstance(p.get("client_id"), str) else ""
    silent = os.path.join(CTL, "ask_silent")
    if os.path.exists(silent):
        try:
            os.remove(silent)
        except OSError:
            pass
        raise Swallowed()
    if p.get("ack") and rid:
        out({"type": "rpc_progress", "id": rid, "status": "received"})
    known = load_state()["asked"].get(cid) if cid else None
    if known is not None:  # sent again: the first call's answer, no second question
        if p.get("status") and rid:
            out({"type": "rpc_progress", "id": rid, "status": "taken", "handoff": "H-7", "name": "Chief"})
        mutate(lambda st: st["asked_again"].append(cid))
        return {"text": known, "sessions": [], "timing": {"total_ms": 5}}
    reply = f"Gern. Du hast gefragt: {q}\n\nIm Moment laufen vier Sitzungen: eine arbeitet, eine wartet auf dich. Soll ich etwas starten?"
    if "bericht" in q.lower():
        # a document handed over in the chat (JarvisFiles): a markdown link and a path in code marks that exist, one
        # file that does not exist and one in a hidden folder; the phone shows a chip only for the two that exist
        reply = (f"Gern. Du hast gefragt: {q}\n\nHier ist der Bericht: [Bericht](~/workspace/webapp/docs/bericht.pdf). "
                 f"Das Diagramm dazu liegt unter `{W}/docs/diagramm.png`. Nicht mehr da ist `{W}/docs/fehlt.pdf`, "
                 f"und `~/.ssh/config.txt` bleibt am PC.")
    if q.startswith("Antwortvorschlag überarbeiten"):  # the Inbox's reply: only the mail text comes back (MailCompose)
        reply = "Hallo Anna,\n\nDonnerstag passt.\n\nViele Grüße\nMartin"
    elif q.startswith("Antwortvorschlag"):
        reply = "Hallo Anna,\n\nvielen Dank für die Unterlagen. Die Zeiten passen für mich.\n\nViele Grüße\nMartin"
    if cid:
        mutate(lambda st: st["asked"].__setitem__(cid, reply))
    if p.get("status") and rid:  # the lead has the message (only when asked for: older apps read `delta` from every line)
        if p.get("ack") and "langsam" in q:
            time.sleep(2.5)  # "Am Rechner angekommen" stays readable for a moment before the lead takes it
        out({"type": "rpc_progress", "id": rid, "status": "taken", "handoff": "H-7", "name": "Chief"})
        time.sleep(10 if "langsam" in q else 1.0)  # "langsam": a long answer, the field must stay free meanwhile
    if p.get("stream") and rid:
        for chunk in re.findall(r".{1,14}", reply, re.S):
            out({"type": "rpc_progress", "id": rid, "delta": chunk})
            time.sleep(0.12)
    return {"text": reply, "sessions": [], "timing": {"first_text_ms": 900, "tools": [], "total_ms": 2400, "turns": 1}}


def rpc_voice_vocab(p):
    st = load_state()
    return {"terms": ["Relay", "Webapp", "Abrechnung", "notifyd"], "corrections": st["vocab"]}


def rpc_voice_vocab_add(p):
    line = f"{p.get('heard')} => {p['meant']}" if p.get("heard") else p.get("meant", "")
    if p.get("heard"):
        mutate(lambda st: st["vocab"].append([p["heard"], p["meant"]]))
    return {"added": line}


def rpc_voice_timing(p):
    return {}


def rpc_jarvis_warm(p):
    return {"running": True}


def rpc_jarvis_context(p):
    # control file `chief`: a member's lead (the chief) answers the Jarvis field and can be asked to hand over
    if os.path.exists(os.path.join(CTL, "chief")):
        at = load_state().get("hand_over_at")
        return {"lead": "Chief", "hand_over": True, **({"asked_at": at} if at else {})}
    raise RpcError("unknown rpc 'jarvis_context'")


def rpc_jarvis_reset(p):
    if os.path.exists(os.path.join(CTL, "chief")):
        mutate(lambda st: st.__setitem__("hand_over_at", time.time()))
        return {"lead": "Chief", "asked": True}
    raise RpcError("unknown rpc 'jarvis_reset'")


def rpc_speak_summary(p):
    return {"text": "Die Sitzung ist fertig. Alle Tests laufen durch.", "how": "cache"}


def rpc_clean_warm(p):
    return {"loaded": True}


def rpc_clean_dictation(p):
    return {"text": str(p.get("text", "")).strip()}


def rpc_usage_put(p):
    items = p.get("items") or []
    return {"stored": len(items), "duplicates": 0}


def rpc_usage_report(p):
    return {"id": "m-1", "path": "~/.local/share/notifyd/nutzung/meldungen/mock.md", "events": len(p.get("events") or [])}


def rpc_get_config(p):
    return load_state()["config"]


def rpc_set_config(p):
    def f(st):
        o = st["config"]["overview"]
        for k in ("alias", "model", "effort"):
            if "overview_" + k in p:
                o[k] = p["overview_" + k]
        return st["config"]
    return mutate(f)


def rpc_power_status(p):
    return {"sessions": 6, "tasks": 3, "uptime_s": 190000, "reopen": True,
            "busy": [{"key": K["busy"], "title": "Bench-Skript reparieren", "alias": "c1"}]}


LIGHT_SCENES = {
    "wohnzimmer": ("on", "off", "lesen", "leseecke_hell", "schreibtisch_hell", "esstisch_hell", "nur_leseecke", "warm_hell",
                   "warm_hell_ohne_decke", "grell"),
    "kueche": ("on", "off"), "bad": ("on", "off"), "alle": ("gemuetlich", "putzen", "zurueck"),
}
LIGHT_LAMPS = {"wohnzimmer": 7, "kueche": 2, "bad": 2, "alle": 14}


def _heating_rooms(soll):
    """Wohnzimmer mit zwei Reglern, Badezimmer mit einem (anfangs aus); `soll`: Raum → Grad."""
    def dev(name, ist, room):
        t = soll.get(room)
        return {"name": name, "ist": ist, "soll": t, "mode": "temp" if t is not None else "off", "present": True, "note": ""}
    return [{"id": "wohnzimmer", "name": "Wohnzimmer", "devices": [dev("WZ Klein", 21.5, "wohnzimmer"), dev("WZ groß", 21.5, "wohnzimmer")]},
            {"id": "bad", "name": "Badezimmer", "devices": [dev("Badezimmer", 19.0, "bad")]}]


def rpc_smart_home_heating(p):
    """Heizung wie am Gateway: status liefert die Räume, set nimmt 8 bis 28 Grad in halben Schritten."""
    action = p.get("action")
    if action == "status":
        return {"ok": True, "text": "", "rooms": _heating_rooms(load_state().get("heating", {"wohnzimmer": 21.0, "bad": None}))}
    if action != "set":
        raise RpcError("bad action")
    room, temp = p.get("room"), p.get("temp")
    if room not in ("wohnzimmer", "bad"):
        raise RpcError("bad room")
    if isinstance(temp, bool) or not isinstance(temp, (int, float)) or not 8 <= temp <= 28 or temp * 2 != int(temp * 2):
        raise RpcError("bad temp")

    def f(st):
        st["sent"].append({"smart_home": p})
        soll = st.setdefault("heating", {"wohnzimmer": 21.0, "bad": None})
        soll[room] = float(temp)
        return dict(soll)
    soll = mutate(f)
    name = "Wohnzimmer" if room == "wohnzimmer" else "Badezimmer"
    whom = " (WZ Klein, WZ groß)" if room == "wohnzimmer" else ""
    grad = f"{temp:.1f}".replace(".", ",")
    return {"ok": True, "rooms": _heating_rooms(soll),
            "text": f"{name}: {grad} °C an die Fritzbox gesendet{whom}.\n"
                    "Die Regler übernehmen das beim nächsten Funkkontakt, das dauert bis zu 15 Minuten."}


def rpc_smart_home(p):
    """Fest hinterlegte Aktionen für Fernseher, Licht und Heizung; alles andere wird abgelehnt."""
    device, action = p.get("device"), p.get("action")
    if device == "heating":
        return rpc_smart_home_heating(p)
    if device == "light":
        room, _, scene = str(action).partition(".")
        if scene not in LIGHT_SCENES.get(room, ()):
            raise RpcError("bad action")
        mutate(lambda st: st["sent"].append({"smart_home": p}))
        n = LIGHT_LAMPS[room]
        if action == "bad.on":   # eine Lampe meldet den neuen Zustand nicht: Der Fehler wird genannt
            return {"ok": False, "text": "Nur 1 von 2 Lampen bestätigt.\nNicht geklappt: Bad Spot links (ist laut Bridge noch aus)."}
        on = 0 if scene == "off" else (1 if scene == "nur_leseecke" else n)
        return {"ok": True, "text": f"Die Bridge bestätigt {n} von {n} Lampen ({on} an, {n - on} aus)."}
    texts = {"on": "Fernseher eingeschaltet.", "off": "Fernseher ausgeschaltet.", "hdmi2": "Umgeschaltet auf HDMI 2",
             "tv": "Umgeschaltet auf Fernsehen"}
    if device != "tv" or action not in texts:
        raise RpcError("bad action")
    mutate(lambda st: st["sent"].append({"smart_home": p}))
    return {"ok": True, "text": texts[action]}


def rpc_power_off(p):
    mutate(lambda st: st["sent"].append({"power_off": p}))
    return {}


def rpc_standby(p):
    mutate(lambda st: st["sent"].append({"standby": p}))
    return {}


def rpc_profile_get(p):
    return {"profile": load_state()["profile"], "updated_at": time.time()}


def rpc_profile_set(p):
    mutate(lambda st: st.__setitem__("profile", p.get("profile", {})))
    return {"profile": p.get("profile", {}), "updated_at": time.time()}


def rpc_app_log(p):
    mutate(lambda st: st["sent"].append({"app_log": p.get("entries")}))
    return {"stored": len(p.get("entries", []))}


def rpc_phone_request_status(p):
    return {"status": "pending"}


def rpc_send_result(p):
    mutate(lambda st: st["sent"].append({"send_result": p}))
    add_event("send_resolved", {"request_id": p.get("request_id"), "ok": p.get("ok"), "error": p.get("error")})
    return {}


def rpc_confirm(p):
    mutate(lambda st: st["sent"].append({"confirm": p}))
    return {"result": "ok" if p.get("ok") else "denied"}


def rpc_location_result(p):
    return {}


def rpc_phone_caps(p):  # Telefonzugriff: Schalter der App (Not-Aus, Bereiche, Ordner)
    mutate(lambda st: st["sent"].append({"phone_caps": p}))
    return {"killswitch": bool(p.get("killswitch")), "areas": p.get("areas", []), "folders": p.get("folders", []), "ts": time.time()}


def rpc_phone_command_pending(p):
    return {"commands": []}


def rpc_phone_command_result(p):
    mutate(lambda st: st["sent"].append({"phone_command_result": p}))
    add_event("phone_command_resolved", {"request_id": p.get("request_id"), "ok": bool(p.get("ok"))})
    return {"request_id": p.get("request_id"), "status": "done" if p.get("ok") else "failed"}


def rpc_inbox_put(p):
    # an answer to an agent's question closes it on every phone (PROTOCOL.md "Rückfragen"): event rueckfrage_resolved
    if p.get("kind") == "notification":
        for it in p.get("items", []):
            parts = str(it.get("title") or "").split(" ")
            if it.get("app") == "rueckfrage" and len(parts) == 2:
                tag = f"rueckfrage:{parts[0]}:{parts[1]}"
                answer = str(it.get("text") or "")
                mutate(lambda st: st.setdefault("rueckfragen", {}).__setitem__(tag, answer))
                add_event("rueckfrage_resolved", {"tag": tag, "answer": answer, "source": "phone", "at": time.time()})
    return {"stored": len(p.get("items", [])), "duplicates": 0}


def rpc_rueckfrage_status(p):
    """Which of the phone's open questions still wait: answered ones (here: by inbox_put or trigger_rueckfrage_pc) are
    `beantwortet`, every other one `offen`. Control file rueckfrage_status_off: a gateway without the RPC."""
    if os.path.exists(os.path.join(CTL, "rueckfrage_status_off")):
        raise RpcError("unknown rpc 'rueckfrage_status'")
    done = load_state().get("rueckfragen", {})
    return {"items": [{"tag": t, "status": "beantwortet", "answer": done[t]} if t in done else {"tag": t, "status": "offen"}
                      for t in (p.get("tags") or [])[:500]]}


# ---------------------------------------------------------------- Posteingang und Kalender (nur lesend)
# Felder wie im Gateway (PROTOCOL.md "Inbox" und `calendar`; inbox.py, mailsuggest.py, agenda.py). Alle Daten erfunden.
# Steuerdateien: inbox_off (das Gateway kennt die RPCs nicht), inbox_empty (nichts im Posteingang, keine Termine).

def _inbox_check(method):
    if os.path.exists(os.path.join(CTL, "inbox_off")):
        raise RpcError(f"unknown rpc {method!r}")


def _inbox_empty():
    return os.path.exists(os.path.join(CTL, "inbox_empty"))


# (id, Minuten vor jetzt, Absender, Betreff, Anhänge, Text)
MAILS = [
    ("1042", 12, "Anna Muster <anna.muster@example.org>", "Unterlagen für Donnerstag", ["Ablaufplan.pdf", "Teilnehmer.xlsx"],
     "Hallo,\n\nanbei der Ablaufplan für Donnerstag und die Liste der Teilnehmer. Bitte schau bis Mittwoch kurz drüber, "
     "ob die Zeiten für dich passen.\n\nDer Raum im zweiten Stock ist ab 9 Uhr reserviert. Kaffee und Wasser stehen bereit.\n\n"
     "Der Plan steht auch unter https://example.org/ablaufplan im Netz.\n\n"
     "Viele Grüße\nAnna"),
    ("1041", 95, "Stadtbibliothek Beispielstadt <service@bibliothek.example.org>", "Ihre Vormerkung liegt bereit", [],
     "Guten Tag,\n\ndas vorgemerkte Buch liegt bis Samstag an der Ausleihe für Sie bereit.\n\n"
     "Mit freundlichen Grüßen\nIhre Stadtbibliothek"),
    ("1040", 260, "Ben Beispiel <ben@example.com>", "Re: Wanderung am Wochenende", [],
     "Hi,\n\nSamstag passt mir gut. Treffpunkt um 8:30 Uhr am Parkplatz, ich bringe die Karte mit.\n\nBis dann\nBen"),
    ("1039", 60 * 26, "Rundbrief Gartenfreunde <rundbrief@gartenfreunde.example.org>", "Rundbrief November: Beete winterfest machen", [],
     "Liebe Gartenfreunde,\n\nin dieser Ausgabe: Beete abdecken, Werkzeug pflegen und der Termin für das Wintertreffen.\n\n"
     "Ihr Vorstand"),
    ("1038", 60 * 31, "Carla Schmidt <carla.schmidt@example.org>", "Protokoll der Sitzung", ["Protokoll.pdf"],
     "Hallo zusammen,\n\ndas Protokoll der letzten Sitzung hängt an. Ergänzungen bitte bis Freitag an mich.\n\nGruß\nCarla"),
    ("1037", 60 * 75, "Beispielladen <angebote@laden.example.com>", "Nur diese Woche: Herbstangebote", [],
     "Guten Tag,\n\ndiese Woche gibt es Herbstangebote in allen Abteilungen.\n\nIhr Beispielladen"),
    ("1036", 60 * 99, "Hausverwaltung Musterweg <verwaltung@musterweg.example.org>", "Ablesung der Zähler", [],
     "Sehr geehrte Damen und Herren,\n\ndie Zähler werden am Dienstag zwischen 8 und 12 Uhr abgelesen. "
     "Bitte sorgen Sie für Zugang zum Keller.\n\nMit freundlichen Grüßen\nIhre Hausverwaltung"),
    ("1035", 60 * 24 * 6 - 30, "", "", [], ""),  # ohne Absender und Betreff
]
MAIL_ACCOUNT = "WEB.DE"
MAIL_TO = "ich@example.org"
# Mails, die im Altpostfach ankamen (nur lesen): Kennzeichen „Gmail“; Antworten gehen trotzdem von MAIL_ME (reply_from).
MAIL_OTHER_ACCOUNT = {"1040": "Gmail"}


def _mail_account(mid):
    return MAIL_OTHER_ACCOUNT.get(mid, MAIL_ACCOUNT)


def _sender_name(frm):
    m = re.match(r'\s*"?([^"<]+?)"?\s*<([^>]+)>', frm or "")
    return (m.group(1).strip() or m.group(2)) if m else (frm or "").strip() or "?"


def _mail_ts(minutes):
    # wie das Gateway: aus der lokalen Zeit auf die Minute genau
    return float(int((time.time() - minutes * 60) // 60) * 60)


def _mail_item(m):
    mid, minutes, frm, subject, att, _body = m
    return {"type": "mail", "id": mid, "source": "mail", "account": _mail_account(mid), "title": _sender_name(frm), "from": frm,
            "subject": subject, "ts": _mail_ts(minutes), **({"attachments": True} if att else {})}


def rpc_inbox_feed(p):
    _inbox_check("inbox_feed")
    days = min(max(int(p.get("days") or 7), 1), 30)
    limit = min(max(int(p.get("limit") or 300), 1), 500)
    items = [] if _inbox_empty() else [_mail_item(m) for m in MAILS if m[1] <= days * 24 * 60]
    return {"items": items[:limit], "days": days}


def rpc_inbox_search(p):
    _inbox_check("inbox_search")
    q = str(p.get("q") or "").strip()
    if not 2 <= len(q) <= 200:
        raise RpcError("the search needs 2 to 200 characters")
    limit = min(max(int(p.get("limit") or 50), 1), 200)
    words = [w.rstrip("*").casefold() for w in q.split()]
    items = []
    for m in MAILS:
        hay = f"{m[2]} {m[3]} {m[5]}".casefold()
        if all(w in hay for w in words):
            body = re.sub(r"\s+", " ", m[5]).strip()
            at = max(0, body.casefold().find(words[0]) - 40) if words[0] in body.casefold() else 0
            items.append({**_mail_item(m), "snippet": body[at:at + 160]})
    # ein älterer Treffer aus dem Archiv und eine eigene, gesendete Mail: die Suche reicht über alle Jahre
    if all(w in "rechnung handwerker archiv".casefold() for w in words) or "rechn" in q.casefold():
        items.append({"type": "mail", "id": "311", "source": "mail", "account": "Archive", "title": "Handwerker Beispiel",
                      "from": "Handwerker Beispiel <buero@handwerk.example.org>", "subject": "Rechnung 2024-118",
                      "ts": _mail_ts(60 * 24 * 700), "snippet": "anbei die Rechnung für die Arbeiten im Bad", "attachments": True})
        items.append({"type": "mail", "id": "312", "source": "mail", "account": MAIL_ACCOUNT, "title": "To Handwerker Beispiel",
                      "from": MAIL_TO, "subject": "Re: Rechnung 2024-118", "ts": _mail_ts(60 * 24 * 699),
                      "snippet": "die Rechnung ist überwiesen", "sent": True})
    items.sort(key=lambda i: -i["ts"])
    return {"items": items[:limit], "q": q, "mail_total": len(items)}


def rpc_inbox_mail(p):
    _inbox_check("inbox_mail")
    mid = str(p.get("id") or "")
    if not re.fullmatch(r"\d{1,12}", mid):
        raise RpcError("bad mail id")
    extra = {"311": ("Handwerker Beispiel <buero@handwerk.example.org>", "Rechnung 2024-118", 60 * 24 * 700, ["Rechnung-2024-118.pdf"],
                     "Guten Tag,\n\nanbei die Rechnung für die Arbeiten im Bad.\n\nMit freundlichen Grüßen\nHandwerker Beispiel"),
             "312": (MAIL_TO, "Re: Rechnung 2024-118", 60 * 24 * 699, [], "Guten Tag,\n\ndie Rechnung ist überwiesen.\n\nFreundliche Grüße")}
    m = next((m for m in MAILS if m[0] == mid), None)
    if m:
        _, minutes, frm, subject, att, body = m
    elif mid in extra:
        frm, subject, minutes, att, body = extra[mid]
    else:
        raise RpcError("no such mail")
    return {"id": mid, "ts": _mail_ts(minutes), "from": frm, "to": "alt@gmail.example" if mid in MAIL_OTHER_ACCOUNT else MAIL_TO,
            "subject": subject, "account": _mail_account(mid), "body": body, "truncated": False, "attachments": list(att),
            "reply_from": MAIL_ME}


# Entwürfe und Senden (PROTOCOL.md "Inbox": inbox_drafts, inbox_draft, inbox_draft_save, inbox_mail_send,
# inbox_mail_delete). Nichts wird gesendet: Der Mock merkt sich nur, was die App verlangt hat.
MAIL_ME = "Martin Beispiel <ich@example.org>"
# (id, Minuten vor jetzt, An, Cc, Betreff, Text, HTML)
DRAFTS = [
    ("2051", 30, "Anna Muster <anna.muster@example.org>", "", "Re: Unterlagen für Donnerstag",
     "Hallo Anna,\n\ndanke für den Ablaufplan, die Zeiten passen.\n\nViele Grüße\nMartin\n\n"
     "Am Montag schrieb Anna Muster:\n> anbei der Ablaufplan für Donnerstag und die Liste der Teilnehmer.", False),
    ("2050", 60 * 20, "Hausverwaltung Musterweg <verwaltung@musterweg.example.org>", "", "Re: Ablesung der Zähler",
     "Sehr geehrte Damen und Herren,\n\nder Zugang zum Keller ist am Dienstag frei.\n\nMit freundlichen Grüßen\nMartin Beispiel", True),
]


def _mail_act_check():
    if os.path.exists(os.path.join(CTL, "mail_act_missing")):
        raise RpcError("mail actions not found (/home/dev/agent-tools/bin/mail-act)")


def _drafts():
    """The drafts as they are now: the fixed ones and those saved from the phone, without the sent, replaced and
    discarded ones. Each: {id, ts, to, cc, subject, body, html, message_id}."""
    if _inbox_empty():
        return []
    st = load_state()
    rows = [{"id": i, "ts": _mail_ts(minutes), "to": to, "cc": cc, "subject": subject, "body": body, "html": html,
             "message_id": f"<entwurf-{i}@example.org>"} for i, minutes, to, cc, subject, body, html in DRAFTS]
    rows += st["drafts_new"]
    return sorted((d for d in rows if d["id"] not in st["drafts_gone"]), key=lambda d: -d["ts"])


def _addr(s):
    m = re.search(r"<([^>]+)>", s or "")
    return (m.group(1) if m else (s or "")).strip().lower()


def rpc_inbox_drafts(p):
    _inbox_check("inbox_drafts")
    return {"drafts": [{"type": "draft", "id": d["id"], "source": "draft", "account": MAIL_ACCOUNT, "ts": d["ts"], "from": MAIL_ME,
                        "to": d["to"], "title": "To " + _sender_name(d["to"].split(",")[0]) if d["to"] else "(no recipient)",
                        "subject": d["subject"]} for d in _drafts()],
            "accounts": ["Outlook", "Gmail", MAIL_ACCOUNT], "not_indexed": ["GMX"]}


def rpc_inbox_draft(p):
    _inbox_check("inbox_draft")
    d = next((d for d in _drafts() if d["id"] == str(p.get("id") or "")), None)
    if not d:
        raise RpcError("this mail is not in a drafts folder")
    return {"id": d["id"], "account": MAIL_ACCOUNT, "ts": d["ts"], "from": MAIL_ME, "to": d["to"], "cc": d["cc"],
            "subject": d["subject"], "body": d["body"], "truncated": False, "html": d["html"],
            "content_type": "text/html" if d["html"] else "text/plain", "message_id": d["message_id"], "attachments": []}


def rpc_inbox_draft_save(p):
    """`reply_to` (a mail's id): a reply draft; `id` (a draft's id): its text replaced, the old one gone. Nothing is sent."""
    _inbox_check("inbox_draft_save")
    _mail_act_check()
    text = str(p.get("text") or "")
    if not text.strip():
        raise RpcError("the text is empty")
    if bool(p.get("reply_to")) == bool(p.get("id")):
        raise RpcError("inbox_draft_save needs reply_to or id")
    if os.path.exists(os.path.join(CTL, "draft_conflict")):
        raise RpcError("conflict: Der Entwurf wurde inzwischen am PC geändert oder entfernt. Bitte neu laden.")
    if p.get("id"):
        old = next((d for d in _drafts() if d["id"] == str(p["id"])), None)
        if not old:
            raise RpcError("conflict: Der Entwurf wurde inzwischen am PC geändert oder entfernt. Bitte neu laden.")
        to, cc, subject, body = old["to"], old["cc"], old["subject"], text
    else:
        m = next((m for m in MAILS if m[0] == str(p["reply_to"])), None)
        if not m:
            raise RpcError("no such mail")
        to, cc, subject = m[2], "", m[3] if m[3].lower().startswith("re:") else "Re: " + m[3]
        body = text + "\n\n" + "\n".join("> " + line for line in m[5].splitlines())

    def f(s):
        new_id = str(2060 + len(s["drafts_new"]))
        if p.get("id"):
            s["drafts_gone"].append(str(p["id"]))
        s["drafts_new"].append({"id": new_id, "ts": time.time(), "to": to, "cc": cc, "subject": subject, "body": body,
                                "html": False, "message_id": f"<entwurf-{new_id}@example.org>"})
        return new_id
    new_id = mutate(f)
    return {"saved": True, "subject": subject, "to": [_addr(to)], "message_id": f"<entwurf-{new_id}@example.org>",
            "replaced": bool(p.get("id"))}


def rpc_inbox_mail_send(p):
    """Only `reply` and `draft`, and only with `confirm: true` (the tap on "Jetzt senden"). Nothing leaves the mock."""
    _inbox_check("inbox_mail_send")
    if p.get("confirm") is not True:
        raise RpcError("inbox_mail_send needs confirm: true (his Send in the confirm dialog)")
    _mail_act_check()
    mode = p.get("mode")
    if mode == "reply":
        m = next((m for m in MAILS if m[0] == str(p.get("id") or "")), None)
        if not m:
            raise RpcError("no such mail")
        if not str(p.get("text") or "").strip():
            raise RpcError("empty reply")
        return {"from": _addr(MAIL_ME), "to": [_addr(m[2])], "cc": [], "subject": m[3] if m[3].lower().startswith("re:") else "Re: " + m[3],
                "sent": True, "mode": "reply", "attachments": 0}
    if mode == "draft":
        d = next((d for d in _drafts() if d["id"] == str(p.get("id") or "")), None)
        if not d:
            raise RpcError("this mail is not in a drafts folder")
        mutate(lambda s: s["drafts_gone"].append(d["id"]))
        return {"from": _addr(MAIL_ME), "to": [_addr(d["to"])], "cc": [], "subject": d["subject"], "sent": True, "mode": "draft",
                "attachments": 0, "draft_deleted": True}
    raise RpcError("mode must be one of new, reply, reply_all, forward, draft")


def rpc_inbox_mail_delete(p):
    """Like the PC's send program: only drafts can be discarded (they go to the trash)."""
    _inbox_check("inbox_mail_delete")
    if p.get("confirm") is not True:
        raise RpcError("inbox_mail_delete needs confirm: true (the user's tap)")
    _mail_act_check()
    d = next((d for d in _drafts() if d["id"] == str(p.get("id") or "")), None)
    if not d:
        raise RpcError("Hier lassen sich nur Entwürfe verwerfen")
    mutate(lambda s: s["drafts_gone"].append(d["id"]))
    return {"deleted": True, "folder": "Entwurf", "subject": d["subject"], "moved": [{"account": "webde", "from": "Entwurf", "to": "Papierkorb"}]}


def rpc_inbox_mail_suggest(p):
    _inbox_check("inbox_mail_suggest")
    now = time.time()
    if _inbox_empty():
        return {"groups": [], "ts": now}

    def group(key, sender, reason, subjects, total, size):
        mails = [{"id": str(900 - 10 * n - len(key) % 7), "subject": subjects[n % len(subjects)], "ts": _mail_ts(60 * 24 * (3 + 9 * n)),
                  "account": MAIL_ACCOUNT, "size": size} for n in range(total)]
        examples = list(dict.fromkeys(m["subject"] for m in mails))[:3]
        return {"key": key, "sender": sender, "address": key, "reason": reason, "count": len(mails), "total": total,
                "first_ts": mails[-1]["ts"], "last_ts": mails[0]["ts"], "examples": examples, "accounts": [MAIL_ACCOUNT],
                "bytes": size * len(mails), "mails": mails}

    return {"groups": [
        group("rundbrief@gartenfreunde.example.org", "Rundbrief Gartenfreunde", "newsletter",
              ["Rundbrief Oktober: Ernte und Lager", "Rundbrief September: Herbstschnitt", "Rundbrief August: Gießen im Urlaub"], 14, 48200),
        group("angebote@laden.example.com", "Beispielladen", "promotions",
              ["Nur diese Woche: Herbstangebote", "Neu eingetroffen", "Ihr Gutschein wartet"], 9, 131000),
        group("hinweise@forum.example.org", "Forum Beispiel", "notifications",
              ["Neue Antwort in einem Thema, dem du folgst"], 6, 9100),
    ], "ts": now}


def rpc_calendar(p):
    _inbox_check("calendar")
    from datetime import date, timedelta
    try:
        frm = date.fromisoformat(str(p["from"])[:10]) if p.get("from") else date.today()
        days = min(max(int(p.get("days") or 28), 1), 120)
    except (TypeError, ValueError):
        raise RpcError("from must be YYYY-MM-DD and days a number") from None
    to = frm + timedelta(days=days - 1)
    today = date.today()

    def day(n):
        return (today + timedelta(days=n)).isoformat()

    sources = [{"key": "cal:Privat", "label": "Privat", "color": "#1E88E5", "kind": "cal", "count": 0, "read_only": False, "error": "",
                "synced": time.strftime("%Y-%m-%d %H:%M")},
               {"key": "cal:Planung", "label": "Planung", "color": "#43A047", "kind": "cal", "count": 0, "read_only": False, "error": ""},
               {"key": "cal:Verein", "label": "Verein", "color": "#8E24AA", "kind": "cal", "count": 0, "read_only": False, "error": ""}]
    # (Kalender, Titel, Start, Ende, ganztägig, Serie, Ort)
    raw = [
        ("Privat", "Besuch der Eltern", day(0), day(1), True, False, ""),
        ("Privat", "Zahnarzt", day(0) + " 09:30", day(0) + " 10:15", False, False, "Praxis am Markt"),
        ("Planung", "Unterlagen durchsehen", day(0) + " 14:00", day(0) + " 15:30", False, False, ""),
        ("Verein", "Chorprobe", day(0) + " 19:30", day(0) + " 21:00", False, True, "Gemeindehaus"),
        ("Privat", "Werkstatt, Reifenwechsel", day(1) + " 08:00", day(1) + " 08:45", False, False, "Autohaus Beispiel"),
        ("Planung", "Wochenplanung", day(1) + " 10:00", day(1) + " 11:00", False, True, ""),
        ("Privat", "Abendessen mit Ben", day(3) + " 19:00", day(3) + " 22:00", False, False, "Zum Beispielwirt"),
        ("Verein", "Wintertreffen", day(5), day(5), True, False, "Vereinsheim"),
        ("Planung", "Nachtzug", day(6) + " 22:10", day(7) + " 06:40", False, False, "Hauptbahnhof"),
    ]
    events = []
    by_label = {s["label"]: s for s in sources}
    for cal, title, start, end, all_day, recurring, place in ([] if _inbox_empty() else raw):
        if not (start[:10] <= to.isoformat() and max(start[:10], end[:10]) >= frm.isoformat()):
            continue
        src = by_label[cal]
        src["count"] += 1
        e = {"title": title, "start": start, "end": end, "all_day": all_day, "source": src["key"], "calendar": cal,
             "recurring": recurring}
        if place:
            e["location"] = place
        e["id"] = hashlib.sha1(f"{e['source']}\0{title}\0{start}\0{end}".encode()).hexdigest()[:12]
        events.append(e)
    events.sort(key=lambda e: (e["start"][:10], 0 if e["all_day"] else 1, e["start"], e["end"], e["calendar"], e["title"]))
    return {"from": frm.isoformat(), "to": to.isoformat(), "events": events, "sources": sources, "warnings": []}


def rpc_file_info(p):
    path = resolve_path(str(p.get("path", "")))
    if not path:
        raise RpcError("refused: no such file")
    return file_obj(path)


def rpc_file_get(p):
    path = resolve_path(str(p.get("path", "")))
    if not path:
        raise RpcError("refused: no such file")
    data, mime, kind = FILES[path]
    off = int(p.get("offset", 0))
    ln = min(int(p.get("length", 524288)), 524288)
    name = os.path.basename(path)
    if p.get("thumb") and kind == "image":
        return {"data_b64": base64.b64encode(data).decode(), "offset": 0, "size": len(data), "eof": True, "mime": "image/png", "name": name, "mtime": NOW0 - 3600, "thumb": True}
    chunk = data[off: off + ln]
    return {"data_b64": base64.b64encode(chunk).decode(), "offset": off, "size": len(data), "eof": off + len(chunk) >= len(data), "mime": mime, "name": name, "mtime": NOW0 - 3600}


def rpc_upload_begin(p):
    uid = hashlib.md5(f"{time.time()}{p.get('name')}".encode()).hexdigest()[:10]
    mutate(lambda st: st["uploads"].__setitem__(uid, {"name": p.get("name", "datei"), "size": p.get("size", 0), "got": 0}))
    return {"upload_id": uid}


def rpc_upload_chunk(p):
    raw = base64.b64decode(p.get("data_b64", ""))

    def f(st):
        u = st["uploads"].get(p.get("upload_id"))
        if not u:
            raise RpcError("unknown upload")
        u["got"] += len(raw)
        return u["got"]
    return {"received": mutate(f)}


def rpc_upload_end(p):
    def f(st):
        u = st["uploads"].pop(p.get("upload_id"), None)
        if not u:
            raise RpcError("unknown upload")
        path = f"/home/dev/.local/share/notifyd/uploads/2026-11-05/{u['name']}"
        st["sent"].append({"upload": {"name": u["name"], "size": u["got"], "path": path}})
        return {"path": path, "size": u["got"]}
    return mutate(f)


def rpc_hibernate(p):
    return {"mode": "dry-run", "candidates": [], "skipped": [], "closed": []}


def rpc_notices(p):
    return {}


# ---------------------------------------------------------------- routines (team:-Block)
# Steuerdatei routines_off: das Gateway ohne team:-Block (alle Routinen-RPCs antworten enabled: false).

def routines_enabled():
    return not os.path.exists(os.path.join(CTL, "routines_off"))


def rpc_routines(p):
    if not routines_enabled():
        return {"enabled": False, "routines": [], "system": []}
    data = fixture("routines")
    now = time.time()
    # Zeiten relativ zu jetzt, damit „nächster Lauf“ und „zuletzt“ im Test stimmen
    for r in data["routines"]:
        if r.get("next_run"):
            r["next_run"] = now + 3600 * 3
        if r.get("last"):
            r["last"]["at"] = now - 1800
    for t in data["system"]:
        if t.get("next"):
            t["next"] = now + 1800
        if t.get("last"):
            t["last"] = now - 7200
    st = load_state()
    for r in data["routines"]:
        ov = st.get("routines", {}).get(r["id"])
        if ov:
            r.update(ov)
    return data


def rpc_routine_run(p):
    if not routines_enabled():
        return {"enabled": False, "run": None}
    rid = str(p.get("id", ""))
    if not rid:
        raise RpcError("refused: unknown routine ''")
    if rid == "stellen":
        raise RpcError("stellen is a system timer (stellen-lauf.timer); systemd runs it")
    at = time.time()
    add_event("routine_run", {"id": rid, "at": at, "ok": None, "summary": "", "handoff": None})
    run = {"id": rid, "at": at, "ok": True, "summary": "Testlauf erledigt.", "handoff": "H-7"}
    def f(st):
        st.setdefault("routines", {}).setdefault(rid, {})["last"] = run
    mutate(f)
    add_event("routine_run", run)
    return {"run": run}


def rpc_routine_set(p):
    if not routines_enabled():
        return {"enabled": False, "routine": None}
    rid, enabled = str(p.get("id", "")), bool(p.get("enabled"))
    base = next((r for r in fixture("routines")["routines"] if r["id"] == rid), None)
    if base is None:
        raise RpcError(f"refused: unknown routine {rid!r}")
    def f(st):
        st.setdefault("routines", {}).setdefault(rid, {})["enabled"] = enabled
    mutate(f)
    base["enabled"] = enabled
    return {"routine": base}


def rpc_team_send(p):
    if not routines_enabled():
        return {"enabled": False}
    return {"key": "claude:c1:tmux-chief", "started": True}


def rpc_handoffs(p):
    if not routines_enabled():
        return {"enabled": False, "handoffs": []}
    return {"enabled": True, "handoffs": [{"id": "H-7", "from": "routine:morning-brief", "to": "chief", "request": "Morgen-Briefing",
                                           "state": "done", "key": K["idle"], "summary": "Testlauf erledigt.", "notify": "log"},
                                          {"id": "H-12", "from": "routine:stellen", "to": "jobs", "request": "Stellenlauf",
                                           "state": "failed", "key": None, "summary": "job-room.ch nicht erreichbar", "notify": "checkin"}]}


METHODS = {k[4:]: v for k, v in list(globals().items()) if k.startswith("rpc_") and k != "rpc_ask"}


def handle_rpc(o):
    rid, method, params = o.get("id"), o.get("method", ""), o.get("params") or {}
    try:
        logged = params
        if method == "usage_put" and len(json.dumps(params, ensure_ascii=False)) > 3500:
            # a long batch would be cut mid-JSON and vanish from rpcLog(): keep the first items that fit
            kept, size = [], 0
            for it in params.get("items") or []:
                size += len(json.dumps(it, ensure_ascii=False)) + 2
                if size > 3000:
                    break
                kept.append(it)
            logged = {"items": kept, "truncated": True}
        line = json.dumps({"ts": time.time(), "method": method, "params": logged}, ensure_ascii=False)[:4000] + "\n"
        for fn in ("rpc.jsonl", "rpc-all.jsonl"):
            with open(os.path.join(DIR, fn), "a") as f:
                f.write(line)
    except OSError:
        pass
    try:
        if method == "ask":
            res = rpc_ask(params, rid)
        elif method in METHODS:
            res = METHODS[method](params)
        else:
            raise RpcError(f"unknown rpc {method!r}")
        out({"type": "rpc_result", "id": rid, "ok": True, "result": res})
    except Swallowed:
        log(f"rpc {method} swallowed")
    except RpcError as e:
        out({"type": "rpc_result", "id": rid, "ok": False, "error": str(e)})
    except Exception as e:  # noqa
        log(f"rpc {method} crashed: {e!r}")
        out({"type": "rpc_result", "id": rid, "ok": False, "error": f"internal error: {e}"})


# ---------------------------------------------------------------- live events

def trigger(name):
    if name == "finish_busy":
        def f(st):
            st["overrides"].setdefault(K["busy"], {}).update(state="idle", last_message="Die Benchmarks sind durch: 12 % schneller als vorher.", last_activity=time.time())
        mutate(f)
        add_event("session_state", {"session": find_session(K["busy"]), "prev_state": "busy", "reason": "hook:Stop", "origin": "user"})
    elif name == "new_input":
        def f(st):
            st["overrides"].setdefault(K["idle"], {}).update(state="needs_input", last_message="Darf ich die alte Route loeschen?", last_activity=time.time())
        mutate(f)
        add_event("session_state", {"session": find_session(K["idle"]), "prev_state": "idle", "reason": "hook:Notification",
                                     "message": "Darf ich die alte Route loeschen?"})
    elif name == "notice":
        add_event("notice", {"title": "Backup braucht neuen Login", "text": "Der naechtliche Backup-Job meldet: Anmeldung abgelaufen. Mehr Infos unter https://example.com/backup", "source": "backup", "tag": "backup"})
    elif name == "jarvis_say":  # the chief writes a result into the Jarvis chat on its own (team MCP jarvis_say)
        add_event("notice", {"kind": "jarvis_say", "title": "Zugverbindung Hamburg", "source": "chief", "tag": "jarvis-say-1",
                             "text": "Der ICE um 9:28 ab München passt, Ankunft 15:31. Soll ich buchen?"})
    elif name == "rueckfrage":  # an agent's question while the user is away (~/.agents/bin/rueckfrage neu)
        add_event("notice", {"title": "Rückfrage R1 · relay-ios",
                             "text": "Soll ich die alte Route löschen?\nKontext: Die Route wird seit 2024 nicht mehr genutzt.\nEmpfehlung: ja",
                             "source": "relay-ios", "tag": "rueckfrage:relay-ios:R1"})
    elif name == "rueckfrage_pc":  # the question R1 answered at the PC (`rueckfrage antworten` -> notifyd phone resolve)
        mutate(lambda st: st.setdefault("rueckfragen", {}).__setitem__("rueckfrage:relay-ios:R1", "nein, behalten"))
        add_event("rueckfrage_resolved", {"tag": "rueckfrage:relay-ios:R1", "answer": "nein, behalten", "source": "desktop", "at": time.time()})
    elif name == "send_request":
        add_event("send_request", {"request_id": "req-1", "kind": "mail", "executor": "desktop", "text": "Hallo Frau Muster,\n\nanbei die Rechnung.", "summary": "E-Mail an frau@example.com senden", "requested_by": "Jarvis", "expires_at": time.time() + 3600})
    elif name in ("phone_command", "phone_command_2"):  # Telefonzugriff: ein Agent fragt Geräteinfos
        add_event("phone_command", {"request_id": "pc-2" if name.endswith("_2") else "pc-1", "command": "device_info",
                                    "args": {}, "requested_by": "Jarvis", "reason": "Akkustand prüfen",
                                    "needs_confirm": False, "expires_at": time.time() + 600})
    elif name == "cloud":
        out({"type": "cloud_sessions", **cloud_payload()})
    elif name == "desktop_sleep":
        add_event("desktop_sleep", {"at": time.time()})
    elif name == "location":
        add_event("location_request", {"request_id": "loc-1", "reason": "Testanfrage", "expires_at": time.time() + 600})
    elif name == "routine_run":  # ein Lauf einer Routine endet (Team eingerichtet)
        add_event("routine_run", {"id": "week-review", "at": time.time(), "ok": False, "summary": "Zusammenfassung fehlgeschlagen: kein Verlauf.", "handoff": None})
    elif name in ("pc_detach", "pc_attach"):  # ein Terminal am PC schließt oder öffnet die Sitzung (Ereignis pc_attached, nicht persistent)
        on = name == "pc_attach"

        def f(st):
            st["overrides"].setdefault(K["pc"], {}).update(pc_attached=on)
        mutate(f)
        add_event("pc_attached", {"session_key": K["pc"], "pc_attached": on}, persist=False)
    elif name == "late_reply":  # eine Antwort, die kam, während das Handy getrennt war (Nachladen nach dem Wiederverbinden)
        def f(st):
            arr = st["extra_msgs"].setdefault(K["idle"], [])
            m = tmsg(1000 + len(arr), "assistant", "Antwort nach der Trennung: die zwei Dateien sind gedreht und abgelegt.")
            arr.append(m)
            st["overrides"].setdefault(K["idle"], {}).update(last_message=m["text"], last_activity=time.time())
            return m
        emit_append(K["idle"], [mutate(f)])
    elif name == "desk_to_tmux":  # am PC beendet und mit `claude --resume` in tmux neu geöffnet: Senden geht wieder
        def f(st):
            st["overrides"].setdefault(K["desk"], {}).update(tmux_session="c1-webapp-desk", attachable=True, pc_attached=True)
        mutate(f)
        add_event("session_state", {"session": find_session(K["desk"]), "prev_state": "idle", "reason": "monitor"})
    elif name == "end_session":
        def f(st):
            st["overrides"].setdefault(K["asks"], {}).update(alive=False, state="exited", tmux_session=None)
        mutate(f)
        add_event("session_ended", {"session_key": K["asks"], "session": find_session(K["asks"]), "by_user": False})


def watcher():
    while True:
        time.sleep(0.5)
        try:
            names = os.listdir(CTL)
        except OSError:
            continue
        if "offline" in names or "kick" in names:
            if "kick" in names:
                try:
                    os.remove(os.path.join(CTL, "kick"))
                except OSError:
                    pass
            log("cut by control file")
            os._exit(3)
        for n in names:
            if n.startswith("trigger_"):
                try:
                    os.remove(os.path.join(CTL, n))
                except OSError:
                    continue
                log("trigger " + n)
                trigger(n[8:])


def main():
    if os.path.exists(os.path.join(CTL, "offline")):
        sys.stderr.write("mock gateway offline\n")
        sys.exit(3)
    log(f"start cmd={os.environ.get('SSH_ORIGINAL_COMMAND')}")
    cmd = os.environ.get("SSH_ORIGINAL_COMMAND", "serve").split()
    if cmd and cmd[0] != "serve":
        sys.stderr.write(f"mock: only serve is supported, got {cmd[0]}\n")
        sys.exit(1)
    line = sys.stdin.readline()
    if not line:
        return
    hello = json.loads(line)
    since = int(hello.get("since_seq", 0))
    pinned = hello.get("pinned", [])
    log(f"hello since={since} pinned={len(pinned)} client={hello.get('client')}")
    st = load_state()
    for ev in st["events"]:
        if ev["seq"] > since:
            out({**ev, "replay": True})
    sess = current_sessions()
    st = load_state()
    out({"type": "hello_ok", "seq": st["seq"], "server_version": 2, "sessions": sess, "accounts": ACCOUNTS,
         "config": {"avatars": {}, "voice": "local", "ask_once": True, "ask_ack": True}, "app": None})
    threading.Thread(target=watcher, daemon=True).start()
    out({"type": "cloud_sessions", **cloud_payload()})

    for raw in sys.stdin:
        raw = raw.strip()
        if not raw:
            continue
        try:
            o = json.loads(raw)
        except ValueError:
            continue
        if o.get("type") == "rpc":
            threading.Thread(target=handle_rpc, args=(o,), daemon=True).start()
    log("stdin closed")


if __name__ == "__main__":
    main()
