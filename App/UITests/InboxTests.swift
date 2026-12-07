import XCTest

/// Tab „Posteingang“ (Liste, Mail lesen, Suche, Aufräumvorschläge, Zustände ohne Daten, Entwürfe, Antworten) und die
/// Kalenderkarte auf „Heute“ mit der Wochenliste. Die Daten kommen aus dem Mock-Gateway (erfunden), gesendet wird
/// nirgends etwas. Lesen, Suchen und Vorschläge dürfen keinen RPC zum Senden, Antworten oder Löschen auslösen; bei
/// Entwürfen und Antworten darf `inbox_mail_send` erst nach „Jetzt senden“ im Bestätigungsblatt kommen. Läuft in der
/// CI im Teil „design“.
final class InboxTests: RelayTestCase {
    static let firstSubject = "Unterlagen für Donnerstag"
    /// RPCs, die die App im Posteingang nie aufrufen darf.
    static let writing = ["inbox_mail_reply", "inbox_mail_delete", "inbox_mail_delete_many", "inbox_mail_keep", "inbox_mail_send"]

    private func openInbox() {
        showTab(Self.tabInbox)
        settle(1)
    }

    private func assertNothingWritten(file: StaticString = #filePath, line: UInt = #line) {
        let used = Set(rpcLog().compactMap { $0["method"] as? String })
        for m in Self.writing { XCTAssertFalse(used.contains(m), "Schreibender RPC aufgerufen: \(m)", file: file, line: line) }
    }

    /// Die Liste zeigt Absender, Betreff und Tage; ein Tipp öffnet die Mail mit Text und Anhängen; Zurück führt zur Liste.
    func test01_ListeUndMail() {
        launchConnected()
        openInbox()
        expect(Self.firstSubject, 10)
        expect("Anna Muster", 4)
        expect("Stadtbibliothek Beispielstadt", 4)
        XCTAssertTrue(mockReceived("inbox_feed"), "inbox_feed nicht aufgerufen")
        XCTAssertTrue(id("inboxSearch").exists, "Suchfeld fehlt")
        shot("posteingang")
        tap(Self.firstSubject, 5)
        XCTAssertTrue(id("mailSubject").waitForExistence(timeout: 8), "Mailansicht nicht geöffnet")
        // Der Mailtext steht in einem markierbaren Textfeld (langes Drücken markiert Text), siehe `hasSelectableText`.
        XCTAssertTrue(hasSelectableText("anbei der Ablaufplan", 5) || has("anbei der Ablaufplan", 2), "Erwartet, aber nicht da: anbei der Ablaufplan")
        if !(hasSelectableText("https://example.org/ablaufplan", 3) || has("example.org/ablaufplan", 2)) { notes.append("Mail: Link nicht im Mailtext gefunden") }
        expect("Ablaufplan.pdf", 4)
        expect("anna.muster@example.org", 4)
        XCTAssertTrue(mockReceived("inbox_mail", where: { ($0["id"] as? String) == "1042" }), "inbox_mail mit der Nummer fehlt")
        shot("mail")
        XCTAssertTrue(app.tabBars.buttons[Self.tabInbox].exists, "Tab-Leiste fehlt in der Mailansicht")
        // Tipp auf den Link: Im Test öffnet die App nichts, sie zeigt nur, was sie geöffnet hätte. Weich geprüft,
        // weil der Link im Textfeld je nach iOS-Version anders im Baum steht.
        let link = app.links.matching(NSPredicate(format: "label CONTAINS[c] %@", "example.org/ablaufplan")).firstMatch
        if link.waitForExistence(timeout: 2) {
            link.tap()
            if id("mailLinkOpened").waitForExistence(timeout: 3) { shot("mail-link") } else { notes.append("Mail: Tipp auf den Link kam nicht an") }
        } else {
            notes.append("Mail: Link nicht als Element im Baum")
        }
        back()
        expect(Self.firstSubject, 5)
        assertNothingWritten()
    }

