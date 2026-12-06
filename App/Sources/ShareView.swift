import SwiftUI
import RelayCore

/// "In Relay öffnen" (no Share Extension): a file opened from Files, Mail or another app arrives through `onOpenURL`.
/// The sheet asks where it goes and uploads the files. Default is "An Jarvis geben" (since 0.4.4): Jarvis opens and gets
/// the upload paths with the note (`JarvisDocs.prompt`), he hands the file on. "Neue Sitzung" starts a new agent in the
/// vault folder whose first message is the note plus the upload paths. "Ins Vault einsortieren" starts an agent that files the uploads
/// (`VaultDrop`), "In Dokumente ablegen" one that asks for the folder below the documents root first (`DocDrop`).
/// A running session gets the paths only when it was tapped (`ShareLogic.target`).
struct ShareView: View {
    @EnvironmentObject var model: AppModel
    let files: [URL]
    let onDone: () -> Void

    @State private var query = ""
    @State private var picked: ShareTarget?
    @State private var message = ""
    @State private var sending = false
    @State private var progress = ""
    @State private var error: String?
    @State private var askForce = false

    private struct Item: Identifiable { let id: URL; let name: String; let size: Int }

    private var items: [Item] {
        files.enumerated().map { n, u in
            let size = (try? u.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? -1
            return Item(id: u, name: ShareLogic.cleanName(u.lastPathComponent, ext: u.pathExtension, n: n + 1), size: size)
        }
    }

    private var target: ShareTarget { ShareLogic.target(picked: picked) }
    private var targets: [Session] { ShareLogic.targets(Array(model.sessions.values), lastKey: model.lastOpenedKey, query: query) }

    var body: some View {
        NavigationStack {
            List {
                Section("Dateien") {
                    ForEach(items) { i in
                        HStack {
                            Image(systemName: "doc")
                            Text(i.name).lineLimit(1).truncationMode(.middle)
                            Spacer()
                            Text(ShareLogic.sizeLabel(i.size)).font(.caption).foregroundStyle(i.size > ShareLogic.maxBytes ? .red : .secondary)
                        }
                    }
                }
                Section("Nachricht (optional)") {
                    TextField(hint, text: $message, axis: .vertical).lineLimit(1...5).accessibilityIdentifier("shareMessage")
                }
                Section("Ziel") {
                    targetRow(.jarvis, id: "shareJarvis", icon: "waveform", title: "An Jarvis geben",
                              note: "Jarvis bekommt Datei und Nachricht und gibt sie an die passende Sitzung weiter")
                    targetRow(.newSession, id: "shareNew", icon: "plus.bubble", title: "Neue Sitzung",
                              note: "Ein neuer Agent im Vault-Ordner bekommt die Datei und deine Nachricht")
                }
                Section("Ablegen") {
                    targetRow(.vault, id: "shareVault", icon: "archivebox", title: "Ins Vault einsortieren",
                              note: "Ein Agent sucht den Ordner des Vorgangs, schlägt Ziele vor und fragt dich, wohin")
                    targetRow(.documents, id: "shareDocs", icon: "folder", title: "In Dokumente ablegen",
                              note: "Ein Agent schlägt Ordner in deinen Dokumenten vor und fragt dich, wohin")
                }
                Section("Oder in eine bestehende Sitzung senden") {
                    TextField("Sitzung suchen", text: $query).textInputAutocapitalization(.never).autocorrectionDisabled()
                    if targets.isEmpty {
                        Text(model.state == .connected ? "Keine laufende Sitzung gefunden" : "Nicht verbunden: \(model.connLabel)")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(targets) { s in
                        Button { picked = .session(s.key) } label: {
                            HStack(spacing: 10) {
                                StateDot(state: s.shownState)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(s.name).lineLimit(1)
                                    Text("\(s.alias) · \(s.folder)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                }
                                Spacer()
                                if target == .session(s.key) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }
                        }.foregroundStyle(.primary)
                    }
                }
                if !progress.isEmpty { Section { Text(progress).font(.footnote) } }
                if let e = error { Section { Text(e).foregroundStyle(.red).font(.footnote) } }
            }
            .keyboardHideBar()
            .navigationTitle("In Relay öffnen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { onDone() }.disabled(sending) }
                ToolbarItem(placement: .confirmationAction) {
                    Button(sending ? "Sende…" : ShareLogic.confirmLabel(target)) { Task { await send(force: false) } }
                        .disabled(sending || !ShareLogic.canSend(files: files.count, text: nil, message: message))
                        .accessibilityIdentifier("shareSend")
                }
            }
            .confirmationDialog("Die Sitzung arbeitet gerade.", isPresented: $askForce, titleVisibility: .visible) {
                Button("Trotzdem senden") { Task { await send(force: true) } }
                Button("Abbrechen", role: .cancel) {}
            }
        }
    }

    private var hint: String {
        switch target {
        case .jarvis: return "Was soll Jarvis damit tun?"
        case .newSession: return "Was soll der Agent damit tun?"
        case .vault, .documents: return "Hinweis für den Agenten (worum geht es?)"
        case .session: return "Was soll die Sitzung damit tun?"
        }
    }

    private func targetRow(_ t: ShareTarget, id: String, icon: String, title: String, note: String) -> some View {
        Button { picked = t } label: {
            HStack(spacing: 10) {
                Image(systemName: icon)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).lineLimit(1)
                    Text(note).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer()
                if target == t { Image(systemName: "checkmark").foregroundStyle(.tint) }
            }
        }.foregroundStyle(.primary).accessibilityIdentifier(id).accessibilityValue(target == t ? "gewählt" : "")
    }

    private func send(force: Bool) async {
        let target = self.target
        var s: Session?
        if case .session(let key) = target {
            s = model.session(for: key)
            guard s != nil else { error = "Die gewählte Sitzung gibt es nicht mehr. Bitte ein anderes Ziel wählen."; return }
        }
        sending = true; error = nil
        defer { sending = false }
        // wait a moment for the link when the app was just started by the share
        for _ in 0..<40 where model.state != .connected { try? await Task.sleep(nanoseconds: 250_000_000) }
        guard model.state == .connected else { error = "Nicht verbunden: \(model.connLabel)"; return }
        do {
            var paths: [String] = []
            for (n, f) in items.enumerated() {
                guard f.size <= ShareLogic.maxBytes else { throw RelayError("\(f.name) ist größer als 50 MB") }
                progress = "Lade \(n + 1)/\(items.count) \(f.name) hoch…"
                let ok = f.id.startAccessingSecurityScopedResource()
                defer { if ok { f.id.stopAccessingSecurityScopedResource() } }
                let url = f.id
                var name = f.name
                var data = try await Task.detached(priority: .userInitiated) { try Data(contentsOf: url) }.value
                (name, data) = await Task.detached(priority: .userInitiated) { [nm = name, d = data] in AttachPrep.prepared(name: nm, data: d) }.value
                let label = name
                paths.append(try await model.upload(name: label, data: data) { p in
                    Task { @MainActor in progress = "Lade \(n + 1)/\(items.count) \(label) hoch… \(Int(p * 100)) %" }
                })
            }
            if target == .jarvis {
                // Jarvis öffnet sich im aktuellen Tab und bekommt den Auftrag mit den Pfaden; zu sehen sind Nachricht und Dateinamen
                progress = ""
                let route = Route.jarvisSend(shown: JarvisDocs.shown(message: message, names: items.map(\.name)),
                                             text: JarvisDocs.prompt(message: message, paths: paths, vault: model.vaultDir))
                UsageRecorder.shared.record("teilen", "an jarvis", kind: "datei", length: paths.count)
                onDone()
                AppRouter.shared.push(route, in: AppRouter.shared.tab)
                return
            }
            let start: (prompt: String, name: String)?
            switch target {
            case .jarvis: start = nil
            case .newSession: start = (ShareLogic.body(message: message, paths: paths, text: nil), ShareLogic.sessionName(paths: paths))
            case .vault: start = (VaultDrop.prompt(paths: paths, note: message, docs: model.docsDir), VaultDrop.name(paths: paths))
            case .documents: start = (DocDrop.prompt(paths: paths, note: message, root: model.docsDir), DocDrop.name(paths: paths))
            case .session: start = nil
            }
            if let start {
                progress = target == .newSession ? "Starte die neue Sitzung…" : "Starte den Agenten…"
                let tmux = try await model.launch(alias: model.defaultLaunchAlias, cwd: model.vaultDir, prompt: start.prompt, name: start.name)
                progress = ""
                onDone()
                Task { await model.openLaunched(tmux: tmux) }
                return
            }
            guard let s else { return }
            progress = "Sende an \(s.name)…"
            try await model.send(s, text: ShareLogic.body(message: message, paths: paths, text: nil), force: force)
            progress = ""
            model.openChat = s.key
            onDone()
        } catch {
            progress = ""
            if !force, let e = error as? RelayError, e.remote, OutboxLogic.isBusyRefusal(e.message) { askForce = true }
            else { self.error = error.localizedDescription }
        }
    }
}
