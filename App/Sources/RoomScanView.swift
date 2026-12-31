import RelayCore
import SwiftUI
#if !targetEnvironment(simulator)
import ARKit
import RoomPlan
import SceneKit
#endif

/// Raumscan in zwei Schritten: erst erfasst RoomPlan Wände und Möbel, danach peilt man Fernseher und Lampen mit dem
/// Kreuz in der Bildmitte an. Beides läuft in derselben AR-Sitzung und damit im selben Koordinatensystem.
struct RoomScanView: View {
    let names: [String]
    /// Die Datei für den PC; nil: abgebrochen.
    let done: (Data?) -> Void

    static var supported: Bool {
        #if targetEnvironment(simulator)
        false
        #else
        RoomCaptureSession.isSupported && ARWorldTrackingConfiguration.supportsFrameSemantics(.sceneDepth)
        #endif
    }

    var body: some View {
        #if targetEnvironment(simulator)
        Button("Raumscan geht nur auf dem iPhone") { done(nil) }
        #else
        RoomScanFlow(names: names, done: done)
        #endif
    }
}

#if !targetEnvironment(simulator)
private struct RoomScanFlow: View {
    let names: [String]
    let done: (Data?) -> Void
    @StateObject private var scan = RoomScan()
    @State private var marks: [Kino.Mark] = []
    @State private var index = 0
    @State private var hint = ""

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if scan.phase == .walk {
                CaptureSurface(scan: scan).ignoresSafeArea()
            } else {
                MarkSurface(scan: scan).ignoresSafeArea()
                Image(systemName: "plus.viewfinder").font(.system(size: 54, weight: .light)).foregroundStyle(.white).shadow(radius: 3)
                    .accessibilityHidden(true)
            }
            VStack(spacing: 12) {
                HStack {
                    Button("Abbrechen") { scan.stop(); done(nil) }
                        .padding(10).background(.black.opacity(0.5), in: Capsule())
                    Spacer()
                }
                Spacer()
                controls
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16).padding(.bottom, 24)
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true; scan.begin() }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false; scan.stop() }
    }

    @ViewBuilder private var controls: some View {
        switch scan.phase {
        case .walk:
            Button("Raum ist erfasst") { scan.finishWalk() }.buttonStyle(RelayFilledButtonStyle())
        case .working:
            label("Der Raum wird berechnet …")
        case .failed(let text):
            label(text)
        case .mark:
            if index < names.count {
                label("\(index + 1) von \(names.count): Kreuz auf „\(names[index])“ halten" + (hint.isEmpty ? "" : "\n" + hint))
                HStack {
                    Button("Zurück") { index -= 1; marks.removeAll { $0.name == names[index] }; hint = "" }
                        .buttonStyle(RelayTonalButtonStyle()).disabled(index == 0)
                    Button("Überspringen") { index += 1; hint = "" }.buttonStyle(RelayTonalButtonStyle())
                    Button("Hier ist es") { mark() }.buttonStyle(RelayFilledButtonStyle())
                }
            } else {
                label("\(marks.count) von \(names.count) markiert.")
                HStack {
                    Button("Zurück") { index -= 1; marks.removeAll { $0.name == names[index] } }.buttonStyle(RelayTonalButtonStyle())
                    Button("An den PC senden") {
                        scan.stop()
                        done(Kino.scanFile(boxes: scan.boxes, marks: marks))
                    }
                    .buttonStyle(RelayFilledButtonStyle())
                }
            }
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).multilineTextAlignment(.center).padding(10)
            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 12))
    }

    private func mark() {
        guard let p = scan.aim() else {
            hint = "Kein Abstand messbar. Bitte näher herangehen (unter 5 Meter) und ruhig halten."
            return
        }
        marks.append(.init(name: names[index], position: p))
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        index += 1
        hint = ""
    }
}

@MainActor
private final class RoomScan: NSObject, ObservableObject {
    enum Phase: Equatable { case walk, working, mark, failed(String) }

    @Published var phase = Phase.walk
    private(set) var boxes: [Kino.Box] = []
    let ar = ARSession()
    private(set) lazy var capture: RoomCaptureView = {
        let v = RoomCaptureView(frame: .zero, arSession: ar)
        v.captureSession.delegate = self
        return v
    }()
    private var started = false
    private var stopped = false

