import SwiftUI
import WebKit
import RelayCore

/// Eine Seite fürs Pop-up im Jarvis-Chat (`JarvisWeb`): eine https-Adresse oder eine HTML-Datei vom PC.
struct JarvisWebTarget: Identifiable {
    let id = UUID()
    let page: JarvisWeb.Page
    /// Bei einer Datei vom PC: was der PC zu ihr gesagt hat (Größe, Änderungszeit), falls schon bekannt.
    var ref: RemoteRef?
}

/// Webseiten aus Jarvis-Antworten öffnen sich hier, in einem Blatt innerhalb von Relay (Martin, 20.12.2026): Web-Ansicht
/// mit JavaScript, „Schließen“, „In Safari öffnen“ für Seiten aus dem Netz, „Teilen“ für eine Datei vom PC. Eine
/// HTML-Datei vom PC lädt mit ihren Bildern, Stilen und Skripten aus demselben Ordner (`PCFileHandler`).
@MainActor
struct JarvisWebSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var web: JarvisWebModel
    @State private var shareFile: URL?

    init(target: JarvisWebTarget) {
        _web = StateObject(wrappedValue: JarvisWebModel(target: target))
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                JarvisWebBody(model: web).ignoresSafeArea(edges: .bottom)
                if let problem = web.error {
                    VStack(spacing: 12) {
                        Image(systemName: "exclamationmark.triangle").font(.largeTitle).foregroundStyle(.orange)
                        Text(problem).multilineTextAlignment(.center).textSelection(.enabled)
                        Button("Noch einmal") { web.reload() }.buttonStyle(.bordered)
                        if let url = web.safariURL {
                            Button("In Safari öffnen") { UIApplication.shared.open(url) }.buttonStyle(.bordered)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemBackground))
                } else if web.loading {
                    ProgressView().padding(8).background(.thinMaterial, in: Capsule()).padding(.top, 8)
                }
            }
            .navigationTitle(web.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Schließen") { dismiss() } }
                ToolbarItemGroup(placement: .primaryAction) {
                    if web.canGoBack {
                        Button { web.back() } label: { Image(systemName: "chevron.backward") }
                            .accessibilityLabel("Seite zurück")
                    }
                    Button { web.reload() } label: { Image(systemName: "arrow.clockwise") }
                        .accessibilityLabel("Neu laden")
                    if let url = web.safariURL {
                        Button { UIApplication.shared.open(url) } label: { Image(systemName: "safari") }
                            .accessibilityLabel("In Safari öffnen")
                            .accessibilityIdentifier("jarvisWebSafari")
                    } else if let shareFile {
                        ShareLink(item: shareFile) { Image(systemName: "square.and.arrow.up") }
                    }
                }
            }
        }
        .task { shareFile = await web.localFile() }
    }
}

/// Die Web-Ansicht des Blatts; sie gehört dem `JarvisWebModel`, damit die Knöpfe sie steuern können.
struct JarvisWebBody: UIViewRepresentable {
    let model: JarvisWebModel
    func makeUIView(context: Context) -> WKWebView { model.makeView() }
    func updateUIView(_ v: WKWebView, context: Context) {}
}