    /// Die Suche fragt das Gateway (alle Jahre), zeigt Treffer mit Vorschau und lässt sich wieder beenden.
    func test02_Suche() {
        launchConnected()
        openInbox()
        expect(Self.firstSubject, 10)
        typeInto("inboxSearch", "rechn", enter: true)
        XCTAssertTrue(mockReceived("inbox_search", where: { ($0["q"] as? String) == "rechn" }), "inbox_search mit dem Suchtext fehlt")
        expect("Rechnung 2024-118", 8)
        expect("Treffer für", 4)
        expect("die Rechnung ist überwiesen", 4)
        shot("suche")
        tapID("inboxSearchClear")
        expect(Self.firstSubject, 5)
        // zu kurzer Suchtext: Hinweis, kein Aufruf
        typeInto("inboxSearch", "a", enter: true)
        expect("Mindestens zwei Zeichen", 4)
        XCTAssertFalse(rpcLog().contains { ($0["method"] as? String) == "inbox_search" && (($0["params"] as? [String: Any])?["q"] as? String) == "a" },
                       "Suche mit einem Zeichen gesendet")
        assertNothingWritten()
    }

    /// Aufräumvorschläge klappen auf und zeigen Absender, Anzahl und Grund. Es gibt keine Aktion dazu.
    func test03_Aufraeumvorschlaege() {
        launchConnected()
        openInbox()
        XCTAssertTrue(mockReceived("inbox_mail_suggest"), "inbox_mail_suggest nicht aufgerufen")
        XCTAssertTrue(id("inboxSuggestions").waitForExistence(timeout: 10), "Zeile Aufräumvorschläge fehlt")
        expect("3 Absender, 29 Mails", 4)
        tapID("inboxSuggestions")
        expect("14 Mails · Newsletter", 5)
        expect("9 Mails · Werbung", 4)
        expect("Nur zur Ansicht", 4)
        shot("vorschlaege")
        XCTAssertNil(find("Behalten"), "Knopf Behalten darf es nicht geben")
        XCTAssertNil(find("Papierkorb"), "Löschen darf es nicht geben")
        tapID("inboxSuggestions")
        assertNothingWritten()
    }

    /// Ein Gateway ohne Posteingang und Kalender: klarer Fehlerzustand, keine Kalenderkarte; nach „Erneut laden“ steht die Liste.
    func test04_GatewayOhnePosteingang() {
        ctl("inbox_off")
        launchConnected()
        openInbox()
        expect("Gateway liefert keinen Posteingang", 10)
        XCTAssertTrue(id("inboxRetry").exists, "Knopf Erneut laden fehlt")
        shot("ohne-posteingang")
        showTab(Self.tabToday)
        settle(2)
        XCTAssertFalse(id("calendarCard").exists, "Kalenderkarte ohne Kalender im Gateway")
        expect("Braucht dich", 4)
        shot("heute-ohne-kalender")
        // Zurück im Posteingang steht der Fehler noch; erst mit dem Posteingang im Gateway lädt „Erneut laden“ die Liste.
        openInbox()
        expect("Gateway liefert keinen Posteingang", 6)
        ctlRemove("inbox_off")
        tapID("inboxRetry")
        expect(Self.firstSubject, 10)
    }

    /// Leerer Posteingang und leerer Kalender: ruhige Leerzustände statt Fehler.
    func test05_Leer() {
        ctl("inbox_empty")
        launchConnected()
        openInbox()
        expect("Nichts in den letzten 7 Tagen", 10)
        XCTAssertFalse(id("inboxSuggestions").exists, "Aufräumvorschläge ohne Vorschläge sichtbar")
        shot("leer")
        showTab(Self.tabToday)
        XCTAssertTrue(id("calendarCard").waitForExistence(timeout: 10), "Kalenderkarte fehlt bei leerem Kalender")
        expect("Keine Termine", 4)
    }

    /// Heute zeigt die Termine von heute und morgen; ein Tipp öffnet die Wochenliste, Zurück führt wieder zu Heute.
    func test06_KalenderkarteUndWoche() {
        launchConnected()
        showTab(Self.tabToday)
        XCTAssertTrue(id("calendarCard").waitForExistence(timeout: 10), "Kalenderkarte fehlt auf Heute")
        XCTAssertTrue(mockReceived("calendar", where: { ($0["days"] as? Int) == 8 }), "calendar mit acht Tagen fehlt")
        expect("Zahnarzt", 5)
        expect("Werkstatt, Reifenwechsel", 4)
        expect("Morgen", 4)
        XCTAssertTrue(revealInPage("Zahnarzt"), "Kalenderkarte nicht in den sichtbaren Bereich gebracht")
        shot("heute-kalender")
        tapID("calendarCard")
        XCTAssertTrue(id("calendarStrip").waitForExistence(timeout: 8), "Wochenliste nicht geöffnet")
        expect("Abendessen mit Ben", 5)
        expect("Praxis am Markt", 4)
        expect("Privat", 4)
        shot("kalender-woche")
        app.swipeUp()
        settle(0.6)
        shot("kalender-woche-unten")
        back()
        XCTAssertTrue(id("assistantCard").waitForExistence(timeout: 5), "nach der Wochenliste nicht zurück auf Heute")
    }

