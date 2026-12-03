import XCTest
@testable import RelayCore

final class JarvisDeliveryTests: XCTestCase {
    private func item(_ id: String, key: String = JarvisOutbox.key, text: String = "Was läuft?", state: OutState = .queued,
                      tries: Int = 0, ack: String? = nil) -> OutItem {
        OutItem(id: id, key: key, text: text, at: 100, state: state, tries: tries, ack: ack)
    }

    func testTwoConfirmations() {
        let received = JSON.obj(["type": .string("rpc_progress"), "id": .string("a"), "status": .string("received")])
        let taken = JSON.obj(["id": .string("a"), "status": .string("taken"), "handoff": .string("H-7"), "name": .string("Chief")])
        XCTAssertEqual(JarvisDelivery.ack(received), .received)
        XCTAssertEqual(JarvisDelivery.ack(taken), .taken)
        XCTAssertNil(JarvisDelivery.ack(JSON.obj(["delta": .string("received")])))
        XCTAssertNil(JarvisDelivery.ack(JSON.obj(["status": .string("queued")])))
        XCTAssertEqual(JarvisDelivery.label(received), "Am Rechner angekommen")
        XCTAssertEqual(JarvisDelivery.label(taken), "Chief arbeitet daran")
        XCTAssertNil(JarvisDelivery.label(JSON.obj(["status": .string("queued")])))
        // beide Zeilen sind Statuszeilen, kein Text der Antwort (ältere Apps läsen sonst „delta“ daraus)
        XCTAssertEqual(RpcProgress.kind(received), .status("received"))
        // gemerkt wird die weitere von beiden; die Zeilen einer Wiederholung setzen nichts zurück
        XCTAssertEqual(JarvisDelivery.merged(nil, .received), "received")
        XCTAssertEqual(JarvisDelivery.merged("received", .taken), "taken")
        XCTAssertEqual(JarvisDelivery.merged("taken", .received), "taken")
        XCTAssertEqual(JarvisDelivery.label(stored: "received"), "Am Rechner angekommen")
        XCTAssertEqual(JarvisDelivery.label(stored: "taken"), "Angekommen, in Arbeit")
        XCTAssertNil(JarvisDelivery.label(stored: nil))
        XCTAssertNil(JarvisDelivery.label(stored: "sonstwas"))
    }

