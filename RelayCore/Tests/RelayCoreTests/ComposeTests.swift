import XCTest
@testable import RelayCore

final class ComposeTests: XCTestCase {
    private func q(_ text: String, _ header: String, multi: Bool, _ labels: String...) -> Question {
        Question(text: text, header: header, options: labels.map { QOption(label: $0, description: "") }, multi: multi, count: 1, questions: [])
    }
    private func form(_ qs: Question...) -> Question {
        Question(text: qs[0].text, header: qs[0].header, options: qs[0].options, multi: qs[0].multi, count: qs.count, questions: qs)
    }
    private func k(_ names: String...) -> [Step] { names.map { .key($0) } }

    func testOneTapUsable() {
        let one = q("Which color?", "Color", multi: false, "Red", "Green", "Blue")
        XCTAssertTrue(AnswerKeys.usable(one))
        XCTAssertFalse(AnswerKeys.usable(Question(text: "x", header: "", options: one.options, multi: true, count: 1, questions: [])))
        XCTAssertFalse(AnswerKeys.usable(Question(text: "x", header: "", options: one.options, multi: false, count: 2, questions: [])))
        XCTAssertFalse(AnswerKeys.usable(nil))
        XCTAssertEqual(AnswerKeys.option(1), ["2"])
    }

    func testSendParamsNameTheQuestion() {
        let p = AnswerKeys.sendParams(key: "claude:c1:s1", index: 1, question: "Which color?")
        XCTAssertEqual(p.str("key"), "claude:c1:s1")
        XCTAssertEqual(p["keys"].array, ["2"])
        XCTAssertTrue(p.flag("force"))
        XCTAssertEqual(p.str("expect_question"), "Which color?")
        XCTAssertEqual(AnswerKeys.declineParams(key: "k", question: q("Q?", "", multi: false, "a"))["keys"].array, ["Escape"])
    }

    func testFormNeedsEveryQuestion() {
        let one = q("Which color?", "Color", multi: false, "Red", "Green")
        XCTAssertFalse(AnswerKeys.formUsable(one))
        XCTAssertTrue(AnswerKeys.formUsable(form(one)))
        let two = form(q("A?", "A", multi: false, "S", "M"), q("B?", "B", multi: true, "Ham"))
        XCTAssertTrue(AnswerKeys.formUsable(two))
        let cut = Question(text: two.text, header: "", options: two.options, multi: false, count: 2, questions: [two.questions[0]])
        XCTAssertFalse(AnswerKeys.formUsable(cut))
    }

    func testFormWithMultiFreeTextAndSingle() {
        let fruits = q("Which fruits?", "Fruit", multi: true, "Apple", "Pear", "Plum")
        let size = q("Which size?", "Size", multi: false, "Small", "Large")
        let drink = q("Which drink?", "Drink", multi: false, "Tea", "Coffee")
        let steps = AnswerKeys.steps([fruits, size, drink], [Pick(options: [2, 0], other: "Fig"), Pick(options: [1]), Pick(other: " Mate ")])
        XCTAssertEqual(steps, k("1", "3", "Down", "Down", "Down") + [.text("Fig")] + k("Down", "Enter", "2", "3") + [.text("Mate")] + k("Enter", "1"))
    }

    func testMultiAloneAndUnanswered() {
        let colors = q("Which colors?", "Colors", multi: true, "Red", "Green", "Blue")
        XCTAssertEqual(AnswerKeys.steps([colors], [Pick(options: [1, 2])]), k("2", "3", "Down", "Down", "Down", "Down", "Enter", "1"))
        XCTAssertEqual(AnswerKeys.steps([colors], [Pick(other: "Gold")]), k("Down", "Down", "Down") + [.text("Gold")] + k("Down", "Enter", "1"))
        XCTAssertNil(AnswerKeys.steps([colors], [Pick()]))
        let single = q("Which?", "", multi: false, "a", "b")
        XCTAssertEqual(AnswerKeys.steps([single], [Pick(other: "x")]), k("3") + [.text("x")] + k("Enter"))
        XCTAssertEqual(AnswerKeys.steps([single], [Pick(options: [1])]), k("2"))
        let p = AnswerKeys.stepsParams(key: "k", question: form(single), picks: [Pick(options: [0])])!
        XCTAssertEqual(p["steps"].array, ["1"])
        XCTAssertEqual(p.str("expect_question"), "Which?")
    }

    func testPick() {
        XCTAssertEqual(Pick().choose(1, multi: true).choose(2, multi: true).choose(1, multi: true).options, [2])
        XCTAssertEqual(Pick(options: [0]).choose(1, multi: false).options, [1])
        XCTAssertEqual(Pick(options: [0]).typing(multi: false), Pick(other: ""))
        XCTAssertEqual(Pick(options: [0]).typing(multi: true), Pick(options: [0], other: ""))
        XCTAssertEqual(Pick(other: "x").typing(multi: false).other, nil)
    }