    private func sendCalls() -> Int { rpcLog().filter { ($0["method"] as? String) == "inbox_mail_send" }.count }

    private func openDraft(_ subject: String) {
        launchConnected()
        openInbox()
        expect(Self.firstSubject, 10)
        XCTAssertTrue(id("inboxDraftsCard").waitForExistence(timeout: 10), "Zeile Entwürfe fehlt im Posteingang")
        XCTAssertTrue(mockReceived("inbox_drafts"), "inbox_drafts nicht aufgerufen")
        tapID("inboxDraftsCard")
        expect("An Anna Muster", 8)
        tap(subject, 5)
        XCTAssertTrue(id("draftSubject").waitForExistence(timeout: 8), "Entwurf nicht geöffnet")
    }

    private func openReply(_ subject: String = InboxTests.firstSubject) {
        launchConnected()
        openInbox()
        tap(subject, 10)
        XCTAssertTrue(id("mailSubject").waitForExistence(timeout: 8), "Mailansicht nicht geöffnet")
        tapID("mailReply")
        XCTAssertTrue(id("replyText").waitForExistence(timeout: 10), "Antwort nicht geöffnet")
    }

    /// Entwürfe: Zeile im Posteingang, Liste, Entwurf mit Text; Bearbeiten und Speichern legt die neue Fassung ab,
    /// ohne etwas zu senden.
    func test08_EntwurfBearbeitenUndSpeichern() {
        openDraft("Re: Unterlagen für Donnerstag")
        XCTAssertTrue(mockReceived("inbox_draft", where: { ($0["id"] as? String) == "2051" }), "inbox_draft mit der Nummer fehlt")
        XCTAssertTrue(hasSelectableText("danke für den Ablaufplan", 6), "Text des Entwurfs fehlt im Feld")
        expect("anna.muster@example.org", 4)
        shot("entwurf")
        typeInto("draftText", "Kurzer Zusatz. ")
        tapID("draftSave")
        XCTAssertTrue(mockReceived("inbox_draft_save", where: {
            ($0["id"] as? String) == "2051" && (($0["text"] as? String) ?? "").contains("Kurzer Zusatz")
                && ($0["message_id"] as? String) == "<entwurf-2051@example.org>"
        }), "inbox_draft_save mit Nummer, Text und Message-ID fehlt")
        expect("Gespeichert", 8)
        shot("entwurf-gespeichert")
        XCTAssertEqual(sendCalls(), 0, "Speichern darf nichts senden")
        tapID("mailDoneBack")
        // Die Liste lädt neu: Die neue Fassung steht darin, die alte nicht doppelt.
        expect("2 Entwürfe", 8)
    }

