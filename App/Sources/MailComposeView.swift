import SwiftUI
import RelayCore

// Antworten und Entwürfe im Posteingang. Gesendet wird nur über „Senden“ und danach „Jetzt senden“ im
// Bestätigungsblatt (Empfänger, Betreff, Text). Den Absender bestimmt der PC. Texte aus Mails und Entwürfen sind
// fremde Inhalte und stehen nur als reiner Text da.

/// Fehlertext einer Anfrage ans Gateway.
private func mailErrorText(_ error: Error) -> String {
    (error as? RelayError)?.message ?? error.localizedDescription
}

/// Ein Diktat für ein Textfeld: fragt die Berechtigung ab, lädt einmal das Vokabular und hört zu, bis Martin eine
/// Pause macht oder noch einmal tippt. Gibt den erkannten Text zurück (leer: nichts gehört) und eine Fehlermeldung.
@MainActor
private func mailDictate(_ voice: VoiceIO, model: AppModel, screen: String) async -> (text: String, error: String?) {
    if let msg = await voice.authorize() { return ("", msg) }
    if model.state == .connected { await model.loadVocab(into: voice) }
    UsageRecorder.shared.record(screen, "diktat gestartet", kind: "diktat")
    var heard = ""
    var failure: String?
    do { heard = try await voice.listen() } catch { failure = error.localizedDescription }
    voice.releaseAudio()  // Aufnahme vorbei: Musik anderer Apps läuft sofort weiter
    return (heard, failure)
}

/// Eine Zeile im Kopf einer Mail oder eines Entwurfs: Bezeichnung links, Wert rechts. Ohne Wert entfällt sie.
struct MailFieldRow: View {
    let label: String
    let value: String

    var body: some View {
        if !value.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(label).font(RelayFont.labelMedium).foregroundStyle(RelayColor.onSurfaceVariant)
                    .frame(width: 56, alignment: .leading)
                Text(verbatim: value).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurface)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

/// Das Textfeld für eine Antwort oder einen Entwurf.
private struct MailEditor: View {
    @Binding var text: String
    let placeholder: String
    let identifier: String

    var body: some View {
        TextEditor(text: $text)
            .font(RelayFont.bodyLarge)
            .foregroundStyle(RelayColor.onSurface)
            .scrollContentBackground(.hidden)
            .frame(minHeight: 220)
            .padding(8)
            .overlay(alignment: .topLeading) {
                if text.isEmpty {
                    Text(placeholder).font(RelayFont.bodyLarge).foregroundStyle(RelayColor.outline)
                        .padding(.horizontal, 13).padding(.vertical, 16)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .relayCard(border: true)
            .accessibilityIdentifier(identifier)
    }
}

/// Runder Mikrofonknopf für ein Diktat; während der Aufnahme rot mit Stopp-Symbol.
private struct MailMicButton: View {
    let listening: Bool
    let label: String
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: listening ? "stop.fill" : "mic.fill").font(.system(size: 16, weight: .medium))
                .foregroundStyle(listening ? RelayColor.onError : RelayColor.onSecondaryContainer)
                .frame(width: RelaySpace.barButton, height: RelaySpace.barButton)
                .background(listening ? RelayColor.error : RelayColor.secondaryContainer, in: Circle())
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(listening ? "Diktat beenden" : label)
        .accessibilityIdentifier(identifier)
    }
}

/// Das Bestätigungsblatt vor dem Senden: Absender, Empfänger, Betreff und der ganze Text. Erst „Jetzt senden“ löst
/// den Versand aus; „Abbrechen“ und Wegwischen senden nichts.
struct MailConfirmSheet: View {
    let confirm: MailConfirm
    let onSend: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        MailFieldRow(label: "Von", value: confirm.from)
                        MailFieldRow(label: "An", value: confirm.to.isEmpty ? MailCompose.noRecipient : confirm.to)
                        MailFieldRow(label: "Kopie", value: confirm.cc)
                        MailFieldRow(label: "Betreff", value: confirm.subject)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .relayCard()
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("mailConfirmHead")
                    Text(verbatim: confirm.text).font(RelayFont.bodyLarge).foregroundStyle(RelayColor.onSurface)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityIdentifier("mailConfirmText")
                    if confirm.quotesOriginal {
                        Text("Darunter hängt der PC die ursprüngliche Mail als Zitat an.")
                            .font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                    }
                    Text(MailCompose.confirmNote).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                }
                .padding(.horizontal, RelaySpace.page)
                .padding(.vertical, 12)
            }
            .navigationTitle(MailCompose.confirmTitle)
            .navigationBarTitleDisplayMode(.inline)
            .relayPage()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") { dismiss() }.accessibilityIdentifier("mailConfirmCancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Jetzt senden") { dismiss(); onSend() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("mailConfirmSend")
                }
            }
        }
    }
}

