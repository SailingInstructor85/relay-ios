import XCTest

/// Die Tab-Navigation: Heute, Dein Zug, Posteingang, Mehr. Läuft in der CI im Teil „design“.
final class TabTests: RelayTestCase {
    /// Heute zeigt die Abschnitte, eine Sitzungskarte öffnet den Chat, Zurück führt wieder zu Heute.
    func test01_HeuteOeffnetSitzung() {
        launchConnected()
        showTab(Self.tabToday)
        settle(1.5)
        shot("heute")
        expect("Braucht dich", 5)
        XCTAssertTrue(id("assistantCard").waitForExistence(timeout: 4), "Assistent-Karte fehlt")
        XCTAssertTrue(revealInPage("API Refactoring"), "Sitzungskarte fehlt auf Heute")
        tap("API Refactoring", 5)
        XCTAssertTrue(id("chatInput").waitForExistence(timeout: 8), "Chat nicht geöffnet")
        shot("heute-chat")
        XCTAssertFalse(app.tabBars.buttons["Heute"].isHittable, "Tab-Leiste im Chat sichtbar")
        back()
        settle(0.8)
        XCTAssertTrue(app.tabBars.buttons["Heute"].waitForExistence(timeout: 5), "Tab-Leiste nach dem Chat nicht zurück")
    }

    /// Die Eingabeleiste auf Heute stellt die Frage an Jarvis und öffnet dessen Ansicht.
    func test02_HeuteFragtJarvis() {
        launchConnected()
        showTab(Self.tabToday)
        settle(1)
        typeInto("todayInput", "Was läuft gerade?")
        shot("heute-eingabe")
        tapID("todaySend")
        settle(1.5)
        shot("heute-jarvis")
        XCTAssertTrue(mockReceived("ask", where: { ($0["text"] as? String) == "Was läuft gerade?" }), "ask mit der Frage fehlt")
        XCTAssertTrue(mockReceived("ask", where: { $0["upload"] == nil }, timeout: 2), "getippte Frage ist als Upload gekennzeichnet")
        XCTAssertTrue(id("jarvisInput").waitForExistence(timeout: 5), "Jarvis nicht geöffnet")
    }

    /// Dein Zug: eine Rückfrage wird direkt auf der Karte mit „Ja (Empfehlung)“ beantwortet.
    func test03_DeinZugRueckfrage() {
        launchConnected()
        ctl("trigger_rueckfrage")
        settle(3)
        showTab(Self.tabYourTurn)
        settle(1)
        shot("deinzug-rueckfrage")
        expect("Soll ich die alte Route", 6)
        tapID("turnYes")
        XCTAssertTrue(mockReceived("inbox_put"), "Antwort nicht per inbox_put gesendet")
        settle(1.5)
        shot("deinzug-nach-antwort")
    }

    /// Dein Zug: eine Freigabe wird auf der Karte freigegeben.
    func test04_DeinZugFreigabe() {
        launchConnected()
        ctl("trigger_send_request")
        settle(3)
        showTab(Self.tabYourTurn)
        settle(1)
        shot("deinzug-freigabe")
        expect("E-Mail freigeben?", 6)
        tapID("turnApprove")
        XCTAssertTrue(mockReceived("send_result", where: { $0["ok"] as? Bool == true }), "Freigabe nicht gesendet")
    }

    /// Wartende Sitzung in Dein Zug öffnet den Chat; Posteingang (Liste aus dem Mock) und Mehr stehen.
    func test05_TabsUndPosteingang() {
        launchConnected()
        showTab(Self.tabYourTurn)
        settle(1)
        XCTAssertTrue(revealInPage("Chat öffnen"), "keine wartende Sitzung in Dein Zug")
        tapID("turnOpenChat")
        XCTAssertTrue(id("chatInput").waitForExistence(timeout: 8), "Chat aus Dein Zug nicht geöffnet")
        showTab(Self.tabInbox)
        expect("Unterlagen für Donnerstag", 10)
        shot("posteingang")
        showTab(Self.tabMore)
        expect("Einstellungen", 4)
        expect("Nutzung & Limits", 4)
        shot("mehr")
        showSessions()
        expect("Laufend", 4)
    }

