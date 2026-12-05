import Foundation

/// Smart Home im Tab „Mehr“ (Licht, Fernseher): Die App schaltet nichts selbst. Sie bittet das Gateway am PC um eine von wenigen fest
/// hinterlegten Aktionen (rpc `smart_home`), das Gateway startet dafür sein eigenes, geprüftes Skript und meldet
/// dessen Ausgabe zurück. Freie Befehle vom Handy gibt es nicht: Die App schickt nur Gerät und Aktionsnamen.
public enum SmartHome {
    public static let rpc = "smart_home"
    /// Ein kalter Fernseher braucht bis zu drei Minuten, bis er antwortet.
    public static let timeout: Double = 200

    public struct Action: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        public let symbol: String
        /// Zeile, solange die Aktion läuft.
        public let running: String
    }

    public static let tvDevice = "tv"

    /// Die Aktionen des Fernsehers in der Reihenfolge der Anzeige.
    public static let tv: [Action] = [
        Action(id: "on", title: "Fernseher einschalten", symbol: "power", running: "Fernseher wird eingeschaltet …"),
        Action(id: "hdmi2", title: "HDMI 2 aktivieren", symbol: "cable.connector", running: "Schalte auf HDMI 2 …"),
        Action(id: "tv", title: "Fernsehen", symbol: "tv", running: "Schalte auf Fernsehen …"),
        Action(id: "off", title: "Fernseher ausschalten", symbol: "moon", running: "Fernseher wird ausgeschaltet …"),
    ]

    // MARK: Licht

    public static let lightDevice = "light"
    /// Bis zu 14 Lampen nacheinander schreiben und wieder lesen dauert wenige Sekunden.
    public static let lightTimeout: Double = 40

    /// Ein Raum im Abschnitt „Licht“: Ein und Aus, darunter die Stimmungen. Was eine Stimmung bedeutet (Lampen,
    /// Helligkeit, Farbtemperatur), steht nur am PC; die App schickt den Namen (`wohnzimmer.lesen`).
    public struct LightRoom: Sendable, Equatable, Identifiable {
        public let id: String
        public let title: String
        public let actions: [Action]
    }

    private static func light(_ room: String, _ roomTitle: String, _ id: String, _ title: String, _ symbol: String) -> Action {
        Action(id: "\(room).\(id)", title: title, symbol: symbol, running: "\(roomTitle): \(title) …")
    }

    /// Die Räume in der Reihenfolge der Auswahl. „Ein“ ist der Standard des Raums (im Wohnzimmer gemütlich).
    public static let lightRooms: [LightRoom] = [
        LightRoom(id: "wohnzimmer", title: "Wohnzimmer", actions: [
            light("wohnzimmer", "Wohnzimmer", "on", "Ein, gemütlich", "lightbulb"),
            light("wohnzimmer", "Wohnzimmer", "off", "Aus", "lightbulb.slash"),
            light("wohnzimmer", "Wohnzimmer", "lesen", "Lesen", "book"),
            light("wohnzimmer", "Wohnzimmer", "leseecke_hell", "Leseecke hell, Rest gemütlich", "text.book.closed"),
            light("wohnzimmer", "Wohnzimmer", "schreibtisch_hell", "Schreibtisch hell, Rest gemütlich", "desktopcomputer"),
            light("wohnzimmer", "Wohnzimmer", "esstisch_hell", "Esstisch hell, Rest gemütlich", "fork.knife"),
            light("wohnzimmer", "Wohnzimmer", "nur_leseecke", "Nur Leseecke", "moon"),
            light("wohnzimmer", "Wohnzimmer", "warm_hell", "Warm hell mit Decke", "sun.max"),
            light("wohnzimmer", "Wohnzimmer", "warm_hell_ohne_decke", "Warm hell ohne Decke", "sun.min"),
            light("wohnzimmer", "Wohnzimmer", "grell", "Hell, grell", "sun.max.fill"),
        ]),
        LightRoom(id: "kueche", title: "Küche", actions: [
            light("kueche", "Küche", "on", "Ein", "lightbulb"),
            light("kueche", "Küche", "off", "Aus", "lightbulb.slash"),
        ]),
        LightRoom(id: "bad", title: "Bad", actions: [
            light("bad", "Bad", "on", "Ein", "lightbulb"),
            light("bad", "Bad", "off", "Aus", "lightbulb.slash"),
        ]),
        LightRoom(id: "alle", title: "Alle", actions: [
            light("alle", "Alle", "gemuetlich", "Gemütlich für alle", "house"),
            light("alle", "Alle", "putzen", "Wohnung putzen", "sparkles"),
            light("alle", "Alle", "zurueck", "Putzen beenden, Licht wie vorher", "arrow.uturn.backward"),
        ]),
    ]

    /// Der gewählte Raum; eine unbekannte Kennung (ältere Einstellung) fällt auf den ersten Raum.
    public static func lightRoom(_ id: String) -> LightRoom {
        lightRooms.first { $0.id == id } ?? lightRooms[0]
    }

    public static let lightNote = "Der PC schaltet die Lampen über die Hue Bridge und liest danach nach, ob sie den neuen Zustand meldet. Eine Lampe ohne Strom (Wandschalter aus) meldet die Bridge trotzdem als an."

    public static let slowNote = "Das kann bis zu 3 Minuten dauern, wenn der Fernseher kalt startet."

    /// Parameter des Aufrufs: nur Gerät und Aktionsname.
    public static func params(_ action: Action, device: String = tvDevice) -> JSON {
        ["device": .string(device), "action": .string(action.id)]
    }

    public struct Outcome: Sendable, Equatable {
        public let ok: Bool
        public let text: String
        public init(ok: Bool, text: String) { self.ok = ok; self.text = text }
    }

    /// Antwort des Gateways `{ok, text}`: `text` ist die Rückmeldung des Skripts („Umgeschaltet auf HDMI 2“).
    public static func outcome(_ reply: JSON, action: Action) -> Outcome {
        let ok = reply.flag("ok", true)
        let text = clean(reply.str("text"))
        if !text.isEmpty { return Outcome(ok: ok, text: text) }
        return Outcome(ok: ok, text: ok ? "Erledigt: \(action.title)." : "Das hat nicht geklappt, das Gateway nennt keinen Grund.")
    }

    /// Der Aufruf ist gescheitert. `remote`: Das Gateway hat geantwortet und abgelehnt, sonst ist die Verbindung das Problem.
    /// Ein älteres Gateway kennt den Aufruf nicht oder lehnt ein neues Gerät mit „bad action“ ab.
    public static func failure(message: String, remote: Bool, device: String = tvDevice) -> Outcome {
        let unknown = InboxText.isUnknownRpc(message)
        let old = unknown || (device != tvDevice && message.lowercased().contains("bad action"))
        if remote && old {
            switch device {
            case lightDevice:
                return Outcome(ok: false, text: "Das Gateway auf dem PC kennt diesen Licht-Befehl nicht. Entweder fehlt dem Gateway die neuere Fassung oder die Stimmung ist am PC nicht eingerichtet.")
            default:
                return Outcome(ok: false, text: "Das Gateway auf dem PC kann den Fernseher noch nicht schalten. Der Befehl kommt mit einer neueren Fassung des Gateways.")
            }
        }
        if remote { return Outcome(ok: false, text: "Das Gateway meldet: \(clean(message))") }
        return Outcome(ok: false, text: "Keine Antwort vom PC: \(clean(message))")
    }

    /// Die letzten Zeilen einer Skriptausgabe, ohne Leerzeilen, höchstens 400 Zeichen.
    static func clean(_ raw: String) -> String {
        let lines = raw.replacingOccurrences(of: "\r", with: "\n").split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let text = lines.suffix(4).joined(separator: "\n")
        return text.count > 400 ? String(text.prefix(400)) + " …" : text
    }
}