@MainActor
final class JarvisWebModel: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
    @Published var title: String
    @Published var loading = true
    @Published var canGoBack = false
    @Published var error: String?
    @Published private var current: URL?

    let target: JarvisWebTarget
    private var webView: WKWebView?
    private var handler: PCFileHandler?

    init(target: JarvisWebTarget) {
        self.target = target
        self.title = JarvisWeb.title(target.page)
        super.init()
    }

    /// Die Adresse für „In Safari öffnen“: die gerade gezeigte Seite aus dem Netz. nil bei einer Datei vom PC (die
    /// kennt Safari nicht).
    var safariURL: URL? {
        guard case .web(let start) = target.page else { return nil }
        if let c = current, c.scheme?.lowercased() == "https" { return c }
        return Self.url(start)
    }

    /// Die HTML-Datei vom PC auf dem iPhone, zum Teilen. nil bei einer Seite aus dem Netz oder wenn sie sich nicht laden lässt.
    func localFile() async -> URL? {
        guard case .local(let path) = target.page else { return nil }
        if let ref = target.ref, let file = try? await FileStore.shared.local(ref) { return file }
        guard let ref = try? await FileStore.shared.info(path) else { return nil }
        return try? await FileStore.shared.local(ref)
    }

    func makeView() -> WKWebView {
        if let webView { return webView }
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.allowsInlineMediaPlayback = true
        if case .local(let path) = target.page {
            let h = PCFileHandler(page: path, ref: target.ref)
            handler = h
            config.setURLSchemeHandler(h, forURLScheme: JarvisWeb.scheme)
        }
        let v = WKWebView(frame: .zero, configuration: config)
        v.navigationDelegate = self
        v.uiDelegate = self
        v.allowsBackForwardNavigationGestures = true
        v.accessibilityIdentifier = "jarvisWeb"
        webView = v
        loadStart()
        return v
    }

    private static func url(_ s: String) -> URL? {
        URL(string: s) ?? s.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed).flatMap { URL(string: $0) }
    }

    private func loadStart() {
        let address: String
        switch target.page {
        case .web(let u): address = u
        case .local(let p): address = JarvisWeb.localURL(p)
        }
        guard let url = Self.url(address) else {
            loading = false
            error = "Die Adresse lässt sich nicht öffnen."
            return
        }
        error = nil
        loading = true
        webView?.load(URLRequest(url: url))
    }

    func reload() {
        error = nil
        // nach einem Fehler beim ersten Laden gibt es noch keine Seite, die sich neu laden ließe
        if let v = webView, v.url != nil { loading = true; v.reload() } else { loadStart() }
    }

    func back() { webView?.goBack() }

    private func refresh(_ v: WKWebView) {
        canGoBack = v.canGoBack
        current = v.url
        if let t = v.title?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty { title = t }
    }

    private func failed(_ v: WKWebView, _ e: Error) {
        loading = false
        refresh(v)
        let ns = e as NSError
        // abgebrochen (neue Seite gewählt) oder von der App selbst angehalten (Link ging ans System): kein Fehler
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        if ns.domain == "WebKitErrorDomain" && ns.code == 102 { return }
        error = e.localizedDescription
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .cancel }
        if JarvisWeb.staysInside(url.absoluteString) { return .allow }
        // mailto:, tel:, App-Links und http ohne s: ans System, aber nur nach einem Tipp in der Seite selbst
        let main = navigationAction.targetFrame?.isMainFrame ?? true
        if main && navigationAction.navigationType == .linkActivated { _ = await UIApplication.shared.open(url) }
        return .cancel
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loading = true
        error = nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) { refresh(webView) }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
        refresh(webView)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { failed(webView, error) }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { failed(webView, error) }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { reload() }

    // MARK: WKUIDelegate

    /// Ein Link, der ein neues Fenster will (`target="_blank"`), öffnet sich im selben Blatt.
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil { webView.load(navigationAction.request) }
        return nil
    }
}

/// Gibt der Web-Ansicht die Dateien einer HTML-Seite vom PC (Schema `relay-pc`): die Seite selbst und alles, was sie
/// aus ihrem Ordner oder darunter nachlädt. Welche Datei erlaubt ist, entscheidet `JarvisWeb.resource`; das Gateway
/// prüft jeden Abruf noch einmal selbst. Jede Datei kommt über `FileStore` (Zwischenspeicher auf dem iPhone).
@MainActor
final class PCFileHandler: NSObject, WKURLSchemeHandler {
    private let page: String
    private var known: [String: RemoteRef] = [:]
    /// Laufende Anfragen. Eine angehaltene Anfrage darf keine Antwort mehr bekommen (WebKit bricht sonst ab).
    private var active = Set<ObjectIdentifier>()

    init(page: String, ref: RemoteRef?) {
        self.page = page
        super.init()
        if let ref { known[page] = ref }
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        let key = ObjectIdentifier(urlSchemeTask)
        active.insert(key)
        guard let url = urlSchemeTask.request.url, let path = JarvisWeb.resource(url.absoluteString, page: page) else {
            fail(urlSchemeTask, key, URLError(.noPermissionsToReadFile))
            return
        }
        Task { @MainActor in
            do {
                var ref = self.known[path]
                // mit Verbindung den Stand am PC nachfragen (die Seite kann neu erzeugt sein); ohne gilt, was bekannt ist
                if AppModel.shared.state == .connected, let fresh = try? await FileStore.shared.info(path) {
                    ref = fresh
                    self.known[path] = fresh
                }
                guard let ref else { throw URLError(.fileDoesNotExist) }
                let file = try await FileStore.shared.local(ref)
                let data = try await Task.detached { try Data(contentsOf: file) }.value
                guard self.active.remove(key) != nil else { return }
                let mime = JarvisWeb.mime(path)
                let response = URLResponse(url: url, mimeType: mime, expectedContentLength: data.count,
                                           textEncodingName: JarvisWeb.isText(mime) ? "utf-8" : nil)
                urlSchemeTask.didReceive(response)
                urlSchemeTask.didReceive(data)
                urlSchemeTask.didFinish()
            } catch {
                self.fail(urlSchemeTask, key, error)
            }
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
        active.remove(ObjectIdentifier(urlSchemeTask))
    }

    private func fail(_ task: WKURLSchemeTask, _ key: ObjectIdentifier, _ error: Error) {
        guard active.remove(key) != nil else { return }
        task.didFailWithError(error)
    }
}
