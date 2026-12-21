import Foundation
import AVFoundation
import Speech
import UIKit
import RelayCore

/// Speech in and out for Jarvis: on-device recognition (SFSpeechRecognizer) with the gateway's vocabulary, and
/// spoken replies sentence by sentence while the answer streams in (AVSpeechSynthesizer).
@MainActor
final class VoiceIO: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published private(set) var listening = false
    @Published private(set) var speaking = false
    @Published private(set) var partial = ""
    /// Es ist still, und die Aufnahme endet in so vielen Sekunden von selbst (`DictationPause`); nil = kein Ende in
    /// Sicht. Nur bei einer Pause, die länger ist als der Hinweis (Jarvis-Feld).
    @Published private(set) var pauseLeft: Int?

    var terms: [String] = []
    var corrections: [(heard: String, meant: String)] = []
    private var hyps: [String] = []
    private var hypConf: [Float] = []

    /// Das Aufnahmegerät der laufenden Aufnahme. Für jede Aufnahme ein frisches (`startEngine`): Ein
    /// wiederverwendetes merkt sich das Tonformat der letzten Aufnahme. Hat seitdem die Tonverbindung gewechselt
    /// (eingebautes Mikrofon 48 kHz, Freisprechen im Auto 16 kHz), warf `installTap` damit eine Ausnahme, und die
    /// App stürzte ab (10.11., 16.11. und 27.11.2026).
    private var engine: AVAudioEngine?
    /// Format, mit dem die laufende Aufnahme eingerichtet ist.
    private var tapFormat: MicInput.Format?
    /// Was das Gerät beim Einrichten geliefert hat. Damit wird nach einem Wechsel verglichen (`restartMic`): Mit
    /// Echounterdrückung kann das Format am Tap ein anderes sein als das des Geräts.
    private var tapHardware: MicInput.Format?
    /// Die laufende Aufnahme soll mit Echounterdrückung laufen (Einstellung beim Start der Aufnahme). Scheitert sie,
    /// bleibt sie für den Rest dieser Aufnahme aus.
    private var echo = false
    /// Neustarts der laufenden Aufnahme mit Echounterdrückung (`EchoCancel.givesUp`).
    private var echoRestarts = 0
    /// Meldungen von iOS während der Aufnahme: Tonverbindung oder Konfiguration geändert (`observeMic`).
    nonisolated(unsafe) private var micObservers: [NSObjectProtocol] = []
    /// Läuft, solange nach einer solchen Meldung geprüft und neu eingerichtet wird.
    private var micRestart: Task<Void, Never>?
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var finishListening: CheckedContinuation<String, Never>?
    private var lastHeard = Date()
    private var started = Date()
    private var watchdog: Task<Void, Never>?
    private var recognizer: SFSpeechRecognizer?
    private let sink = RequestSink()
    private var segment = 0
    private var segmentText = ""
    private var committed = ""
    private var restarts = 0
    /// Beginn der laufenden Erkennung: Nur eine, die sofort wieder endet, zählt als gescheitert (`DictationPause.quickEnds`).
    private var segmentStarted = Date()
    /// UI-Test: kein Mikrofon im Simulator, `listen` „hört“ `JarvisDictation.uiTestPhrase`, bis ein Knopf es beendet.
    private var fake = false

    private let synth = AVSpeechSynthesizer()
    private var queue = SpeechQueue<AnyHashable>()
    /// Sätze, die der Reihe nach gesprochen werden, wenn Supertonic die deutsche Stimme ist (siehe `sayInOrder`).
    private struct Spoken { let id: Int; let text: String; let lang: String }
    private var chain: [Spoken] = []
    private var chainTask: Task<Void, Never>?
    private var chainSerial = 0
    /// Erhöht sich bei jedem Stopp: Was davor begonnen wurde, zählt danach nicht mehr.
    private var chainRound = 0
    /// Ton des nächsten Satzes, schon berechnet, während der laufende noch spielt.
    private var prepared: [Int: Task<[Float], Error>] = [:]
    private var player: PCMPlayer?
    private var appleWaiting: (id: ObjectIdentifier, c: CheckedContinuation<Void, Never>)?
    private var splitter = SentenceSplitter()
    private var speakWaiters: [CheckedContinuation<Void, Never>] = []
    /// Sätze, die im Hintergrund ohne Tonausgabe geblieben wären; sie kommen, sobald die App wieder vorn ist.
    private var held = HeldSpeech()
    nonisolated(unsafe) private var activeObserver: NSObjectProtocol?

    /// Name of this voice in `AudioFocus` (Chat, Jarvis and Sprachmodus each have their own `VoiceIO`).
    private let holder = "voice-" + UUID().uuidString
    /// Der Bildschirm bleibt an, solange diese Stimme vorliest (Jarvis: Eine begonnene Antwort soll nicht daran
    /// hängen, dass sich das iPhone mittendrin sperrt). Höchstens so lange wie bei einer Aufnahme.
    var keepsScreenOnWhileSpeaking = false
    private var screenHeld = false

    override init() {
        super.init()
        synth.delegate = self
        activeObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.speakHeld() }
        }
    }

    deinit {
        if let o = activeObserver { NotificationCenter.default.removeObserver(o) }
        micObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    /// Recording or reading is over: the audio goes back to other apps, Spotify resumes. Does nothing while this voice
    /// still records or speaks. Not called between a recording and its spoken answer or read-back (Jarvis, Sprachmodus),
    /// so the music stays paused in between; the chat dictation gives the audio back as soon as the recording ends.
    func releaseAudio() {
        guard !listening, !speaking, finishListening == nil else { return }
        AudioFocus.release(holder)
    }

    // MARK: permissions

    /// nil when speech recognition and the microphone may be used, else a message for the user.
    func authorize() async -> String? {
        if UITestMode.active { return nil }  // no permission dialogs in UI tests; listen() fakes the recording
        let speech: SFSpeechRecognizerAuthorizationStatus = await withCheckedContinuation { c in
            SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) }
        }
        guard speech == .authorized else { return "Spracherkennung ist nicht erlaubt (Einstellungen → Relay)." }
        let mic = await AVAudioApplication.requestRecordPermission()
        guard mic else { return "Mikrofon ist nicht erlaubt (Einstellungen → Relay)." }
        return nil
    }

    // MARK: listening

    /// Pause after the last recognised word that ends the recording, unless the caller asks for another one (the Jarvis
    /// field allows a longer one, `DictationPause.limit`).
    static let pauseLimit: TimeInterval = DictationPause.short
    /// Ends the recording when nothing at all is recognised this long after the start.
    static let silentStartLimit: TimeInterval = 10

    /// Records until the speaker pauses (`pause` after the last recognised word), `stopListening()` is called, or
    /// nothing is heard for `silentStartLimit`. No overall cap: when the recogniser ends a segment on its own (its time
    /// limit, an error) a new one starts on the same audio and the text is appended. Returns the recognised text with
    /// the gateway's corrections applied ("" = nothing). A `listen` still open from an earlier call (a second tap before
    /// the first one got going) is ended first with what it has, so no caller waits forever.
    /// With a `pause` longer than `DictationPause.warning`, `pauseLeft` counts down the last seconds before the end.
    func listen(locale: String? = nil, pause: TimeInterval = DictationPause.short) async throws -> String {
        if listening || finishListening != nil { endListening() }
        stopSpeaking()
        if UITestMode.active { return await fakeListen() }
        let locale = locale ?? SpeechPrefs.recognitionLocale
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)), recognizer.isAvailable else {
            throw RelayErrorText("Spracherkennung für \(locale) ist gerade nicht verfügbar.")
        }
        echo = SpeechPrefs.echoCancel
        echoRestarts = 0
        try AudioFocus.takeForRecording(holder, mic: true, echo: echo)

        self.recognizer = recognizer
        committed = ""
        partial = ""
        hyps = []; hypConf = []
        restarts = 0
        startSegment()

        // Steht das Format noch nicht (die Tonverbindung wechselt gerade, etwa beim Zurückkommen aus dem Hintergrund
        // im Auto), ein paar kurze Versuche; danach eine Meldung statt eines Absturzes.
        var attempt = 0
        while true {
            guard let failure = startEngine() else { break }
            UsageRecorder.shared.record("audio", "mikrofon nicht bereit", kind: "aufnahme", detail: AudioFocus.route(),
                                        error: MicInput.logLine(failure))
            guard let delay = MicInput.retryDelay(afterFailed: attempt) else {
                abortSegment()
                AudioFocus.recordingEnded(holder)
                throw RelayErrorText(MicInput.message(failure))
            }
            attempt += 1
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
            // inzwischen abgebrochen (Ansicht geschlossen, Gespräch beendet): nicht mehr aufnehmen
            if Task.isCancelled { abortSegment(); AudioFocus.recordingEnded(holder); return "" }
            // eine frische Erkennung für den nächsten Versuch: Die erste hat in der Pause keinen Ton bekommen
            abortSegment()
            startSegment()
        }

        listening = true
        observeMic()
        ScreenAwake.shared.recordingStarted(holder)
        started = Date()
        lastHeard = Date()
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 200_000_000)
                guard let self, self.listening else { return }
                let now = Date()
                switch DictationPause.state(heard: !self.partial.isEmpty, silent: now.timeIntervalSince(self.lastHeard),
                                            sinceStart: now.timeIntervalSince(self.started), limit: pause,
                                            silentStart: Self.silentStartLimit) {
                case .end:
                    self.endListening()
                    return
                case .ending(let left):
                    if self.pauseLeft != left { self.pauseLeft = left }
                case .recording:
                    if self.pauseLeft != nil { self.pauseLeft = nil }
                }
            }
        }
        let text = await withCheckedContinuation { c in finishListening = c }
        return applyCorrections(text)
    }

    func stopListening() { endListening() }

    private func fakeListen() async -> String {
        fake = true
        committed = ""; partial = ""; segmentText = ""; hyps = []; hypConf = []
        listening = true
        ScreenAwake.shared.recordingStarted(holder)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard let self, self.listening, self.fake else { return }
            self.segmentText = JarvisDictation.uiTestPhrase
            self.partial = JarvisDictation.uiTestPhrase
        }
        let text = await withCheckedContinuation { c in finishListening = c }
        return applyCorrections(text)
    }

    /// A fresh recognition request and task; the audio tap feeds whichever request `sink` holds.
    private func startSegment() {
        guard let recognizer else { return }
        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true }
        req.addsPunctuation = true
        req.contextualStrings = SpeechVocab.biasing(terms)
        request = req
        sink.set(req)
        segment += 1
        let id = segment
        segmentStarted = Date()
        segmentText = ""
        hyps = []; hypConf = []
        task = Self.recognize(recognizer, req) { [weak self] text, alts, conf, final in
            guard let self, self.listening, id == self.segment else { return }  // a stale callback of an older segment
            if let text, !text.isEmpty {
                // the recogniser started over after a pause (no `isFinal`): keep what it had before
                if DictationText.restarted(previous: self.segmentText, current: text) {
                    self.committed = Self.join(self.committed, self.bestSegmentText())
                }
                self.segmentText = text; self.hyps = alts; self.hypConf = conf
                self.partial = Self.join(self.committed, text)
                self.lastHeard = Date()
                self.restarts = 0
                if self.pauseLeft != nil { self.pauseLeft = nil }  // es wird weitergesprochen: Hinweis weg
            }
            if final { self.segmentEnded() }
        }
    }

    /// The recogniser ended a segment while the user still speaks or thinks: keep its text, go on with a new one.
    /// Gives up after a few segments in a row that ended at once (a recogniser that fails right away). A segment that
    /// ran for a while and then ended without words is no failure: in a long pause iOS ends it on its own, and the
    /// recording has to go on until the pause limit decides.
    private func segmentEnded() {
        committed = Self.join(committed, bestSegmentText())
        request?.endAudio()
        task?.cancel()
        restarts = DictationPause.quickEnds(before: restarts, lasted: Date().timeIntervalSince(segmentStarted))
        if DictationPause.givesUp(quickEnds: restarts) { endListening(); return }
        startSegment()
    }

    private func bestSegmentText() -> String {
        SpeechVocab.pick(hyps, conf: hypConf, terms: SpeechVocab.scoringTerms(terms: terms, corrections: corrections)) ?? segmentText
    }

    private func abortSegment() {
        sink.set(nil)
        request?.endAudio()
        task?.cancel()
        request = nil; task = nil
    }

    /// Ends the recording and hands the text to `listen()`; also wakes a `listen()` whose recording never started.
    private func endListening() {
        guard listening || finishListening != nil else { return }
        listening = false
        pauseLeft = nil
        ScreenAwake.shared.recordingEnded(holder)
        watchdog?.cancel(); watchdog = nil
        if fake {
            fake = false
        } else {
            micRestart?.cancel(); micRestart = nil
            micObservers.forEach { NotificationCenter.default.removeObserver($0) }
            micObservers = []
            stopEngine()
            AudioFocus.recordingEnded(holder)
        }
        let text = Self.join(committed, bestSegmentText())
        abortSegment()
        finishListening?.resume(returning: text)
        finishListening = nil
    }

    private static func join(_ a: String, _ b: String) -> String { DictationText.join(a, b) }

    // MARK: Mikrofon

    /// Richtet die Aufnahme mit einem frischen Aufnahmegerät ein und startet sie. nil = läuft, sonst der Grund.
    /// Mit Echounterdrückung (`echo`) zuerst mit der Sprachverarbeitung von iOS. Scheitert das, ein zweiter Versuch
    /// ohne sie; gelingt der, läuft diese Aufnahme ohne Echounterdrückung weiter, und das Nutzungsprotokoll nennt den
    /// Grund („echo aus“). Scheitert auch der, lag es nicht an der Echounterdrückung (die Tonverbindung wechselt
    /// gerade): Der Aufrufer versucht es später noch einmal mit ihr.
    private func startEngine() -> MicInput.Failure? {
        stopEngine()
        var fresh = AVAudioEngine()
        var result = Self.tapAndStart(fresh, into: sink, echo: echo)
        if case .failure(let failure) = result, EchoCancel.retriesPlain(echo: echo) {
            // erst die Sitzung umstellen, dann einrichten: Ein Wechsel danach hielte die Aufnahme an
            try? AudioFocus.takeForRecording(holder, mic: true, echo: false)
            let plainEngine = AVAudioEngine()
            let plain = Self.tapAndStart(plainEngine, into: sink, echo: false)
            if case .success = plain {
                echo = false
                fresh = plainEngine
                result = plain
                UsageRecorder.shared.record("audio", EchoCancel.offAction, kind: "aufnahme", detail: AudioFocus.route(),
                                            error: EchoCancel.offReason(failure))
            } else {
                try? AudioFocus.takeForRecording(holder, mic: true, echo: true)
            }
        }
        switch result {
        case .success(let format, let hardware):
            engine = fresh
            tapFormat = format
            tapHardware = hardware
            if echo {
                UsageRecorder.shared.record("audio", EchoCancel.onAction, kind: "aufnahme",
                                            detail: EchoCancel.onDetail(format: format, route: AudioFocus.route()))
            }
            return nil
        case .failure(let failure):
            return failure
        }
    }

    private func stopEngine() {
        if let engine { Self.shutDown(engine) }
        engine = nil
        tapFormat = nil
        tapHardware = nil
    }

    private enum MicStart {
        /// Format am Tap und Format des Geräts beim Einrichten.
        case success(MicInput.Format, MicInput.Format)
        case failure(MicInput.Failure)
    }

    /// Setzt den Tap und startet. Built outside the main actor: the audio tap runs on a realtime thread.
    /// Alles, was eine Objective-C-Ausnahme werfen kann (`inputNode`, `installTap`, `start`), läuft durch
    /// `ObjCTry`: Aus der Ausnahme wird ein Ergebnis, die App läuft weiter.
    /// `echo`: vor dem Tap die Sprachverarbeitung von iOS einschalten (Echounterdrückung). Das ändert das Format des
    /// Eingangs, deshalb werden die Formate erst danach gelesen (sonst „Failed to create tap due to format mismatch“).
    nonisolated private static func tapAndStart(_ engine: AVAudioEngine, into sink: RequestSink, echo: Bool) -> MicStart {
        var format = MicInput.Format(sampleRate: 0, channels: 0)
        var atStart = MicInput.Format(sampleRate: 0, channels: 0)
        var usable = false
        var startError: String?
        var echoError: String?
        do {
            try ObjCTry.run {
                let node = engine.inputNode
                if echo {
                    do { try node.setVoiceProcessingEnabled(true) } catch {
                        echoError = error.localizedDescription
                        return
                    }
                }
                let hardware = node.inputFormat(forBus: 0)
                let out = node.outputFormat(forBus: 0)
                format = MicInput.Format(sampleRate: out.sampleRate, channels: Int(out.channelCount))
                let hw = MicInput.Format(sampleRate: hardware.sampleRate, channels: Int(hardware.channelCount))
                atStart = hw
                guard MicInput.usable(format), MicInput.usable(hw) else {
                    if MicInput.usable(format) { format = hw }
                    return
                }
                usable = true
                node.installTap(onBus: 0, bufferSize: 1024, format: out) { buffer, _ in sink.append(buffer) }
                engine.prepare()
                do { try engine.start() } catch { startError = error.localizedDescription }
            }
        } catch {
            shutDown(engine)
            return .failure(.exception(error.localizedDescription))
        }
        if let echoError {
            shutDown(engine)
            return .failure(.echo(echoError))
        }
        guard usable else {
            // mit eingeschalteter Sprachverarbeitung nicht liegen lassen
            if echo { shutDown(engine) }
            return .failure(.format(format))
        }
        if let startError {
            shutDown(engine)
            return .failure(.start(startError))
        }
        return .success(format, atStart)
    }

    nonisolated private static func shutDown(_ engine: AVAudioEngine) {
        try? ObjCTry.run {
            engine.stop()
            engine.inputNode.removeTap(onBus: 0)
        }
    }

    /// Was das Gerät jetzt liefert; nil, wenn es sich nicht lesen lässt.
    nonisolated private static func hardwareFormat(_ engine: AVAudioEngine) -> MicInput.Format? {
        var format: MicInput.Format?
        try? ObjCTry.run {
            let hw = engine.inputNode.inputFormat(forBus: 0)
            format = MicInput.Format(sampleRate: hw.sampleRate, channels: Int(hw.channelCount))
        }
        return format
    }

    /// Hört während der Aufnahme auf Wechsel der Tonverbindung (Bluetooth im Auto verbindet oder trennt sich,
    /// Kopfhörer) und der Konfiguration des Aufnahmegeräts.
    private func observeMic() {
        guard micObservers.isEmpty else { return }
        let names: [(Notification.Name, String)] = [(AVAudioSession.routeChangeNotification, "tonverbindung"),
                                                    (.AVAudioEngineConfigurationChange, "konfiguration")]
        for (name, why) in names {
            micObservers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.micChanged(why) }
            })
        }
    }

    /// iOS meldet einen Wechsel: kurz warten, bis sich die Verbindung gesetzt hat, dann prüfen. Weitere Meldungen in
    /// dieser Zeit gehen im selben Neustart auf.
    private func micChanged(_ why: String) {
        guard listening, !fake, micRestart == nil else { return }
        micRestart = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(MicInput.settle * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            await self.restartMic(why)
            if !Task.isCancelled { self.micRestart = nil }
        }
    }

    /// Die Tonverbindung hat mitten in der Aufnahme gewechselt: bisher Erkanntes behalten, mit dem neuen Format neu
    /// einrichten und weiter aufnehmen. Gelingt das nach ein paar Versuchen nicht, endet die Aufnahme mit dem Text,
    /// der bis dahin erkannt war.
    private func restartMic(_ why: String) async {
        guard listening, !fake else { return }
        let hardware = engine.flatMap { Self.hardwareFormat($0) }
        guard MicInput.needsRestart(running: engine?.isRunning ?? false, tap: tapHardware, hardware: hardware) else { return }
        let before = tapFormat?.label ?? "?"
        stopEngine()
        if echo {
            echoRestarts += 1
            if EchoCancel.givesUp(restarts: echoRestarts) {
                echo = false
                try? AudioFocus.takeForRecording(holder, mic: true, echo: false)
                UsageRecorder.shared.record("audio", EchoCancel.offAction, kind: "aufnahme", detail: AudioFocus.route(),
                                            error: EchoCancel.restartReason)
            }
        }
        // Eine Erkennung verträgt nur ein Tonformat: was sie bis hier hat, sichern und eine neue beginnen.
        committed = Self.join(committed, bestSegmentText())
        request?.endAudio()
        task?.cancel()
        startSegment()
        partial = committed
        var attempt = 0
        while listening, !Task.isCancelled {
            guard let failure = startEngine() else {
                // die Stille des Wechsels zählt nicht als „nichts gesagt“ und nicht als Sprechpause
                started = Date()
                lastHeard = Date()
                UsageRecorder.shared.record("audio", "mikrofon gewechselt", kind: "aufnahme",
                                            detail: [why, before + " > " + (tapFormat?.label ?? "?"), AudioFocus.route()].joined(separator: " · "))
                return
            }
            UsageRecorder.shared.record("audio", "mikrofon nicht bereit", kind: "aufnahme", detail: AudioFocus.route(),
                                        error: MicInput.logLine(failure))
            guard let delay = MicInput.retryDelay(afterFailed: attempt) else {
                endListening()
                return
            }
            attempt += 1
            try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
        }
    }

    nonisolated private static func recognize(_ r: SFSpeechRecognizer, _ req: SFSpeechAudioBufferRecognitionRequest,
                                              _ onResult: @escaping @MainActor (String?, [String], [Float], Bool) -> Void) -> SFSpeechRecognitionTask {
        r.recognitionTask(with: req) { result, error in
            let text = result?.bestTranscription.formattedString
            let alts = result?.transcriptions.map(\.formattedString) ?? []
            let conf: [Float] = result?.transcriptions.map { t in
                t.segments.isEmpty ? 0 : t.segments.map(\.confidence).reduce(0, +) / Float(t.segments.count)
            } ?? []
            let final = (result?.isFinal ?? false) || error != nil
            Task { @MainActor in onResult(text, alts, conf, final) }
        }
    }

    func applyCorrections(_ s: String) -> String {
        SpeechVocab.correct(s, corrections).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: speaking

    /// Feeds streamed answer text; complete sentences are spoken at once, the rest waits for more text or `flush()`.
    /// Nach `stopSpeaking()` bleibt alles stumm, bis `beginReply()` oder `speak()` ein neues Vorlesen startet.
    func feed(_ delta: String) {
        guard !queue.stopped else { return }
        for sentence in splitter.add(delta) { say(sentence) }
    }

    /// The reply is complete: speaks the rest and ends the reading once the last sentence is done.
    func flush() {
        if !queue.stopped, let rest = splitter.end() { say(rest) }
        splitter.reset()
        queue.finish()
        update()
    }

    /// Eine gestreamte Antwort soll vorgelesen werden: hebt einen früheren Stopp auf. `feed` für die Teile, `flush` am Ende.
    func beginReply() {
        splitter.reset()
        queue.begin()
        // Hat Supertonic nach Fehlern geruht, fängt es mit dieser Antwort von vorn an.
        SupertonicStore.shared.wake()
    }

    func speak(_ text: String) { beginReply(); feed(text); flush() }

    /// Wie `speak`, aber nicht, wenn der Nutzer das Vorlesen dieser Antwort gestoppt hat (Fehlermeldung, Antwort ohne Stream).
    func speakUnlessStopped(_ text: String) {
        guard !queue.stopped else { return }
        speak(text)
    }

    /// Stops at once: the current sentence breaks off, queued sentences are dropped, and text still streaming in for this
    /// reply is not spoken any more.
    func stopSpeaking() {
        splitter.reset()
        queue.stop()
        held.clear()
        chainRound += 1
        chain.removeAll()
        prepared.values.forEach { $0.cancel() }
        prepared.removeAll()
        player?.stop()
        // auch ohne isSpeaking (zwischen zwei Sätzen, pausiert): die Warteschlange des Synthesizers leeren
        synth.stopSpeaking(at: .immediate)
        if let w = appleWaiting {
            appleWaiting = nil
            w.c.resume()
        }
        update()
    }

    /// Returns once everything queued has been spoken (or speaking was stopped).
    func waitUntilSpoken() async {
        if !queue.active && splitter.isEmpty { return }
        await withCheckedContinuation { c in speakWaiters.append(c) }
    }

    private func say(_ raw: String) {
        let text = Self.speakable(raw)
        guard text.rangeOfCharacter(from: .alphanumerics) != nil, !queue.stopped else { return }
        // Im Hintergrund (Bildschirm gesperrt) gibt iOS die Tonausgabe nicht her, wenn sie nicht schon läuft. Der Satz
        // liefe dann stumm durch. Er wartet stattdessen, bis die App wieder vorn ist (`speakHeld`).
        if !held.isEmpty || !audioReady() {
            if held.hold(text, now: Date()) {
                UsageRecorder.shared.record("audio", "vorlesen zurückgehalten", kind: "vorlesen", detail: "app im hintergrund")
            }
            update()
            return
        }
        let store = SupertonicStore.shared
        if store.active || chainTask != nil {
            sayInOrder(text)
            return
        }
        // Supertonic ist gewählt und geladen, spricht aber gerade nicht: fürs Protokoll, damit sich „falsche Stimme“ zuordnen lässt
        if let why = store.idleReason, Voices.langFor(text, setting: SpeechPrefs.outputLang) == VoiceModel.language {
            logFallback(text, why)
        }
        let u = Self.utterance(text)
        guard queue.enqueue(AnyHashable(ObjectIdentifier(u))) else { return }
        synth.speak(u)
        update()
    }

    /// Nimmt die Tonausgabe. false nur, wenn das scheitert und die App im Hintergrund ist: Dann wäre nichts zu hören.
    /// Scheitert es im Vordergrund, wird wie bisher trotzdem gesprochen.
    private func audioReady() -> Bool {
        do {
            // ohne `mic`: Die Antwort spielt wie bisher ohne Sprachverarbeitung (`EchoCancel.session`)
            try AudioFocus.takeForRecording(holder)
            return true
        } catch {
            return UIApplication.shared.applicationState != .background
        }
    }

    /// Die App ist wieder vorn: zurückgehaltene Sätze jetzt sprechen. Zu alte verfallen (`HeldSpeech.limit`), ebenso
    /// alles, wenn inzwischen eine Aufnahme läuft.
    private func speakHeld() {
        guard !held.isEmpty else { return }
        let texts = held.take(now: Date())
        guard !texts.isEmpty, !listening, !queue.stopped else {
            UsageRecorder.shared.record("audio", "vorlesen verfallen", kind: "vorlesen")
            update()
            return
        }
        UsageRecorder.shared.record("audio", "vorlesen nachgeholt", kind: "vorlesen", length: texts.count)
        texts.forEach { say($0) }
    }

    // MARK: Supertonic (Jarvis' Stimme auf dem Gerät)

    /// Ist Supertonic als deutsche Stimme gewählt, laufen alle Sätze einer nach dem anderen durch diese Kette:
    /// deutsche durch Supertonic, englische durch die Apple-Stimme. So bleibt die Reihenfolge erhalten, obwohl
    /// Supertonic den Ton erst berechnen muss. Scheitert Supertonic bei einem Satz oder ist das Modell noch nicht
    /// im Speicher, spricht ihn die Apple-Stimme.
    private func sayInOrder(_ text: String) {
        chainSerial += 1
        let item = Spoken(id: chainSerial, text: text, lang: Voices.langFor(text, setting: SpeechPrefs.outputLang))
        guard queue.enqueue(AnyHashable(item.id)) else { return }
        chain.append(item)
        update()
        prepareAhead()
        guard chainTask == nil else { return }
        chainTask = Task { [weak self] in
            while let me = self, !me.chain.isEmpty {
                let item = me.chain.removeFirst()
                let round = me.chainRound
                await me.speakInOrder(item, round: round)
                if round == me.chainRound { me.utteranceEnded(AnyHashable(item.id)) }
            }
            self?.chainEnded()
        }
    }

    private func chainEnded() {
        chainTask = nil
        player?.rest()
        update()
    }

    /// Berechnet den Ton aller schon bekannten deutschen Sätze voraus (höchstens `VoiceCompute.ahead`), nicht nur
    /// den des nächsten. So entsteht zwischen zwei Sätzen keine Lücke, und sperrt sich das iPhone mitten in einer
    /// Antwort, liegt ihr Ton meist schon fertig da. Was dann noch fehlt, rechnet der Prozessor im Hintergrund.
    private func prepareAhead() {
        let store = SupertonicStore.shared
        guard store.active, store.warm else { return }
        for item in chain where item.lang == VoiceModel.language && prepared[item.id] == nil {
            if prepared.count >= VoiceCompute.ahead { break }
            let text = item.text
            prepared[item.id] = Task { try await store.synthesize(text) }
        }
    }

    private func speakInOrder(_ item: Spoken, round: Int) async {
        let store = SupertonicStore.shared
        let ready = prepared.removeValue(forKey: item.id)
        if item.lang == VoiceModel.language {
            var why: String?
            if !store.active {
                // nicht gewählt, Modell fehlt (kein Rückfall, `idleReason` ist nil) oder Supertonic ruht nach Fehlern
                ready?.cancel()
                why = store.idleReason
            } else if store.warm || ready != nil {
                let text = item.text
                let task = ready ?? Task { try await store.synthesize(text) }
                prepareAhead()
                do {
                    let pcm = try await task.value
                    guard round == chainRound else { return }
                    if player == nil { player = PCMPlayer() }
                    try await player?.play(pcm)
                    return
                } catch {
                    // die Apple-Stimme spricht diesen Satz
                    why = (error as? RelayErrorText)?.text ?? "\(error)"
                }
                guard round == chainRound else { return }
            } else {
                // Das Modell ist noch nicht im Speicher: laden lassen, bis dahin spricht die Apple-Stimme.
                store.warmUp()
                why = "Das Modell ist noch nicht im Speicher und lädt gerade"
            }
            if let why { logFallback(item.text, why) }
        } else {
            ready?.cancel()
        }
        await speakWithApple(item.text)
    }

    /// Die Apple-Stimme spricht einen deutschen Satz, obwohl Supertonic gewählt und geladen ist: ins Protokoll mit
    /// Satzanfang, Grund und ob die App vorn war. Ohne Verbindung wartet der Eintrag in einer Datei.
    private func logFallback(_ text: String, _ why: String) {
        let front = UIApplication.shared.applicationState != .background
        AppLog.shared.log("info", "supertonic", VoiceCompute.fallbackLine(sentence: text, reason: why, foreground: front,
                                                                       start: UsageRecorder.shared.enabled ? 40 : 0), keep: true)
    }

    private func speakWithApple(_ text: String) async {
        let u = Self.utterance(text)
        let id = ObjectIdentifier(u)
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            appleWaiting = (id, c)
            synth.speak(u)
        }
    }

    /// Der Synthesizer meldet einen Satz als fertig oder abgebrochen.
    private func appleEnded(_ id: ObjectIdentifier) {
        if let w = appleWaiting, w.id == id {
            appleWaiting = nil
            w.c.resume()
            return
        }
        utteranceEnded(AnyHashable(id))
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        // den Satz bis zur Verarbeitung festhalten: so kann ein neuer Satz nicht dieselbe Kennung (Adresse) bekommen
        nonisolated(unsafe) let utt = u
        Task { @MainActor in self.appleEnded(ObjectIdentifier(utt)) }
    }

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        // den Satz bis zur Verarbeitung festhalten: so kann ein neuer Satz nicht dieselbe Kennung (Adresse) bekommen
        nonisolated(unsafe) let utt = u
        Task { @MainActor in self.appleEnded(ObjectIdentifier(utt)) }
    }

    private func utteranceEnded(_ id: AnyHashable) {
        queue.ended(id)
        update()
    }

    /// `speaking` folgt der Warteschlange; ist nichts mehr zu sprechen, kommen die Wartenden frei.
    private func update() {
        let active = queue.active
        if speaking != active { speaking = active }
        let hold = active && keepsScreenOnWhileSpeaking
        if hold != screenHeld {
            screenHeld = hold
            if hold { ScreenAwake.shared.readingStarted(holder) } else { ScreenAwake.shared.readingEnded(holder) }
        }
        if !active && splitter.isEmpty { resumeSpeakWaiters() }
    }

    private func resumeSpeakWaiters() {
        let w = speakWaiters
        speakWaiters = []
        w.forEach { $0.resume() }
    }

    /// Markdown and code out, so the voice doesn't read asterisks and backticks.
    static func speakable(_ s: String) -> String {
        // ein Bild vom PC heißt „Bild: Dateiname“, nicht der Text des Links und nicht der Pfad
        var t = JarvisImages.spoken(s)
        t = t.replacingOccurrences(of: #"```[\s\S]*?```"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\[([^\]]+)\]\([^)]+\)"#, with: "$1", options: .regularExpression)
        t = t.replacingOccurrences(of: #"https?://\S+"#, with: "Link", options: .regularExpression)
        t = t.replacingOccurrences(of: #"[*_`#>|]"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: #"^\s*[-•]\s+"#, with: "", options: [.regularExpression])
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// An utterance with the chosen voice, language (per sentence when "auto") and tempo.
    static func utterance(_ text: String) -> AVSpeechUtterance {
        let u = AVSpeechUtterance(string: text)
        u.voice = SpeechPrefs.voice(for: text)
        let rate = AVSpeechUtteranceDefaultSpeechRate * Float(SpeechPrefs.tempo)
        u.rate = min(max(rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
        return u
    }
}

/// Settings of speech in and out (UserDefaults; the settings view uses the same keys through `@AppStorage`).
enum SpeechPrefs {
    static let recogKey = "speechRecog", langKey = "speechLang", tempoKey = "speechTempo"
    static let voiceDeKey = "voiceDe", voiceEnKey = "voiceEn", readFinishedKey = "readFinished"

    private static var d: UserDefaults { .standard }

    /// Recognition locale for the setting auto | de | en.
    static var recognitionLocale: String {
        Voices.recognitionLocale(setting: d.string(forKey: recogKey) ?? "auto", preferred: Locale.preferredLanguages)
    }
    static var tempo: Double {
        let t = d.object(forKey: tempoKey) as? Double ?? 1.0
        return min(max(t, 0.5), 1.5)
    }
    static var readFinished: Bool { d.bool(forKey: readFinishedKey) }
    /// Einstellung „Echounterdrückung“ (Diktat mit der Sprachverarbeitung von iOS), Standard an.
    static var echoCancel: Bool { EchoCancel.enabled(stored: d.object(forKey: EchoCancel.key) as? Bool) }

    /// Installed offline voices of a language ("de" or "en"), best first. Novelty and Eloquence voices are left out.
    static func voices(_ lang: String) -> [AVSpeechSynthesisVoice] {
        let home = lang == "de" ? ["de-DE"] : ["en-US", "en-GB"]
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { home.contains($0.language) && !$0.identifier.contains("eloquence") && !$0.identifier.contains("speech.synthesis.voice") }
            .sorted {
                let a = Voices.rank(quality: $0.quality.rawValue, language: $0.language, lang: lang)
                let b = Voices.rank(quality: $1.quality.rawValue, language: $1.language, lang: lang)
                return a != b ? a > b : $0.name < $1.name
            }
    }

    static func label(_ v: AVSpeechSynthesisVoice) -> String {
        let q: String
        switch v.quality { case .premium: q = "premium"; case .enhanced: q = "enhanced"; default: q = "kompakt" }
        return "\(v.name) · \(v.language) · \(q)"
    }

    /// The chosen voice for a language if still installed, else the best one.
    static func voice(lang: String) -> AVSpeechSynthesisVoice? {
        let all = voices(lang)
        let chosen = d.string(forKey: lang == "de" ? voiceDeKey : voiceEnKey) ?? ""
        return all.first { $0.identifier == chosen } ?? all.first ?? AVSpeechSynthesisVoice(language: lang == "de" ? "de-DE" : "en-US")
    }

    /// Einstellung „Sprache der Ausgabe“: auto | de | en.
    static var outputLang: String { d.string(forKey: langKey) ?? "auto" }

    /// Supertonic 3 (M2) ist als deutsche Stimme gewählt. Die Apple-Stimme bleibt der Rückfall: `voice(lang:)`
    /// findet die Kennung nicht und nimmt die beste vorhandene.
    static var supertonicChosen: Bool { d.string(forKey: voiceDeKey) == VoiceModel.tag }

    static func voice(for text: String) -> AVSpeechSynthesisVoice? {
        voice(lang: Voices.langFor(text, setting: d.string(forKey: langKey) ?? "auto"))
    }
}

/// Who uses the audio session right now. Recording and reading aloud interrupt other apps (no `.duckOthers`, no
/// `.mixWithOthers`): Spotify pauses instead of playing on quietly (over Bluetooth in the car even in phone quality).
/// When the last holder lets go, the session is deactivated with `.notifyOthersOnDeactivation`, so the music resumes.
/// iOS refuses that while audio is still winding down (the speech voice just ended); then it is tried again a few
/// times (`AudioHolders.retryDelays`), otherwise the music would stay paused or quiet for good. Taking, giving back,
/// failures and interruptions go to the usage log (screen "audio", with the route), so a report can be traced.
@MainActor
enum AudioFocus {
    private static var holders = AudioHolders()
    private static var retry: Task<Void, Never>?
    private static var observing = false
    /// Wer gerade aufnimmt (`takeForRecording` mit `mic`, bis `recordingEnded`).
    private static var recorders: Set<String> = []

    /// Microphone and speech (Jarvis, Chat-Diktat, Sprachmodus).
    /// `mic`: für eine Aufnahme (sonst für eine gesprochene Antwort). `echo`: Die Aufnahme läuft mit
    /// Echounterdrückung, die Sitzung dann im Modus `.voiceChat`. Eine gesprochene Antwort stellt wieder `.default`
    /// ein, außer eine Aufnahme läuft noch (`EchoCancel.session`).
    static func takeForRecording(_ who: String, mic: Bool = false, echo: Bool = false) throws {
        if UITestMode.active { holders.take(who); return }
        cancelRetry()
        observe()
        let s = AVAudioSession.sharedInstance()
        do {
            switch EchoCancel.session(mic: mic, echo: echo, recording: !recorders.subtracting([who]).isEmpty) {
            case .voiceChat:
                try s.setCategory(.playAndRecord, mode: .voiceChat, options: [.defaultToSpeaker, .allowBluetooth])
            case .plain:
                try s.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            case .keep:
                break
            }
            try s.setActive(true)
        } catch {
            UsageRecorder.shared.record("audio", "nicht übernommen", kind: "aufnahme", error: error.localizedDescription)
            if holders.isEmpty { deactivate(attempt: 0) }
            throw error
        }
        if mic { recorders.insert(who) }
        if holders.take(who) { UsageRecorder.shared.record("audio", "übernommen", kind: "aufnahme", detail: route()) }
    }

    /// Die Aufnahme von `who` ist zu Ende: Die nächste gesprochene Antwort stellt die Sitzung wieder auf `.default`.
    static func recordingEnded(_ who: String) { recorders.remove(who) }

    /// Reading aloud only (Vorlesen, Stimmprobe). While a recording holds the session its category stays as it is.
    static func takeForPlayback(_ who: String) {
        if UITestMode.active { holders.take(who); return }
        cancelRetry()
        observe()
        let s = AVAudioSession.sharedInstance()
        if !holders.heldByOthers(than: who) { try? s.setCategory(.playback, mode: .spokenAudio, options: []) }
        do { try s.setActive(true) } catch {
            UsageRecorder.shared.record("audio", "nicht übernommen", kind: "vorlesen", error: error.localizedDescription)
        }
        if holders.take(who) { UsageRecorder.shared.record("audio", "übernommen", kind: "vorlesen", detail: route()) }
    }

    static func release(_ who: String) {
        recorders.remove(who)
        guard holders.release(who), !UITestMode.active else { return }
        deactivate(attempt: 0)
    }

    static var isHeld: Bool { !holders.isEmpty }

    /// Gives the session back to other apps; on failure tries again later, unless someone took it in the meantime.
    private static func deactivate(attempt: Int) {
        cancelRetry()
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            UsageRecorder.shared.record("audio", "freigegeben", detail: attempt > 0 ? "Versuch \(attempt + 1)" : nil)
        } catch {
            let msg = error.localizedDescription
            guard let delay = AudioHolders.retryDelay(afterFailed: attempt) else {
                UsageRecorder.shared.record("audio", "nicht freigegeben", detail: route(), error: msg)
                return
            }
            if attempt == 0 { UsageRecorder.shared.record("audio", "freigabe wiederholt", error: msg) }
            retry = Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard !Task.isCancelled, holders.isEmpty else { return }
                deactivate(attempt: attempt + 1)
            }
        }
    }

    private static func cancelRetry() {
        retry?.cancel()
        retry = nil
    }

    /// Inputs and outputs of the current route, e.g. "MicrophoneBuiltIn > Speaker" or "BluetoothHFP > BluetoothHFP".
    static func route() -> String {
        let r = AVAudioSession.sharedInstance().currentRoute
        let ins = r.inputs.map { $0.portType.rawValue }.joined(separator: ",")
        let outs = r.outputs.map { $0.portType.rawValue }.joined(separator: ",")
        return ins + " > " + outs
    }

    /// Another app or a call took the audio away, or gave it back: noted in the usage log.
    private static func observe() {
        guard !observing else { return }
        observing = true
        _ = NotificationCenter.default.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { n in
            let raw = n.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let began = raw == AVAudioSession.InterruptionType.began.rawValue
            Task { @MainActor in
                UsageRecorder.shared.record("audio", began ? "unterbrochen" : "unterbrechung beendet", detail: isHeld ? "gehalten" : "frei")
            }
        }
    }
}

struct RelayErrorText: LocalizedError {
    let text: String
    init(_ t: String) { text = t }
    var errorDescription: String? { text }
}

/// The request the audio tap feeds; swapped when a new recognition segment starts. The tap runs on a realtime thread.
final class RequestSink: @unchecked Sendable {
    private let lock = NSLock()
    private var req: SFSpeechAudioBufferRecognitionRequest?
    func set(_ r: SFSpeechAudioBufferRecognitionRequest?) { lock.lock(); req = r; lock.unlock() }
    func append(_ b: AVAudioPCMBuffer) { lock.lock(); let r = req; lock.unlock(); r?.append(b) }
}