/// Ergebnis nach dem Senden oder Ablegen: ein Satz, dazu der Weg zurück. Die Knöpfe zum Senden sind dann weg, damit
/// nichts doppelt rausgeht.
private struct MailDoneCard: View {
    let text: String
    let warning: Bool
    let onBack: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: warning ? "exclamationmark.triangle" : "checkmark.circle")
                    .foregroundStyle(warning ? RelayColor.error : RelayColor.tertiary).accessibilityHidden(true)
                Text(verbatim: text).font(RelayFont.bodyLarge).foregroundStyle(RelayColor.onSurface)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button("Zurück", action: onBack).buttonStyle(RelayTonalButtonStyle()).accessibilityIdentifier("mailDoneBack")
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .relayCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mailDone")
    }
}

/// Angefangene Antworten je Mail, solange die App läuft: Wer versehentlich zurückgeht, findet seinen Text wieder.
@MainActor
private enum ReplyScratch {
    static var texts: [String: String] = [:]
}

/// Antwort auf eine Mail: Jarvis legt sofort einen Vorschlag vor, Martin bearbeitet ihn von Hand oder per Diktat, gibt
/// Jarvis Rückmeldung zum Überarbeiten, legt den Text als Entwurf ab oder schickt ihn über das Bestätigungsblatt ab.
struct MailReplyView: View {
    let mailID: String
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var voice = VoiceIO()
    @State private var mail: MailMessage?
    @State private var loadError: String?
    @State private var text = ""
    /// Jarvis arbeitet gerade an einem Vorschlag oder einer Überarbeitung.
    @State private var suggesting = false
    /// Kennung der laufenden Bitte an Jarvis; eine Antwort auf eine ältere Bitte wird verworfen.
    @State private var suggestRun = UUID()
    @State private var suggestError: String?
    /// Ein Vorschlag, der ankam, während schon eigener Text im Feld stand: einsetzen nur auf Tippen.
    @State private var waitingSuggestion: String?
    @State private var feedback = ""
    @State private var dictatingInto: Target?
    @State private var confirm: MailConfirm?
    @State private var working = false
    @State private var failure: MailCompose.Failure?
    @State private var done: String?

