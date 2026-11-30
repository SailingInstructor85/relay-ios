import Foundation

/// Wann eine Aufnahme von selbst endet (Martin, 30.11.2026: „Jetzt brach irgendwie das Mikro ab … eigentlich war ich
/// noch mitten am reden“). Bis 0.4.15 endete jedes Diktat 3 s nach dem letzten erkannten Wort, und im Jarvis-Feld ging
/// der Text dann sofort raus. Wer frei spricht und mitten im Satz nachdenkt, wurde abgeschnitten.
///
/// Im Jarvis-Feld gilt deshalb eine längere, einstellbare Pause (`limit`), und kurz vor dem Ende sagt die App sichtbar
/// Bescheid (`state` liefert `.ending` mit den verbleibenden Sekunden). Wer weiterspricht, nimmt weiter auf. Überall
/// sonst (Sitzungs-Chat, Vault-Chat, Antwortfelder, Sprachmodus) bleibt es bei `short`.
public enum DictationPause {
    /// Die bisherige Pause: Sitzungs-Chat, Vault-Chat, Antwortfelder, Sprachmodus und die Folgerunden eines Gesprächs.
    public static let short: TimeInterval = 3
    /// Was sich für das Jarvis-Feld einstellen lässt (Sekunden).
    public static let choices: [Int] = [3, 5, 8, 12, 20]
    /// Ohne Einstellung: lang genug für eine Denkpause von 6 s mitten im Satz.
    public static let standard = 8
    /// UserDefaults-Schlüssel der Einstellung.
    public static let key = "jarvisPauseSeconds"
    /// So viele Sekunden vor dem Ende beginnt der Hinweis.
    public static let warning: TimeInterval = 3

    /// Die Pause für eine Aufnahme im Jarvis-Feld. `setting`: der gespeicherte Wert (nil oder 0 = nichts gewählt; ein
    /// Wert außerhalb von `choices` wird auf den nächsten erlaubten gesetzt). `followUp`: eine Folgerunde im
    /// Gesprächsmodus (Jarvis hat eben vorgelesen und hört wieder zu). Dort bleibt die Pause kurz, sonst stünde nach
    /// jedem Satz die volle Wartezeit im Raum, und ohne Hand am Telefon lässt sie sich nicht abkürzen.
    public static func limit(setting: Int?, followUp: Bool) -> TimeInterval {
        if followUp { return short }
        return TimeInterval(seconds(setting))
    }

    /// Der gültige Wert der Einstellung.
    public static func seconds(_ setting: Int?) -> Int {
        guard let s = setting, s > 0 else { return standard }
        return choices.min { abs($0 - s) < abs($1 - s) } ?? standard
    }

    /// Text einer Wahlmöglichkeit im Menü.
    public static func label(_ seconds: Int) -> String {
        seconds == standard ? "\(seconds) Sekunden (Standard)" : "\(seconds) Sekunden"
    }

    public enum State: Equatable, Sendable {
        /// Die Aufnahme läuft, kein Ende in Sicht.
        case recording
        /// Es ist still, die Aufnahme endet in so vielen Sekunden (aufgerundet, mindestens 1).
        case ending(Int)
        /// Die Aufnahme endet jetzt.
        case end
    }

    /// Stand einer laufenden Aufnahme. `heard`: Es wurde schon etwas erkannt. `silent`: Sekunden seit dem letzten
    /// erkannten Wort. `sinceStart`: Sekunden seit Beginn. `limit`: die Pause, die die Aufnahme beendet.
    /// `silentStart`: so lange darf am Anfang gar nichts kommen.
    /// Der Hinweis kommt nur bei einer Pause, die länger ist als der Hinweis selbst: Bei der kurzen Pause stünde er
    /// sonst nach jedem Wort da.
    public static func state(heard: Bool, silent: TimeInterval, sinceStart: TimeInterval, limit: TimeInterval,
                             silentStart: TimeInterval) -> State {
        guard heard else { return sinceStart > silentStart ? .end : .recording }
        if silent > limit { return .end }
        let left = limit - silent
        guard limit > warning, left <= warning else { return .recording }
        return .ending(max(1, Int(left.rounded(.up))))
    }

    /// Der Hinweis unter dem mitlaufenden Text, kurz bevor die Aufnahme endet und der Text rausgeht.
    public static func hint(_ left: Int) -> String {
        "Pause erkannt. Ich sende in \(left) s, sprich einfach weiter."
    }

    /// Eine Erkennung, die so schnell wieder endet, gilt als gescheitert (`givesUp`).
    public static let quickEnd: TimeInterval = 1
    /// Nach so vielen gescheiterten Erkennungen hintereinander endet die Aufnahme.
    public static let maxQuickEnds = 3

    /// Zählt Erkennungen, die sofort wieder enden (eine Erkennung, die gar nicht arbeitet). Eine Erkennung, die erst
    /// nach einer Weile endet, ist kein Fehler: In einer langen Denkpause beendet iOS sie von selbst („nichts
    /// gehört“), und die Aufnahme soll dann mit einer neuen weiterlaufen. Bis 0.4.15 zählte jedes Ende ohne Text, vier
    /// davon beendeten die Aufnahme, auch mitten in einer erlaubten Pause.
    /// `lasted`: so lange lief die Erkennung, die eben endete. Liefert den neuen Zählerstand.
    public static func quickEnds(before: Int, lasted: TimeInterval) -> Int {
        lasted < quickEnd ? before + 1 : 0
    }

    public static func givesUp(quickEnds: Int) -> Bool { quickEnds > maxQuickEnds }
}
