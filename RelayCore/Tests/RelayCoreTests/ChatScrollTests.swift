import XCTest
@testable import RelayCore

final class ChatScrollTests: XCTestCase {
    func testStartsFollowingWithoutButton() {
        let s = ChatScroll()
        XCTAssertTrue(s.follows)
        XCTAssertFalse(s.showsJump)
    }

    func testDistance() {
        XCTAssertEqual(ChatScroll.distance(offset: 0, content: 2000, viewport: 500), 1500)
        XCTAssertEqual(ChatScroll.distance(offset: 1500, content: 2000, viewport: 500), 0)
        // kurzer Inhalt und Nachfedern über das Ende hinaus: nie negativ
        XCTAssertEqual(ChatScroll.distance(offset: 0, content: 200, viewport: 500), 0)
        XCTAssertEqual(ChatScroll.distance(offset: 1540, content: 2000, viewport: 500), 0)
    }

    /// Der gespeicherte Verlauf wird geladen: Der Inhalt ist plötzlich lang, die Position steht noch oben. Das ist
    /// kein Hochscrollen, die Ansicht soll ans Ende gehen.
    func testLoadingHistoryKeepsFollowing() {
        var s = ChatScroll()
        s.moved(offset: 0, content: 100, viewport: 500)
        s.moved(offset: 0, content: 3000, viewport: 500)
        XCTAssertTrue(s.follows)
        s.moved(offset: 2500, content: 3000, viewport: 500)
        XCTAssertTrue(s.follows)
    }

