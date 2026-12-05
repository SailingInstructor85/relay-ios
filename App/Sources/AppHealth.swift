import SwiftUI
import UserNotifications
import RelayCore

/// Signatur und Update (2026-11-26): wann die eigene Signatur abläuft und ob in der SideStore-Quelle eine neuere
/// Version liegt. Das Ablaufdatum steht in `embedded.mobileprovision` im App-Bundle (RelayCore `Provisioning`).
/// SideStore erneuert nur die Profile auf dem Gerät, nicht das Bundle (RelayCore `SigningExpiry`). Das Bundle-Datum
/// ist daher nur der Stand der letzten Installation; mit „In SideStore erneuert“ bestätigt Martin eine Erneuerung,
/// dann gilt Bestätigung plus sieben Tage, solange das später liegt.
/// Fehlt die Datei (Simulator, CI), bleibt alles leer und die App zeigt nichts.
/// Ab drei Tagen Rest steht ein Hinweis oben in der App, dazu lokale Mitteilungen 72, 48 und 24 Stunden vor Ablauf
/// (bei jedem Start und jedem Öffnen neu geplant). Liegt eine neuere Version in der Quelle, fragt beim Öffnen einmal je
/// Version ein Pop-up „Neue Version x.y.z, jetzt aktualisieren?“ (RelayCore `UpdatePrompt`, gezeigt in `RootView`). Das Datum geht einmal je Start ins Nutzungsprotokoll, damit der PC
/// warnen kann. Die Quelle wird höchstens alle sechs Stunden geladen. Ohne Netz oder bei einem Fehler bleibt die App still.
@MainActor
final class AppHealth: ObservableObject {
    static let shared = AppHealth()
    private static let lastCheckKey = "updateLastCheck"
    private static let latestKey = "updateLatest"
    private static let confirmedKey = "signConfirmedUntil"
    private static let promptVersionKey = "updatePromptVersion"
    private static let promptAtKey = "updatePromptAt"

    /// Ablauf laut Bundle (letzte Installation), nil ohne Profil.
    @Published private(set) var installExpiry: Date?
    /// Ablauf laut Bestätigung „In SideStore erneuert“.
    @Published private(set) var confirmedExpiry: Date?

    /// Wirksames Ablaufdatum mit Herkunft.
    var effective: (date: Date, source: SigningSource)? { SigningExpiry.effective(install: installExpiry, confirmed: confirmedExpiry) }
    var expiry: Date? { effective?.date }
    /// Neuere Version aus der Quelle, nil wenn die App aktuell ist oder noch nichts bekannt ist.
    @Published private(set) var update: String?
    /// Version, für die das Pop-up „Neue Version …“ ansteht (RelayCore `UpdatePrompt`), sonst nil.
    @Published private(set) var prompt: String?
    /// Meldung, wenn sich SideStore nicht öffnen ließ.
    @Published var storeNote: String?

    private var started = false
    private var checking = false

    private init() {}

    static var ownVersion: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0" }

    func status(now: Date = Date()) -> SigningStatus? { effective.map { SigningStatus(expiry: $0.date, now: now, source: $0.source) } }

    /// Martin bestätigt, dass SideStore Relay eben erneuert hat.
    func confirmRenewed() {
        let until = SigningExpiry.confirmedExpiry(at: Date())
        confirmedExpiry = until
        UserDefaults.standard.set(until.timeIntervalSince1970, forKey: Self.confirmedKey)
        UsageRecorder.shared.record("app", "signatur bestätigt", detail: status()?.usageDetail)
        scheduleReminders()
    }

    /// Etwas zu zeigen: Ablaufdatum bekannt oder Update da.
    var hasInfo: Bool { expiry != nil || update != nil }

    /// Beim Start der App.
    func start() {
        guard !started else { return }
        started = true
        installExpiry = Self.readExpiry()
        if !UITestMode.active, let t = UserDefaults.standard.object(forKey: Self.confirmedKey) as? Double {
            confirmedExpiry = Date(timeIntervalSince1970: t)
        }
        if let st = status() {
            UsageRecorder.shared.record("app", "signatur", detail: st.usageDetail)
        } else if !UITestMode.active {
            UsageRecorder.shared.record("app", "signatur", detail: "kein Ablaufdatum: embedded.mobileprovision fehlt oder ist nicht lesbar")
        }
        if UITestMode.active {
            update = AppUpdate.available(latest: UITestMode.updateVersion, own: Self.ownVersion)
        } else {
            update = AppUpdate.available(latest: UserDefaults.standard.string(forKey: Self.latestKey), own: Self.ownVersion)
        }
        refresh()
    }

    /// Bei jedem Öffnen der App: Mitteilungen neu planen, Quelle prüfen, wenn es wieder Zeit ist.
    func refresh() {
        guard started else { return }
        scheduleReminders()
        clearGuide()
        offerPrompt()
        Task { await checkUpdate() }
    }

    // MARK: Pop-up zum Update

