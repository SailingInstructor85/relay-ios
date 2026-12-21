import XCTest
@testable import RelayCore

final class EchoCancelTests: XCTestCase {
    func testDefaultIsOn() {
        XCTAssertTrue(EchoCancel.enabled(stored: nil))
        XCTAssertTrue(EchoCancel.enabled(stored: true))
        XCTAssertFalse(EchoCancel.enabled(stored: false))
    }

    /// Eine Aufnahme bestimmt die Sitzung nach der Einstellung.
    func testSessionForRecording() {
        XCTAssertEqual(EchoCancel.session(mic: true, echo: true, recording: false), .voiceChat)
        XCTAssertEqual(EchoCancel.session(mic: true, echo: false, recording: false), .plain)
        XCTAssertEqual(EchoCancel.session(mic: true, echo: true, recording: true), .voiceChat)
        XCTAssertEqual(EchoCancel.session(mic: true, echo: false, recording: true), .plain)
    }

    /// Eine gesprochene Antwort spielt wie bisher ohne Sprachverarbeitung, stört aber keine laufende Aufnahme.
    func testSessionForSpeaking() {
        XCTAssertEqual(EchoCancel.session(mic: false, echo: false, recording: false), .plain)
        XCTAssertEqual(EchoCancel.session(mic: false, echo: true, recording: false), .plain)
        XCTAssertEqual(EchoCancel.session(mic: false, echo: false, recording: true), .keep)
        XCTAssertEqual(EchoCancel.session(mic: false, echo: true, recording: true), .keep)
    }

    func testRetriesPlainOnlyWithEcho() {
        XCTAssertTrue(EchoCancel.retriesPlain(echo: true))
        XCTAssertFalse(EchoCancel.retriesPlain(echo: false))
    }

    /// Richtet sich eine Aufnahme mit Echounterdrückung immer wieder neu ein, läuft sie ohne weiter.
    func testGivesUpAfterRestarts() {
        XCTAssertFalse(EchoCancel.givesUp(restarts: 0))
        XCTAssertFalse(EchoCancel.givesUp(restarts: 1))
        XCTAssertFalse(EchoCancel.givesUp(restarts: EchoCancel.maxRestarts))
        XCTAssertTrue(EchoCancel.givesUp(restarts: EchoCancel.maxRestarts + 1))
        XCTAssertTrue(EchoCancel.restartReason.hasPrefix("Grund: "))
    }

    func testLogTexts() {
        XCTAssertEqual(EchoCancel.onAction, "echo ein")
        XCTAssertEqual(EchoCancel.offAction, "echo aus")
        XCTAssertEqual(EchoCancel.onDetail(format: .init(sampleRate: 48000, channels: 1), route: "MicrophoneBuiltIn > Speaker"),
                       "48000 Hz, 1 Kanal · MicrophoneBuiltIn > Speaker")
        XCTAssertEqual(EchoCancel.offReason(.echo("nicht verfügbar")), "Grund: sprachverarbeitung: nicht verfügbar")
        XCTAssertEqual(EchoCancel.offReason(.exception("Failed to create tap due to format mismatch")),
                       "Grund: ausnahme: Failed to create tap due to format mismatch")
        XCTAssertEqual(EchoCancel.offReason(.format(.init(sampleRate: 0, channels: 0))), "Grund: format unbrauchbar: 0 Hz, 0 Kanäle")
    }

    func testEchoFailureMessage() {
        XCTAssertEqual(MicInput.message(.echo("x")), MicInput.notReady)
        XCTAssertEqual(MicInput.logLine(.echo("x")), "sprachverarbeitung: x")
    }

    /// Mit Echounterdrückung zählt das Format des Geräts beim Einrichten, nicht das am Tap.
    func testRestartComparesHardwareWithHardware() {
        let hw = MicInput.Format(sampleRate: 48000, channels: 1)
        XCTAssertFalse(MicInput.needsRestart(running: true, tap: hw, hardware: hw))
        XCTAssertTrue(MicInput.needsRestart(running: true, tap: hw, hardware: .init(sampleRate: 16000, channels: 1)))
    }
}
