import SwiftUI
import RelayCore

/// „Smart Home“ im Tab „Mehr“: oben Licht (Räume mit Ein, Aus und Stimmungen, dazu „Alle“), darunter der Fernseher.
/// Die App schaltet nicht selbst: Sie schickt dem Gateway den Namen einer fest hinterlegten Aktion (rpc
/// `smart_home`), der PC führt sie aus und meldet das Ergebnis zurück. Die Rückmeldung steht fest über der Liste,
/// damit sie auch sichtbar ist, wenn die angetippte Zeile weiter unten liegt.
struct SmartHomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var running: SmartHome.Action?
    @State private var outcome: SmartHome.Outcome?
    @State private var lastTitle = ""
    @AppStorage("smartHome.lightRoom") private var lightRoomID = SmartHome.lightRooms[0].id

    var body: some View {
        let connected = model.state == .connected
        VStack(spacing: 0) {
            status
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    lightSection(connected: connected)
                    SectionLabel(title: "Fernseher")
                    MoreGroup {
                        ForEach(Array(SmartHome.tv.enumerated()), id: \.element.id) { i, action in
                            if i > 0 { MoreDivider() }
                            MoreRow(title: action.title, symbol: action.symbol, chevron: false) {
                                Task { await run(action, device: SmartHome.tvDevice, title: action.title, timeout: SmartHome.timeout) }
                            }
                            .accessibilityIdentifier("smartHome." + action.id)
                        }
                    }
                    .disabled(running != nil || !connected)
                    Text(connected
                         ? "Der PC schaltet den Fernseher über das Heimnetz. \(SmartHome.slowNote)"
                         : "Keine Verbindung zum PC. Der Fernseher lässt sich nur über den PC schalten.")
                        .font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                        .padding(.horizontal, RelaySpace.page).padding(.top, 10).padding(.bottom, 24)
                }
            }
        }
        .navigationTitle("Smart Home")
        .navigationBarTitleDisplayMode(.inline)
        .relayPage()
        .onAppear { UsageRecorder.shared.screen("smarthome") }
    }

    /// Licht: Auswahl des Raums, darunter dessen Zeilen. So bleibt der Abschnitt kurz und der Fernseher in Reichweite.
    @ViewBuilder private func lightSection(connected: Bool) -> some View {
        let room = SmartHome.lightRoom(lightRoomID)
        SectionLabel(title: "Licht")
        Picker("Raum", selection: $lightRoomID) {
            ForEach(SmartHome.lightRooms) { r in Text(r.title).tag(r.id) }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, RelaySpace.rowOuter).padding(.bottom, 8)
        MoreGroup {
            ForEach(Array(room.actions.enumerated()), id: \.element.id) { i, action in
                if i > 0 { MoreDivider() }
                MoreRow(title: action.title, symbol: action.symbol, chevron: false) {
                    Task { await run(action, device: SmartHome.lightDevice, title: "\(room.title): \(action.title)", timeout: SmartHome.lightTimeout) }
                }
                .accessibilityIdentifier("smartHome.light." + action.id)
            }
        }
        .disabled(running != nil || !connected)
        Text(connected ? SmartHome.lightNote : "Keine Verbindung zum PC. Das Licht lässt sich nur über den PC schalten.")
            .font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
            .padding(.horizontal, RelaySpace.page).padding(.top, 10)
    }

    /// Was gerade läuft oder was die letzte Aktion gemeldet hat.
    @ViewBuilder private var status: some View {
        if let action = running {
            HStack(alignment: .top, spacing: 10) {
                ProgressView().controlSize(.small)
                VStack(alignment: .leading, spacing: 2) {
                    Text(action.running).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurface)
                    if SmartHome.tv.contains(action) {
                        Text(SmartHome.slowNote).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .relayCard()
            .padding(.horizontal, RelaySpace.rowOuter).padding(.top, 8).padding(.bottom, 4)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("smartHomeRunning")
        } else if let o = outcome {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: o.ok ? "checkmark.circle" : "exclamationmark.triangle")
                    .foregroundStyle(o.ok ? RelayColor.primary : RelayColor.error).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lastTitle).font(RelayFont.labelMedium).foregroundStyle(RelayColor.onSurfaceVariant)
                    Text(verbatim: o.text).font(RelayFont.bodyMedium)
                        .foregroundStyle(o.ok ? RelayColor.onSurface : RelayColor.error)
                        .textSelection(.enabled)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .relayCard()
            .padding(.horizontal, RelaySpace.rowOuter).padding(.top, 8).padding(.bottom, 4)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("smartHomeResult")
        }
    }

    private func run(_ action: SmartHome.Action, device: String, title: String, timeout: Double) async {
        guard running == nil else { return }
        running = action
        outcome = nil
        lastTitle = title
        UsageRecorder.shared.record("smarthome", "aktion", kind: action.id)
        defer { running = nil }
        do {
            let reply = try await model.rpc(SmartHome.rpc, SmartHome.params(action, device: device), timeout: timeout)
            outcome = SmartHome.outcome(reply, action: action)
        } catch {
            let e = error as? RelayError
            outcome = SmartHome.failure(message: e?.message ?? error.localizedDescription, remote: e?.remote ?? false, device: device)
        }
        if let o = outcome, !o.ok { UsageRecorder.shared.record("smarthome", "fehler", kind: action.id, error: o.text) }
    }
}
