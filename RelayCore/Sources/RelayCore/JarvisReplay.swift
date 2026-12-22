import Foundation

/// „Letzte Antwort noch einmal vorlesen“ im Jarvis-Feld (Martin, 22.12.2026, im Auto) und was ein Tipp auf den großen
/// Mikrofonknopf auslöst. Reine Regeln, die Ansicht führt sie aus (`JarvisView`).
public enum JarvisReplay {
    public static let label = "Letzte Antwort noch einmal vorlesen"
    /// Hinweis, wenn das Gespräch endet, während die Antwort noch aussteht.
    public static let answerComing = "Die Antwort wird vorgelesen, sobald sie da ist."

    /// Die Antwort, die der Knopf liest: die zuletzt eingetroffene (`newest`), auch eine Rückmeldung des Chiefs. Bei
    /// mehreren offenen Fragen ist das nicht immer die unterste. Ist sie unbekannt (nach einem Neustart) oder gelöscht,
    /// die unterste mit Text. nil: Es gibt noch keine Antwort.
    public static func latest(_ turns: [JarvisTurn], newest: UUID?) -> JarvisTurn? {
        if let newest, let t = turns.last(where: { $0.id == newest }), hasText(t) { return t }
        return turns.last(where: hasText)
    }

    private static func hasText(_ t: JarvisTurn) -> Bool { t.a.rangeOfCharacter(from: .alphanumerics) != nil }

    public enum MicTap: Equatable, Sendable {
        /// Die Aufnahme endet, die Worte kommen ins Schreibfeld.
        case finishRecording
        /// Es wird gerade vorgelesen: alles endet.
        case stop
        /// Die Antwort auf eine gesprochene Frage steht noch aus: Das Gespräch endet, die Antwort wird trotzdem gelesen,
        /// sobald sie da ist. Bis 0.4.27 blieb sie danach stumm (22.12.2026, H-1201).
        case endKeepingAnswer
        /// Die Aufnahme beginnt.
        case listen
    }

    /// `running`: Eine Sprachrunde läuft. `awaiting`: Eine Antwort, die vorgelesen werden soll, steht noch aus.
    public static func micTap(listening: Bool, running: Bool, speaking: Bool, awaiting: Bool) -> MicTap {
        if listening { return .finishRecording }
        guard running else { return .listen }
        return awaiting && !speaking ? .endKeepingAnswer : .stop
    }
}
