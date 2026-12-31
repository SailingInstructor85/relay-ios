import SwiftUI
import RelayCore

/// „Kinolicht“ unter „Smart Home“: Kino-Modus an und aus, Raumscan für die Raumskizze am PC und ein Raumvideo, mit dem
/// sich die Lampen später mit dem Bild vergleichen lassen.
struct KinoView: View {
    @EnvironmentObject var model: AppModel
    @State private var status: Kino.Status?
    @State private var busy: String?
    @State private var outcome: SmartHome.Outcome?
    @State private var scanning = false
    @State private var filming = false
    /// Was noch nicht am PC angekommen ist, für „Nochmal senden“.
    @State private var pending: Pending?

    private enum Pending {
        case room(Data)
        case video(URL, start: Double, duration: Double)
    }

    var body: some View {
        let connected = model.state == .connected
        VStack(spacing: 0) {
            notice
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SectionLabel(title: "Kino-Modus")
                    MoreGroup {
                        MoreRow(title: "Einschalten", symbol: "sparkles.tv", chevron: false, checked: status?.on == true) { Task { await switchMode(true) } }
                            .accessibilityIdentifier("kino.on")
                        MoreDivider()
                        MoreRow(title: "Ausschalten", symbol: "lightbulb", chevron: false, checked: status?.on == false) { Task { await switchMode(false) } }
                            .accessibilityIdentifier("kino.off")
                    }
                    .disabled(busy != nil || !connected)
                    note("Die Lampen folgen dem Bild des PCs. Beim Ausschalten leuchten sie wieder wie vorher.")

                    SectionLabel(title: "Raum")
                    MoreGroup {
                        MoreRow(title: "Raum scannen", symbol: "cube.transparent", chevron: false) { startScan() }
                            .accessibilityIdentifier("kino.scan")
                    }
                    .disabled(busy != nil || !connected)
                    note("Einmal langsam durch den Raum gehen, dann jede Lampe anpeilen. Die Raumskizze am PC wird ersetzt, der alte Stand bleibt dort gesichert.")

                    SectionLabel(title: "Vergleich")
                    MoreGroup {
                        MoreRow(title: "Raumvideo aufnehmen", symbol: "video", chevron: false) { startFilm() }
                            .accessibilityIdentifier("kino.film")
                    }
                    .disabled(busy != nil || !connected)
                    note("Höchstens \(Int(Kino.maxVideoSeconds)) Sekunden, ohne Ton. Bildschirm und Lampen sollten zusammen im Bild sein, das iPhone möglichst ruhig halten. Das Video geht nur an deinen PC.")
                        .padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("Kinolicht")
        .navigationBarTitleDisplayMode(.inline)
        .relayPage()
        .onAppear { UsageRecorder.shared.screen("kinolicht") }
        .task(id: connected) { if connected, status == nil { await load() } }
        .fullScreenCover(isPresented: $scanning) {
            RoomScanView(names: Kino.markNames(lamps: status?.lamps ?? [])) { data in
                scanning = false
                if let data { pending = .room(data); Task { await sendPending() } }
            }
        }
        .fullScreenCover(isPresented: $filming) {
            RoomFilmView { url, start, duration in
                filming = false
                if let url { pending = .video(url, start: start, duration: duration); Task { await sendPending() } }
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
            .padding(.horizontal, RelaySpace.page).padding(.top, 10)
    }

    @ViewBuilder private var notice: some View {
        if let busy {
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text(busy).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurface)
            }
            .modifier(NoticeCard(id: "kinoRunning"))
        } else if let o = outcome {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: o.ok ? "checkmark.circle" : "exclamationmark.triangle")
                        .foregroundStyle(o.ok ? RelayColor.primary : RelayColor.error).accessibilityHidden(true)
                    Text(verbatim: o.text).font(RelayFont.bodyMedium).foregroundStyle(o.ok ? RelayColor.onSurface : RelayColor.error)
                        .accessibilityIdentifier("kinoResult")
                }
                if pending != nil {
                    Button("Nochmal senden") { Task { await sendPending() } }.buttonStyle(RelayTonalButtonStyle())
                }
            }
            .modifier(NoticeCard(id: nil))
        }
    }

    private struct NoticeCard: ViewModifier {
        let id: String?
        func body(content: Content) -> some View {
            let card = content.padding(12).frame(maxWidth: .infinity, alignment: .leading).relayCard()
                .padding(.horizontal, RelaySpace.rowOuter).padding(.top, 8).padding(.bottom, 4)
            if let id { card.accessibilityElement(children: .combine).accessibilityIdentifier(id) } else { card }
        }
    }

    private func startScan() {
        guard RoomScanView.supported else {
            outcome = .init(ok: false, text: "Dieses Gerät kann keinen Raum scannen. Dafür braucht es ein iPhone Pro mit LiDAR.")
            return
        }
        guard let status, !status.lamps.isEmpty else {
            outcome = .init(ok: false, text: "Der PC nennt noch keine Lampen. Bitte Kinolicht am PC einmal einrichten.")
            return
        }
        scanning = true
    }

    private func startFilm() {
        guard CameraPicker.available else {
            outcome = .init(ok: false, text: "Dieses Gerät hat keine Kamera.")
            return
        }
        filming = true
    }

    private func load() async {
        busy = "Kinolicht am PC wird abgefragt …"
        await call("status", show: false)
        busy = nil
    }

    private func switchMode(_ on: Bool) async {
        guard busy == nil else { return }
        busy = on ? "Kino-Modus wird eingeschaltet …" : "Kino-Modus wird ausgeschaltet …"
        UsageRecorder.shared.record("smarthome", "aktion", kind: on ? "kino.on" : "kino.off")
        await call(on ? "on" : "off", show: true)
        busy = nil
    }

    private func call(_ action: String, show: Bool) async {
        let sent = Date().timeIntervalSince1970
        do {
            let reply = try await model.rpc(SmartHome.rpc, Kino.params(action), timeout: Kino.timeout)
            if let s = Kino.status(reply, sent: sent, received: Date().timeIntervalSince1970) { status = s }
            let o = Kino.outcome(reply)
            if show || !o.ok { outcome = o }
        } catch { fail(error, action) }
    }

    private func fail(_ error: Error, _ what: String) {
        let e = error as? RelayError
        let o = Kino.failure(message: e?.message ?? error.localizedDescription, remote: e?.remote ?? false)
        outcome = o
        UsageRecorder.shared.record("smarthome", "fehler", kind: "kino." + what, error: o.text)
    }

    /// Lädt Scan oder Video hoch und lässt den PC die Datei übernehmen. Scheitert der Weg, bleibt alles für einen
    /// neuen Versuch liegen. Lehnt der PC den Inhalt ab, hilft nur eine neue Aufnahme.
    private func sendPending() async {
        guard busy == nil, let item = pending else { return }
        outcome = nil
        defer { busy = nil }
        do {
            let params: JSON
            switch item {
            case .room(let data):
                busy = "Raumscan geht an den PC …"
                params = Kino.roomParams(path: try await model.upload(name: "raumscan.json", data: data))
            case .video(let url, let start, let duration):
                busy = "Uhren werden abgeglichen …"
                let sent = Date().timeIntervalSince1970
                let reply = try await model.rpc(SmartHome.rpc, Kino.params("status"), timeout: Kino.timeout)
                let offset = Kino.status(reply, sent: sent, received: Date().timeIntervalSince1970)?.clockOffset ?? 0
                busy = "Video geht an den PC …"
                let data = try await Task.detached { try Data(contentsOf: url) }.value
                let path = try await model.upload(name: "raumvideo.mov", data: data) { p in busy = "Video geht an den PC, \(Int(p * 100)) % …" }
                params = Kino.videoParams(path: path, start: start + offset, duration: duration)
            }
            busy = "Der PC verarbeitet die Datei …"
            outcome = Kino.outcome(try await model.rpc(SmartHome.rpc, params, timeout: Kino.timeout))
            if case .video(let url, _, _) = item { try? FileManager.default.removeItem(at: url) }
            pending = nil
        } catch { fail(error, "senden") }
    }
}
