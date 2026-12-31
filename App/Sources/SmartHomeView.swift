import SwiftUI
import RelayCore

/// „Smart Home“ im Tab „Mehr“: oben Licht (Räume mit Ein, Aus und Stimmungen, dazu „Alle“), dann die Heizung
/// (Wohnzimmer und Badezimmer: Ist-Temperatur, Sollwert, Plus und Minus, Sollwert direkt wählen), darunter der
/// Fernseher. Die App schaltet nicht selbst: Sie schickt dem Gateway den Namen einer fest hinterlegten Aktion (rpc
/// `smart_home`), der PC führt sie aus und meldet das Ergebnis zurück. Die Rückmeldung steht fest über der Liste,
/// damit sie auch sichtbar ist, wenn die angetippte Zeile weiter unten liegt.
struct SmartHomeView: View {
    @EnvironmentObject var model: AppModel
    @State private var running: SmartHome.Action?
    @State private var outcome: SmartHome.Outcome?
    @State private var lastTitle = ""
    @AppStorage("smartHome.lightRoom") private var lightRoomID = SmartHome.lightRooms[0].id
    /// Heizung: die Räume aus der letzten Antwort der Fritzbox, leer bis zur ersten Abfrage.
    @State private var heating: [SmartHome.HeatingRoom] = []
    @State private var heatingAsked = false
    @State private var heatingLoading = false
    @State private var heatingError: String?
    /// Text, solange ein Sollwert unterwegs ist („Wohnzimmer: 21,5 °C geht an die Fritzbox …“).
    @State private var heatingSending: String?
    /// Raum → Uhrzeit des letzten Sendens, für die Zeile „Um 19:02 an die Fritzbox gesendet …“.
    @State private var heatingSent: [String: String] = [:]
    @State private var directRoom: SmartHome.HeatingRoom?
    @State private var directValue = SmartHome.heatingDefault