    private enum Target { case text, feedback }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let m = mail {
                    header(m)
                    if done == nil, !MailCompose.accountNote(mail: m).isEmpty {
                        Text(verbatim: MailCompose.accountNote(mail: m))
                            .font(RelayFont.labelSmall).foregroundStyle(RelayColor.onSurfaceVariant)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityIdentifier("replyAccountNote")
                    }
                    if let done {
                        MailDoneCard(text: done, warning: false) { dismiss() }
                    } else if let f = failure, f.maybeSent {
                        MailDoneCard(text: f.text, warning: true) { dismiss() }
                    } else {
                        suggestionLine
                        MailEditor(text: $text, placeholder: MailCompose.replyPlaceholder, identifier: "replyText")
                        if voice.listening, dictatingInto == .text, !voice.partial.isEmpty {
                            Text(verbatim: voice.partial).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurfaceVariant)
                        }
                        if let f = failure {
                            Text(verbatim: f.text).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.error)
                                .accessibilityIdentifier("replyError")
                        }
                        feedbackRow
                        Text("Unter deinem Text hängt der PC die ursprüngliche Mail als Zitat an.")
                            .font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                    }
                } else if let loadError {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Mail nicht geladen").font(RelayFont.titleLarge).foregroundStyle(RelayColor.onSurface)
                        Text(loadError).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.error)
                        Button("Erneut laden") { Task { await load() } }.buttonStyle(RelayTonalButtonStyle())
                    }
                } else {
                    HStack { Spacer(); ProgressView(); Spacer() }.padding(.top, 80)
                }
            }
            .padding(.horizontal, RelaySpace.page)
            .padding(.vertical, 12)
        }
        .keyboardHideBar()
        .safeAreaInset(edge: .bottom, spacing: 0) { if mail != nil, done == nil, !(failure?.maybeSent ?? false) { actionBar } }
        .navigationTitle("Antworten")
        .navigationBarTitleDisplayMode(.inline)
        .relayPage()
        .task(id: mailID) { await load() }
        .onAppear { UsageRecorder.shared.screen("mail-antwort") }
        .onDisappear {
            voice.stopListening()
            if done == nil { ReplyScratch.texts[mailID] = text } else { ReplyScratch.texts[mailID] = nil }
        }
        .sheet(item: $confirm) { c in
            MailConfirmSheet(confirm: c) { Task { await send() } }
        }
    }

    private func header(_ m: MailMessage) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            MailFieldRow(label: "An", value: m.from)
            MailFieldRow(label: "Betreff", value: MailCompose.replySubject(m.subject))
            MailFieldRow(label: "Von", value: m.replyFrom)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .relayCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("replyHead")
    }

    /// Stand des Vorschlags: Jarvis schreibt, ein Vorschlag wartet, oder es kam keiner.
    @ViewBuilder private var suggestionLine: some View {
        if suggesting {
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text(MailCompose.suggestionWaiting).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurfaceVariant)
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("replySuggesting")
        } else if let s = waitingSuggestion {
            HStack(spacing: 8) {
                Text("Jarvis hat einen Vorschlag.").font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurfaceVariant)
                Spacer(minLength: 0)
                Button("Einsetzen") { text = s; waitingSuggestion = nil }
                    .buttonStyle(RelayTonalButtonStyle()).accessibilityIdentifier("replyUseSuggestion")
            }
        } else if let e = suggestError {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: e).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Vorschlag holen") { Task { await suggest(feedback: nil) } }
                    .buttonStyle(RelayTonalButtonStyle()).accessibilityIdentifier("replySuggestRetry")
            }
        }
    }

    /// Rückmeldung an Jarvis: getippt oder diktiert, dann überarbeitet Jarvis den Text im Feld.
    private var feedbackRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Rückmeldung an Jarvis").font(RelayFont.labelMedium).foregroundStyle(RelayColor.onSurfaceVariant)
            HStack(spacing: 6) {
                TextField(MailCompose.feedbackPlaceholder, text: $feedback, axis: .vertical)
                    .font(RelayFont.bodyMedium)
                    .lineLimit(1...4)
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .background(RelayColor.surfaceContainerLow, in: RoundedRectangle(cornerRadius: RelayRadius.option, style: .continuous))
                    .accessibilityIdentifier("replyFeedback")
                MailMicButton(listening: voice.listening && dictatingInto == .feedback, label: "Rückmeldung diktieren",
                              identifier: "replyFeedbackMic") { Task { await dictate(.feedback) } }
                Button("Überarbeiten") { Task { await suggest(feedback: feedback) } }
                    .buttonStyle(RelayTonalButtonStyle())
                    .disabled(suggesting || feedback.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("replyRevise")
            }
            if voice.listening, dictatingInto == .feedback, !voice.partial.isEmpty {
                Text(verbatim: voice.partial).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
            }
        }
    }

    /// Leiste unten: diktieren, als Entwurf ablegen, senden. Sie bleibt über der Tastatur sichtbar.
    private var actionBar: some View {
        HStack(spacing: 8) {
            MailMicButton(listening: voice.listening && dictatingInto == .text, label: "Antwort diktieren",
                          identifier: "replyDictate") { Task { await dictate(.text) } }
            Spacer(minLength: 0)
            if working { ProgressView().controlSize(.small) }
            Button("Als Entwurf ablegen") { Task { await saveDraft() } }
                .buttonStyle(RelayTonalButtonStyle())
                .disabled(working || !MailCompose.usable(text))
                .accessibilityIdentifier("replySave")
            Button(MailCompose.sendButton) { openConfirm() }
                .buttonStyle(RelayFilledButtonStyle())
                .disabled(working || !MailCompose.usable(text))
                .accessibilityIdentifier("replySend")
        }
        .padding(.horizontal, RelaySpace.page).padding(.vertical, 8)
        .background(RelayColor.background)
    }

    private func load() async {
        guard mail == nil else { return }
        do {
            let r = try await model.rpc("inbox_mail", ["id": .string(mailID)], timeout: 60)
            guard let m = MailMessage.from(r) else { loadError = "Das Gateway hat keine Mail geliefert."; return }
            mail = m
            loadError = nil
            if let kept = ReplyScratch.texts[mailID], !kept.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                text = kept  // angefangene Antwort von vorhin: kein neuer Vorschlag darüber
            } else {
                await suggest(feedback: nil)
            }
        } catch {
            loadError = mailErrorText(error)
        }
    }

    /// Bittet Jarvis um einen Vorschlag (ohne `feedback`) oder um eine Überarbeitung des Texts im Feld. Die Bitte ist
    /// ein eigener Vorgang (`upload`), sie beantwortet nie eine offene Rückfrage. Jarvis sendet und speichert nichts.
    private func suggest(feedback fb: String?) async {
        guard let m = mail, !suggesting else { return }
        let run = UUID()
        suggestRun = run
        suggesting = true
        suggestError = nil
        waitingSuggestion = nil
        defer { if suggestRun == run { suggesting = false } }
        let before = text
        let revise = fb != nil && MailCompose.usable(before)
        let prompt = revise ? MailCompose.revisePrompt(mail: m, draft: before, feedback: fb ?? "")
                            : MailCompose.suggestPrompt(mail: m, hint: fb ?? "")
        UsageRecorder.shared.record("mail-antwort", revise ? "überarbeiten angefragt" : "vorschlag angefragt", length: prompt.count)
        var params = JarvisDocs.askParams(text: prompt, byVoice: false, upload: true)
        params["client_id"] = .string(run.uuidString)
        do {
            let r = try await model.askJarvis(params)
            guard suggestRun == run else { return }
            let s = MailCompose.cleanSuggestion(r.str("text"))
            guard !s.isEmpty else { suggestError = "Jarvis hat keinen Vorschlag geliefert."; return }
            // Nur einsetzen, wenn Martin den Text inzwischen nicht selbst geändert hat.
            if text == before { text = s; if fb != nil { feedback = "" } } else { waitingSuggestion = s }
            UsageRecorder.shared.record("mail-antwort", "vorschlag angekommen", length: s.count)
        } catch {
            guard suggestRun == run else { return }
            suggestError = "Kein Vorschlag von Jarvis: \(mailErrorText(error))"
        }
    }

    private func dictate(_ target: Target) async {
        if voice.listening { voice.stopListening(); return }
        guard dictatingInto == nil else { return }
        dictatingInto = target
        defer { dictatingInto = nil }
        let (heard, problem) = await mailDictate(voice, model: model, screen: "mail-antwort")
        if let problem { failure = MailCompose.Failure(text: problem, conflict: false, maybeSent: false) }
        guard !heard.isEmpty else { return }
        switch target {
        case .text: text = MailCompose.appendDictation(text, heard)
        case .feedback: feedback = MailCompose.appendDictation(feedback, heard)
        }
    }

    private func openConfirm() {
        guard let m = mail, MailCompose.usable(text) else { return }
        KeyboardWatch.hide()
        voice.stopListening()
        failure = nil
        confirm = MailCompose.confirmReply(mail: m, text: text)
    }

    /// Nur aus dem Bestätigungsblatt („Jetzt senden“) aufgerufen.
    private func send() async {
        guard !working, done == nil, MailCompose.usable(text) else { return }
        working = true
        defer { working = false }
        do {
            let r = MailSendResult.from(try await model.rpc("inbox_mail_send", .object(MailCompose.replyParams(mailID: mailID, text: text)), timeout: 360))
            UsageRecorder.shared.record("mail-antwort", r.sent ? "gesendet" : "nicht gesendet", length: text.count)
            if r.sent { done = r.note } else { failure = MailCompose.Failure(text: r.note, conflict: false, maybeSent: false) }
        } catch {
            failure = MailCompose.failure(mailErrorText(error), what: "Senden")
            UsageRecorder.shared.record("mail-antwort", failure?.maybeSent == true ? "senden unklar" : "senden fehlgeschlagen")
        }
    }

    private func saveDraft() async {
        guard !working, done == nil, MailCompose.usable(text) else { return }
        KeyboardWatch.hide()
        voice.stopListening()
        working = true
        failure = nil
        defer { working = false }
        do {
            _ = try await model.rpc("inbox_draft_save", .object(MailCompose.saveReplyParams(mailID: mailID, text: text)), timeout: 120)
            UsageRecorder.shared.record("mail-antwort", "als entwurf abgelegt", length: text.count)
            DraftsStore.shared.invalidate()
            done = "Als Entwurf abgelegt. Du findest ihn im Posteingang unter „Entwürfe“ und im Mailprogramm."
        } catch {
            failure = MailCompose.failure(mailErrorText(error), what: "Ablegen")
        }
    }
}

