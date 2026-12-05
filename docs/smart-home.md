# Smart Home: Licht, Heizung und Fernseher über den PC

Stand: 2026-12-05, Version 0.4.20. Im Tab „Mehr“ steht der Punkt „Smart Home“ mit drei Abschnitten in dieser
Reihenfolge: „Licht“, „Heizung“, „Fernseher“.

## Wie es gedacht ist

Die App schaltet nichts selbst. Sie bittet das Gateway am PC um eine fest hinterlegte Aktion (Aufruf `smart_home`),
der PC führt sie aus und meldet das Ergebnis zurück. Die Rückmeldung steht fest über der Liste und bleibt beim
Scrollen sichtbar.

Vom Handy kommen keine freien Befehle. Die App schickt nur Namen: beim Fernseher die Aktion, beim Licht die Stimmung
(`wohnzimmer.lesen`), bei der Heizung den Raum und die Gradzahl. Welche Lampen, Werte, Regler und Skripte dazu
gehören, steht ausschließlich am PC.

## Licht

Oben wählst du den Raum: Wohnzimmer, Küche, Bad oder „Alle“. Darunter stehen die Zeilen des Raums.

| Raum | Zeilen |
|---|---|
| Wohnzimmer | Ein, gemütlich · Aus · Lesen · Leseecke hell, Rest gemütlich · Schreibtisch hell, Rest gemütlich · Esstisch hell, Rest gemütlich · Nur Leseecke · Warm hell mit Decke · Warm hell ohne Decke · Hell, grell |
| Küche | Ein · Aus |
| Bad | Ein · Aus |
| Alle | Gemütlich für alle · Wohnung putzen · Putzen beenden, Licht wie vorher |

- „Ein“ ist der Standard des Raums. Im Wohnzimmer ist das die Stimmung gemütlich.
- „Gemütlich für alle“: Wohnzimmer gemütlich, alle anderen Lampen (auch Flur, Schlafzimmer, Balkon) auf ihrem
  Standard. Flur und Schlafzimmer haben keinen eigenen Raum in der App.
- „Wohnung putzen“: alle Lampen voll hell und kühl. Vorher merkt sich der PC den Zustand aller Lampen. „Putzen
  beenden, Licht wie vorher“ stellt ihn wieder her. Ein zweiter Tipp auf „Wohnung putzen“ überschreibt den gemerkten
  Zustand nicht.
- Nach jedem Befehl liest der PC die Lampen bei der Bridge nach. Die Rückmeldung nennt, wie viele Lampen den neuen
  Zustand bestätigen, und jede Lampe mit Namen und Grund, bei der es nicht geklappt hat.
- Grenze: Eine Lampe ohne Strom (Wandschalter aus) meldet die Bridge trotzdem als an. Die Bestätigung heißt deshalb
  „laut Bridge“.
- Geschrieben werden nur einzelne Lampen. Räume, Zonen, Szenen und Automationen der Bridge (auch „Anwesenheit
  simulieren“) bleiben unberührt.

## Heizung

Zwei Räume: Wohnzimmer (die Regler „WZ Klein“ und „WZ groß“ immer zusammen) und Badezimmer.

- Je Raum: Ist-Temperatur, Sollwert, Minus und Plus in halben Grad. Ein Tipp auf den Sollwert öffnet ein Rad von
  8 bis 28 Grad, „Senden“ schickt den gewählten Wert.
- Die Werte kommen beim Öffnen der Seite von der Fritzbox. Die erste Abfrage dauert bis zu 15 Sekunden (Anmeldung),
  danach ein bis zwei Sekunden. „Werte neu abfragen“ holt sie erneut.
- Nach dem Stellen steht oben „… an die Fritzbox gesendet“ und unter dem Raum die Uhrzeit. Die Fritzbox meldet den
  neuen Sollwert sofort, der Regler am Heizkörper holt ihn erst beim nächsten Funkkontakt ab (bis zu 15 Minuten).
  Deshalb sagt die App nie „eingestellt“.
- Steht ein Regler auf „aus“ oder „voll auf“, oder stehen die zwei Regler im Wohnzimmer verschieden, sind Plus und
  Minus grau. Die direkte Auswahl stellt beide auf denselben Wert.
- Hinweise der Fritzbox (Batterie schwach, nicht erreichbar, Fenster offen erkannt) stehen unter dem Raum.
- Die App ändert nur den Sollwert. Zeitpläne, Komfort- und Absenktemperatur bleiben, wie sie sind. Ein Zeitplan der
  Fritzbox kann den Sollwert später wieder ändern.

## Fernseher