    /// Stellt das Pop-up an, wenn für die bekannte neuere Version noch keine Antwort aus den letzten 24 Stunden vorliegt.
    private func offerPrompt() {
        let d = UserDefaults.standard
        let due = UpdatePrompt.due(version: update, answeredVersion: d.string(forKey: Self.promptVersionKey),
                                   answeredAt: d.object(forKey: Self.promptAtKey) as? Double, now: Date().timeIntervalSince1970)
        let next = due ? update : nil
        if next != prompt { prompt = next }
    }

    /// Antwort auf das Pop-up. Beide Antworten merken sich Version und Zeitpunkt, „Aktualisieren“ schaltet dazu LocalDevVPN ein und öffnet SideStore (`openUpdate`).
    func answerPrompt(update go: Bool) {
        guard let v = prompt ?? update else { return }
        let d = UserDefaults.standard
        d.set(v, forKey: Self.promptVersionKey)
        d.set(Date().timeIntervalSince1970, forKey: Self.promptAtKey)
        prompt = nil
        UsageRecorder.shared.record("app", go ? "update-popup aktualisieren" : "update-popup später", detail: v)
        // Das Blatt „Rückfrage jetzt“ hat auf das Pop-up gewartet. Führt der Weg nach SideStore, kommt es beim Zurückkehren.
        if go { openUpdate() } else { AppModel.shared.offerQuestionPrompt() }
    }

    private static func readExpiry() -> Date? {
        if UITestMode.active {
            // künstliches Ablaufdatum für die UI-Tests (RELAY_UI_SIGN_DAYS), sonst wie ohne Profil
            return UITestMode.signDays.map { Date().addingTimeInterval($0 * 86400) }
        }
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else { return nil }
        return Provisioning.expiration(in: data)
    }

    // MARK: Mitteilungen

    private func scheduleReminders() {
        guard !UITestMode.active else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: SigningReminders.ids)
        guard let eff = effective else { return }
        let now = Date()
        for item in SigningReminders.plan(expiry: eff.date, now: now, source: eff.source) {
            let c = UNMutableNotificationContent()
            c.title = SigningReminders.title
            c.body = item.body
            c.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, item.fire.timeIntervalSince(now)), repeats: false)
            center.add(UNNotificationRequest(identifier: item.id, content: c, trigger: trigger))
        }
    }

    // MARK: Update

    private func checkUpdate() async {
        guard !UITestMode.active, !checking else { return }
        let d = UserDefaults.standard
        let now = Date().timeIntervalSince1970
        guard AppUpdate.due(last: d.object(forKey: Self.lastCheckKey) as? Double, now: now) else { return }
        guard let url = URL(string: AppUpdate.sourceURL) else { return }
        checking = true
        defer { checking = false }
        let req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        // Kein Netz, Fehler oder unlesbare Antwort: still bleiben, beim nächsten Öffnen wieder versuchen.
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let source = JSON.parse(data),
              let latest = AppUpdate.latestVersion(in: source) else { return }
        d.set(now, forKey: Self.lastCheckKey)
        d.set(latest, forKey: Self.latestKey)
        let found = AppUpdate.available(latest: latest, own: Self.ownVersion)
        if found != update {
            update = found
            if let found { UsageRecorder.shared.record("app", "update verfügbar", detail: found) }
        }
        offerPrompt()
    }

    /// Weg zum Update (RelayCore `UpdateRoute`): LocalDevVPN einschalten und von dort nach SideStore springen. Geht der
    /// Link nicht auf, SideStore direkt öffnen und sagen, dass das VPN von Hand an muss.
    func openUpdate() {
        storeNote = nil
        openUpdateStep(0)
    }

    private func openUpdateStep(_ index: Int) {
        let steps = UpdateRoute.steps
        guard index < steps.count else { return }
        let step = steps[index]
        guard let url = URL(string: step.url) else { updateStepDone(index, opened: false); return }
        UIApplication.shared.open(url, options: [:]) { ok in
            Task { @MainActor in AppHealth.shared.updateStepDone(index, opened: ok) }
        }
    }

    private func updateStepDone(_ index: Int, opened: Bool) {
        let steps = UpdateRoute.steps
        if let note = UpdateRoute.note(opened: opened, index: index) { storeNote = note }
        if opened {
            UsageRecorder.shared.record("app", "update-weg", detail: steps[index].name)
            scheduleGuide()
        } else if index + 1 < steps.count {
            openUpdateStep(index + 1)
        } else {
            UsageRecorder.shared.record("app", "update-weg", detail: "nichts geöffnet")
        }
    }

    /// Die Schritte in SideStore als Mitteilung (RelayCore `UpdateGuide`): Das Pop-up ist weg, sobald SideStore vorn ist.
    private func scheduleGuide() {
        guard !UITestMode.active else { return }
        let c = UNMutableNotificationContent()
        c.title = UpdateGuide.title(update)
        c.body = UpdateGuide.body
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: UpdateGuide.delay, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UpdateGuide.id, content: c, trigger: trigger))
    }

    /// Zurück in Relay: Die Anleitung für SideStore hat hier nichts mehr zu suchen.
    private func clearGuide() {
        guard !UITestMode.active else { return }
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [UpdateGuide.id])
        center.removeDeliveredNotifications(withIdentifiers: [UpdateGuide.id])
    }

    func openStore() {
        UsageRecorder.shared.record("app", "sidestore öffnen")
        guard let url = URL(string: AppUpdate.storeURL) else { return }
        storeNote = nil
        UIApplication.shared.open(url, options: [:]) { ok in
            guard !ok else { return }
            Task { @MainActor in AppHealth.shared.storeNote = AppUpdate.storeFailed }
        }
    }
}