/// Die Entwürfe des Postfachs (rpc `inbox_drafts`), einmal geladen für die Karte im Posteingang und die Liste.
@MainActor
final class DraftsStore: ObservableObject {
    static let shared = DraftsStore()

    @Published private(set) var drafts: [MailDraftItem]?
    @Published private(set) var failure: String?
    @Published private(set) var loading = false
    private var loadedAt: Double = 0

    private init() {}

    func refresh(_ model: AppModel) async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            let r = try await model.rpc("inbox_drafts", [:], timeout: 90)
            drafts = MailDraftItem.list(r)
            failure = nil
            loadedAt = Date().timeIntervalSince1970
        } catch {
            let m = mailErrorText(error)
            failure = InboxText.isUnknownRpc(m) ? "Das Gateway auf dem PC zeigt noch keine Entwürfe." : "Entwürfe nicht geladen: \(m)"
        }
    }

    func refreshIfStale(_ model: AppModel) async {
        if drafts == nil || Date().timeIntervalSince1970 - loadedAt > 60 { await refresh(model) }
    }

    /// Ein Entwurf wurde gesendet, gespeichert, abgelegt oder verworfen: beim nächsten Blick neu laden.
    func invalidate() { loadedAt = 0 }

    /// Nimmt einen gesendeten oder verworfenen Entwurf sofort aus der Liste.
    func remove(_ id: String) {
        drafts = drafts?.filter { $0.id != id }
        loadedAt = 0
    }
}

