import SwiftUI
import UIKit
import UserNotifications
import RelayCore

/// Messages on their way to the Desktop. A message is on disk at once (written whole and replaced, so a crash leaves the
/// old or the new list); one worker sends them in order as soon as the link is up. Only a refusal by the gateway ends
/// the attempts (the row then offers "Wiederholen" and "Bearbeiten"). The `client_id` makes a second send harmless when
/// the answer got lost. Messages to Jarvis are confirmed by the gateway and repeated until they are (`JarvisDelivery`).
/// Text only: a card's answer belongs to what the screen shows now and goes out at once or not at all.
@MainActor
final class Outbox: ObservableObject {
    static let shared = Outbox()

    @Published private(set) var items: [OutItem] = []
    /// Nachrichten an Jarvis, die gerade unterwegs sind: „Chief arbeitet daran“, sobald das Gateway das meldet (je Kennung).
    @Published private(set) var jarvisTaken: [String: String] = [:]
    /// Nachrichten an Jarvis, die der offene Jarvis-Chat gerade selbst sendet (mit gestreamter Antwort in seiner
    /// Zeile). Sie liegen trotzdem von Anfang an hier auf Platte: Wird die App dabei beendet, geht die Nachricht beim
    /// nächsten Start unter derselben Kennung noch einmal hinaus. Als wartende Zeile zeigt der Chat sie nicht.
    @Published private(set) var direct: Set<String> = []
    /// Wann zuletzt eine wartende Frage an Jarvis hinausging (`JarvisOutbox.startGap`).
    private var jarvisStarted: Double = 0
    /// Wann jede Nachricht an Jarvis zuletzt hinausging (je Kennung): Der nächste Versuch ohne Bestätigung folgt
    /// nach `JarvisDelivery.retryEvery`.
    private var jarvisTried: [String: Double] = [:]
    private var started = false

