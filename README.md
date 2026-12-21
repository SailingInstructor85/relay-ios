# Relay für iPhone

Native SwiftUI-App für [Relay](https://github.com/chart21/relay): Sie verbindet das iPhone per SSH mit dem
Relay-Gateway (`notifyd`) auf dem Linux-Desktop und bildet den Kern der Android-App nach. Getestet ist sie für ein
iPhone 16 Pro (iOS 17 oder neuer).

## Funktionen (Version 0.2)

- **SSH wie bei Android:** eigener Ed25519-Schlüssel im iOS-Schlüsselbund, Host-Key-Pinning beim ersten Verbinden (TOFU),
  nur der `serve`-Kanal von `notifyd ssh-entry`, kein Shell-Zugang
- **Sitzungsliste** über alle Konten: zuerst „Wartet auf dich“, dann „Arbeitet“, „Bereit“ und „Beendet“; dazu Suche,
  Anheften, „Erledigt“ (Wischen nach rechts) und Schließen (Wischen nach links)
- **Chat pro Sitzung:** Transkript mit Nachladen älterer Nachrichten, Live-Anhänge (`watch`), eingeklappte
  Werkzeugaufrufe, Codeblöcke, Statuszeile während die Sitzung arbeitet. Lesemodus über den Eintrag „Lesemodus“ im Sitzungsmenü (oben rechts, dort auch der Live-Bildschirm;
  Leisten und Tastatur weg, der Verlauf füllt den Bildschirm). Die Tastatur schließt der runde Knopf „Tastatur ausblenden“ rechts über dem Eingabefeld
  (erscheint, sobald die Tastatur offen ist), ein Tipp in den Verlauf oder Wischen nach unten. Slash-Befehle und „Esc senden“ stehen im Befehlsmenü („/“ links
  an der Eingabeleiste). Dort schließt seit 0.4.9 der Eintrag „/exit · Sitzung schließen“ (bei Codex „/quit“) die Sitzung ganz: Nach einer
  kurzen Nachfrage wird der Agent beendet und die Sitzung am PC geschlossen, das Gespräch bleibt und lässt sich wieder öffnen. Dasselbe
  passiert, wenn du „/exit“ von Hand sendest. Im Kopf steht unter dem Namen, welcher Agent in der Sitzung arbeitet
  (Claude oder Codex, farbig mit Symbol), dahinter Modell, Ordner und Kontext; dieselbe Angabe steht unten im Sitzungsmenü.
- **Antwortkarten** für Fragen, Auswahllisten (`/model`, Berechtigungsabfragen, Plan-Freigabe) und Panels (`/usage`,
  `/status`), mit `expect_menu`, damit eine veraltete Karte keinen neuen Dialog beantwortet
- **Live-Bildschirm** (tmux-Aufnahme) mit Tastenleiste: Esc, Enter, Pfeiltasten, Tab, Ctrl-C, Ziffern
- **Neue Sitzung:** Konto wählen (Claude oder Codex), erste Nachricht. Als Startordner ist der Vault-Ordner vorgewählt
  (Einstellungen → Ablage), ein anderer lässt sich aus den zuletzt benutzten, per Suche oder durch Blättern wählen
- **Anhänge:** Fotos und Dateien hochladen, der Pfad landet in der Nachricht. Aus der Mediathek gehen mehrere Fotos
  und Videos auf einmal: Sie stehen erst als Vorschau über der Eingabe und gehen mit „N Fotos hochladen“ (oder Senden)
  gemeinsam hoch.
- **Kalender:** Karte auf „Heute“ mit den Terminen von heute und morgen, ein Tipp öffnet die Wochenliste (nur zur
  Ansicht, die Termine kommen vom Gateway). Seit 0.4.12 merkt sich Relay den zuletzt geladenen Stand und zeigt ihn auch
  ohne Verbindung zum PC, mit dem Hinweis „Stand von …“.
- **Nutzung & Limits** pro Konto, **RAM-Monitor** mit Schließen und Wiederöffnen
- **Tastatur schließen, überall:** Seit 0.4.23 gibt es den runden Knopf „Tastatur ausblenden“ in jeder Ansicht, in der
  getippt wird (Jarvis-Feld, Heute, Dein Zug, Posteingang, Suche, Hinweise, Einstellungen, Blätter mit Eingabefeld),
  nicht nur im Sitzungs-Chat. Er steht rechts über der Eingabe oder in einem schmalen Streifen direkt über der Tastatur
  und verdeckt weder Senden noch Mikrofon. Wischen nach unten schließt die Tastatur ebenfalls. Beim Wechsel der Seite
  (zurück ins Hauptmenü, anderer Tab, weiter in eine Unterseite) geht sie von selbst zu, der getippte Text bleibt.
- **Jarvis per Sprache:** Jarvis ist der eingebaute Sprachassistent von Relay für Fragen an das Gateway (kein Agent
  von Christopher). Mikrofon antippen und sprechen. Nach einer Sprechpause fragt Jarvis von selbst (seit 0.4.16 nach 8 Sekunden
  statt 3, einstellbar im Jarvis-Menü unter „Sprechpause bis zum Senden“; in den letzten 3 Sekunden zeigt ein Hinweis
  mit Countdown das nahende Ende, Weitersprechen nimmt weiter auf; Folgerunden im Gesprächsmodus bleiben bei
  3 Sekunden); der rote Knopf
  beendet die Aufnahme und legt den Text ins Schreibfeld, Senden während der Aufnahme schickt ihn gleich ab. Die
  Erkennung läuft auf dem iPhone und nutzt das Vokabular des Gateways (`voice_vocab`). Die Antwort wird Satz für Satz
  vorgelesen. Seit 0.4.6 kann Jarvis Deutsch mit Supertonic 3 (Stimme M2) sprechen, auf dem iPhone und ohne Netz:
  Einstellungen → „Sprache und Stimme“ → „Stimme Deutsch“ → „Supertonic 3 (M2)“, dann einmalig „Modell laden“ (rund
  400 MB). Die Apple-Stimme bleibt voreingestellt und springt ein, wenn das Modell fehlt oder scheitert
  (`docs/jarvis-stimme.md`). Seit 0.4.8 spricht Supertonic Wörter aus einer kleinen Ausspracheliste in
  eigener Schreibweise (zuerst „Chief“). Seit 0.4.11 bleibt der Bildschirm an, solange eine gesprochene Frage auf
  ihre Antwort wartet. Sperrt sich das iPhone trotzdem, rechnet Supertonic auf dem Prozessor weiter, und eine
  Antwort, die im Hintergrund nicht zu hören wäre, liest Jarvis vor, sobald Relay wieder offen ist (bis zu zwei
  Minuten später). Seit 0.4.12 berechnet Relay den Ton der ganzen Antwort voraus und hält den Bildschirm an, solange
  Jarvis vorliest, damit eine begonnene Antwort in derselben Stimme zu Ende läuft. Nach Fehlern pausiert Supertonic
  nur für den Rest der Antwort, die nächste beginnt wieder damit. Auch „Vorlesen“ bei Rückfragen, Meldungen und
  Chat-Nachrichten spricht seitdem mit Supertonic. Im Gesprächsmodus hört Jarvis danach wieder zu. In den Antworten lässt sich per langem Drücken Text
  markieren und in Teilen kopieren. Der Kurzbefehl „Jarvis in Relay“ funktioniert per Siri
  oder über die Aktionstaste. Eine Trennlinie im Verlauf zeigt, wo am PC ein neues Gespräch begonnen hat (jeden Tag um
  4 Uhr): Was davor steht, weiß Jarvis nicht mehr. Details und der geplante Knopf „Neues Gespräch beginnen“:
  `docs/jarvis-kontext.md`. Die Büroklammer links am Eingabefeld gibt Fotos und Dokumente in den Chat
  (Fotos, Screenshots oder Videos aus der Mediathek, Kamera, Bild aus der Zwischenablage, Datei): Sie stehen als Marken
  über der Eingabe, Bilder mit Vorschau, und gehen mit der nächsten Nachricht, getippt oder gesprochen, als Upload an
  den PC. Jarvis bekommt die Pfade mit deinem Auftrag und gibt Bild oder Dokument an die passende Sitzung weiter oder
  startet eine neue dafür, die es dort ablegt, wo es hingehört (ein Bild zum Beispiel in der Notiz des Vorgangs).
  Lesen kann er die Datei selbst nicht. Seit 0.4.9 kennzeichnet die App einen solchen Upload beim Senden (`upload: true`), damit das
  Gateway ihn als eigenen Vorgang führt, auch wenn gerade eine Rückfrage offen ist. Eine offene Rückfrage beantwortet nur, was du ohne
  Anhang tippst oder sprichst. Das Gateway wertet das Kennzeichen seit dem 03.12.2026 aus (an dem Tag eingespielt,
  `docs/nachtlog.md`).
- **Jarvis-Feld parallel (seit 0.4.10):** Eine Frage sperrt das Feld nicht mehr. Während eine Antwort aussteht, geht die
  nächste Nachricht sofort raus, jede Antwort landet bei ihrer Frage. Unter der Frage steht, wie weit sie ist: erst
  „Am Rechner angekommen“, dann „Chief arbeitet daran“ (bis 0.4.18 „Chief hat es“). Ergebnisse, die der Chief später von sich aus meldet, stehen mit ihrem Thema als
  Überschrift im Chat und werden mit „Antworten vorlesen“ gelesen; ist der Chat zu, kommt eine Mitteilung, die Jarvis
  öffnet. Im Jarvis-Menü steht „Chief ablösen“: Der Chief schreibt seine Notizen, danach beginnt am PC eine frische
  Sitzung (nicht, solange bei ihm Hintergrundarbeit läuft). Statuszeile, Rückmeldungen und Ablösung brauchen die
  Gateway-Ergänzung vom 26.11.2026. Sie ist seit dem 03.12.2026 eingespielt (`docs/nachtlog.md` und
  `docs/jarvis-kontext.md`).
- **Jarvis ohne Verbindung (seit 0.4.13):** Was du im Jarvis-Feld oder in der Eingabeleiste auf „Heute“ tippst oder
  einsprichst, während der PC nicht erreichbar ist, geht nicht mehr verloren. Die Nachricht steht grau im Verlauf mit
  „wartet auf Verbindung“ (ohne Netz „wartet auf Netz“), bleibt auch nach einem Neustart der App und geht von selbst
  an Jarvis, sobald die Verbindung steht, mehrere in der Reihenfolge, in der du sie geschrieben hast. Die Antwort steht
  danach im Verlauf. War die Frage eingesprochen und ist Relay gerade offen, liest Jarvis sie vor, sonst kommt eine
  Mitteilung. Angehängte Fotos und Dokumente warten mit und werden erst dann hochgeladen. Ein Tipp auf eine wartende
  Nachricht bietet „Jetzt senden“, „Bearbeiten“ und „Löschen“. Wie die App danach sicherstellt, dass die Nachricht ankommt,
  steht im nächsten Punkt.
- **Jarvis: sicher zugestellt (seit 0.4.19):** Was du im Jarvis-Feld tippst oder einsprichst, liegt vom Absenden an
  auf dem iPhone auf Platte und bleibt dort, bis die Antwort da ist. Der Rechner bestätigt jede Nachricht zweimal,
  beides steht unter der Nachricht: „Am Rechner angekommen“ und danach „Chief arbeitet daran“. Kommt die erste
  Bestätigung nicht innerhalb von 10 Sekunden, hält die App die Verbindung für tot, verbindet neu und schickt
  dieselbe Nachricht noch einmal, etwa alle 10 Sekunden, bis sie bestätigt ist. Ohne Netz wartet sie auf das Netz
  („wartet auf Netz“). „Erneut senden“ musst du dafür nicht mehr tippen. Jede Nachricht trägt eine Kennung, an der
  der Rechner Wiederholungen erkennt: Der Chief bekommt sie genau einmal, auch wenn das Gateway zwischendurch neu
  startet. Ist die Nachricht bestätigt und reißt die Verbindung danach, steht dort „Am Rechner angekommen. Die
  Antwort kommt, sobald die Verbindung steht.“, und die App holt nur noch die Antwort ab. „Erneut senden“ gibt es
  nur noch, wenn der Rechner eine Nachricht ausdrücklich ablehnt, oder an einem älteren Gateway ohne diese
  Bestätigung.
  Im Hintergrund: Verlässt du Relay, während etwas unbestätigt ist, sendet die App in der Nachlaufzeit weiter, die
  iOS gewährt (rund 30 Sekunden), und bittet iOS um einen baldigen Hintergrundabruf. Wann iOS den gewährt, bestimmt
  iOS (oft erst nach Minuten bis Stunden). Grenzen von iOS: Eine angehaltene App kann nicht senden, und eine App,
  die du im App-Umschalter wegwischst, startet iOS im Hintergrund gar nicht mehr. Relay spricht den PC über SSH an,
  dafür gibt es bei iOS keinen Hintergrund-Upload wie für Web-Adressen. Der nächstbeste Weg ist gebaut: Ist nach
  rund 90 Sekunden im Hintergrund noch etwas unbestätigt, kommt die Mitteilung „Nachricht an Jarvis wartet noch“.
  Ein Tipp öffnet Relay, und die Nachricht geht von selbst hinaus. Die Mitteilung kommt auch, wenn die App
  inzwischen geschlossen ist. Bestätigt der Rechner vorher, kommt sie nicht.
- **Alle Sitzungen beenden** (Menü der Sitzungsliste): Jede gewählte Sitzung schreibt ihren Eintrag ins Agenten-Log
  der Daily Note und ihre Übergabe, dann beendet das Gateway sie. Sitzungen mit offener Auswahl oder Freigabe am PC
  bleiben mit Grund offen. Das Gateway schickt Nachrichten mit getrenntem Enter und prüft, ob das Eingabefeld am PC
  danach leer ist; bleibt Text stehen, meldet die App das, statt still zu scheitern.
- **Mitteilungen** bei „fertig“ und „wartet“. Direkt aus der Mitteilung antworten, „Erledigt“ setzen oder die
  Sitzung stummschalten. Bis zu drei verpasste Ereignisse kommen einzeln, mehr als Zusammenfassung.
- **Hintergrundaktualisierung:** Ist die App zu, verbindet sie sich ab und zu kurz und meldet Verpasstes. iOS bestimmt
  den Zeitpunkt, meist alle 15 bis 60 Minuten.
- **Suche im Verlauf** einer Sitzung, ein Treffer springt an die Stelle im Chat
- **Vorlesen auf Knopfdruck:** Lautsprecher-Symbol unter jeder Agentenantwort, „Letzte Antwort vorlesen“ im
  Sitzungsmenü, Leiste mit Pause und Stopp über der Eingabe. „Frage vorlesen“ liest nur die Frage mit Optionen und
  Empfehlung vor (Langdruck-Menü, Sitzungsmenü, Fragekarten, Rückfragen unter „Hinweise“). Codeblöcke werden
  übersprungen, Pfade beim Dateinamen genannt, Links als „Link“.
- **Rückfragen der Agenten:** Karten im Tab „Dein Zug“ mit Antwortfeld, „Ja (Empfehlung)“, „Antworten“ und einem
  kleinen „Erledigt“ (schließt ohne Antwort, nach Nachfrage). Sind beim Öffnen der App Rückfragen offen, zeigt ein
  Blatt die älteste mit vollem Wortlaut („Später“ lässt es zu, bis eine neue kommt). Was am PC oder auf einem anderen
  Gerät beantwortet wurde, verschwindet auch hier. Seit 0.4.13 stehen am Antwortfeld (im Blatt und unter „Hinweise“)
  die Büroklammer und das Mikrofon wie im Jarvis-Chat: Das Mikrofon nutzt Relays eigene Spracherkennung und legt das
  Gesprochene ins Feld, Fotos und Dokumente gehen beim Senden an den PC, und ihr Pfad steht am Ende der Antwort, damit
  der Agent sie lesen kann. Details: `docs/rueckfragen.md`.
- **Sprachmodus für die Autofahrt** (Hinweise → „Sprachmodus“ oder Kurzbefehl „Sprachmodus in Relay“): liest offene
  Rückfragen vor (nur Frage und Empfehlung), du antwortest mit „ja“, „nein“ oder in eigenen Worten, hörst die Antwort
  zur Kontrolle und gibst sie mit „senden“ frei („nochmal“ oder ein neuer Satz korrigiert). Neue Rückfragen liest er
  sofort vor. Dazu ein Freihand-Gespräch mit einer laufenden Sitzung: sprechen, kontrollieren, senden, die Antwort
  gekürzt hören. Große Knöpfe für alles, dazu der Mikrofon-Knopf „Jetzt sprechen“ (bricht das Vorlesen ab und nimmt
  sofort auf, während der Aufnahme beendet „Fertig“ sie). Bildschirm bleibt an, Ton über Bluetooth oder CarPlay. Details:
  `docs/sprachmodus.md`.
- **Routinen** (Menü → „Routinen“): Routinen des Gateways mit Zeitplan, letztem Lauf, Schalter, „Jetzt ausführen“
  und den systemd-Timern des PCs; „Neue Routine“ in Worten an den Chef-Agenten. Braucht einen `team:`-Block in der
  Gateway-Konfiguration, sonst zeigt die App „Routinen im Gateway nicht eingerichtet“ (Einrichtung: `docs/routinen.md`).
- **Handy und PC in derselben Sitzung:** Beide tippen abwechselnd in eine Sitzung, die in einer Agenten-tmux-Sitzung
  läuft (so startet die App jede Sitzung). Ein Monitor-Symbol im Chat-Kopf und in der Liste zeigt „Am PC offen“, wenn
  gerade ein Terminal am PC die Sitzung zeigt (nur Anzeige). Läuft eine Sitzung am PC als nacktes `claude` ohne tmux,
  liest das Handy nur mit: Nachrichten warten im Postausgang, über der Eingabe steht ein Hinweis mit dem Befehl, der
  die Sitzung am PC in tmux neu öffnet (`claude --resume <id>`); danach gehen die wartenden Nachrichten von selbst hinaus. Den Knopf „Am PC beenden und hier fortsetzen“ gibt es
  seit 0.3.16 nicht mehr. Damit der Fall gar nicht eintritt, `claude` am PC per Wrapper in tmux starten: `docs/pc-tmux.md`.
- **Codex am Rechner und am Handy** (seit 0.3.18, braucht das Gateway vom 22.11.2026): Dieselbe Codex-Unterhaltung
  lässt sich an beiden Geräten weiterschreiben, ohne Übergabe und ohne dass ein Gerät ausgesperrt wird. Nachrichten
  vom Handy reiht Codex selbst in die Unterhaltung ein: Sie laufen der Reihe nach, auch wenn am PC gerade ein Zug
  läuft oder ein Entwurf im Eingabefeld steht. Das gilt für Sitzungen aus der App (tmux) und für Unterhaltungen, die
  am PC in einem Terminal ohne tmux offen sind. Dort stehen über der Eingabe der Hinweis „Auch am PC offen (ohne
  tmux)“, Slash-Befehle und Live-Bildschirm gibt es nur in tmux. Grenzen und Prüfstand: `docs/pc-tmux.md`.
- **Telefonzugriff für Agenten** (Einstellungen → „Telefonzugriff für Agenten“, Stufe 1, nur Lesen): Agenten fragen
  über das Gateway Geräteinfos, Dateien aus freigegebenen Ordnern der Dateien-App (auch Google Drive), die neuesten
  Fotos oder die Zwischenablage ab. Jeder Bereich hat einen Schalter (anfangs aus), Lesen läuft dann ohne Rückfrage,
  jede Anfrage steht im Verlauf. Der Not-Aus lehnt alles ab. Am PC: `notifyd phone do --list`. Ist Relay zu, wartet der
  Befehl; nach 5 Minuten kommt einmal ein Hinweis, Relay zu öffnen. Details: `docs/telefonzugriff.md`.
- **Verbindung klappt nicht?** Über der Sitzungsliste steht der Grund in Klartext mit der passenden Hilfe statt der
  rohen Fehlermeldung: „Kein Netz“ (Knopf zu den iOS-Einstellungen), „Keine Verbindung. Tailscale ist vermutlich aus.“
  (Knöpfe „Tailscale verbinden“ und „Tailscale öffnen“), „Kein Weg zum PC“ (nur die Heimnetz-Adresse eingetragen und
  unterwegs), „PC schläft“, „PC nicht erreichbar“ (aus, Ruhezustand oder ohne Netz), „PC nimmt keine Verbindung an“
  (SSH-Dienst), „PC lehnt dieses iPhone ab“ (Schlüssel-Befehl zum Kopieren), „Host-Schlüssel passt nicht“ (neuen
  Schlüssel nach Rückfrage übernehmen) und „Gateway läuft nicht“ (Startbefehl für notifyd zum Kopieren). Jeder Fall
  nennt, was am PC oder am iPhone zu tun ist. Trennt die App selbst (zurück im Vordergrund, „Erneut“), erscheint kein
  Fehler mehr.
- **Tailscale aus?** Hat iOS Tailscale im Hintergrund beendet, startet der Knopf „Tailscale verbinden“ den
  Kurzbefehl „Tailscale verbinden“ (Tailscale-Aktion „Connect“, ab Tailscale 1.36), kehrt zu Relay zurück und verbindet
  neu. Der Hinweis erscheint nur, wenn eine Adresse des PCs eine Tailscale-Adresse ist und das iPhone gerade keine hat.
  Einrichtung: Einstellungen → Status → „Tailscale verbinden“ (Name des Kurzbefehls und Anleitung).
- **Vault-Chat ohne Verbindung:** Ohne Verbindung steht oben in der Liste „Nachricht an Vault-Agent“. Text, Diktat und
  Anhänge warten auf dem iPhone („wartet auf Verbindung“). Steht die Verbindung wieder, startet Relay einen Agenten im
  Vault-Ordner (Einstellungen → Ablage) mit allen wartenden Nachrichten in der richtigen Reihenfolge; spätere gehen in
  dieselbe Sitzung, solange sie läuft. Nichts geht doppelt raus.
- **Datei an Relay teilen (seit 0.4.4 landet sie bei Jarvis):** Eine Datei aus einer anderen App über „Teilen“ oder
  „Öffnen in“ an Relay geben. Das Blatt zeigt die Ziele: „An Jarvis geben“ (vorausgewählt: die Datei geht an den PC,
  Jarvis öffnet sich, bekommt Datei und Nachricht und gibt sie an die passende Sitzung weiter; ohne Nachricht schlägt
  er vor, wohin sie gehört, und fragt), „Neue Sitzung“ (ein neuer Agent im Vault-Ordner bekommt Nachricht und Datei), „Ins Vault einsortieren“ (seit 0.3.20: der Agent legt die Datei in die Inbox, sucht den
  Ordner des Vorgangs im Vault und im Dokumenten-Ordner, schlägt ein bis drei Ziele mit Dateinamen vor und verschiebt
  erst nach deiner Antwort), „In Dokumente ablegen“ (der Agent schlägt Ordner unter dem
  Dokumenten-Ordner vor und fragt im Chat, bevor er verschiebt; Ordner in Einstellungen → Ablage) oder eine bestehende
  Sitzung, die du antippst. Ohne Antippen geht nichts mehr in eine laufende Sitzung.
- **Verpasste Antworten und wartende Nachrichten (seit 0.3.16):** Bricht die Verbindung ab, während ein Chat offen ist
  (iOS trennt sie im Hintergrund nach kurzer Zeit), lädt der Chat nach dem Wiederverbinden den Verlauf nach und liest
  wieder live mit. Antworten, die in der Zwischenzeit kamen, erscheinen ohne Schließen und Öffnen. Arbeitet beim
  Wechsel in den Hintergrund noch eine Sitzung, hält Relay die Verbindung bis zu 25 Sekunden, damit eine kurze Antwort
  noch als Mitteilung „Fertig“ ankommt. Lehnt der PC eine Nachricht ab, weil die Sitzung gerade arbeitet oder am PC
  ohne tmux läuft, wartet sie im Postausgang („Wartet: … Geht von selbst hinaus“) und geht innerhalb einer Stunde von
  selbst hinaus, sobald die Sitzung frei ist. In der Sitzungsliste steht dann „1 Nachricht wartet auf die Sitzung“
  oder „1 Nachricht nicht gesendet“.
- **Jarvis-Chat, ans Ende springen (seit 0.4.15):** Der Verlauf bleibt beim Senden, bei einer einlaufenden Antwort und
  beim Diktat am Ende, solange du vorher am Ende warst. Hast du nach oben gescrollt, bleibt er dort stehen, und rechts
  unten erscheint ein runder Knopf mit Pfeil nach unten. Ein Tipp springt ans Ende.
- **Jarvis gibt Dokumente mit (seit 0.4.16):** Nennt Jarvis oder der Chief in einer Antwort eine Datei vom PC mit
  vollem Pfad (am besten als Link, zum Beispiel `[Kostenvoranschlag](<~/Dokumente/Auto/kva.pdf>)`), steht sie unter
  der Antwort als Marke mit Namen und Größe. Antippen öffnet die Vorschau (PDF, Bild, Text), dort lässt sie sich
  teilen oder in Dateien sichern. Langes Drücken auf die Marke bietet Teilen, Sichern und Pfad kopieren. Es gehen nur
  Dateien aus dem Home, nichts aus versteckten Ordnern und nichts mit Zugangsdaten, und nur, was der PC bestätigt.
  Einmal geladen, öffnet sich die Datei auch ohne Verbindung. Schreibweisen, Regeln und der Satz für den Prompt am
  PC: `docs/jarvis-dokumente.md`.
- **Bilder, Diagramme und Webseiten von Jarvis (seit 0.4.25):** Ist die Datei, die Jarvis nennt, ein Bild (PNG, JPG,
  SVG und die übrigen Bildformate), steht sie nicht als Marke da, sondern gleich als Vorschaubild in der Breite des
  Chats, unter dem Text der Antwort. Antippen öffnet das Bild im Vollbild mit Zoom. Beim Vorlesen heißt es „Bild:
  Dateiname“. Ein Link auf eine https-Seite oder auf eine HTML-Datei vom PC öffnet sich in einem Pop-up innerhalb von
  Relay (Web-Ansicht mit JavaScript, „Schließen“, „Neu laden“, „In Safari öffnen“ für Seiten aus dem Netz, „Teilen“
  für eine Datei vom PC). Eine HTML-Datei lädt mit ihren Bildern, Stilen und Skripten aus demselben Ordner und
  darunter. Links mit http ohne s gehen weiter an Safari. Einzelheiten: `docs/jarvis-dokumente.md`.
- **Entwürfe bleiben (seit 0.4.15):** Getippter oder diktierter Text, der noch nicht gesendet ist, steht nach einem
  Absturz oder nach dem Wegwischen der App wieder im Feld: im Jarvis-Feld, je Sitzung, im Vault-Chat, je Rückfrage
  („Rückfrage jetzt“, „Dein Zug“, „Hinweise“) und unter „Fehler melden“. Während eines Diktats wird auch das bis dahin Erkannte gesichert. Nach
  dem Senden ist der Entwurf weg, nach 30 Tagen verfällt er. Nicht gesichert werden ungesendete Anhänge und die
  Felder „Erste Nachricht“ (neue Sitzung) und Routinen.
- **Mikrofon wechselt (seit 0.4.15):** Hat die Tonverbindung seit der letzten Aufnahme gewechselt (Freisprechanlage
  im Auto, Kopfhörer), richtet Relay das Mikrofon neu ein, statt abzustürzen. Passt es gerade nicht, steht dort
  „Mikrofon wechselt gerade, bitte noch einmal tippen.“ Wechselt die Verbindung mitten in der Aufnahme, bleibt das
  Erkannte und die Aufnahme läuft mit dem neuen Mikrofon weiter. Im Nutzungsprotokoll steht das unter der Ansicht
  „audio“ („mikrofon gewechselt“, „mikrofon nicht bereit“).
- **Echounterdrückung beim Diktat (seit 0.4.26):** Jede Aufnahme (Jarvis, Sitzungs-Chat, Vault-Chat, Rückfragen,
  Sprachmodus) läuft mit der Sprachverarbeitung von iOS, die den Ton aus dem eigenen Lautsprecher aus dem Mikrofon
  herausrechnet. Schalter: Einstellungen → „Sprache und Stimme“ → „Echounterdrückung“ (Standard an, gilt ab der
  nächsten Aufnahme). Werden Diktate damit leiser oder schlechter erkannt, ausschalten. Lässt sich die
  Sprachverarbeitung nicht einschalten, nimmt Relay ohne sie auf. Im Nutzungsprotokoll steht unter der Ansicht
  „audio“ bei jeder Aufnahme „echo ein“ oder „echo aus“ mit Grund. Vorlesen und gesprochene Antworten bleiben
  unverändert. Am iPhone noch nicht ausprobiert.
- **Musik pausiert beim Sprechen:** Diktat, Jarvis, Sprachmodus und Vorlesen unterbrechen Spotify und andere Apps,
  statt sie nur leiser zu stellen. Beim Diktat im Chat läuft die Musik weiter, sobald die Aufnahme endet (auch wenn
  der Text noch im Feld steht), bei Jarvis und im Sprachmodus nach der vorgelesenen Antwort. Gibt iOS das Audio nicht
  sofort zurück, versucht die App es noch dreimal. Übernahme, Freigabe und Unterbrechungen stehen im Nutzungsprotokoll
  (Ansicht „audio“ mit dem Audioweg). Braucht mindestens Version 0.3.12 auf dem Handy.
- **Bildschirm bleibt an:** Im Chat und im Live-Bildschirm bis 60 s nach der letzten Berührung, während einer
  Mikrofon-Aufnahme (Diktat, Jarvis) höchstens 10 Minuten ab ihrem Start, im Sprachmodus durchgehend. Danach oder beim
  Ende der Aufnahme gilt wieder die normale automatische Sperre.
- **Mails lesen** (Tab „Posteingang“, nur lesen): In der geöffneten Mail lassen sich per langem Drücken einzelne
  Wörter und Stellen markieren und kopieren. Links stehen farbig und unterstrichen und öffnen sich erst, wenn du sie
  antippst (Webadressen in Safari, Mailadressen im Mailprogramm), nie von selbst. Langes Drücken auf einen Link zeigt
  die Zieladresse mit „In Safari öffnen“ und „Adresse kopieren“. Kann der Text über das Ziel täuschen (ein anderer
  Name direkt davor, ein Anmeldeteil vor dem @, eine Zahlenadresse, Sonderzeichen im Namen), fragt die App schon beim
  Tippen und zeigt, wohin der Link wirklich führt.
- **Smart Home** (Tab „Mehr“): Licht, Heizung und Fernseher über den PC. **Licht** (seit 0.4.20): Raum wählen
  (Wohnzimmer, Küche, Bad, „Alle“), dann Ein, Aus oder eine Stimmung; der PC schaltet über die Hue Bridge und meldet,
  wie viele Lampen den neuen Zustand bestätigen. **Heizung** (seit 0.4.20): Wohnzimmer und Badezimmer mit
  Ist-Temperatur, Sollwert, Plus und Minus in halben Grad und direkter Auswahl; nach dem Stellen heißt es „an die
  Fritzbox gesendet“, der Regler übernimmt in bis zu 15 Minuten. **Fernseher**: „Fernseher einschalten“, „HDMI 2
  aktivieren“, „Fernsehen“, „Fernseher ausschalten“. Die App schickt dem Gateway nur Namen (Aktion, Stimmung, Raum
  und Grad), was sie bedeuten, steht am PC. Vertrag, Einrichtung am PC und Stand: `docs/smart-home.md`.
- **Sperre mit Face ID** (Einstellungen → Sicherheit)
- **Nutzungsprotokoll und „Fehler melden“** (Einstellungen → Nutzungsprotokoll, standardmäßig an): Die App zeichnet
  auf, was du tust (Ansicht, Aktion, Sitzung, Verbindung, Fehler), ohne Inhalte, von Text, Diktat und Fotos nur Art
  und Länge. Das Protokoll geht nur ans eigene Gateway und bleibt 30 Tage. „Fehler melden“ schickt eine kurze
  Beschreibung mit den letzten 10 Minuten; den Text dieser Minuten nur mit dem Haken „Inhalte mitsenden“. Agenten lesen
  es am PC mit `notifyd phone usage --since 10:30` und `notifyd phone reports --show`. Braucht ein aktuelles Gateway.

Noch nicht enthalten, weil iOS es nicht zulässt oder weil es später kommt: ein dauerhaft lauschendes Wake-Word
„Hey Jarvis“ (stattdessen Siri oder die Aktionstaste), die Telefon-Bridge (SMS, Health, fremde Mitteilungen; Wege dazu in `docs/benachrichtigungen-fremder-apps.md`), das
Teilen-Menü und ein Homescreen-Widget (beide brauchen eigene App-IDs, siehe App-Store-Abschnitt) sowie sofortige
Mitteilungen bei geschlossener App. Für Letzteres bräuchte man Apple-Push über einen Server, und den will Relay bewusst
nicht.

## Aufbau

```
RelayCore/   Swift-Paket: Protokoll (PROTOCOL.md v2), SSH (Citadel/swift-nio-ssh), Modelle. Baut und testet auch unter Linux.
App/         SwiftUI-App (iOS 17+)
project.yml  XcodeGen-Projekt; .github/workflows/ios.yml baut daraus eine unsignierte IPA
```

Tests unter Linux: `cd RelayCore && swift test`. Ende-zu-Ende-Test gegen ein Gateway:
`swift run relay-smoke <host> <port> <user> <seed-datei> [rpc-methode [json]]`.

## Installation auf dem iPhone (ohne App Store)

1. **IPA bauen:** Push nach GitHub. Der Workflow „iOS build“ läuft auf einem macOS-Runner und legt
   `Relay-unsigned.ipa` als Artefakt ab. Bei einem Tag `v*` landet sie zusätzlich in einem Release.
2. **SideStore** (empfohlen, kein Mac nötig) oder **AltStore** einmalig nach deren Anleitung aufs iPhone bringen.
   Das läuft mit deiner normalen Apple-ID. SideStore braucht für die Ersteinrichtung einmal einen Rechner, danach
   nicht mehr.
3. Die IPA auf dem iPhone in SideStore öffnen („+“ → Datei). SideStore signiert sie mit deiner Apple-ID.
4. **Updates automatisch:** In SideStore unter „Quellen“ → „+“ diese Adresse eintragen:
   `https://github.com/SailingInstructor85/relay-ios/releases/latest/download/source.json`.
   Jede neue Version (Git-Tag `v*`) erscheint dann in SideStore als Update.
5. Mit einer kostenlosen Apple-ID läuft die Signatur nach **7 Tagen** ab. SideStore erneuert sie auf dem iPhone
   selbst (Refresh). Dafür muss LocalDevVPN eingeschaltet sein **und das iPhone in einem WLAN eingebucht sein**
   (irgendeines, es muss nicht das Heimnetz sein). Über Mobilfunk geht weder Installieren noch Aktualisieren noch
   Erneuern, auch nicht mit eingeschaltetem VPN. Das ist eine Grenze von SideStore und LocalDevVPN, nicht von Relay
   (SideStore-Doku „Prerequisites“, LocalDevVPN Issue 31, Stand 26.11.2026). Vor mehreren Tagen ohne WLAN also vorher
   in SideStore erneuern.
6. **Ablauf und Updates im Blick (seit 0.4.14):** Relay liest das Ablaufdatum der eigenen Signatur und zeigt es unter
   „Mehr“ (ganz unten bei der Version) und in den Einstellungen im Abschnitt „App und Signatur“. Ab drei Tagen Rest
   steht ein Hinweis oben in der App, dazu kommen Mitteilungen 72, 48 und 24 Stunden vor Ablauf. Liegt in der Quelle
   aus Punkt 4 eine neuere Version, steht oben in „Mehr“ die Zeile „Update x.y.z verfügbar“ mit „Aktualisieren“.
   Relay prüft das beim Öffnen, höchstens alle sechs Stunden. Seit 0.4.18 fragt Relay beim Öffnen zusätzlich mit
   einem Pop-up „Neue Version x.y.z, jetzt aktualisieren?“. „Später“ schließt die Frage. Je Version fragt Relay
   einmal, nach einer Antwort frühestens nach 24 Stunden wieder, bei einer noch neueren Version sofort. Dieselbe
   Zeile steht auch in den Einstellungen im Abschnitt „Status“.
   **„Aktualisieren“ seit 0.4.22:** Relay schaltet LocalDevVPN ein und öffnet dann SideStore. Dafür ruft Relay den
   Link `localdevvpn://enable?scheme=sidestore` auf: LocalDevVPN startet den Tunnel und öffnet eine Sekunde später
   SideStore (URL-Schema von LocalDevVPN, im Quellcode seit Version 1.1.5 vom 18.12.2025). Einzurichten ist nichts,
   ein Kurzbefehl ist nicht nötig. Lässt sich LocalDevVPN so nicht aufrufen, öffnet Relay wie bisher nur SideStore
   und sagt unter „Mehr“, dass das VPN von Hand an muss. In SideStore bleiben zwei Handgriffe: unter „My Apps“
   einmal nach unten ziehen, dann bei Relay „Update“ tippen. Diese Schritte zeigt Relay ein paar Sekunden nach dem
   Tipp noch einmal als Mitteilung über SideStore. iOS lässt nur ein VPN zu: LocalDevVPN löst Tailscale ab, nach
   dem Update also Tailscale wieder verbinden (Knopf „Tailscale verbinden“ in Relay). Das Ganze geht nur im WLAN.
   **Warum das Update nicht von selbst startet:** SideStore lädt seine Quellen nur beim Herunterziehen in „My Apps“,
   beim Öffnen von „News“ und im Hintergrundabruf. Einen Link, der die Quellen neu lädt oder das Update einer
   installierten App anstößt, hat SideStore nicht (Links gibt es nur für `install`, `source`, `pairing`,
   `certificate` und `appBackupResponse`, Stand SideStore develop vom 06.12.2026). Der Installationslink
   `sidestore://install?url=` fragt in SideStore nach und spielt die IPA dann wie eine von Hand geladene Datei ein.
   Er ist bewusst nicht eingebaut, solange nicht am Gerät geprüft ist, ob dabei die Daten der App (SSH-Schlüssel)
   und die Bindung an die Quelle erhalten bleiben. Das Ablaufdatum geht außerdem mit dem Nutzungsprotokoll
   an den PC (Ereignis `app`/`signatur`, im Feld `detail` steht `signatur_bis=<Zeitpunkt in UTC>` und
   `quelle=installation` oder `quelle=bestaetigt`).
   **Grenze (seit 0.4.17):** Beim Erneuern ersetzt SideStore nicht die App, sondern installiert nur neue
   Provisioning-Profile auf dem iPhone (SideStore `RefreshAppOperation.swift`, `installProvisioningProfiles`).
   Das Datum im App-Bundle bleibt deshalb auf dem Stand der letzten Installation oder des letzten Updates, und
   die neuen Profile kann Relay nicht lesen. Relay schreibt deshalb „laut Installation“ dazu. Zeigt SideStore unter
   „My Apps“ ein neueres Datum, tippst du im Hinweis oder in den Einstellungen auf „In SideStore erneuert“. Dann
   rechnet Relay mit sieben Tagen ab diesem Moment („laut Bestätigung“), Hinweis und Mitteilungen richten sich danach.
   Jedes Update aus SideStore bringt wieder ein frisches Datum im Bundle.
   **Updates erscheinen in SideStore erst nach dem Herunterziehen:** SideStore lädt die Quelle nur, wenn man unter
   „My Apps“ nach unten zieht, „News“ öffnet oder iOS den Hintergrundabruf erlaubt. „Refresh All“ (auch im
   nächtlichen Kurzbefehl) erneuert nur die Signatur und installiert nie eine neue Version.

## Versionshinweise und Dokumentation

- `CHANGELOG.md` im Repo führt alle Versionen (neueste oben, je Version „Neu“, „Geändert“, „Behoben“). Der Abschnitt der
  getaggten Version wird beim Release automatisch zum Release-Text auf GitHub (`scripts/changelog_section.py`) und zur
  Versionsbeschreibung in SideStore („Neu in dieser Version“, `scripts/make_source.py`). Fehlt der Abschnitt, steht
  dort ein kurzer Standardtext, der Build bricht nicht ab.
- `docs/` gehört zum Repo und wird je Version mitgepflegt: `docs/nachtlog.md` (was wann gebaut wurde, Entscheidungen,
  Risiken), `docs/feature-parity.md` (Abgleich mit der Android-App), `docs/rueckfragen.md`, `docs/routinen.md`,
  `docs/pc-tmux.md` (Handy und PC in derselben Sitzung, Wrapper und tmux-Einstellung für den PC), `docs/jarvis-kontext.md`
  (wann Jarvis ein neues Gespräch beginnt, was im Gateway für den Knopf fehlt), `docs/jarvis-dokumente.md` (wie
  Jarvis eine Datei, ein Bild oder eine Webseite im Chat mitgibt, was herausgegeben wird), `docs/jarvis-stimme.md` (Supertonic 3
  als Jarvis' Stimme: Einrichtung am iPhone, was am PC fehlt), `docs/smart-home.md` (Licht, Heizung und Fernseher über den PC schalten,
  Vertrag für das Gateway), `docs/telefonzugriff.md`
  (Agenten greifen über Relay aufs iPhone zu, Stufe 1 seit 0.3.11), `docs/benachrichtigungen-fremder-apps.md` (Konzept:
  WhatsApp-Mitteilungen für Agenten), `docs/testbericht.md`. Der Release-Text verlinkt README, Nachtlog und Changelog im Stand des Tags.
- Lokal prüfen (nur Python nötig): `python3 scripts/changelog_section.py 0.3.5 --release --repo <owner/repo> --tag v0.3.5`
  und `python3 scripts/make_source.py <ipa> 0.3.5 1 <owner/repo> v0.3.5 source.json CHANGELOG.md`.

## Verbindung einrichten

1. App öffnen. Sie zeigt den Befehl `notifyd setup key "ssh-ed25519 … relay-iphone"`.
2. Den Befehl kopieren und auf dem Desktop ausführen (mit vollem Pfad, z. B.
   `~/relay/gateway/.venv/bin/notifyd setup key "…"`). Er trägt den Schlüssel eingeschränkt in `authorized_keys`
   ein: `restrict,pty,command="…/notifyd ssh-entry"`.
3. Auf dem Desktop muss `sshd` laufen (`sudo systemctl enable --now sshd`).
4. In der App Host (LAN-IP oder WireGuard-Adresse), Port und Benutzer eintragen und dann „Verbinden“ tippen.
   Der Host-Schlüssel wird beim ersten Mal gepinnt, ein geänderter Schlüssel wird abgelehnt.
5. Mit Tailscale: In der Kurzbefehle-App einen Kurzbefehl „Tailscale verbinden“ mit der Tailscale-Aktion „Connect“
   anlegen (Einstellungen → Status → „Tailscale verbinden“ zeigt die Schritte). Dann reicht ein Tipp auf den Knopf im
   Hinweis, wenn iOS Tailscale beendet hat.

## Später in den App Store

Nötig sind ein Apple-Developer-Konto (99 €/Jahr) und ein Mac oder ein CI-Signing-Setup
(App-Store-Connect-API-Key, Distribution-Zertifikat und Provisioning-Profile als GitHub-Secrets). Dazu kommen eine
Datenschutzerklärung (die App sammelt nichts, alles läuft über die eigene SSH-Verbindung) und die Prüfung durch Apple.
Der Workflow lässt sich dann um `xcodebuild archive` / `-exportArchive` und den Upload zu TestFlight erweitern.

## Lizenz

MIT wie das Original-Repo, siehe `LICENSE` und `NOTICE`.