    /// Entwurf senden: erst das Bestätigungsblatt mit Empfänger, Betreff und Text; Abbrechen sendet nichts, erst
    /// „Jetzt senden“ ruft `inbox_mail_send` mit `confirm`. Ein formatierter Entwurf ist nicht änderbar und lässt sich
    /// verwerfen.
    func test09_EntwurfSendenUndVerwerfen() {
        openDraft("Re: Unterlagen für Donnerstag")
        tapID("draftSend")
        XCTAssertTrue(id("mailConfirmSend").waitForExistence(timeout: 6), "Bestätigungsblatt fehlt")
        XCTAssertTrue(id("mailConfirmHead").exists, "Kopf des Bestätigungsblatts fehlt")
        expect("Mail senden?", 3)
        shot("entwurf-bestaetigen")
        XCTAssertEqual(sendCalls(), 0, "Vor „Jetzt senden“ darf nichts gesendet werden")
        tapID("mailConfirmCancel")
        settle(1)
        XCTAssertEqual(sendCalls(), 0, "Abbrechen darf nichts senden")
        tapID("draftSend")
        tapID("mailConfirmSend")
        XCTAssertTrue(mockReceived("inbox_mail_send", where: {
            ($0["mode"] as? String) == "draft" && ($0["id"] as? String) == "2051" && ($0["confirm"] as? Bool) == true
        }), "inbox_mail_send für den Entwurf fehlt")
        expect("Gesendet an anna.muster@example.org", 8)
        XCTAssertFalse(id("draftSend").exists, "Senden-Knopf nach dem Senden noch da")
        shot("entwurf-gesendet")
        XCTAssertEqual(sendCalls(), 1, "Der Entwurf darf nur einmal gesendet werden")
        tapID("mailDoneBack")
        expect("1 Entwurf", 8)
        // Der formatierte Entwurf: Hinweis statt Textfeld, kein Speichern; Verwerfen fragt nach.
        tap("Re: Ablesung der Zähler", 5)
        XCTAssertTrue(id("draftLocked").waitForExistence(timeout: 8), "Hinweis auf den formatierten Entwurf fehlt")
        XCTAssertFalse(id("draftSave").exists, "Speichern bei einem formatierten Entwurf sichtbar")
        tapID("draftDiscard")
        let trash = app.buttons["In den Papierkorb"]
        XCTAssertTrue(trash.waitForExistence(timeout: 5), "Nachfrage vor dem Verwerfen fehlt")
        trash.tap()
        XCTAssertTrue(mockReceived("inbox_mail_delete", where: { ($0["id"] as? String) == "2050" && ($0["confirm"] as? Bool) == true }),
                      "inbox_mail_delete für den Entwurf fehlt")
        expect("Verworfen", 8)
        XCTAssertEqual(sendCalls(), 1, "Verwerfen darf nichts senden")
    }

    /// Antworten: Jarvis legt sofort einen Vorschlag ins Feld, eine Rückmeldung lässt ihn überarbeiten, gesendet wird
    /// erst nach dem Bestätigungsblatt.
    func test10_AntwortMitVorschlagSenden() {
        openReply()
        XCTAssertTrue(mockReceived("ask", where: {
            (($0["text"] as? String) ?? "").hasPrefix("Antwortvorschlag für eine Mail") && ($0["upload"] as? Bool) == true
        }), "Bitte um einen Vorschlag an Jarvis fehlt")
        XCTAssertTrue(hasSelectableText("Die Zeiten passen für mich", 20), "Vorschlag von Jarvis steht nicht im Feld")
        shot("antwort-vorschlag")
        typeInto("replyFeedback", "kürzer")
        tapID("replyRevise")
        XCTAssertTrue(mockReceived("ask", where: { (($0["text"] as? String) ?? "").contains("Martins Rückmeldung: kürzer") }),
                      "Rückmeldung an Jarvis fehlt")
        XCTAssertTrue(hasSelectableText("Donnerstag passt", 20), "Überarbeiteter Vorschlag steht nicht im Feld")
        XCTAssertEqual(sendCalls(), 0, "Vorschlag und Rückmeldung dürfen nichts senden")
        tapID("replySend")
        XCTAssertTrue(id("mailConfirmSend").waitForExistence(timeout: 6), "Bestätigungsblatt fehlt")
        expect("Jetzt senden", 3)
        shot("antwort-bestaetigen")
        XCTAssertEqual(sendCalls(), 0, "Vor „Jetzt senden“ darf nichts gesendet werden")
        tapID("mailConfirmSend")
        XCTAssertTrue(mockReceived("inbox_mail_send", where: {
            ($0["mode"] as? String) == "reply" && ($0["id"] as? String) == "1042" && ($0["confirm"] as? Bool) == true
                && (($0["text"] as? String) ?? "").contains("Donnerstag passt") && $0["from"] == nil
        }), "inbox_mail_send für die Antwort fehlt")
        expect("Gesendet an anna.muster@example.org", 8)
        XCTAssertFalse(id("replySend").exists, "Senden-Knopf nach dem Senden noch da")
        shot("antwort-gesendet")
        XCTAssertEqual(sendCalls(), 1, "Die Antwort darf nur einmal gesendet werden")
    }

    /// Antwort diktieren und als Entwurf ablegen: Das Diktat hängt an den Text an, Ablegen sendet nichts.
    func test11_AntwortDiktierenUndAblegen() {
        openReply()
        XCTAssertTrue(hasSelectableText("Die Zeiten passen für mich", 20), "Vorschlag von Jarvis steht nicht im Feld")
        // Im Simulator „hört“ die App einen festen Satz; der zweite Tipp beendet die Aufnahme.
        tapID("replyDictate")
        settle(1.2)
        tapID("replyDictate")
        if !hasSelectableText("Welche Sitzung braucht mich", 6) { notes.append("Antwort: Diktat steht nicht im Feld") }
        shot("antwort-diktiert")
        tapID("replySave")
        XCTAssertTrue(mockReceived("inbox_draft_save", where: {
            ($0["reply_to"] as? String) == "1042" && (($0["text"] as? String) ?? "").contains("Die Zeiten passen")
        }), "inbox_draft_save für die Antwort fehlt")
        expect("Als Entwurf abgelegt", 8)
        shot("antwort-abgelegt")
        XCTAssertEqual(sendCalls(), 0, "Ablegen darf nichts senden")
    }

