import XCTest
@testable import RelayCore

final class SmartHomeTests: XCTestCase {
    func testActionsAndParams() {
        XCTAssertEqual(SmartHome.tv.map(\.id), ["on", "hdmi2", "tv", "off"])
        XCTAssertEqual(SmartHome.tv.map(\.title), ["Fernseher einschalten", "HDMI 2 aktivieren", "Fernsehen", "Fernseher ausschalten"])
        let p = SmartHome.params(SmartHome.tv[1])
        XCTAssertEqual(p.str("device"), "tv")
        XCTAssertEqual(p.str("action"), "hdmi2")
        // nichts außer Gerät und Aktionsname geht an den PC
        XCTAssertEqual(p.object?.keys.sorted(), ["action", "device"])
    }

    func testOutcomeShowsTheScriptsLastLines() {
        let a = SmartHome.tv[1]
        XCTAssertEqual(SmartHome.outcome(["ok": true, "text": "Fernseher wird geweckt\n\nUmgeschaltet auf HDMI 2\n"], action: a),
                       SmartHome.Outcome(ok: true, text: "Fernseher wird geweckt\nUmgeschaltet auf HDMI 2"))
        XCTAssertEqual(SmartHome.outcome(["ok": false, "text": "Fernseher nicht erreichbar."], action: a),
                       SmartHome.Outcome(ok: false, text: "Fernseher nicht erreichbar."))
        XCTAssertEqual(SmartHome.outcome([:], action: a), SmartHome.Outcome(ok: true, text: "Erledigt: HDMI 2 aktivieren."))
        XCTAssertFalse(SmartHome.outcome(["ok": false], action: a).ok)
    }

    func testFailureTexts() {
        let old = SmartHome.failure(message: "unknown rpc 'smart_home'", remote: true)
        XCTAssertFalse(old.ok)
        XCTAssertTrue(old.text.contains("noch nicht schalten"))
        XCTAssertEqual(SmartHome.failure(message: "bad action", remote: true).text, "Das Gateway meldet: bad action")
        XCTAssertEqual(SmartHome.failure(message: "timeout", remote: false).text, "Keine Antwort vom PC: timeout")
    }

    func testCleanKeepsItShort() {
        XCTAssertEqual(SmartHome.clean("a\nb\nc\nd\ne\n"), "b\nc\nd\ne")
        XCTAssertTrue(SmartHome.clean(String(repeating: "x", count: 900)).hasSuffix(" …"))
    }

    // MARK: Licht

    func testLightRoomsAndActionNames() {
        XCTAssertEqual(SmartHome.lightRooms.map(\.id), ["wohnzimmer", "kueche", "bad", "alle"])
        XCTAssertEqual(SmartHome.lightRooms.map(\.title), ["Wohnzimmer", "Küche", "Bad", "Alle"])
        let wz = SmartHome.lightRoom("wohnzimmer")
        XCTAssertEqual(wz.actions.map(\.id), [
            "wohnzimmer.on", "wohnzimmer.off", "wohnzimmer.lesen", "wohnzimmer.leseecke_hell", "wohnzimmer.schreibtisch_hell",
            "wohnzimmer.esstisch_hell", "wohnzimmer.nur_leseecke", "wohnzimmer.warm_hell", "wohnzimmer.warm_hell_ohne_decke",
            "wohnzimmer.grell",
        ])
        XCTAssertEqual(wz.actions[0].title, "Ein, gemütlich")
        XCTAssertEqual(wz.actions[2].running, "Wohnzimmer: Lesen …")
        XCTAssertEqual(SmartHome.lightRoom("kueche").actions.map(\.id), ["kueche.on", "kueche.off"])
        XCTAssertEqual(SmartHome.lightRoom("bad").actions.map(\.id), ["bad.on", "bad.off"])
        XCTAssertEqual(SmartHome.lightRoom("alle").actions.map(\.id), ["alle.gemuetlich", "alle.putzen", "alle.zurueck"])
        // Schlafzimmer und Flur haben keinen eigenen Raum; eine unbekannte Kennung fällt auf das Wohnzimmer
        XCTAssertEqual(SmartHome.lightRoom("flur").id, "wohnzimmer")
        // jede Kennung nur einmal, und keine gleicht einer Aktion des Fernsehers
        let ids = SmartHome.lightRooms.flatMap { $0.actions.map(\.id) }
        XCTAssertEqual(Set(ids).count, ids.count)
        XCTAssertTrue(Set(ids).isDisjoint(with: SmartHome.tv.map(\.id)))
    }

    func testLightParamsCarryOnlyDeviceAndSceneName() {
        let p = SmartHome.params(SmartHome.lightRoom("alle").actions[1], device: SmartHome.lightDevice)
        XCTAssertEqual(p.str("device"), "light")
        XCTAssertEqual(p.str("action"), "alle.putzen")
        XCTAssertEqual(p.object?.keys.sorted(), ["action", "device"])
    }

    func testLightOutcomeAndOldGateway() {
        let a = SmartHome.lightRoom("wohnzimmer").actions[2]
        XCTAssertEqual(SmartHome.outcome(["ok": true, "text": "Die Bridge bestätigt 7 von 7 Lampen (7 an, 0 aus)."], action: a),
                       SmartHome.Outcome(ok: true, text: "Die Bridge bestätigt 7 von 7 Lampen (7 an, 0 aus)."))
        let bad = SmartHome.outcome(["ok": false, "text": "Nur 6 von 7 Lampen bestätigt.\nNicht geklappt: Hue Go (ist laut Bridge noch aus)."], action: a)
        XCTAssertFalse(bad.ok)
        XCTAssertTrue(bad.text.contains("Hue Go"))
        // ein älteres Gateway lehnt das neue Gerät mit „bad action“ ab
        let old = SmartHome.failure(message: "bad action", remote: true, device: SmartHome.lightDevice)
        XCTAssertTrue(old.text.contains("kennt diesen Licht-Befehl nicht"))
        XCTAssertTrue(SmartHome.failure(message: "unknown rpc 'smart_home'", remote: true, device: SmartHome.lightDevice).text.contains("Licht"))
        XCTAssertEqual(SmartHome.failure(message: "timeout", remote: false, device: SmartHome.lightDevice).text, "Keine Antwort vom PC: timeout")
        // der Fernseher behält seine Meldungen
        XCTAssertEqual(SmartHome.failure(message: "bad action", remote: true).text, "Das Gateway meldet: bad action")
    }
}
