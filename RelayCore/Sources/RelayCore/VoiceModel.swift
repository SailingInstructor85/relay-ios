import Foundation
import Crypto

/// Jarvis' Stimme auf dem Gerät: Supertonic 3, Stimme M2 (Martin, 24.11.2026). Hier steht, welche Dateien die App
/// dafür von Hugging Face lädt. Die Ablage gehört einem Dritten und kann sich ändern. Deshalb stehen Revision (Commit),
/// Pfad, Größe und SHA-256 jeder Datei fest in der App (Sicherheitsprüfung 21.12.2026). Die App lädt nur diese Liste
/// und verwirft jede Datei, deren Größe oder Prüfsumme abweicht.
/// Ein späterer Wechsel des Modells tauscht diese Angaben und die Maschine in der App, sonst nichts.
public enum VoiceModel {
    /// Ablage der für Apple-Geräte umgewandelten Fassung (CoreML), nicht von Supertone selbst veröffentlicht.
    public static let repo = "aufklarer/Supertonic-3-CoreML"
    /// Fester Commit der Ablage (Stand 24.06.2026). Nie „main“: Der Zweig kann sich ändern.
    public static let revision = "d159f984aa1c4ccaafd0541076463e422cf75408"
    public static let voice = "M2"
    public static let language = "de"
    /// Wert der Einstellung „Stimme Deutsch“, wenn Supertonic gewählt ist (sonst die Kennung einer Apple-Stimme).
    public static let tag = "supertonic3-M2"
    public static let title = "Supertonic 3 (M2)"
    /// Mehr lädt die App nicht (das Modell hat rund 400 MB).
    public static let maxBytes: Int64 = 1_500_000_000
    /// Abtastrate des erzeugten Tons.
    public static let sampleRate = 44100

    static let bundles = ["DurationPredictor.mlpackage/", "TextEncoder.mlpackage/", "VectorEstimator.mlpackage/",
                          "Vocoder.mlpackage/"]
    static let single: Set<String> = ["tts.json", "unicode_indexer.json", "voice_styles/\(voice).json"]

    public struct File: Equatable, Sendable {
        public let path: String
        public let size: Int64
        /// SHA-256 als 64 Zeichen Kleinbuchstaben-Hex, leer nur in Tests.
        public let sha256: String
        public init(path: String, size: Int64, sha256: String = "") { self.path = path; self.size = size; self.sha256 = sha256 }
    }

