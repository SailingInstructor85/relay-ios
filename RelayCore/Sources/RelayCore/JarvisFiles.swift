import Foundation

/// Dokumente, die Jarvis im Chat mitgibt (Martin, 30.11.2026): Nennt eine Antwort eine Datei vom PC mit vollem Pfad,
/// steht sie unter der Antwort als antippbare Marke, öffnet sich in der Vorschau und lässt sich teilen. Jarvis (oder
/// der Chief) braucht dafür kein eigenes Werkzeug, der Pfad im Text genügt:
/// - als Markdown-Link: `[Kostenvoranschlag](~/Dokumente/Auto/kva.pdf)`, bei Leerzeichen `[…](<~/Dokumente/Mein Auto/kva.pdf>)`
/// - in Code-Zeichen: `` `/home/martin/Dokumente/Mein Auto/kva.pdf` `` (Leerzeichen erlaubt)
/// - frei im Satz: `~/Dokumente/Auto/kva.pdf` (ohne Leerzeichen)
///
/// Erkannt werden nur Dateien aus dem Home (`~/…` oder `/home/<name>/…`) mit Dateiendung, nichts aus versteckten
/// Ordnern und nichts, was nach Zugangsdaten aussieht. Ob es die Datei gibt und der PC sie herausgibt, entscheidet
/// danach das Gateway (`file_info`); die App zeigt nur, was es bestätigt.
public enum JarvisFiles {
    /// Höchstens so viele Marken unter einer Antwort.
    public static let maxPerAnswer = 6
    /// Unbekannte Pfade schlägt die App nur für die jüngsten Antworten am PC nach; ältere zeigen, was schon bekannt ist.
    public static let lookupTurns = 20
    /// Wenn ein angetippter Link im Jarvis-Chat auf eine Datei zeigt, die hier nicht herausgegeben wird.
    public static let refused = "Diese Datei zeigt Relay im Jarvis-Chat nicht: nur Dateien aus dem Home, keine versteckten Ordner und nichts mit Zugangsdaten."

    private static let fence = Rx.make("(?m)^[ \\t]*(```|~~~).*?^[ \\t]*\\1[ \\t]*$", [.dotMatchesLineSeparators])
    private static let mdLink = Rx.make("\\[[^\\]\\n]*\\]\\(\\s*(?:<([^>\\n]+)>|([^)\\s]+))(?:\\s+\"[^\"\\n]*\")?\\s*\\)")
    private static let codeSpan = Rx.make("`([^`\\n]+)`")
    private static let bare = Rx.make("(?<![\\w/.~-])(?:~|/home/[^/\\s]+)/[^\\s<>()\\[\\]\"'`|*]+")
    private static let extOK = Rx.make("^[a-z0-9]{1,8}$")
    private static let secretExt: Set<String> = ["pem", "key", "keystore", "jks", "p12", "pfx", "kdbx", "kdb", "env", "gpg", "asc", "ovpn", "ppk"]
    private static let secretWords = ["passwor", "passwör", "kennwort", "zugangsdaten", "credential", "secret"]

    /// Die Dateien, die eine Antwort nennt, in der Reihenfolge des Textes, jede einmal, höchstens `maxPerAnswer`.
    /// `home`: das Home am PC (`/home/<name>`), falls bekannt; dann wird `~/` ausgeschrieben.
    public static func paths(in answer: String, home: String? = nil) -> [String] {
        guard answer.contains("/") else { return [] }
        // Codeblöcke (Ausgaben von Befehlen, Listen) zählen nicht: gleich lange Leerzeichen, damit die Stellen stimmen
        var text = answer
        for m in Rx.matches(fence, text).reversed() {
            text = (text as NSString).replacingCharacters(in: m.range, with: String(repeating: " ", count: m.range.length))
        }
        var found: [(Int, String)] = []
        var taken: [NSRange] = []
        func overlaps(_ r: NSRange) -> Bool {
            taken.contains { $0.location < r.location + r.length && r.location < $0.location + $0.length }
        }
        for m in Rx.matches(mdLink, text) {
            taken.append(m.range)
            let angle = Rx.group(m, 1, in: text)
            if let p = clean(angle.isEmpty ? Rx.group(m, 2, in: text) : angle, home: home) { found.append((m.range.location, p)) }
        }
        for m in Rx.matches(codeSpan, text) where !overlaps(m.range) {
            taken.append(m.range)
            if let p = clean(Rx.group(m, 1, in: text), home: home) { found.append((m.range.location, p)) }
        }
        for m in Rx.matches(bare, text) where !overlaps(m.range) {
            let raw = Links.trimUrl((text as NSString).substring(with: m.range))
            if let p = clean(raw, home: home) { found.append((m.range.location, p)) }
        }
        var seen = Set<String>()
        let ordered = found.sorted { $0.0 < $1.0 }.map(\.1).filter { seen.insert($0).inserted }
        return Array(ordered.prefix(maxPerAnswer))
    }

    /// Ein Pfad, wie er im Text steht, als Datei aus dem Home: ohne Zeilenangabe, `..` aufgelöst, `~/` ausgeschrieben,
    /// wenn das Home bekannt ist. nil, wenn es keine erlaubte Datei ist.
    public static func clean(_ raw: String, home: String? = nil) -> String? {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = t.lowercased()
        guard t.hasPrefix("~/") || t.hasPrefix("/home/") || lower.hasPrefix("file:///home/") else { return nil }
        guard case .file(let resolved, _) = LinkTargets.resolve(t, base: home) else { return nil }
        // ohne bekanntes Home bleibt `~/` stehen (das Gateway schreibt es aus); `..` trotzdem auflösen
        let path = resolved.hasPrefix("~") ? LinkTargets.normalize(resolved) : resolved
        return allowed(path) ? path : nil
    }

    /// Darf diese Datei im Jarvis-Chat als Dokument erscheinen? Nur Dateien aus dem Home mit Dateiendung, kein
    /// versteckter Ordner im Weg, keine Schlüssel- oder Passwortdateien.
    public static func allowed(_ path: String) -> Bool {
        var parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        if path.hasPrefix("~/") {
            parts.removeFirst()
        } else if path.hasPrefix("/home/"), parts.count >= 4, !parts[2].isEmpty {
            parts.removeFirst(3)
        } else {
            return false
        }
        guard let name = parts.last, !name.isEmpty else { return false }
        if parts.contains(where: { $0.isEmpty || $0.hasPrefix(".") || $0 == ".." }) { return false }
        let ext = FileKinds.ext(name)
        guard Rx.fullMatch(extOK, ext) else { return false }
        let low = name.lowercased()
        if secretExt.contains(ext) || low.hasPrefix("id_") { return false }
        if secretWords.contains(where: { low.contains($0) }) { return false }
        return true
    }
}
