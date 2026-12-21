import Foundation

/// Die Wetterkarte, die das Gateway mit der Antwort auf eine Wetterfrage schickt (Schnellweg `ask` → `card`,
/// `gateway/src/notifyd/wetter.py`). Dieselbe Karte zeigt der Echo als Pop-up (Martin, 20.12.2026, H-1056; fürs
/// iPhone H-1121, 21.12.2026: „Warum machst du daraus kein Popup?“). Quelle ist Open-Meteo, abgefragt am PC.
///
/// Format: `{"kind": "weather", "place", "now": {"temp", "code", "label"}, "min", "max",
///           "hours": [{"h": 14, "temp": 3.1, "code": 61, "pop": 80}, …]}` (von der aktuellen Stunde bis 22 Uhr).
public struct WeatherCard: Codable, Equatable, Sendable {
    public struct Hour: Codable, Equatable, Sendable {
        public let h: Int
        public let temp: Double
        public let code: Int
        /// Regenwahrscheinlichkeit in Prozent.
        public let pop: Int
        public init(h: Int, temp: Double, code: Int, pop: Int) { self.h = h; self.temp = temp; self.code = code; self.pop = pop }
    }
    public let place: String
    public let nowTemp: Double
    public let nowCode: Int
    public let nowLabel: String
    public let min: Double
    public let max: Double
    public let hours: [Hour]

    public init(place: String, nowTemp: Double, nowCode: Int, nowLabel: String, min: Double, max: Double, hours: [Hour]) {
        self.place = place; self.nowTemp = nowTemp; self.nowCode = nowCode; self.nowLabel = nowLabel
        self.min = min; self.max = max; self.hours = hours
    }

    /// Die Karte aus der `ask`-Antwort; nil ohne Karte, bei einer anderen Art oder wenn Pflichtwerte fehlen.
    public static func from(answer r: JSON) -> WeatherCard? { from(card: r["card"]) }

    public static func from(card c: JSON) -> WeatherCard? {
        guard c.str("kind") == "weather", let temp = c["now"]["temp"].double, let code = c["now"]["code"].int,
              let lo = c["min"].double, let hi = c["max"].double else { return nil }
        let hours: [Hour] = c["hours"].array.compactMap { h in
            guard let hh = h["h"].int, let t = h["temp"].double, let k = h["code"].int else { return nil }
            return Hour(h: hh, temp: t, code: k, pop: h["pop"].int ?? 0)
        }
        return WeatherCard(place: c.str("place"), nowTemp: temp, nowCode: code, nowLabel: c["now"].str("label"),
                           min: lo, max: hi, hours: hours)
    }

    /// Ist es zu dieser Stunde hell? Wie am Echo: 7 bis 16 Uhr (Dezember in Unterschleißheim), sonst Mond statt Sonne.
    public static func isDay(_ hour: Int) -> Bool { (7...16).contains(hour) }

    /// SF-Symbol zum WMO-Wettercode (Open-Meteo `weather_code`), nachts ohne Sonne.
    public static func symbol(code: Int, hour: Int = 12) -> String {
        let day = isDay(hour)
        switch code {
        case 0: return day ? "sun.max.fill" : "moon.stars.fill"
        case 1: return day ? "sun.min.fill" : "moon.fill"
        case 2: return day ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 56, 57: return "cloud.drizzle.fill"
        case 61, 63, 80, 81: return "cloud.rain.fill"
        case 65, 82, 66, 67: return "cloud.heavyrain.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 95, 96, 99: return "cloud.bolt.rain.fill"
        default: return "questionmark.circle"
        }
    }

    /// Gerundete Grad wie „-2°“ (nur Anzeige).
    public static func deg(_ v: Double) -> String { "\(Int(v.rounded()))°" }

    /// Zweite Zeile unter der Temperatur: „Unterschleißheim · heute 2° bis 7°“.
    public var subtitle: String {
        let day = "heute \(Self.deg(min)) bis \(Self.deg(max))"
        return place.isEmpty ? day : "\(place) · \(day)"
    }

    /// Regenwahrscheinlichkeit unter einer Stunde, leer bei 0 %.
    public static func popLabel(_ pop: Int) -> String { pop > 0 ? "\(pop) %" : "" }

    /// Für VoiceOver: Uhrzeit, Temperatur, Regen.
    public static func spoken(_ h: Hour) -> String {
        "\(h.h) Uhr, \(deg(h.temp))" + (h.pop > 0 ? ", Regen \(h.pop) Prozent" : "")
    }
}