    func testSlashChipsAndCatalog() {
        XCTAssertEqual(SlashChips.parse("/a  /b\n/c"), ["/a", "/b", "/c"])
        XCTAssertEqual(SlashChips.parse("  "), [])
        let all = SlashCatalog.forTool("claude", user: ["/compact", "/mine"])
        XCTAssertEqual(all.first, "/compact")
        XCTAssertEqual(all.filter { $0 == "/compact" }.count, 1)
        XCTAssertEqual(SlashCatalog.matches(all, "/co"), ["/compact", "/context", "/cost", "/config"])
        XCTAssertEqual(SlashCatalog.matches(all, "/model"), [])
        XCTAssertEqual(SlashCatalog.matches(all, "/model x"), [])
        XCTAssertEqual(SlashCatalog.matches(all, "hello"), [])
        XCTAssertEqual(SlashCatalog.matches(all, "/").count, 10)
    }

    func testQuickReplies() {
        XCTAssertEqual(QuickReplies.parse("Weiter|Ja|Status?"), ["Weiter", "Ja", "Status?"])
        XCTAssertEqual(QuickReplies.parse(" a | |a|b "), ["a", "b"])
        XCTAssertEqual(QuickReplies.parse((1...12).map(String.init).joined(separator: "|")).count, 8)
    }

    func testOutboxLogic() {
        XCTAssertEqual(OutboxLogic.wait(0), 20)
        XCTAssertEqual(OutboxLogic.wait(1), 40)
        XCTAssertEqual(OutboxLogic.wait(4), 300)
        XCTAssertEqual(OutboxLogic.wait(40), 300)
        XCTAssertFalse(OutboxLogic.retries(RelayError("session gone", remote: true)))
        XCTAssertTrue(OutboxLogic.retries(RelayError("send: Zeitüberschreitung")))
        XCTAssertTrue(OutboxLogic.retries(URLError(.timedOut)))
        XCTAssertTrue(OutboxLogic.isBusyRefusal("session is busy, use force"))
        XCTAssertFalse(OutboxLogic.isBusyRefusal("not found"))
    }

    func testOutboxStoreAndSweep() {
        let a = OutItem(id: "a", key: "claude:c1:s", text: "hallo", at: 1, state: .sending, tries: 1)
        let b = OutItem(id: "b", key: "claude:c1:s", text: "fertig", at: 2, state: .delivered, doneAt: 100)
        let c = OutItem(id: "c", key: "claude:c1:s", text: "nein", at: 3, state: .failed, error: "refused: x", force: true)
        let back = OutboxLogic.decode(OutboxLogic.encode([a, b, c]))
        XCTAssertEqual(back.count, 3)
        XCTAssertEqual(back[2].error, "refused: x")
        XCTAssertTrue(back[2].force)
        let restored = OutboxLogic.restored(back)
        XCTAssertEqual(restored.map(\.id), ["a", "c"])
        XCTAssertEqual(restored[0].state, .queued)
        XCTAssertEqual(OutboxLogic.next(restored)?.id, "a")
        XCTAssertEqual(OutboxLogic.sweep([a, b], seen: ["fertig "], now: 101).map(\.id), ["a"])
        XCTAssertEqual(OutboxLogic.sweep([a, b], seen: [], now: 101).map(\.id), ["a", "b"])
        XCTAssertEqual(OutboxLogic.sweep([a, b], seen: [], now: 100 + 601).map(\.id), ["a"])
        XCTAssertEqual(OutboxLogic.decode(Data("kaputt".utf8)), [])
        XCTAssertEqual(OutboxLogic.status(a, connected: false, network: true), "sendet…")
        XCTAssertEqual(OutboxLogic.status(OutItem(id: "q", key: "k", text: "t", at: 0), connected: false, network: true), "wartet auf Verbindung")
        XCTAssertEqual(OutboxLogic.status(c, connected: true, network: true), "Nicht gesendet: refused: x")
    }

