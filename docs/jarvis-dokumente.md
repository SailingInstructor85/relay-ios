# Jarvis gibt Dokumente im Chat mit

Seit 0.4.16 (Martin, 30.11.2026). Anlass: Unterwegs zur Werkstatt fehlte der Kostenvoranschlag als PDF. Eine Datei,
die ein Agent am PC über die Claude-App verschickt, landet dort und nicht in Relay.

## Was die App tut

Nennt eine Antwort im Jarvis-Chat eine Datei vom PC mit vollem Pfad, steht die Datei unter der Antwort als Marke
(Symbol oder Vorschaubild, Name, Größe). Das gilt für Antworten auf eine Frage genauso wie für Rückmeldungen, die
der Chief von sich aus schreibt.

- Antippen öffnet die Vorschau: PDF, Bild mit Zoom, Text, Markdown, alles andere über die Vorschau von iOS.
- In der Vorschau oben rechts: Teilen (an jede App, AirDrop, Drucken) und „Teilen oder sichern“ (in Dateien ablegen).
- Langes Drücken auf die Marke: Teilen, Sichern, Pfad kopieren.
- Ein Markdown-Link auf eine Datei ist zusätzlich im Text antippbar und öffnet dieselbe Vorschau.

Die Datei wird erst beim Öffnen vom PC geladen (höchstens 100 MB). Was einmal geladen ist, öffnet sich danach auch
ohne Verbindung, solange iOS den Zwischenspeicher der App nicht geleert hat. Eine Marke, die einmal bestätigt war,
bleibt auch ohne Verbindung stehen.

## Wie Jarvis eine Datei mitgibt

Es gibt kein eigenes Werkzeug und keinen eigenen Aufruf. Der Pfad im Antworttext genügt, in einer dieser Formen:

| Form | Beispiel |
|---|---|
| Markdown-Link | `[Kostenvoranschlag](~/Dokumente/Auto/kva.pdf)` |
| Markdown-Link, Pfad mit Leerzeichen | `[Kostenvoranschlag](<~/Dokumente/Mein Auto/kva.pdf>)` |
| Pfad in Code-Zeichen (Leerzeichen erlaubt) | `` `/home/martin/Dokumente/Mein Auto/kva.pdf` `` |
| Pfad frei im Satz (ohne Leerzeichen) | `~/Dokumente/Auto/kva.pdf` |

Am saubersten ist der Markdown-Link: Im Chat steht dann der Name statt des Pfads, und die Stimme liest nur den Namen.
Bei einem Pfad in Code-Zeichen oder frei im Satz liest die Stimme den Dateinamen.

Pfade in Codeblöcken (drei Backticks) zählen nicht, damit die Ausgabe eines Befehls keine Marken erzeugt. In
Code-Zeichen muss der Pfad allein stehen, ein Befehl mit einem Pfad darin ist kein Dokument. Je Antwort gibt es
höchstens sechs Marken.

## Was herausgegeben wird

Zwei Stufen, beide müssen zustimmen:

1. Die App erkennt nur Dateien aus dem Home (`~/…` oder `/home/<name>/…`) mit Dateiendung. Nichts aus versteckten
   Ordnern (alles, was mit einem Punkt beginnt, also auch `.ssh`, `.config`, `.local`), keine Schlüssel- und
   Tresordateien (`.pem`, `.key`, `.kdbx`, `.env`, `.gpg` und ähnliche, `id_…`) und keine Datei, deren Name nach
   Zugangsdaten klingt („Passwort“, „Kennwort“, „Zugangsdaten“, „credential“, „secret“). Für so einen Pfad fragt die
   App den PC gar nicht erst. Logik: `JarvisFiles` in RelayCore, Tests `JarvisFilesTests`.
2. Das Gateway prüft jeden Abruf selbst (`file_info`, `file_get`): nur echte Dateien des Nutzers, seine eigene
   Sperrliste für Schlüssel, Browserprofile und Zugangsdaten gilt unverändert.

Eine Marke erscheint nur, wenn das Gateway die Datei bestätigt. Ein Pfad, den es nicht gibt (Tippfehler, verschobene
Datei), bleibt einfach Text. Unbekannte Pfade schlägt die App nur für die 20 jüngsten Antworten nach.

## Was am PC noch fehlt

Am Gateway nichts: Die App nutzt `file_info` und `file_get`, die es für den Sitzungs-Chat schon gibt.

Verlässlich wird es erst, wenn Jarvis und der Chief wissen, dass sie Dateien so mitgeben können. Agenten nennen
Dateien oft von selbst mit vollem Pfad, dann klappt es schon jetzt. Für den Prompt am PC (Jarvis und Chief) dieser Satz:

> Soll Martin eine Datei vom PC am Handy bekommen (PDF, Bild, Notiz), schreib sie als Markdown-Link mit vollem Pfad in
> deine Antwort, zum Beispiel `[Kostenvoranschlag](<~/Dokumente/Auto/kva.pdf>)`. Relay zeigt sie dann unter der
> Antwort als antippbare Datei mit Vorschau und Teilen. Nur Dateien aus dem Home, nichts aus versteckten Ordnern,
> nichts mit Zugangsdaten. Prüf vorher, dass es die Datei gibt.

Der Prompt liegt am PC und gehört nicht zu diesem Repo, er ist mit diesem Bau nicht geändert.

## Stand

Geprüft wird im Simulator der CI (UI-Test `JarvisTests.test33_JarvisGivesDocument` gegen das Mock-Gateway). Am iPhone
mit einem echten PDF aus `~/Dokumente` noch nicht ausprobiert.
