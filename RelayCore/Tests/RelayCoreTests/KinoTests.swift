import XCTest
@testable import RelayCore

final class KinoTests: XCTestCase {
    func testParams() {
        XCTAssertEqual(Kino.params("on"), ["device": "kino", "action": "on"])
        XCTAssertEqual(Kino.roomParams(path: "/u/a.json"), ["device": "kino", "action": "room", "path": "/u/a.json"])
        let v = Kino.videoParams(path: "/u/a.mov", start: 1000.25, duration: 20)
        XCTAssertEqual(v.num("start"), 1000.25)
        XCTAssertEqual(v.num("duration"), 20)
    }

    func testStatusAndClock() {
        let s = Kino.status(["ok": true, "on": true, "lamps": ["Lampe A", "Lampe B"], "time": 1005.5], sent: 1000, received: 1001)
        XCTAssertEqual(s, Kino.Status(on: true, lamps: ["Lampe A", "Lampe B"], clockOffset: 5))
        XCTAssertNil(Kino.status(["ok": false, "text": "x"], sent: 0, received: 0))
        XCTAssertNil(Kino.status([:], sent: 0, received: 0))
    }

    func testOutcome() {
        XCTAssertEqual(Kino.outcome(["ok": true, "text": "Raum übernommen."]), .init(ok: true, text: "Raum übernommen."))
        XCTAssertFalse(Kino.outcome([:]).ok)
        XCTAssertTrue(Kino.failure(message: "bad action", remote: true).text.contains("kennt Kinolicht noch nicht"))
        XCTAssertEqual(Kino.failure(message: "bad path", remote: true).text, "Das Gateway meldet: bad path")
        XCTAssertEqual(Kino.failure(message: "timeout", remote: false).text, "Keine Antwort vom PC: timeout")
    }

    func testMarkNamesStartWithTheScreen() {
        XCTAssertEqual(Kino.markNames(lamps: ["A", "Fernseher", "B"]), ["Fernseher", "A", "B"])
    }

    func testScanFile() throws {
        let id: [Double] = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 2, 1.23456, 3, 1]
        let data = Kino.scanFile(boxes: [.init(kind: "wall", size: [4, 2.5, 0], transform: id),
                                         .init(kind: "sofa", size: [.nan, 1, 1], transform: id),
                                         .init(kind: "table", size: [1, 1], transform: id)],
                                 marks: [.init(name: "Lampe A", position: [1, 2, 3]), .init(name: "B", position: [.infinity, 0, 0])])
        let o = try JSONDecoder().decode(JSON.self, from: data)
        XCTAssertEqual(o["objects"].array.count, 1)
        XCTAssertEqual(o["objects"][0]["transform"][13].double, 1.2346)
        XCTAssertEqual(o["marks"].array.map { $0.str("name") }, ["Lampe A"])
    }

    func testPointInFrontOfTheCamera() throws {
        // Kamera bei (1, 1.5, 0), Blick entlang -z
        let p = try XCTUnwrap(Kino.point(camera: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 1, 1.5, 0, 1], distance: 2))
        XCTAssertEqual(p, [1, 1.5, -2])
        // um 90 Grad nach links gedreht: Blick entlang -x
        let q = try XCTUnwrap(Kino.point(camera: [0, 0, -1, 0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1], distance: 3))
        XCTAssertEqual(q, [-3, 0, 0])
        XCTAssertNil(Kino.point(camera: [], distance: 2))
        XCTAssertNil(Kino.point(camera: Array(repeating: 0, count: 16), distance: 0))
    }

    func testMedian() {
        XCTAssertEqual(Kino.median([1, 2, 9]), 2)
        XCTAssertNil(Kino.median([.nan, 0, 2]))
        XCTAssertNil(Kino.median([]))
    }
}