    /// Wartet, bis ein Text nicht mehr zu sehen ist.
    private func gone(_ s: String, _ timeout: TimeInterval = 8) -> Bool {
        let end = Date().addingTimeInterval(timeout)
        repeat {
            if find(s) == nil { return true }
            Thread.sleep(forTimeInterval: 0.4)
        } while Date() < end
        return false
    }

    /// Dein Zug: „Erledigt“ schließt eine Rückfrage ohne Antwort (nach Nachfrage). Der PC bekommt „(verworfen)“.
    func test06_DeinZugRueckfrageErledigt() {
        launchConnected()
        ctl("trigger_rueckfrage")
        settle(3)
        showTab(Self.tabYourTurn)
        settle(1)
        expect("Soll ich die alte Route", 6)
        tapID("turnDismiss")
        settle(0.8)
        shot("deinzug-rueckfrage-erledigt")
        tap("Ohne Antwort schließen", 4, exact: true)
        XCTAssertTrue(mockReceived("inbox_put", where: { p in
            ((p["items"] as? [[String: Any]])?.first?["app"] as? String) == "rueckfrage" && ((p["items"] as? [[String: Any]])?.first?["text"] as? String) == "(verworfen)"
        }), "„(verworfen)“ nicht per inbox_put gesendet")
        XCTAssertTrue(gone("Soll ich die alte Route"), "verworfene Rückfrage steht noch in Dein Zug")
    }

    /// Eine am PC beantwortete Rückfrage (Ereignis rueckfrage_resolved) verschwindet aus Dein Zug und zeigt in den
    /// Hinweisen die Antwort vom PC.
    func test07_RueckfrageAmPCBeantwortet() {
        launchConnected()
        ctl("trigger_rueckfrage")
        settle(3)
        showTab(Self.tabYourTurn)
        settle(1)
        expect("Soll ich die alte Route", 6)
        ctl("trigger_rueckfrage_pc")
        XCTAssertTrue(gone("Soll ich die alte Route", 10), "am PC beantwortete Rückfrage steht noch in Dein Zug")
        shot("deinzug-am-pc-beantwortet")
        mainMenu("Hinweise")
        settle(1.5)
        tap("Rückfrage R1", soft: true)
        settle(1.5)
        expect("Beantwortet: nein, behalten", 4, soft: true)
        shot("rueckfrage-am-pc-beantwortet")
    }

    /// App in den Hintergrund und wieder nach vorn (wie „App öffnen“).
    private func reopenApp() {
        XCUIDevice.shared.press(.home)
        settle(2)
        app.activate()
        settle(1)
    }

    /// Beim Öffnen der App geht das Blatt „Rückfrage jetzt“ mit der ältesten offenen Rückfrage auf (voller Wortlaut,
    /// Kontext, Empfehlung). „Später“ schließt es, beim nächsten Öffnen bleibt es zu, die Karte in Dein Zug bleibt.
    func test08_RueckfrageBlattSpaeter() {
        launchConnected()
        ctl("trigger_rueckfrage")
        settle(3)
        XCTAssertFalse(id("promptLater").exists, "Blatt darf nicht mitten in der Nutzung aufgehen")
        reopenApp()
        XCTAssertTrue(id("promptLater").waitForExistence(timeout: 25), "Blatt mit der offenen Rückfrage fehlt nach dem Öffnen")
        expect("Soll ich die alte Route", 4)
        expect("seit 2024 nicht mehr genutzt", 3, soft: true)
        expect("1 offene Rückfrage", 3, soft: true)
        shot("rueckfrage-blatt")
        tapID("promptLater")
        settle(1.5)
        XCTAssertFalse(id("promptLater").exists, "Blatt nach „Später“ noch offen")
        reopenApp()
        settle(6)
        XCTAssertFalse(id("promptLater").exists, "Blatt kommt nach „Später“ ohne neue Rückfrage wieder")
        showTab(Self.tabYourTurn)
        expect("Soll ich die alte Route", 6)
    }

