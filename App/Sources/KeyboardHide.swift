import SwiftUI
import UIKit
import RelayCore

/// Beobachtet die Bildschirmtastatur für die ganze App (Martin, 06.12.2026): Ist sie offen, zeigt jede Ansicht mit
/// Eingabefeld den Knopf „Tastatur ausblenden“ (`keyboardHideBar`, `HideKeyboardButton`). Ob sie offen ist, ergibt sich
/// aus ihrer Lage auf dem Bildschirm (`KeyboardBar.isOpen`), nicht aus dem Fokus eines einzelnen Felds. So stimmt es
/// auch, wenn die Tastatur nach einem Seitenwechsel stehen geblieben ist.
@MainActor
final class KeyboardWatch: ObservableObject {
    static let shared = KeyboardWatch()

    @Published private(set) var open = false
    private var observers: [NSObjectProtocol] = []

    private init() {
        let center = NotificationCenter.default
        for name in [UIResponder.keyboardWillShowNotification, UIResponder.keyboardWillChangeFrameNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { note in
                let frame = (note.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue ?? .zero
                let screen = (note.object as? UIScreen)?.bounds.height
                MainActor.assumeIsolated { KeyboardWatch.shared.moved(to: frame, screen: screen) }
            })
        }
        observers.append(center.addObserver(forName: UIResponder.keyboardDidHideNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { KeyboardWatch.shared.set(false) }
        })
    }

    /// Die Tastatur fährt an eine neue Stelle (herein, heraus oder in eine andere Höhe).
    private func moved(to frame: CGRect, screen: CGFloat?) {
        let height = screen ?? UIScreen.main.bounds.height
        set(KeyboardBar.isOpen(screenHeight: Double(height), keyboardTop: Double(frame.minY), keyboardHeight: Double(frame.height)))
    }

    private func set(_ value: Bool) {
        if open != value { open = value }
    }

    /// Schließt die Tastatur, egal welches Feld sie geöffnet hat. Text und laufendes Diktat bleiben, nur der Fokus geht.
    static func hide() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

/// Der runde Knopf „Tastatur ausblenden“ (Tastatur-ab-Symbol), wie im Sitzungs-Chat: Tippfläche mindestens 44 pt.
struct HideKeyboardButton: View {
    var body: some View {
        Button {
            UsageRecorder.shared.record("app", "tastatur ausgeblendet")
            KeyboardWatch.hide()
        } label: {
            Image(systemName: "keyboard.chevron.compact.down").font(.callout.weight(.medium))
                .foregroundStyle(RelayColor.onSurfaceVariant)
                .frame(width: 36, height: 36)
                .background(.regularMaterial, in: Circle())
                .overlay { Circle().strokeBorder(RelayColor.outlineVariant, lineWidth: 1) }
                .frame(minWidth: KeyboardBar.minTapSize, minHeight: KeyboardBar.minTapSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(KeyboardBar.hideLabel).accessibilityIdentifier("hideKeyboard")
    }
}

/// Für Listen, Formulare und Seiten mit Eingabefeldern im Inhalt: Bei offener Tastatur steht der Knopf rechts in einem
/// eigenen schmalen Streifen direkt über der Tastatur. Der Inhalt rückt um den Streifen nach oben, der Knopf verdeckt
/// also weder das Feld, in dem gerade getippt wird, noch dessen Senden-Knopf. Wischen nach unten schließt die Tastatur.
private struct KeyboardHideBar: ViewModifier {
    @ObservedObject private var keyboard = KeyboardWatch.shared

    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if keyboard.open {
                    HStack(spacing: 0) {
                        Spacer(minLength: 0)
                        HideKeyboardButton()
                    }
                    .padding(.trailing, 10).padding(.bottom, 2)
                }
            }
    }
}

/// Für Ansichten mit fester Eingabezeile unter dem Verlauf (wie im Sitzungs-Chat): Der Knopf schwebt rechts unten über
/// dem Verlauf, also direkt über der Eingabezeile, und liegt nicht über Senden und Mikrofon. Wischen nach unten
/// schließt die Tastatur.
private struct KeyboardHideOverlay: ViewModifier {
    @ObservedObject private var keyboard = KeyboardWatch.shared

    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.interactively)
            .overlay(alignment: .bottomTrailing) {
                if keyboard.open { HideKeyboardButton().padding(.trailing, 10).padding(.bottom, 2) }
            }
    }
}

extension View {
    /// Knopf „Tastatur ausblenden“ in einem Streifen über der Tastatur, dazu Wegwischen nach unten. Für Listen,
    /// Formulare und Seiten, deren Eingabefelder im scrollenden Inhalt liegen. Vor einer eigenen Eingabeleiste
    /// (`safeAreaInset`) anwenden, dann steht der Knopf über ihr.
    func keyboardHideBar() -> some View { modifier(KeyboardHideBar()) }

    /// Knopf „Tastatur ausblenden“ schwebend rechts unten über einem Verlauf, dazu Wegwischen nach unten. Für den
    /// scrollenden Bereich über einer festen Eingabezeile.
    func keyboardHideOverlay() -> some View { modifier(KeyboardHideOverlay()) }
}
