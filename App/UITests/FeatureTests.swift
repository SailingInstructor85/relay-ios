import XCTest

final class NewSessionTests: RelayTestCase {
    func test01_NewSessionFlow() {
        launchConnected()
        tapID("newSession")
        settle(1.5)
        shot("neu-start")
        expect("Neue Sitzung")
        // der Vault ist als Startordner vorgewählt (Martin, 2026-11-22), ein anderer bleibt wählbar
        XCTAssertTrue(id("newSessionDir").waitForExistence(timeout: 5), "Ordnerzeile fehlt")
        XCTAssertEqual(id("newSessionDir").label, "~/Dokumente/zweites-gehirn/zweites Gehirn")
        expect("Vault, voreingestellt", 3, soft: true)
        expect("Konto", 3, soft: true)
        // Konto wählen
        tap("Konto", 2, soft: true)
        settle(0.8); shot("neu-konto-menue")
        tap("Codex", 2, soft: true)
        settle(0.5)
        // Ordnersuche
        let q = app.textFields["Ordner suchen…"]
        if q.exists { q.tap(); q.typeText("bill"); settle(2); shot("neu-ordnersuche"); }
        expect("/home/dev/workspace/billing", 4, soft: true)
        tap("/home/dev/workspace/billing", exact: true, soft: true)
        settle(0.8)
        shot("neu-ordner-gewaehlt")
        if id("newSessionDir").label != "/home/dev/workspace/billing" { notes.append("Ordnerwahl ersetzt die Voreinstellung nicht: \(id("newSessionDir").label)") }
    }

    func test02_BrowseAndMkdir() {
        launchConnected()
        tapID("newSession")
        settle(1.5)
        tap("Durchsuchen", soft: true)
        settle(2)
        app.swipeUp(); settle(0.5)
        shot("neu-durchsuchen")
        tap("workspace", 3, exact: true, soft: true)
        settle(1.5)
        app.swipeUp(); settle(0.5)
        shot("neu-workspace")
        let name = app.textFields.matching(NSPredicate(format: "placeholderValue CONTAINS 'Name'")).firstMatch
        if name.exists { name.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.5)).tap(); name.typeText("neuprojekt\n"); settle(0.6) }
        for _ in 0..<4 where !has("Neuer Ordner", 0.5) { app.swipeDown() }
        tap("Neuer Ordner", soft: true)
        settle(1.5)
        shot("neu-mkdir")
        XCTAssertTrue(mockReceived("mkdir"), "mkdir nicht aufgerufen")
    }

    func test03_Launch() {
        launchConnected()
        tapID("newSession")
        settle(1.5)
        let q = app.textFields["Ordner suchen…"]
        q.tap(); q.typeText("webapp"); settle(2)
        shot("start-suche")
        tap("/home/dev/workspace/webapp", exact: true, soft: true)
        settle(0.6)
        let msg = app.textFields["Erste Nachricht"]
        if msg.exists { msg.tap(); msg.typeText("Hallo neue Sitzung"); dismissKeyboard() }
        shot("start-bereit")
        tap("Starten", 2, exact: true, soft: true)
        settle(4)
        shot("start-nach-launch")
        XCTAssertTrue(mockReceived("launch"), "launch nicht aufgerufen")
    }

    /// Ohne Ordnerwahl startet die Sitzung im Vault: „Starten“ ist sofort aktiv.
    func test04_LaunchInVaultByDefault() {
        launchConnected()
        tapID("newSession")
        settle(1.5)
        XCTAssertTrue(id("newSessionDir").waitForExistence(timeout: 5), "Ordnerzeile fehlt")
        tap("Starten", 3, exact: true)
        settle(3)
        XCTAssertTrue(mockReceived("launch", where: { ($0["cwd"] as? String) == "~/Dokumente/zweites-gehirn/zweites Gehirn" }),
                      "launch ohne Ordnerwahl nicht im Vault")
    }
}

final class InfoTests: RelayTestCase {
    func test01_Usage() {
        launchConnected()
        mainMenu("Nutzung & Limits")
        settle(2.5)
        shot("nutzung")
        expect("Codex", 4)
        expect("Reicht bis zum Reset", 3, soft: true)
        expect("leer um", 3, soft: true)
        expect("Pool-Helfer", 3, soft: true)
        app.swipeUp(); settle(0.5)
        shot("nutzung-unten")
        expect("Weitere Angaben", 3, soft: true)
        expect("Cloud-Guthaben", 3, soft: true)
        if tap("Details", 2, soft: true) { settle(1.5); shot("nutzung-details") }
    }

    func test02_UsageFromTriage() {
        launchConnected()
        settle(4)
        if let c = find("x1 ") { c.tap(); settle(2); shot("nutzung-aus-triage") } else { notes.append("Konto-Pille fehlt"); shot("triage-ohne-pille") }
    }

    func test03_Memory() {
        launchConnected()
        mainMenu("RAM-Monitor")
        settle(2.5)
        shot("ram")
        expect("Sitzungen", 3, soft: true)
        app.swipeUp(); settle(0.5)
        shot("ram-unten")
        expect("Geschlossen", 3, soft: true)
        expect("firefox", 3, soft: true)
    }

    func test04_Digest() {
        launchConnected()
        mainMenu("Was war los")
        settle(2.5)
        shot("digest")
        expect("API Refactoring", 3, soft: true)
        tap("30 Min.", 1, soft: true)
        settle(1); shot("digest-30min")
    }

    func test05_Tokens() {
        launchConnected()
        mainMenu("Token-Verbrauch")
        settle(2.5)
        shot("tokens")
        expect("API Refactoring", 3, soft: true)
        app.swipeUp(); settle(0.5); shot("tokens-unten")
    }

    func test06_Power() {
        launchConnected()
        mainMenu("Desktop ausschalten")
        settle(2.5)
        shot("power-vorschau")
        expect("Testlauf", 3, soft: true)
        expect("Bench-Skript", 3, soft: true)
        tap("Ausschalten", 2, soft: true)
        settle(1); shot("power-bestaetigung-1")
        app.swipeUp()
        shot("power-bestaetigung-1-unten")
    }

    func test07_Cloud() {
        launchConnected()
        settle(2)
        expect("Release vorbereiten", 5, soft: true)
        shot("cloud-in-liste")
    }

    func test08_Notices() {
        launchConnected()
        ctl("trigger_notice")
        settle(3)
        shot("hinweis-banner")
        mainMenu("Hinweise")
        settle(1.5)
        shot("hinweise-liste")
        expect("Backup braucht neuen Login", 4, soft: true)
        tap("Backup braucht neuen Login", soft: true)
        settle(1.5)
        shot("hinweis-detail")
        expect("example.com", 3, soft: true)
    }

    /// Eine Rückfrage eines Agenten (notice mit tag rueckfrage:…): Antwortfeld, Antwort geht per inbox_put zum PC.
    func test20_AgentQuestion() {
        launchConnected()
        ctl("trigger_rueckfrage")
        settle(3)
        mainMenu("Hinweise")
        settle(1.5)
        expect("Rückfrage R1", 4, soft: true)
        tap("Rückfrage R1", soft: true)
        settle(1.5)
        shot("rueckfrage-detail")
        expect("Soll ich die alte Route", 3, soft: true)
        typeInto("questionAnswer", "Ja, weg damit")
        dismissKeyboard()
        tap("Antworten", 3, exact: true, soft: true)
        settle(2)
        shot("rueckfrage-beantwortet")
        XCTAssertTrue(mockReceived("inbox_put", where: { p in
            ((p["items"] as? [[String: Any]])?.first?["app"] as? String) == "rueckfrage" && ((p["items"] as? [[String: Any]])?.first?["text"] as? String) == "Ja, weg damit"
        }))
        expect("Beantwortet", 4, soft: true)
    }

    /// Sprachmodus („Autofahrt“): offene Rückfrage vorlesen, „Ja“, Kontrolle der Antwort, „Senden“. Im UI-Test ohne
    /// Mikrofon und Stimme: der Ablauf läuft über die großen Knöpfe, die dasselbe tun wie die Sprachbefehle.
    func test24_DriveMode() {
        launchConnected()
        ctl("trigger_rueckfrage")
        settle(3)
        mainMenu("Hinweise")
        settle(1.5)
        shot("hinweise-sprachmodus")
        tapID("openDrive")
        settle(2)
        shot("sprachmodus-frage")
        expect("Soll ich die alte Route", 6)
        // der Mikrofon-Knopf steht beim Beantworten über den übrigen Knöpfen
        if !id("driveMic").waitForExistence(timeout: 3) { notes.append("Sprachmodus: Mikrofon-Knopf „Jetzt sprechen“ fehlt") }
        tapID("driveYes")
        settle(1)
        shot("sprachmodus-kontrolle")
        expect("Deine Antwort: ja", 3, soft: true)
        tapID("driveSend")
        settle(2)
        XCTAssertTrue(mockReceived("inbox_put", where: { p in
            ((p["items"] as? [[String: Any]])?.first?["app"] as? String) == "rueckfrage" && ((p["items"] as? [[String: Any]])?.first?["text"] as? String) == "ja"
        }))
        expect("Wartet auf Rückfragen", 4, soft: true)
        shot("sprachmodus-gesendet")
        tapID("driveEnd")
    }