    /// Im Blatt nimmt „Ja (Empfehlung)“ die Empfehlung an: Antwort „ja“ geht zum PC, das Blatt schließt sich.
    func test09_RueckfrageBlattJa() {
        launchConnected()
        ctl("trigger_rueckfrage")
        settle(3)
        reopenApp()
        XCTAssertTrue(id("promptYes").waitForExistence(timeout: 25), "Blatt mit der offenen Rückfrage fehlt nach dem Öffnen")
        tapID("promptYes")
        XCTAssertTrue(mockReceived("inbox_put", where: { p in
            ((p["items"] as? [[String: Any]])?.first?["app"] as? String) == "rueckfrage" && ((p["items"] as? [[String: Any]])?.first?["text"] as? String) == "ja"
        }), "Antwort „ja“ nicht per inbox_put gesendet")
        settle(2)
        XCTAssertFalse(id("promptYes").exists, "Blatt nach der Antwort noch offen")
        shot("rueckfrage-blatt-beantwortet")
    }

    /// Im Blatt stehen am Antwortfeld die Büroklammer und das Mikrofon wie im Jarvis-Chat. Das Mikrofon legt das
    /// Gesprochene ins Feld (im Simulator „hört“ die App einen festen Satz), „Antworten“ schickt es zum PC.
    func test11_RueckfrageBlattMikrofonUndAnhang() {
        let phrase = "Welche Sitzung braucht mich gerade?"
        launchConnected()
        ctl("trigger_rueckfrage")
        settle(3)
        reopenApp()
        XCTAssertTrue(id("promptSend").waitForExistence(timeout: 25), "Blatt mit der offenen Rückfrage fehlt nach dem Öffnen")
        XCTAssertTrue(id("promptAttach").exists, "Büroklammer fehlt im Antwortfenster der Rückfrage")
        XCTAssertTrue(id("promptMic").exists, "Mikrofon fehlt im Antwortfenster der Rückfrage")
        XCTAssertTrue(id("promptLater").exists, "„Später“ fehlt im Antwortfenster")
        shot("rueckfrage-blatt-mikrofon-anhang")
        tapID("promptMic")
        XCTAssertTrue(has(phrase, 6), "Teilergebnis der Aufnahme fehlt")
        shot("rueckfrage-blatt-hoert")
        tapID("promptMic")  // Stopp: der Text kommt ins Antwortfeld
        settle(1.5)
        let field = id("promptAnswer")
        XCTAssertTrue(field.waitForExistence(timeout: 3), "Antwortfeld fehlt")
        XCTAssertTrue((field.value as? String)?.contains(phrase) == true, "Diktat nicht im Antwortfeld: \(String(describing: field.value))")
        shot("rueckfrage-blatt-diktat-im-feld")
        tapID("promptSend")
        XCTAssertTrue(mockReceived("inbox_put", where: { p in
            ((p["items"] as? [[String: Any]])?.first?["app"] as? String) == "rueckfrage" && ((p["items"] as? [[String: Any]])?.first?["text"] as? String) == phrase
        }), "diktierte Antwort nicht per inbox_put gesendet")
        settle(2)
        XCTAssertFalse(id("promptSend").exists, "Blatt nach der Antwort noch offen")
    }