    /// Die Dateien des Modells mit Größe und SHA-256 an der festen Revision. Mehr lädt die App nicht.
    public static let manifest: [File] = [
        File(path: "DurationPredictor.mlpackage/Data/com.apple.CoreML/model.mlmodel", size: 83267, sha256: "23f4128d68de2cc0aacd5568d134d33f0340deeac64443bd5dc2073a4fada293"),
        File(path: "DurationPredictor.mlpackage/Data/com.apple.CoreML/weights/weight.bin", size: 3590080, sha256: "714d7d6bcf0cbae95a8e0a27c88b643961d0785fe381d33243fc679fd1b76625"),
        File(path: "DurationPredictor.mlpackage/Manifest.json", size: 617, sha256: "d72fa5f4cfb08dc829a1876d2658acbc5e84d8dbfe14ddbab773d2d975e8b0eb"),
        File(path: "TextEncoder.mlpackage/Data/com.apple.CoreML/model.mlmodel", size: 128982, sha256: "3671067b6123ea2fdefc2b36fde98ea25d09a0c9ebc0051e7b2b195387d088a7"),
        File(path: "TextEncoder.mlpackage/Data/com.apple.CoreML/weights/weight.bin", size: 36035200, sha256: "9618a75954419ab1e19d1f0946df20ab391d993632f0d2478085c32ddc17e8d7"),
        File(path: "TextEncoder.mlpackage/Manifest.json", size: 617, sha256: "33ebd42afa73cb888cbfb19b863ca298c8a33f46511b4cdf32fe3e73a37e6b49"),
        File(path: "VectorEstimator.mlpackage/Data/com.apple.CoreML/model.mlmodel", size: 289258, sha256: "b14fb761f8d755f4859d53116478be091cae378a32bbd75cad7be245ea475b2a"),
        File(path: "VectorEstimator.mlpackage/Data/com.apple.CoreML/weights/weight.bin", size: 255276032, sha256: "593cb7df14efd8d98e6e0543e0c18fb5778f3602e36164ec0dcf35f5c713e1fd"),
        File(path: "VectorEstimator.mlpackage/Manifest.json", size: 617, sha256: "1364744e379b50ff0ca7d005ab431efe910d6db13d35138541ec71e7ae722796"),
        File(path: "Vocoder.mlpackage/Data/com.apple.CoreML/model.mlmodel", size: 64393, sha256: "a1f37fe142b88dc57487092be463de4e0a1ec8bf850128f03c34005a28c1be33"),
        File(path: "Vocoder.mlpackage/Data/com.apple.CoreML/weights/weight.bin", size: 101339136, sha256: "f0f325c9e90fe325cf1450e7f5f204ded3a8771b32d5e151435a9fb0fc07ac6d"),
        File(path: "Vocoder.mlpackage/Manifest.json", size: 617, sha256: "e5a6ae1e6dfced49ac7238b25a018bd992f3611d3fb4cff2f48cc4ddbdbebf8b"),
        File(path: "tts.json", size: 8253, sha256: "42078d3aef1cd43ab43021f3c54f47d2d75ceb4e75f627f118890128b06a0d09"),
        File(path: "unicode_indexer.json", size: 277676, sha256: "9bf7346e43883a81f8645c81224f786d43c5b57f3641f6e7671a7d6c493cb24f"),
        File(path: "voice_styles/\(voice).json", size: 292055, sha256: "b76cbf62bac707c710cf0ae5aba5e31eea1a6339a9734bfae33ab98499534a50"),
    ]

    /// SHA-256 einer Datei auf der Platte, in Blöcken gelesen (die größte Datei hat 255 MB). nil, wenn sie sich nicht lesen lässt.
    public static func sha256(ofFile url: URL) -> String? {
        guard let h = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? h.close() }
        var hasher = SHA256()
        while true {
            do {
                // nil oder leer: Ende der Datei
                guard let chunk = try h.read(upToCount: 1 << 20), !chunk.isEmpty else { break }
                hasher.update(data: chunk)
            } catch { return nil }
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Stimmt die Datei auf der Platte mit dem Eintrag überein (Größe und SHA-256)?
    public static func matches(_ file: File, at url: URL) -> Bool {
        guard let size = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.size] as? NSNumber,
              size.int64Value == file.size else { return false }
        return sha256(ofFile: url) == file.sha256
    }

    /// Adresse einer Datei der Ablage, nil bei einem unzulässigen Pfad.
    public static func fileURL(_ path: String) -> URL? {
        guard safe(path) else { return nil }
        let parts = path.split(separator: "/").map {
            String($0).addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String($0)
        }
        return URL(string: "https://huggingface.co/\(repo)/resolve/\(revision)/" + parts.joined(separator: "/"))
    }

    /// Ein Pfad darf nur innerhalb des Modellordners landen.
    public static func safe(_ path: String) -> Bool {
        guard !path.isEmpty, !path.hasPrefix("/"), !path.contains("\\"), !path.contains("\0") else { return false }
        return !path.split(separator: "/", omittingEmptySubsequences: false).contains { $0.isEmpty || $0 == "." || $0 == ".." }
    }

    /// Braucht die App diese Datei? Die vier Modellteile, zwei Tabellen und nur die Stimme M2.
    public static func wanted(_ path: String) -> Bool {
        guard safe(path) else { return false }
        return single.contains(path) || bundles.contains { path.hasPrefix($0) }
    }

