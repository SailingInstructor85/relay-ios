import SwiftUI
import RelayCore

/// Die Wetterkarte im Pop-up des Jarvis-Felds (`JarvisView.weatherPopup`).
struct WeatherPopup: Identifiable {
    let id = UUID()
    let card: WeatherCard
    /// Wann die Antwort kam: Danach richtet sich, ob das Symbol für „jetzt“ Sonne oder Mond zeigt.
    let ts: Double
}

/// Die Tagesübersicht wie am Echo (`EchoCard.kt`): oben jetzt mit Symbol, Temperatur und Beschreibung, darunter Ort mit
/// Tiefst- und Höchstwert, dann die Stunden bis zum Abend mit Symbol, Temperatur und Regenwahrscheinlichkeit.
/// `compact`: kleiner, als Karte unter der Antwort im Verlauf (ein Tipp öffnet das Pop-up).
struct WeatherCardView: View {
    let card: WeatherCard
    var compact = false
    /// Zeitpunkt der Antwort (Sekunden seit 1970).
    var at: Double = Date().timeIntervalSince1970

    private var hourNow: Int { Calendar.current.component(.hour, from: Date(timeIntervalSince1970: at)) }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 14) {
            HStack(spacing: 14) {
                Image(systemName: WeatherCard.symbol(code: card.nowCode, hour: hourNow))
                    .symbolRenderingMode(.multicolor).font(.system(size: compact ? 34 : 56))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(WeatherCard.deg(card.nowTemp)) · \(card.nowLabel)")
                        .font(compact ? .title3.weight(.semibold) : .title.weight(.semibold))
                    Text(card.subtitle).font(compact ? .footnote : .headline).foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            if !card.hours.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: compact ? 4 : 8) {
                        ForEach(card.hours, id: \.h) { h in
                            VStack(spacing: 4) {
                                Text("\(h.h) Uhr").font(compact ? .caption2 : .caption.weight(.medium))
                                Image(systemName: WeatherCard.symbol(code: h.code, hour: h.h))
                                    .symbolRenderingMode(.multicolor).font(.system(size: compact ? 18 : 26))
                                    .frame(height: compact ? 22 : 32)
                                Text(WeatherCard.deg(h.temp)).font(compact ? .footnote : .headline)
                                Text(WeatherCard.popLabel(h.pop)).font(.caption2)
                                    .foregroundStyle(h.pop >= 50 ? Color.accentColor : .secondary)
                            }
                            .frame(width: compact ? 44 : 56)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(WeatherCard.spoken(h))
                        }
                    }
                }
            }
        }
        .padding(compact ? 10 : 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: compact ? 14 : 22))
    }
}