    private static var url: URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("outbox.json")
    }

    /// Started once at launch: what a killed app left on disk goes out now.
    func start() {
        guard !started else { return }
        started = true
        if let u = Self.url, let d = try? Data(contentsOf: u) { items = OutboxLogic.restored(OutboxLogic.decode(d)) + items }
        // eine Erinnerung aus dem letzten Lauf der App: Im Vordergrund ist sie überholt (der Sender läuft gleich). Hat
        // iOS die App im Hintergrund gestartet, bleibt sie passend zu dem, was noch unbestätigt ist.
        if UIApplication.shared.applicationState == .background { syncReminder() }
        else { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [JarvisDelivery.reminderId]) }
        Task { await worker() }
    }

    func items(for key: String) -> [OutItem] { items.filter { $0.key == key } }

    /// Queues a message and returns at once.
    @discardableResult
    func add(id: String = UUID().uuidString, key: String, text: String, force: Bool = false, files: [String] = [],
             voice: Bool = false, shown: String? = nil, upload: Bool = false) -> OutItem {
        if let old = items.first(where: { $0.id == id }) { return old }
        let i = OutItem(id: id, key: key, text: text, at: Date().timeIntervalSince1970, force: force, files: files,
                        voice: voice, shown: shown, upload: upload)
        update { $0 + [i] }
        return i
    }

    // MARK: Jarvis, direkt aus dem offenen Chat

    /// Der Jarvis-Chat sendet diese Frage selbst (Antwort gestreamt in seine Zeile). Sie liegt ab jetzt auf Platte,
    /// als unterwegs: Überlebt die App den Versuch nicht, wartet die Nachricht beim nächsten Start wieder.
    func beginDirect(id: String, text: String, voice: Bool, shown: String?, upload: Bool) {
        guard !items.contains(where: { $0.id == id }) else { return }
        let i = OutItem(id: id, key: JarvisOutbox.key, text: text, at: Date().timeIntervalSince1970, state: .sending,
                        tries: 1, voice: voice, shown: shown, upload: upload)
        direct.insert(id)
        jarvisTried[id] = Date().timeIntervalSince1970
        update { $0 + [i] }
    }

    /// Die Antwort steht im Verlauf (oder das Gateway hat abgelehnt und der Chat zeigt den Fehler): Die Nachricht geht.
    func endDirect(_ id: String) {
        direct.remove(id)
        jarvisTaken[id] = nil
        jarvisTried[id] = nil
        update { $0.filter { $0.id != id } }
    }

    /// Der direkte Versuch ist gescheitert (`JarvisOutbox.outcome`): Die Nachricht wartet ab jetzt als Zeile des
    /// Postausgangs, unter derselben Kennung und mit ihrer Bestätigung. `.again`: Der Sender schickt sie von selbst
    /// wieder. `.unclear` (nur ohne `ask_once`): Sie bleibt mit „Erneut senden“ stehen.
    func failDirect(_ id: String, _ o: JarvisOutbox.Outcome, why: String) {
        direct.remove(id)
        jarvisTaken[id] = nil
        set(id) { JarvisOutbox.failed($0, o, message: why) }
    }

    /// Eine Statuszeile des Gateways zu dieser Nachricht: „am Rechner angekommen“ oder „in Arbeit“. Die Bestätigung
    /// wird mit der Nachricht gespeichert; ab jetzt geht es bei jedem weiteren Versuch nur noch um die Antwort.
    func confirm(_ id: String, _ o: JSON) {
        guard let ack = JarvisDelivery.ack(o), let item = items.first(where: { $0.id == id }) else { return }
        if ack == .taken, let label = JarvisDelivery.label(o) { jarvisTaken[id] = label }
        let merged = JarvisDelivery.merged(item.ack, ack)
        guard merged != item.ack else { return }
        if item.ack == nil { UsageRecorder.shared.record("jarvis", "am rechner bestätigt", kind: item.voice ? "diktat" : "text", length: item.text.count) }
        set(id) { var c = $0; c.ack = merged; return c }
    }

    /// Wartet eine Nachricht an Jarvis auf die nächste Verbindung? Dann verbindet die App im 10-Sekunden-Takt neu.
    var jarvisWaiting: Bool { JarvisDelivery.waiting(items) }
    /// Ist eine Nachricht an Jarvis noch nicht am Rechner bestätigt?
    var hasUnconfirmedJarvis: Bool { !JarvisDelivery.unconfirmed(items).isEmpty }

    /// A message the gateway refused because the session works: kept and shown as failed, with "Trotzdem senden".
    func addRefused(id: String, key: String, text: String, error: String) {
        let i = OutItem(id: id, key: key, text: text, at: Date().timeIntervalSince1970, state: .failed, error: error)
        update { list in list.filter { $0.id != id } + [i] }
    }

    /// A failed one goes again under a new `client_id` (the gateway answers a known id with its first, refusing answer).
    func retry(_ id: String, force: Bool? = nil) {
        update { $0.map { $0.id == id ? OutboxLogic.retried($0, force: force, newId: UUID().uuidString) : $0 } }
    }

    /// `keepFiles`: "Bearbeiten" takes the attachments back into the field, so they stay on disk.
    func remove(_ id: String, keepFiles: Bool = false) {
        if !keepFiles, let i = items.first(where: { $0.id == id }) { removeFiles(i) }
        update { $0.filter { $0.id != id } }
    }

    /// The transcript shows these texts now (or they are old): delivered rows go.
    func sweep(seen texts: [String]) {
        let now = Date().timeIntervalSince1970
        let kept = OutboxLogic.sweep(items, seen: texts, now: now)
        if kept.count != items.count { update { _ in kept } }
    }

    private func update(_ f: ([OutItem]) -> [OutItem]) {
        items = f(items)
        if let u = Self.url { try? OutboxLogic.encode(items).write(to: u, options: .atomic) }
        if !AppModel.shared.isForeground { syncReminder() }
    }

    // MARK: Hintergrund und geschlossene App

    private var holdTask: UIBackgroundTaskIdentifier = .invalid
    private var holdWatch: Task<Void, Never>?
    /// Für wie viele unbestätigte Nachrichten die Erinnerung gerade geplant ist (0 = keine geplant).
    private var reminded = 0

    /// Die App geht in den Hintergrund oder kommt zurück. Im Hintergrund, solange eine Nachricht an Jarvis noch nicht
    /// am Rechner bestätigt ist: iOS um seine Nachlaufzeit bitten (rund 30 Sekunden), damit der Sender weiter
    /// versuchen kann, und eine Erinnerung planen. Sie meldet sich nur, wenn iOS die App anhält oder sie geschlossen
    /// wird, bevor alles bestätigt ist. Eine angehaltene oder geschlossene App kann nicht senden: Dann führt die
    /// Erinnerung zurück in die App, und dort geht die Nachricht von selbst hinaus.
    func foregroundChanged(_ fg: Bool) {
        if fg {
            endHold()
            reminded = 0
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [JarvisDelivery.reminderId])
            Notifier.remove([JarvisDelivery.reminderId])
        } else {
            syncReminder()
            beginHold()
        }
    }

    /// Plant die Erinnerung, plant sie um oder nimmt sie zurück, passend zu dem, was noch unbestätigt ist.
    private func syncReminder() {
        guard !UITestMode.active else { return }  // im UI-Test keine Mitteilung, die später über die Oberfläche fällt
        let open = JarvisDelivery.unconfirmed(items)
        guard open.count != reminded else { return }
        reminded = open.count
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [JarvisDelivery.reminderId])
        if open.isEmpty { Notifier.remove([JarvisDelivery.reminderId]) }  // inzwischen bestätigt: Eine schon gezeigte Erinnerung geht
        guard NotifyDefaults.enabled, let r = JarvisDelivery.reminder(open) else { return }
        let c = UNMutableNotificationContent()
        c.title = r.title
        c.body = r.body
        c.sound = .default
        c.threadIdentifier = "jarvis"
        c.userInfo = ["jarvisSay": "1"]  // ein Tipp öffnet den Jarvis-Chat
        center.add(UNNotificationRequest(identifier: JarvisDelivery.reminderId, content: c,
                                         trigger: UNTimeIntervalNotificationTrigger(timeInterval: JarvisDelivery.remindAfter, repeats: false)))
    }

    private func beginHold() {
        guard holdTask == .invalid, !JarvisDelivery.unconfirmed(items).isEmpty else { return }
        holdTask = UIApplication.shared.beginBackgroundTask(withName: "relay-jarvis-senden") {
            MainActor.assumeIsolated { Outbox.shared.endHold() }  // iOS ruft das auf dem Hauptthread
        }
        guard holdTask != .invalid else { return }
        UsageRecorder.shared.record("jarvis", "hintergrund: sende weiter", length: JarvisDelivery.unconfirmed(items).count)
        holdWatch = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled else { return }
                if AppModel.shared.isForeground || JarvisDelivery.unconfirmed(self.items).isEmpty { self.endHold(); return }
            }
        }
    }

    private func endHold() {
        holdWatch?.cancel(); holdWatch = nil
        guard holdTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(holdTask)
        holdTask = .invalid
    }

    /// Hintergrundabruf: Wartet, bis keine Nachricht an Jarvis mehr unbestätigt ist, höchstens `max` Sekunden. Der
    /// Sender läuft daneben und schickt sie über die kurze Verbindung des Abrufs.
    func settleJarvis(max: Double) async {
        let until = Date().addingTimeInterval(max)
        while Date() < until, !Task.isCancelled, !JarvisDelivery.unconfirmed(items).isEmpty {
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
    }

    private func set(_ id: String, _ f: (OutItem) -> OutItem) {
        update { $0.map { $0.id == id ? f($0) : $0 } }
    }

    private func worker() async {
        var waits = 0
        let model = AppModel.shared
        while !Task.isCancelled {
            autoResend()
            // Fragen an Jarvis gehen im Hintergrund nur mit `ask_once` hinaus und nie zwei auf einmal (`JarvisOutbox.next`)
            guard let item = JarvisOutbox.next(items, foreground: model.isForeground, once: model.askOnce,
                                               now: Date().timeIntervalSince1970, lastStart: jarvisStarted, lastTry: jarvisTried)
            else { waits = 0; try? await Task.sleep(nanoseconds: 700_000_000); continue }
            if model.state != .connected || model.isForeground == false {
                if model.isForeground {
                    try? await Task.sleep(nanoseconds: 500_000_000) // the main loop reconnects by itself
                    continue
                }
                // in the background: a short link of its own, with extra time from iOS
                var ok = false
                await BackgroundRefresh.withBackgroundTime { ok = await model.connectOnce(timeout: 20) }
                if !ok {
                    let until = Date().addingTimeInterval(OutboxLogic.wait(waits))
                    waits += 1
                    while Date() < until && !model.isForeground && !Task.isCancelled { try? await Task.sleep(nanoseconds: 1_000_000_000) }
                    continue
                }
            }
            waits = 0
            if JarvisOutbox.isJarvis(item.key) {
                // eine Antwort von Jarvis kann Minuten dauern: Sie läuft neben dem Sender, der Rest der Outbox wartet nicht
                startJarvis(item)
                continue
            }
            set(item.id) { var c = $0; c.state = .sending; c.tries += 1; c.error = nil; return c }
            do {
                // the vault chat delivers every waiting message at once when it starts its agent
                for id in try await deliver(item) {
                    set(id) { var c = $0; c.state = .delivered; c.doneAt = Date().timeIntervalSince1970; c.error = nil; return c }
                }
            } catch {
                if OutboxLogic.retries(error) {
                    set(item.id) { var c = $0; c.state = .queued; c.error = error.localizedDescription; return c }
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                } else {
                    let why = error.localizedDescription
                    set(item.id) { var c = $0; c.state = .failed; c.error = why; return c }
                    // wartet sie nur auf die Sitzung (arbeitet, ohne tmux), geht sie später von selbst: keine Fehlermitteilung
                    let waitsOn = items.first { $0.id == item.id }.map { OutboxLogic.waitsForSession($0, now: Date().timeIntervalSince1970) } ?? false
                    if !waitsOn { notifyFailed(item, why: why) }
                }
            }
            if !model.isForeground && nothingLeftInBackground { model.releaseBackground() }
        }
    }

    /// Im Hintergrund ist nichts mehr zu senden: Nichts ist unterwegs, und was noch wartet, geht erst im Vordergrund
    /// (Fragen an Jarvis ohne `ask_once`). Dann kann die kurze Verbindung wieder zu.
    private var nothingLeftInBackground: Bool {
        let once = AppModel.shared.askOnce
        return !items.contains { $0.state == .sending || ($0.state == .queued && (!JarvisOutbox.isJarvis($0.key) || once)) }
    }

    /// Wann je Sitzung zuletzt von selbst nachgesendet wurde (Abstand `OutboxLogic.autoResendGap`).
    private var autoTried: [String: Date] = [:]

    /// Abgelehnt, weil die Sitzung arbeitete oder am PC ohne tmux lief: die Nachricht geht von selbst noch einmal, sobald
    /// die Sitzung frei ist und in tmux läuft (`OutboxLogic.resendable`), eine je Durchgang und Sitzung. Lehnt das
    /// Gateway wieder ab, wartet sie weiter.
    private func autoResend() {
        let model = AppModel.shared
        guard model.state == .connected else { return }
        let now = Date()
        for i in items where OutboxLogic.resendable(i, session: model.session(for: i.key), now: now.timeIntervalSince1970) {
            if let last = autoTried[i.key], now.timeIntervalSince(last) < OutboxLogic.autoResendGap { continue }
            autoTried[i.key] = now
            UsageRecorder.shared.record("chat", "postausgang von selbst gesendet", session: i.key, kind: "text", length: i.text.count)
            retry(i.id)
        }
    }

    /// Sends one item; returns the ids now delivered (more than one when the vault chat starts its agent).
    private func deliver(_ item: OutItem) async throws -> [String] {
        if VaultChat.isVault(item.key) { return try await deliverVault(item) }
        let model = AppModel.shared
        if let s = model.session(for: item.key) {
            try await model.send(s, text: item.text, force: item.force, clientId: item.id)
        } else {
            _ = try await model.rpc("send", .obj(["key": .string(item.key), "text": .string(item.text), "enter": true,
                                                  "force": .bool(item.force), "client_id": .string(item.id)]), timeout: 60)
        }
        return [item.id]
    }

    // MARK: Jarvis

    /// Eine wartende Frage an Jarvis geht hinaus. War ein früherer Versuch schon unterwegs und sein Ausgang ist
    /// unbekannt (die App wurde dabei beendet), bleibt sie ohne `ask_once` stehen und der Nutzer entscheidet.
    private func startJarvis(_ item: OutItem) {
        if JarvisOutbox.unclear(item, once: AppModel.shared.askOnce) {
            set(item.id) { JarvisOutbox.failed($0, .unclear, message: "") }
            UsageRecorder.shared.record("jarvis", "postausgang offen", kind: "text", length: item.text.count)
            return
        }
        jarvisStarted = Date().timeIntervalSince1970
        jarvisTried[item.id] = jarvisStarted
        set(item.id) { var c = $0; c.state = .sending; c.tries += 1; c.error = nil; return c }
        UsageRecorder.shared.record("jarvis", "postausgang gesendet", kind: item.voice ? "diktat" : "text", length: item.text.count)
        Task { await self.deliverJarvis(item.id) }
    }

    /// Lädt die Anhänge hoch, fragt Jarvis (`ask` mit der Kennung als `client_id`) und legt die Antwort in den
    /// gespeicherten Verlauf. Der offene Jarvis-Chat übernimmt sie von dort (`JarvisInbox`).
    private func deliverJarvis(_ id: String) async {
        let model = AppModel.shared
        guard var item = items.first(where: { $0.id == id }) else { return }
        do {
            if !item.files.isEmpty {
                var paths: [String] = []
                for f in item.files {
                    guard let d = Self.filesDir, let data = try? Data(contentsOf: d.appendingPathComponent(f)) else { continue }
                    let (name, prepared) = await Task.detached(priority: .userInitiated) { AttachPrep.prepared(name: VaultChat.displayName(f), data: data) }.value
                    paths.append(try await model.upload(name: name, data: prepared))
                }
                if paths.isEmpty && item.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    throw RelayError(JarvisOutbox.lostFiles, remote: true)
                }
                // ab hier liegen die Dateien am PC: Ein weiterer Versuch lädt nichts doppelt hoch
                let old = item
                let ready = JarvisOutbox.uploaded(item, paths: paths, vault: model.vaultDir)
                set(id) { cur in var c = ready; c.state = cur.state; c.tries = cur.tries; c.error = cur.error; return c }
                removeFiles(old)
                item = ready
            }
        } catch {
            // beim Hochladen gescheitert: Jarvis hat noch nichts bekommen, die Nachricht wartet weiter
            let remote = (error as? RelayError)?.remote ?? false
            let o: JarvisOutbox.Outcome = remote ? .refused(error.localizedDescription) : .again(sent: false)
            jarvisFailed(id, o, why: error.localizedDescription)
            return
        }
        do {
            // jede Statuszeile ist eine Bestätigung: „am Rechner angekommen“, danach „Chief arbeitet daran“. Bleibt die
            // erste 10 s aus, verbindet `askJarvis` neu und dieser Versuch endet; der nächste trägt dieselbe Kennung.
            let r = try await model.askJarvis(JarvisOutbox.params(item), onStatus: { o in
                Task { @MainActor in Outbox.shared.confirm(id, o) }
            })
            jarvisTaken[id] = nil
            jarvisTried[id] = nil
            // inzwischen gelöscht (gibt es für eine laufende Nachricht nicht) oder schon beantwortet: nichts doppelt
            guard items.contains(where: { $0.id == id }) else { return }
            let turn = JarvisOutbox.turn(item, answer: r.str("text"), now: Date().timeIntervalSince1970,
                                         weather: WeatherCard.from(answer: r))
            let fresh = JarvisInbox.shared.receive(turn)
            update { $0.filter { $0.id != id } }
            UsageRecorder.shared.record("jarvis", "postausgang beantwortet", kind: item.voice ? "diktat" : "text", length: turn.a.count)
            if fresh && !(model.isForeground && JarvisInbox.shared.visible) {
                Notifier.post(id: "jarvis-\(id)", title: JarvisOutbox.noticeTitle(item), body: turn.a, thread: "jarvis")
            }
        } catch {
            jarvisTaken[id] = nil
            let remote = (error as? RelayError)?.remote ?? false
            jarvisFailed(id, JarvisOutbox.outcome(remote: remote, message: error.localizedDescription, once: model.askOnce),
                         why: error.localizedDescription)
        }
        if !model.isForeground && nothingLeftInBackground { model.releaseBackground() }
    }

    private func jarvisFailed(_ id: String, _ o: JarvisOutbox.Outcome, why: String) {
        guard let item = items.first(where: { $0.id == id }) else { return }
        set(id) { JarvisOutbox.failed($0, o, message: why) }
        if case .again = o { return }
        UsageRecorder.shared.record("jarvis", "postausgang gescheitert", kind: "text", error: why)
        let model = AppModel.shared
        if !(model.isForeground && JarvisInbox.shared.visible) {
            let now = items.first(where: { $0.id == id }) ?? item
            let line = JarvisOutbox.status(now, connected: true, network: true)
            Notifier.post(id: "jarvis-\(id)", title: "Nachricht an Jarvis nicht gesendet",
                          body: line + " " + JarvisOutbox.shownText(item), thread: "jarvis")
        }
    }

    // MARK: vault chat

    private static let vaultTargetKey = "vaultChatTarget", vaultLaunchedKey = "vaultChatLaunchedAt"

    /// The session the vault chat started last (`tmux:<name>` right after the launch).
    var vaultTarget: String? {
        get { UserDefaults.standard.string(forKey: Self.vaultTargetKey) }
        set { UserDefaults.standard.set(newValue, forKey: Self.vaultTargetKey); objectWillChange.send() }
    }

    /// Where attachments of the vault chat wait until they are uploaded.
    static var filesDir: URL? {
        guard let base = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        else { return nil }
        let d = base.appendingPathComponent("vault-outbox", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }

    /// Keeps an attachment on the phone; returns its stored name (nil when it could not be written).
    static func storeFile(name: String, data: Data) -> String? {
        let stored = VaultChat.storedName(id: UUID().uuidString, name: name)
        guard let d = filesDir else { return nil }
        do { try data.write(to: d.appendingPathComponent(stored), options: .atomic) } catch { return nil }
        return stored
    }

    static func dropFile(_ stored: String) {
        if let d = filesDir { try? FileManager.default.removeItem(at: d.appendingPathComponent(stored)) }
    }

    private func removeFiles(_ i: OutItem) { i.files.forEach(Self.dropFile) }

    /// The message with its attachments uploaded (their PC paths appended). An attachment gone from disk is skipped.
    private func uploadedBody(_ i: OutItem) async throws -> String {
        var paths: [String] = []
        for f in i.files {
            guard let d = Self.filesDir, let data = try? Data(contentsOf: d.appendingPathComponent(f)) else { continue }
            let (name, prepared) = await Task.detached(priority: .userInitiated) { AttachPrep.prepared(name: VaultChat.displayName(f), data: data) }.value
            paths.append(try await AppModel.shared.upload(name: name, data: prepared))
        }
        return VaultChat.body(i.text, paths: paths)
    }

    /// Vault chat: into the agent it started, while that one runs; otherwise a new agent in the vault folder gets every
    /// waiting message as its first prompt. A launch whose answer got lost is found by its name, never started twice.
    private func deliverVault(_ item: OutItem) async throws -> [String] {
        let model = AppModel.shared
        if let t = vaultTarget {
            // just started: the session shows up in the list a moment after the launch
            let launchedAt = UserDefaults.standard.double(forKey: Self.vaultLaunchedKey)
            var s = model.session(for: t)
            var n = 0
            while s == nil && Date().timeIntervalSince1970 - launchedAt < 120 && n < 15 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await model.refresh()
                s = model.session(for: t); n += 1
            }
            if let s, VaultChat.reusable(alive: s.alive, closed: s.closed, hibernated: s.hibernated) {
                let body = VaultChat.followUp(try await uploadedBody(item), at: item.at)
                try await model.send(s, text: body, force: true, clientId: item.id)
                removeFiles(item)
                return [item.id]
            }
        }
        let batch = VaultChat.batch(items, next: item)
        let tag = VaultChat.tag(item.id)
        if item.tries > 1 {
            await model.refresh()
            if let key = VaultChat.launched(model.sessions.values.map { (key: $0.key, name: $0.name) }, tag: tag) {
                vaultTarget = key
                batch.forEach(removeFiles)
                return batch.map(\.id)
            }
        }
        var messages: [(at: Double, text: String)] = []
        for i in batch { messages.append((at: i.at, text: try await uploadedBody(i))) }
        let tmux = try await model.launch(alias: model.defaultLaunchAlias, cwd: model.vaultDir,
                                          prompt: VaultChat.prompt(messages), name: VaultChat.sessionName(tag: tag))
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.vaultLaunchedKey)
        vaultTarget = "tmux:\(tmux)"
        batch.forEach(removeFiles)
        UsageRecorder.shared.record("vault-chat", "agent gestartet", kind: "text", length: batch.count)
        return batch.map(\.id)
    }

    /// The chat may be closed by now: this one has to reach the user.
    private func notifyFailed(_ item: OutItem, why: String) {
        let model = AppModel.shared
        if model.isForeground && model.visibleChat == item.key { return }
        let c = UNMutableNotificationContent()
        c.title = "Nachricht nicht gesendet"
        c.body = String("\(why): \(item.text)".prefix(300))
        c.sound = .default
        c.userInfo = ["key": item.key]
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "outbox-\(item.id)", content: c, trigger: nil))
    }
}

