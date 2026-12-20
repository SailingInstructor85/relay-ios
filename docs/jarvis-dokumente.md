# Jarvis gibt Dokumente, Bilder und Webseiten im Chat mit

Seit 0.4.16 (Martin, 30.11.2026). Anlass: Unterwegs zur Werkstatt fehlte der Kostenvoranschlag als PDF. Eine Datei,
die ein Agent am PC über die Claude-App verschickt, landet dort und nicht in Relay.

## Was die App tut

Nennt eine Antwort im Jarvis-Chat eine Datei vom PC mit vollem Pfad, steht die Datei unter der Antwort als Marke
(Symbol oder Vorschaubild, Name, Größe). Das gilt für Antworten auf eine Frage genauso wie für Rückmeldungen, die
der Chief von sich aus schreibt.

- Antippen öffnet die Vorschau: PDF, Bild mit Zoom, Text, Markdown, alles andere über die Vorschau von iOS.
- In der Vorschau oben rechts: Teilen (an jede App, AirDrop, Drucken) und „Teilen oder sichern“ (in Dateien ablegen).
- Langes Drücken auf die Marke: Teilen, Sichern, Pfad kopieren.
- Ein Markdown-Link auf eine Datei ist zusätzlich im Text antippbar und öffnet dieselbe Vorschau.

Die Datei wird erst beim Öffnen vom PC geladen (höchstens 100 MB). Was einmal geladen ist, öffnet sich danach auch
ohne Verbindung, solange iOS den Zwischenspeicher der App nicht geleert hat. Eine Marke, die einmal bestätigt war,
bleibt auch ohne Verbindung stehen.

## Bilder und Diagramme (seit 0.4.25)

Martin, 20.12.2026 (H-1013): Rückmeldung soll auch in Bildern kommen, nicht nur in Sprache.

Ist die Datei ein Bild (PNG, JPG, GIF, WebP, HEIC, BMP, AVIF, SVG), steht sie nicht als Marke da, sondern gleich als
Vorschaubild in der Breite des Chats. Es steht unter dem Text der Antwort, in der Reihenfolge der Nennung, nicht
mitten im Satz.

- Antippen öffnet das Bild im Vollbild. Mit zwei Fingern lässt es sich aufziehen, Doppeltipp vergrößert.
- Langes Drücken: Teilen, Sichern, Pfad kopieren, wie bei der Marke.
- Die Stimme sagt „Bild: Dateiname“, nicht den Pfad und nicht den Text des Links. Das gilt für den Markdown-Link,
  das eingebundene Bild (`![…](…)`), den Pfad in Code-Zeichen und den Pfad frei im Satz.
- Rasterbilder holt die App verkleinert vom PC (längste Kante 1280 Punkte, `file_get` mit `thumb`). Erst das Vollbild
  lädt das Original. Liefert der PC kein verkleinertes Bild, nimmt die App das Original bis 8 MB.
- Eine SVG-Datei (bis 5 MB) zeichnet die App selbst, auf weißem Grund. Skripte in der Datei laufen dabei nicht. Die
  Dateiansicht zeigt SVG seitdem überall als Bild mit Zoom, der Quelltext steht hinter dem Knopf oben rechts.
- Lässt sich ein Bild nicht laden (zu groß, kein lesbares Bild), steht die gewohnte Marke da.

Logik: `JarvisImages` in RelayCore, Tests `JarvisImagesTests`.

## Webseiten im Pop-up (seit 0.4.25)

Ein Link in einer Antwort auf eine https-Seite oder auf eine HTML-Datei vom PC öffnet sich in einem Blatt innerhalb
von Relay, die App bleibt offen. Das gilt für den Link im Text und für die Marke einer HTML-Datei unter der Antwort.

- Im Blatt: „Schließen“, „Neu laden“, „Seite zurück“ (wenn es eine gibt). JavaScript ist an.
- Seite aus dem Netz: „In Safari öffnen“ öffnet die gerade gezeigte Adresse in Safari.
- Datei vom PC: „Teilen“ gibt die HTML-Datei weiter. Safari kennt die Datei nicht, den Knopf gibt es dort nicht.
- Eine HTML-Datei lädt mit ihren Bildern, Stilen und Skripten aus demselben Ordner und aus Unterordnern. Jede Datei
  holt die App einzeln vom PC. Nichts außerhalb des Ordners der Seite, nichts aus versteckten Ordnern, nichts mit
  Zugangsdaten. Was die Seite aus dem Netz nachlädt (https), lädt die Web-Ansicht direkt.
- Links mit http ohne s, `mailto:` und `tel:` gehen wie bisher ans System.

Grenzen:

- Eine HTML-Datei vom PC braucht die Verbindung zum PC (schon geladene Dateien kommen aus dem Zwischenspeicher).
- Die Web-Ansicht hat eigene Cookies. Eine Seite, die eine Anmeldung braucht (claude.ai ohne veröffentlichtes
  Artefakt), fragt dort noch einmal danach. Dafür gibt es „In Safari öffnen“.
