import XCTest
@testable import RelayCore

final class SigningTests: XCTestCase {
    private let berlin = TimeZone(identifier: "Europe/Berlin")!

    private func date(_ iso: String) -> Date { ISO8601DateFormatter().date(from: iso)! }

    /// Aufbau wie eine echte `embedded.mobileprovision`: binärer Umschlag, darin die Plist im Klartext.
    private func profile(_ plist: String) -> Data {
        var d = Data([0x30, 0x82, 0x1f, 0xa3, 0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x07, 0x02, 0xff, 0xfe, 0x00])
        d.append(Data(plist.utf8))
        d.append(Data([0xa0, 0x82, 0x0d, 0x3c, 0x30, 0x82, 0x04, 0x44, 0xff, 0x00, 0x80]))
        return d
    }

    private func plist(expiration: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
        <dict>
        \t<key>AppIDName</key>
        \t<string>Relay</string>
        \t<key>CreationDate</key>
        \t<date>2026-11-25T22:18:03Z</date>
        \t<key>ExpirationDate</key>
        \t\(expiration)
        \t<key>Name</key>
        \t<string>iOS Team Provisioning Profile: dev.relay.ios</string>
        \t<key>TimeToLive</key>
        \t<integer>7</integer>
        </dict>
        </plist>
        """
    }

    // MARK: Parser

    func testExpirationFromProfile() {
        let d = profile(plist(expiration: "<date>2026-12-02T22:18:03Z</date>"))
        XCTAssertEqual(Provisioning.expiration(in: d), date("2026-12-02T22:18:03Z"))
    }

    func testExpirationIsNotTheCreationDate() {
        let d = profile(plist(expiration: "<date>2026-12-02T22:18:03Z</date>"))
        XCTAssertNotEqual(Provisioning.expiration(in: d), date("2026-11-25T22:18:03Z"))
    }

    func testExpiredProfileStillParses() {
        let exp = Provisioning.expiration(in: profile(plist(expiration: "<date>2026-11-01T08:00:00Z</date>")))
        XCTAssertEqual(exp, date("2026-11-01T08:00:00Z"))
        XCTAssertTrue(SigningStatus(expiry: exp!, now: date("2026-11-26T20:00:00Z")).expired)
    }

    func testMissingFileOrKey() {
        XCTAssertNil(Provisioning.expiration(in: Data()))
        let ohne = plist(expiration: "<date>2026-12-02T22:18:03Z</date>").replacingOccurrences(of: "ExpirationDate", with: "Anderes")
        XCTAssertNil(Provisioning.expiration(in: profile(ohne)))
    }

    func testBrokenProfiles() {
        // nur Binärdaten
        XCTAssertNil(Provisioning.expiration(in: Data([0x30, 0x82, 0xff, 0x00, 0x01, 0xfe])))
        // Plist abgeschnitten, kein </plist>
        let cut = plist(expiration: "<date>2026-12-02T22:18:03Z</date>").replacingOccurrences(of: "</plist>", with: "")
        XCTAssertNil(Provisioning.expiration(in: profile(cut)))
        // Datum unlesbar
        XCTAssertNil(Provisioning.expiration(in: profile(plist(expiration: "<date>übermorgen</date>"))))
        // Wert ist kein Datum: das Datum dahinter gehört zu einem anderen Schlüssel
        let other = plist(expiration: "<string>nie</string>\n\t<key>Später</key>\n\t<date>2027-01-01T00:00:00Z</date>")
        XCTAssertNil(Provisioning.expiration(in: profile(other)))
    }

    // MARK: Texte

    func testLineSixDays() {
        // 02.12.2026 22:18 UTC ist in Berlin 23:18 am Mittwoch
        let st = SigningStatus(expiry: date("2026-12-02T22:18:00Z"), now: date("2026-11-26T19:30:00Z"))
        XCTAssertEqual(st.line(timeZone: berlin), "Signatur gültig bis Mi, 02.12., noch 6 Tage (laut Installation)")
        XCTAssertFalse(st.warn)
        XCTAssertFalse(st.expired)
    }

    func testDayFollowsTheTimeZone() {
        // 23:30 UTC am Mittwoch ist in Berlin schon Donnerstag
        let st = SigningStatus(expiry: date("2026-12-02T23:30:00Z"), now: date("2026-11-26T19:30:00Z"))
        XCTAssertEqual(st.dayText(timeZone: berlin), "Do, 03.12.")
        XCTAssertEqual(st.timeText(timeZone: berlin), "00:30 Uhr")
        XCTAssertEqual(st.dayText(timeZone: TimeZone(identifier: "UTC")!), "Mi, 02.12.")
    }

    func testWarnFromThreeDays() {
        let exp = date("2026-12-02T22:18:00Z")
        XCTAssertFalse(SigningStatus(expiry: exp, now: exp.addingTimeInterval(-3 * 86400 - 60)).warn)
        XCTAssertTrue(SigningStatus(expiry: exp, now: exp.addingTimeInterval(-3 * 86400)).warn)
        XCTAssertTrue(SigningStatus(expiry: exp, now: exp.addingTimeInterval(-3600)).warn)
        XCTAssertTrue(SigningStatus(expiry: exp, now: exp.addingTimeInterval(60)).warn)
    }

    func testRemainingText() {
        let exp = date("2026-12-02T22:18:00Z")
        func t(_ secs: Double) -> String { SigningStatus(expiry: exp, now: exp.addingTimeInterval(-secs)).remainingText }
        XCTAssertEqual(t(6 * 86400 + 5000), "6 Tage")
        XCTAssertEqual(t(2 * 86400), "2 Tage")
        XCTAssertEqual(t(2 * 86400 - 1), "1 Tag")
        XCTAssertEqual(t(86400), "1 Tag")
        XCTAssertEqual(t(86400 - 1), "23 Stunden")
        XCTAssertEqual(t(2 * 3600), "2 Stunden")
        XCTAssertEqual(t(3600 + 10), "1 Stunde")
        XCTAssertEqual(t(600), "weniger als 1 Stunde")
    }

    func testBannerAndExpiredTexts() {
        let exp = date("2026-12-02T22:18:00Z")
        // Bestätigtes Datum: sichere Aussage
        let soon = SigningStatus(expiry: exp, now: exp.addingTimeInterval(-2 * 86400 - 100), source: .confirmed)
        XCTAssertEqual(soon.bannerTitle(timeZone: berlin), "Die Signatur von Relay läuft in 2 Tagen ab (Mi, 02.12., 23:18 Uhr).")
        XCTAssertEqual(SigningStatus(expiry: exp, now: exp.addingTimeInterval(-86400 - 5), source: .confirmed).bannerTitle(timeZone: berlin),
                       "Die Signatur von Relay läuft in 1 Tag ab (Mi, 02.12., 23:18 Uhr).")
        XCTAssertEqual(SigningStatus(expiry: exp, now: exp.addingTimeInterval(-5 * 3600 - 5), source: .confirmed).bannerTitle(timeZone: berlin),
                       "Die Signatur von Relay läuft in 5 Stunden ab (Mi, 02.12., 23:18 Uhr).")
        let over = SigningStatus(expiry: exp, now: exp.addingTimeInterval(3600), source: .confirmed)
        XCTAssertTrue(over.expired)
        XCTAssertEqual(over.line(timeZone: berlin), "Signatur laut Bestätigung abgelaufen seit Mi, 02.12., 23:18 Uhr")
        XCTAssertEqual(over.bannerTitle(timeZone: berlin), "Die Signatur von Relay ist abgelaufen (Mi, 02.12., 23:18 Uhr).")
        XCTAssertTrue(SigningStatus.wifiHint.contains("WLAN"))
    }

    func testUsageDetail() {
        let st = SigningStatus(expiry: date("2026-12-02T22:18:00Z"), now: date("2026-11-26T19:30:00Z"))
        XCTAssertEqual(st.usageDetail, "signatur_bis=2026-12-02T22:18:00Z quelle=installation")
        let c = SigningStatus(expiry: date("2026-12-02T22:18:00Z"), now: date("2026-11-26T19:30:00Z"), source: .confirmed)
        XCTAssertEqual(c.usageDetail, "signatur_bis=2026-12-02T22:18:00Z quelle=bestaetigt")
    }

    // MARK: Herkunft des Datums (2026-12-01: SideStore erneuert nur die Profile auf dem Gerät, nicht das Bundle)

    /// Der Fall vom 01.12.2026: Bundle sagt Fr 04.12. 21:36, SideStore hat am 01.12. erneuert.
    func testInstallDateIsNotPresentedAsCertain() {
        let exp = date("2026-12-04T20:36:00Z")
        let st = SigningStatus(expiry: exp, now: date("2026-12-01T20:41:00Z"))
        XCTAssertEqual(st.source, .install)
        XCTAssertTrue(st.warn)
        XCTAssertEqual(st.bannerTitle(timeZone: berlin),
                       "Laut Installation läuft die Signatur von Relay in 2 Tagen ab (Fr, 04.12., 21:36 Uhr). Hat SideStore sie inzwischen erneuert, gilt das Datum dort unter „My Apps“.")
        XCTAssertTrue(st.sourceNote.contains("My Apps"))
        let over = SigningStatus(expiry: exp, now: exp.addingTimeInterval(60))
        XCTAssertEqual(over.line(timeZone: berlin), "Signatur laut Installation abgelaufen seit Fr, 04.12., 21:36 Uhr")
        XCTAssertTrue(over.bannerTitle(timeZone: berlin).hasPrefix("Laut Installation wäre die Signatur von Relay abgelaufen"))
    }

    func testEffectiveTakesTheLaterDate() {
        let install = date("2026-12-04T20:36:00Z")
        let confirmed = SigningExpiry.confirmedExpiry(at: date("2026-12-01T20:41:00Z"))
        XCTAssertEqual(confirmed, date("2026-12-08T20:41:00Z"))
        let e = SigningExpiry.effective(install: install, confirmed: confirmed)
        XCTAssertEqual(e?.date, confirmed)
        XCTAssertEqual(e?.source, .confirmed)
        // Nach einem Update ist das Bundle wieder neuer als eine alte Bestätigung
        let newer = date("2026-12-10T08:00:00Z")
        XCTAssertEqual(SigningExpiry.effective(install: newer, confirmed: confirmed)?.source, .install)
        XCTAssertEqual(SigningExpiry.effective(install: newer, confirmed: confirmed)?.date, newer)
        XCTAssertEqual(SigningExpiry.effective(install: confirmed, confirmed: confirmed)?.source, .install)
        XCTAssertEqual(SigningExpiry.effective(install: nil, confirmed: confirmed)?.source, .confirmed)
        XCTAssertEqual(SigningExpiry.effective(install: install, confirmed: nil)?.source, .install)
        XCTAssertNil(SigningExpiry.effective(install: nil, confirmed: nil))
    }

    func testConfirmationEndsTheWarning() {
        let now = date("2026-12-01T20:41:00Z")
        let e = SigningExpiry.effective(install: date("2026-12-04T20:36:00Z"), confirmed: SigningExpiry.confirmedExpiry(at: now))!
        let st = SigningStatus(expiry: e.date, now: now, source: e.source)
        XCTAssertFalse(st.warn)
        XCTAssertEqual(st.line(timeZone: berlin), "Signatur gültig bis Di, 08.12., noch 7 Tage (laut Bestätigung)")
    }

    func testUpdateHintNamesPullToRefresh() {
        XCTAssertTrue(AppUpdate.hint.hasPrefix("Aktualisieren geht nur im WLAN mit LocalDevVPN."))
        XCTAssertTrue(AppUpdate.hint.contains("nach unten"))
        XCTAssertTrue(AppUpdate.hint.contains("„Update“ tippen"))
    }

    func testReminderTextsCarryTheSource() {
        let exp = date("2026-12-02T22:18:00Z")
        let inst = SigningReminders.plan(expiry: exp, now: exp.addingTimeInterval(-6 * 86400), timeZone: berlin)
        XCTAssertTrue(inst.allSatisfy { $0.body.hasPrefix("Laut Installation") })
        let conf = SigningReminders.plan(expiry: exp, now: exp.addingTimeInterval(-6 * 86400), source: .confirmed, timeZone: berlin)
        XCTAssertTrue(conf.allSatisfy { $0.body.hasPrefix("Die Signatur von Relay läuft") })
    }

    // MARK: Mitteilungen

    func testRemindersAllThreeWhenFarAway() {
        let exp = date("2026-12-02T22:18:00Z")
        let plan = SigningReminders.plan(expiry: exp, now: exp.addingTimeInterval(-6 * 86400), timeZone: berlin)
        XCTAssertEqual(plan.map(\.id), ["sign-72", "sign-48", "sign-24"])
        XCTAssertEqual(plan.map(\.fire), [72, 48, 24].map { exp.addingTimeInterval(-Double($0) * 3600) })
        XCTAssertTrue(plan[0].body.contains("in 3 Tagen ab"))
        XCTAssertTrue(plan[1].body.contains("in 2 Tagen ab"))
        XCTAssertTrue(plan[2].body.contains("in 1 Tag ab"))
        XCTAssertTrue(plan.allSatisfy { $0.body.contains("WLAN") })
    }

    func testRemindersOnlyFutureOnes() {
        let exp = date("2026-12-02T22:18:00Z")
        XCTAssertEqual(SigningReminders.plan(expiry: exp, now: exp.addingTimeInterval(-50 * 3600)).map(\.id), ["sign-48", "sign-24"])
        XCTAssertEqual(SigningReminders.plan(expiry: exp, now: exp.addingTimeInterval(-10 * 3600)).map(\.id), [])
        XCTAssertEqual(SigningReminders.plan(expiry: exp, now: exp.addingTimeInterval(100)).map(\.id), [])
        XCTAssertEqual(SigningReminders.ids, ["sign-72", "sign-48", "sign-24"])
    }

    // MARK: Update

    func testVersionCompare() {
        XCTAssertTrue(AppUpdate.isNewer("0.4.10", than: "0.4.9"))
        XCTAssertFalse(AppUpdate.isNewer("0.4.9", than: "0.4.10"))
        XCTAssertFalse(AppUpdate.isNewer("0.4.9", than: "0.4.9"))
        XCTAssertTrue(AppUpdate.isNewer("0.5", than: "0.4.13"))
        XCTAssertFalse(AppUpdate.isNewer("0.4", than: "0.4.0"))
        XCTAssertTrue(AppUpdate.isNewer("v1.0.0", than: "0.9.9"))
        XCTAssertTrue(AppUpdate.isNewer("0.4.14-beta", than: "0.4.13"))
        XCTAssertFalse(AppUpdate.isNewer("", than: "0.4.13"))
        XCTAssertFalse(AppUpdate.isNewer("kaputt", than: "0.4.13"))
    }

    func testLatestVersionFromSource() {
        let src = JSON.parse(#"{"name":"Relay iOS","apps":[{"name":"Relay","versions":[{"version":"0.4.14","buildVersion":"3"}]}]}"#)!
        XCTAssertEqual(AppUpdate.latestVersion(in: src), "0.4.14")
        XCTAssertEqual(AppUpdate.available(latest: AppUpdate.latestVersion(in: src), own: "0.4.13"), "0.4.14")
        XCTAssertNil(AppUpdate.available(latest: AppUpdate.latestVersion(in: src), own: "0.4.14"))
        XCTAssertNil(AppUpdate.available(latest: AppUpdate.latestVersion(in: src), own: "0.4.15"))
        XCTAssertNil(AppUpdate.available(latest: nil, own: "0.4.13"))
    }

    func testBrokenSourceGivesNoVersion() {
        XCTAssertNil(AppUpdate.latestVersion(in: JSON.parse(#"{"apps":[]}"#)!))
        XCTAssertNil(AppUpdate.latestVersion(in: JSON.parse(#"{"apps":[{"versions":[]}]}"#)!))
        XCTAssertNil(AppUpdate.latestVersion(in: JSON.parse(#"{"apps":[{"versions":[{"version":""}]}]}"#)!))
        XCTAssertNil(AppUpdate.latestVersion(in: JSON.parse(#"{"apps":[{"versions":[{"version":"Not Found"}]}]}"#)!))
        XCTAssertNil(AppUpdate.latestVersion(in: JSON.parse(#"[1,2]"#)!))
    }

    func testCheckInterval() {
        XCTAssertTrue(AppUpdate.due(last: nil, now: 1000))
        XCTAssertFalse(AppUpdate.due(last: 1000, now: 1000 + 3600))
        XCTAssertTrue(AppUpdate.due(last: 1000, now: 1000 + 6 * 3600))
        XCTAssertTrue(AppUpdate.due(last: 5000, now: 1000), "Uhr zurückgestellt: wieder prüfen")
        XCTAssertEqual(AppUpdate.title("0.4.14"), "Update 0.4.14 verfügbar")
    }

    func testUpdatePromptOncePerVersion() {
        let t0 = 1_800_000_000.0
        XCTAssertFalse(UpdatePrompt.due(version: nil, answeredVersion: nil, answeredAt: nil, now: t0), "ohne Update kein Pop-up")
        XCTAssertFalse(UpdatePrompt.due(version: "", answeredVersion: nil, answeredAt: nil, now: t0))
        XCTAssertTrue(UpdatePrompt.due(version: "0.4.18", answeredVersion: nil, answeredAt: nil, now: t0), "erste Frage")
        // beantwortet: 24 Stunden Ruhe für dieselbe Version
        XCTAssertFalse(UpdatePrompt.due(version: "0.4.18", answeredVersion: "0.4.18", answeredAt: t0, now: t0 + 60))
        XCTAssertFalse(UpdatePrompt.due(version: "0.4.18", answeredVersion: "0.4.18", answeredAt: t0, now: t0 + 24 * 3600 - 1))
        XCTAssertTrue(UpdatePrompt.due(version: "0.4.18", answeredVersion: "0.4.18", answeredAt: t0, now: t0 + 24 * 3600))
        // eine neuere Version fragt sofort wieder
        XCTAssertTrue(UpdatePrompt.due(version: "0.4.19", answeredVersion: "0.4.18", answeredAt: t0, now: t0 + 60))
        // Uhr zurückgestellt oder halbe Angaben: fragen
        XCTAssertTrue(UpdatePrompt.due(version: "0.4.18", answeredVersion: "0.4.18", answeredAt: t0, now: t0 - 10))
        XCTAssertTrue(UpdatePrompt.due(version: "0.4.18", answeredVersion: "0.4.18", answeredAt: nil, now: t0))
        XCTAssertTrue(UpdatePrompt.due(version: "0.4.18", answeredVersion: nil, answeredAt: t0, now: t0))
    }

    func testUpdatePromptTexts() {
        XCTAssertEqual(UpdatePrompt.title("0.4.18"), "Neue Version 0.4.18, jetzt aktualisieren?")
        XCTAssertTrue(UpdatePrompt.message.contains("My Apps"))
        XCTAssertTrue(UpdatePrompt.message.contains("nach unten ziehen"))
        XCTAssertTrue(UpdatePrompt.message.hasPrefix("Relay schaltet LocalDevVPN ein und öffnet dann SideStore."))
        XCTAssertTrue(UpdatePrompt.message.contains("WLAN"))
        // Der Fall vom 05.12.2026: SideStore zeigt das Update erst nach dem Herunterziehen, das muss im Text stehen.
        XCTAssertTrue(UpdatePrompt.message.contains("Von selbst startet das Update in SideStore nicht."))
        XCTAssertTrue(UpdatePrompt.message.contains("„Update“ tippen"))
        XCTAssertTrue(UpdatePrompt.message.contains("Tailscale wieder verbinden"))
        XCTAssertEqual(UpdatePrompt.updateLabel, "Aktualisieren")
        XCTAssertEqual(UpdatePrompt.laterLabel, "Später")
    }

    // MARK: Weg zum Update (2026-12-06: LocalDevVPN einschalten, dann SideStore)

    func testUpdateRouteStartsLocalDevVPNThenSideStore() {
        XCTAssertEqual(UpdateRoute.vpnThenStoreURL, "localdevvpn://enable?scheme=sidestore")
        XCTAssertEqual(UpdateRoute.storeScheme, "sidestore")
        XCTAssertEqual(UpdateRoute.steps, [UpdateRoute.Step(name: "localdevvpn", url: "localdevvpn://enable?scheme=sidestore"),
                                           UpdateRoute.Step(name: "sidestore", url: "sidestore://")])
        // Jeder Link muss sich als URL bauen lassen, sonst überspringt die App ihn still.
        for step in UpdateRoute.steps { XCTAssertNotNil(URL(string: step.url), step.url) }
        XCTAssertEqual(URL(string: UpdateRoute.vpnThenStoreURL)?.host, "enable")
    }

    func testUpdateRouteNotes() {
        // LocalDevVPN ging auf: nichts zu melden.
        XCTAssertNil(UpdateRoute.note(opened: true, index: 0))
        // LocalDevVPN ging nicht auf: noch still, erst SideStore versuchen.
        XCTAssertNil(UpdateRoute.note(opened: false, index: 0))
        // Nur SideStore ging auf: VPN von Hand.
        XCTAssertEqual(UpdateRoute.note(opened: true, index: 1), UpdateRoute.vpnFailed)
        XCTAssertTrue(UpdateRoute.vpnFailed.contains("von Hand"))
        // Nichts ging auf.
        XCTAssertEqual(UpdateRoute.note(opened: false, index: 1), UpdateRoute.failed)
        XCTAssertTrue(UpdateRoute.failed.contains("von hier öffnen"))
    }

    /// Die Schritte in SideStore als Mitteilung, weil das Pop-up beim Wechsel nach SideStore verschwindet.
    func testUpdateGuideTexts() {
        XCTAssertEqual(UpdateGuide.id, "update-anleitung")
        XCTAssertEqual(UpdateGuide.title("0.4.20"), "Relay 0.4.20 installieren")
        XCTAssertEqual(UpdateGuide.title(nil), "Relay aktualisieren")
        XCTAssertEqual(UpdateGuide.title(""), "Relay aktualisieren")
        XCTAssertTrue(UpdateGuide.body.contains("„My Apps“ einmal nach unten ziehen"))
        XCTAssertTrue(UpdateGuide.body.contains("„Update“ tippen"))
        XCTAssertGreaterThan(UpdateGuide.delay, 1, "LocalDevVPN springt erst nach einer Sekunde weiter")
    }
}