/// An outbox item in the chat: a grey bubble with its state; a failed one offers retry and edit.
struct OutboxRow: View {
    @EnvironmentObject var model: AppModel
    let item: OutItem
    let onEdit: (String) -> Void

    private var now: Double { Date().timeIntervalSince1970 }
    /// Abgelehnt, geht aber von selbst hinaus, sobald die Sitzung frei ist (OutboxLogic.waitsForSession).
    private var waitsOn: Bool { OutboxLogic.waitsForSession(item, now: now) }

    var body: some View {
        HStack {
            Spacer(minLength: 40)
            VStack(alignment: .trailing, spacing: 4) {
                Text(item.text).padding(10)
                    .background(Color.secondary.opacity(0.18), in: RoundedRectangle(cornerRadius: 14))
                    .foregroundStyle(item.state == .delivered ? .primary : .secondary)
                HStack(spacing: 8) {
                    if item.state == .sending || (item.state == .queued && model.state == .connected) { ProgressView().controlSize(.mini) }
                    Text(OutboxLogic.status(item, connected: model.state == .connected, network: model.state != .noNetwork, now: now))
                        .font(.caption2).foregroundStyle(item.state == .failed ? (waitsOn ? Color.orange : Color.red) : Color.secondary)
                        .multilineTextAlignment(.trailing)
                }
                if item.state == .failed {
                    HStack(spacing: 8) {
                        // stuck in the PC's input field: a retry would type it twice there
                        if !SubmitCheck.isStuck(item.error ?? "") { Button("Wiederholen") { Outbox.shared.retry(item.id) } }
                        if OutboxLogic.isBusyRefusal(item.error ?? "") { Button("Trotzdem senden") { Outbox.shared.retry(item.id, force: true) } }
                        Button("Bearbeiten") { onEdit(item.text); Outbox.shared.remove(item.id) }
                        Button("Verwerfen", role: .destructive) { UsageRecorder.shared.record("chat", "postausgang verworfen", session: item.key, kind: "text", length: item.text.count); Outbox.shared.remove(item.id) }
                    }.font(.caption).buttonStyle(.bordered).controlSize(.mini)
                } else if item.state == .queued {
                    Button("Bearbeiten") { onEdit(item.text); Outbox.shared.remove(item.id) }
                        .font(.caption).buttonStyle(.bordered).controlSize(.mini)
                }
            }
        }
        .padding(.horizontal)
    }
}
