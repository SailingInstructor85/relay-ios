import AVFoundation
import RelayCore
import SwiftUI

/// Nimmt ein kurzes Raumvideo ohne Ton auf. Weißabgleich und Belichtung stehen während der Aufnahme fest: Sonst gleicht
/// die Kamera genau die Farbwechsel der Lampen aus, die das Video zeigen soll.
struct RoomFilmView: View {
    /// Datei, Beginn (Unixzeit des iPhones) und Dauer; ohne Datei: abgebrochen.
    let done: (URL?, Double, Double) -> Void
    @StateObject private var film = RoomFilm()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            FilmPreview(film: film).ignoresSafeArea()
            VStack {
                HStack {
                    Button("Abbrechen") { film.cancel(); done(nil, 0, 0) }
                        .padding(10).background(.black.opacity(0.5), in: Capsule())
                    Spacer()
                }
                Spacer()
                Text(film.message).multilineTextAlignment(.center)
                    .padding(10).background(.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
                Button { film.toggle() } label: {
                    Image(systemName: film.recording ? "stop.circle.fill" : "record.circle").font(.system(size: 68)).foregroundStyle(.red)
                }
                .disabled(!film.ready)
                .accessibilityLabel(film.recording ? "Aufnahme beenden" : "Aufnahme starten")
                .padding(.bottom, 24)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
        }
        .task { await film.start() }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { film.cancel(); UIApplication.shared.isIdleTimerDisabled = false }
        .onChange(of: film.result) { _, r in if let r { done(r.url, r.start, r.duration) } }
    }
}

private struct FilmPreview: UIViewRepresentable {
    let film: RoomFilm

    final class Surface: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> Surface {
        let v = Surface()
        v.preview.session = film.session
        v.preview.videoGravity = .resizeAspect
        film.attach(v.preview)
        return v
    }

    func updateUIView(_ v: Surface, context: Context) {}
}

final class RoomFilm: NSObject, ObservableObject, AVCaptureFileOutputRecordingDelegate, @unchecked Sendable {
    struct Result: Equatable { let url: URL; let start: Double; let duration: Double }

    let session = AVCaptureSession()
    @Published var ready = false
    @Published var recording = false
    @Published var message = "Kamera startet …"
    @Published var result: Result?

    private let output = AVCaptureMovieFileOutput()
    /// Einrichten, Starten und Stoppen der Kamera blockiert und läuft deshalb neben der Oberfläche.
    private let queue = DispatchQueue(label: "relay.raumvideo")
    private var device: AVCaptureDevice?
    private var rotation: AVCaptureDevice.RotationCoordinator?
    private var watch: NSKeyValueObservation?
    private weak var preview: AVCaptureVideoPreviewLayer?
    private var began = 0.0
    private var cancelled = false
    private var ticker: Timer?

    @MainActor func attach(_ layer: AVCaptureVideoPreviewLayer) { preview = layer; follow() }