    /// Was fehlt, damit das Modell vollständig ist? Leer heißt vollständig. Ohne Stimme oder ohne einen der vier
    /// Modellteile lässt sich nichts sprechen.
    public static func missing(in files: [File]) -> [String] {
        var out = single.sorted().filter { name in !files.contains { $0.path == name } }
        for b in bundles where !files.contains(where: { $0.path.hasPrefix(b) }) { out.append(String(b.dropLast())) }
        return out
    }

    public static func totalBytes(_ files: [File]) -> Int64 {
        files.reduce(0) { acc, f in
            let (sum, overflow) = acc.addingReportingOverflow(max(0, f.size))
            return overflow ? Int64.max : sum
        }
    }

    /// „412 MB“ für die Anzeige.
    public static func sizeText(_ bytes: Int64) -> String {
        let mb = Double(bytes) / 1_000_000
        if mb >= 1000 { return String(format: "%.1f GB", mb / 1000).replacingOccurrences(of: ".", with: ",") }
        return "\(Int(mb.rounded())) MB"
    }

    /// Tempo des Modells für die Einstellung „Tempo“ der App (1,0 ist das Tempo der Hörproben).
    public static func speed(tempo: Double) -> Float {
        Float(1.05 * min(max(tempo, 0.5), 1.5))
    }

    /// Der Satz, wie Supertonic ihn bekommt: Wörter der Ausspracheliste in der Schreibweise für die Stimme, Zahlen,
    /// Daten und Uhrzeiten als deutsche Wörter.
    public static func spoken(_ text: String) -> String { SpokenNumbers.german(SpokenWords.respell(text)) }
}

/// Wo Supertonic rechnet. Im Vordergrund nimmt iOS, was am schnellsten ist (auch den Grafikchip). Im Hintergrund
/// (Bildschirm gesperrt, andere App vorn) verbietet iOS Arbeit auf dem Grafikchip, die Berechnung scheitert dann mit
/// „Unable to compute the prediction using ML Program“ (Messung vom 25.11.2026). Dort rechnet nur der Prozessor.
/// Scheitert ein Satz, kommt ein zweiter Versuch auf dem Prozessor mit frisch geladenem Modell, erst danach spricht
/// die Apple-Stimme. Scheitern zwei Sätze in Folge ganz, ruht Supertonic nur für den Rest dieser Antwort: Die nächste
/// Antwort (oder die Rückkehr in den Vordergrund) beginnt mit frisch geladenem Modell von vorn (`revive`). Reine
/// Entscheidung, die App lädt das Modell passend.
public struct VoiceCompute: Equatable, Sendable {
    public enum Units: String, Equatable, Sendable {
        /// Alles, was das Gerät hat (Grafikchip, Neural Engine, Prozessor). Nur im Vordergrund erlaubt.
        case all
        /// Nur der Prozessor. Langsamer, geht aber auch im Hintergrund.
        case cpu
    }

    /// So viele Sätze in Folge dürfen ganz scheitern (beide Versuche), dann ruht Supertonic bis zum nächsten Anlauf.
    public static let failureLimit = 2
    /// So viele Sätze einer Antwort rechnet die App höchstens voraus (Ton im Speicher: rund 0,2 MB je Sekunde).
    public static let ahead = 30

    /// Der Grafikchip hat im Vordergrund versagt: Bis zum Neuladen rechnet nur noch der Prozessor.
    public private(set) var cpuOnly = false
    /// Sätze in Folge, bei denen auch der zweite Versuch gescheitert ist.
    public private(set) var failures = 0
    /// Supertonic ruht nach `failureLimit` gescheiterten Sätzen, die Apple-Stimme spricht. Endet mit `revive`.
    public private(set) var resting = false

    public init() {}

