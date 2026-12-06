import SwiftUI
import RelayCore

/// The notices of the last two weeks, kept on the phone (JSON file in Application Support).
@MainActor
final class NoticeStore: ObservableObject {
    static let shared = NoticeStore()
    @Published private(set) var items: [Notice] = []

    private static var url: URL? {
        try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("notices.json")
    }

    private init() {
        if let u = Self.url, let d = try? Data(contentsOf: u), let t = String(data: d, encoding: .utf8) { items = NoticeLogic.decode(t) }
    }

    func add(_ n: Notice) {
        items = NoticeLogic.merge(items, n, now: Date().timeIntervalSince1970)
        if let u = Self.url, let d = NoticeLogic.encode(items).data(using: .utf8) { try? d.write(to: u, options: .atomic) }
    }

    func get(_ ref: String) -> Notice? { items.first { $0.ref == ref } }

    /// `rueckfrage_resolved` oder der Abgleich nach dem Verbinden: die Rückfrage ist am PC oder auf einem anderen Gerät
    /// beantwortet. Alle Hinweise mit diesem Tag gehen zu, die Mitteilung dazu verschwindet.
    func resolve(tag: String, answer: String) {
        apply(Rueckfrage.resolve(items, tag: tag, answer: answer), tags: [tag])
    }

    /// Abgleich mit dem Stand am PC (Antwort von `rueckfrage_status`).
    func reconcile(status: JSON) {
        apply(Rueckfrage.reconcile(items, status: status), tags: Rueckfrage.closures(status: status).map(\.tag))
    }

    private func apply(_ r: (list: [Notice], changed: [String]), tags: [String]) {
        guard !r.changed.isEmpty else { return }
        items = r.list
        if let u = Self.url, let d = NoticeLogic.encode(items).data(using: .utf8) { try? d.write(to: u, options: .atomic) }
        // die Mitteilung hängt am Tag, wie ihn der Hinweis trägt
        let slots = r.list.filter { r.changed.contains($0.ref) }.map { NoticeLogic.slot(tag: $0.tag, seq: 0) }
        Notifier.remove(Array(Set(slots + tags.map { NoticeLogic.slot(tag: $0, seq: 0) })))
    }

    /// The answer that reached the Desktop, kept with the notice.
    func setAnswer(ref: String, _ answer: String) {
        guard let i = items.firstIndex(where: { $0.ref == ref }) else { return }
        items[i].answer = answer
        if let u = Self.url, let d = NoticeLogic.encode(items).data(using: .utf8) { try? d.write(to: u, options: .atomic) }
    }
}

/// One notice in full (links as buttons), or the list alone. Below the notice: the earlier ones.
struct NoticeView: View {
    var ref: String?
    var onOpen: (String) -> Void
    var onGo: (NoticeLogic.Goto) -> Void
    /// Öffnet den Sprachmodus (offene Rückfragen vorlesen und per Sprache beantworten).
    var onDrive: () -> Void = {}
    @ObservedObject private var store = NoticeStore.shared
    @Environment(\.openURL) private var openURL
    @State private var answer = ""
    @State private var answering = false
    @State private var answerError: String?
    /// Angehängte Fotos und Dokumente: Sie gehen mit der Antwort an den PC.
    @State private var docs: [JarvisDoc] = []
    @FocusState private var answerFocused: Bool
    @State private var confirmDismiss = false
    @ObservedObject private var reader = SpeechOut.shared

    private func when(_ ts: Double) -> String {
        Date(timeIntervalSince1970: ts).formatted(date: .abbreviated, time: .shortened)
    }

