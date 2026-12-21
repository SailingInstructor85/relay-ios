import XCTest
@testable import RelayCore

final class WeatherCardTests: XCTestCase {
    /// So kommt die Antwort des Gateways (`wetter.fetch`, Schnellweg) auf „Wie ist das Wetter heute in Unterschleißheim?“.
    let answer = JSON.parse("""
    {"text": "Jetzt 5 Grad und bewölkt.", "fast": "weather", "ok": true, "sessions": [], "timing": {"total_ms": 412},
     "card": {"kind": "weather", "place": "Unterschleißheim", "now": {"temp": 5.4, "code": 3, "label": "bewölkt"},
              "min": -1.6, "max": 7.2,
              "hours": [{"h": 15, "temp": 5.4, "code": 3, "pop": 0}, {"h": 18, "temp": 3.0, "code": 61, "pop": 80},
                        {"h": 22, "temp": 1.2, "code": 0, "pop": 5}]}}
    """)!

    func testTheCardFromTheAnswer() throws {
        let c = try XCTUnwrap(WeatherCard.from(answer: answer))
        XCTAssertEqual(c.place, "Unterschleißheim")
        XCTAssertEqual(c.nowTemp, 5.4); XCTAssertEqual(c.nowCode, 3); XCTAssertEqual(c.nowLabel, "bewölkt")
        XCTAssertEqual(c.hours.map(\.h), [15, 18, 22])
        XCTAssertEqual(c.hours[1], WeatherCard.Hour(h: 18, temp: 3.0, code: 61, pop: 80))
        XCTAssertEqual(c.subtitle, "Unterschleißheim · heute -2° bis 7°")
    }

    func testNoCardWithoutOneOrForAnotherKind() {
        XCTAssertNil(WeatherCard.from(answer: JSON.parse(#"{"text": "Es ist 18 Uhr."}"#)!))
        XCTAssertNil(WeatherCard.from(answer: JSON.parse(#"{"text": "x", "card": {"kind": "train"}}"#)!))
        // Pflichtwerte fehlen: lieber keine Karte als eine falsche
        XCTAssertNil(WeatherCard.from(answer: JSON.parse(#"{"card": {"kind": "weather", "now": {"code": 3}, "min": 1, "max": 2}}"#)!))
        // eine Stunde ohne Werte fällt weg, der Rest bleibt
        let c = WeatherCard.from(card: JSON.parse(#"{"kind": "weather", "now": {"temp": 1, "code": 0}, "min": 0, "max": 3, "hours": [{"h": 9}, {"h": 10, "temp": 2, "code": 1}]}"#)!)
        XCTAssertEqual(c?.hours, [WeatherCard.Hour(h: 10, temp: 2, code: 1, pop: 0)])
        XCTAssertEqual(c?.subtitle, "heute 0° bis 3°")
    }

    func testSymbolsWithoutSunAtNight() {
        XCTAssertEqual(WeatherCard.symbol(code: 0, hour: 12), "sun.max.fill")
        XCTAssertEqual(WeatherCard.symbol(code: 0, hour: 20), "moon.stars.fill")
        XCTAssertEqual(WeatherCard.symbol(code: 2, hour: 6), "cloud.moon.fill")
        XCTAssertEqual(WeatherCard.symbol(code: 61, hour: 20), "cloud.rain.fill")
        XCTAssertEqual(WeatherCard.symbol(code: 75), "cloud.snow.fill")
        XCTAssertEqual(WeatherCard.symbol(code: 95), "cloud.bolt.rain.fill")
        XCTAssertEqual(WeatherCard.symbol(code: 42), "questionmark.circle")
    }

    func testLabels() {
        XCTAssertEqual(WeatherCard.deg(-0.4), "0°")
        XCTAssertEqual(WeatherCard.deg(-1.6), "-2°")
        XCTAssertEqual(WeatherCard.popLabel(0), "")
        XCTAssertEqual(WeatherCard.popLabel(80), "80 %")
        XCTAssertEqual(WeatherCard.spoken(.init(h: 18, temp: 3, code: 61, pop: 80)), "18 Uhr, 3°, Regen 80 Prozent")
    }

    /// Die Karte bleibt im gespeicherten Verlauf; ein alter Verlauf ohne das Feld liest sich weiter.
    func testTheCardSurvivesTheStoredHistory() throws {
        let c = try XCTUnwrap(WeatherCard.from(answer: answer))
        let t = JarvisTurn(q: "Wie ist das Wetter?", a: "Jetzt 5 Grad.", voice: true, weather: c)
        let back = JarvisHistory.decode(try XCTUnwrap(JarvisHistory.encode([t])))
        XCTAssertEqual(back.first?.weather, c)
        let old = #"[{"id": "11111111-2222-3333-4444-555555555555", "q": "Hallo", "a": "Hi", "voice": false, "ts": 1}]"#
        let turns = JarvisHistory.decode(Data(old.utf8))
        XCTAssertEqual(turns.count, 1); XCTAssertNil(turns[0].weather)
    }
}