    /// Womit der nächste Satz gerechnet wird.
    public func units(foreground: Bool) -> Units { cpuOnly || !foreground ? .cpu : .all }

    /// Die Fehlermeldung von iOS, wenn die App im Hintergrund auf den Grafikchip wollte.
    public static func backgroundDenied(_ error: String) -> Bool {
        let e = error.lowercased()
        return e.contains("backgroundexecutionnotpermitted") || e.contains("gpu work from background")
    }

    /// Ein Satz ist gesprochen. `firstError`: Der erste Versuch war gescheitert, erst der zweite auf dem Prozessor
    /// hat geklappt. Lag das nicht am Hintergrund, bleibt es beim Prozessor (sonst scheiterte jeder Satz erst einmal).
    public mutating func succeeded(with units: Units, firstError: String?) {
        failures = 0
        if let firstError, units == .all, !Self.backgroundDenied(firstError) { cpuOnly = true }
    }

    /// Beide Versuche sind gescheitert. true: Supertonic ruht jetzt, die Apple-Stimme spricht den Rest der Antwort.
    public mutating func failed() -> Bool {
        failures += 1
        if failures >= Self.failureLimit { resting = true }
        return resting
    }

    /// Eine neue Antwort beginnt oder die App kommt nach vorn. true: Supertonic hat geruht und fängt mit frisch
    /// geladenem Modell von vorn an. Ohne Ruhe ändert sich nichts.
    public mutating func revive() -> Bool {
        guard resting else { return false }
        reset()
        return true
    }

    /// Das Modell wird neu geladen: alles wieder wie am Anfang.
    public mutating func reset() { self = VoiceCompute() }

    /// Kurzer Text fürs Protokoll (Fehlermeldungen von iOS sind sehr lang).
    public static func brief(_ error: String, limit: Int = 300) -> String {
        let one = error.split(whereSeparator: \.isNewline).joined(separator: " ")
        return one.count > limit ? String(one.prefix(limit)) + "…" : one
    }

    /// Protokollzeile, wenn die Apple-Stimme einen deutschen Satz spricht, obwohl Supertonic gewählt ist: Anfang des
    /// Satzes (damit sich eine Meldung zuordnen lässt), ob die App vorn war, und der Grund.
    public static func fallbackLine(sentence: String, reason: String, foreground: Bool, start: Int = 40) -> String {
        let one = sentence.split(whereSeparator: \.isNewline).joined(separator: " ").trimmingCharacters(in: .whitespaces)
        let place = foreground ? "App vorn" : "App im Hintergrund"
        // start <= 0: kein Text aus der Antwort ins Protokoll (Einstellung „Nutzung aufzeichnen“ ist aus)
        guard start > 0 else {
            return "Apple-Stimme statt Supertonic (\(place)), Satz mit \(one.count) Zeichen. Grund: " + brief(reason, limit: 200)
        }
        let head = one.count > start ? String(one.prefix(start)) + "…" : one
        return "Apple-Stimme statt Supertonic (\(place)): „\(head)“. Grund: " + brief(reason, limit: 200)
    }

    /// Zusatz der Protokollzeile mit der Rechenzeit: womit und wo gerechnet wurde.
    public static func timingNote(processor: Bool, foreground: Bool) -> String {
        (processor ? ", Prozessor" : "") + (foreground ? "" : ", App im Hintergrund")
    }
}

/// Protokolleinträge, die ohne Verbindung zum PC nicht verloren gehen sollen (Rückfälle auf die Apple-Stimme): Sie
/// warten in einer Datei auf die nächste Verbindung. Hier nur die Regel für die Liste, die Datei führt die App.
public enum KeptLog {
    /// Mehr Einträge warten nicht; die ältesten fallen weg.
    public static let limit = 60

    public static func appended<T>(_ list: [T], _ entry: T, limit: Int = KeptLog.limit) -> [T] {
        Array((list + [entry]).suffix(max(limit, 1)))
    }
}
