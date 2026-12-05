import Foundation

// MARK: Signatur und Update (2026-11-26)
//
// Mit kostenloser Apple-ID gilt die Signatur der App sieben Tage. SideStore erneuert sie nur, wenn das iPhone in
// einem WLAN eingebucht ist (LocalDevVPN geht nicht über Mobilfunk). Die App zeigt deshalb, wann die eigene Signatur
// abläuft, warnt ab drei Tagen Rest und meldet, wenn in der SideStore-Quelle eine neuere Version liegt.

/// Liest das Ablaufdatum aus `embedded.mobileprovision`. Die Datei ist ein signierter Umschlag (CMS), in dem eine
/// XML-Plist im Klartext steht. Gesucht wird nur zwischen `<?xml` und `</plist>`, der Rest bleibt ungelesen.
public enum Provisioning {
    public static func expiration(in data: Data) -> Date? {
        guard let start = data.range(of: Data("<?xml".utf8)),
              let end = data.range(of: Data("</plist>".utf8), in: start.lowerBound..<data.endIndex) else { return nil }
        let xml = String(decoding: data[start.lowerBound..<end.upperBound], as: UTF8.self)
        guard let key = xml.range(of: "<key>ExpirationDate</key>"),
              let open = xml.range(of: "<date>", range: key.upperBound..<xml.endIndex),
              let close = xml.range(of: "</date>", range: open.upperBound..<xml.endIndex) else { return nil }
        // Zwischen Schlüssel und Wert darf nur Leerraum stehen, sonst gehört das Datum zu einem anderen Schlüssel.
        guard xml[key.upperBound..<open.lowerBound].allSatisfy({ $0.isWhitespace }) else { return nil }
        let text = xml[open.upperBound..<close.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        return ISO8601DateFormatter().date(from: text)
    }
}

/// Woher das Ablaufdatum stammt (2026-12-01).
///
/// SideStore ersetzt beim Erneuern („Refresh“) nicht die App, sondern installiert nur neue Provisioning-Profile auf
/// dem Gerät (SideStore `RefreshAppOperation.swift`, `installProvisioningProfiles`, Stand develop 4f3d18d). Das
/// `embedded.mobileprovision` im Bundle zeigt deshalb nur den Ablauf zur letzten Installation oder zum letzten
/// Update. Die neuen Profile auf dem Gerät kann eine App ohne Berechtigung nicht lesen. Relay nimmt daher das spätere
/// von zwei Daten: Bundle oder eine Bestätigung „In SideStore erneuert“ (dann gilt Bestätigung plus sieben Tage).
public enum SigningSource: Equatable, Sendable {
    /// Datum aus dem Bundle, Stand der letzten Installation.
    case install
    /// Von Hand bestätigte Erneuerung in SideStore.
    case confirmed
}

public enum SigningExpiry {
    /// So lange gilt eine Signatur mit kostenloser Apple-ID.
    public static let validity: TimeInterval = 7 * 86400
    public static let confirmLabel = "In SideStore erneuert"
    public static let confirmHint = "Erst tippen, wenn SideStore unter „My Apps“ bei Relay wieder „Expires in 7 days“ oder ähnlich zeigt."

    /// Ablauf nach einer Bestätigung zum Zeitpunkt `at`.
    public static func confirmedExpiry(at: Date) -> Date { at.addingTimeInterval(validity) }

    /// Das spätere der beiden Daten, mit Herkunft. Eine Bestätigung zählt nur, wenn sie später liegt als das Bundle.
    public static func effective(install: Date?, confirmed: Date?) -> (date: Date, source: SigningSource)? {
        switch (install, confirmed) {
        case let (i?, c?): return c > i ? (c, .confirmed) : (i, .install)
        case let (i?, nil): return (i, .install)
        case let (nil, c?): return (c, .confirmed)
        default: return nil
        }
    }
}

/// Stand der Signatur zu einem Zeitpunkt, mit den Texten für Einstellungen, Hinweis und Mitteilungen.
public struct SigningStatus: Equatable, Sendable {
    /// Ab so vielen Tagen Rest steht der Hinweis oben in der App.
    public static let warnDays = 3
    public static let wifiHint = "Zum Erneuern in SideStore brauchst du ein WLAN (irgendeines, nicht nur das Heimnetz) und LocalDevVPN. Über Mobilfunk geht es nicht."