    func testPhotoBatch() {
        XCTAssertEqual(PhotoBatch.name(video: false, stamp: 17, index: 0, count: 1, ext: "JPEG"), "foto-17.jpeg")
        XCTAssertEqual(PhotoBatch.name(video: false, stamp: 17, index: 1, count: 3, ext: "jpg"), "foto-17-2.jpg")
        XCTAssertEqual(PhotoBatch.name(video: true, stamp: 17, index: 2, count: 3, ext: ""), "video-17-3.mov")
        XCTAssertEqual(PhotoBatch.uploadTitle(photos: 1, videos: 0), "1 Foto hochladen")
        XCTAssertEqual(PhotoBatch.uploadTitle(photos: 3, videos: 0), "3 Fotos hochladen")
        XCTAssertEqual(PhotoBatch.uploadTitle(photos: 0, videos: 2), "2 Videos hochladen")
        XCTAssertEqual(PhotoBatch.uploadTitle(photos: 2, videos: 1), "3 Anhänge hochladen")
        XCTAssertEqual(PhotoBatch.progress(index: 1, count: 5, name: "x", fraction: 0.4), "Lade 2 von 5 hoch… 40 %")
        XCTAssertEqual(PhotoBatch.progress(index: 0, count: 1, name: "foto-1.jpg", fraction: nil), "Lade foto-1.jpg hoch…")
        XCTAssertEqual(PhotoBatch.progress(index: 0, count: 2, name: "x", fraction: 1.7), "Lade 1 von 2 hoch… 100 %")
        XCTAssertEqual(PhotoBatch.appendPaths("", ["/a.jpg", "/b.jpg"]), "/a.jpg\n/b.jpg\n")
        XCTAssertEqual(PhotoBatch.appendPaths("Schau mal \n", ["/a.jpg"]), "Schau mal\n/a.jpg\n")
        XCTAssertEqual(PhotoBatch.appendPaths("bleibt", []), "bleibt")
        XCTAssertEqual(PhotoBatch.failure(done: 0, count: 3, message: "weg"), "weg")
        XCTAssertEqual(PhotoBatch.failure(done: 2, count: 3, message: "weg"), "2 von 3 hochgeladen, dann: weg. Der Rest bleibt in der Auswahl.")
    }

    func testAttach() {
        XCTAssertTrue(Attach.isImage("IMG.JPG"))
        XCTAssertTrue(Attach.isImage("x", mime: "image/png"))
        XCTAssertFalse(Attach.isImage("a.pdf"))
        XCTAssertTrue(Attach.isVideo("clip.MOV"))
        XCTAssertTrue(Attach.needsResize(name: "p.jpg", width: 4000, height: 3000))
        XCTAssertFalse(Attach.needsResize(name: "p.jpg", width: 2048, height: 1000))
        XCTAssertFalse(Attach.needsResize(name: "anim.gif", width: 4000, height: 3000))
        XCTAssertFalse(Attach.needsResize(name: "v.mp4", width: 4000, height: 3000))
        XCTAssertTrue(Attach.targetSize(4000, 3000) == (2048, 1536))
        XCTAssertTrue(Attach.targetSize(3000, 4000) == (1536, 2048))
        XCTAssertTrue(Attach.targetSize(1000, 500) == (1000, 500))
        XCTAssertEqual(Attach.jpegName("IMG_1.heic"), "IMG_1.jpg")
        XCTAssertEqual(Attach.jpegName("noext"), "noext.jpg")
        XCTAssertEqual(Attach.body("look", ["/p/a.png", "/p/b.pdf"]), "look\n\n/p/a.png\n/p/b.pdf")
        XCTAssertEqual(Attach.body("  ", ["/p/a.png"]), "/p/a.png")
    }

    func testRunning() {
        let o: JSON = ["running": [["id": "t1", "kind": "agent", "label": "Prüfer", "since": 100, "activity": "Edit a.py"],
                                    ["id": "b7", "kind": "shell", "background": true], ["id": "x", "kind": "monitor"]],
                       "status": ["verb": "Computing", "elapsed": "4m 49s", "tokens": "↓ 7.3k tokens"]]
        let l = RunningItem.list(from: o)
        XCTAssertEqual(l.map(\.id), ["t1", "b7", "x"])
        XCTAssertEqual(l[1].label, "Aufgabe")
        XCTAssertEqual(RunningText.summary(l), "1 Agent, 1 Shell, 1 Aufgabe")
        XCTAssertEqual(l.map { RunningText.what($0) }, ["Subagent", "Hintergrund-Shell", "Monitor"])
        XCTAssertEqual(RunningText.info(LiveStatus.from(o)), "(4m 49s · ↓ 7.3k tokens)")
        XCTAssertEqual(RunningText.info(nil), "")
        XCTAssertNil(LiveStatus.from([:]))
        XCTAssertTrue(RunningItem.list(from: [:]).isEmpty)
        XCTAssertEqual(RunningText.elapsed(since: 1000, now: 1002), "jetzt")
        XCTAssertEqual(RunningText.elapsed(since: 1000, now: 1045), "45 s")
        XCTAssertEqual(RunningText.elapsed(since: 1000, now: 1200), "3 min")
        XCTAssertEqual(RunningText.elapsed(since: 1000, now: 4900), "1 h 5 min")
        XCTAssertEqual(RunningText.elapsed(since: 0, now: 1000), "")
        XCTAssertEqual(RunningText.freshPreview("Hier ist der Plan: Parser bauen", lastReply: "Hier ist der Plan: Parser bauen, dann testen"), "")
        XCTAssertEqual(RunningText.freshPreview("Hier ist der Plan", lastReply: "Etwas anderes"), "Hier ist der Plan")
    }