    /// Smart Home im Tab „Mehr“: „HDMI 2 aktivieren“ schickt nur Gerät und Aktionsnamen ans Gateway, die Rückmeldung
    /// des Skripts steht danach fest über der Liste. Der Fernseher steht unter dem Licht.
    func test10_SmartHomeFernseher() {
        launchConnected()
        showTab(Self.tabMore)
        expect("Smart Home", 5)
        tap("Smart Home", 4)
        expect("Fernseher einschalten", 5)
        expect("Fernseher ausschalten", 3)
        shot("smarthome")
        XCTAssertTrue(reveal("HDMI 2 aktivieren"), "Zeile HDMI 2 nicht erreichbar")
        tapID("smartHome.hdmi2")
        XCTAssertTrue(mockReceived("smart_home", where: { ($0["device"] as? String) == "tv" && ($0["action"] as? String) == "hdmi2" }),
                      "smart_home mit HDMI 2 nicht aufgerufen")
        expect("Umgeschaltet auf HDMI 2", 6)
        shot("smarthome-ergebnis")
    }

    /// Licht steht über dem Fernseher: Raum wählen, Stimmung antippen. An den PC geht nur der Name der Stimmung, die
    /// Bestätigung der Bridge steht oben. Meldet eine Lampe den Zustand nicht, nennt die Seite sie.
    func test16_SmartHomeLicht() {
        launchConnected()
        showTab(Self.tabMore)
        tap("Smart Home", 5)
        expect("Ein, gemütlich", 5)
        expect("Hell, grell", 3)
        shot("smarthome-licht-wohnzimmer")
        tapID("smartHome.light.wohnzimmer.lesen")
        XCTAssertTrue(mockReceived("smart_home", where: { ($0["device"] as? String) == "light" && ($0["action"] as? String) == "wohnzimmer.lesen" }),
                      "Stimmung Lesen nicht aufgerufen")
        expect("Die Bridge bestätigt 7 von 7 Lampen", 6)
        expect("Wohnzimmer: Lesen", 3)
        tap("Alle", 4, exact: true)
        expect("Wohnung putzen", 4)
        expect("Gemütlich für alle", 3)
        XCTAssertFalse(id("smartHome.light.wohnzimmer.lesen").exists, "Zeilen des Wohnzimmers stehen noch da")
        tapID("smartHome.light.alle.putzen")
        XCTAssertTrue(mockReceived("smart_home", where: { ($0["action"] as? String) == "alle.putzen" }), "Wohnung putzen nicht aufgerufen")
        expect("Die Bridge bestätigt 14 von 14 Lampen", 6)
        shot("smarthome-licht-alle")
        tap("Bad", 4, exact: true)
        tapID("smartHome.light.bad.on")
        expect("Nicht geklappt: Bad Spot links", 6)
        shot("smarthome-licht-fehler")
    }

    /// Kinolicht: Der Kino-Modus geht als fester Aktionsname an den PC. Im Simulator fehlen LiDAR und Kamera, dort
    /// erklärt die Seite, was fehlt, statt eine leere Ansicht zu öffnen.
    func test18_Kinolicht() {
        launchConnected()
        showTab(Self.tabMore)
        tap("Smart Home", 5)
        XCTAssertTrue(reveal("Kinolicht"), "Zeile Kinolicht nicht erreichbar")
        tapID("smartHome.kino")
        expect("Raum scannen", 5)
        tapID("kino.on")
        XCTAssertTrue(mockReceived("smart_home", where: { ($0["device"] as? String) == "kino" && ($0["action"] as? String) == "on" }),
                      "Kino-Modus nicht eingeschaltet")
        expect("Kino-Modus ist an", 6)
        shot("kinolicht")
        tapID("kino.scan")
        expect("kann keinen Raum scannen", 4)
        tapID("kino.film")
        expect("hat keine Kamera", 4)
        tapID("kino.off")
        expect("Kino-Modus ist aus", 6)
    }