    /// Ein PC ohne Sendeprogramm: klare Meldung statt eines rohen Fehlers, die Antwort bleibt im Feld.
    func test12_AntwortOhneSendeprogramm() {
        ctl("mail_act_missing")
        openReply()
        XCTAssertTrue(hasSelectableText("Die Zeiten passen für mich", 20), "Vorschlag von Jarvis steht nicht im Feld")
        tapID("replySend")
        tapID("mailConfirmSend")
        expect("Senden geht noch nicht", 8)
        XCTAssertTrue(hasSelectableText("Die Zeiten passen für mich", 3), "Antwort nach dem Fehler nicht mehr im Feld")
        shot("antwort-ohne-sendeprogramm")
        ctlRemove("mail_act_missing")
    }

    /// Eine Mail aus dem Gmail-Altpostfach: Kennzeichen „Gmail“ in der Liste und in der Mail, die Antwort nennt den
    /// Absender des Hauptpostfachs, und die App gibt beim Ablegen und Senden keinen Absender vor.
    func test13_AntwortAufMailAusGmail() {
        launchConnected()
        openInbox()
        expect("Gmail", 10)
        tap("Re: Wanderung am Wochenende", 10)
        XCTAssertTrue(id("mailSubject").waitForExistence(timeout: 8), "Mailansicht nicht geöffnet")
        expect("Gmail", 5)
        tapID("mailReply")
        XCTAssertTrue(id("replyText").waitForExistence(timeout: 10), "Antwort nicht geöffnet")
        XCTAssertTrue(id("replyAccountNote").waitForExistence(timeout: 6), "Hinweis auf das Gmail-Altpostfach fehlt")
        expect("Die Antwort geht von ich@example.org raus", 4)
        XCTAssertTrue(hasSelectableText("Die Zeiten passen für mich", 20), "Vorschlag von Jarvis steht nicht im Feld")
        shot("antwort-gmail")
        tapID("replySave")
        XCTAssertTrue(mockReceived("inbox_draft_save", where: { ($0["reply_to"] as? String) == "1040" && $0["from"] == nil }),
                      "inbox_draft_save für die Antwort auf die Gmail-Mail fehlt")
        expect("Als Entwurf abgelegt", 8)
        XCTAssertEqual(sendCalls(), 0, "Ablegen darf nichts senden")
    }

    /// Der Kalender ohne Verbindung: einmal geladen, App beendet, ohne Gateway neu gestartet. Karte und Wochenliste
    /// zeigen den gespeicherten Stand mit „Stand von …“.
    func test07_KalenderOhneVerbindung() {
        launchConnected()
        showTab(Self.tabToday)
        XCTAssertTrue(id("calendarCard").waitForExistence(timeout: 10), "Kalenderkarte fehlt auf Heute")
        expect("Zahnarzt", 5)
        ctl("offline")
        app.terminate()
        launch(keep: true)
        // Die App startet im Tab „Heute“, das Gateway nimmt keine Verbindung an.
        XCTAssertTrue(id("calendarCard").waitForExistence(timeout: 20), "Kalenderkarte fehlt ohne Verbindung")
        XCTAssertTrue(revealInPage("Zahnarzt"), "gespeicherte Termine fehlen auf der Karte")
        expect("Werkstatt, Reifenwechsel", 4)
        expect("Stand von", 5)
        shot("heute-kalender-ohne-verbindung")
        tapID("calendarCard")
        XCTAssertTrue(id("calendarStrip").waitForExistence(timeout: 8), "Wochenliste ohne Verbindung nicht geöffnet")
        XCTAssertTrue(id("calendarStale").waitForExistence(timeout: 5), "Hinweis „Stand von …“ fehlt in der Wochenliste")
        expect("Abendessen mit Ben", 5)
        shot("kalender-woche-ohne-verbindung")
        ctlRemove("offline")
    }
}