    public let expiry: Date
    public let now: Date
    public let source: SigningSource

    public init(expiry: Date, now: Date, source: SigningSource = .install) {
        self.expiry = expiry; self.now = now; self.source = source
    }

    /// Nachsatz zur Herkunft des Datums.
    public var sourceNote: String {
        switch source {
        case .install: return "Stand der letzten Installation. Eine Erneuerung in SideStore sieht Relay nicht, das echte Datum steht in SideStore unter „My Apps“."
        case .confirmed: return "Stand deiner Bestätigung „In SideStore erneuert“."
        }
    }

    public var remaining: TimeInterval { expiry.timeIntervalSince(now) }
    public var expired: Bool { remaining <= 0 }
    public var warn: Bool { remaining <= Double(Self.warnDays) * 86400 }

    private func parts(_ tz: TimeZone) -> DateComponents {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = tz
        return cal.dateComponents([.weekday, .day, .month, .hour, .minute], from: expiry)
    }

    private static func two(_ n: Int?) -> String { let v = n ?? 0; return v < 10 ? "0\(v)" : "\(v)" }

    /// „Mi, 02.12.“
    public func dayText(timeZone: TimeZone = .current) -> String {
        let p = parts(timeZone)
        let names = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
        let wd = names[max(0, min(6, (p.weekday ?? 1) - 1))]
        return "\(wd), \(Self.two(p.day)).\(Self.two(p.month))."
    }

    /// „22:18 Uhr“
    public func timeText(timeZone: TimeZone = .current) -> String {
        let p = parts(timeZone)
        return "\(Self.two(p.hour)):\(Self.two(p.minute)) Uhr"
    }

    /// „6 Tage“, „1 Tag“, „5 Stunden“, „weniger als 1 Stunde“. Angefangene Tage zählen nicht mit.
    public var remainingText: String {
        let r = max(0, remaining)
        let days = Int(r / 86400)
        if days >= 2 { return "\(days) Tage" }
        if days == 1 { return "1 Tag" }
        let hours = Int(r / 3600)
        if hours >= 2 { return "\(hours) Stunden" }
        if hours == 1 { return "1 Stunde" }
        return "weniger als 1 Stunde"
    }

    /// Dieselbe Angabe nach „in“: „in 2 Tagen“, „in 1 Tag“, „in 5 Stunden“.
    public var remainingDative: String {
        let t = remainingText
        return t.hasSuffix(" Tage") ? t + "n" : t
    }

    /// Zeile für Einstellungen und „Mehr“: „Signatur gültig bis Mi, 02.12., noch 6 Tage“.
    public func line(timeZone: TimeZone = .current) -> String {
        if expired { return "Signatur laut \(source == .install ? "Installation" : "Bestätigung") abgelaufen seit \(dayText(timeZone: timeZone)), \(timeText(timeZone: timeZone))" }
        let tail = source == .install ? " (laut Installation)" : " (laut Bestätigung)"
        return "Signatur gültig bis \(dayText(timeZone: timeZone)), noch \(remainingText)" + tail
    }

    /// Erster Satz des Hinweises oben in der App (ab `warnDays` Tagen Rest).
    public func bannerTitle(timeZone: TimeZone = .current) -> String {
        let when = "\(dayText(timeZone: timeZone)), \(timeText(timeZone: timeZone))"
        // Nur bei bestätigtem Datum ist die Aussage sicher. Sonst sagt der Satz, worauf er sich stützt.
        if source == .install {
            if expired { return "Laut Installation wäre die Signatur von Relay abgelaufen (\(when)). Prüf in SideStore unter „My Apps“, ob sie erneuert ist." }
            return "Laut Installation läuft die Signatur von Relay in \(remainingDative) ab (\(when)). Hat SideStore sie inzwischen erneuert, gilt das Datum dort unter „My Apps“."
        }
        if expired { return "Die Signatur von Relay ist abgelaufen (\(when))." }
        return "Die Signatur von Relay läuft in \(remainingDative) ab (\(when))."
    }