    /// Heizung steht zwischen Licht und Fernseher: Die Werte kommen beim Öffnen von der Fritzbox. Plus schickt ein
    /// halbes Grad mehr für den Raum, die Rückmeldung sagt „an die Fritzbox gesendet“ und nennt die Wartezeit des
    /// Reglers. Das Badezimmer steht auf „aus“: Ein Tipp auf den Sollwert öffnet die Auswahl, „Senden“ schickt 20 Grad.
    func test17_SmartHomeHeizung() {
        launchConnected()
        showTab(Self.tabMore)
        tap("Smart Home", 5)
        XCTAssertTrue(mockReceived("smart_home", where: { ($0["device"] as? String) == "heating" && ($0["action"] as? String) == "status" }),
                      "Heizung beim Öffnen nicht abgefragt")
        XCTAssertTrue(reveal("Badezimmer"), "Abschnitt Heizung nicht erreichbar")
        expect("21,0 °C", 6)
        expect("Ist 21,5 °C", 3)
        expect("Ist 19,0 °C", 3)
        shot("smarthome-heizung")
        tapID("smartHome.heating.wohnzimmer.plus")
        XCTAssertTrue(mockReceived("smart_home", where: { p in
            (p["action"] as? String) == "set" && (p["room"] as? String) == "wohnzimmer" && (p["temp"] as? Double) == 21.5
        }), "Sollwert 21,5 für das Wohnzimmer nicht gesendet")
        expect("Wohnzimmer: 21,5 °C an die Fritzbox gesendet", 6)
        expect("bis zu 15 Minuten", 3)
        XCTAssertEqual(id("smartHome.heating.wohnzimmer.soll").label, "Sollwert Wohnzimmer 21,5 °C")
        shot("smarthome-heizung-gesendet")
        // Badezimmer ist aus: Plus und Minus sind grau, der Sollwert lässt sich direkt wählen
        XCTAssertEqual(id("smartHome.heating.bad.soll").label, "Sollwert Badezimmer aus")
        XCTAssertFalse(id("smartHome.heating.bad.plus").isEnabled, "Plus beim ausgeschalteten Regler aktiv")
        tapID("smartHome.heating.bad.soll")
        expect("Sollwert Badezimmer", 4)
        shot("smarthome-heizung-auswahl")
        tapID("smartHome.heating.send")
        XCTAssertTrue(mockReceived("smart_home", where: { p in
            (p["action"] as? String) == "set" && (p["room"] as? String) == "bad" && (p["temp"] as? Double) == 20
        }), "Sollwert 20 für das Badezimmer nicht gesendet")
        expect("Badezimmer: 20,0 °C an die Fritzbox gesendet", 6)
        XCTAssertEqual(id("smartHome.heating.bad.soll").label, "Sollwert Badezimmer 20,0 °C")
    }