„Fernseher einschalten“, „HDMI 2 aktivieren“, „Fernsehen“ und „Fernseher ausschalten“. Ein kalter Fernseher braucht
bis zu 3 Minuten, so lange wartet die App (200 Sekunden) und zeigt, was läuft. Der AV-Receiver lässt sich so nicht
mitschalten (am PC gibt es kein HDMI-CEC).

## Was gebaut ist (App)

- Seite „Smart Home“ (`SmartHomeView.swift`), Zeile im Tab „Mehr“, Ziel `smartHome`
- Räume, Stimmungen, Heizungsräume, Schritte, Parameter und Texte in RelayCore (`SmartHome.swift`, mit Tests)
- UI-Tests gegen das Test-Gateway: `test10_SmartHomeFernseher`, `test16_SmartHomeLicht`, `test17_SmartHomeHeizung`

## Vertrag mit dem Gateway

```
rpc smart_home {"device": "tv", "action": "on" | "off" | "hdmi2" | "tv"}
  → {"ok": true|false, "text": "<Ausgabe des Skripts, letzte Zeilen>"}

rpc smart_home {"device": "light", "action": "<raum>.<stimmung>"}        z. B. "wohnzimmer.lesen", "alle.putzen"
  → {"ok": true|false, "text": "Die Bridge bestätigt 7 von 7 Lampen (7 an, 0 aus)."}

rpc smart_home {"device": "heating", "action": "status"}
  → {"ok": true, "text": "", "rooms": [{"id", "name", "devices": [{"name", "ist", "soll", "mode", "present", "note"}]}]}
rpc smart_home {"device": "heating", "action": "set", "room": "wohnzimmer" | "bad", "temp": 21.5}
  → {"ok": true|false, "text": "Wohnzimmer: 21,5 °C an die Fritzbox gesendet …", "rooms": [...]}
```

- `mode`: `temp` (mit `soll` in Grad), `off` (aus), `on` (voll auf) oder `unknown`.
- Unbekannte Aktion, Stimmung, Raum oder Gradzahl lehnt das Gateway ab (`bad action`, `bad room`, `bad temp`), bevor
  es irgendetwas anspricht. `temp` nur 8 bis 28 in halben Grad.
- Ein älteres Gateway kennt `light` und `heating` nicht und antwortet `bad action`. Die App sagt dann, dass das
  Gateway den Befehl nicht kennt.

## Gateway am PC

Stand 05.12.2026, 21:30: Der Fernseher läuft seit dem 24.11.2026 am echten Gateway. Licht und Heizung sind seit dem
05.12.2026 eingespielt (Gateway-Commit 0689940 in `~/relay`, notifyd um 21:30 neu gestartet). Am echten Gateway
geprüft ist nur Lesendes: Der Heizungsstatus liefert die Werte aller drei Regler von der Fritzbox, und das Gateway
kennt `light` (eine erfundene Stimmung wird mit `bad action` abgelehnt). **Noch nicht ausprobiert:** eine Lampe
schalten und einen Sollwert setzen (siehe `docs/nachtlog.md`, Nachtbau 5. Dezember 2026, 20:52).

- Licht: `smarthome_light.py`. Hue Bridge über CLIP v2, Schlüssel aus `~/.config/hue/zugang.json`. Eine Stimmung ist
  eine Liste von Schritten (Raum, Lampen oder alle; an oder aus, Helligkeit, Farbtemperatur oder Farbe), spätere
  Schritte gewinnen. Was eine Lampe nicht kann, lässt das Gateway weg, die Farbtemperatur begrenzt es auf den Bereich
  der Lampe.
- Heizung: `smarthome_heating.py`. Fritzbox über das AHA-HTTP-Interface (`login_sid.lua?version=2` mit PBKDF2,
  `getdevicelistinfos`, `sethkrtsoll`). Das Passwort holt das Gateway zur Laufzeit über einen eingerichteten Befehl
  und legt es nirgends ab. Die Sitzungskennung bleibt nur im Speicher und wird bis zu 20 Minuten wiederverwendet.
  Nach dem Setzen liest das Gateway den Sollwert bei der Fritzbox zurück.
- Lampen, Stimmungen und Heizungsräume stehen in `~/.config/notifyd/smart_home.yaml` (Aufbau wie der Block
  `smart_home` in der Konfiguration). Das Gateway liest die Datei bei jedem Aufruf, eine Änderung braucht keinen
  Neustart. Die Werte stammen aus der Vault-Notiz „Zuhause steuern Konfiguration“. Neue Namen von Stimmungen zeigt
  die App erst, wenn sie auch in `SmartHome.swift` stehen.

## Grenzen

- Ohne Verbindung zum PC sind alle Zeilen ausgegraut.
- Schlafzimmer, Flur und Balkon lassen sich nur über „Alle“ schalten.
- „Aus“ und „voll auf“ für die Heizung bietet die App nicht an, sie zeigt diese Zustände nur.
