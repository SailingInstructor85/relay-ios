import SwiftUI
import WebKit
import RelayCore

/// Eine SVG-Datei vom PC zum Ansehen: Die Datei wird geladen und daneben eine kleine Seite abgelegt, die sie als Bild
/// in voller Breite zeigt (`JarvisImages.svgPage`). So laufen Skripte aus der Datei nicht, und Diagramme mit fester
/// Größe passen sich der Breite an.
@MainActor
enum JarvisSvg {
    /// Die Seite auf dem iPhone und das Seitenverhältnis des Bilds. nil, wenn die Datei fehlt, zu groß ist oder sich
    /// nicht ablegen lässt.
    static func page(for ref: RemoteRef, zoom: Bool, limit: Int) async -> (URL, Double)? {
        if ref.size > limit { return nil }
        guard let file = try? await FileStore.shared.local(ref) else { return nil }
        return await page(forLocal: file, zoom: zoom, limit: limit)
    }

    /// Wie `page(for:)` für eine Datei, die schon auf dem iPhone liegt.
    static func page(forLocal file: URL, zoom: Bool, limit: Int) async -> (URL, Double)? {
        await Task.detached { () -> (URL, Double)? in
            guard let data = try? Data(contentsOf: file), !data.isEmpty, data.count <= limit else { return nil }
            let ratio = JarvisImages.svgAspect(String(decoding: data.prefix(8000), as: UTF8.self)) ?? JarvisImages.fallbackAspect
            let page = file.deletingLastPathComponent().appendingPathComponent(zoom ? ".svg-zoom.html" : ".svg-view.html")
            let html = JarvisImages.svgPage(fileName: file.lastPathComponent, zoom: zoom)
            do { try html.write(to: page, atomically: true, encoding: .utf8) } catch { return nil }
            return (page, ratio)
        }.value
    }
}

/// Zeigt die Seite aus `JarvisSvg.page`. Ohne JavaScript, nichts wird aus dem Netz geladen außer dem, was die
/// SVG-Datei als Bild selbst darf (in einem `<img>` lädt sie nichts nach).
struct SvgWebView: UIViewRepresentable {
    let page: URL
    var zoom = false

    final class Coordinator { var loaded: URL? }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = false
        config.websiteDataStore = .nonPersistent()
        let v = WKWebView(frame: .zero, configuration: config)
        v.isOpaque = true
        v.backgroundColor = .white
        v.scrollView.backgroundColor = .white
        v.scrollView.isScrollEnabled = zoom
        v.scrollView.bounces = zoom
        v.allowsLinkPreview = false
        return v
    }

    func updateUIView(_ v: WKWebView, context: Context) {
        guard context.coordinator.loaded != page else { return }
        context.coordinator.loaded = page
        v.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
    }
}

/// Eine SVG-Datei in der Dateiansicht: als Bild mit Zoom (zwei Finger), auf Wunsch der Quelltext.
struct SvgFileBody: View {
    let url: URL
    @State private var page: URL?
    @State private var source = false
    @State private var failed = false

    var body: some View {
        Group {
            if source || failed {
                TextFileBody(url: url)
            } else if let page {
                SvgWebView(page: page, zoom: true).ignoresSafeArea(edges: .bottom)
                    .accessibilityIdentifier("svgImage")
            } else {
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if !failed {
                    Button { source.toggle() } label: {
                        Image(systemName: source ? "photo" : "chevron.left.forwardslash.chevron.right")
                    }
                    .accessibilityLabel(source ? "Als Bild zeigen" : "Quelltext zeigen")
                }
            }
        }
        .task(id: url) {
            if let (p, _) = await JarvisSvg.page(forLocal: url, zoom: true, limit: JarvisImages.maxSvgBytes) { page = p } else { failed = true }
        }
    }
}
