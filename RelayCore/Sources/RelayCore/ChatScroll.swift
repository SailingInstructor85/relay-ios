import Foundation

/// Folgt ein Chatverlauf seinem Ende? Solange man unten steht, scrollt der Verlauf bei neuem Inhalt mit (eigene
/// Nachricht, einlaufende Antwort, Diktat). Wer von Hand nach oben scrollt, bleibt dort stehen, und ein runder Knopf
/// mit Pfeil nach unten erscheint („Ans Ende springen“, wie in Messenger-Apps). Die Ansicht meldet jede Bewegung
/// mit `moved`; ob gefolgt wird, hängt allein an der Bewegungsrichtung:
/// - Wächst der Inhalt unten (neue Zeile, Antwort läuft ein), ändert sich die Position nicht: Es wird weiter gefolgt.
/// - Geht die Position nach oben und das Ende ist weiter weg als `tolerance`, hat der Nutzer hochgescrollt.
/// - Schrumpft der Inhalt (Diktatzeile weg, Bild neu gesetzt), schiebt der Scrollbereich die Position selbst nach
///   oben: Das ist kein Hochscrollen, es wird weiter gefolgt.
/// - Steht das Ende wieder im Bild (von Hand oder über den Knopf), wird wieder gefolgt.
public struct ChatScroll: Equatable, Sendable {
    /// So nah am Ende (in Punkten) gilt der Verlauf als „unten“: Ein paar Punkte Spiel fängt Nachfedern und
    /// Rundungen ab, eine Textzeile mehr zählt schon als hochgescrollt.
    public static let tolerance = 48.0
    /// Beschriftung des Knopfs für VoiceOver.
    public static let jumpLabel = "Ans Ende springen"

    /// So viele Anläufe nimmt ein Tipp auf den Knopf, bis der Verlauf am Ende steht.
    public static let jumpAttempts = 4

    /// true: Bei neuem Inhalt scrollt die Ansicht ans Ende.
    public private(set) var follows = true
    /// Der Knopf wurde getippt, das Ende ist noch nicht erreicht.
    public private(set) var jumping = false
    /// Wie der letzte Sprung ausging; nil: noch keiner, oder er läuft.
    public private(set) var outcome: JumpOutcome?
    private var attempts = 0
    private var lastOffset: Double?
    private var lastContent: Double?

    public enum JumpOutcome: Equatable, Sendable {
        /// Das Ende stand im Bild (auch wenn danach gleich wieder hochgescrollt wurde).
        case reached
        /// Der Finger griff in den Verlauf, bevor das Ende erreicht war.
        case cancelled
        /// Alle Anläufe verbraucht, der Verlauf steht noch oben.
        case failed
    }

    public init() {}

    /// Der Knopf „Ans Ende springen“ ist zu sehen, solange hochgescrollt ist, nach dem Tippen also, bis das Ende
    /// wirklich im Bild steht. Kommt der Verlauf nicht an, bleibt der Knopf stehen.
    public var showsJump: Bool { !follows || jumping }

    /// Abstand des sichtbaren Ausschnitts vom Ende des Inhalts (0 = ganz unten, auch wenn der Inhalt kürzer ist
    /// als der Ausschnitt).
    public static func distance(offset: Double, content: Double, viewport: Double) -> Double {
        max(0, content - offset - viewport)
    }

    /// Position, an der das Ende des Inhalts am unteren Rand steht. `insetTop`/`insetBottom`: Ränder des Scrollbereichs.
    /// Passt der Inhalt ganz hinein, ist das der Anfang.
    public static func endOffset(content: Double, viewport: Double, insetTop: Double = 0, insetBottom: Double = 0) -> Double {
        max(-insetTop, content - viewport + insetBottom)
    }

    /// Eine Bewegung oder Größenänderung. `offset`: wie weit der Inhalt nach oben herausgeschoben ist, `content`:
    /// Höhe des ganzen Inhalts, `viewport`: Höhe des sichtbaren Ausschnitts. Ohne Ausschnitt (noch kein Layout)
    /// geschieht nichts. `byHand`: Der Finger zieht gerade. Nur das bricht einen laufenden Sprung ab, der ausrollende
    /// Schwung von vorher nicht.
    public mutating func moved(offset: Double, content: Double, viewport: Double, byHand: Bool = false) {
        guard viewport > 0 else { return }
        let shrunk = lastContent.map { content < $0 - 0.5 } ?? false
        lastContent = content
        if Self.distance(offset: offset, content: content, viewport: viewport) <= Self.tolerance {
            follows = true
            if jumping { endJump(.reached) }
            lastOffset = offset
            return
        }
        guard let last = lastOffset else { lastOffset = offset; return }
        if shrunk && !byHand && follows {
            lastOffset = offset
        } else if offset < last - 1 {
            if !jumping || byHand {
                follows = false
                if jumping { endJump(.cancelled) }
            }
            lastOffset = offset
        } else if offset >= last {
            lastOffset = offset
        }
        // Weniger als ein Punkt nach oben: `lastOffset` bleibt stehen, damit sich langsames Rollen aufsummiert (bei
        // 120 Bildern je Sekunde ist ein Schritt oft kleiner als ein Punkt).
    }

    /// Der Knopf wurde getippt: Die Ansicht scrollt ans Ende. Der Knopf bleibt, bis es erreicht ist.
    public mutating func jump() {
        follows = true
        jumping = true
        outcome = nil
        attempts = 1
    }

    /// Der Finger beginnt, den Verlauf zu ziehen. Ein laufender Sprung endet sofort, gleich in welche Richtung es geht:
    /// Kein weiterer Anlauf zieht den Verlauf unter dem Finger weg.
    public mutating func grabbed() {
        guard jumping else { return }
        follows = false
        endJump(.cancelled)
    }

    private mutating func endJump(_ o: JumpOutcome) {
        jumping = false
        outcome = o
    }

    /// Einen Moment nach einem Anlauf: true heißt noch einmal scrollen. Nach `jumpAttempts` Anläufen endet der Sprung,
    /// der Verlauf gilt wieder als hochgescrollt und der Knopf steht für den nächsten Tipp bereit.
    public mutating func retryJump() -> Bool {
        guard jumping else { return false }
        if attempts < Self.jumpAttempts {
            attempts += 1
            return true
        }
        follows = false
        endJump(.failed)
        return false
    }
}