    func testTitleMaxWidth() {
        // iPhone hochkant: der Titel bleibt schmaler als der Platz zwischen Zurück-Knopf und Knopfgruppe
        XCTAssertEqual(ChatHeader.titleMaxWidth(screenWidth: 393, hasNext: false), 177)
        XCTAssertEqual(ChatHeader.titleMaxWidth(screenWidth: 393, hasNext: true), 129)
        XCTAssertLessThan(ChatHeader.titleMaxWidth(screenWidth: 393, hasNext: true), 190)
        // schmales Gerät: Mindestbreite, quer: Obergrenze
        XCTAssertEqual(ChatHeader.titleMaxWidth(screenWidth: 320, hasNext: true), 96)
        XCTAssertEqual(ChatHeader.titleMaxWidth(screenWidth: 852, hasNext: true), 260)
    }

    func testChatHeader() {
        XCTAssertEqual(ChatHeader.shortPath("/home/martin/relay"), "~/relay")
        XCTAssertEqual(ChatHeader.shortPath("/home/martin"), "~")
        XCTAssertEqual(ChatHeader.shortPath("/tmp/x"), "/tmp/x")
        XCTAssertEqual(ChatHeader.subtitle(model: "claude-opus-5-5", effort: "low", tool: "claude", cwd: "/home/martin/relay", tokens: 120_000),
                       "opus 5.5 · low effort · Claude · ~/relay · 120k ctx")
        XCTAssertEqual(ChatHeader.subtitle(model: "", effort: "", tool: "codex", cwd: "", tokens: nil), "Codex")
    }

    func testChatHeaderAgent() {
        // der Agent steht als eigene Marke im Kopf, der Rest des Untertitels kommt ohne ihn aus
        XCTAssertEqual(ChatHeader.details(model: "claude-opus-5-5", effort: "low", cwd: "/home/martin/relay", tokens: 120_000),
                       "opus 5.5 · low effort · ~/relay · 120k ctx")
        XCTAssertEqual(ChatHeader.details(model: "", effort: "", cwd: "", tokens: nil), "")
        XCTAssertEqual(ChatHeader.details(model: "", effort: "", cwd: "/home/martin/x", tokens: 0), "~/x")
        XCTAssertEqual(ChatHeader.agentLabel("claude"), "Agent: Claude")
        XCTAssertEqual(ChatHeader.agentLabel("codex"), "Agent: Codex")
        XCTAssertEqual(ChatHeader.agentLabel("agy"), "Agent: Antigravity")
        XCTAssertEqual(ChatHeader.agentLabel(""), "")
        XCTAssertEqual(ChatHeader.agentLine(tool: "codex", alias: "x1"), "Agent: Codex · Konto x1")
        XCTAssertEqual(ChatHeader.agentLine(tool: "claude", alias: ""), "Agent: Claude")
        XCTAssertEqual(ChatHeader.agentLine(tool: "", alias: "c1"), "Konto c1")
    }

    func testSendWhileDictating() {
        XCTAssertTrue(DictationSend.canSend(input: "", listening: true, sending: false, hasSession: true))
        XCTAssertTrue(DictationSend.canSend(input: " hi ", listening: false, sending: false, hasSession: true))
        XCTAssertFalse(DictationSend.canSend(input: "  ", listening: false, sending: false, hasSession: true))
        XCTAssertFalse(DictationSend.canSend(input: "hi", listening: true, sending: true, hasSession: true))
        XCTAssertFalse(DictationSend.canSend(input: "hi", listening: true, sending: false, hasSession: false))
        XCTAssertEqual(DictationSend.grace, 2, accuracy: 0.001)
        XCTAssertGreaterThan(DictationSend.stuckAfter, 15)  // longer than the clean-up's own limit
    }

    func testAfterDictation() {
        XCTAssertEqual(DictationSend.afterDictation(field: " Foto dazu ", failure: nil), .send("Foto dazu"))
        XCTAssertEqual(DictationSend.afterDictation(field: "Foto", failure: "Mikro weg"), .send("Foto"))
        XCTAssertEqual(DictationSend.afterDictation(field: "  ", failure: nil), .nothing("Nichts verstanden, nichts gesendet."))
        XCTAssertEqual(DictationSend.afterDictation(field: "", failure: "Spracherkennung ist nicht verfügbar."),
                       .nothing("Nicht gesendet: Spracherkennung ist nicht verfügbar."))
    }