    var body: some View {
        let n = ref.flatMap { store.get($0) }
        let earlier = store.items.filter { $0.ref != ref }
        List {
            if ref == nil { driveSection }
            if ref != nil, n == nil {
                Text("Dieser Hinweis ist nicht mehr auf dem iPhone (Relay behält sie \(NoticeLogic.keepDays) Tage).").foregroundStyle(.secondary)
            }
            if let n {
                let q = Rueckfrage.question(n)
                Section {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(n.title.isEmpty ? (q.map(Rueckfrage.title) ?? "Relay") : n.title).font(.title3.weight(.semibold)).textSelection(.enabled)
                        Text([n.source, when(n.ts)].filter { !$0.isEmpty }.joined(separator: " · ")).font(.caption).foregroundStyle(.secondary)
                    }
                    ForEach(Array(NoticeLogic.lines(n.text).enumerated()), id: \.offset) { _, l in
                        if l.links.isEmpty {
                            if !l.text.isEmpty { Text(l.text).textSelection(.enabled) }
                        } else {
                            VStack(alignment: .leading, spacing: 4) {
                                if !l.text.isEmpty { Text(l.text).textSelection(.enabled) }
                                ForEach(l.links, id: \.self) { u in linkButton(u) }
                            }
                        }
                    }
                    let go = NoticeLogic.goto(n)
                    if go != .none {
                        Button(goLabel(go)) { onGo(go) }.buttonStyle(.bordered)
                    }
                }
                if let q, q.wantsAnswer { answerSection(n, q) }
            }
            if !earlier.isEmpty {
                Section(n != nil || ref != nil ? "Früher" : "Hinweise") {
                    ForEach(earlier.prefix(60)) { e in
                        Button { onOpen(e.ref) } label: {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(e.title.isEmpty ? (e.source.isEmpty ? "Relay" : e.source) : e.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                                    Text(e.text.split(separator: "\n").first.map(String.init) ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(2)
                                }
                                Spacer()
                                Text(when(e.ts)).font(.caption2).foregroundStyle(.secondary)
                            }
                        }.foregroundStyle(.primary)
                    }
                }
            } else if ref == nil {
                Text("Keine Hinweise in den letzten \(NoticeLogic.keepDays) Tagen.").foregroundStyle(.secondary)
            }
        }
        .keyboardHideBar()
        .navigationTitle(ref == nil ? "Hinweise" : (n?.source.isEmpty == false ? n!.source : "Hinweis"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if let n { ToolbarItem(placement: .topBarTrailing) { readMenu(n, Rueckfrage.question(n)) } } }
        .onDisappear { reader.stop() }
    }

    /// Vorlesen des Hinweises über die Werkzeugleiste (Lautsprecher); bei einer Rückfrage dazu „Frage vorlesen“: nur Frage
    /// und Empfehlung, ohne Kontext. Bewusst nicht in der Liste, damit Antwortfeld und Knöpfe an ihrem Platz bleiben.
    private func readMenu(_ n: Notice, _ q: AgentQuestion?) -> some View {
        Menu {
            Button { reader.speak(n.text) } label: { Label("Vorlesen", systemImage: "speaker.wave.2") }
            if let q, q.wantsAnswer {
                Button { reader.speak(ReadAloud.spoken(q)) } label: { Label("Frage vorlesen", systemImage: "questionmark.bubble") }
            }
            if reader.speaking {
                Button { reader.stop() } label: { Label("Vorlesen beenden", systemImage: "speaker.slash") }
            }
        } label: { Image(systemName: reader.speaking ? "speaker.wave.2.fill" : "speaker.wave.2") }
        .accessibilityLabel("Vorlesen")
    }

    /// Ganz oben in der Liste (nicht am Ende, sonst ist der Knopf bei vielen Hinweisen außer Sicht).
    @ViewBuilder private var driveSection: some View {
        let open = DriveQueue.open(store.items).count
        Section {
            Button(action: onDrive) {
                HStack {
                    Label("Sprachmodus", systemImage: "car").font(.headline)
                    Spacer()
                    Text(open == 0 ? "keine offen" : (open == 1 ? "1 Rückfrage" : "\(open) Rückfragen")).foregroundStyle(.secondary)
                }
            }
            .accessibilityIdentifier("openDrive")
        } footer: {
            Text("Liest offene Rückfragen vor, du antwortest per Sprache. Die Antwort wird vorgelesen und geht erst nach „senden“ raus.")
        }
    }

