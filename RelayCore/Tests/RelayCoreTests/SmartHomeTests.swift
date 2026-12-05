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

    // MARK: Heizung

    private var heatingReply: JSON {
        let klein: JSON = ["name": "WZ Klein", "ist": 21.5, "soll": 20, "mode": "temp", "present": true, "note": ""]
        let gross: JSON = ["name": "WZ groß", "ist": 21, "soll": 20, "mode": "temp", "present": true, "note": "Batterie schwach"]
        let regler: JSON = ["name": "Badezimmer", "ist": 19, "soll": .null, "mode": "off", "present": true, "note": ""]
        let wz: JSON = ["id": "wohnzimmer", "name": "Wohnzimmer", "devices": .array([klein, gross])]
        let bad: JSON = ["id": "bad", "name": "Badezimmer", "devices": .array([regler])]
        return ["ok": true, "text": "", "rooms": .array([wz, bad])]
    }

    func testHeatingRoomsFromReply() {
        let rooms = SmartHome.heatingRooms(heatingReply)
        XCTAssertEqual(rooms.map(\.id), ["wohnzimmer", "bad"])
        let wz = rooms[0]
        XCTAssertEqual(wz.soll, 20)
        XCTAssertEqual(wz.sollShort, "20,0 °C")
        XCTAssertEqual(wz.istText, "WZ Klein 21,5 °C, WZ groß 21,0 °C")
        XCTAssertEqual(wz.infoLines, ["Ist WZ Klein 21,5 °C, WZ groß 21,0 °C", "WZ groß: Batterie schwach"])
        let bad = rooms[1]
        XCTAssertNil(bad.soll)
        XCTAssertEqual(bad.sollShort, "aus")
        XCTAssertEqual(bad.istText, "19,0 °C")
        XCTAssertEqual(bad.infoLines, ["Ist 19,0 °C"])
        XCTAssertEqual(bad.suggested, 20)
        XCTAssertEqual(wz.suggested, 20)
        XCTAssertNil(SmartHome.heatingStatusError(heatingReply))
        let nameless: JSON = ["name": "ohne Kennung"]
        XCTAssertEqual(SmartHome.heatingRooms(["rooms": .array([nameless])]), [])
    }

    func testHeatingStepsInHalfDegreesInsideTheRange() {
        func room(_ soll: Double?, mode: String = "temp") -> SmartHome.HeatingRoom {
            SmartHome.HeatingRoom(id: "bad", name: "Badezimmer", devices: [SmartHome.HeatingDevice(name: "Badezimmer", ist: 19, soll: soll, mode: mode)])
        }
        XCTAssertEqual(room(21).stepped(SmartHome.heatingStep), 21.5)
        XCTAssertEqual(room(21).stepped(-SmartHome.heatingStep), 20.5)
        XCTAssertNil(room(28).stepped(0.5))
        XCTAssertNil(room(8).stepped(-0.5))
        XCTAssertEqual(room(27.5).stepped(0.5), 28)
        // aus oder voll auf: kein Schritt, nur die direkte Eingabe
        XCTAssertNil(room(nil, mode: "off").stepped(0.5))
        XCTAssertEqual(room(nil, mode: "on").sollShort, "voll auf")
        XCTAssertEqual(room(nil, mode: "unknown").sollShort, "unbekannt")
        XCTAssertEqual(SmartHome.heatingValues.first, 8)
        XCTAssertEqual(SmartHome.heatingValues.last, 28)
        XCTAssertEqual(SmartHome.heatingValues.count, 41)
        XCTAssertTrue(SmartHome.heatingValues.contains(21.5))
    }

    func testHeatingRoomWithDifferentControls() {
        let room = SmartHome.HeatingRoom(id: "wohnzimmer", name: "Wohnzimmer", devices: [
            SmartHome.HeatingDevice(name: "WZ Klein", ist: 21, soll: 20, mode: "temp"),
            SmartHome.HeatingDevice(name: "WZ groß", ist: 21, soll: 21.5, mode: "temp", present: false, note: "nicht erreichbar"),
        ])
        XCTAssertNil(room.soll)
        XCTAssertEqual(room.sollShort, "ungleich")
        XCTAssertNil(room.stepped(0.5))
        XCTAssertEqual(room.istText, "21,0 °C")
        XCTAssertEqual(room.infoLines, ["Ist 21,0 °C", "Soll WZ Klein 20,0 °C, WZ groß 21,5 °C", "WZ groß: nicht erreichbar"])
        let single = SmartHome.HeatingRoom(id: "bad", name: "Badezimmer", devices: [
            SmartHome.HeatingDevice(name: "Badezimmer", ist: nil, soll: 20, mode: "temp", present: false, note: "nicht erreichbar"),
        ])
        XCTAssertEqual(single.infoLines, ["Ist unbekannt", "Nicht erreichbar"])
    }

    func testHeatingParamsAndTexts() {
        XCTAssertEqual(SmartHome.heatingStatusParams.str("device"), "heating")
        XCTAssertEqual(SmartHome.heatingStatusParams.str("action"), "status")
        let p = SmartHome.heatingSetParams(room: "wohnzimmer", temp: 21.5)
        XCTAssertEqual(p.str("action"), "set")
        XCTAssertEqual(p.str("room"), "wohnzimmer")
        XCTAssertEqual(p.num("temp"), 21.5)
        XCTAssertEqual(p.object?.keys.sorted(), ["action", "device", "room", "temp"])
        XCTAssertEqual(SmartHome.temp(21.5), "21,5 °C")
        XCTAssertEqual(SmartHome.temp(8), "8,0 °C")
        // nach dem Setzen heißt es „gesendet“, nie „eingestellt“
        let sent = SmartHome.heatingOutcome(["ok": true])
        XCTAssertTrue(sent.ok)
        XCTAssertTrue(sent.text.contains("An die Fritzbox gesendet"))
        XCTAssertTrue(sent.text.contains("bis zu 15 Minuten"))
        XCTAssertFalse(sent.text.contains("eingestellt"))
        XCTAssertTrue(SmartHome.heatingSentNote(time: "19:02").contains("Um 19:02 an die Fritzbox gesendet"))
        XCTAssertFalse(SmartHome.heatingSentNote(time: "19:02").contains("eingestellt"))
        let failed = SmartHome.heatingOutcome(["ok": false, "text": "Nicht geklappt: WZ groß (die Fritzbox meldet den neuen Sollwert nicht zurück)."])
        XCTAssertFalse(failed.ok)
        XCTAssertTrue(failed.text.contains("WZ groß"))
        let down: JSON = ["ok": false, "text": "Die Fritzbox antwortet nicht (timed out).", "rooms": .array([])]
        XCTAssertEqual(SmartHome.heatingStatusError(down), "Die Fritzbox antwortet nicht (timed out).")
        let empty: JSON = ["ok": true, "rooms": .array([])]
        XCTAssertEqual(SmartHome.heatingStatusError(empty), "Die Fritzbox hat keine Regler gemeldet.")
        XCTAssertTrue(SmartHome.failure(message: "bad action", remote: true, device: SmartHome.heatingDevice).text.contains("Heizung noch nicht steuern"))
        XCTAssertEqual(SmartHome.failure(message: "bad temp", remote: true, device: SmartHome.heatingDevice).text, "Das Gateway meldet: bad temp")
    }
}