    func test21_Routines() {
        launchConnected()
        mainMenu("Routinen")
        settle(2.5)
        shot("routinen-liste")
        expect("Morgen-Briefing", 8)
        expect("Wochenrückblick", 3, soft: true)
        expect("werktags 08:00", 3, soft: true)
        reveal("relay-nachtbau")
        expect("relay-nachtbau", 3, soft: true)
        reveal("Morgen-Briefing")
        tap("Morgen-Briefing", soft: true)
        settle(1.5)
        shot("routine-detail")
        expect("Jetzt ausführen", 4, soft: true)
        reveal("Jetzt ausführen")  // der Knopf steht am Ende der Detailliste
        tapID("routineRun")
        settle(2.5)
        XCTAssertTrue(mockReceived("routine_run", where: { ($0["id"] as? String) == "morning-brief" }), "routine_run nicht aufgerufen")
        expect("Fertig: Testlauf erledigt.", 5, soft: true)
        shot("routine-ausgefuehrt")
        back()
        settle(1)
        reveal("Neue Routine")
        tapID("routineNew")
        settle(1.5)
        typeInto("routineText", "Jeden Freitag um 17 Uhr die Woche zusammenfassen")
        dismissKeyboard()
        shot("routine-neu")
        tap("An den Chef", 3, exact: true, soft: true)
        settle(2)
        XCTAssertTrue(mockReceived("team_send", where: { ($0["to"] as? String) == "chief" && (($0["text"] as? String) ?? "").hasPrefix("Neue Routine: Jeden Freitag") }), "team_send nicht aufgerufen")
        expect("An den Chef geschickt", 5, soft: true)
    }

    func test22_RoutinesOff() {
        ctl("routines_off")
        launchConnected()
        mainMenu("Routinen")
        settle(2.5)
        shot("routinen-nicht-eingerichtet")
        expect("Routinen im Gateway nicht eingerichtet", 8)
        XCTAssertTrue(mockReceived("routines"), "routines nicht aufgerufen")
    }

    func test09_ApprovalStrip() {
        launchConnected()
        ctl("trigger_send_request")
        settle(3)
        shot("freigabe-streifen")
        if tap("E-Mail an frau@example.com", 3, soft: true) || tap("Freigabe", 2, soft: true) {
            settle(1.5); shot("freigabe-sheet")
            tap("Freigeben", 2, exact: true, soft: true)
            settle(1.5); shot("freigabe-erledigt")
            XCTAssertTrue(mockReceived("send_result", where: { $0["ok"] as? Bool == true }))
        }
    }

    func test12_Settings() {
        launchConnected()
        mainMenu("Einstellungen")
        settle(1.5)
        shot("einstellungen-oben")
        for i in 1...6 {
            app.swipeUp(); settle(0.5)
            shot("einstellungen-scroll-\(i)")
        }
    }

    func test13_NotificationSettingsAndQuietHours() {
        launchConnected()
        mainMenu("Einstellungen")
        for _ in 0..<2 { app.swipeUp() }
        if let t = find("Ruhezeiten") {
            _ = t
        }
        shot("mitteilungen-abschnitt")
        let sw = app.switches["Ruhezeiten"]
        if sw.exists { sw.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap(); settle(0.8); shot("ruhezeiten-an"); expect("Von", 2, soft: true) }
        let sw2 = app.switches["Still, wenn ich am PC bin"]
        if sw2.exists { sw2.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap(); settle(0.5); shot("still-am-pc") }
    }

    func test14_VoiceSettings() {
        launchConnected()
        mainMenu("Einstellungen")
        for _ in 0..<5 {
            if has("Sprache und Stimme", 0.5) { break }
            app.swipeUp()
        }
        shot("sprache-stimme")
        expect("Erkennungssprache", 2, soft: true)
        // Echounterdrückung beim Diktat: Schalter direkt unter der Erkennungssprache, Standard an
        let echo = app.switches["echoCancel"]
        if echo.waitForExistence(timeout: 2) {
            XCTAssertEqual(echo.value as? String, "1", "Echounterdrückung ist im Standard an")
        } else {
            notes.append("Erwartet, aber nicht da: Schalter Echounterdrückung")
        }
        tap("Testen", 1, soft: true)
        settle(1); shot("sprache-testen")
    }

    func test15_ProfileEditor() {
        launchConnected()
        mainMenu("Einstellungen")
        for _ in 0..<8 { if has("Persönliche Angaben", 0.4) { break }; app.swipeUp() }
        tap("Persönliche Angaben", soft: true)
        settle(2)
        shot("profil")
        expect("Erika", 3, soft: true)
        let f = app.textFields.matching(NSPredicate(format: "value CONTAINS 'Musterstadt'")).firstMatch
        if f.exists { f.tap(); f.typeText("x"); dismissKeyboard() }
        shot("profil-geaendert")
        tap("Auf dem Desktop speichern", 2, soft: true)
        settle(1.5); shot("profil-gespeichert")
    }

    func test16_JarvisAgentSettings() {
        launchConnected()
        mainMenu("Einstellungen")
        // Der Abschnitt fragt `get_config` erst ab, wenn eine seiner Zeilen gebaut ist (List baut nur, was im Bild
        // ist). Die Überschrift allein am unteren Bildrand genügt dafür nicht, und wie hoch die Abschnitte darüber
        // sind, hängt an Daten mit Uhrzeit (Nutzung, Prognose). Deshalb weiterscrollen, bis der feste Hinweistext
        // des Abschnitts im Baum steht oder die Abfrage beim Mock angekommen ist.
        var header = false, content = false
        for _ in 0..<14 {
            header = header || has("Jarvis-Agent", 0.4)
            if has("Der Agent, der Jarvis antwortet", 0.4) { content = true; break }
            if mockReceived("get_config", timeout: 0.1) { break }
            if header { app.swipeUp(velocity: .slow) } else { app.swipeUp() }
        }
        shot("jarvis-agent")
        XCTAssertTrue(mockReceived("get_config", timeout: 15),
                      "Kein get_config beim Mock. Überschrift „Jarvis-Agent“ gesehen: \(header), Hinweistext des Abschnitts gesehen: \(content), Einstellungen offen: \(app.navigationBars["Einstellungen"].exists), „Nur verbunden einstellbar“: \(has("Nur verbunden einstellbar", 0.5)), „Lade“: \(has("Lade ...", 0.5))")
    }

    func test17_ChatSettings() {
        launchConnected()
        mainMenu("Einstellungen")
        for _ in 0..<10 { if has("Return sendet", 0.4) { break }; app.swipeUp() }
        shot("sitzungs-einstellungen")
        let sw = app.switches["Return sendet"]
        if sw.exists { sw.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap(); settle(0.5); shot("return-sendet-an") }
    }

    func test18_HostKeyForget() {
        launchConnected()
        mainMenu("Einstellungen")
        settle(1)
        shot("hostkey-vor")
        for _ in 0..<3 where !has("Host-Schlüssel vergessen", 0.5) { app.swipeUp() }
        tap("Host-Schlüssel vergessen", soft: true)
        settle(5)
        shot("hostkey-neu-gepinnt")
    }

    func test19_LocationRequest() {
        launchConnected()
        ctl("trigger_location")
        settle(3)
        shot("standortanfrage")
    }

    func test26_PhoneAccess() {
        // Telefonzugriff Stufe 1: Bereich Geräteinfos einschalten (phone_caps), ein Befehl vom Gateway wird ohne
        // Rückfrage beantwortet und steht im Verlauf; mit Not-Aus lehnt die App ab.
        launchConnected()
        mainMenu("Einstellungen")
        settle(1)
        reveal("Telefonzugriff für Agenten")
        tapID("phoneAccessLink")
        settle(1)
        expect("Not-Aus")
        switchOn("phoneArea-device")
        XCTAssertTrue(mockReceived("phone_caps", where: { p in (p["areas"] as? [String])?.contains("device") == true }, timeout: 10),
                      "phone_caps ohne Geräteinfos")
        shot("telefonzugriff")
        ctl("trigger_phone_command")
        XCTAssertTrue(mockReceived("phone_command_result", where: { p in
            (p["request_id"] as? String) == "pc-1" && (p["ok"] as? Bool) == true && (p["result"] as? [String: Any])?["ios"] != nil
        }, timeout: 15), "keine Geräteinfos beim Gateway")
        tapID("phoneLog")
        expect("Geräteinfos")
        expect("erledigt")
        shot("telefonzugriff-verlauf")
        back()
        switchOn("phoneKill")
        XCTAssertTrue(mockReceived("phone_caps", where: { p in (p["killswitch"] as? Bool) == true }, timeout: 10), "Not-Aus nicht gemeldet")
        ctl("trigger_phone_command_2")
        XCTAssertTrue(mockReceived("phone_command_result", where: { p in
            (p["request_id"] as? String) == "pc-2" && (p["error"] as? String) == "killswitch"
        }, timeout: 15), "Not-Aus hat den Befehl nicht abgelehnt")
    }

