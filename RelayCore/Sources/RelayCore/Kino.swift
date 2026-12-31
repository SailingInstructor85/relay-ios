import Foundation

/// Kinolicht: Ein Programm am PC lässt die Lampen dem Bild folgen. Die App schaltet den Kino-Modus, schickt einen
/// Raumscan (Wände, Möbel, Lage der Lampen) und ein Raumvideo zum Vergleich der Lampen mit dem Bild. Alles läuft über
/// rpc `smart_home` mit dem Gerät `kino`, Dateien vorher über den normalen Upload.
public enum Kino {
    public static let device = "kino"
    public static let timeout: Double = 45
    /// Das Gateway nimmt höchstens 50 MB je Datei an.
    public static let maxVideoBytes = 45 * 1024 * 1024
    public static let maxVideoSeconds: Double = 60
    /// Zusätzliche Marke im Raumscan: Von hier aus bestimmt der PC, was links und rechts ist.
    public static let screenName = "Fernseher"

    public static func params(_ action: String) -> JSON { ["device": .string(device), "action": .string(action)] }
    public static func roomParams(path: String) -> JSON {
        ["device": .string(device), "action": "room", "path": .string(path)]
    }
    public static func videoParams(path: String, start: Double, duration: Double) -> JSON {
        ["device": .string(device), "action": "video", "path": .string(path), "start": .number(start), "duration": .number(duration)]
    }

    public struct Status: Sendable, Equatable {
        public let on: Bool
        public let lamps: [String]
        /// So viele Sekunden geht die Uhr des PCs gegenüber dem iPhone vor.
        public let clockOffset: Double
        public init(on: Bool, lamps: [String], clockOffset: Double) { self.on = on; self.lamps = lamps; self.clockOffset = clockOffset }
    }

    /// Antwort auf `status`, `on` und `off`; nil, wenn der PC einen Fehler meldet. `sent` und `received` sind Unixzeiten
    /// des iPhones: Die Mitte der Anfrage entspricht der Uhrzeit in der Antwort.
    public static func status(_ reply: JSON, sent: Double, received: Double) -> Status? {
        guard reply.flag("ok"), let on = reply["on"].bool else { return nil }
        let offset = reply["time"].double.map { $0 - (sent + received) / 2 } ?? 0
        return Status(on: on, lamps: reply["lamps"].array.compactMap(\.string), clockOffset: offset)
    }

    public static func outcome(_ reply: JSON) -> SmartHome.Outcome {
        let text = SmartHome.clean(reply.str("text"))
        let ok = reply.flag("ok")
        return .init(ok: ok, text: text.isEmpty ? (ok ? "Erledigt." : "Das hat nicht geklappt, der PC nennt keinen Grund.") : text)
    }

    public static func failure(message: String, remote: Bool) -> SmartHome.Outcome {
        if remote && message.lowercased().contains("bad action") {
            return .init(ok: false, text: "Das Gateway auf dem PC kennt Kinolicht noch nicht. Der Befehl kommt mit einer neueren Fassung des Gateways.")
        }
        return SmartHome.failure(message: message, remote: remote, device: device)
    }

    // MARK: Raumscan

    /// Ein erkannter Gegenstand als Quader: Breite, Höhe, Tiefe in Metern und die Lage als 4 x 4 Matrix (spaltenweise).
    public struct Box: Sendable, Equatable {
        public let kind: String
        public let size: [Double]
        public let transform: [Double]
        public init(kind: String, size: [Double], transform: [Double]) { self.kind = kind; self.size = size; self.transform = transform }
    }

    public struct Mark: Sendable, Equatable {
        public let name: String
        public let position: [Double]
        public init(name: String, position: [Double]) { self.name = name; self.position = position }
    }

    /// Reihenfolge beim Markieren: erst der Fernseher, dann die Lampen.
    public static func markNames(lamps: [String]) -> [String] { [screenName] + lamps.filter { $0 != screenName } }

    /// Die Datei für den PC. Unvollständige oder unendliche Werte fallen heraus.
    public static func scanFile(boxes: [Box], marks: [Mark]) -> Data {
        func nums(_ v: [Double]) -> JSON { .array(v.map { .number(($0 * 10000).rounded() / 10000) }) }
        let good = boxes.filter { $0.size.count == 3 && $0.transform.count == 16 && ($0.size + $0.transform).allSatisfy(\.isFinite) }
        let spots = marks.filter { $0.position.count == 3 && $0.position.allSatisfy(\.isFinite) }
        let o: JSON = ["version": 1,
                       "objects": .array(good.map { ["kind": .string($0.kind), "size": nums($0.size), "transform": nums($0.transform)] }),
                       "marks": .array(spots.map { ["name": .string($0.name), "position": nums($0.position)] })]
        return (try? JSONEncoder().encode(o)) ?? Data()
    }

    /// Punkt im Raum, auf den die Bildmitte der Kamera zeigt. `camera` ist die Lage der Kamera (spaltenweise), sie
    /// blickt entlang ihrer negativen z-Achse.
    public static func point(camera: [Double], distance: Double) -> [Double]? {
        guard camera.count == 16, camera.allSatisfy(\.isFinite), distance.isFinite, distance > 0.05, distance < 12 else { return nil }
        return (0..<3).map { camera[12 + $0] - camera[8 + $0] * distance }
    }

    /// Mittlerer Wert der Abstände um die Bildmitte; nil, wenn zu wenige gültig sind.
    public static func median(_ values: [Float]) -> Double? {
        let v = values.filter { $0.isFinite && $0 > 0.05 }.sorted()
        return v.count * 2 < values.count || v.isEmpty ? nil : Double(v[v.count / 2])
    }
}