    /// So steht das Ablaufdatum im Nutzungsprotokoll (Feld `detail`), damit der PC warnen kann.
    public var usageDetail: String {
        "signatur_bis=" + ISO8601DateFormatter().string(from: expiry) + (source == .install ? " quelle=installation" : " quelle=bestaetigt")
    }
}

/// Lokale Mitteilungen 72, 48 und 24 Stunden vor Ablauf. Geplant wird nur, was noch in der Zukunft liegt.
public enum SigningReminders {
    public static let hours = [72, 48, 24]
    public static let title = "Relay läuft bald ab"

    public struct Item: Equatable, Sendable {
        public let id: String
        public let fire: Date
        public let body: String
    }

    public static func id(_ hours: Int) -> String { "sign-\(hours)" }
    public static var ids: [String] { hours.map(id) }

    public static func plan(expiry: Date, now: Date, source: SigningSource = .install, timeZone: TimeZone = .current) -> [Item] {
        hours.compactMap { h in
            let fire = expiry.addingTimeInterval(-Double(h) * 3600)
            guard fire > now else { return nil }
            let st = SigningStatus(expiry: expiry, now: fire, source: source)
            return Item(id: id(h), fire: fire, body: st.bannerTitle(timeZone: timeZone) + " " + SigningStatus.wifiHint)
        }
    }
}

/// Vergleich mit der SideStore-Quelle (`source.json` des neuesten Release).
public enum AppUpdate {
    public static let sourceURL = "https://github.com/SailingInstructor85/relay-ios/releases/latest/download/source.json"
    /// SideStore registriert das Schema `sidestore` (Info.plist, Zweig develop, gelesen am 26.11.2026).
    public static let storeURL = "sidestore://"
    public static let storeLabel = "SideStore öffnen"
    /// SideStore lädt seine Quellen nur beim Herunterziehen in „My Apps“, beim Öffnen von „News“ oder im
    /// iOS-Hintergrundabruf, nicht bei „Refresh All“ aus dem Kurzbefehl (SideStore develop 4f3d18d:
    /// `MyAppsViewController.checkForUpdates`, `NewsViewController.updateSources`, `AppDelegate.performBackgroundFetch`).
    /// Ohne das zeigt SideStore „No Updates Available“, obwohl die Quelle neuer ist (01.12.2026).
    public static let hint = "Aktualisieren geht nur im WLAN mit LocalDevVPN. Relay schaltet LocalDevVPN ein und öffnet SideStore. Dort unter „My Apps“ einmal nach unten ziehen, dann bei Relay „Update“ tippen."
    public static let storeFailed = "SideStore ließ sich von hier nicht öffnen. Öffne es bitte von Hand."
    /// Höchstens so oft wird die Quelle geladen.
    public static let checkEvery: TimeInterval = 6 * 3600

    private static func numbers(_ v: String) -> [Int] {
        var s = v.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("v") || s.hasPrefix("V") { s.removeFirst() }
        return s.split(separator: ".", omittingEmptySubsequences: false).map { Int($0.prefix { $0.isNumber }) ?? 0 }
    }

    /// Zahlenweise, nicht als Text: 0.4.10 ist neuer als 0.4.9.
    public static func isNewer(_ a: String, than b: String) -> Bool {
        let x = numbers(a), y = numbers(b)
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }

    /// `apps[0].versions[0].version` der Quelle.
    public static func latestVersion(in source: JSON) -> String? {
        guard let v = source["apps"][0]["versions"][0]["version"].string?.trimmingCharacters(in: .whitespaces),
              !v.isEmpty, numbers(v).contains(where: { $0 > 0 }) else { return nil }
        return v
    }