    /// An agent's question: the answer goes back to the Desktop (`rueckfrage`); "Ja" takes the recommendation.
    @ViewBuilder private func answerSection(_ n: Notice, _ q: AgentQuestion) -> some View {
        Section("Antwort") {
            if let a = n.answer {
                Label(Rueckfrage.answeredLabel(a), systemImage: "checkmark.circle").foregroundStyle(.secondary)
                // die eigene Antwort kam zu spät: kein Fehler, sondern was schon gilt
                if let e = answerError { Text(e).font(.footnote).foregroundStyle(.secondary) }
            } else {
                // Büroklammer links, Mikrofon rechts am Feld wie im Jarvis-Chat (Kennungen questionAttach, questionAnswer, questionMic)
                AnswerComposer(placeholder: "Antwort an \(q.agent)", text: $answer, docs: $docs, error: $answerError, focused: $answerFocused,
                               prefix: "question", screen: "hinweis", draftKey: Drafts.question(n.ref))
                    .disabled(answering)
                HStack(spacing: 10) {
                    if let quick = Rueckfrage.quickAnswer(q) {
                        Button("Ja (Empfehlung)") { Task { await send(n.ref, quick) } }.buttonStyle(.borderedProminent)
                    }
                    Button("Antworten") { Task { await send(n.ref, answer) } }.buttonStyle(.bordered)
                        .disabled(!Rueckfrage.canAnswer(text: answer, docs: docs.count))
                    if answering { ProgressView().controlSize(.small) }
                    Spacer(minLength: 4)
                    // schließt die Rückfrage ohne Antwort (nach Nachfrage); bewusst klein und abgesetzt
                    Button(Rueckfrage.dismissLabel) { confirmDismiss = true }.buttonStyle(.borderless).font(.footnote)
                        .accessibilityIdentifier("questionDismiss")
                }.disabled(answering)
                .confirmationDialog(Rueckfrage.dismissTitle, isPresented: $confirmDismiss, titleVisibility: .visible) {
                    Button(Rueckfrage.dismissConfirm, role: .destructive) { Task { await send(n.ref, Rueckfrage.dismissed, withDocs: false) } }
                    Button("Abbrechen", role: .cancel) {}
                } message: { Text(Rueckfrage.dismissNote(agent: q.agent)) }
                if let e = answerError { Text(e).font(.footnote).foregroundStyle(.red) }
                Button(action: onDrive) { Label("Im Sprachmodus beantworten", systemImage: "car") }
                    .buttonStyle(.borderless).accessibilityIdentifier("answerByVoice")
            }
        }
    }

    /// Anhänge gehen zuerst an den PC, ihre Pfade stehen dann am Ende der Antwort (`Rueckfrage.answerBody`). Scheitert
    /// die Antwort danach, steht sie mit den Pfaden im Feld und nichts wird doppelt hochgeladen.
    /// `withDocs: false`: „Erledigt“ schließt die Rückfrage ohne Antwort, Anhänge gehen dabei nicht mit.
    private func send(_ ref: String, _ text: String, withDocs: Bool = true) async {
        answering = true
        defer { answering = false }
        var body = text
        let batch = withDocs ? docs : []
        if !batch.isEmpty {
            do {
                let paths = try await DocIntake.upload(batch, model: AppModel.shared) { _ in }
                body = Rueckfrage.answerBody(text, paths: paths)
                batch.forEach { $0.discard() }
                docs.removeAll { d in batch.contains { $0.id == d.id } }
                answer = body
            } catch {
                answerError = "Anhang nicht hochgeladen: \(error.localizedDescription)"
                return
            }
        }
        answerError = await AppModel.shared.answerQuestion(ref: ref, text: body)
        if answerError == nil { answer = "" }
    }

    private func goLabel(_ g: NoticeLogic.Goto) -> String {
        switch g {
        case .accounts: return "Nutzung und Limits"
        case .sessions: return "Alle Sitzungen"
        case .jarvis: return "Jarvis öffnen"
        case .none: return ""
        }
    }

    @ViewBuilder private func linkButton(_ url: String) -> some View {
        if let u = URL(string: url) {
            Button { openURL(u) } label: { Label("Öffnen: \(NoticeLogic.host(url))", systemImage: "arrow.up.right.square") }
                .buttonStyle(.borderless)
        }
    }
}
