import SwiftUI
import RelayCore

/// Dokumente, die Jarvis in einer Antwort mitgibt (`JarvisFiles`): je Datei eine Marke unter der Antwort. Antippen
/// öffnet die Vorschau (dort auch Teilen und Sichern), langes Drücken bietet Teilen, Sichern und Pfad kopieren.
/// Gezeigt wird nur, was der PC bestätigt hat (`file_info`): Es gibt die Datei, und das Gateway gibt sie heraus.
@MainActor
struct JarvisFileRow: View {
    @EnvironmentObject var model: AppModel
    let paths: [String]
    /// Unbekannte Pfade am PC nachschlagen (nur bei den jüngsten Antworten, `JarvisFiles.lookupTurns`).
    var lookup = true
    var onOpen: (RemoteRef) -> Void
    var onError: (String) -> Void = { _ in }
    /// Marken sind dazugekommen: Der Verlauf kann ihnen ans Ende folgen.
    var onShown: () -> Void = {}
    @State private var refs: [RemoteRef] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(refs) { r in
                FileChip(ref: r, onOpen: onOpen, onError: onError)
                    .accessibilityIdentifier("jarvisFile")
            }
        }
        .task(id: key) { await load() }
        .onChange(of: refs.count) { _, _ in onShown() }
    }

    /// Neu nachsehen, wenn sich die Pfade ändern oder die Verbindung steht.
    private var key: String { paths.joined(separator: "\n") + (model.state == .connected ? "\n+" : "\n-") }

    private func load() async {
        // sofort, was schon bekannt ist (auch ohne Verbindung), dann der Rest vom PC
        refs = known()
        guard lookup, model.state == .connected else { return }
        for p in paths where JarvisFileRefs.known(p) == nil {
            if Task.isCancelled { return }
            if await JarvisFileRefs.lookup(p) != nil { refs = known() }
        }
    }

    /// Die bestätigten Dateien in der Reihenfolge der Antwort, jede einmal (`~/a.pdf` und der ausgeschriebene Pfad
    /// sind am PC dieselbe Datei).
    private func known() -> [RemoteRef] {
        var seen = Set<String>()
        return paths.compactMap { JarvisFileRefs.known($0) }.filter { seen.insert($0.path).inserted }
    }
}

/// Was der PC zu den Dateien aus Jarvis-Antworten gesagt hat. Bestätigte Dateien bleiben auf dem iPhone bekannt
/// (UserDefaults), damit ihre Marke auch ohne Verbindung da ist und eine schon geladene Datei sich öffnen lässt.
/// Absagen gelten nur bis zum nächsten Start der App.
@MainActor
enum JarvisFileRefs {
    private static let key = "jarvisFileRefs"
    private static let limit = 300
    private static var refs: [String: RemoteRef] = load()
    private static var missing = Set<String>()

    /// Die Pfade je Antworttext, damit der Verlauf sie nicht bei jedem Neuaufbau wieder heraussucht.
    private static var found: [String: [String]] = [:]

    static func known(_ path: String) -> RemoteRef? { refs[path] }

    /// Die Dateien, die eine fertige Antwort nennt (`JarvisFiles.paths`).
    static func paths(in answer: String) -> [String] {
        guard answer.contains("/") else { return [] }
        if let p = found[answer] { return p }
        if found.count >= 400 { found.removeAll() }
        let p = JarvisFiles.paths(in: answer)
        found[answer] = p
        return p
    }

    /// Fragt den PC nach der Datei. nil, wenn es sie nicht gibt, das Gateway sie nicht herausgibt oder die Verbindung fehlt.
    static func lookup(_ path: String) async -> RemoteRef? {
        if missing.contains(path) { return nil }
        do {
            let r = try await FileStore.shared.info(path)
            remember(r, for: path)
            return r
        } catch {
            // nur eine Absage des Gateways merken; nach einem Verbindungsfehler wird später noch einmal gefragt
            if (error as? RelayError)?.remote == true { missing.insert(path) }
            return nil
        }
    }

    /// `path`: der Pfad, wie er in der Antwort steht (das Gateway antwortet mit dem ausgeschriebenen).
    static func remember(_ ref: RemoteRef, for path: String) {
        if refs.count >= limit { refs.removeAll() }
        refs[path] = ref
        missing.remove(path)
        save()
    }

    /// Der neue Stand einer schon bekannten Datei (Größe, Änderungszeit), unter jedem Pfad, der auf sie zeigt.
    static func refresh(_ ref: RemoteRef) {
        var changed = false
        for (k, v) in refs where v.path == ref.path && v != ref {
            refs[k] = ref
            changed = true
        }
        if changed { save() }
    }

    private static func load() -> [String: RemoteRef] {
        guard let raw = UserDefaults.standard.dictionary(forKey: key) else { return [:] }
        var out: [String: RemoteRef] = [:]
        for (k, v) in raw {
            guard let d = v as? [String: Any], let path = d["path"] as? String else { continue }
            out[k] = RemoteRef(path: path, name: d["name"] as? String, size: d["size"] as? Int ?? -1, mime: d["mime"] as? String ?? "",
                               kind: d["kind"] as? String ?? "", mtime: d["mtime"] as? Double ?? 0)
        }
        return out
    }

    private static func save() {
        var raw: [String: Any] = [:]
        for (k, r) in refs {
            raw[k] = ["path": r.path, "name": r.name, "size": r.size, "mime": r.mime, "kind": r.kind, "mtime": r.mtime] as [String: Any]
        }
        UserDefaults.standard.set(raw, forKey: key)
    }
}