    /// Signatur läuft in zweieinhalb Tagen ab (künstliches Datum): Der Hinweis steht oben in der App und nennt das WLAN.
    /// Dazu liegt in der Quelle eine neuere Version: „Mehr“ zeigt die Zeile mit „Aktualisieren“ und den Satz zum WLAN.
    /// In den Einstellungen steht das Ablaufdatum, und es geht mit dem Nutzungsprotokoll an den PC.
    /// Beim Öffnen fragt zuerst das Pop-up „Neue Version 9.9.9, jetzt aktualisieren?“. „Später“ schließt es, die Zeilen
    /// zum Update bleiben stehen (auch im Abschnitt „Status“ der Einstellungen).
    func test12_SignaturHinweisUndUpdate() {
        launch(extraEnv: ["RELAY_UI_SIGN_DAYS": "2.5", "RELAY_UI_UPDATE": "9.9.9"])
        // Das Pop-up liegt über allem. Erst beantworten, dann auf den Startbildschirm warten und Tabs wählen.
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 60), "Pop-up zum Update fehlt beim Öffnen")
        expect("Neue Version 9.9.9, jetzt aktualisieren?", 3)
        expect("nach unten ziehen", 3)
        XCTAssertTrue(alert.buttons["Aktualisieren"].exists, "Knopf „Aktualisieren“ fehlt im Pop-up")
        shot("update-popup")
        alert.buttons["Später"].tap()
        settle(1)
        XCTAssertFalse(app.alerts.firstMatch.exists, "Pop-up bleibt nach „Später“ stehen")
        XCTAssertTrue(waitHome(60), "Startbildschirm nicht geladen")
        settle(1)
        showSessions()
        let banner = id("signBanner")
        XCTAssertTrue(banner.waitForExistence(timeout: 5), "Hinweis zur Signatur fehlt bei 2,5 Tagen Rest")
        XCTAssertTrue(banner.label.contains("in 2 Tagen ab"), "Hinweistext: \(banner.label)")
        XCTAssertTrue(banner.label.hasPrefix("Laut Installation"), "Hinweis nennt die Herkunft nicht: \(banner.label)")
        XCTAssertTrue(banner.label.contains("WLAN"), "Hinweis nennt das WLAN nicht: \(banner.label)")
        XCTAssertTrue(id("signBannerStore").exists, "Knopf „SideStore öffnen“ fehlt im Hinweis")
        shot("signatur-hinweis")
        showTab(Self.tabMore)
        XCTAssertTrue(id("updateRow").waitForExistence(timeout: 5), "Zeile zum Update fehlt in „Mehr“")
        expect("Update 9.9.9 verfügbar", 3)
        expect("Aktualisieren geht nur im WLAN mit LocalDevVPN", 3)
        expect("Einstellungen", 3)
        shot("mehr-update")
        mainMenu("Einstellungen")
        settle(1)
        XCTAssertTrue(reveal("Update 9.9.9 verfügbar"), "Update-Zeile fehlt im Abschnitt „Status“ der Einstellungen")
        XCTAssertTrue(id("statusUpdate").exists, "Kennung der Update-Zeile im Abschnitt „Status“ fehlt")
        XCTAssertTrue(reveal("Signatur gültig bis"), "Ablaufdatum fehlt in den Einstellungen")
        XCTAssertTrue(id("signLine").label.contains("noch 2 Tage"), "Zeile: \(id("signLine").label)")
        XCTAssertTrue(id("updateLine").exists, "Update-Zeile fehlt im Abschnitt „App und Signatur“")
        shot("einstellungen-signatur")
        reveal("Protokoll jetzt senden")
        tapID("usageSend")
        XCTAssertTrue(mockReceived("usage_put", where: { p in
            ((p["items"] as? [[String: Any]]) ?? []).contains { ($0["action"] as? String) == "signatur" && (($0["detail"] as? String) ?? "").hasPrefix("signatur_bis=20") }
        }, timeout: 10), "Ablaufdatum nicht im Nutzungsprotokoll")
    }

    /// Mehr als drei Tage Rest und kein Update: kein Hinweis oben, keine Update-Zeile. Das Datum steht trotzdem in den
    /// Einstellungen.
    func test13_SignaturOhneHinweis() {
        launchConnected(extraEnv: ["RELAY_UI_SIGN_DAYS": "6.5"])
        settle(1)
        XCTAssertFalse(id("signBanner").exists, "Hinweis zur Signatur schon bei 6,5 Tagen Rest")
        showTab(Self.tabMore)
        expect("Einstellungen", 4)
        XCTAssertFalse(id("updateRow").exists, "Update-Zeile ohne neuere Version")
        mainMenu("Einstellungen")
        settle(1)
        XCTAssertTrue(reveal("Signatur gültig bis"), "Ablaufdatum fehlt in den Einstellungen")
        XCTAssertTrue(id("signLine").label.contains("noch 6 Tage"), "Zeile: \(id("signLine").label)")
        XCTAssertFalse(id("updateLine").exists, "Update-Zeile in den Einstellungen ohne neuere Version")
        shot("einstellungen-signatur-6-tage")
    }

    /// Die nächtliche Erneuerung in SideStore ändert das Datum im Bundle nicht (2026-12-01). Der Hinweis sagt deshalb
    /// „Laut Installation“, und „In SideStore erneuert“ setzt sieben Tage ab jetzt: Hinweis weg, Zeile „laut Bestätigung“.
    func test14_SignaturErneuertBestaetigen() {
        launchConnected(extraEnv: ["RELAY_UI_SIGN_DAYS": "2.5"])
        let banner = id("signBanner")
        XCTAssertTrue(banner.waitForExistence(timeout: 5), "Hinweis zur Signatur fehlt bei 2,5 Tagen Rest")
        XCTAssertTrue(banner.label.hasPrefix("Laut Installation"), "Hinweis nennt die Herkunft nicht: \(banner.label)")
        XCTAssertTrue(id("signBannerConfirmed").exists, "Knopf „In SideStore erneuert“ fehlt im Hinweis")
        tapID("signBannerConfirmed")
        settle(1)
        XCTAssertFalse(id("signBanner").exists, "Hinweis bleibt nach der Bestätigung stehen")
        showTab(Self.tabMore)
        expect("Einstellungen", 4)
        mainMenu("Einstellungen")
        settle(1)
        XCTAssertTrue(reveal("Signatur gültig bis"), "Ablaufdatum fehlt in den Einstellungen")
        let line = id("signLine").label
        XCTAssertTrue(line.contains("laut Bestätigung"), "Zeile: \(line)")
        XCTAssertTrue(line.contains("noch 6 Tage") || line.contains("noch 7 Tage"), "Zeile: \(line)")
        shot("einstellungen-signatur-bestaetigt")
    }

    /// Das Pop-up zum Update kommt je Version nur einmal: „Aktualisieren“ schließt es und versucht LocalDevVPN und
    /// SideStore zu öffnen (im Simulator gibt es beide nicht, „Mehr“ sagt das). Nach einem Neustart der App
    /// (Einstellungen bleiben) fragt Relay für dieselbe Version nicht noch einmal. Die Zeile unter „Mehr“ bleibt.
    func test15_UpdatePopupNurEinmalJeVersion() {
        launch(extraEnv: ["RELAY_UI_UPDATE": "9.9.9"])
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 60), "Pop-up zum Update fehlt beim Öffnen")
        XCTAssertTrue(alert.buttons["Später"].exists, "Knopf „Später“ fehlt im Pop-up")
        alert.buttons["Aktualisieren"].tap()
        settle(1)
        // LocalDevVPN und SideStore gibt es im Simulator nicht: Die App bleibt vorn, das Pop-up ist weg.
        XCTAssertFalse(app.alerts.firstMatch.exists, "Pop-up bleibt nach „Aktualisieren“ stehen")
        XCTAssertTrue(waitHome(60), "Startbildschirm nicht geladen")
        // Die Kette (erst LocalDevVPN, dann SideStore) ist durchgelaufen und sagt, dass sich keins von beiden öffnen ließ.
        showTab(Self.tabMore)
        XCTAssertTrue(id("updateRow").waitForExistence(timeout: 5), "Zeile zum Update fehlt in „Mehr“")
        expect("Weder LocalDevVPN noch SideStore ließen sich von hier öffnen", 5)
        shot("mehr-update-weg-gescheitert")
        app.terminate()
        launch(keep: true, extraEnv: ["RELAY_UI_UPDATE": "9.9.9"])
        XCTAssertTrue(waitHome(60), "App nach dem Neustart nicht verbunden")
        settle(2)
        XCTAssertFalse(app.alerts.firstMatch.exists, "Pop-up kommt für dieselbe Version nach dem Neustart wieder")
        showTab(Self.tabMore)
        XCTAssertTrue(id("updateRow").waitForExistence(timeout: 5), "Zeile zum Update fehlt in „Mehr“ nach beantwortetem Pop-up")
        shot("mehr-update-nach-popup")
    }
}