    func testRefusedOutboxStatus() {
        let busy = OutItem(id: "1", key: "k", text: "hi", at: 0, state: .failed, error: "session is busy")
        XCTAssertEqual(OutboxLogic.status(busy, connected: true, network: true), "Nicht gesendet: die Sitzung arbeitet gerade")
        XCTAssertTrue(OutboxLogic.isBusyRefusal(busy.error ?? ""))
        let other = OutItem(id: "2", key: "k", text: "hi", at: 0, state: .failed, error: "not sent: a Yes/No dialog is open")
        XCTAssertEqual(OutboxLogic.status(other, connected: true, network: true), "Nicht gesendet: a Yes/No dialog is open")
        // a refused message stays on disk and in the chat; only delivered ones are swept
        XCTAssertEqual(OutboxLogic.sweep([busy], seen: ["hi"], now: 1e9).count, 1)
        XCTAssertEqual(OutboxLogic.restored([busy]).first?.state, .failed)
        // "Trotzdem senden": queued with force under a fresh client_id; a queued one keeps its id
        let again = OutboxLogic.retried(busy, force: true, newId: "n")
        XCTAssertEqual(again.id, "n"); XCTAssertEqual(again.state, .queued); XCTAssertTrue(again.force); XCTAssertNil(again.error)
        XCTAssertEqual(again.text, "hi"); XCTAssertEqual(again.key, "k")
        let queued = OutItem(id: "3", key: "k", text: "x", at: 0, state: .queued, force: false)
        XCTAssertEqual(OutboxLogic.retried(queued, force: nil, newId: "n").id, "3")
        XCTAssertFalse(OutboxLogic.retried(queued, force: nil, newId: "n").force)
    }
}

final class DeskTerminalTests: XCTestCase {
    func testRefusalIsRecognisedAndKept() {
        let msg = "this session is open in a Desktop terminal outside tmux: reply there, or close it there and send again from the phone (it then resumes here)"
        XCTAssertTrue(DeskTerminal.isRefusal(msg))
        XCTAssertFalse(DeskTerminal.isRefusal("session is busy"))
        XCTAssertFalse(OutboxLogic.isBusyRefusal(msg))
        let i = OutItem(id: "1", key: "k", text: "hallo", at: 1, state: .failed, error: msg)
        XCTAssertEqual(OutboxLogic.status(i, connected: true, network: true), DeskTerminal.statusText)
        let again = OutboxLogic.retried(i, force: nil, newId: "2")
        XCTAssertEqual(again.id, "2")
        XCTAssertEqual(again.state, .queued)
        XCTAssertEqual(OutboxLogic.decode(OutboxLogic.encode([again])), [again])  // survives the disk
        // Der Umzug vom Handy aus ist seit 0.3.16 entfernt: ein alter Eintrag mit `move` auf der Platte wird ohne gelesen
        // und nie wieder mit `move` gesendet.
        let old = Data(#"[{"id":"9","key":"k","text":"alt","at":1,"state":"queued","move":true}]"#.utf8)
        let read = OutboxLogic.decode(old)
        XCTAssertEqual(read.map(\.id), ["9"])
        XCTAssertFalse(String(decoding: OutboxLogic.encode(read), as: UTF8.self).contains("move"))
    }
}

final class WindDownTests: XCTestCase {
    private func session(_ key: String, state: String = "idle", alive: Bool = true, tmux: String? = "c1-x-1", tool: String = "claude",
                         attachable: Bool = true, background: Bool = false, last: Double = 1) -> Session {
        Session.from(.obj(["key": .string(key), "tool": .string(tool), "state": .string(state), "alive": .bool(alive),
                           "attachable": .bool(attachable), "tmux_session": tmux.map { .string($0) }, "background": .bool(background),
                           "last_activity": .number(last), "title": .string("T " + key)]))!
    }

    func testEligibility() {
        XCTAssertTrue(WindDown.eligibility(session("claude:c1:a")).selectable)
        XCTAssertEqual(WindDown.eligibility(session("claude:c1:a")).note, "")
        XCTAssertEqual(WindDown.eligibility(session("claude:c1:b", state: "busy")).note, "arbeitet gerade, das Ende der Runde wird abgewartet")
        let desk = WindDown.eligibility(session("claude:c1:c", tmux: nil, attachable: false))
        XCTAssertTrue(desk.selectable)
        XCTAssertTrue(desk.note.contains("ohne tmux"))
        XCTAssertFalse(WindDown.eligibility(session("codex:x1:d", tmux: nil, tool: "codex", attachable: false)).selectable)
        XCTAssertFalse(WindDown.eligibility(session("claude:c1:e", state: "exited", alive: false, tmux: nil)).selectable)
        XCTAssertFalse(WindDown.eligibility(session("claude:c1:f", background: true)).selectable)
        XCTAssertFalse(WindDown.eligibility(session("claude:c1:tmux-x", tmux: "x")).selectable)  // placeholder
    }

