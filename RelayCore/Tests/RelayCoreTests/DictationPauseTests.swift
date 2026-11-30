import XCTest
@testable import RelayCore

final class DictationPauseTests: XCTestCase {
    func testJarvisFieldGetsTheLongPauseFollowUpsStayShort() {
        XCTAssertEqual(DictationPause.limit(setting: nil, followUp: false), 8)
        XCTAssertEqual(DictationPause.limit(setting: 0, followUp: false), 8)
        XCTAssertEqual(DictationPause.limit(setting: 12, followUp: false), 12)
        XCTAssertEqual(DictationPause.limit(setting: 3, followUp: false), 3)
        // Folgerunde im Gesprächsmodus: kurz, egal was eingestellt ist
        XCTAssertEqual(DictationPause.limit(setting: 20, followUp: true), 3)
        XCTAssertEqual(DictationPause.limit(setting: nil, followUp: true), 3)
    }

    func testSettingSnapsToAChoice() {
        XCTAssertEqual(DictationPause.seconds(8), 8)
        XCTAssertEqual(DictationPause.seconds(9), 8)
        XCTAssertEqual(DictationPause.seconds(100), 20)
        XCTAssertEqual(DictationPause.seconds(1), 3)
        XCTAssertEqual(DictationPause.seconds(-4), DictationPause.standard)
        XCTAssertTrue(DictationPause.choices.contains(DictationPause.standard))
        XCTAssertEqual(DictationPause.label(8), "8 Sekunden (Standard)")
        XCTAssertEqual(DictationPause.label(12), "12 Sekunden")
    }

    /// Der Anlass: sechs Sekunden Denkpause mitten im Satz dürfen die Aufnahme nicht beenden.
    func testSixSecondsOfThinkingKeepRecording() {
        let limit = DictationPause.limit(setting: nil, followUp: false)
        func at(_ silent: TimeInterval) -> DictationPause.State {
            DictationPause.state(heard: true, silent: silent, sinceStart: 30 + silent, limit: limit, silentStart: 10)
        }
        XCTAssertEqual(at(0.2), .recording)
        XCTAssertEqual(at(4.9), .recording)
        // ab 3 s vor dem Ende der Hinweis mit den verbleibenden Sekunden
        XCTAssertEqual(at(5.0), .ending(3))
        XCTAssertEqual(at(6.0), .ending(2))
        XCTAssertEqual(at(6.1), .ending(2))
        XCTAssertEqual(at(7.5), .ending(1))
        XCTAssertEqual(at(8.0), .ending(1))
        XCTAssertEqual(at(8.1), .end)
        // mit der alten Grenze wäre nach 6 s Schluss gewesen
        XCTAssertEqual(DictationPause.state(heard: true, silent: 6, sinceStart: 36, limit: DictationPause.short, silentStart: 10), .end)
    }

    func testShortPauseHasNoWarning() {
        // bei 3 s stünde der Hinweis sonst nach jedem Wort da
        for s in [0.0, 1.0, 2.9, 3.0] {
            XCTAssertEqual(DictationPause.state(heard: true, silent: s, sinceStart: 5, limit: 3, silentStart: 10), .recording, "\(s)")
        }
        XCTAssertEqual(DictationPause.state(heard: true, silent: 3.1, sinceStart: 5, limit: 3, silentStart: 10), .end)
        // 5 s: Hinweis ab 2 s Stille
        XCTAssertEqual(DictationPause.state(heard: true, silent: 1.9, sinceStart: 5, limit: 5, silentStart: 10), .recording)
        XCTAssertEqual(DictationPause.state(heard: true, silent: 2.5, sinceStart: 5, limit: 5, silentStart: 10), .ending(3))
    }

    func testNothingSaidEndsAfterTheSilentStart() {
        // solange nichts erkannt ist, zählt nur die Zeit seit Beginn, ohne Hinweis
        XCTAssertEqual(DictationPause.state(heard: false, silent: 9, sinceStart: 9, limit: 8, silentStart: 10), .recording)
        XCTAssertEqual(DictationPause.state(heard: false, silent: 10.5, sinceStart: 10.5, limit: 8, silentStart: 10), .end)
        XCTAssertEqual(DictationPause.state(heard: false, silent: 10.5, sinceStart: 10.5, limit: 20, silentStart: 10), .end)
    }

    func testHint() {
        XCTAssertEqual(DictationPause.hint(3), "Pause erkannt. Ich sende in 3 s, sprich einfach weiter.")
    }

    func testOnlyRecognitionsThatEndAtOnceCountAsFailures() {
        // iOS beendet eine Erkennung in der Denkpause von selbst: zählt nicht, die Aufnahme läuft weiter
        var n = 0
        for _ in 0..<6 { n = DictationPause.quickEnds(before: n, lasted: 2.5) }
        XCTAssertEqual(n, 0)
        XCTAssertFalse(DictationPause.givesUp(quickEnds: n))
        // eine Erkennung, die sofort scheitert: nach vier Versuchen ist Schluss
        for _ in 0..<3 { n = DictationPause.quickEnds(before: n, lasted: 0.1) }
        XCTAssertFalse(DictationPause.givesUp(quickEnds: n))
        n = DictationPause.quickEnds(before: n, lasted: 0.1)
        XCTAssertTrue(DictationPause.givesUp(quickEnds: n))
        // dazwischen eine, die arbeitet: von vorn
        XCTAssertEqual(DictationPause.quickEnds(before: 3, lasted: 4), 0)
    }
}
