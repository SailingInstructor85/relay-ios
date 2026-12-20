import Foundation

/// Bilder und Diagramme direkt im Jarvis-Chat (Martin, 20.12.2026): Nennt eine Antwort ein Bild vom PC (PNG, JPG, SVG
/// und die übrigen Bildformate), steht es unter der Antwort nicht als kleine Marke, sondern als Vorschaubild in der
/// Breite des Chats. Antippen öffnet es im Vollbild mit Zoom. Die Stimme sagt „Bild: Dateiname“ statt des Pfads.
/// Welche Dateien überhaupt erscheinen dürfen, regelt weiter `JarvisFiles`.
public enum JarvisImages {
    /// Längste Kante des Vorschaubilds, das die App für eine Antwort vom PC holt (`file_get` mit `thumb`).
    public static let previewPx = 1280
    /// Liefert der PC kein verkleinertes Bild, lädt die App das Original nur bis zu dieser Größe für die Vorschau.
    public static let maxInlineBytes = 8 * 1024 * 1024
    /// Eine SVG-Datei wird bis zu dieser Größe im Chat gezeichnet.
    public static let maxSvgBytes = 5 * 1024 * 1024
    /// Seitenverhältnis (Breite durch Höhe), wenn eine SVG-Datei ihre Größe nicht nennt.
    public static let fallbackAspect = 4.0 / 3.0

    private static let rasterExt: Set<String> = ["png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "bmp", "avif"]

    public static func isSvg(_ name: String) -> Bool { FileKinds.ext(name) == "svg" }

    /// Ein Bild, das im Chat als Vorschaubild erscheint (nach der Dateiendung).
    public static func isImage(_ name: String) -> Bool { isSvg(name) || rasterExt.contains(FileKinds.ext(name)) }

    /// Was die Stimme für ein Bild sagt.
    public static func spokenName(_ path: String) -> String {
        let name = path.split(separator: "/").last.map(String.init) ?? path
        return "Bild: " + name
    }

    private static let mdLink = Rx.make("!?\\[[^\\]\\n]*\\]\\(\\s*(?:<([^>\\n]+)>|([^)\\s]+))(?:\\s+\"[^\"\\n]*\")?\\s*\\)")
    private static let codeSpan = Rx.make("`([^`\\n]+)`")
    private static let bare = Rx.make("(?<![\\w/.~-])(?:~|/home/[^/\\s]+)/[^\\s<>()\\[\\]\"'`|*]+")

    /// Der Text zum Vorlesen: Jeder Verweis auf ein Bild vom PC (Markdown-Link, eingebundenes Bild, Pfad in
    /// Code-Zeichen, Pfad frei im Satz) wird zu „Bild: Dateiname“. Alles andere bleibt, wie es ist. Gilt nur für
    /// Dateien, die `JarvisFiles` auch als Dokument erkennt.
    public static func spoken(_ text: String) -> String {
        guard text.contains("/") else { return text }
        var edits: [(NSRange, String)] = []
        func overlaps(_ r: NSRange) -> Bool {
            edits.contains { $0.0.location < r.location + r.length && r.location < $0.0.location + $0.0.length }
        }
        func image(_ raw: String) -> String? {
            guard let p = JarvisFiles.clean(raw), isImage(p) else { return nil }
            return spokenName(p)
        }
        var taken: [NSRange] = []
        func free(_ r: NSRange) -> Bool {
            !taken.contains { $0.location < r.location + r.length && r.location < $0.location + $0.length }
        }
        for m in Rx.matches(mdLink, text) {
            taken.append(m.range)
            let angle = Rx.group(m, 1, in: text)
            if let s = image(angle.isEmpty ? Rx.group(m, 2, in: text) : angle) { edits.append((m.range, s)) }
        }
        for m in Rx.matches(codeSpan, text) where free(m.range) {
            taken.append(m.range)
            if let s = image(Rx.group(m, 1, in: text)) { edits.append((m.range, s)) }
        }
        for m in Rx.matches(bare, text) where free(m.range) {
            let raw = Links.trimUrl((text as NSString).substring(with: m.range))
            let r = NSRange(location: m.range.location, length: (raw as NSString).length)
            if let s = image(raw), !overlaps(r) { edits.append((r, s)) }
        }
        var out = text as NSString
        for (r, s) in edits.sorted(by: { $0.0.location > $1.0.location }) {
            out = out.replacingCharacters(in: r, with: s) as NSString
        }
        return out as String
    }

    // MARK: SVG

    private static let svgTag = Rx.make("<svg\\b[^>]*>", [.caseInsensitive])
    private static let viewBox = Rx.make("\\bviewBox\\s*=\\s*[\"']\\s*[-+0-9.eE]+[\\s,]+[-+0-9.eE]+[\\s,]+([0-9.eE+]+)[\\s,]+([0-9.eE+]+)\\s*[\"']", [.caseInsensitive])
    private static let widthAttr = Rx.make("(?<![\\w-])width\\s*=\\s*[\"']\\s*([0-9.]+)\\s*(px|pt|mm|cm|in)?\\s*[\"']", [.caseInsensitive])
    private static let heightAttr = Rx.make("(?<![\\w-])height\\s*=\\s*[\"']\\s*([0-9.]+)\\s*(px|pt|mm|cm|in)?\\s*[\"']", [.caseInsensitive])

    /// Breite durch Höhe einer SVG-Datei aus ihrem `<svg>`-Element: `width` und `height` in derselben Einheit, sonst
    /// die `viewBox`. nil, wenn beides fehlt oder nicht lesbar ist (Prozentangaben zählen nicht).
    public static func svgAspect(_ svg: String) -> Double? {
        // nur der Anfang: das <svg>-Element steht vorn, die Datei kann groß sein
        let head = String(svg.prefix(8000))
        guard let m = Rx.matches(svgTag, head).first else { return nil }
        let tag = (head as NSString).substring(with: m.range)
        func ratio(_ w: Double?, _ h: Double?) -> Double? {
            guard let w, let h, w > 0, h > 0, w.isFinite, h.isFinite else { return nil }
            return min(max(w / h, 0.1), 10)
        }
        if let w = Rx.matches(widthAttr, tag).first, let h = Rx.matches(heightAttr, tag).first,
           Rx.group(w, 2, in: tag).lowercased() == Rx.group(h, 2, in: tag).lowercased(),
           let r = ratio(Double(Rx.group(w, 1, in: tag)), Double(Rx.group(h, 1, in: tag))) {
            return r
        }
        if let v = Rx.matches(viewBox, tag).first {
            return ratio(Double(Rx.group(v, 1, in: tag)), Double(Rx.group(v, 2, in: tag)))
        }
        return nil
    }

    /// Die kleine Seite, in der die App eine SVG-Datei zeichnet: das Bild in voller Breite auf weißem Grund. Die
    /// Datei liegt daneben (`fileName`), Skripte in ihr laufen so nicht (`<img>`). `zoom`: Aufziehen mit zwei Fingern.
    public static func svgPage(fileName: String, zoom: Bool) -> String {
        let src = fileName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)?
            .replacingOccurrences(of: "'", with: "%27").replacingOccurrences(of: "&", with: "%26") ?? fileName
        let scale = zoom ? "maximum-scale=8, user-scalable=yes" : "maximum-scale=1, user-scalable=no"
        return """
        <!doctype html><html><head><meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, \(scale)">
        <style>html,body{margin:0;padding:0;background:#fff}img{display:block;width:100%;height:auto}</style>
        </head><body><img src='\(src)' alt=''></body></html>
        """
    }
}