    func test27_TailscaleSettings() {
        // Einstellungen → Status → „Tailscale verbinden“: Name des Kurzbefehls und Anleitung. Der Hinweis über der
        // Liste erscheint im Test nicht (127.0.0.1 ist keine Tailscale-Adresse).
        launchConnected()
        XCTAssertFalse(id("tailscaleConnect").exists, "Tailscale-Hinweis trotz Verbindung")
        mainMenu("Einstellungen")
        settle(1)
        XCTAssertTrue(reveal("Tailscale verbinden"), "Eintrag Tailscale fehlt")
        tapID("tailscaleSettings")
        expect("So legst du ihn an")
        XCTAssertTrue(id("tailscaleShortcutName").waitForExistence(timeout: 5), "Feld für den Kurzbefehl fehlt")
        shot("tailscale-einstellungen")
    }

    /// Schaltet einen Schalter per Kennung ein (Tipp auf den Schalter rechts in der Zeile).
    private func switchOn(_ ident: String) {
        let sw = app.switches[ident]
        guard sw.waitForExistence(timeout: 5) else { XCTFail("Schalter fehlt: \(ident)"); shot("fehlt-" + ident); return }
        if (sw.value as? String) != "1" { sw.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap(); settle(0.8) }
        XCTAssertEqual(sw.value as? String, "1", "Schalter nicht an: \(ident)")
    }

    func test23_UsageLogAndReport() {
        // Nutzungsprotokoll: Abschnitt direkt unter „Status“, „Protokoll jetzt senden“ schickt usage_put ans Gateway,
        // „Fehler melden“ schickt Beschreibung und Ereignisse, ohne Haken keine Inhalte.
        launchConnected()
        mainMenu("Einstellungen")
        settle(1)
        reveal("Protokoll jetzt senden")
        shot("nutzungsprotokoll")
        tapID("usageSend")
        XCTAssertTrue(mockReceived("usage_put", timeout: 10), "kein usage_put beim Gateway")
        reveal("Fehler melden")
        tapID("usageReport")
        typeInto("reportText", "Senden hängt im Test")
        settle(0.5)
        shot("fehler-melden")
        tapID("reportSend")
        XCTAssertTrue(mockReceived("usage_report", where: { p in
            (p["text"] as? String) == "Senden hängt im Test" && p["contents"] == nil && (p["events"] as? [Any]) != nil
        }, timeout: 10), "keine Fehlermeldung beim Gateway (oder mit Inhalten)")
    }
}

// Jarvis-Feld und Jarvis-Chat. Eigene Klasse und eigener CI-Teil: zusammen mit InfoTests lief der Teil „info“
// 43 bis 45 Minuten und in Lauf 48148468761 ohne einen gescheiterten Test in das Zeitlimit des Schritts.
final class JarvisTests: RelayTestCase {
    func test10_Jarvis() {
        launchConnected()
        mainMenu("Jarvis fragen")
        settle(1.5)
        shot("jarvis-leer")
        // die Büroklammer links am Eingabefeld gibt Fotos (auch Screenshots) und Dokumente in den Chat
        if !id("jarvisAttach").exists { notes.append("Jarvis: Knopf „Fotos oder Dokumente anhängen“ fehlt") }
        typeInto("jarvisInput", "Was läuft gerade?")
        tapID("jarvisSend")
        settle(0.8)
        shot("jarvis-streamt")
        settle(5)
        shot("jarvis-antwort")
        // Die Antwort steht in einem markierbaren Textfeld (langes Drücken markiert Text), siehe `hasSelectableText`.
        XCTAssertTrue(hasSelectableText("Du hast gefragt", 4) || has("Du hast gefragt", 2), "Erwartet, aber nicht da: Du hast gefragt")
        // Langes Drücken auf die Antwort: Auswahl mit Griffen und Bearbeiten-Menü (Kopieren), nur fürs Bild
        let answer = app.textViews.matching(NSPredicate(format: "value CONTAINS[c] %@", "Du hast gefragt")).firstMatch
        if answer.exists {
            answer.press(forDuration: 1.0)
            settle(0.8)
            shot("jarvis-text-markiert")
            if !(app.menuItems.count > 0 || has("Kopieren", 1)) { notes.append("Jarvis: nach langem Drücken kein Bearbeiten-Menü gefunden") }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        } else {
            notes.append("Jarvis: Antwort nicht als Textfeld im Baum")
        }
        XCTAssertTrue(mockReceived("ask"))
        // Menü der Büroklammer: Fotos (mit Screenshots) stehen oben, Dateien darunter. Nur Hinweise, am Schluss des
        // Tests, damit ein offenes Menü nichts anderes stört.
        let clip = id("jarvisAttach")
        if clip.exists, clip.isHittable {
            clip.tap(); settle(0.8); shot("jarvis-anhang-menue")
            expect("Fotos, Screenshots oder Videos", 2, soft: true)
            expect("Datei", 2, soft: true)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap()
        } else {
            notes.append("Jarvis: Büroklammer nach der Antwort nicht antippbar")
        }
    }

    func test25_JarvisDictationToSend() {
        // Diktat bis Senden (2026-11-07): Erklärtext bei leerem Verlauf, Mikrofon, Stopp legt den Text ins Schreibfeld,
        // Senden fragt Jarvis. Im Simulator „hört“ die App einen festen Satz (kein Mikrofon).
        let phrase = "Welche Sitzung braucht mich gerade?"
        launchConnected()
        mainMenu("Jarvis fragen")
        settle(1)
        XCTAssertTrue(id("jarvisIntro").waitForExistence(timeout: 5), "Erklärtext fehlt bei leerem Verlauf")
        expect("Sprachassistent", 3)
        shot("jarvis-erklaerung")
        tapID("jarvisMic")
        XCTAssertTrue(has(phrase, 5), "Teilergebnis der Aufnahme fehlt")
        shot("jarvis-hoert")
        tapID("jarvisMic")  // Stopp: der Text kommt ins Schreibfeld statt verloren zu gehen
        settle(1)
        let field = id("jarvisInput")
        XCTAssertTrue(field.waitForExistence(timeout: 3))
        XCTAssertTrue((field.value as? String)?.contains(phrase) == true, "Text nicht im Schreibfeld: \(String(describing: field.value))")
        shot("jarvis-text-im-feld")
        tapID("jarvisSend")
        XCTAssertTrue(mockReceived("ask", where: { ($0["text"] as? String) == phrase }), "ask mit dem diktierten Text fehlt")
        XCTAssertTrue(hasSelectableText("Du hast gefragt", 6) || has("Du hast gefragt", 2), "Erwartet, aber nicht da: Du hast gefragt")
        shot("jarvis-diktat-gesendet")
    }

    func test11_JarvisMenuAndVocab() {
        launchConnected()
        mainMenu("Jarvis fragen")
        settle(1)
        let menus = app.navigationBars.buttons
        if menus.count > 1 { menus.element(boundBy: menus.count - 1).tap(); settle(0.8); shot("jarvis-menue") }
        // seit 0.4.16: die Sprechpause des Diktats ist im Menü einstellbar (weicher Prüfpunkt, das Menü hängt am Knopf oben rechts)
        expect("Sprechpause bis zum Senden", 2, soft: true)
        tap("Erkennung korrigieren", 2, soft: true)
        settle(1.5)
        shot("jarvis-vokabular")
    }

    /// Führt der Chief das Gespräch, steht im Jarvis-Menü „Chief ablösen“; nach der Nachfrage geht `jarvis_reset` an den PC.
    func test28_JarvisHandOver() {
        ctl("chief")
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        XCTAssertTrue(mockReceived("jarvis_context"), "jarvis_context nicht abgefragt")
        settle(1)
        let menus = app.navigationBars.buttons
        menus.element(boundBy: menus.count - 1).tap()
        settle(0.8)
        shot("jarvis-menue-chief")
        XCTAssertTrue(tap("Chief ablösen", 4, exact: true), "Menüpunkt „Chief ablösen“ fehlt")
        XCTAssertTrue(has("Chief ablösen?", 4), "Nachfrage vor dem Ablösen fehlt")
        XCTAssertFalse(rpcLog().contains { ($0["method"] as? String) == "jarvis_reset" }, "jarvis_reset ging schon vor der Bestätigung")
        shot("jarvis-abloesen-nachfrage")
        XCTAssertTrue(tap("Jetzt ablösen", 4, exact: true), "Knopf „Jetzt ablösen“ in der Nachfrage fehlt")
        XCTAssertTrue(mockReceived("jarvis_reset"), "jarvis_reset fehlt nach der Bestätigung")
        XCTAssertTrue(id("jarvisNotice").waitForExistence(timeout: 6), "Hinweis nach dem Ablösen fehlt")
        shot("jarvis-abloesung-erbeten")
    }