    func testCandidatesOrderAndPreselection() {
        let busy = session("claude:c1:busy", state: "busy", last: 9), idle = session("claude:c1:idle", last: 5)
        let codexDesk = session("codex:x1:d", tmux: nil, tool: "codex", attachable: false, last: 7)
        let gone = session("claude:c1:gone", state: "exited", alive: false, tmux: nil, last: 8)
        let list = WindDown.candidates([gone, busy, codexDesk, idle])
        XCTAssertEqual(list.map(\.key), ["claude:c1:idle", "claude:c1:busy", "codex:x1:d"])
        XCTAssertEqual(WindDown.preselected(list), ["claude:c1:idle", "claude:c1:busy"])
        XCTAssertEqual(WindDown.confirmTitle(2), "2 Sitzungen beenden?")
        XCTAssertEqual(WindDown.buttonTitle(1), "Sitzung beenden")
    }

    func testStatusEventsAndSummary() {
        let status: JSON = ["job": "j1", "done": false, "items": [["key": "claude:c1:a", "title": "A", "phase": "writing"],
                                                                    ["key": "claude:c1:b", "title": "B", "phase": "queued"]]]
        var items = WindDown.items(in: status)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].statusLine, "schreibt Übergabe")
        XCTAssertFalse(WindDown.allDone(items))
        items = WindDown.apply(["type": "wind_down", "job": "j1", "key": "claude:c1:a", "phase": "closed", "handover": "~/x/Notiz.md"], to: items)
        items = WindDown.apply(["type": "wind_down", "job": "j1", "key": "claude:c1:b", "phase": "timeout", "detail": "nach 600 s"], to: items)
        XCTAssertTrue(WindDown.allDone(items))
        XCTAssertEqual(items[0].statusLine, "beendet · Übergabe: ~/x/Notiz.md")
        XCTAssertEqual(items[0].title, "A")  // the event carried no title: kept
        let s = WindDown.summary(items)
        XCTAssertTrue(s.hasPrefix("1 von 2 Sitzungen sauber beendet."))
        XCTAssertTrue(s.contains("• A: ~/x/Notiz.md"))
        XCTAssertTrue(s.contains("• B: nicht sauber beendet (Frist abgelaufen) (nach 600 s)"))
        XCTAssertEqual(WindDown.summary([items[0]]), "Die Sitzung ist sauber beendet.\nÜbergaben:\n• A: ~/x/Notiz.md")
        XCTAssertTrue(WindDown.message.contains("Übergabe: <Pfad der Übergabe>"))
        XCTAssertFalse(WindDown.message.contains("—"))
        XCTAssertTrue(WindDown.message.contains("Agenten-Log"))
        XCTAssertTrue(WindDown.message.contains("05 Daily Notes/<JJJJ-MM-TT>.md"))
    }

    func testSelectionFollowsListUntilTouched() {
        // the sheet opened before the sessions were loaded: nothing chosen, button stuck at "0" (2026-11-07)
        let a = session("claude:c1:a"), b = session("claude:c1:b"), gone = session("claude:c1:g", state: "exited", alive: false, tmux: nil)
        XCTAssertEqual(WindDown.autoSelect([], touched: false, candidates: []), [])
        XCTAssertEqual(WindDown.autoSelect([], touched: false, candidates: [a, b]), ["claude:c1:a", "claude:c1:b"])
        // once he tapped: his choice stays, only sessions that went away drop out
        XCTAssertEqual(WindDown.autoSelect(["claude:c1:a"], touched: true, candidates: [a, b]), ["claude:c1:a"])
        XCTAssertEqual(WindDown.autoSelect(["claude:c1:a", "claude:c1:g"], touched: true, candidates: [a, gone]), ["claude:c1:a"])
    }

    func testBlockedReason() {
        XCTAssertTrue(WindDown.blockedReason(connected: false, chosen: 3, candidates: 3)?.contains("Keine Verbindung") == true)
        XCTAssertTrue(WindDown.blockedReason(connected: true, chosen: 0, candidates: 3)?.contains("Keine Sitzung gewählt") == true)
        XCTAssertNil(WindDown.blockedReason(connected: true, chosen: 2, candidates: 3))
        XCTAssertNil(WindDown.blockedReason(connected: true, chosen: 0, candidates: 0))
    }
}