- Eine Seite vom PC darf per Skript Dateien aus ihrem eigenen Ordner lesen und Adressen im Netz aufrufen. Deshalb
  nur Seiten öffnen, die ein eigener Agent gebaut hat.

Logik: `JarvisWeb` in RelayCore, Tests `JarvisWebTests`. Die Dateien einer Seite vom PC gibt `PCFileHandler` an die
Web-Ansicht (Schema `relay-pc`).

## Wie Jarvis eine Datei mitgibt

Es gibt kein eigenes Werkzeug und keinen eigenen Aufruf. Der Pfad im Antworttext genügt, in einer dieser Formen:

| Form | Beispiel |
|---|---|
| Markdown-Link | `[Kostenvoranschlag](~/Dokumente/Auto/kva.pdf)` |
| Markdown-Link, Pfad mit Leerzeichen | `[Kostenvoranschlag](<~/Dokumente/Mein Auto/kva.pdf>)` |
| Pfad in Code-Zeichen (Leerzeichen erlaubt) | `` `/home/martin/Dokumente/Mein Auto/kva.pdf` `` |
| Pfad frei im Satz (ohne Leerzeichen) | `~/Dokumente/Auto/kva.pdf` |

Am saubersten ist der Markdown-Link: Im Chat steht dann der Name statt des Pfads, und die Stimme liest nur den Namen.
Bei einem Pfad in Code-Zeichen oder frei im Satz liest die Stimme den Dateinamen.

Pfade in Codeblöcken (drei Backticks) zählen nicht, damit die Ausgabe eines Befehls keine Marken erzeugt. In
Code-Zeichen muss der Pfad allein stehen, ein Befehl mit einem Pfad darin ist kein Dokument. Je Antwort gibt es
höchstens sechs Marken.

## Was herausgegeben wird

Zwei Stufen, beide müssen zustimmen:

1. Die App erkennt nur Dateien aus dem Home (`~/…` oder `/home/<name>/…`) mit Dateiendung. Nichts aus versteckten
   Ordnern (alles, was mit einem Punkt beginnt, also auch `.ssh`, `.config`, `.local`), keine Schlüssel- und
   Tresordateien (`.pem`, `.key`, `.kdbx`, `.env`, `.gpg` und ähnliche, `id_…`) und keine Datei, deren Name nach
   Zugangsdaten klingt („Passwort“, „Kennwort“, „Zugangsdaten“, „credential“, „secret“). Für so einen Pfad fragt die
   App den PC gar nicht erst. Logik: `JarvisFiles` in RelayCore, Tests `JarvisFilesTests`.
2. Das Gateway prüft jeden Abruf selbst (`file_info`, `file_get`): nur echte Dateien des Nutzers, seine eigene
   Sperrliste für Schlüssel, Browserprofile und Zugangsdaten gilt unverändert.

Eine Marke erscheint nur, wenn das Gateway die Datei bestätigt. Ein Pfad, den es nicht gibt (Tippfehler, verschobene
Datei), bleibt einfach Text. Unbekannte Pfade schlägt die App nur für die 20 jüngsten Antworten nach.

## Was am PC noch fehlt

Am Gateway nichts: Die App nutzt `file_info` und `file_get`, die es für den Sitzungs-Chat schon gibt.

Verlässlich wird es erst, wenn Jarvis und der Chief wissen, dass sie Dateien so mitgeben können. Agenten nennen
Dateien oft von selbst mit vollem Pfad, dann klappt es schon jetzt. Für den Prompt am PC (Jarvis und Chief) dieser Satz:

> Soll Martin eine Datei vom PC am Handy bekommen (PDF, Bild, Notiz), schreib sie als Markdown-Link mit vollem Pfad in
> deine Antwort, zum Beispiel `[Kostenvoranschlag](<~/Dokumente/Auto/kva.pdf>)`. Relay zeigt sie dann unter der
> Antwort als antippbare Datei mit Vorschau und Teilen. Nur Dateien aus dem Home, nichts aus versteckten Ordnern,
> nichts mit Zugangsdaten. Prüf vorher, dass es die Datei gibt.

Ergänzung seit 0.4.25 (Bilder und Webseiten):

> Ein Bild (PNG, JPG, SVG) zeigt Relay gleich als Vorschaubild in der Antwort. Willst du Martin etwas zeigen (Diagramm,
> Skizze, Foto), erzeug die Datei im Home und verlinke sie so. Eine HTML-Datei oder eine https-Adresse öffnet Relay
> in einem Pop-up mit Web-Ansicht. Bilder und Skripte der HTML-Datei müssen im selben Ordner oder darunter liegen.

Der Prompt liegt am PC und gehört nicht zu diesem Repo, er ist mit diesem Bau nicht geändert.

## Stand

Geprüft wird im Simulator der CI gegen das Mock-Gateway: `JarvisTests.test33_JarvisGivesDocument` (Marke und
Vorschau), `test35_JarvisShowsImagesInline` (PNG und SVG als Vorschaubild, Vollbild), `test36_JarvisOpensWebPageInSheet`
(HTML-Datei im Pop-up mit ihrem Bild aus demselben Ordner). Am iPhone mit echten Dateien aus `~/Dokumente` noch nicht
ausprobiert.
