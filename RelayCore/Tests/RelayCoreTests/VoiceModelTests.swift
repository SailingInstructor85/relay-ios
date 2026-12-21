import XCTest
@testable import RelayCore

final class VoiceModelTests: XCTestCase {
    func testManifestIsPinnedAndComplete() {
        XCTAssertEqual(VoiceModel.revision.count, 40)
        XCTAssertNotEqual(VoiceModel.revision, "main")
        XCTAssertEqual(VoiceModel.manifest.count, 15)
        XCTAssertEqual(VoiceModel.missing(in: VoiceModel.manifest), [])
        for f in VoiceModel.manifest {
            XCTAssertTrue(VoiceModel.wanted(f.path), f.path)
            XCTAssertGreaterThan(f.size, 0, f.path)
            XCTAssertEqual(f.sha256.count, 64, f.path)
            XCTAssertTrue(f.sha256.allSatisfy { "0123456789abcdef".contains($0) }, f.path)
        }
        XCTAssertEqual(Set(VoiceModel.manifest.map(\.path)).count, VoiceModel.manifest.count)
        XCTAssertLessThanOrEqual(VoiceModel.totalBytes(VoiceModel.manifest), VoiceModel.maxBytes)
    }

    func testChecksumMatchesOnlyTheRightContent() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("vm-\(UUID().uuidString)")
        try Data("abc".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let abc = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        XCTAssertEqual(VoiceModel.sha256(ofFile: url), abc)
        XCTAssertTrue(VoiceModel.matches(.init(path: "tts.json", size: 3, sha256: abc), at: url))
        XCTAssertFalse(VoiceModel.matches(.init(path: "tts.json", size: 3, sha256: String(repeating: "0", count: 64)), at: url))
        XCTAssertFalse(VoiceModel.matches(.init(path: "tts.json", size: 4, sha256: abc), at: url))
        XCTAssertFalse(VoiceModel.matches(.init(path: "tts.json", size: 3, sha256: abc), at: url.appendingPathExtension("fehlt")))
    }

    func testTotalBytesDoesNotOverflow() {
        let big = VoiceModel.File(path: "a", size: Int64.max - 5)
        XCTAssertEqual(VoiceModel.totalBytes([big, big]), Int64.max)
    }

    func testMissingNamesWhatIsNotThere() {
        let files = [VoiceModel.File(path: "tts.json", size: 1), VoiceModel.File(path: "Vocoder.mlpackage/Manifest.json", size: 1)]
        let missing = VoiceModel.missing(in: files)
        XCTAssertTrue(missing.contains("voice_styles/M2.json"))
        XCTAssertTrue(missing.contains("unicode_indexer.json"))
        XCTAssertTrue(missing.contains("TextEncoder.mlpackage"))
        XCTAssertFalse(missing.contains("Vocoder.mlpackage"))
        XCTAssertFalse(missing.contains("tts.json"))
    }

    func testPathsStayInsideTheFolder() {
        XCTAssertTrue(VoiceModel.safe("Vocoder.mlpackage/Data/weights/weight.bin"))
        XCTAssertFalse(VoiceModel.safe("/etc/passwd"))
        XCTAssertFalse(VoiceModel.safe("Vocoder.mlpackage/../../x"))
        XCTAssertFalse(VoiceModel.safe("Vocoder.mlpackage//x"))
        XCTAssertFalse(VoiceModel.safe("./tts.json"))
        XCTAssertFalse(VoiceModel.safe(""))
        XCTAssertFalse(VoiceModel.wanted("Vocoder.mlpackage/../tts.json"))
        XCTAssertFalse(VoiceModel.wanted("Vocoder.mlpackagex/a"))
        XCTAssertNil(VoiceModel.fileURL("../x"))
        XCTAssertEqual(VoiceModel.fileURL("voice_styles/M2.json")?.absoluteString,
                       "https://huggingface.co/aufklarer/Supertonic-3-CoreML/resolve/\(VoiceModel.revision)/voice_styles/M2.json")
    }