final class KeyboardBarTests: XCTestCase {
    func testHideButtonLabel() {
        XCTAssertEqual(KeyboardBar.hideLabel, "Tastatur ausblenden")
        XCTAssertGreaterThanOrEqual(KeyboardBar.minTapSize, 44)
    }

    func testHideButtonOnlyWithKeyboard() {
        XCTAssertTrue(KeyboardBar.showsHideButton(keyboardOpen: true, reading: false))
        XCTAssertFalse(KeyboardBar.showsHideButton(keyboardOpen: false, reading: false))
        XCTAssertFalse(KeyboardBar.showsHideButton(keyboardOpen: true, reading: true))
    }

    /// Offene Tastatur auf einem iPhone (Bildschirm 844 pt hoch, Tastatur 336 pt): voll sichtbar, also offen.
    func testOpenKeyboardIsOpen() {
        XCTAssertEqual(KeyboardBar.visibleHeight(screenHeight: 844, keyboardTop: 508, keyboardHeight: 336), 336)
        XCTAssertTrue(KeyboardBar.isOpen(screenHeight: 844, keyboardTop: 508, keyboardHeight: 336))
        // quer: niedrige Tastatur, zählt trotzdem
        XCTAssertTrue(KeyboardBar.isOpen(screenHeight: 390, keyboardTop: 190, keyboardHeight: 200))
    }

    /// Herausgefahren liegt die Oberkante am unteren Rand oder darunter: nichts sichtbar, also zu.
    func testHiddenKeyboardIsClosed() {
        XCTAssertEqual(KeyboardBar.visibleHeight(screenHeight: 844, keyboardTop: 844, keyboardHeight: 336), 0)
        XCTAssertFalse(KeyboardBar.isOpen(screenHeight: 844, keyboardTop: 844, keyboardHeight: 336))
        XCTAssertFalse(KeyboardBar.isOpen(screenHeight: 844, keyboardTop: 900, keyboardHeight: 336))
        // unbekannte Maße: nicht offen
        XCTAssertFalse(KeyboardBar.isOpen(screenHeight: 0, keyboardTop: 0, keyboardHeight: 336))
        XCTAssertFalse(KeyboardBar.isOpen(screenHeight: 844, keyboardTop: 844, keyboardHeight: 0))
    }

    /// Die Leiste einer Hardware-Tastatur ist keine offene Tastatur: kein Knopf.
    func testHardwareKeyboardBarIsNotOpen() {
        XCTAssertFalse(KeyboardBar.isOpen(screenHeight: 844, keyboardTop: 789, keyboardHeight: 55))
        XCTAssertFalse(KeyboardBar.isOpen(screenHeight: 844, keyboardTop: 774, keyboardHeight: 70))
    }

    /// Halb herausgefahren (beim Wegwischen): Es zählt nur der sichtbare Teil.
    func testPartlyVisibleKeyboard() {
        XCTAssertEqual(KeyboardBar.visibleHeight(screenHeight: 844, keyboardTop: 744, keyboardHeight: 336), 100)
        XCTAssertFalse(KeyboardBar.isOpen(screenHeight: 844, keyboardTop: 744, keyboardHeight: 336))
        XCTAssertTrue(KeyboardBar.isOpen(screenHeight: 844, keyboardTop: 644, keyboardHeight: 336))
    }

    /// Seitenwechsel schließt die Tastatur: anderer Tab, zurück ins Hauptmenü, weiter in eine Unterseite.
    func testLeavingAPageClosesTheKeyboard() {
        XCTAssertTrue(KeyboardBar.closesOnLeave(oldTab: "mehr", newTab: "heute", oldPath: [String](), newPath: []))
        XCTAssertTrue(KeyboardBar.closesOnLeave(oldTab: "mehr", newTab: "mehr", oldPath: ["jarvis"], newPath: []))
        XCTAssertTrue(KeyboardBar.closesOnLeave(oldTab: "heute", newTab: "heute", oldPath: [], newPath: ["jarvis"]))
        XCTAssertFalse(KeyboardBar.closesOnLeave(oldTab: "mehr", newTab: "mehr", oldPath: ["jarvis"], newPath: ["jarvis"]))
    }
}

final class CommandMenuTests: XCTestCase {
    func testUserCommandsOnTopRestInSubmenu() {
        let m = CommandMenu.items(tool: "claude", user: SlashChips.parse(SlashChips.defaults["claude"] ?? ""))
        XCTAssertEqual(m.top, ["/compact", "/clear", "/model", "/usage", "/resume", "/cost"])
        XCTAssertTrue(m.more.contains("/status"))
        XCTAssertTrue(m.more.contains("/effort"))
        XCTAssertTrue(Set(m.top).isDisjoint(with: m.more), "Befehl steht doppelt")
        XCTAssertEqual(Set(m.top + m.more).count, (m.top + m.more).count)
    }

