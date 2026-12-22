import XCTest
@testable import RelayCore

final class JarvisReplayTests: XCTestCase {
    private func turn(_ a: String, topic: String? = nil) -> JarvisTurn { JarvisTurn(q: "Frage", a: a, voice: true, topic: topic) }

    func testLatestIsTheAnswerThatArrivedLast() {
        let slow = turn("Langsame Antwort"), quick = turn("Schnelle Antwort")
        XCTAssertEqual(JarvisReplay.latest([slow, quick], newest: slow.id)?.id, slow.id)
        XCTAssertEqual(JarvisReplay.latest([slow, quick], newest: nil)?.id, quick.id)
        XCTAssertEqual(JarvisReplay.latest([slow, quick], newest: UUID())?.id, quick.id)  // Antwort ist gelöscht
    }

    func testLatestSkipsOpenQuestionsAndTakesSays() {
        let done = turn("Fertig."), open = turn("")
        XCTAssertEqual(JarvisReplay.latest([done, open], newest: nil)?.id, done.id)
        XCTAssertEqual(JarvisReplay.latest([done, open], newest: open.id)?.id, done.id)
        let say = turn("Der Zug fährt um 9 Uhr.", topic: "Zugverbindung")
        XCTAssertEqual(JarvisReplay.latest([done, say], newest: say.id).map(JarvisSay.spoken), "Zugverbindung. Der Zug fährt um 9 Uhr.")
        XCTAssertNil(JarvisReplay.latest([open], newest: nil))
        XCTAssertNil(JarvisReplay.latest([], newest: nil))
    }

    func testMicTapWhileWaitingKeepsTheAnswer() {
        XCTAssertEqual(JarvisReplay.micTap(listening: false, running: true, speaking: false, awaiting: true), .endKeepingAnswer)
        XCTAssertEqual(JarvisReplay.micTap(listening: false, running: true, speaking: true, awaiting: true), .stop)
        XCTAssertEqual(JarvisReplay.micTap(listening: false, running: true, speaking: false, awaiting: false), .stop)
        XCTAssertEqual(JarvisReplay.micTap(listening: true, running: true, speaking: false, awaiting: true), .finishRecording)
        XCTAssertEqual(JarvisReplay.micTap(listening: false, running: false, speaking: false, awaiting: false), .listen)
        // eine frühere Antwort steht noch aus, das Gespräch ist beendet: Der Knopf nimmt wieder auf
        XCTAssertEqual(JarvisReplay.micTap(listening: false, running: false, speaking: false, awaiting: true), .listen)
    }
}
