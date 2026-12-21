import Foundation

/// Echounterdrückung beim Diktat (Martin, 21.12.2026, A-261221-2): Die Aufnahme läuft mit der Sprachverarbeitung von
/// iOS, die den Ton aus dem eigenen Lautsprecher aus dem Mikrofon herausrechnet. Am 19.12.2026 (H-981) stand eine
/// vorgelesene Antwort im Diktat. Grundlage für einen späteren Gesprächsmodus mit Unterbrechen.
/// Schaltbar in den Einstellungen („Sprache und Stimme“), Standard an.
public enum EchoCancel {
    /// Schlüssel der Einstellung (UserDefaults).
    public static let key = "echoCancel"

    /// Die Einstellung; solange nichts gespeichert ist, gilt an.
    public static func enabled(stored: Bool?) -> Bool { stored ?? true }

    /// Wie die Tonsitzung eingestellt wird.
    public enum Session: Equatable, Sendable {
        /// Für Gespräche: iOS unterdrückt das Echo des Lautsprechers.
        case voiceChat
        /// Wie bisher, ohne Sprachverarbeitung.
        case plain
        /// Nicht anfassen: Eine Aufnahme läuft und bestimmt die Sitzung.
        case keep
    }

    /// `mic`: Die Sitzung wird für eine Aufnahme genommen (sonst für eine gesprochene Antwort). `echo`: Die
    /// Echounterdrückung soll für diese Aufnahme laufen. `recording`: Eine andere Aufnahme läuft gerade.
    /// Gesprochene Antworten (Apple-Stimme, Supertonic) spielen wie bisher ohne Sprachverarbeitung: Sie stellen die
    /// Sitzung zurück, außer eine Aufnahme läuft noch. Ein Wechsel mitten in der Aufnahme würde sie unterbrechen.
    public static func session(mic: Bool, echo: Bool, recording: Bool) -> Session {
        if mic { return echo ? .voiceChat : .plain }
        return recording ? .keep : .plain
    }

    /// Das Einrichten mit Echounterdrückung ist gescheitert: noch einmal ohne versuchen?
    public static func retriesPlain(echo: Bool) -> Bool { echo }

    /// So oft darf eine Aufnahme mit Echounterdrückung mittendrin neu eingerichtet werden (Meldung von iOS, dass sich
    /// Tonverbindung oder Konfiguration geändert haben). Danach läuft sie ohne weiter: Sollte die Sprachverarbeitung
    /// selbst solche Meldungen auslösen, richtet sich die Aufnahme sonst endlos neu ein.
    public static let maxRestarts = 3

    /// `restarts`: Neustarts dieser Aufnahme mit Echounterdrückung, den anstehenden mitgezählt.
    public static func givesUp(restarts: Int) -> Bool { restarts > maxRestarts }

    /// Grund zu „echo aus“ nach zu vielen Neustarts.
    public static let restartReason = "Grund: aufnahme mehrfach neu eingerichtet"

    /// Einträge im Nutzungsprotokoll (Ansicht „audio“): So lässt sich am Telefon nachprüfen, ob sie lief.
    public static let onAction = "echo ein"
    public static let offAction = "echo aus"

    /// Detail zu „echo ein“: Format am Tap und Audioweg.
    public static func onDetail(format: MicInput.Format, route: String) -> String {
        format.label + " · " + route
    }

    /// Grund zu „echo aus“, z. B. „Grund: sprachverarbeitung: …“.
    public static func offReason(_ failure: MicInput.Failure) -> String {
        "Grund: " + MicInput.logLine(failure)
    }
}