    /// Die Version aus der Quelle, wenn sie neuer ist als die eigene, sonst nil.
    public static func available(latest: String?, own: String) -> String? {
        guard let latest, isNewer(latest, than: own) else { return nil }
        return latest
    }

    public static func due(last: Double?, now: Double) -> Bool {
        guard let last else { return true }
        return now - last >= checkEvery || now < last
    }

    public static func title(_ version: String) -> String { "Update \(version) verfügbar" }
}

/// Weg zum Update (2026-12-06): erst LocalDevVPN einschalten, dann SideStore öffnen.
///
/// Eine iOS-App kann das VPN einer anderen App nicht selbst schalten. LocalDevVPN bringt dafür ein eigenes URL-Schema
/// mit (`LocalDevVPN/Info.plist`: Schema `localdevvpn`; `LocalDevVPNApp.swift`, `handleURL`: `localdevvpn://enable`
/// startet den Tunnel, mit `?scheme=<name>` öffnet LocalDevVPN eine Sekunde später `<name>://`; im Quellcode seit
/// Commit 90cce22 vom 18.12.2025, Version 1.1.5, gelesen am Stand ea9a6f4, Version 1.4.0). Relay ruft also
/// `localdevvpn://enable?scheme=sidestore` auf: VPN an, danach kommt SideStore nach vorn. Ein Kurzbefehl ist nicht nötig.
/// Lässt sich der Link nicht öffnen (LocalDevVPN fehlt oder ist älter), bleibt der alte Weg: nur `sidestore://`.
/// Grenze: Der Rücksprung von LocalDevVPN kennt nur das nackte Schema, einen Pfad wie `install?url=` reicht er nicht durch.
public enum UpdateRoute {
    /// Ein Versuch der Kette: `name` geht ins Nutzungsprotokoll, `url` wird geöffnet.
    public struct Step: Equatable, Sendable {
        public let name: String
        public let url: String
        public init(name: String, url: String) {
            self.name = name
            self.url = url
        }
    }

    /// Schema von SideStore ohne `://`, aus `AppUpdate.storeURL`, damit beide Stellen zusammenpassen.
    public static var storeScheme: String { AppUpdate.storeURL.components(separatedBy: "://").first ?? "sidestore" }
    public static var vpnThenStoreURL: String { "localdevvpn://enable?scheme=" + storeScheme }

    /// Der Reihe nach versuchen, der erste Link, der sich öffnen lässt, gewinnt.
    public static var steps: [Step] {
        [Step(name: "localdevvpn", url: vpnThenStoreURL), Step(name: "sidestore", url: AppUpdate.storeURL)]
    }

    /// LocalDevVPN ließ sich nicht aufrufen, SideStore ist trotzdem offen.
    public static let vpnFailed = "LocalDevVPN ließ sich von Relay aus nicht einschalten. Verbinde es bitte von Hand, sonst scheitert das Update in SideStore."
    /// Keiner der Links ließ sich öffnen.
    public static let failed = "Weder LocalDevVPN noch SideStore ließen sich von hier öffnen. Öffne bitte zuerst LocalDevVPN, dann SideStore von Hand."