    var body: some View {
        let connected = model.state == .connected
        VStack(spacing: 0) {
            status
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    lightSection(connected: connected)
                    MoreGroup {
                        NavigationLink(value: Route.kino) {
                            HStack(spacing: 12) {
                                Image(systemName: "sparkles.tv").font(.system(size: 17)).foregroundStyle(RelayColor.primary)
                                    .frame(width: 28).accessibilityHidden(true)
                                Text("Kinolicht").font(RelayFont.bodyLarge).foregroundStyle(RelayColor.onSurface)
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(RelayColor.outline).accessibilityHidden(true)
                            }
                            .padding(.horizontal, 12).frame(minHeight: RelaySpace.optionMinHeight).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("smartHome.kino")
                    }
                    .padding(.top, 10)
                    heatingSection(connected: connected)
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
                    .disabled(busy || !connected)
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
        .task(id: connected) {
            // beim Öffnen, oder sobald die Verbindung zum PC steht
            if !heatingAsked, connected { await loadHeating() }
        }
        .sheet(item: $directRoom) { room in directSheet(room) }
    }

    /// Eine Aktion läuft oder ein Sollwert ist unterwegs: Bis zur Rückmeldung nimmt die Seite nichts Neues an.
    private var busy: Bool { running != nil || heatingSending != nil }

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
        .disabled(busy || !connected)
        Text(connected ? SmartHome.lightNote : "Keine Verbindung zum PC. Das Licht lässt sich nur über den PC schalten.")
            .font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
            .padding(.horizontal, RelaySpace.page).padding(.top, 10)
    }

    // MARK: Heizung

    /// Heizung direkt nach dem Licht: je Raum Ist-Temperatur, Sollwert zwischen Minus und Plus (halbe Grad), ein Tipp
    /// auf den Sollwert öffnet die direkte Auswahl. Die Werte kommen beim Öffnen der Seite von der Fritzbox.
    @ViewBuilder private func heatingSection(connected: Bool) -> some View {
        SectionLabel(title: "Heizung")
        MoreGroup {
            if heating.isEmpty {
                HStack(alignment: .top, spacing: 10) {
                    if heatingLoading { ProgressView().controlSize(.small) }
                    Text(heatingLine(connected: connected))
                        .font(RelayFont.bodyMedium)
                        .foregroundStyle(heatingError == nil ? RelayColor.onSurfaceVariant : RelayColor.error)
                    Spacer(minLength: 0)
                }
                .padding(12)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("smartHome.heating.state")
            } else {
                ForEach(Array(heating.enumerated()), id: \.element.id) { i, room in
                    if i > 0 { MoreDivider() }
                    heatingRow(room)
                }
                if let heatingError {
                    MoreDivider()
                    Text(heatingError).font(RelayFont.bodySmall).foregroundStyle(RelayColor.error)
                        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if !heatingLoading {
                MoreDivider()
                MoreRow(title: heating.isEmpty ? "Heizung abfragen" : "Werte neu abfragen", symbol: "arrow.clockwise", chevron: false) {
                    Task { await loadHeating() }
                }
                .accessibilityIdentifier("smartHome.heating.reload")
            }
        }
        .disabled(busy || heatingLoading || !connected)
        Text(SmartHome.heatingDelayNote)
            .font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
            .padding(.horizontal, RelaySpace.page).padding(.top, 10)
    }

    private func heatingLine(connected: Bool) -> String {
        if let heatingError { return heatingError }
        if heatingLoading { return "Die Fritzbox wird abgefragt. Das erste Mal dauert bis zu 15 Sekunden." }
        return connected ? "Noch nicht abgefragt." : "Keine Verbindung zum PC. Die Heizung lässt sich nur über den PC stellen."
    }

    private func heatingRow(_ room: SmartHome.HeatingRoom) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 4) {
                Text(room.name).font(RelayFont.bodyLarge).foregroundStyle(RelayColor.onSurface)
                Spacer(minLength: 8)
                stepButton(room, plus: false)
                Button {
                    directValue = room.suggested
                    directRoom = room
                } label: {
                    Text(room.sollShort).font(RelayFont.titleSmall).foregroundStyle(RelayColor.primary)
                        .frame(minWidth: 78, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Sollwert \(room.name) \(room.sollShort)")
                .accessibilityHint("Öffnet die Auswahl des Sollwerts")
                .accessibilityIdentifier("smartHome.heating.\(room.id).soll")
                stepButton(room, plus: true)
            }
            ForEach(room.infoLines, id: \.self) { line in
                Text(line).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
            }
            if let time = heatingSent[room.id] {
                Text(SmartHome.heatingSentNote(time: time)).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
            }
        }
        .padding(.leading, 12).padding(.trailing, 4).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Plus oder Minus: ein halbes Grad vom gemeinsamen Sollwert des Raums. Ohne gemeinsamen Sollwert (aus, ungleich)
    /// oder am Ende des Bereichs ist der Knopf grau; dann hilft die direkte Auswahl.
    private func stepButton(_ room: SmartHome.HeatingRoom, plus: Bool) -> some View {
        let target = room.stepped(plus ? SmartHome.heatingStep : -SmartHome.heatingStep)
        return Button {
            if let target { Task { await setHeating(room, target) } }
        } label: {
            Image(systemName: plus ? "plus" : "minus").font(.system(size: 17, weight: .semibold))
                .foregroundStyle(target == nil ? RelayColor.outline : RelayColor.primary)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(target == nil)
        .accessibilityLabel(plus ? "\(room.name) ein halbes Grad wärmer" : "\(room.name) ein halbes Grad kälter")
        .accessibilityIdentifier("smartHome.heating.\(room.id)." + (plus ? "plus" : "minus"))
    }

    /// Sollwert direkt wählen: ein Rad von 8 bis 28 Grad in halben Schritten, „Senden“ oben rechts.
    private func directSheet(_ room: SmartHome.HeatingRoom) -> some View {
        NavigationStack {
            VStack(spacing: 8) {
                Picker("Sollwert", selection: $directValue) {
                    ForEach(SmartHome.heatingValues, id: \.self) { value in
                        Text(SmartHome.temp(value)).tag(value)
                    }
                }
                .pickerStyle(.wheel)
                Text(SmartHome.heatingDelayNote)
                    .font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                    .padding(.horizontal, RelaySpace.page)
                Spacer(minLength: 0)
            }
            .navigationTitle("Sollwert \(room.name)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { directRoom = nil }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Senden") {
                        let value = directValue
                        directRoom = nil
                        Task { await setHeating(room, value) }
                    }
                    .accessibilityIdentifier("smartHome.heating.send")
                }
            }
        }
        .presentationDetents([.medium])
    }

    private func loadHeating() async {
        guard !heatingLoading else { return }
        heatingAsked = true
        heatingLoading = true
        heatingError = nil
        defer { heatingLoading = false }
        do {
            let reply = try await model.rpc(SmartHome.rpc, SmartHome.heatingStatusParams, timeout: SmartHome.heatingTimeout)
            if let problem = SmartHome.heatingStatusError(reply) {
                heatingError = problem
            } else {
                heating = SmartHome.heatingRooms(reply)
            }
        } catch {
            let e = error as? RelayError
            heatingError = SmartHome.failure(message: e?.message ?? error.localizedDescription, remote: e?.remote ?? false,
                                             device: SmartHome.heatingDevice).text
        }
        if let heatingError { UsageRecorder.shared.record("smarthome", "fehler", kind: "heating.status", error: heatingError) }
    }

    /// Schickt den Sollwert an den PC. Die Rückmeldung sagt „an die Fritzbox gesendet“, nicht „eingestellt“: Der
    /// Regler holt den Wert erst beim nächsten Funkkontakt ab.
    private func setHeating(_ room: SmartHome.HeatingRoom, _ temp: Double) async {
        guard !busy else { return }
        heatingSending = "\(room.name): \(SmartHome.temp(temp)) geht an die Fritzbox …"
        outcome = nil
        lastTitle = "Heizung \(room.name)"
        UsageRecorder.shared.record("smarthome", "aktion", kind: "heating." + room.id)
        defer { heatingSending = nil }
        do {
            let reply = try await model.rpc(SmartHome.rpc, SmartHome.heatingSetParams(room: room.id, temp: temp), timeout: SmartHome.heatingTimeout)
            let result = SmartHome.heatingOutcome(reply)
            outcome = result
            let fresh = SmartHome.heatingRooms(reply)
            if !fresh.isEmpty { heating = fresh }
            if result.ok {
                heatingSent[room.id] = Date().formatted(date: .omitted, time: .shortened)
                heatingError = nil
            }
        } catch {
            let e = error as? RelayError
            outcome = SmartHome.failure(message: e?.message ?? error.localizedDescription, remote: e?.remote ?? false,
                                        device: SmartHome.heatingDevice)
        }
        if let o = outcome, !o.ok { UsageRecorder.shared.record("smarthome", "fehler", kind: "heating." + room.id, error: o.text) }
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
        } else if let sending = heatingSending {
            HStack(alignment: .top, spacing: 10) {
                ProgressView().controlSize(.small)
                Text(sending).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurface)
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