    func testSizeAndSpeed() {
        XCTAssertEqual(VoiceModel.sizeText(412_300_000), "412 MB")
        XCTAssertEqual(VoiceModel.sizeText(1_200_000_000), "1,2 GB")
        XCTAssertEqual(VoiceModel.speed(tempo: 1.0), 1.05, accuracy: 0.001)
        XCTAssertEqual(VoiceModel.speed(tempo: 9), 1.575, accuracy: 0.001)
    }

    func testSpokenTurnsNumbersIntoWords() {
        XCTAssertEqual(VoiceModel.spoken("Es sind 1081 Dateien."), "Es sind eintausendeinundachtzig Dateien.")
    }

    // MARK: Rechenweg (Messung vom 25.11.2026: im Hintergrund verweigert iOS den Grafikchip)

    private let denied = "Error Domain=com.apple.CoreML Code=0 \"Unable to compute the prediction using ML Program. It can be an invalid input data or broken/unsupported model.\" UserInfo={NSUnderlyingError=0x11c227000 {Error Domain=com.apple.CoreML Code=0 \"E5RT: GPU sync execute failed: Insufficient Permission (to submit GPU work from background) (00000006:kIOGPUCommandBufferCallbackErrorBackgroundExecutionNotPermitted) (11)\"}}"

    func testComputeUnitsFollowForeground() {
        let c = VoiceCompute()
        XCTAssertEqual(c.units(foreground: true), .all)
        XCTAssertEqual(c.units(foreground: false), .cpu)
    }

    func testBackgroundDeniedIsRecognised() {
        XCTAssertTrue(VoiceCompute.backgroundDenied(denied))
        XCTAssertFalse(VoiceCompute.backgroundDenied("Supertonic: inference failed — missing output 'wav'"))
        XCTAssertFalse(VoiceCompute.backgroundDenied(""))
    }

    func testRetryAfterBackgroundDenialKeepsGraphicsChipForLater() {
        // der Bildschirm ging während der Berechnung aus: zweiter Versuch auf dem Prozessor, vorn wieder alles
        var c = VoiceCompute()
        c.succeeded(with: .all, firstError: denied)
        XCTAssertFalse(c.cpuOnly)
        XCTAssertEqual(c.units(foreground: true), .all)
        XCTAssertEqual(c.failures, 0)
    }

    func testOtherFailureInForegroundStaysOnProcessor() {
        var c = VoiceCompute()
        c.succeeded(with: .all, firstError: "Unable to compute the prediction using ML Program.")
        XCTAssertTrue(c.cpuOnly)
        XCTAssertEqual(c.units(foreground: true), .cpu)
        c.reset()
        XCTAssertEqual(c.units(foreground: true), .all)
    }

    func testSuccessWithoutRetryChangesNothing() {
        var c = VoiceCompute()
        c.succeeded(with: .all, firstError: nil)
        c.succeeded(with: .cpu, firstError: nil)
        // ein zweiter Versuch auf dem Prozessor nach einem Fehler auf dem Prozessor sagt nichts über den Grafikchip
        c.succeeded(with: .cpu, firstError: "kaputt")
        XCTAssertFalse(c.cpuOnly)
    }

    func testTwoFailedSentencesInARowRest() {
        var c = VoiceCompute()
        XCTAssertFalse(c.failed())
        c.succeeded(with: .cpu, firstError: nil)
        XCTAssertFalse(c.failed())
        XCTAssertTrue(c.failed())
        c.reset()
        XCTAssertEqual(c.failures, 0)
    }

    func testRestingEndsWithTheNextReply() {
        // zwei Sätze scheitern ganz: Supertonic ruht für den Rest der Antwort
        var c = VoiceCompute()
        XCTAssertFalse(c.resting)
        XCTAssertFalse(c.failed())
        XCTAssertFalse(c.resting)
        XCTAssertTrue(c.failed())
        XCTAssertTrue(c.resting)
        // weitere Fehler ändern daran nichts
        XCTAssertTrue(c.failed())
        // die nächste Antwort beginnt: wieder Supertonic, wie nach einem frischen Start
        XCTAssertTrue(c.revive())
        XCTAssertFalse(c.resting)
        XCTAssertEqual(c.failures, 0)
        XCTAssertEqual(c.units(foreground: true), .all)
        XCTAssertEqual(c, VoiceCompute())
        // danach zählt es wieder von vorn: ein einzelner Fehler lässt Supertonic nicht ruhen
        XCTAssertFalse(c.failed())
        XCTAssertFalse(c.resting)
    }