/// Liste der Entwürfe. Ein Tipp öffnet den Entwurf zum Ansehen, Bearbeiten und Senden.
struct DraftsView: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject private var store = DraftsStore.shared
    @ObservedObject private var router = AppRouter.shared

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let list = store.drafts {
                    if let f = store.failure {
                        Text(verbatim: f).font(RelayFont.bodySmall).foregroundStyle(RelayColor.error)
                            .padding(.horizontal, RelaySpace.page).padding(.top, 8)
                    }
                    if list.isEmpty {
                        TabEmptyState(symbol: "doc.text", title: "Keine Entwürfe", text: MailCompose.noDrafts)
                            .padding(.top, 72)
                            .accessibilityElement(children: .contain)
                            .accessibilityIdentifier("draftsEmpty")
                    } else {
                        QuietLine(text: MailCompose.draftsSummary(list.count)).padding(.top, 10)
                        ForEach(list) { d in
                            Button { open(d) } label: { DraftRow(item: d) }.buttonStyle(.plain)
                        }
                    }
                } else if let f = store.failure {
                    VStack(spacing: 16) {
                        TabEmptyState(symbol: "doc.text", title: "Entwürfe nicht geladen", text: f)
                        Button(store.loading ? "Lädt …" : "Erneut laden") { Task { await store.refresh(model) } }
                            .buttonStyle(RelayTonalButtonStyle())
                            .disabled(store.loading)
                            .accessibilityIdentifier("draftsRetry")
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 72)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("draftsFailure")
                } else {
                    HStack { Spacer(); ProgressView(); Spacer() }.padding(.top, 96)
                }
            }
            .padding(.bottom, 16)
        }
        .refreshable { await store.refresh(model) }
        .navigationTitle(MailCompose.draftsTitle)
        .navigationBarTitleDisplayMode(.inline)
        .relayPage()
        .onAppear {
            UsageRecorder.shared.screen("entwürfe")
            Task { await store.refreshIfStale(model) }
        }
    }

    private func open(_ d: MailDraftItem) {
        UsageRecorder.shared.record("entwürfe", "entwurf geöffnet")
        router.push(.draft(d.id), in: router.tab)
    }
}

