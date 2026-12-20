import Foundation

/// Webseiten aus Jarvis-Antworten im Pop-up (Martin, 20.12.2026): Ein Link auf eine https-Seite oder auf eine
/// HTML-Datei vom PC öffnet sich in einem Blatt mit Web-Ansicht innerhalb von Relay, statt die App zu verlassen.
///
/// Eine HTML-Datei vom PC lädt die Web-Ansicht über ein eigenes Schema (`relay-pc://pc/home/<name>/…/seite.html`).
/// So lösen sich relative Verweise der Seite (Bilder, CSS, Skripte) von selbst auf, und die App holt jede Datei
/// einzeln vom PC (`file_info`, `file_get`). Herausgegeben wird nur, was im Ordner der Seite oder darunter liegt
/// und was `JarvisFiles` auch als Dokument zeigen würde (kein versteckter Ordner, nichts mit Zugangsdaten).
public enum JarvisWeb {
    public static let scheme = "relay-pc"
    static let host = "pc"

    public enum Page: Equatable, Sendable {
        /// Eine Seite im Netz (nur https).
        case web(String)
        /// Eine HTML-Datei am PC, mit vollem Pfad.
        case local(String)
    }

    public static func isHtml(_ name: String) -> Bool { ["html", "htm"].contains(FileKinds.ext(name)) }

    /// Wohin ein Link aus einer Antwort im Pop-up führt. nil, wenn er nicht ins Pop-up gehört: http ohne s, andere
    /// Schemata (mailto:, tel:), Dateien, die keine HTML-Seite sind oder die `JarvisFiles` nicht herausgibt.
    public static func page(for raw: String, home: String? = nil) -> Page? {
        switch LinkTargets.resolve(raw, base: home) {
        case .web(let u):
            guard u.lowercased().hasPrefix("https://"), u.count > 8 else { return nil }
            return .web(u)
        case .file(let path, _):
            guard isHtml(path), let p = JarvisFiles.clean(path, home: home) else { return nil }
            return .local(p)
        case .other, .none:
            return nil
        }
    }

    private static let pathAllowed: CharacterSet = {
        var c = CharacterSet.urlPathAllowed
        c.remove(charactersIn: "?#%;")
        return c
    }()

    /// Die Adresse, unter der die Web-Ansicht eine HTML-Datei vom PC lädt.
    public static func localURL(_ path: String) -> String {
        let p = path.hasPrefix("/") ? path : "/" + path
        return scheme + "://" + host + (p.addingPercentEncoding(withAllowedCharacters: pathAllowed) ?? p)
    }

    /// Der Ordner einer Datei (ohne Schrägstrich am Ende).
    public static func folder(_ path: String) -> String {
        guard let i = path.lastIndex(of: "/") else { return "" }
        return String(path[..<i])
    }

    /// Die Datei am PC, die eine Anfrage der Web-Ansicht meint, wenn sie zur Seite `page` gehört: die Seite selbst
    /// oder eine Datei in ihrem Ordner oder darunter, die `JarvisFiles` herausgibt. Sonst nil.
    public static func resource(_ url: String, page: String) -> String? {
        let prefix = scheme + "://"
        guard url.lowercased().hasPrefix(prefix) else { return nil }
        let rest = url.dropFirst(prefix.count)
        guard let slash = rest.firstIndex(of: "/"), rest[..<slash].lowercased() == host else { return nil }
        var raw = String(rest[slash...])
        if let cut = raw.firstIndex(where: { $0 == "?" || $0 == "#" }) { raw = String(raw[..<cut]) }
        var path = LinkTargets.normalize(LinkTargets.decode(raw))
        if path.hasPrefix("/~/") { path.removeFirst() }
        guard JarvisFiles.allowed(path) else { return nil }
        let root = folder(page)
        guard !root.isEmpty, path == page || path.hasPrefix(root + "/") else { return nil }
        return path
    }

    private static let mimes: [String: String] = [
        "html": "text/html", "htm": "text/html", "css": "text/css", "js": "text/javascript", "mjs": "text/javascript",
        "json": "application/json", "map": "application/json", "svg": "image/svg+xml", "ico": "image/x-icon",
        "woff": "font/woff", "woff2": "font/woff2", "ttf": "font/ttf", "otf": "font/otf", "wasm": "application/wasm",
        "webmanifest": "application/manifest+json", "csv": "text/csv", "txt": "text/plain", "xml": "text/xml",
    ]

    /// Der Inhaltstyp, mit dem die App eine Datei an die Web-Ansicht gibt.
    public static func mime(_ path: String) -> String { mimes[FileKinds.ext(path)] ?? FileKinds.mime(path) }

    /// Ob der Inhaltstyp Text ist (dann nennt die App UTF-8 als Zeichensatz).
    public static func isText(_ mime: String) -> Bool {
        mime.hasPrefix("text/") || mime == "application/json" || mime == "image/svg+xml" || mime == "application/manifest+json"
    }

    /// Der Titel des Blatts, solange die Seite keinen eigenen nennt: der Dateiname oder der Rechnername der Adresse.
    public static func title(_ page: Page) -> String {
        switch page {
        case .local(let p): return p.split(separator: "/").last.map(String.init) ?? p
        case .web(let u):
            let rest = u.dropFirst("https://".count)
            let hostPart = rest.prefix { $0 != "/" && $0 != "?" && $0 != "#" }
            let h = hostPart.split(separator: "@").last.map(String.init) ?? String(hostPart)
            return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
        }
    }

    /// Ob die Web-Ansicht einer Adresse selbst folgt (https, die eigene Datei vom PC, leere Seite). Alles andere
    /// (mailto:, tel:, App-Links) geht ans System; http ohne s lädt die Web-Ansicht nicht.
    public static func staysInside(_ url: String) -> Bool {
        let l = url.lowercased()
        return l.hasPrefix("https://") || l.hasPrefix(scheme + "://") || l.hasPrefix("about:") || l.hasPrefix("blob:") || l.hasPrefix("data:")
    }
}