    /// Meldung nach dem Versuch `index` der Kette (`opened`: Link ging auf), nil wenn nichts zu sagen ist.
    public static func note(opened: Bool, index: Int) -> String? {
        if !opened { return index >= steps.count - 1 ? failed : nil }
        return index == 0 ? nil : vpnFailed
    }
}

/// Mitteilung mit den Schritten in SideStore (2026-12-06). Sie erscheint ein paar Sekunden nach „Aktualisieren“ als
/// Banner über SideStore, weil der Text des Pop-ups dann schon weg ist. Kommt Relay wieder nach vorn, wird sie entfernt.
public enum UpdateGuide {
    public static let id = "update-anleitung"
    /// LocalDevVPN springt nach einer Sekunde weiter, danach soll das Banner über SideStore stehen.
    public static let delay: TimeInterval = 4
    public static func title(_ version: String?) -> String {
        guard let version, !version.isEmpty else { return "Relay aktualisieren" }
        return "Relay \(version) installieren"
    }
    public static let body = "In SideStore: unter „My Apps“ einmal nach unten ziehen, dann bei Relay „Update“ tippen. Scheitert es, prüf WLAN und LocalDevVPN."
}

/// Pop-up beim Öffnen der App, wenn in der Quelle eine neuere Version liegt (2026-12-02).
///
/// Je Version fragt Relay einmal. Nach einer Antwort („Aktualisieren“ oder „Später“) ist für diese Version 24 Stunden
/// Ruhe, eine noch neuere Version fragt sofort wieder. Die Zeile unter „Mehr“ und in den Einstellungen bleibt davon
/// unberührt. „Aktualisieren“ geht über `UpdateRoute` (LocalDevVPN ein, dann SideStore). In SideStore selbst ist das
/// Ziel nur `sidestore://`. Stand SideStore develop 2436049 (06.12.2026), `SideStore/DeepLinks/URLHandler.swift`: Es gibt
/// nur `install`, `source`, `pairing`, `certificate` und `appBackupResponse`. Einen Link auf „My Apps“, zum Neuladen
/// der Quellen oder zum Update einer installierten App gibt es nicht, und der einzige App-Intent ist „Refresh All
/// Apps“ (erneuert nur, lädt keine Quellen). `sidestore://install?url=<IPA>` wechselt nach „My Apps“, fragt „Do you
/// want to continue?“ und spielt die IPA dann als von Hand geladene App ein (`MyAppsViewController.importApp`,
/// `sideloadApp`, `AppManager.install(.url)` mit `storeApp: nil`). Ob das bei Martins SideStore-Version die vorhandene
/// App samt Daten (SSH-Schlüssel) und die Bindung an die Quelle behält, ist am Gerät nicht geprüft; der Link ist
/// deshalb weiter nicht eingebaut. Er ginge auch nicht zusammen mit `UpdateRoute`, weil LocalDevVPN beim Rücksprung
/// nur `sidestore://` öffnet.
///
/// Fall vom 05.12.2026 (0.4.20 gemeldet, SideStore blieb auf 0.4.19): Relay 0.4.19 hat nach „Aktualisieren“ nur
/// `sidestore://` geöffnet (Nutzungsprotokoll `update-popup aktualisieren`, `sidestore öffnen`). SideStore lädt die
/// Quelle dabei nicht neu, das Update erscheint erst nach dem Herunterziehen in „My Apps“.
public enum UpdatePrompt {
    /// So lange bleibt das Pop-up nach einer Antwort für dieselbe Version aus.
    public static let snooze: TimeInterval = 24 * 3600
    public static let updateLabel = "Aktualisieren"
    public static let laterLabel = "Später"
    /// Der Text verschwindet mit dem Tipp auf „Aktualisieren“. Die Schritte in SideStore kommen deshalb zusätzlich als
    /// Mitteilung (`UpdateGuide`), sobald SideStore vorn ist.
    public static let message = "Relay schaltet LocalDevVPN ein und öffnet dann SideStore. Dort unter „My Apps“ einmal nach unten ziehen, dann bei Relay „Update“ tippen. Von selbst startet das Update in SideStore nicht. Nur im WLAN. LocalDevVPN löst Tailscale ab, danach Tailscale wieder verbinden."

    public static func title(_ version: String) -> String { "Neue Version \(version), jetzt aktualisieren?" }

    /// Soll das Pop-up für `version` jetzt erscheinen? `answeredVersion` und `answeredAt` sind die letzte Antwort.
    public static func due(version: String?, answeredVersion: String?, answeredAt: Double?, now: Double) -> Bool {
        guard let version, !version.isEmpty else { return false }
        guard let answeredVersion, let answeredAt, answeredVersion == version else { return true }
        // Uhr zurückgestellt: lieber einmal zu oft fragen als nie wieder.
        return now - answeredAt >= snooze || now < answeredAt
    }
}