/// Eine Zeile der Entwurfsliste: Empfänger und Zeit, Betreff, unten das Konto.
struct DraftRow: View {
    let item: MailDraftItem

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "doc.text").font(.system(size: 17)).foregroundStyle(RelayColor.onSurfaceVariant)
                .frame(width: RelaySpace.avatar, height: RelaySpace.avatar)
                .background(RelayColor.surfaceContainerLow, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: item.who).font(RelayFont.titleSmall).foregroundStyle(RelayColor.onSurface).lineLimit(1)
                    Spacer(minLength: 4)
                    if item.ts > 0 {
                        Text(InboxText.when(item.ts)).font(RelayFont.labelMedium).monospacedDigit()
                            .foregroundStyle(RelayColor.onSurfaceVariant).lineLimit(1).layoutPriority(1)
                    }
                }
                Text(verbatim: item.headline).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurface).lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack(spacing: 6) {
                    if !item.account.isEmpty {
                        Text(verbatim: item.account).font(RelayFont.labelSmall).foregroundStyle(RelayColor.primary).lineLimit(1)
                    }
                    if !item.attachments.isEmpty {
                        Image(systemName: "paperclip").font(.system(size: 11)).foregroundStyle(RelayColor.onSurfaceVariant)
                            .accessibilityLabel("mit Anhang")
                    }
                }
            }
        }
        .padding(.horizontal, 8).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, RelaySpace.rowOuter)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("draftRow")
    }
}

/// Ein Entwurf (rpc `inbox_draft`): ansehen, Text bearbeiten (getippt oder diktiert), speichern (`inbox_draft_save`,
/// der PC überschreibt nichts, was dort inzwischen geändert wurde), über das Bestätigungsblatt senden
/// (`inbox_mail_send`) oder verwerfen (`inbox_mail_delete`, der PC legt ihn in den Papierkorb).
struct DraftView: View {
    let id: String
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var voice = VoiceIO()
    @State private var draft: MailDraft?
    @State private var loadError: String?
    @State private var text = ""
    @State private var dictating = false
    @State private var confirm: MailConfirm?
    @State private var askDiscard = false
    @State private var working = false
    @State private var failure: MailCompose.Failure?
    @State private var done: String?

