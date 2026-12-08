import Foundation

/// Spaltenbreiten einer Markdown-Tabelle im Chat.
///
/// Die Ansicht gibt jeder Zelle eine feste Breite. Nur so kennt der Text beim Vermessen seine Breite, bricht um und
/// meldet die Höhe, die er wirklich braucht. Die Zeile richtet sich dann nach der höchsten Zelle. Vorher wurden die
/// Zellen einzeilig vermessen und erst beim Zeichnen umbrochen, die Zeilen lagen übereinander (Martin, 08.12.2026).
///
/// Drei Fälle:
/// 1. Alles passt einzeilig in die verfügbare Breite: jede Spalte so breit wie ihr längster Inhalt.
/// 2. Es passt, wenn lange Spalten umbrechen: Jede Spalte behält mindestens `comfort` (oder ihr längstes Wort), der
///    Rest der Breite geht an die Spalten, die mehr bräuchten, im Verhältnis ihres Bedarfs. Kein Scrollen nötig.
/// 3. Es passt auch so nicht (viele Spalten): Die Tabelle wird breiter als der Bildschirm und scrollt waagerecht,
///    jede Spalte höchstens `maxColumn` breit.
public enum TableLayout {
    /// Abstand zwischen zwei Spalten.
    public static let spacing = 14.0
    /// Rand um die Tabelle.
    public static let padding = 8.0
    /// Breiteste Spalte in einer Tabelle, die waagerecht scrollt.
    public static let maxColumn = 260.0
    /// Schmalste Spalte, sofern ihr Inhalt nicht ohnehin kürzer ist.
    public static let minColumn = 64.0
    /// Bis zu dieser Breite wird ein langes Wort nicht mitten im Wort getrennt.
    public static let maxWord = 140.0
    /// Breite, die eine Spalte mit langem Text mindestens behält, bevor die Tabelle lieber scrollt.
    public static let comfort = 110.0

    /// - Parameters:
    ///   - natural: je Spalte die Breite des längsten Inhalts in einer Zeile.
    ///   - word: je Spalte die Breite des längsten Wortes.
    ///   - available: Breite, die die Tabelle auf dem Bildschirm hat (mit Rand). 0 oder weniger: unbekannt.
    /// - Returns: je Spalte die Breite der Zellen.
    public static func widths(natural: [Double], word: [Double], available: Double) -> [Double] {
        let n = natural.count
        guard n > 0 else { return [] }
        let nat = natural.map { max(1, $0.rounded(.up)) }
        let room = available - 2 * padding - spacing * Double(n - 1)
        if room > 0, nat.reduce(0, +) <= room { return nat }
        // Untergrenze: das längste Wort (gedeckelt), mindestens minColumn, nie mehr als der Inhalt braucht
        let floors = (0..<n).map { i -> Double in
            let w = word.indices.contains(i) ? word[i].rounded(.up) : 0
            return min(nat[i], max(minColumn, min(w, maxWord)))
        }
        let low = (0..<n).map { min(nat[$0], max(floors[$0], comfort)) }
        let lowSum = low.reduce(0, +)
        if room > 0, lowSum <= room {
            let need = (0..<n).map { nat[$0] - low[$0] }
            let needSum = need.reduce(0, +)
            guard needSum > 0 else { return low }
            let extra = room - lowSum
            return (0..<n).map { (low[$0] + extra * need[$0] / needSum).rounded(.down) }
        }
        return (0..<n).map { max(floors[$0], min(nat[$0], maxColumn)) }
    }

    /// Breite der ganzen Tabelle ohne Rand: Spalten plus Abstände.
    public static func contentWidth(_ widths: [Double]) -> Double {
        widths.reduce(0, +) + spacing * Double(max(0, widths.count - 1))
    }

    /// Ob die Tabelle mit diesen Spalten breiter ist als der Platz und deshalb waagerecht scrollt.
    public static func scrolls(_ widths: [Double], available: Double) -> Bool {
        contentWidth(widths) + 2 * padding > available + 0.5
    }

    /// Das längste Wort eines Zelltextes (an Leerraum getrennt), für die Untergrenze der Spalte.
    public static func longestWord(_ s: String) -> String {
        // Typ ausdrücklich: Ohne ihn passen Sequence.split und Collection.split, der Aufruf ist mehrdeutig.
        let words: [Substring] = s.split(whereSeparator: { $0 == " " || $0 == "\n" || $0 == "\t" })
        guard let longest = words.max(by: { $0.count < $1.count }) else { return "" }
        return String(longest)
    }

    /// Kennung einer Zelle für UI-Tests: Zeile 0 ist die Kopfzeile.
    public static func cellID(row: Int, column: Int) -> String { "tableCell-\(row)-\(column)" }
}