/// Hinweis oben in der App, sobald die Signatur in höchstens drei Tagen abläuft.
struct SigningBanner: View {
    @ObservedObject private var health = AppHealth.shared

    var body: some View {
        // Ohne Ablaufdatum (Simulator, CI) entsteht kein Element.
        if health.expiry != nil {
            // Die Restzeit zählt weiter, auch wenn sonst nichts neu gezeichnet wird.
            TimelineView(.periodic(from: .now, by: 300)) { ctx in
                if let st = health.status(now: ctx.date), st.warn { banner(st) }
            }
        }
    }

    private func banner(_ st: SigningStatus) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).accessibilityHidden(true)
                Text(st.bannerTitle() + " " + SigningStatus.wifiHint).font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("signBanner")
                Spacer(minLength: 0)
            }
            HStack {
                Button(AppUpdate.storeLabel) { health.openStore() }.font(.footnote.weight(.semibold))
                    .accessibilityIdentifier("signBannerStore")
                Button(SigningExpiry.confirmLabel) { health.confirmRenewed() }.font(.footnote.weight(.semibold))
                    .accessibilityIdentifier("signBannerConfirmed")
                if let note = health.storeNote { Text(note).font(.caption).foregroundStyle(.secondary) }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
        .padding(.horizontal, 12).padding(.vertical, 4)
    }
}

/// Zeile im Abschnitt „Status“ der Einstellungen, wenn eine neuere Version in der Quelle liegt. Ein Tipp geht denselben
/// Weg wie „Aktualisieren“ im Pop-up (LocalDevVPN ein, dann SideStore).
struct UpdateStatusRow: View {
    @ObservedObject private var health = AppHealth.shared

    var body: some View {
        if let v = health.update {
            Button { health.openUpdate() } label: {
                HStack {
                    Text(AppUpdate.title(v)).foregroundStyle(.primary)
                    Spacer()
                    Text(UpdatePrompt.updateLabel).foregroundStyle(.secondary)
                }
            }
            .accessibilityIdentifier("statusUpdate")
        }
    }
}

/// Abschnitt in den Einstellungen, direkt unter „Status“. Erscheint nur, wenn es etwas zu zeigen gibt.
struct AppHealthSection: View {
    @ObservedObject private var health = AppHealth.shared

    var body: some View {
        if health.hasInfo {
            Section {
                if let st = health.status() {
                    Text(st.line()).accessibilityIdentifier("signLine")
                }
                if let v = health.update {
                    Text(AppUpdate.title(v)).accessibilityIdentifier("updateLine")
                }
                if let st = health.status() {
                    Text(st.sourceNote).font(.caption).foregroundStyle(.secondary)
                    Button(SigningExpiry.confirmLabel) { health.confirmRenewed() }.accessibilityIdentifier("settingsSignConfirmed")
                    Text(SigningExpiry.confirmHint).font(.caption).foregroundStyle(.secondary)
                }
                Button { health.openStore() } label: { Label(AppUpdate.storeLabel, systemImage: "arrow.up.forward.app") }
                    .accessibilityIdentifier("settingsStore")
                if let note = health.storeNote { Text(note).font(.caption).foregroundStyle(.secondary) }
            } header: {
                Text("App und Signatur")
            } footer: {
                Text("Mit kostenloser Apple-ID gilt die Signatur sieben Tage, danach startet Relay nicht mehr. Erneuern und Aktualisieren gehen in SideStore nur, wenn das iPhone in einem WLAN ist (irgendeines, nicht nur das Heimnetz) und LocalDevVPN läuft. Über Mobilfunk geht es nicht. Relay erinnert dich 72, 48 und 24 Stunden vor Ablauf. Eine Erneuerung in SideStore sieht Relay nicht von selbst, deshalb gibt es den Knopf „In SideStore erneuert“.")
            }
        }
    }
}

/// Karte oben im Tab „Mehr“, wenn in der SideStore-Quelle eine neuere Version liegt.
struct UpdateCard: View {
    @ObservedObject private var health = AppHealth.shared

    var body: some View {
        if let v = health.update {
            VStack(alignment: .leading, spacing: 4) {
                MoreGroup {
                    MoreRow(title: AppUpdate.title(v), symbol: "arrow.down.circle", detail: UpdatePrompt.updateLabel) { health.openUpdate() }
                        .accessibilityIdentifier("updateRow")
                }
                Text(health.storeNote ?? AppUpdate.hint).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                    .padding(.horizontal, RelaySpace.rowOuter + 12)
                    .accessibilityIdentifier("updateHint")
            }
            .padding(.top, 8)
        }
    }
}