    func testReviveWithoutRestKeepsWhatWasLearned() {
        var c = VoiceCompute()
        XCTAssertFalse(c.revive())
        c.succeeded(with: .all, firstError: "Unable to compute the prediction using ML Program.")
        XCTAssertFalse(c.failed())
        XCTAssertFalse(c.revive())
        // ohne Ruhe bleibt der Prozessor gemerkt und der eine Fehler gezählt
        XCTAssertTrue(c.cpuOnly)
        XCTAssertEqual(c.failures, 1)
    }

    func testRevivedAfterProcessorOnlyStartsWithEverything() {
        var c = VoiceCompute()
        c.succeeded(with: .all, firstError: "kaputt")
        XCTAssertTrue(c.cpuOnly)
        _ = c.failed()
        _ = c.failed()
        XCTAssertTrue(c.revive())
        XCTAssertFalse(c.cpuOnly)
    }

    func testFallbackLineNamesSentenceStartPlaceAndReason() {
        let s = "Beides kommt ins Relay-Backlog, der Nachtbau setzt es dann um."
        let line = VoiceCompute.fallbackLine(sentence: s, reason: denied, foreground: false)
        XCTAssertTrue(line.hasPrefix("Apple-Stimme statt Supertonic (App im Hintergrund): „Beides kommt ins Relay-Backlog, der Nach…“. Grund: "), line)
        XCTAssertFalse(line.contains("setzt es dann um"))
        let front = VoiceCompute.fallbackLine(sentence: "Kurz.\nZweite Zeile", reason: "Modell lädt", foreground: true)
        XCTAssertEqual(front, "Apple-Stimme statt Supertonic (App vorn): „Kurz. Zweite Zeile“. Grund: Modell lädt")
        // ohne Aufzeichnung kein Text aus der Antwort
        let quiet = VoiceCompute.fallbackLine(sentence: "Geheimer Satz", reason: "x", foreground: true, start: 0)
        XCTAssertFalse(quiet.contains("Geheimer"))
        XCTAssertEqual(quiet, "Apple-Stimme statt Supertonic (App vorn), Satz mit 13 Zeichen. Grund: x")
        // lange Fehlermeldungen von iOS werden gekürzt
        let long = VoiceCompute.fallbackLine(sentence: "Hallo", reason: String(repeating: "x", count: 900), foreground: true)
        XCTAssertTrue(long.hasSuffix("…"))
        XCTAssertLessThan(long.count, 300)
    }

    func testTimingNote() {
        XCTAssertEqual(VoiceCompute.timingNote(processor: false, foreground: true), "")
        XCTAssertEqual(VoiceCompute.timingNote(processor: true, foreground: true), ", Prozessor")
        XCTAssertEqual(VoiceCompute.timingNote(processor: true, foreground: false), ", Prozessor, App im Hintergrund")
    }

    func testKeptLogDropsTheOldest() {
        XCTAssertEqual(KeptLog.appended([1, 2], 3), [1, 2, 3])
        XCTAssertEqual(KeptLog.appended([1, 2, 3], 4, limit: 3), [2, 3, 4])
        XCTAssertEqual(KeptLog.appended([Int](), 1, limit: 0), [1])
        XCTAssertEqual(KeptLog.appended(Array(1...100), 101).count, KeptLog.limit)
    }

    func testBriefShortensLongErrors() {
        XCTAssertEqual(VoiceCompute.brief("kurz"), "kurz")
        XCTAssertEqual(VoiceCompute.brief("a\nb"), "a b")
        let long = VoiceCompute.brief(String(repeating: "x", count: 900))
        XCTAssertEqual(long.count, 301)
        XCTAssertTrue(long.hasSuffix("…"))
    }
}