    @MainActor func start() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else {
            message = "Relay darf die Kamera nicht nutzen. Das lässt sich in den iOS-Einstellungen unter Relay ändern."
            return
        }
        // Der Ultraweitwinkel bekommt Bildschirm und Lampen am ehesten zusammen ins Bild.
        guard let camera = AVCaptureDevice.default(.builtInUltraWideCamera, for: .video, position: .back)
                ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
            message = "Keine Kamera gefunden."
            return
        }
        let ok = await withCheckedContinuation { (c: CheckedContinuation<Bool, Never>) in
            queue.async { c.resume(returning: self.configure(camera)) }
        }
        guard ok, !cancelled else { message = "Die Kamera ließ sich nicht starten."; return }
        device = camera
        follow()
        ready = true
        message = "Bildschirm und Lampen ins Bild nehmen, dann aufnehmen."
    }

    private func configure(_ camera: AVCaptureDevice) -> Bool {
        session.beginConfiguration()
        session.sessionPreset = .hd1280x720
        guard let input = try? AVCaptureDeviceInput(device: camera), session.canAddInput(input), session.canAddOutput(output) else {
            session.commitConfiguration()
            return false
        }
        session.addInput(input)
        session.addOutput(output)
        output.maxRecordedDuration = CMTime(seconds: Kino.maxVideoSeconds, preferredTimescale: 600)
        output.maxRecordedFileSize = Int64(Kino.maxVideoBytes)
        session.commitConfiguration()
        session.startRunning()
        return session.isRunning
    }

    /// Vorschau und Aufnahme drehen sich mit dem iPhone.
    @MainActor private func follow() {
        guard let device, let preview, rotation == nil else { return }
        let r = AVCaptureDevice.RotationCoordinator(device: device, previewLayer: preview)
        rotation = r
        watch = r.observe(\.videoRotationAngleForHorizonLevelPreview, options: [.initial, .new]) { [weak preview] r, _ in
            let angle = r.videoRotationAngleForHorizonLevelPreview
            DispatchQueue.main.async {
                if let c = preview?.connection, c.isVideoRotationAngleSupported(angle) { c.videoRotationAngle = angle }
            }
        }
    }

    @MainActor func toggle() {
        if recording { queue.async { self.output.stopRecording() }; return }
        guard ready else { return }
        ready = false
        let angle = rotation?.videoRotationAngleForHorizonLevelCapture ?? 90
        queue.async {
            self.lockColours()
            if let c = self.output.connection(with: .video), c.isVideoRotationAngleSupported(angle) { c.videoRotationAngle = angle }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("raumvideo-\(UUID().uuidString).mov")
            self.output.startRecording(to: url, recordingDelegate: self)
        }
    }

    private func lockColours() {
        guard let device, (try? device.lockForConfiguration()) != nil else { return }
        if device.isLockingWhiteBalanceWithCustomDeviceGainsSupported {
            // Fester Weißton (5000 K), damit Videos untereinander vergleichbar sind.
            var g = device.deviceWhiteBalanceGains(for: .init(temperature: 5000, tint: 0))
            let top = device.maxWhiteBalanceGain
            g.redGain = min(max(g.redGain, 1), top); g.greenGain = min(max(g.greenGain, 1), top); g.blueGain = min(max(g.blueGain, 1), top)
            device.setWhiteBalanceModeLocked(with: g, completionHandler: nil)
        } else if device.isWhiteBalanceModeSupported(.locked) { device.whiteBalanceMode = .locked }
        if device.isExposureModeSupported(.locked) { device.exposureMode = .locked }
        device.unlockForConfiguration()
    }

    @MainActor func cancel() {
        guard !cancelled, result == nil else { return }
        cancelled = true
        ticker?.invalidate()
        queue.async {
            if self.output.isRecording { self.output.stopRecording() }
            self.session.stopRunning()
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        let now = Date().timeIntervalSince1970
        DispatchQueue.main.async {
            self.began = now
            self.recording = true
            self.ready = true
            self.message = "Aufnahme läuft"
            self.ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                guard let self, self.recording else { return }
                self.message = "Aufnahme läuft, \(Int(Date().timeIntervalSince1970 - self.began)) von höchstens \(Int(Kino.maxVideoSeconds)) Sekunden"
            }
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo url: URL, from connections: [AVCaptureConnection], error: Error?) {
        // Erreicht die Aufnahme Höchstdauer oder Höchstgröße, meldet iOS einen Fehler, die Datei ist aber vollständig.
        let complete = error == nil || ((error as NSError?)?.userInfo[AVErrorRecordingSuccessfullyFinishedKey] as? Bool ?? false)
        let seconds = output.recordedDuration.seconds
        queue.async { self.session.stopRunning() }
        DispatchQueue.main.async {
            self.ticker?.invalidate()
            self.recording = false
            self.ready = false
            if self.cancelled || !complete || !seconds.isFinite || seconds < 1 {
                try? FileManager.default.removeItem(at: url)
                self.message = "Die Aufnahme ist nicht brauchbar. Bitte abbrechen und neu beginnen."
            } else {
                self.result = Result(url: url, start: self.began, duration: seconds)
            }
        }
    }
}
