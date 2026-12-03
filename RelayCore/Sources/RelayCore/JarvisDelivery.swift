import Foundation

/// Sicheres Zustellen an Jarvis (Martin, 03.12.2026: „so ne Art wie TCP mit Handshake, … dass klar ist, die Nachricht
/// ist jetzt angekommen auf dem Rechner beziehungsweise KI arbeitet, und falls dem nicht so ist, läuft ein kleiner
/// Timer, alle 10 Sekunden wird es wieder versucht“).
///
/// Zwei Bestätigungen des Gateways je Nachricht, beide als Statuszeile (`rpc_progress` mit `status`) zum `ask`:
/// `received` (am Rechner angekommen, verlangt mit `ack: true`) und `taken` (der Chief hat sie und arbeitet, verlangt
/// mit `status: true`). Ein Gateway, das `received` schickt, sagt das mit `ask_ack` in `hello_ok.config`. Bleibt die
/// erste Bestätigung `retryEvery` Sekunden aus, gilt die Verbindung als tot: Die App verbindet neu und schickt
/// dieselbe Nachricht unter derselben Kennung noch einmal. Das Gateway erkennt die Kennung (`ask_once`) und legt
/// nichts doppelt an.
public enum JarvisDelivery {
    public enum Ack: String, Sendable, Equatable {
        case received, taken
    }

    /// Abstand zwischen zwei Versuchen ohne Bestätigung, und so lange wartet die App auf die erste Bestätigung.
    public static let retryEvery: Double = 10
    /// Im Hintergrund holt die App die Antwort einer schon bestätigten Nachricht höchstens so oft ab. Die Nachricht
    /// ist am Rechner, es eilt nicht, und iOS hält die App ohnehin bald wieder an.
    public static let fetchEveryInBackground: Double = 300
    /// So lange nach dem Wechsel in den Hintergrund meldet sich die Erinnerung, wenn eine Nachricht unbestätigt ist.
    public static let remindAfter: Double = 90
    public static let reminderId = "jarvis-unbestaetigt"

    public static let arrived = "Am Rechner angekommen"
    public static let working = "Angekommen, in Arbeit"
    public static let fetching = "Am Rechner angekommen, hole die Antwort…"
    public static let arrivedOffline = "Am Rechner angekommen. Die Antwort kommt, sobald die Verbindung steht."
    public static let retryHint = ", neuer Versuch etwa alle 10 Sekunden"

    /// Die Bestätigung aus einer Statuszeile; nil bei jeder anderen Zeile.
    public static func ack(_ o: JSON) -> Ack? { Ack(rawValue: o.str("status")) }

    /// Was unter der Nachricht steht, sobald die Statuszeile da ist: „Am Rechner angekommen“, danach „Chief arbeitet
    /// daran“ (mit dem Namen dessen, der sie hat). nil bei jeder anderen Zeile.
    public static func label(_ o: JSON) -> String? {
        switch ack(o) {
        case .received: return arrived
        case .taken:
            let name = o.str("name").trimmingCharacters(in: .whitespacesAndNewlines)
            return "\(name.isEmpty ? "Jarvis" : name) arbeitet daran"
        case nil: return nil
        }
    }

    /// Was gemerkt wird: `taken` ersetzt `received`, nie umgekehrt (Zeilen einer Wiederholung kommen in derselben
    /// Reihenfolge noch einmal).
    public static func merged(_ old: String?, _ new: Ack) -> String {
        old == Ack.taken.rawValue ? Ack.taken.rawValue : new.rawValue
    }

    /// Die gemerkte Bestätigung als Zeile, wenn die Statuszeile selbst nicht mehr vorliegt (nach einem Neustart).
    public static func label(stored ack: String?) -> String? {
        switch ack.flatMap(Ack.init(rawValue:)) {
        case .received: return arrived
        case .taken: return working
        case nil: return nil
        }
    }

    /// Nachrichten an Jarvis, die noch nicht am Rechner bestätigt sind (wartend oder unterwegs).
    public static func unconfirmed(_ items: [OutItem]) -> [OutItem] {
        items.filter { JarvisOutbox.isJarvis($0.key) && ($0.state == .queued || $0.state == .sending) && $0.ack == nil }
    }

    /// Wartet etwas auf die nächste Verbindung? Dann verbindet die App im Takt von `retryEvery` neu.
    public static func waiting(_ items: [OutItem]) -> Bool {
        items.contains { JarvisOutbox.isJarvis($0.key) && $0.state == .queued }
    }

    /// Die Wache über einem laufenden `ask`: Das Gateway bestätigt den Empfang (`acks`), aber seit `quiet` Sekunden
    /// stehender Verbindung kam weder Bestätigung noch Antwort. Dann ist die Verbindung tot, auch wenn sie noch als
    /// verbunden gilt (Funkloch, Netzwechsel). Ohne `acks` (älteres Gateway) wartet die App wie bisher.
    public static func silent(acks: Bool, heard: Bool, quiet: Double) -> Bool {
        acks && !heard && quiet >= retryEvery
    }

    /// Darf diese wartende Nachricht jetzt (wieder) hinaus? Eine, die noch nie hinausging, sofort. Sonst frühestens
    /// `retryEvery` nach ihrem letzten Versuch; im Hintergrund eine schon bestätigte erst nach
    /// `fetchEveryInBackground` (dann geht es nur noch um die Antwort).
    public static func due(_ i: OutItem, lastTry: Double?, now: Double, foreground: Bool) -> Bool {
        guard let lastTry, i.tries > 0 else { return true }
        let gap = (!foreground && i.ack != nil) ? fetchEveryInBackground : retryEvery
        return now - lastTry >= gap
    }

    /// Pause vor dem nächsten Verbindungsversuch: Wartet eine Nachricht an Jarvis, nie länger als `retryEvery`
    /// (sonst wächst die Pause bis 30 s, beim schlafenden PC bis 5 min).
    public static func reconnectWait(_ wait: Double, waiting: Bool) -> Double {
        waiting ? min(wait, retryEvery) : wait
    }

    /// Wann iOS die App im Hintergrund frühestens wieder wecken soll: bald, solange etwas unbestätigt ist. Wann es
    /// wirklich geschieht, entscheidet iOS.
    public static func refreshDelay(unconfirmed: Bool) -> Double { unconfirmed ? 60 : 15 * 60 }

    /// Die Erinnerung, die sich meldet, wenn die App im Hintergrund angehalten oder geschlossen wurde, bevor alles
    /// bestätigt war. iOS lässt eine geschlossene App nicht senden: Der Weg dann ist, Relay zu öffnen.
    public static func reminder(_ open: [OutItem]) -> (title: String, body: String)? {
        guard let first = open.first else { return nil }
        let title = open.count == 1 ? "Nachricht an Jarvis wartet noch" : "\(open.count) Nachrichten an Jarvis warten noch"
        let what = String(JarvisOutbox.shownText(first).prefix(80))
        let body = open.count == 1
            ? "„\(what)“ ist noch nicht am Rechner angekommen. Relay öffnen, dann geht sie von selbst raus."
            : "Sie sind noch nicht am Rechner angekommen, zuerst „\(what)“. Relay öffnen, dann gehen sie von selbst raus."
        return (title, body)
    }
}
