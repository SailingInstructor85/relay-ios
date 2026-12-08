import XCTest
@testable import RelayCore

final class TableLayoutTests: XCTestCase {
    /// Platz für die Spalten bei `available` und `n` Spalten.
    private func room(_ available: Double, _ n: Int) -> Double {
        available - 2 * TableLayout.padding - TableLayout.spacing * Double(n - 1)
    }

    func testFitsOnOneLineKeepsNaturalWidths() {
        let w = TableLayout.widths(natural: [40.2, 55, 70], word: [40, 30, 50], available: 361)
        XCTAssertEqual(w, [41, 55, 70])
        XCTAssertFalse(TableLayout.scrolls(w, available: 361))
    }

    /// Der Fall vom 08.12.2026: schmale Nummernspalte, lange Inhaltsspalte, mittlere Standspalte auf dem iPhone.
    func testLongCellsWrapInsteadOfScrolling() {
        let w = TableLayout.widths(natural: [50, 600, 200], word: [50, 90, 80], available: 361)
        XCTAssertEqual(w.count, 3)
        XCTAssertEqual(w[0], 50)  // kurze Spalte bleibt, wie sie ist
        XCTAssertGreaterThanOrEqual(w[1], TableLayout.comfort)
        XCTAssertGreaterThanOrEqual(w[2], TableLayout.comfort)
        XCTAssertGreaterThan(w[1], w[2])  // wer mehr braucht, bekommt mehr vom Rest
        XCTAssertLessThan(w[1], 600)  // die lange Spalte bricht um
        XCTAssertLessThanOrEqual(w.reduce(0, +), room(361, 3))
        XCTAssertGreaterThan(w.reduce(0, +), room(361, 3) - 3)  // der Platz wird genutzt
        XCTAssertFalse(TableLayout.scrolls(w, available: 361))
    }

    func testManyColumnsScrollWithCappedWidths() {
        let nat = [50.0, 600, 200, 300, 180, 90]
        let w = TableLayout.widths(natural: nat, word: [50, 90, 80, 70, 60, 90], available: 361)
        XCTAssertEqual(w, [50, 260, 200, 260, 180, 90])
        XCTAssertTrue(TableLayout.scrolls(w, available: 361))
    }

    func testLongWordIsNotSplitUpToLimit() {
        // zwei Spalten mit je einem langen Wort: die Untergrenze ist das Wort, höchstens maxWord
        let w = TableLayout.widths(natural: [400, 400, 400], word: [130, 500, 20], available: 361)
        XCTAssertGreaterThanOrEqual(w[0], 130)
        XCTAssertGreaterThanOrEqual(w[1], TableLayout.maxWord)
        XCTAssertGreaterThanOrEqual(w[2], TableLayout.minColumn)
    }

    func testNeverWiderThanContent() {
        for available in [0.0, 200, 361, 800] {
            let nat = [20.0, 30, 900]
            let w = TableLayout.widths(natural: nat, word: [20, 30, 60], available: available)
            for i in 0..<3 { XCTAssertLessThanOrEqual(w[i], nat[i], "Breite \(available), Spalte \(i)") }
            XCTAssertTrue(w.allSatisfy { $0 >= 1 })
        }
    }

    func testUnknownWidthFallsBackToScrolling() {
        XCTAssertEqual(TableLayout.widths(natural: [50, 600], word: [50, 90], available: 0), [50, 260])
        XCTAssertEqual(TableLayout.widths(natural: [], word: [], available: 361), [])
    }

    func testWideScreenShowsEverythingOnOneLine() {
        let w = TableLayout.widths(natural: [50, 600, 200], word: [50, 90, 80], available: 1000)
        XCTAssertEqual(w, [50, 600, 200])
    }

    func testMissingWordWidthsUseMinimum() {
        let w = TableLayout.widths(natural: [300, 300, 300, 300, 300], word: [], available: 361)
        XCTAssertEqual(w, [260, 260, 260, 260, 260])
        let fit = TableLayout.widths(natural: [300, 300], word: [], available: 361)
        XCTAssertEqual(fit, [165, 165])  // 331 Platz, halbe Punkte abgerundet
    }

    func testHelpers() {
        XCTAssertEqual(TableLayout.contentWidth([10, 20, 30]), 60 + 2 * TableLayout.spacing)
        XCTAssertEqual(TableLayout.contentWidth([]), 0)
        XCTAssertEqual(TableLayout.longestWord("nur nach deinem Ja\nStreitwertbeschluss lesen"), "Streitwertbeschluss")
        XCTAssertEqual(TableLayout.longestWord(""), "")
        XCTAssertEqual(TableLayout.cellID(row: 0, column: 2), "tableCell-0-2")
    }
}