    func testDuplicatesAndUnknownTool() {
        let m = CommandMenu.items(tool: "codex", user: ["/status", "/mine", "/status"])
        XCTAssertEqual(m.top, ["/status", "/mine"])
        XCTAssertFalse(m.more.contains("/status"))
        XCTAssertTrue(m.more.contains("/model"))
        let empty = CommandMenu.items(tool: "claude", user: [])
        XCTAssertTrue(empty.top.isEmpty)
        XCTAssertEqual(empty.more.first, "/clear")
        XCTAssertEqual(CommandMenu.items(tool: "fremd", user: ["/a"]), CommandMenu.Items(top: ["/a"], more: []))
    }

    func testExitCommandHasItsOwnEntry() {
        // „/exit“ und „/quit“ stehen nicht in den Listen (dort würden sie nur ins Feld gelegt), sondern als eigener Eintrag.
        let codex = CommandMenu.items(tool: "codex", user: ["/status", "/quit", "/EXIT"])
        XCTAssertEqual(codex.top, ["/status"])
        XCTAssertFalse(codex.more.contains("/quit"))
        XCTAssertTrue(codex.more.contains("/model"))
        let claude = CommandMenu.items(tool: "claude", user: ["/exit", "/compact"])
        XCTAssertEqual(claude.top, ["/compact"])
        XCTAssertEqual(SessionExit.command(tool: "claude"), "/exit")
        XCTAssertEqual(SessionExit.command(tool: "codex"), "/quit")
        XCTAssertEqual(SessionExit.command(tool: "agy"), "/exit")
        XCTAssertEqual(SessionExit.menuLabel(tool: "claude"), "/exit · Sitzung schließen")
        XCTAssertEqual(SessionExit.menuLabel(tool: "codex"), "/quit · Sitzung schließen")
    }

    func testExitTextAndAvailability() {
        XCTAssertTrue(SessionExit.isExit("/exit"))
        XCTAssertTrue(SessionExit.isExit("  /Exit \n"))
        XCTAssertTrue(SessionExit.isExit("/quit"))
        XCTAssertFalse(SessionExit.isExit("/exit jetzt"))
        XCTAssertFalse(SessionExit.isExit("bitte /exit"))
        XCTAssertFalse(SessionExit.isExit("/exits"))
        XCTAssertFalse(SessionExit.isExit(""))
        XCTAssertTrue(SessionExit.available(alive: true, exited: false, closed: false, hibernated: false))
        XCTAssertFalse(SessionExit.available(alive: false, exited: false, closed: false, hibernated: false))
        XCTAssertFalse(SessionExit.available(alive: true, exited: true, closed: false, hibernated: false))
        XCTAssertFalse(SessionExit.available(alive: true, exited: false, closed: true, hibernated: false))
        XCTAssertFalse(SessionExit.available(alive: true, exited: false, closed: false, hibernated: true))
        XCTAssertTrue(SessionExit.confirmNote(busy: true).hasPrefix("Die Sitzung arbeitet gerade"))
        XCTAssertFalse(SessionExit.confirmNote(busy: false).contains("arbeitet gerade"))
        XCTAssertTrue(SessionExit.confirmNote(busy: true).hasSuffix(SessionExit.confirmNote(busy: false)))
        // Knopf und Titel der Nachfrage unterscheiden sich vom Eintrag „Sitzung schließen“ im Sitzungsmenü
        XCTAssertNotEqual(SessionExit.confirmButton, "Sitzung schließen")
    }

    func testHideKeyboardOnlyWithOpenKeyboard() {
        XCTAssertEqual(CommandMenu.escLabel, "Esc senden")
    }
}

final class ReadingModeTests: XCTestCase {
    func testChromeHidesBarsOnlyWhileReading() {
        XCTAssertEqual(ReadingMode.chrome(reading: false), ReadingMode.Chrome(navigationBar: true, inputBar: true))
        XCTAssertEqual(ReadingMode.chrome(reading: true), ReadingMode.Chrome(navigationBar: false, inputBar: false))
    }

    func testToggleClosesTheKeyboardOnlyOnEntering() {
        let on = ReadingMode.toggle(reading: false)
        XCTAssertTrue(on.reading); XCTAssertTrue(on.closesKeyboard)
        let off = ReadingMode.toggle(reading: true)
        XCTAssertFalse(off.reading); XCTAssertFalse(off.closesKeyboard)
        XCTAssertEqual(ReadingMode.enterLabel, "Lesemodus")
        XCTAssertEqual(ReadingMode.exitLabel, "Lesemodus beenden")
    }
}