    func testConfirmationSurvivesTheDisk() {
        let a = item("a", state: .sending, tries: 1, ack: "received")
        let back = OutboxLogic.decode(OutboxLogic.encode([a, item("b")]))
        XCTAssertEqual(back[0].ack, "received"); XCTAssertNil(back[1].ack)
        // ein Eintrag von 0.4.18 ohne das Feld liest sich unverändert
        let old = Data(#"[{"id":"x","key":"jarvis:ask","text":"hi","at":1,"state":"queued","tries":1,"done_at":0,"force":false,"voice":true}]"#.utf8)
        XCTAssertEqual(OutboxLogic.decode(old), [OutItem(id: "x", key: JarvisOutbox.key, text: "hi", at: 1, tries: 1, voice: true)])
        // die App wurde beim Senden beendet: Die Nachricht wartet wieder, ihre Bestätigung bleibt
        let restored = OutboxLogic.restored(back)[0]
        XCTAssertEqual(restored.state, .queued); XCTAssertEqual(restored.ack, "received"); XCTAssertEqual(restored.id, "a")
        // ein gescheiterter Versuch (Verbindung riss beim Warten auf die Antwort) behält Kennung und Bestätigung
        let again = JarvisOutbox.failed(a, .again(sent: true), message: "Verbindung getrennt")
        XCTAssertEqual(again.state, .queued); XCTAssertEqual(again.ack, "received"); XCTAssertEqual(again.id, "a")
        // „Erneut senden“ nach einer Absage: neue Kennung, also auch keine Bestätigung mehr
        let no = JarvisOutbox.failed(a, .refused("text fehlt"), message: "text fehlt")
        XCTAssertNil(OutboxLogic.retried(no, force: nil, newId: "n").ack)
        // die Anhänge sind hochgeladen: Aus der Nachricht wird der Auftrag, die Bestätigung bleibt
        XCTAssertEqual(JarvisOutbox.uploaded(a, paths: ["/u/a.pdf"], vault: "").ack, "received")
    }

    func testWatchdogAfterTenSilentSeconds() {
        XCTAssertEqual(JarvisDelivery.retryEvery, 10)
        // das Gateway bestätigt den Empfang, aber es kam nichts: Die Verbindung gilt als tot
        XCTAssertFalse(JarvisDelivery.silent(acks: true, heard: false, quiet: 9))
        XCTAssertTrue(JarvisDelivery.silent(acks: true, heard: false, quiet: 10))
        // eine Bestätigung oder ein Stück Antwort ist da: Dann darf die Antwort dauern
        XCTAssertFalse(JarvisDelivery.silent(acks: true, heard: true, quiet: 120))
        // ein älteres Gateway bestätigt nie: nicht alle 10 s die Verbindung kappen
        XCTAssertFalse(JarvisDelivery.silent(acks: false, heard: false, quiet: 120))
    }

    func testRetryEveryTenSecondsUntilConfirmed() {
        let never = item("a")
        let tried = item("a", tries: 1)
        let confirmed = item("a", tries: 1, ack: "received")
        // noch nie hinausgegangen: sofort
        XCTAssertTrue(JarvisDelivery.due(never, lastTry: nil, now: 100, foreground: true))
        XCTAssertTrue(JarvisDelivery.due(never, lastTry: 99, now: 100, foreground: true))
        // ein Versuch ohne Bestätigung: der nächste nach 10 s, im Vordergrund wie im Hintergrund
        XCTAssertFalse(JarvisDelivery.due(tried, lastTry: 95, now: 100, foreground: true))
        XCTAssertTrue(JarvisDelivery.due(tried, lastTry: 90, now: 100, foreground: true))
        XCTAssertFalse(JarvisDelivery.due(tried, lastTry: 95, now: 100, foreground: false))
        XCTAssertTrue(JarvisDelivery.due(tried, lastTry: 90, now: 100, foreground: false))
        // nach einem Neustart der App ist kein Versuch gemerkt: sofort
        XCTAssertTrue(JarvisDelivery.due(tried, lastTry: nil, now: 100, foreground: true))
        // schon am Rechner: im Vordergrund holt die App die Antwort im selben Takt, im Hintergrund selten
        XCTAssertTrue(JarvisDelivery.due(confirmed, lastTry: 90, now: 100, foreground: true))
        XCTAssertFalse(JarvisDelivery.due(confirmed, lastTry: 90, now: 100, foreground: false))
        XCTAssertTrue(JarvisDelivery.due(confirmed, lastTry: 100, now: 400, foreground: false))
    }

    func testNextHonoursTheRetryGap() {
        let chat = item("c", key: "claude:c1:s")
        let list = [item("j1", tries: 1), chat, item("j2")]
        // j1 ging eben hinaus und wartet auf seinen nächsten Versuch: Die anderen kommen dran, in ihrer Reihenfolge
        XCTAssertEqual(JarvisOutbox.next(list, foreground: true, once: true, now: 100, lastStart: 0, lastTry: ["j1": 95])?.id, "c")
        XCTAssertEqual(JarvisOutbox.next([item("j1", tries: 1), item("j2")], foreground: true, once: true, now: 100, lastStart: 0, lastTry: ["j1": 95])?.id, "j2")
        // nach 10 s ist j1 wieder der Erste
        XCTAssertEqual(JarvisOutbox.next(list, foreground: true, once: true, now: 105, lastStart: 0, lastTry: ["j1": 95])?.id, "j1")
        XCTAssertNil(JarvisOutbox.next([item("j1", tries: 1)], foreground: true, once: true, now: 100, lastStart: 0, lastTry: ["j1": 95]))
        // im Hintergrund wartet eine bestätigte Nachricht länger, eine unbestätigte nicht
        let acked = [item("j1", tries: 1, ack: "taken")]
        XCTAssertNil(JarvisOutbox.next(acked, foreground: false, once: true, now: 200, lastStart: 0, lastTry: ["j1": 95]))
        XCTAssertEqual(JarvisOutbox.next(acked, foreground: true, once: true, now: 200, lastStart: 0, lastTry: ["j1": 95])?.id, "j1")
        XCTAssertEqual(JarvisOutbox.next([item("j1", tries: 1)], foreground: false, once: true, now: 200, lastStart: 0, lastTry: ["j1": 95])?.id, "j1")
    }

    func testStatusLineShowsTheConfirmation() {
        // unterwegs: erst „sendet…“, dann die gemerkte Bestätigung, dann die Zeile des Gateways mit Namen
        XCTAssertEqual(JarvisOutbox.status(item("a", state: .sending), connected: true, network: true), "sendet…")
        XCTAssertEqual(JarvisOutbox.status(item("a", state: .sending, ack: "received"), connected: true, network: true), "Am Rechner angekommen")
        XCTAssertEqual(JarvisOutbox.status(item("a", state: .sending, ack: "taken"), connected: true, network: true), "Angekommen, in Arbeit")
        XCTAssertEqual(JarvisOutbox.status(item("a", state: .sending, ack: "taken"), connected: true, network: true, taken: "Chief arbeitet daran"), "Chief arbeitet daran")
        // die Verbindung riss nach der Bestätigung: Die Nachricht ist sicher, es fehlt nur die Antwort
        XCTAssertEqual(JarvisOutbox.status(item("a", tries: 1, ack: "received"), connected: false, network: true),
                       "Am Rechner angekommen. Die Antwort kommt, sobald die Verbindung steht.")
        XCTAssertEqual(JarvisOutbox.status(item("a", tries: 1, ack: "received"), connected: false, network: false),
                       "Am Rechner angekommen. Die Antwort kommt, sobald die Verbindung steht.")
        XCTAssertEqual(JarvisOutbox.status(item("a", tries: 1, ack: "received"), connected: true, network: true), "Am Rechner angekommen, hole die Antwort…")
        // unbestätigt ohne Verbindung: Die App versucht es weiter; ohne Netz wartet sie auf das Netz
        XCTAssertEqual(JarvisOutbox.status(item("a", tries: 1), connected: false, network: true), "wartet auf Verbindung, neuer Versuch etwa alle 10 Sekunden")
        XCTAssertEqual(JarvisOutbox.status(item("a", tries: 1), connected: false, network: false), "wartet auf Netz")
        // was am Rechner ist, lässt sich nicht mehr bearbeiten
        XCTAssertTrue(JarvisOutbox.editable(item("a")))
        XCTAssertFalse(JarvisOutbox.editable(item("a", ack: "received")))
    }

    func testUnconfirmedAndWaiting() {
        let list = [item("a"), item("b", state: .sending, tries: 1), item("c", state: .sending, tries: 1, ack: "received"),
                    item("d", tries: 1, ack: "taken"), item("e", state: .failed), item("f", key: "claude:c1:s")]
        XCTAssertEqual(JarvisDelivery.unconfirmed(list).map(\.id), ["a", "b"])
        XCTAssertTrue(JarvisDelivery.waiting(list))
        XCTAssertFalse(JarvisDelivery.waiting([item("b", state: .sending), item("e", state: .failed), item("f", key: "claude:c1:s")]))
        XCTAssertTrue(JarvisDelivery.unconfirmed([item("e", state: .failed), item("f", key: "claude:c1:s")]).isEmpty)
    }

    func testReconnectAndRefreshPace() {
        // wartet etwas an Jarvis, verbindet die App spätestens alle 10 s neu (sonst bis 30 s, beim schlafenden PC 5 min)
        XCTAssertEqual(JarvisDelivery.reconnectWait(2, waiting: true), 2)
        XCTAssertEqual(JarvisDelivery.reconnectWait(30, waiting: true), 10)
        XCTAssertEqual(JarvisDelivery.reconnectWait(300, waiting: true), 10)
        XCTAssertEqual(JarvisDelivery.reconnectWait(30, waiting: false), 30)
        XCTAssertEqual(JarvisDelivery.reconnectWait(300, waiting: false), 300)
        XCTAssertEqual(JarvisDelivery.refreshDelay(unconfirmed: true), 60)
        XCTAssertEqual(JarvisDelivery.refreshDelay(unconfirmed: false), 900)
    }

    func testReminderForTheClosedApp() {
        XCTAssertNil(JarvisDelivery.reminder([]))
        let one = JarvisDelivery.reminder([item("a", text: "Bitte den Termin am Freitag verschieben")])
        XCTAssertEqual(one?.title, "Nachricht an Jarvis wartet noch")
        XCTAssertEqual(one?.body, "„Bitte den Termin am Freitag verschieben“ ist noch nicht am Rechner angekommen. Relay öffnen, dann geht sie von selbst raus.")
        let two = JarvisDelivery.reminder([item("a", text: "Erste"), item("b", text: "Zweite")])
        XCTAssertEqual(two?.title, "2 Nachrichten an Jarvis warten noch")
        XCTAssertTrue(two?.body.contains("zuerst „Erste“") ?? false)
        // ein langer Text wird gekürzt
        let long = JarvisDelivery.reminder([item("a", text: String(repeating: "x", count: 300))])
        XCTAssertLessThan(long?.body.count ?? 999, 200)
    }
}