    /// Das Jarvis-Feld bleibt frei, während eine Antwort aussteht: Unter der Frage stehen die beiden Bestätigungen
    /// („Am Rechner angekommen“, dann „Chief arbeitet daran“), die zweite Nachricht geht sofort raus, und eine
    /// spätere Rückmeldung des Chiefs steht mit ihrem Thema im Chat.
    func test29_JarvisParallel() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        typeInto("jarvisInput", "Bitte langsam antworten")  // der Mock lässt sich damit 10 s Zeit
        tapID("jarvisSend")
        XCTAssertTrue(mockReceived("ask", where: { ($0["text"] as? String) == "Bitte langsam antworten" && ($0["status"] as? Bool) == true
                                                   && ($0["ack"] as? Bool) == true }),
                      "ask mit status: true und ack: true fehlt")
        XCTAssertTrue(id("jarvisTaken").waitForExistence(timeout: 5), "unter der Frage steht keine Bestätigung")
        // die erste Bestätigung steht nur kurz da (der Mock lässt 2,5 s bis zur zweiten): weich geprüft
        expect("Am Rechner angekommen", 2, soft: true)
        shot("jarvis-am-rechner-angekommen")
        XCTAssertTrue(has("Chief arbeitet daran", 8), "„Chief arbeitet daran“ steht nicht unter der Frage")
        shot("jarvis-chief-arbeitet")
        // die Antwort steht noch aus, das Feld nimmt trotzdem die nächste Nachricht
        typeInto("jarvisInput", "Zweite Frage")
        tapID("jarvisSend")
        XCTAssertTrue(mockReceived("ask", where: { ($0["text"] as? String) == "Zweite Frage" }, timeout: 5),
                      "die zweite Nachricht ging nicht raus, solange die erste Antwort aussteht")
        shot("jarvis-zwei-offen")
        XCTAssertTrue(hasSelectableText("Du hast gefragt: Zweite Frage", 8) || has("Du hast gefragt: Zweite Frage", 2), "Antwort auf die zweite Frage fehlt")
        XCTAssertTrue(hasSelectableText("Du hast gefragt: Bitte langsam antworten", 15) || has("Du hast gefragt: Bitte langsam antworten", 2),
                      "Antwort auf die erste Frage fehlt")
        // der Chief meldet später ein Ergebnis von sich aus: Thema als Überschrift im Chat
        ctl("trigger_jarvis_say")
        XCTAssertTrue(id("jarvisSayTopic").waitForExistence(timeout: 10), "Rückmeldung des Chiefs steht nicht im Jarvis-Chat")
        expect("Zugverbindung Hamburg", 3, soft: true)
        shot("jarvis-rueckmeldung")
    }

    /// Ohne Verbindung geht nichts verloren: Die Nachricht wartet sichtbar („wartet auf Verbindung“), übersteht den
    /// Neustart der App und geht genau einmal an `ask`, sobald das Gateway wieder da ist. Die Antwort steht danach
    /// im Verlauf. Eine wartende Nachricht lässt sich antippen und löschen.
    func test30_JarvisOffline() {
        let question = "Frage ohne Verbindung"
        launchConnected()
        ctl("offline"); ctl("kick")
        settle(4)
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        typeInto("jarvisInput", question)
        tapID("jarvisSend")
        XCTAssertTrue(id("jarvisWaiting").waitForExistence(timeout: 6), "die Nachricht wartet nicht sichtbar")
        expect("wartet auf Verbindung", 6)
        expect(question, 3)
        XCTAssertFalse(has("Fehler: Nicht verbunden", 1), "die Nachricht endete als Fehler statt zu warten")
        shot("jarvis-wartet-auf-verbindung")
        // eine zweite wartende Nachricht antippen: Jetzt senden, Bearbeiten, Löschen
        typeInto("jarvisInput", "Doch nicht")
        tapID("jarvisSend")
        XCTAssertTrue(has("Doch nicht", 5, exact: true), "zweite wartende Nachricht fehlt")
        tap("Doch nicht", 3, exact: true)
        XCTAssertTrue(has("Jetzt senden", 4, exact: true), "Menü der wartenden Nachricht fehlt")
        expect("Bearbeiten", 2)
        shot("jarvis-wartende-nachricht-menue")
        XCTAssertTrue(tap("Löschen", 3, exact: true), "„Löschen“ fehlt im Menü")
        settle(1)
        XCTAssertFalse(has("Doch nicht", 1.5, exact: true), "gelöschte Nachricht steht noch da")
        // Neustart der App, das Gateway ist weiter weg: Die Nachricht ist noch da
        app.terminate()
        launch(keep: true)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "App nach dem Neustart nicht da")
        settle(1)
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nach dem Neustart nicht geöffnet")
        XCTAssertTrue(has(question, 6), "die wartende Nachricht hat den Neustart nicht überstanden")
        XCTAssertTrue(id("jarvisWaiting").waitForExistence(timeout: 4), "Stand der wartenden Nachricht fehlt nach dem Neustart")
        XCTAssertFalse(rpcLog().contains { ($0["method"] as? String) == "ask" }, "ask ging ohne Verbindung hinaus")
        shot("jarvis-wartet-nach-neustart")
        // Gateway wieder da: genau ein ask mit client_id, die Antwort steht im Verlauf
        ctlRemove("offline")
        XCTAssertTrue(mockReceived("ask", where: { ($0["text"] as? String) == question && !(($0["client_id"] as? String) ?? "").isEmpty }, timeout: 70),
                      "die wartende Nachricht ging nach dem Wiederverbinden nicht an ask")
        XCTAssertTrue(hasSelectableText("Du hast gefragt: " + question, 15) || has("Du hast gefragt: " + question, 2), "Antwort auf die wartende Nachricht fehlt")
        settle(2)
        shot("jarvis-nachgesendet")
        let asks = rpcLog().filter { ($0["method"] as? String) == "ask" && (($0["params"] as? [String: Any])?["text"] as? String) == question }
        XCTAssertEqual(asks.count, 1, "die Nachricht kam nicht genau einmal am Gateway an")
        XCTAssertFalse(has("Doch nicht", 1, exact: true), "die gelöschte Nachricht ist wieder da")
        XCTAssertFalse(id("jarvisWaiting").exists, "nach der Antwort wartet noch etwas")
    }

    /// Sicher zugestellt (Martin, 03.12.2026: „wie TCP mit Handshake“): Bestätigt der Rechner eine Nachricht nicht
    /// (der Mock verschluckt das erste `ask` wie eine tote Verbindung), verbindet die App nach 10 s neu und schickt
    /// dieselbe Nachricht unter derselben Kennung noch einmal. Ohne Zutun, ohne „Erneut senden“, und die Antwort
    /// steht genau einmal im Verlauf.
    func test34_JarvisResendsUntilConfirmed() {
        let question = "Frage im Funkloch"
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        ctl("ask_silent")
        typeInto("jarvisInput", question)
        tapID("jarvisSend")
        func asks() -> [[String: Any]] {
            rpcLog().filter { ($0["method"] as? String) == "ask" }.compactMap { $0["params"] as? [String: Any] }
                .filter { ($0["text"] as? String) == question }
        }
        XCTAssertTrue(mockReceived("ask", where: { ($0["text"] as? String) == question && ($0["ack"] as? Bool) == true }),
                      "ask mit ack: true fehlt")
        // keine Bestätigung: nach 10 s neu verbinden und noch einmal senden
        let end = Date().addingTimeInterval(50)
        while asks().count < 2 && Date() < end { Thread.sleep(forTimeInterval: 0.5) }
        let sent = asks()
        XCTAssertGreaterThanOrEqual(sent.count, 2, "die unbestätigte Nachricht ging nicht von selbst noch einmal hinaus")
        XCTAssertEqual(Set(sent.map { ($0["client_id"] as? String) ?? "" }).count, 1, "die Wiederholung trägt nicht dieselbe Kennung")
        XCTAssertFalse((sent.first?["client_id"] as? String ?? "").isEmpty, "die Nachricht trägt keine Kennung")
        XCTAssertTrue(hasSelectableText("Du hast gefragt: " + question, 20) || has("Du hast gefragt: " + question, 2),
                      "Antwort auf die wiederholte Nachricht fehlt")
        settle(2)
        shot("jarvis-von-selbst-erneut")
        XCTAssertFalse(has("Erneut senden", 1, exact: true), "„Erneut senden“ steht da, obwohl die App selbst wiederholt")
        XCTAssertFalse(id("jarvisWaiting").exists, "nach der Antwort wartet noch etwas")
        XCTAssertFalse(has("Fehler:", 1), "die Nachricht endete als Fehler")
    }

    /// Der Verlauf bleibt beim Senden und bei neuer Antwort am Ende. Erst nach dem Hochscrollen erscheint der runde
    /// Knopf „Ans Ende springen“; ein Tipp scrollt ans Ende, der Knopf verschwindet wieder (Martin, 27.11.2026).
    func test31_JarvisJumpToEnd() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        XCTAssertFalse(id("jarvisJumpEnd").exists, "Knopf „Ans Ende springen“ steht bei leerem Verlauf da")
        // genug Verlauf, damit er bei offener Tastatur nicht mehr auf den Bildschirm passt
        let last = 4
        for i in 1...last {
            typeInto("jarvisInput", "Frage Nummer \(i)")
            tapID("jarvisSend")
            XCTAssertTrue(hasSelectableText("Du hast gefragt: Frage Nummer \(i)", 15) || has("Du hast gefragt: Frage Nummer \(i)", 2),
                          "Antwort \(i) fehlt")
            settle(3)  // die Antwort läuft noch ein
        }
        settle(1)
        shot("jarvis-verlauf-am-ende")
        // kein Hochspringen: Nach dem Senden und der Antwort steht das Ende im Bild, der Knopf fehlt
        XCTAssertFalse(id("jarvisJumpEnd").exists, "Knopf „Ans Ende springen“ steht da, obwohl nicht hochgescrollt wurde")
        // Der Verlauf ist der höchste Scrollbereich. Der erste im Baum ist es nicht (in der CI ein 44 Punkte hoher
        // Streifen bei y 539, vermutlich die Leiste über der Tastatur), deshalb nicht `firstMatch`.
        let pane = app.scrollViews.allElementsBoundByIndex.max { $0.frame.height < $1.frame.height } ?? app.scrollViews.firstMatch
        let answer = app.textViews.matching(NSPredicate(format: "value CONTAINS[c] %@", "Frage Nummer \(last)")).firstMatch
        // im Bild heißt: im Verlauf und über dem Eingabefeld (also auch über der Tastatur)
        func inView() -> Bool {
            let y = answer.frame.midY
            return y > pane.frame.minY && y < min(pane.frame.maxY, id("jarvisInput").frame.minY)
        }
        func place() -> String { "Antwort \(answer.frame), Verlauf \(pane.frame), Eingabefeld \(id("jarvisInput").frame)" }
        if pane.exists, answer.exists {
            XCTAssertTrue(inView(), "die letzte Antwort steht nicht im Bild: \(place())")
        } else {
            notes.append("Jarvis: Lage der letzten Antwort nicht prüfbar")
        }
        // hochscrollen: der Knopf erscheint
        if pane.exists { pane.swipeDown() } else { app.swipeDown() }
        if !id("jarvisJumpEnd").waitForExistence(timeout: 3) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.2))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42)))
        }
        XCTAssertTrue(id("jarvisJumpEnd").waitForExistence(timeout: 4), "Knopf „Ans Ende springen“ fehlt nach dem Hochscrollen")
        shot("jarvis-hochgescrollt-knopf")
        tapID("jarvisJumpEnd")
        let gone = NSPredicate(format: "exists == false")
        let waiter = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: gone, object: id("jarvisJumpEnd"))], timeout: 5)
        XCTAssertEqual(waiter, .completed, "Knopf „Ans Ende springen“ steht nach dem Tippen noch da")
        settle(0.8)
        if pane.exists, answer.exists {
            XCTAssertTrue(inView(), "nach dem Sprung steht die letzte Antwort nicht im Bild: \(place())")
        }
        shot("jarvis-wieder-am-ende")
    }

    /// Lage des Verlaufs im Jarvis-Feld bei geschlossener Tastatur. Nicht über alle Scrollbereiche wie in test31: Jeder
    /// Codeblock ist einer, und bei langem Verlauf kostet jede einzelne Abfrage Sekunden (Lauf 51708336426).
    private func jarvisPane(file: StaticString = #filePath, line: UInt = #line) -> CGRect {
        let f = app.scrollViews.firstMatch.frame
        XCTAssertGreaterThan(f.height, 400, "der erste Scrollbereich ist nicht der Verlauf: \(f)", file: file, line: line)
        return f
    }

    /// Ein schneller Wischer nach unten im Verlauf, ohne ein Element zu suchen.
    private func flingUp() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
            .press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.6)),
                   withVelocity: 2500, thenHoldForDuration: 0)
    }

    /// Steht das Ende des Verlaufs im Bild? Die letzte Antwort endet mit „Schlusszeile n“ (RELAY_UI_JARVIS_TURNS): Ihre
    /// Unterkante muss knapp über der Unterkante des Verlaufs liegen, nicht bloß irgendwo im Bild.
    private func assertAtEnd(_ turns: Int, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        let last = app.textViews.matching(NSPredicate(format: "value CONTAINS %@", "Schlusszeile \(turns)")).firstMatch
        XCTAssertTrue(last.waitForExistence(timeout: 15), "\(what): die letzte Antwort fehlt im Verlauf", file: file, line: line)
        // Ab 4 Uhr steht unter der letzten Antwort noch „Die nächste Frage beginnt ein neues Gespräch.“ (Lauf 51716790537
        // ging über 4:00 Uhr): Dann ist diese Zeile das Ende.
        let next = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "beginnt ein neues Gespräch")).firstMatch
        let bottom = next.exists ? max(next.frame.maxY, last.frame.maxY) : last.frame.maxY
        let gap = jarvisPane().maxY - bottom
        XCTAssertTrue(gap > -4 && gap < 90, "\(what): Der Verlauf steht nicht am Ende, Abstand \(gap)", file: file, line: line)
        XCTAssertFalse(id("jarvisJumpEnd").exists, "\(what): Der Knopf „Ans Ende springen“ steht noch da", file: file, line: line)
    }

    private func openLongJarvis(_ turns: Int, _ extra: [String: String] = [:]) {
        launchConnected(extraEnv: ["RELAY_UI_JARVIS_TURNS": String(turns)].merging(extra) { $1 })
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 30), "Jarvis nicht geöffnet")
        settle(2)
        assertAtEnd(turns, "nach dem Öffnen")
    }

    private func jumpButtonGone(_ timeout: TimeInterval) -> Bool {
        let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: id("jarvisJumpEnd"))
        return XCTWaiter().wait(for: [gone], timeout: timeout) == .completed
    }

    /// Langer Verlauf (rund 100 Bildschirme), weit hochgescrollt: Ein einziger Tipp auf den Pfeil führt ganz ans Ende
    /// (H-1304).
    func test40_JarvisJumpToEndLongHistory() {
        let turns = 30
        openLongJarvis(turns, ["RELAY_UI_JARVIS_SENTENCES": "40"])
        for _ in 0..<6 { flingUp() }
        XCTAssertTrue(id("jarvisJumpEnd").waitForExistence(timeout: 5), "Knopf fehlt nach dem Hochscrollen")
        shot("jarvis-lang-hochgescrollt")
        id("jarvisJumpEnd").tap()  // genau einmal
        XCTAssertTrue(jumpButtonGone(12), "ein Tipp führte nicht ans Ende")
        settle(1)
        assertAtEnd(turns, "nach einem Tipp")
        settle(3)
        assertAtEnd(turns, "drei Sekunden später")
        shot("jarvis-lang-am-ende")
    }

    /// Sprung, während der Schwung vom Hochwischen noch ausrollt, früh und spät. Die App löst ihn selbst aus
    /// (RELAY_UI_JARVIS_JUMP), der Test tippt nie: Bleibt der Verlauf oben, bleibt der Knopf stehen und der Test scheitert.
    func test41_JarvisJumpWhileDecelerating() {
        let turns = 20
        for delay in ["0.05", "0.8"] {
            openLongJarvis(turns, ["RELAY_UI_JARVIS_JUMP": delay])
            flingUp()
            XCTAssertTrue(jumpButtonGone(8), "Sprung \(delay) s nach Beginn des Ausrollens kam nicht am Ende an")
            settle(1)
            assertAtEnd(turns, "Sprung im Schwung (\(delay) s)")
            // der Sprung lief wirklich: ohne ihn stünde der Knopf nach demselben Wischer da
            flingUp()
            XCTAssertTrue(id("jarvisJumpEnd").waitForExistence(timeout: 5), "Gegenprobe: Der Wischer scrollt gar nicht hoch")
            settle(3)
            XCTAssertTrue(id("jarvisJumpEnd").exists, "Gegenprobe: Der Verlauf ging ohne Sprung ans Ende")
            app.terminate()
        }
    }

    /// Wer gleich nach dem Sprung selbst wieder hochscrollt, bleibt dort: weder die Nachprüfung des Sprungs (vier Anläufe,
    /// zusammen zwei Sekunden) noch neuer Inhalt am Ende noch die Tastatur ziehen den Verlauf nach unten (H-1304).
    func test44_JarvisStaysWhereTheReaderScrolled() {
        let turns = 20
        openLongJarvis(turns)
        flingUp()
        XCTAssertTrue(id("jarvisJumpEnd").waitForExistence(timeout: 5), "Knopf fehlt nach dem Hochscrollen")
        id("jarvisJumpEnd").tap()
        flingUp()  // ohne zu warten
        settle(4)
        XCTAssertTrue(id("jarvisJumpEnd").exists, "der Verlauf wurde nach dem Hochscrollen ans Ende gezogen")
        // Die letzte alte Antwort: Neues kommt darunter dazu, ihre Lage ändert sich nur, wenn der Verlauf rollt.
        let last = app.textViews.matching(NSPredicate(format: "value CONTAINS %@", "Schlusszeile \(turns)")).firstMatch
        XCTAssertTrue(last.exists, "die letzte alte Antwort fehlt")
        let before = last.frame.minY
        typeInto("jarvisInput", "Frage beim Lesen")
        tapID("jarvisSend")
        XCTAssertTrue(hasSelectableText("Du hast gefragt: Frage beim Lesen", 20), "die neue Antwort fehlt")
        settle(3)
        XCTAssertTrue(id("jarvisJumpEnd").exists, "neuer Inhalt zog den Verlauf ans Ende")
        XCTAssertEqual(last.frame.minY, before, accuracy: 4, "neuer Inhalt hat den Verlauf beim Lesen verschoben")
        shot("jarvis-liest-oben-weiter")
    }

    /// So viele Einträge wie auf Martins iPhone möglich sind (`JarvisHistory.cap`), Sprung im Schwung. XCUITest braucht
    /// hier für jede Abfrage der Liste zu lange, deshalb gelten die Zahlen des Scrollbereichs, die die App selbst ins
    /// Nutzungsprotokoll schreibt („Position von Ende“).
    func test43_JarvisJumpWithFullHistory() {
        launchConnected(extraEnv: ["RELAY_UI_JARVIS_TURNS": "200", "RELAY_UI_JARVIS_JUMP": "0.3"])
        mainMenu("Jarvis fragen")
        settle(15)
        func places(_ action: String) -> [[String]] {
            rpcLog().filter { ($0["method"] as? String) == "usage_put" }
                .flatMap { (($0["params"] as? [String: Any])?["items"] as? [[String: Any]]) ?? [] }
                .filter { ($0["action"] as? String) == action }
                .map { (($0["detail"] as? String) ?? "").components(separatedBy: CharacterSet(charactersIn: " ,")).filter { !$0.isEmpty } }
        }
        for n in 1...3 {
            flingUp()
            settle(6)
            shot("jarvis-voll-am-ende")
            let end = Date().addingTimeInterval(90)  // die App schickt das Nutzungsprotokoll jede Minute
            while places("ans ende: erreicht").isEmpty && places("ans ende: nicht erreicht").isEmpty && Date() < end { settle(1) }
            if !places("ans ende gesprungen").isEmpty { break }
            // Kein Sprung. Steht der Knopf da, hat der Wischer gescrollt und der Sprung blieb aus: ein Fehler. Sonst griff
            // der Wischer auf einem überlasteten Rechner nicht (Lauf 51716790537), dann noch einmal.
            XCTAssertFalse(id("jarvisJumpEnd").exists, "hochgescrollt, aber der Sprung im Schwung blieb aus")
            notes.append("test43: Wischer \(n) hat nicht gegriffen")
        }
        let start = places("ans ende gesprungen"), done = places("ans ende: erreicht")
        XCTAssertEqual(start.count, 1, "der Sprung wurde nicht genau einmal ausgelöst: \(start)")
        XCTAssertEqual(done.count, 1, "das Ende wurde nicht erreicht, gestartet bei \(start)")
        guard let s = start.first, let d = done.first, s.count >= 3, d.count >= 3, let from = Int(s[0]), let to = Int(s[2]) else {
            XCTFail("Lage fehlt im Nutzungsprotokoll: \(start), \(done)"); return
        }
        XCTAssertEqual(s.last, "schwung", "der Schwung war beim Sprung schon vorbei: \(s)")
        XCTAssertGreaterThan(to, 50_000, "der Verlauf ist nicht lang: \(s)")
        XCTAssertGreaterThan(to - from, 100, "der Verlauf war gar nicht hochgescrollt: \(s)")
        // auf den Punkt genau: UIKit rundet die Position auf ganze Pixel, abgeschnitten kann das eins ausmachen
        XCTAssertLessThanOrEqual(abs((Int(d[0]) ?? 0) - (Int(d[2]) ?? .max)), 1, "der Verlauf steht nicht genau am Ende: \(d)")
        XCTAssertFalse(d.contains("schwung"), "der Schwung läuft nach dem Sprung noch: \(d)")
    }

    /// Der Verlauf springt nicht von selbst hoch: Senden, Antwort mit Bild und Dateimarken, die später größer werden,
    /// Tastatur auf und zu, Rückkehr aus dem Hintergrund. Hochgescrollt wird nie, also darf der Knopf nie erscheinen.
    func test42_JarvisStaysAtEnd() {
        openLongJarvis(20)
        func end(_ what: String) {
            XCTAssertFalse(id("jarvisJumpEnd").exists, "\(what): Der Verlauf ist von selbst hochgesprungen")
        }
        for q in ["Zeig mir das Diagramm", "Und jetzt ohne Bild"] {
            typeInto("jarvisInput", q)
            tapID("jarvisSend")
            end("nach dem Senden")
            settle(8)
            end("nach der Antwort")
            shot("jarvis-bleibt-am-ende")
        }
        if id("hideKeyboard").exists { id("hideKeyboard").tap(); settle(2) }
        end("Tastatur zu")
        XCUIDevice.shared.press(.home); settle(3); app.activate(); settle(4)
        end("nach dem Hintergrund")
        let answer = app.textViews.matching(NSPredicate(format: "value CONTAINS[c] %@", "Und jetzt ohne Bild")).firstMatch
        XCTAssertTrue(answer.waitForExistence(timeout: 5), "die letzte Antwort fehlt")
        let pane = jarvisPane()
        XCTAssertTrue(answer.frame.minY > pane.minY && answer.frame.maxY < pane.maxY + 4, "die letzte Antwort steht nicht im Bild: \(answer.frame), Verlauf \(pane)")
        shot("jarvis-nach-hintergrund")
    }

    /// Tastatur im Jarvis-Feld und auf „Heute“ (Martin, 06.12.2026): Bei offener Tastatur steht der Knopf „Tastatur
    /// ausblenden“ über der Eingabe, verdeckt weder Senden noch Mikrofon und schließt sie mit einem Tipp, der Text
    /// bleibt. Beim Verlassen des Jarvis-Felds geht die Tastatur von selbst zu (vorher blieb sie im Hauptmenü stehen).
    func test35_KeyboardHidesEverywhere() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        XCTAssertFalse(id("hideKeyboard").exists, "Knopf Tastatur ausblenden steht da, obwohl die Tastatur zu ist")
        typeInto("jarvisInput", "Bleibt im Feld")
        settle(0.8)
        XCTAssertTrue(app.keyboards.count > 0, "Tastatur im Jarvis-Feld nicht offen")
        XCTAssertTrue(id("hideKeyboard").waitForExistence(timeout: 4), "Knopf Tastatur ausblenden fehlt im Jarvis-Feld")
        shot("jarvis-tastatur-offen")
        let hide = id("hideKeyboard").frame, send = id("jarvisSend").frame, mic = id("jarvisMic").frame, field = id("jarvisInput").frame
        XCTAssertFalse(hide.intersects(send), "Knopf überdeckt Senden: \(hide) / \(send)")
        XCTAssertFalse(hide.intersects(mic), "Knopf überdeckt Mikrofon: \(hide) / \(mic)")
        XCTAssertFalse(hide.intersects(field), "Knopf überdeckt das Eingabefeld: \(hide) / \(field)")
        XCTAssertGreaterThanOrEqual(hide.height, 43, "Tippfläche zu klein: \(hide)")
        XCTAssertTrue(id("jarvisSend").isHittable, "Senden bei offener Tastatur nicht antippbar")
        XCTAssertTrue(id("hideKeyboard").isHittable, "Knopf Tastatur ausblenden nicht antippbar")
        tapID("hideKeyboard")
        settle(1)
        XCTAssertEqual(app.keyboards.count, 0, "Tastatur nach dem Knopf noch offen")
        XCTAssertFalse(id("hideKeyboard").exists, "Knopf Tastatur ausblenden steht noch da, obwohl die Tastatur zu ist")
        let value = id("jarvisInput").value as? String ?? ""
        XCTAssertTrue(value.contains("Bleibt im Feld"), "Text weg: \(value)")
        // Tastatur wieder auf, dann zurück ins Hauptmenü: Sie geht von selbst zu
        id("jarvisInput").tap()
        settle(0.8)
        XCTAssertTrue(app.keyboards.count > 0, "Tastatur im Jarvis-Feld nicht wieder offen")
        back()
        settle(1.2)
        shot("jarvis-verlassen-tastatur-zu")
        XCTAssertEqual(app.keyboards.count, 0, "Tastatur nach dem Verlassen des Jarvis-Felds noch offen")
        XCTAssertFalse(id("hideKeyboard").exists, "Knopf Tastatur ausblenden steht nach dem Verlassen noch da")
        XCTAssertTrue(app.tabBars.buttons[Self.tabMore].waitForExistence(timeout: 5), "Tab-Leiste nach dem Jarvis-Feld nicht zurück")
        // „Heute“: Auch dort gibt es den Knopf, über der Eingabeleiste und nicht über Senden
        showTab(Self.tabToday)
        settle(0.8)
        typeInto("todayInput", "Frage")
        settle(0.8)
        XCTAssertTrue(app.keyboards.count > 0, "Tastatur auf Heute nicht offen")
        XCTAssertTrue(id("hideKeyboard").waitForExistence(timeout: 4), "Knopf Tastatur ausblenden fehlt auf Heute")
        shot("heute-tastatur-offen")
        let hideToday = id("hideKeyboard").frame, sendToday = id("todaySend").frame, fieldToday = id("todayInput").frame
        XCTAssertFalse(hideToday.intersects(sendToday), "Knopf überdeckt Senden auf Heute: \(hideToday) / \(sendToday)")
        XCTAssertFalse(hideToday.intersects(fieldToday), "Knopf überdeckt das Eingabefeld auf Heute: \(hideToday) / \(fieldToday)")
        tapID("hideKeyboard")
        settle(1)
        XCTAssertEqual(app.keyboards.count, 0, "Tastatur auf Heute nach dem Knopf noch offen")
        XCTAssertFalse(id("hideKeyboard").exists, "Knopf Tastatur ausblenden steht auf Heute noch da")
    }

    /// Ein Entwurf übersteht das Beenden der App: Getipptes und das, was ein laufendes Diktat bis dahin erkannt hat,
    /// stehen nach dem Neustart wieder im Jarvis-Feld. Nach dem Senden ist der Entwurf weg (Martin, 27.11.2026).
    func test32_DraftSurvivesRestart() {
        let typed = "Entwurf vor dem Absturz"
        let phrase = "Welche Sitzung braucht mich gerade?"  // das „hört“ die App im Simulator
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        typeInto("jarvisInput", typed)
        tapID("jarvisMic")
        XCTAssertTrue(has(phrase, 5), "Teilergebnis der Aufnahme fehlt")
        settle(1.5)  // der Entwurf wird kurz verzögert geschrieben
        shot("entwurf-getippt-und-diktiert")
        // die App endet mitten im Diktat, ohne dass sie vorher in den Hintergrund geht
        app.terminate()
        launch(keep: true)
        XCTAssertTrue(waitHome(60), "App nach dem Neustart nicht verbunden")
        mainMenu("Jarvis fragen")
        let field = id("jarvisInput")
        XCTAssertTrue(field.waitForExistence(timeout: 8), "Jarvis nach dem Neustart nicht geöffnet")
        settle(1)
        let back = field.value as? String ?? ""
        XCTAssertTrue(back.contains(typed), "getippter Entwurf fehlt nach dem Neustart: \(back)")
        XCTAssertTrue(back.contains(phrase), "diktierter Entwurf fehlt nach dem Neustart: \(back)")
        shot("entwurf-nach-neustart")
        // senden: der Text geht an Jarvis, das Feld ist leer
        tapID("jarvisSend")
        XCTAssertTrue(mockReceived("ask", where: { (($0["text"] as? String) ?? "").contains(typed) }), "ask mit dem Entwurf fehlt")
        settle(1.5)
        XCTAssertFalse((field.value as? String ?? "").contains(typed), "Feld nach dem Senden nicht leer")
        // und nach einem weiteren Neustart kommt er nicht zurück
        app.terminate()
        launch(keep: true)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20), "App nach dem zweiten Neustart nicht da")
        settle(1)
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nach dem zweiten Neustart nicht geöffnet")
        settle(1)
        XCTAssertFalse((id("jarvisInput").value as? String ?? "").contains(typed), "gesendeter Entwurf ist nach dem Neustart wieder da")
        shot("entwurf-nach-senden-weg")
    }

    /// Jarvis gibt ein Dokument im Chat mit (Martin, 30.11.2026): Nennt die Antwort eine Datei aus dem Home, steht sie
    /// als Marke unter der Antwort, ein Tipp öffnet die Vorschau. Was es am PC nicht gibt oder in einem versteckten
    /// Ordner liegt, bekommt keine Marke. Das Mock-Gateway antwortet so auf eine Frage mit „Bericht“.
    func test33_JarvisGivesDocument() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        typeInto("jarvisInput", "Schick mir den Bericht")
        tapID("jarvisSend")
        XCTAssertTrue(hasSelectableText("Hier ist der Bericht", 20) || has("Hier ist der Bericht", 2), "Antwort mit dem Dokument fehlt")
        XCTAssertTrue(id("jarvisFile").waitForExistence(timeout: 15), "keine Marke für das Dokument unter der Antwort")
        XCTAssertTrue(has("Datei bericht.pdf", 5), "Marke für bericht.pdf fehlt")
        // das Bild steht seit 0.4.25 als Vorschaubild da, nicht mehr als Marke (test35)
        XCTAssertTrue(has("Bild diagramm.png", 8), "Vorschaubild für diagramm.png fehlt")
        XCTAssertTrue(mockReceived("file_info", where: { (($0["path"] as? String) ?? "").hasSuffix("bericht.pdf") }), "file_info für das Dokument fehlt")
        settle(1.5)
        shot("jarvis-dokument-marken")
        XCTAssertFalse(has("Datei fehlt.pdf", 1), "Marke für eine Datei, die es am PC nicht gibt")
        XCTAssertFalse(has("Datei config.txt", 1), "Marke für eine Datei aus einem versteckten Ordner")
        XCTAssertFalse(mockReceived("file_info", where: { (($0["path"] as? String) ?? "").contains(".ssh") }, timeout: 1),
                       "die App fragt nach einer Datei aus einem versteckten Ordner")
        // Antippen öffnet die Vorschau, die Datei kommt vom PC
        tap("Datei bericht.pdf", 5)
        XCTAssertTrue(has("Schließen", 8), "Vorschau des Dokuments nicht geöffnet")
        XCTAssertTrue(mockReceived("file_get", where: { (($0["path"] as? String) ?? "").hasSuffix("bericht.pdf") }), "file_get für das Dokument fehlt")
        settle(2)
        shot("jarvis-dokument-vorschau")
        tap("Schließen", soft: true)
        settle(1)
        // der Link im Text der Antwort öffnet dieselbe Vorschau (nur Hinweis: Links in markierbarem Text sind im Test
        // nicht immer als eigenes Element zu fassen)
        let link = app.links["Bericht"].firstMatch
        if link.exists {
            link.tap()
            if has("Schließen", 6) { shot("jarvis-dokument-link"); tap("Schließen", soft: true) }
            else { notes.append("Jarvis: Tipp auf den Link „Bericht“ öffnet keine Vorschau") }
        } else {
            notes.append("Jarvis: Link „Bericht“ nicht als Element im Baum")
        }
    }

    /// Bilder und Diagramme stehen direkt im Jarvis-Chat (Martin, 20.12.2026): Nennt die Antwort ein Bild vom PC,
    /// erscheint es als Vorschaubild unter der Antwort, ein Tipp öffnet es im Vollbild. Eine SVG-Datei wird ebenso
    /// gezeigt. Das Mock-Gateway antwortet so auf eine Frage mit „Diagramm“.
    func test35_JarvisShowsImagesInline() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        typeInto("jarvisInput", "Zeig mir das Diagramm")
        tapID("jarvisSend")
        XCTAssertTrue(hasSelectableText("Hier ist die Auswertung", 20) || has("Hier ist die Auswertung", 2), "Antwort mit dem Bild fehlt")
        XCTAssertTrue(id("jarvisImage").waitForExistence(timeout: 15), "kein Vorschaubild unter der Antwort")
        XCTAssertTrue(has("Bild diagramm.png", 8), "Vorschaubild für diagramm.png fehlt")
        XCTAssertTrue(has("Bild kurve.svg", 8), "Vorschaubild für kurve.svg fehlt")
        XCTAssertFalse(has("Datei diagramm.png", 1), "das Bild steht zusätzlich als Marke da")
        // das PNG kommt verkleinert vom PC, die SVG-Datei ganz
        XCTAssertTrue(mockReceived("file_get", where: { (($0["path"] as? String) ?? "").hasSuffix("diagramm.png") && $0["thumb"] != nil }),
                      "file_get mit thumb für das Vorschaubild fehlt")
        XCTAssertTrue(mockReceived("file_get", where: { (($0["path"] as? String) ?? "").hasSuffix("kurve.svg") }), "file_get für die SVG-Datei fehlt")
        // Tastatur zu, damit beide Bilder im sichtbaren Teil des Verlaufs liegen
        if id("hideKeyboard").waitForExistence(timeout: 2) { id("hideKeyboard").tap(); settle(0.8) }
        settle(2)
        shot("jarvis-bild-im-chat")
        // Antippen öffnet das Bild im Vollbild, dafür lädt die App das Original
        tap("Bild diagramm.png", 5)
        XCTAssertTrue(has("Schließen", 8), "Vollbild des Bilds nicht geöffnet")
        XCTAssertTrue(mockReceived("file_get", where: { (($0["path"] as? String) ?? "").hasSuffix("diagramm.png") && $0["thumb"] == nil }),
                      "file_get für das Original fehlt")
        settle(2)
        shot("jarvis-bild-vollbild")
        tap("Schließen")
        settle(1)
        // die SVG-Datei öffnet sich ebenso, mit dem Knopf für den Quelltext
        tap("Bild kurve.svg", 5)
        XCTAssertTrue(has("Schließen", 8), "Vollbild der SVG-Datei nicht geöffnet")
        XCTAssertTrue(has("Quelltext zeigen", 8), "Knopf für den Quelltext der SVG-Datei fehlt")
        settle(2)
        shot("jarvis-svg-vollbild")
        tap("Schließen", soft: true)
    }

    /// Webseiten aus Jarvis-Antworten öffnen sich im Pop-up innerhalb von Relay (Martin, 20.12.2026): Eine HTML-Datei
    /// vom PC lädt in einem Blatt mit Web-Ansicht, samt dem Bild aus demselben Ordner. Das Mock-Gateway antwortet so
    /// auf eine Frage mit „Webseite“.
    /// Wetterfrage im Jarvis-Feld (Martin, 21.12.2026, H-1121: „Warum machst du daraus kein Popup?“): Die Antwort bringt
    /// die Wetterkarte mit. Sie öffnet sich als Pop-up mit Stunden bis zum Abend, und nach dem Schließen steht sie als
    /// Karte unter der Antwort; ein Tipp darauf öffnet das Pop-up wieder.
    func test37_JarvisWeatherPopup() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        typeInto("jarvisInput", "Wie ist das Wetter heute in Unterschleißheim?")
        tapID("jarvisSend")
        XCTAssertTrue(mockReceived("ask", where: { ($0["text"] as? String) == "Wie ist das Wetter heute in Unterschleißheim?" }), "ask fehlt")
        XCTAssertTrue(id("jarvisWeatherPopup").waitForExistence(timeout: 15), "Wetter-Pop-up nicht geöffnet")
        XCTAssertTrue(has("Unterschleißheim · heute -2° bis 7°", 5), "Ort mit Tiefst- und Höchstwert fehlt im Pop-up")
        XCTAssertTrue(has("5° · bewölkt", 3), "Temperatur jetzt fehlt im Pop-up")
        XCTAssertTrue(has("18 Uhr", 3), "Stundenleiste fehlt im Pop-up")
        settle(1)
        shot("jarvis-wetter-popup")
        id("jarvisWeatherPopup").swipeDown(velocity: .fast)
        settle(1.5)
        if id("jarvisWeatherPopup").exists { tapID("jarvisWeatherPopup") }
        settle(1)
        XCTAssertFalse(id("jarvisWeatherPopup").exists, "Pop-up lässt sich nicht schließen")
        XCTAssertTrue(id("jarvisWeatherCard").waitForExistence(timeout: 5), "Karte unter der Antwort fehlt")
        XCTAssertTrue(hasSelectableText("Jetzt 5 Grad", 5) || has("Jetzt 5 Grad", 2), "Textantwort fehlt")
        shot("jarvis-wetter-karte")
        tapID("jarvisWeatherCard")
        XCTAssertTrue(id("jarvisWeatherPopup").waitForExistence(timeout: 5), "Tipp auf die Karte öffnet das Pop-up nicht wieder")
    }

    /// „Noch einmal vorlesen“ neben dem Mikrofon (Martin, 22.12.2026, im Auto): Ohne Antwort gibt es den Knopf nicht. Mit
    /// Antwort liest ein Tipp sie vor, auch nach einem Stopp wieder, und ein Tipp während des Vorlesens beginnt von vorn.
    func test38_JarvisReplaysLastAnswer() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        XCTAssertFalse(id("jarvisReplay").exists, "Knopf zum Vorlesen ohne Antwort")
        typeInto("jarvisInput", "Wo ist der Bericht?")
        tapID("jarvisSend")
        XCTAssertTrue(id("jarvisReplay").waitForExistence(timeout: 20), "Knopf „Noch einmal vorlesen“ fehlt")
        XCTAssertEqual(id("jarvisReplay").label, "Letzte Antwort noch einmal vorlesen")
        let size = id("jarvisReplay").frame.size
        XCTAssertGreaterThanOrEqual(min(size.width, size.height), 44, "Tippfläche zu klein: \(size)")
        XCTAssertFalse(id("jarvisReplay").frame.intersects(id("jarvisMic").frame), "Knopf überdeckt das Mikrofon")
        XCTAssertFalse(id("jarvisStopSpeaking").exists, "eine getippte Frage wird nicht von selbst vorgelesen")
        shot("jarvis-noch-einmal-vorlesen")
        tapID("jarvisReplay")
        XCTAssertTrue(id("jarvisStopSpeaking").waitForExistence(timeout: 5), "der Knopf liest nicht vor")
        shot("jarvis-liest-noch-einmal")
        tapID("jarvisReplay")
        XCTAssertTrue(id("jarvisStopSpeaking").waitForExistence(timeout: 5), "ein zweiter Tipp beginnt nicht von vorn")
        tapID("jarvisStopSpeaking")
        settle(1)
        XCTAssertFalse(id("jarvisStopSpeaking").exists, "Vorlesen lässt sich nicht stoppen")
        tapID("jarvisReplay")
        XCTAssertTrue(id("jarvisStopSpeaking").waitForExistence(timeout: 5), "nach dem Stopp liest der Knopf nicht mehr vor")
    }

    /// Ein Tipp auf das Mikrofon, während die Antwort auf eine gesprochene Frage noch aussteht, beendet nur das Gespräch.
    /// Bis 0.4.27 blieb die Antwort danach stumm (Martin, 22.12.2026, H-1201).
    func test39_JarvisMicTapWhileWaitingKeepsAnswer() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        typeInto("jarvisInput", "Bitte langsam antworten")  // der Mock lässt sich damit über 10 s Zeit
        tapID("jarvisMic")
        XCTAssertTrue(has("Welche Sitzung braucht mich gerade?", 5), "Teilergebnis der Aufnahme fehlt")
        tapID("jarvisSend")
        XCTAssertTrue(id("jarvisTaken").waitForExistence(timeout: 8), "die gesprochene Frage ging nicht hinaus")
        tapID("jarvisMic")
        XCTAssertTrue(has("Die Antwort wird vorgelesen, sobald sie da ist.", 4), "Hinweis nach dem Tipp fehlt")
        XCTAssertFalse(id("jarvisStopSpeaking").exists, "es wird schon vorgelesen, der Test prüft das Warten nicht")
        shot("jarvis-antwort-kommt-noch")
        XCTAssertTrue(id("jarvisStopSpeaking").waitForExistence(timeout: 25), "die Antwort blieb nach dem Tipp stumm")
    }

    func test36_JarvisOpensWebPageInSheet() {
        launchConnected()
        mainMenu("Jarvis fragen")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 8), "Jarvis nicht geöffnet")
        typeInto("jarvisInput", "Zeig mir die Webseite")
        tapID("jarvisSend")
        XCTAssertTrue(hasSelectableText("Hier ist die Seite", 20) || has("Hier ist die Seite", 2), "Antwort mit der Seite fehlt")
        XCTAssertTrue(has("Datei seite.html", 15), "Marke für seite.html fehlt")
        settle(1.5)
        shot("jarvis-webseite-marke")
        // Antippen öffnet das Blatt mit der Web-Ansicht; die Seite und ihr Bild kommen vom PC
        tap("Datei seite.html", 5)
        // die Web-Ansicht trägt die Kennung jarvisWeb; ersatzweise zählt jede Web-Ansicht (in dieser Antwort gibt es sonst keine)
        let webOpen = { (t: TimeInterval) -> Bool in self.id("jarvisWeb").waitForExistence(timeout: t) || self.app.webViews.firstMatch.exists }
        XCTAssertTrue(webOpen(10), "Pop-up mit der Web-Ansicht nicht geöffnet")
        XCTAssertTrue(has("Schließen", 5), "Schließen-Knopf im Pop-up fehlt")
        XCTAssertTrue(mockReceived("file_get", where: { (($0["path"] as? String) ?? "").hasSuffix("seite.html") }, timeout: 15), "file_get für die Seite fehlt")
        XCTAssertTrue(mockReceived("file_get", where: { (($0["path"] as? String) ?? "").hasSuffix("docs/logo.png") }, timeout: 15),
                      "das Bild aus dem Ordner der Seite wurde nicht geladen")
        XCTAssertTrue(has("Relay Testseite", 10), "die Seite steht nicht im Pop-up")
        // nur Hinweise: der Titel, den das Skript der Seite setzt (JavaScript läuft), und die Knöpfe
        if !has("mit Skript", 3) { notes.append("Web-Pop-up: der vom Skript gesetzte Titel steht nicht da") }
        if !has("Neu laden", 2) { notes.append("Web-Pop-up: Knopf „Neu laden“ fehlt") }
        XCTAssertFalse(id("jarvisWebSafari").exists, "„In Safari öffnen“ bei einer Datei vom PC")
        settle(1.5)
        shot("jarvis-webseite-popup")
        tap("Schließen")
        settle(1)
        XCTAssertFalse(id("jarvisWeb").exists || app.webViews.firstMatch.exists, "Pop-up nach „Schließen“ noch offen")
        // der https-Link im Text öffnet dasselbe Blatt, mit „In Safari öffnen“ (nur Hinweis: Links in markierbarem
        // Text sind im Test nicht immer als eigenes Element zu fassen, und die Seite selbst braucht das Netz nicht)
        let link = app.links.matching(NSPredicate(format: "label CONTAINS[c] %@", "example.com")).firstMatch
        if link.exists {
            link.tap()
            if webOpen(8) {
                if !id("jarvisWebSafari").waitForExistence(timeout: 4) { notes.append("Web-Pop-up: „In Safari öffnen“ fehlt bei einer https-Seite") }
                shot("jarvis-webseite-https")
                tap("Schließen", soft: true)
            } else {
                notes.append("Jarvis: Tipp auf den https-Link öffnet kein Pop-up")
            }
        } else {
            notes.append("Jarvis: https-Link nicht als Element im Baum")
        }
    }
}