    /// Eine Antwort läuft ein: Der Inhalt wächst, die Position bleibt, dann scrollt die Ansicht nach.
    func testGrowingContentKeepsFollowing() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 1500, content: 2300, viewport: 500)
        XCTAssertTrue(s.follows)
        s.moved(offset: 1800, content: 2300, viewport: 500)
        XCTAssertTrue(s.follows)
        XCTAssertFalse(s.showsJump)
    }

    func testScrollingUpShowsButtonAndStopsFollowing() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 1300, content: 2000, viewport: 500)
        XCTAssertFalse(s.follows)
        XCTAssertTrue(s.showsJump)
        // neuer Inhalt holt den Verlauf nicht zurück
        s.moved(offset: 1300, content: 2600, viewport: 500)
        XCTAssertTrue(s.showsJump)
        // ein Stück nach unten, aber nicht bis ans Ende: der Knopf bleibt
        s.moved(offset: 1700, content: 2600, viewport: 500)
        XCTAssertTrue(s.showsJump)
    }

    func testSmallMoveNearEndStillFollows() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 1500 - ChatScroll.tolerance + 2, content: 2000, viewport: 500)
        XCTAssertTrue(s.follows)
    }

    func testBackAtEndFollowsAgain() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 900, content: 2000, viewport: 500)
        XCTAssertTrue(s.showsJump)
        s.moved(offset: 1490, content: 2000, viewport: 500)
        XCTAssertTrue(s.follows)
        XCTAssertFalse(s.showsJump)
    }

    /// Der Knopf: sofort wieder folgen, auch während die Ansicht noch nach unten läuft.
    func testJump() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 200, content: 2000, viewport: 500)
        XCTAssertTrue(s.showsJump)
        s.jump()
        XCTAssertTrue(s.follows)
        s.moved(offset: 600, content: 2000, viewport: 500)
        s.moved(offset: 1100, content: 2000, viewport: 500)
        XCTAssertTrue(s.follows)
        s.moved(offset: 1500, content: 2000, viewport: 500)
        XCTAssertTrue(s.follows)
    }

    /// Kommt der Verlauf nach dem Tippen nicht von der Stelle, bleibt der Knopf stehen (H-1304).
    func testJumpKeepsButtonUntilEndIsReached() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 200, content: 2000, viewport: 500)
        s.jump()
        XCTAssertTrue(s.showsJump, "der Knopf verschwindet, bevor das Ende erreicht ist")
        s.moved(offset: 900, content: 2000, viewport: 500)
        XCTAssertTrue(s.showsJump)
        s.moved(offset: 1500, content: 2000, viewport: 500)
        XCTAssertFalse(s.showsJump)
    }

    /// Der Schwung vom Hochscrollen läuft beim Tippen noch aus: Das bricht den Sprung nicht ab, der Finger schon.
    func testOnlyTheFingerCancelsAJump() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 800, content: 2000, viewport: 500)
        s.jump()
        s.moved(offset: 700, content: 2000, viewport: 500)
        XCTAssertTrue(s.jumping)
        XCTAssertTrue(s.follows)
        s.moved(offset: 600, content: 2000, viewport: 500, byHand: true)
        XCTAssertFalse(s.jumping)
        XCTAssertFalse(s.follows)
        XCTAssertTrue(s.showsJump)
    }

    /// Greift der Finger in den Verlauf, bevor das Ende erreicht ist, gibt es keinen weiteren Anlauf, auch wenn er sich
    /// noch kaum bewegt hat oder nach unten zieht (H-1304).
    func testGrabbingStopsAllFurtherAttempts() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 200, content: 2000, viewport: 500)
        s.jump()
        s.moved(offset: 500, content: 2000, viewport: 500)
        s.grabbed()
        XCTAssertFalse(s.retryJump(), "ein weiterer Anlauf zieht den Verlauf unter dem Finger weg")
        XCTAssertEqual(s.outcome, .cancelled)
        XCTAssertFalse(s.follows)
        XCTAssertTrue(s.showsJump)
        s.moved(offset: 600, content: 2000, viewport: 500, byHand: true)
        XCTAssertFalse(s.follows, "neuer Inhalt zöge den Verlauf mit")
        s.moved(offset: 1490, content: 2000, viewport: 500, byHand: true)
        XCTAssertTrue(s.follows)
        // ohne laufenden Sprung ändert das Anfassen nichts
        s.grabbed()
        XCTAssertTrue(s.follows)
        XCTAssertFalse(s.showsJump)
    }

    /// Wer gleich nach der Ankunft wieder hochscrollt, wird nicht zurückgeholt, und der Sprung gilt als gelungen.
    func testScrollingUpRightAfterArrival() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 200, content: 2000, viewport: 500)
        s.jump()
        XCTAssertNil(s.outcome)
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.grabbed()
        s.moved(offset: 1300, content: 2000, viewport: 500, byHand: true)
        XCTAssertFalse(s.retryJump())
        XCTAssertEqual(s.outcome, .reached)
        XCTAssertFalse(s.follows)
        XCTAssertTrue(s.showsJump)
    }

    /// Bleibt der Verlauf trotz mehrerer Anläufe oben, endet der Sprung und der Knopf steht weiter da.
    func testJumpGivesUpAndKeepsButton() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 200, content: 2000, viewport: 500)
        XCTAssertFalse(s.retryJump(), "ohne Tipp gibt es nichts zu wiederholen")
        s.jump()
        for _ in 1..<ChatScroll.jumpAttempts { XCTAssertTrue(s.retryJump()) }
        XCTAssertFalse(s.retryJump())
        XCTAssertEqual(s.outcome, .failed)
        XCTAssertFalse(s.follows)
        XCTAssertTrue(s.showsJump)
        // ein neuer Tipp beginnt von vorn
        s.jump()
        XCTAssertTrue(s.retryJump())
        s.moved(offset: 1500, content: 2000, viewport: 500)
        XCTAssertFalse(s.retryJump(), "am Ende ist der Sprung fertig")
        XCTAssertFalse(s.showsJump)
    }

    /// Während des Sprungs läuft eine Antwort ein: Das Ende rückt weg, der Sprung gilt weiter bis zum neuen Ende.
    func testContentGrowsDuringJump() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 200, content: 2000, viewport: 500)
        s.jump()
        s.moved(offset: 1500, content: 2400, viewport: 500)
        XCTAssertTrue(s.jumping)
        XCTAssertTrue(s.retryJump())
        s.moved(offset: 1900, content: 2400, viewport: 500)
        XCTAssertFalse(s.showsJump)
        XCTAssertTrue(s.follows)
    }

    /// Langsames Hochrollen, je Bild weniger als ein Punkt (120 Bilder je Sekunde, ausrollender Schwung): auch das ist
    /// Hochscrollen (H-1304).
    func testSlowUpwardDriftStopsFollowing() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        for i in 1...200 { s.moved(offset: 1500 - Double(i) * 0.5, content: 2000, viewport: 500) }
        XCTAssertFalse(s.follows)
        XCTAssertTrue(s.showsJump)
    }

    /// Der Inhalt schrumpft (Diktatzeile verschwindet, Text wird neu gesetzt): Der Scrollbereich rutscht dabei von selbst
    /// nach oben. Das ist kein Hochscrollen, auch wenn der Inhalt gleich danach wieder wächst.
    func testShrinkingContentKeepsFollowing() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 1200, content: 1800, viewport: 500)
        XCTAssertTrue(s.follows)
        s.moved(offset: 1200, content: 2100, viewport: 500)
        XCTAssertTrue(s.follows)
        XCTAssertFalse(s.showsJump)
        // zieht der Finger dabei nach oben, zählt es als Hochscrollen
        s.moved(offset: 1000, content: 2050, viewport: 500, byHand: true)
        XCTAssertFalse(s.follows)
        // wer hochgescrollt hat, bleibt es auch, wenn der Inhalt schrumpft
        s.moved(offset: 900, content: 1900, viewport: 500)
        XCTAssertTrue(s.showsJump)
    }

    func testEndOffset() {
        XCTAssertEqual(ChatScroll.endOffset(content: 2000, viewport: 500), 1500)
        XCTAssertEqual(ChatScroll.endOffset(content: 2000, viewport: 500, insetTop: 10, insetBottom: 34), 1534)
        XCTAssertEqual(ChatScroll.endOffset(content: 300, viewport: 500, insetTop: 10), -10)
    }

    /// Die Tastatur geht auf: Der Ausschnitt wird kleiner, die Position bleibt. Kein Hochscrollen.
    func testKeyboardOpeningKeepsFollowing() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 1500, content: 2000, viewport: 200)
        XCTAssertTrue(s.follows)
        // und wieder zu: Die Position rutscht mit dem größeren Ausschnitt zurück, das Ende steht im Bild
        s.moved(offset: 1800, content: 2000, viewport: 200)
        s.moved(offset: 1500, content: 2000, viewport: 500)
        XCTAssertTrue(s.follows)
    }

    /// Die Zeile „Ich höre…“ verschwindet, der Inhalt wird kürzer und die Position rutscht nach: weiter unten.
    func testShrinkingContentAtEndKeepsFollowing() {
        var s = ChatScroll()
        s.moved(offset: 1500, content: 2000, viewport: 500)
        s.moved(offset: 1440, content: 1940, viewport: 500)
        XCTAssertTrue(s.follows)
    }

    func testNoViewportDoesNothing() {
        var s = ChatScroll()
        s.moved(offset: 500, content: 2000, viewport: 0)
        s.moved(offset: 0, content: 2000, viewport: 0)
        XCTAssertTrue(s.follows)
    }
}
