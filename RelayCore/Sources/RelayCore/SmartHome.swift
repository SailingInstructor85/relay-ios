import Foundation

/// Smart Home im Tab „Mehr“ (Licht, Heizung, Fernseher): Die App schaltet nichts selbst. Sie bittet das Gateway am PC um eine von wenigen fest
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

    // MARK: Heizung

    public static let heatingDevice = "heating"
    /// Die erste Abfrage meldet sich an der Fritzbox an (rund 12 Sekunden), danach geht es in ein bis zwei Sekunden.
    public static let heatingTimeout: Double = 75
    public static let heatingStep = 0.5
    public static let heatingMin = 8.0
    public static let heatingMax = 28.0
    /// Vorschlag für die direkte Eingabe, wenn ein Raum keinen gemeinsamen Sollwert hat (aus oder ungleich).
    public static let heatingDefault = 20.0
    /// Die wählbaren Sollwerte: 8 bis 28 Grad in halben Schritten.
    public static let heatingValues: [Double] = Array(stride(from: heatingMin, through: heatingMax, by: heatingStep))

    /// Die Fritzbox meldet einen neuen Sollwert sofort, der Regler holt ihn erst beim nächsten Funkkontakt ab.
    public static let heatingDelayNote = "Die Fritzbox bekommt den Wert sofort. Der Regler am Heizkörper übernimmt ihn beim nächsten Funkkontakt, das dauert bis zu 15 Minuten."

    /// „21,5 °C“
    public static func temp(_ value: Double) -> String {
        String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",") + " °C"
    }

    /// Ein Regler am Heizkörper, wie ihn die Fritzbox meldet. `mode`: temp, off (aus), on (voll auf) oder unknown.
    public struct HeatingDevice: Sendable, Equatable {
        public let name: String
        public let ist: Double?
        public let soll: Double?
        public let mode: String
        public let present: Bool
        public let note: String

        public init(name: String, ist: Double?, soll: Double?, mode: String, present: Bool = true, note: String = "") {
            self.name = name; self.ist = ist; self.soll = soll; self.mode = mode; self.present = present; self.note = note
        }

        var sollText: String {
            switch mode {
            case "off": return "aus"
            case "on": return "voll auf"
            default:
                guard let soll else { return "unbekannt" }
                return SmartHome.temp(soll)
            }
        }
    }

    /// Ein Raum mit seinen Reglern. Die Regler eines Raums werden immer zusammen gestellt.
    public struct HeatingRoom: Sendable, Equatable, Identifiable {
        public let id: String
        public let name: String
        public let devices: [HeatingDevice]

        public init(id: String, name: String, devices: [HeatingDevice]) {
            self.id = id; self.name = name; self.devices = devices
        }

        /// Der Sollwert, wenn alle Regler dieselbe Temperatur halten; sonst nil (aus, voll auf, ungleich, unbekannt).
        public var soll: Double? {
            guard let first = devices.first, first.mode == "temp", let value = first.soll else { return nil }
            return devices.allSatisfy { $0.mode == "temp" && $0.soll == value } ? value : nil
        }

        /// Kurz für den Knopf zwischen Minus und Plus: „21,5 °C“, „aus“, „voll auf“, „ungleich“.
        public var sollShort: String {
            if let soll { return SmartHome.temp(soll) }
            guard let first = devices.first else { return "unbekannt" }
            return devices.allSatisfy { $0.sollText == first.sollText } ? first.sollText : "ungleich"
        }

        /// „21,0 °C“, bei verschiedenen Werten je Regler.
        public var istText: String {
            guard let first = devices.first else { return "unbekannt" }
            func text(_ ist: Double?) -> String {
                guard let ist else { return "unbekannt" }
                return SmartHome.temp(ist)
            }
            if devices.allSatisfy({ $0.ist == first.ist }) { return text(first.ist) }
            return devices.map { d in d.name + " " + text(d.ist) }.joined(separator: ", ")
        }

        /// Zeilen unter dem Namen: Ist-Temperatur, bei ungleichen Reglern deren Sollwerte, dazu Hinweise der Fritzbox.
        public var infoLines: [String] {
            var lines = ["Ist \(istText)"]
            if sollShort == "ungleich" {
                lines.append("Soll " + devices.map { d in d.name + " " + d.sollText }.joined(separator: ", "))
            }
            for d in devices where !d.note.isEmpty {
                if devices.count > 1 {
                    lines.append(d.name + ": " + d.note)
                } else {
                    lines.append(d.note.prefix(1).uppercased() + String(d.note.dropFirst()))
                }
            }
            return lines
        }

        /// Der Sollwert einen Schritt weiter; nil ohne gemeinsamen Sollwert oder am Ende des Bereichs.
        public func stepped(_ delta: Double) -> Double? {
            guard let soll else { return nil }
            let next = ((soll + delta) * 2).rounded() / 2
            return next >= SmartHome.heatingMin && next <= SmartHome.heatingMax ? next : nil
        }

        /// Vorbelegung der direkten Eingabe.
        public var suggested: Double { soll ?? SmartHome.heatingDefault }
    }

    public static let heatingStatusParams: JSON = ["device": .string(heatingDevice), "action": "status"]

    /// Sollwert eines Raums setzen: Raumkennung und Grad, sonst nichts.
    public static func heatingSetParams(room: String, temp: Double) -> JSON {
        ["device": .string(heatingDevice), "action": "set", "room": .string(room), "temp": .number(temp)]
    }

    /// Die Räume aus der Antwort des Gateways (`rooms`), bei Abfrage und nach dem Setzen.
    public static func heatingRooms(_ reply: JSON) -> [HeatingRoom] {
        reply["rooms"].array.compactMap { r -> HeatingRoom? in
            let id = r.str("id")
            guard !id.isEmpty else { return nil }
            let devices = r["devices"].array.map { d -> HeatingDevice in
                HeatingDevice(name: d.str("name"), ist: d["ist"].double, soll: d["soll"].double, mode: d.str("mode", "unknown"),
                              present: d.flag("present", true), note: d.str("note"))
            }
            return HeatingRoom(id: id, name: r.str("name", id), devices: devices)
        }
    }

    /// Antwort auf das Setzen. Der Text kommt vom Gateway („… an die Fritzbox gesendet …“); fehlt er, sagt die App
    /// dasselbe und nie „eingestellt“.
    public static func heatingOutcome(_ reply: JSON) -> Outcome {
        let ok = reply.flag("ok", true)
        let text = clean(reply.str("text"))
        if !text.isEmpty { return Outcome(ok: ok, text: text) }
        return Outcome(ok: ok, text: ok ? "An die Fritzbox gesendet. \(heatingDelayNote)" : "Das hat nicht geklappt, das Gateway nennt keinen Grund.")
    }

    /// Fehlertext einer Abfrage, nil wenn sie Räume geliefert hat.
    public static func heatingStatusError(_ reply: JSON) -> String? {
        if reply.flag("ok", true) && !heatingRooms(reply).isEmpty { return nil }
        let text = clean(reply.str("text"))
        return text.isEmpty ? "Die Fritzbox hat keine Regler gemeldet." : text
    }

    /// Zeile unter einem Raum nach dem Setzen.
    public static func heatingSentNote(time: String) -> String {
        "Um \(time) an die Fritzbox gesendet. Der Regler übernimmt das in bis zu 15 Minuten."
    }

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
            case heatingDevice:
                return Outcome(ok: false, text: "Das Gateway auf dem PC kann die Heizung noch nicht steuern. Der Befehl kommt mit einer neueren Fassung des Gateways.")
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