    private var locked: Bool { done != nil || (failure?.maybeSent ?? false) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let d = draft {
                    header(d)
                    if let done {
                        MailDoneCard(text: done, warning: false) { dismiss() }
                    } else if let f = failure, f.maybeSent {
                        MailDoneCard(text: f.text, warning: true) { dismiss() }
                    } else {
                        if let note = d.lockedNote {
                            Text(note).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurfaceVariant)
                                .accessibilityIdentifier("draftLocked")
                        }
                        if d.editable {
                            MailEditor(text: $text, placeholder: "Text des Entwurfs", identifier: "draftText")
                            if voice.listening, !voice.partial.isEmpty {
                                Text(verbatim: voice.partial).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.onSurfaceVariant)
                            }
                        } else {
                            Text(verbatim: d.body).font(RelayFont.bodyLarge).foregroundStyle(RelayColor.onSurface)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        if let f = failure {
                            Text(verbatim: f.text).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.error)
                                .accessibilityIdentifier("draftError")
                            if f.conflict {
                                Button("Neu laden") { Task { await load(force: true) } }
                                    .buttonStyle(RelayTonalButtonStyle()).accessibilityIdentifier("draftReload")
                            }
                        }
                    }
                } else if let loadError {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Entwurf nicht geladen").font(RelayFont.titleLarge).foregroundStyle(RelayColor.onSurface)
                        Text(loadError).font(RelayFont.bodyMedium).foregroundStyle(RelayColor.error)
                        Button("Erneut laden") { Task { await load(force: true) } }.buttonStyle(RelayTonalButtonStyle())
                    }
                    .accessibilityIdentifier("draftLoadError")
                } else {
                    HStack { Spacer(); ProgressView(); Spacer() }.padding(.top, 80)
                }
            }
            .padding(.horizontal, RelaySpace.page)
            .padding(.vertical, 12)
        }
        .keyboardHideBar()
        .safeAreaInset(edge: .bottom, spacing: 0) { if let d = draft, !locked { actionBar(d) } }
        .navigationTitle("Entwurf")
        .navigationBarTitleDisplayMode(.inline)
        .relayPage()
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { askDiscard = true } label: { Image(systemName: "trash") }
                    .disabled(draft == nil || locked || working)
                    .accessibilityLabel("Entwurf verwerfen")
                    .accessibilityIdentifier("draftDiscard")
            }
        }
        .task(id: id) { await load(force: false) }
        .onAppear { UsageRecorder.shared.screen("entwurf") }
        .onDisappear { voice.stopListening() }
        .sheet(item: $confirm) { c in
            MailConfirmSheet(confirm: c) { Task { await send() } }
        }
        .confirmationDialog("Entwurf verwerfen?", isPresented: $askDiscard, titleVisibility: .visible) {
            Button("In den Papierkorb", role: .destructive) { Task { await discard() } }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Gesendet wird nichts. Im Mailprogramm lässt sich der Entwurf danach noch zurückholen.")
        }
    }

    private func header(_ d: MailDraft) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(verbatim: d.title).font(RelayFont.titleLarge).foregroundStyle(RelayColor.onSurface)
                .textSelection(.enabled)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("draftSubject")
            VStack(alignment: .leading, spacing: 4) {
                MailFieldRow(label: "An", value: d.hasRecipient ? d.to : MailCompose.noRecipient)
                MailFieldRow(label: "Kopie", value: d.cc)
                MailFieldRow(label: "Von", value: d.from)
                MailFieldRow(label: "Stand", value: InboxText.when(d.ts))
                MailFieldRow(label: "Konto", value: d.account)
            }
            if !d.attachments.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(Array(d.attachments.enumerated()), id: \.offset) { _, name in
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Image(systemName: "paperclip").font(.system(size: 12)).foregroundStyle(RelayColor.onSurfaceVariant)
                                .accessibilityHidden(true)
                            Text(verbatim: name).font(RelayFont.bodySmall).foregroundStyle(RelayColor.onSurface).lineLimit(2)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .relayCard()
    }

    /// Leiste unten: diktieren und speichern (nur bei änderbarem Text), senden. Sie bleibt über der Tastatur sichtbar.
    private func actionBar(_ d: MailDraft) -> some View {
        HStack(spacing: 8) {
            if d.editable {
                MailMicButton(listening: voice.listening, label: "Text diktieren", identifier: "draftDictate") {
                    Task { await dictate() }
                }
            }
            Spacer(minLength: 0)
            if working { ProgressView().controlSize(.small) }
            if d.editable {
                Button("Speichern") { Task { await save() } }
                    .buttonStyle(RelayTonalButtonStyle())
                    .disabled(working || !MailCompose.usable(text) || !MailCompose.changed(d, text: text))
                    .accessibilityIdentifier("draftSave")
            }
            Button(MailCompose.sendButton) { openConfirm(d) }
                .buttonStyle(RelayFilledButtonStyle())
                .disabled(working || !d.hasRecipient || (d.editable && !MailCompose.usable(text)))
                .accessibilityIdentifier("draftSend")
        }
        .padding(.horizontal, RelaySpace.page).padding(.vertical, 8)
        .background(RelayColor.background)
    }

    private func load(force: Bool) async {
        guard force || draft == nil else { return }
        do {
            let r = try await model.rpc("inbox_draft", ["id": .string(id)], timeout: 60)
            guard let d = MailDraft.from(r) else { loadError = "Das Gateway hat keinen Entwurf geliefert."; return }
            draft = d
            text = d.body
            loadError = nil
            failure = nil
        } catch {
            if draft == nil { loadError = mailErrorText(error) } else { failure = MailCompose.failure(mailErrorText(error), what: "Neu laden") }
        }
    }

    private func dictate() async {
        if voice.listening { voice.stopListening(); return }
        guard !dictating else { return }
        dictating = true
        defer { dictating = false }
        let (heard, problem) = await mailDictate(voice, model: model, screen: "entwurf")
        if let problem { failure = MailCompose.Failure(text: problem, conflict: false, maybeSent: false) }
        // Diktiertes kommt an den Anfang, über die zitierte Mail: Dort steht die eigene Antwort.
        if !heard.isEmpty { text = text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? heard : heard + "\n\n" + text }
    }

    private func openConfirm(_ d: MailDraft) {
        KeyboardWatch.hide()
        voice.stopListening()
        failure = nil
        confirm = MailCompose.confirmDraft(d, text: text)
    }

    /// Nur aus dem Bestätigungsblatt („Jetzt senden“) aufgerufen.
    private func send() async {
        guard let d = draft, !working, !locked else { return }
        working = true
        defer { working = false }
        do {
            let r = MailSendResult.from(try await model.rpc("inbox_mail_send", .object(MailCompose.draftSendParams(d, text: text)), timeout: 360))
            UsageRecorder.shared.record("entwurf", r.sent ? "gesendet" : "nicht gesendet", length: text.count)
            if r.sent {
                DraftsStore.shared.remove(id)
                done = r.note
            } else {
                failure = MailCompose.Failure(text: r.note, conflict: false, maybeSent: false)
            }
        } catch {
            failure = MailCompose.failure(mailErrorText(error), what: "Senden")
            UsageRecorder.shared.record("entwurf", failure?.maybeSent == true ? "senden unklar" : "senden fehlgeschlagen")
        }
    }

    private func save() async {
        guard let d = draft, d.editable, !working, !locked, MailCompose.usable(text) else { return }
        KeyboardWatch.hide()
        voice.stopListening()
        working = true
        failure = nil
        defer { working = false }
        do {
            _ = try await model.rpc("inbox_draft_save", .object(MailCompose.saveDraftParams(d, text: text)), timeout: 120)
            UsageRecorder.shared.record("entwurf", "gespeichert", length: text.count)
            DraftsStore.shared.remove(id)  // die neue Fassung liegt als neuer Entwurf im Ordner, die alte ist weg
            done = "Gespeichert. Die neue Fassung liegt im Ordner „Entwurf“."
        } catch {
            failure = MailCompose.failure(mailErrorText(error), what: "Speichern")
        }
    }

    private func discard() async {
        guard !working, !locked else { return }
        working = true
        failure = nil
        defer { working = false }
        do {
            _ = try await model.rpc("inbox_mail_delete", .object(MailCompose.discardParams(draftID: id)), timeout: 90)
            UsageRecorder.shared.record("entwurf", "verworfen")
            DraftsStore.shared.remove(id)
            done = "Verworfen. Der Entwurf liegt im Papierkorb des Postfachs."
        } catch {
            failure = MailCompose.failure(mailErrorText(error), what: "Verwerfen")
        }
    }
}
