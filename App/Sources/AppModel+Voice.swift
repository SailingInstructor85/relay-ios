import SwiftUI
import AVFoundation
import RelayCore

/// Reads finished sessions aloud (own speech engine, separate from Jarvis and the chat).
@MainActor
final class Announcer {
    static let shared = Announcer()
    let voice = VoiceIO()
    var busy = false
}

extension AppModel {
    /// Headphones, a Bluetooth headset or CarPlay on the current audio route.
    static var headphonesConnected: Bool {
        let types: Set<AVAudioSession.Port> = [.headphones, .bluetoothA2DP, .bluetoothHFP, .bluetoothLE, .usbAudio, .carAudio]
        return AVAudioSession.sharedInstance().currentRoute.outputs.contains { types.contains($0.portType) }
    }

    /// A session just finished: with the setting on, in the foreground, and headphones or conversation mode, read a short
    /// summary aloud (rpc `speak_summary`; the first sentences of the last message when that fails).
    func announceFinished(_ s: Session) {
        guard SpeechPrefs.readFinished, foreground, state == .connected, !Announcer.shared.busy, !driveActive,
              s.key != visibleChat, conversationActive || Self.headphonesConnected else { return }
        let a = Announcer.shared
        a.busy = true
        Task { @MainActor in
            defer { a.busy = false }
            var text = ""
            if let t = try? await summarize(s) { text = t }
            if text.isEmpty { text = SpeechText.brief(s.lastMessage) }
            guard !text.isEmpty, foreground else { return }
            a.voice.speak("\(s.name). \(text)")
            await a.voice.waitUntilSpoken()
            a.voice.releaseAudio()  // vorgelesen: Musik anderer Apps läuft weiter
        }
    }

    /// `jarvis_warm` at most every 30 s while connected; not retried once the Desktop said "unknown rpc".
    func warmJarvis() {
        guard state == .connected, !jarvisWarmUnsupported, Date().timeIntervalSince(lastJarvisWarm) > 30 else { return }
        lastJarvisWarm = Date()
        Task {
            do { _ = try await rpc("jarvis_warm", [:], timeout: 10) }
            catch { if error.localizedDescription.lowercased().contains("unknown rpc") { jarvisWarmUnsupported = true } }
        }
    }

    /// Eine Frage an Jarvis (`ask`) mit Empfangsbestätigung. `params` trägt `ack: true` (`JarvisDocs.askParams`):
    /// Das Gateway meldet sofort `received`, später `taken`, beide kommen über `onStatus`. Bestätigt das Gateway den
    /// Empfang (`askAck`) und kommt trotz stehender Verbindung `JarvisDelivery.retryEvery` Sekunden lang nichts,
    /// ist die Verbindung tot (Funkloch, Netzwechsel): Die App verbindet neu, dieser Aufruf endet mit einem Fehler,
    /// und der Postausgang schickt die Nachricht unter derselben Kennung noch einmal.
    func askJarvis(_ params: [String: JSON], onProgress: (@Sendable (String) -> Void)? = nil,
                   onStatus: (@Sendable (JSON) -> Void)? = nil) async throws -> JSON {
        let heard = HeardFlag()
        let watch = Task { @MainActor [weak self] in
            var quiet = 0.0
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, !Task.isCancelled, !heard.value else { return }
                // die Zeit zählt erst, wenn die Verbindung steht (vorher wartet `rpc` selbst auf sie)
                quiet = self.isConnected ? quiet + 1 : 0
                if JarvisDelivery.silent(acks: self.askAck, heard: heard.value, quiet: quiet) {
                    UsageRecorder.shared.record("jarvis", "keine bestätigung: neu verbinden")
                    self.reconnect()
                    return
                }
            }
        }
        defer { watch.cancel() }
        return try await rpc("ask", .object(params), timeout: 300,
                             onProgress: { d in heard.set(); onProgress?(d) },
                             onStatus: { o in heard.set(); onStatus?(o) })
    }

    /// Die rohe Antwort von `jarvis_context`: Füllstand (`JarvisContext.status`) oder, wenn der Chief das Gespräch führt,
    /// sein Name mit der Ablösung auf Zuruf (`JarvisContext.lead`). nil ohne Verbindung oder ohne Antwort.
    func jarvisInfo() async -> JSON? {
        guard state == .connected else { return nil }
        return try? await rpc("jarvis_context", [:], timeout: 10)
    }

    /// Der PC beginnt für Jarvis ein neues Gespräch (RPC `jarvis_reset`). Führt der Chief das Gespräch, bittet das
    /// Gateway ihn damit um die Ablösung; die Antwort (`lead`, `asked`) sagt, was geschehen ist.
    @discardableResult
    func jarvisReset() async throws -> JSON {
        try await rpc("jarvis_reset", [:], timeout: 30)
    }

    /// "Erkennung korrigieren": adds a term, or the correction "heard => meant", then reloads the vocabulary.
    func teachVocab(heard: String, meant: String, into voice: VoiceIO) async throws {
        var p: [String: JSON] = ["meant": .string(meant.trimmingCharacters(in: .whitespacesAndNewlines))]
        let h = heard.trimmingCharacters(in: .whitespacesAndNewlines)
        if !h.isEmpty { p["heard"] = .string(h) }
        _ = try await rpc("voice_vocab_add", .object(p), timeout: 15)
        await loadVocab(into: voice)
    }

    /// Latency of a voice turn to the Desktop (rpc `voice_timing`); failures and old gateways are ignored.
    func sendVoiceTiming(trigger: String, stages: [String: Int]) {
        guard state == .connected else { return }
        let st = JSON.object(stages.mapValues { JSON.number(Double($0)) })
        Task { _ = try? await rpc("voice_timing", ["trigger": .string(trigger), "stt": "device", "stages": st], timeout: 10) }
    }
}

/// Hat ein laufendes `ask` schon etwas vom Gateway gehört (Bestätigung oder ein Stück Antwort)? Gesetzt aus den
/// Rückrufen der Verbindung, gelesen von der Wache in `askJarvis`.
final class HeardFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var heard = false
    var value: Bool { lock.lock(); defer { lock.unlock() }; return heard }
    func set() { lock.lock(); heard = true; lock.unlock() }
}