    func begin() {
        guard !started else { return }
        started = true
        capture.captureSession.run(configuration: RoomCaptureSession.Configuration())
    }

    /// Beendet nur die Raumerfassung. Die AR-Sitzung läuft weiter, sonst passten die Marken nicht zum Raum.
    func finishWalk() {
        guard phase == .walk else { return }
        capture.captureSession.stop(pauseARSession: false)
        phase = .working
    }

    func stop() {
        guard !stopped else { return }
        stopped = true
        if phase == .walk { capture.captureSession.stop() }
        ar.pause()
    }

    fileprivate func build(_ data: CapturedRoomData, _ error: Error?) async {
        guard !stopped else { return }
        if let error { phase = .failed("Der Scan ist abgebrochen: \(error.localizedDescription)"); return }
        do {
            let room = try await RoomBuilder(options: [.beautifyObjects]).capturedRoom(from: data)
            guard !stopped else { return }
            boxes = Self.boxes(room)
            // Ohne Zurücksetzen: Ursprung und Ausrichtung bleiben die des Raumscans.
            let config = ARWorldTrackingConfiguration()
            config.frameSemantics = .sceneDepth
            ar.run(config)
            phase = .mark
        } catch {
            phase = .failed("Der Raum ließ sich nicht berechnen: \(error.localizedDescription)")
        }
    }

    /// Der Punkt unter dem Kreuz, gemessen mit dem LiDAR-Sensor.
    func aim() -> [Double]? {
        guard let frame = ar.currentFrame, let map = frame.sceneDepth?.depthMap, case .normal = frame.camera.trackingState else { return nil }
        CVPixelBufferLockBaseAddress(map, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(map, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(map) else { return nil }
        let w = CVPixelBufferGetWidth(map), h = CVPixelBufferGetHeight(map), row = CVPixelBufferGetBytesPerRow(map)
        guard w > 8, h > 8 else { return nil }
        var near: [Float] = []
        for y in (h / 2 - 2)...(h / 2 + 2) {
            let line = base.advanced(by: y * row).assumingMemoryBound(to: Float32.self)
            for x in (w / 2 - 2)...(w / 2 + 2) { near.append(line[x]) }
        }
        guard let d = Kino.median(near) else { return nil }
        return Kino.point(camera: Self.flat(frame.camera.transform), distance: d)
    }

    private static func flat(_ m: simd_float4x4) -> [Double] {
        let c = m.columns
        return [c.0, c.1, c.2, c.3].flatMap { [Double($0.x), Double($0.y), Double($0.z), Double($0.w)] }
    }

    private static func boxes(_ room: CapturedRoom) -> [Kino.Box] {
        func box(_ kind: String, _ size: simd_float3, _ t: simd_float4x4) -> Kino.Box {
            .init(kind: kind, size: [Double(size.x), Double(size.y), Double(size.z)], transform: flat(t))
        }
        let surfaces: [(String, [CapturedRoom.Surface])] = [("wall", room.walls), ("window", room.windows), ("door", room.doors), ("opening", room.openings)]
        return surfaces.flatMap { kind, list in list.map { box(kind, $0.dimensions, $0.transform) } }
            + room.objects.map { box(name($0.category), $0.dimensions, $0.transform) }
    }

    private static func name(_ c: CapturedRoom.Object.Category) -> String {
        switch c {
        case .television: return "television"
        case .sofa: return "sofa"
        case .table: return "table"
        case .bed: return "bed"
        case .storage: return "storage"
        case .fireplace: return "fireplace"
        case .stairs: return "stairs"
        case .chair: return "chair"
        default: return "other"
        }
    }
}

extension RoomScan: RoomCaptureSessionDelegate {
    nonisolated func captureSession(_ session: RoomCaptureSession, didEndWith data: CapturedRoomData, error: Error?) {
        Task { @MainActor in await self.build(data, error) }
    }
}

private struct CaptureSurface: UIViewRepresentable {
    let scan: RoomScan
    func makeUIView(context: Context) -> RoomCaptureView { scan.capture }
    func updateUIView(_ v: RoomCaptureView, context: Context) {}
}

private struct MarkSurface: UIViewRepresentable {
    let scan: RoomScan
    func makeUIView(context: Context) -> ARSCNView {
        let v = ARSCNView(frame: .zero)
        v.session = scan.ar
        return v
    }
    func updateUIView(_ v: ARSCNView, context: Context) {}
}
#endif
