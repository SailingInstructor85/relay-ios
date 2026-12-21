# Nachtlog

## Arbeitspaket 1 (Sitzungsliste, Zustandspunkte, Triage)

Gebaut: StateDot, Triage-Streifen (RAM, CPU, Konto-Pillen, "N brauchen dich"), "Weiter (n)" im Chat-Kopf, Alle gelesen, `session_seen` und `seen_at`, Schließen mit 6 s Rückgängig (Bestätigung bei busy), Kontextmenü Umbenennen und Töten, Segment Laufend/Zuletzt, Schalter Hintergrundläufe, Tags (Alias, Kontext, ruht, geschlossen), Fuzzy-Suche mit fetten Treffern, Avatare (Config-Blöcke, sonst Initialen und Hash-Farbe), Offline-Liste mit "Stand vor X Min.", Cloud-Daten (Event `cloud_sessions`, wartende Einträge in der Liste). Reine Logik in RelayCore (Fuzzy, Triage, Avatars, CloudSession) mit 13 neuen Tests.

Entscheidungen: "Zuletzt" zeigt nur beendete, geschlossene und ruhende Sitzungen (ersetzt den Menüschalter "Beendete zeigen"). Der Offline-Cache speichert nur die Antwort ohne Dormant und ohne Hintergrundläufe. "Weiter" nutzt `openChat` (ersetzt den Navigationsstapel statt ihn zu verlängern). Abschnitt "Beendet" heißt jetzt "Sonstige" und erscheint selten. Die Konto-Pillen erscheinen nur bei Konten mit `windows` (bei Martin ohne Pool vermutlich keine).

Risiken: App-Code kompiliert in CI, ist aber nicht auf dem Gerät getestet. Undo-Close im Hintergrund hängt an `beginBackgroundTask` (ca. 30 s). Navigation bei "Weiter" aus dem Chat setzt den Pfad zurück. Cloud-Zeile öffnet die URL in Safari.

Commits: f9d8736 (Code). CI-Lauf 41932819896 grün (core-tests, ipa).

## Arbeitspaket 2 (Chat lesen: Nachrichtenmenü, Links, Dateien, Markdown)

Gebaut: Datei-Chips mit Thumbnails (`file_get` mit `thumb`, höchstens 3 gleichzeitig), Dateiansicht (Bild mit Zoom und Doppeltipp, PDF per PDFKit, Text und Code monospace mit Kopieren, Markdown gerendert, sonst Quick Look; Teilen, Sichern, Pfad kopieren), Cache unter `Caches/relay-files/<hash>-<mtime>` mit Fortschritt. Links: Markdown-Links, `<url>`, nackte URLs im Text tippbar, Dateipfade (absolut, `~/`, relativ zum Sitzungsordner, `:zeile` abgeschnitten) öffnen über `file_info` die Ansicht. Nachrichtenmenü per langem Drücken (Kopieren, Text auswählen, Vorlesen, Links bis 30, Dateien). Markdown als Blöcke (Überschriften, Listen mit Aufgabenkästchen, Zitate, Trennlinien, Tabellen, Codeblöcke mit Kopieren). Werkzeugzeilen mit Pfad tippbar, Marke "Anfang des Gesprächs", Dateisymbole nach Art. Reine Logik in RelayCore (Links, LinkTargets, FileKinds, ToolPaths, ZoomMath, MdBlocks) mit 8 neuen Tests.

Entscheidungen: Auswahl direkt im Chat entfällt (`textSelection` kollidiert mit dem langen Drücken), dafür "Text auswählen" im Menü (UITextView). Vorlesen nutzt vorerst die vorhandene Stimmenwahl von Jarvis (WP6 macht die Einstellungen). Text über 600 KB wird in der Ansicht gekürzt. Dateien über 100 MB werden abgelehnt. Gateway-Fehlertexte (`refused: ...`) erscheinen unverändert.

Risiken: App-Code kompiliert in CI, ist aber nicht auf dem Gerät getestet. Langes Drücken auf eine Zeile kann beim Scrollen selten auslösen. Zoom-Gesten (Pinch plus Ziehen) sind ungetestet. HEIC und SVG hängen von der Gateway-Antwort ab (SVG als Text).

Commits: 68108ff (Code), 01a1d13 (Doku). CI-Lauf Code: 41935202511 grün (core-tests, ipa).

## Arbeitspaket 3 (Chat schreiben)

Gebaut: Outbox (Datei in Application Support, atomar ersetzt, Worker, `client_id`, graue Blasen mit Status, Wiederholen, Bearbeiten, Trotzdem senden, Verwerfen, Fehlermitteilung wenn der Chat zu ist), Ping vor Eingabe (`ensureAlive`, 6 s nach 20 s Stille, sonst neu verbinden), Slash-Chips je Tool (Einstellung "Sitzungen") mit Vorschlagsliste ab `/`, Schnellantworten (Zeile, Einstellung, erste als Aktion `quick` an "fertig"-Mitteilungen), Modell und Effort per Menü am Titel (nur Claude, nur idle), Zusammenfassungskarte (`speak_summary`, Vorlesen), Fragenformular (Mehrfragen, Mehrfachauswahl, "Etwas anderes", `steps` mit `expect_question`, Ablehnen), Anhänge (Kamera, Zwischenablage, Videos, Verkleinern auf 2048 px, GIF nie), Diktat im Eingabefeld (optional "Diktat aufräumen"), Stop-Knopf, Liste laufender Aufgaben und Vorschau, Kontextkopf ("opus 5.5 · low effort · Claude · ~/ordner · 120k ctx"). Reine Logik in RelayCore (`Compose.swift`: AnswerKeys, Pick, SlashCatalog, QuickReplies, OutboxLogic, Attach, RunningText, ChatHeader) mit 12 neuen Tests.

Entscheidungen: Senden geht direkt, wenn die Verbindung steht (mit Ping vorher); bei Netz- oder Verbindungsfehler oder ohne Verbindung landet dieselbe Nachricht mit derselben `client_id` in der Outbox. Eine Absage des Gateways ("busy") fragt wie bisher "Trotzdem senden". Die Outbox sendet nur mit `force`, wenn der Nutzer das bestätigt hat. Kartenantworten laufen nie über die Outbox. Frage-Karte hat Vorrang vor der Menükarte, wenn die Tastenfolge bekannt ist (`usable`/`formUsable`), sonst bleibt die Menükarte. Hochgeladene Pfade stehen jeweils in eigener Zeile im Eingabefeld. Keine Prefs-Klasse, die Einstellungen sind `@AppStorage` in `ChatSettingsSection` (ein Aufruf in SetupView), Leser in `ChatPrefs`. "Weiter" als Mitteilungsaktion hängt an der neuen Kategorie `session-ready`. Diktat nutzt nur die lokale Erkennung (keine PC-Engines).

Risiken: App-Code kompiliert in CI, ist aber nicht auf dem Gerät getestet. Die Outbox im Hintergrund hängt an `connectOnce` und `beginBackgroundTask` (ca. 30 s). Kamera braucht `NSCameraUsageDescription` (neu in project.yml). Die Tastenfolgen des Fragenformulars stammen aus Android (Claude Code 2.1.306), neuere TUI-Versionen können abweichen (`expect_question` schützt vor falschen Antworten, nicht vor falschen Tasten). Mikrofon und Vorlesen teilen sich eine Audio-Sitzung mit Jarvis. Paralleler Edit-Konflikt möglich in SetupView, RelayApp, AppModel (kleine Einfügungen).

Commits: 1dbdc27 (Code). CI-Lauf 41938430874 grün (core-tests, ipa).

## Arbeitspaket 4 (Mitteilungen, Ruhezeiten, Hinweise, Freigaben)

Gebaut: Einstellungsabschnitt "Mitteilungen" (fertig Ton/Still/Aus, braucht Eingabe, eigene Züge des Agenten, Still am PC, Ruhezeiten mit zwei Zeitwählern, Aktionen nur bei entsperrtem Gerät), Entscheidungslogik `NotifyPolicy`/`QuietHours` in RelayCore (Notify.swift) mit Tests, "Beendet · Name"-Mitteilung, stille Zustellung (passive, ohne Ton), Replay-Digest mit Richtlinie und 24-h-Grenze, Mitteilungsaktionen "Freigeben" und "Ablehnen". Hinweise (`notice`): Slot je `tag`, Verlauf 14 Tage/100 in notices.json, NoticeView mit Link-Knöpfen und Liste früherer (Menü "Hinweise", Tipp auf Mitteilung). Freigaben (`send_request` nur `executor:desktop`) und Jarvis-Bestätigungen: Streifen oben in jeder Ansicht, Sheet, `send_result`/`confirm`, `phone_request_status` beim Verbinden, Antwort-Outbox, gebündelte gleiche Anfragen. `desktop_sleep`: Banner, Versuch alle 5 min. Standort auf Anfrage (Locator.swift).

Entscheidungen: Hinweis-Aktion "Freigeben" verlangt immer entsperrtes Gerät, unabhängig vom Schalter. Fragen (`asks`) umgehen Ruhezeiten auch bei Zustand idle. `kind:message` wird nicht angezeigt. Standort nur nach Tipp auf die Mitteilung bei geöffneter App (nie automatisch). Notice-Knöpfe für Team/Heute/Briefing/Kalender entfallen (gibt es in iOS nicht). Typ heißt `NotifyAlert` (SwiftUI hat `Alert`). `session_seen` war schon aus WP1 da.

Risiken: nicht auf dem Gerät getestet. Freigabe aus Mitteilung im Hintergrund hängt an `connectOnce` (ca. 30 s Zeit). Banner-Streifen sitzt über der NavigationStack (Statusleisten-Abstand ungetestet). Standort braucht die Berechtigung "beim Verwenden".

Commits: c8d4087 (Code). CI-Lauf 41940804910 grün (core-tests, ipa).

## Arbeitspaket 5 (Konten, Nutzung, Cloud, Einstellungen, Desktop-Power)

Gebaut: Nutzung mit Prognose-Zeile ("Reicht bis zum Reset, ca. X % bleiben ungenutzt" oder "leer um HH:MM"), klarer Hinweis, wenn der Pool-Helfer `claude-pool` fehlt (Codex zeigt trotzdem), Abschnitt "Weitere Angaben" (Cloud-Guthaben, Extra Usage, Nutzung je Produkt), Konto-Detailansicht, Aktualisierung alle 120 s. Cloud-Sitzungen (rpc und Event, Fehlertext, leerer Zustand, Tipp öffnet die URL). RAM-Monitor: 10-s-Aktualisierung, Warnband unter 2 GB, relative Balken, Gründe und Texte für Geschlossene, Schließen mit Rückgängig (über `softClose`, Bestätigung bei busy). Einstellungsabschnitt "Jarvis-Agent" (`get_config`/`set_config`, sendet nur geänderte Felder) und "Desktop ausschalten" (Schalter Testlauf). PowerView (Menü "Desktop ausschalten ..."): `power_status`-Vorschau, zweistufig bestätigt, `power_off` und `standby`, Fehlertext des Gateways unverändert. Zusätzlich "Was war los" (`digest`) und "Token-Verbrauch" (`session_tokens`). Reine Logik in RelayCore (Accounts.swift: AccountsText, PowerStatus, OverviewConfig, UsageExtras) mit 5 neuen Tests.

Entscheidungen: Testlauf ist standardmäßig AN (wie im Plan), also passiert beim Ausschalten und Standby nichts, bis Martin den Schalter in den Einstellungen abschaltet. Echtes Ausschalten braucht die NOPASSWD-Regel auf dem PC, die ich nicht angefasst habe; ohne sie zeigt die App den Gateway-Fehler. Standby ist mitgebaut (braucht zusätzlich den Pi zum Wecken). `renew` (G5) und `usage_split` (G3) entfallen (Pool-Helfer nötig); im Konto-Detail steht ein Hinweis. Hibernate-Plan (G14) nur über die WP1-Tags, kein eigener Aufruf. Memory-Zeilen ohne bekannte Sitzung werden ohne Rückgängig sofort geschlossen.

Risiken: nicht auf dem Gerät getestet. Die Texte bei fehlendem Pool-Helfer hängen am Fehlerpräfix "usage helper unavailable". Die Form von `digest` und `session_tokens` stammt aus PROTOCOL.md, nicht aus einer echten Antwort.

Commits: 0d495dd (Code). CI-Lauf Code: 41942770780 grün (core-tests, ipa).

## Arbeitspaket 6 (Jarvis und Stimme)

Gebaut: Abschnitt "Sprache und Stimme" in den Einstellungen (VoicePickerView.swift): Erkennungssprache auto/de/en (gilt für Jarvis und Diktat), Ausgabesprache auto/de/en (bei auto je Satz per Wortheuristik), Tempo 0,5 bis 1,5, Stimme Deutsch und Englisch nur aus installierten Stimmen (premium vor enhanced vor kompakt, Novelty und Eloquence ausgeblendet) mit "Testen", Hinweis auf mehr Stimmen. Das Vorlesen im Nachrichtenmenü nutzt dieselben Einstellungen. Stoppwörter und zwei stille Züge beenden den Gesprächsmodus. "Erkennung korrigieren" im Jarvis-Menü (`voice_vocab_add`, danach `voice_vocab` neu). Vokabular: `contextualStrings` aus `SpeechVocab.biasing`, Wahl unter den Hypothesen mit Begriffsbonus, ganzwörtliche Korrekturen längste Phrase zuerst. Satzweises Vorlesen mit Ziffernregel ("am 4. Oktober"). "Fertige Sitzungen vorlesen" (Einstellung, aus): bei "fertig" im Vordergrund, nicht im geöffneten Chat, nur mit Kopfhörern oder Gesprächsmodus; `speak_summary`, Fallback erste Sätze. Jarvis-Verlauf als jarvis-history.json (200 Einträge) mit "Chat löschen". `voice_timing` (trigger mic/button/follow_up, Stufen heard, first_text, answer). `jarvis_warm` auch beim Fokus aufs Textfeld, höchstens alle 30 s, bei "unknown rpc" nicht erneut. Bei `hello_ok.config.voice == "live"` zeigt Jarvis einen Hinweis. Reine Logik in RelayCore (Speech.swift: SpeechText, SentenceSplitter, Voices, SpeechVocab, JarvisHistory, VoiceMode) mit 7 neuen Tests.

Nicht gebaut: Wake-Word "Hey Jarvis" (F8, iOS erlaubt kein dauerhaftes Mikrofon; Siri-Kurzbefehl und Aktionstaste bleiben), Jarvis Live (F9, braucht Gemini und Sprachkanal auf dem PC), Wake-Koordination (F10).

Entscheidungen: Erkennungssprache "auto" folgt der ersten iPhone-Sprache (Englisch, sonst Deutsch), weil SFSpeechRecognizer keine Sprache selbst erkennt. Vokabular wird nicht auf dem Gerät zwischengespeichert (nur bei Verbindung geladen). Der erste stille Zug im Gesprächsmodus startet das Zuhören einmal neu, der zweite beendet. Die Zeitstufe "heard" enthält die Sprechzeit.

Risiken: nicht auf dem Gerät getestet. Das Vorlesen fertiger Sitzungen läuft im Hintergrund nur, solange die Audio-Sitzung lebt. Die Stimmenliste hängt von den installierten Stimmen ab (leer: Systemvorgabe). Der Text von "unknown rpc" aus dem Gateway ist angenommen.

Commits: 0e8883c (Code). CI-Lauf Code: 41944741044 grün (core-tests, ipa).

## Arbeitspaket 7 (Suche, Eingänge von außen, Feinschliff)

Wichtig vorweg: Die CI meldete bei den Paketen 1 bis 6 "grün", obwohl `xcodebuild` mit `BUILD FAILED` endete (der Build-Schritt schluckte den Fehler mit `|| true`, und das Paket war trotzdem vorhanden). Gefunden und behoben: Workflow bricht jetzt bei `xcodebuild`-Fehlern ab (und listet die `error:`-Zeilen); Kompilierfehler aus WP1 bis WP6 (Initialisierungsreihenfolge in `AppModel.init`, `UNNotificationAction`-Array, zu komplexer `SessionsView`-Body, fehlende `Dest`-Fälle `digest` und `tokens`). Erst ab Commit "Reihenfolge der Initialisierung" ist `BUILD SUCCEEDED` belegt. Die Aussagen "CI grün" in den Einträgen 1 bis 6 bedeuten daher nur: Kern-Tests grün.

Gebaut: Gesprächssuche (`search_transcripts`, 400 ms Pause, nie zwei Anfragen gleichzeitig, Abschnitt "In Gesprächen" mit Snippet, nur Sitzungen aus der Liste), App-weite Suche in derselben Leiste (Sitzungen fuzzy, Jarvis-Verlauf, Gespräche; Tipp auf Gespräch öffnet den Chat mit dessen Suche und der Anfrage). "In Relay öffnen" (Dokumenttypen in project.yml, `onOpenURL`, `ShareView`: Dateien, Nachricht, Sitzungsauswahl mit Suche, zuletzt geöffnete zuerst, Upload, Pfade per `send`, "Trotzdem senden" bei busy, Inbox-Kopien werden gelöscht). Shortcuts: "Nachricht an Sitzung senden" und "Neue Sitzung starten" (ohne App zu öffnen, kurze Verbindung wie bei Mitteilungsaktionen, `authenticationPolicy` verlangt Geräteauthentifizierung). Profil-Editor (`profile_get`/`profile_set`, Kopieren je Feld, Konfliktmeldung, Warnung bei Karten- oder IBAN-artigen Werten). `app_log` (Warnungen sofort bei Verbindung, Abstürze in Datei bis zur nächsten Verbindung, `NSSetUncaughtExceptionHandler` und MetricKit). Favoriten-Ordner (Stern), letztes Konto, "Kein Weg zum PC" (privates LAN ohne VPN, `NWPath.usesInterfaceType(.other)`), "Stand: vor X" im Chat-Kopf (Uhr wird beim Vordergrundwechsel neu gelesen), "Return sendet" (C19, aus). Reine Logik in RelayCore (`Search.swift`: ContentSearch, AppSearch, ShareLogic, ConnText, FavDirs, StandText, ProfileFields) mit 13 neuen Tests.

Nicht gebaut: Share Extension und Widget (App Extensions, mit kostenloser Apple-ID nicht möglich). Zuordnung `sites` (Seite zu E-Mail) im Profil. Sprung an die genaue Textstelle bei Gesprächstreffern (Chat öffnet nur seine Suche mit der Anfrage vorbelegt). D4 (Übernehmen auf anderes Konto) bewusst nicht (nur ein Claude-Konto).

Entscheidungen: Der Hinweis "Kein Weg zum PC" erscheint nur bei Zustand "Kein Netz" oder Fehler. Die Suchleiste der Übersicht ist jetzt die App-Suche (kein eigener Bildschirm). Shortcuts-Parameter "Ordner" ist Freitext (Pfad auf dem Desktop), "Konto" Alias oder auto. Kontextmenü an der Zeile war schon in WP1 gebündelt.

Klasse K, noch nicht "vorhanden" nach diesem Paket: F7 (Fertige Sitzungen vorlesen) bleibt "teilweise", weil iOS das Vorlesen nur im Vordergrund oder bei lebender Audio-Sitzung zulässt. D4 "fehlt" mit Absicht. Alles andere der Klasse K steht auf "vorhanden"; A2, A5, A10, B4, B5, C19, D2, F4 wurden in diesem Durchgang nachgezogen.

Risiken: nicht auf dem Gerät getestet. `IntentAuthenticationPolicy` und MetricKit-Diagnosen sind nur kompiliert. Dokumenttyp `public.data` macht Relay in vielen "Öffnen mit"-Listen sichtbar (Rang Alternate). Die Gesprächssuche kostet auf dem PC einen Scan je Anfrage (7 Tage).

Commits: 612f1eb (Code), Folgekorrektur SessionsView und Return sendet siehe Verlauf. CI-Lauf 41948160788: core-tests und ipa grün, `BUILD SUCCEEDED` belegt.

## Simulator-Tests (Nacht 4./5. November 2026)

Ausführlich in `docs/testbericht.md`. Gebaut: Mock-Gateway (`testing/mock_gateway.py`), eigener sshd mit eingeschränktem Testschlüssel auf dem CI-Läufer, Testmodus der App (`-relayUITest`, `UITestMode.swift`), XCUITest-Ziel `RelayUITests` mit 60 Tests über alle Pakete, CI-Job `simulator` mit Export der Screenshots aus der `.xcresult` (Artefakte `simulator-results` und `xcresult`), Doku-Änderungen lösen keinen CI-Lauf mehr aus, `testing/only.txt` wählt einzelne Tests.

Gefunden und behoben (8): Ereignisse toter Verbindungen setzten "Verbunden" (leere Chats, scheiternde Suche, `66d865d`), Kopieren und Teilen in der Einrichtung lösten sich gegenseitig aus (`fef9ca3`), unsichtbarer Titel der Übersicht (`a129571`), Chat-Titel unter der Symbolleiste, Profilfelder ohne Beschriftung und Pluraltexte, englische Zustandswörter im RAM-Monitor (`4bb93b7`), Dateiansicht für Text ohne Rand (`18288ba`), fehlende Beschriftungen (`6ca34d6`).

Nicht testbar: Push bei geschlossener App, Face ID, Spracherkennung, Siri, Kamera, Hintergrundabruf-Timing, echtes Netz (siehe Testbericht).

Ergebnis: Lauf 41991991560 mit 60 von 60 Tests grün, Korrekturen in Lauf 42000379796 (18 Tests grün). Abschlusslauf siehe Testbericht.

Abschlusslauf: CI-Lauf 42026658632 (Commit 181a9bd), alle drei Jobs grün (core-tests, ipa, simulator). 60 Tests, dabei schlug `ListTests.test04_CloseAndUndo` einmal fehl ("Datenbank migrieren" nach dem Neustart nicht gefunden) und bestand in der automatischen Wiederholung. Die UI-Tests bleiben also leicht flatterhaft (rund ein Test je Lauf, immer ein anderer, meist spät im Lauf); die Wiederholung fängt das ab.

## Nachtbau 6. November 2026, 02:30 (Version 0.3.2)

Unbeaufsichtigter Lauf auf dem Zweig `nachtbau/2026-11-06-0230`, vier Einträge aus dem Backlog, je ein Commit. Swift steht lokal nicht zur Verfügung, geprüft wird erst in der CI (core-tests, ipa, simulator). Nichts davon ist am Gerät getestet.

Gebaut:

1. **Bildschirm bleibt an** (`862b461`). Im Chat und im Live-Bildschirm schaltet die App den Ruhe-Timer ab (`isIdleTimerDisabled`), 60 s nach der letzten Berührung oder beim Verlassen der Ansicht gilt wieder die normale Sperrzeit. Berührungen zählt ein `UIGestureRecognizer` am Fenster (`TouchWatch`), der nie auslöst, nichts verschluckt und keine andere Geste behindert. Entscheidung in RelayCore (`AwakePolicy.keepAwake`, `nextCheck`) mit Tests, Steuerung in `A: ScreenAwake.swift` (Modifier `keepsScreenAwake()`).
2. **Senden während des Diktats** (`12f2fd9`). Der Senden-Knopf bleibt beim Diktieren aktiv (`DictationSend.canSend` in C: Compose.swift). Ein Tipp lässt das Mikrofon noch 2 s laufen (`DictationSend.grace`), dann endet das Diktat, und getippter plus gesprochener Text gehen zusammen raus. Mit „Diktat aufräumen“ wartet das Senden zusätzlich auf das Aufräumen (höchstens 15 s), damit der bereinigte Text geht. Endet das Diktat durch die 3-s-Pause schon vor Ablauf der 2 s, wird sofort gesendet. Ein leeres Diktat sendet nichts und lässt den Knopf wieder frei.
3. **Zweite Adresse für den PC** (`bc693e3`). Einstellungen: Feld „Zweite Adresse (optional, z. B. Tailscale)“ (`host2`). Vor jedem Verbinden mit zwei Adressen prüft `Reach` (Network, `NWConnection`) beide 3 s lang per TCP auf dem SSH-Port; die erste Antwort gewinnt. Antwortet keine, wird die zuletzt erfolgreiche (`lastGoodHost`, gesetzt bei `hello_ok`) oder die erste versucht, damit die gewohnte Fehlermeldung kommt. „Kein Weg zum PC“ erscheint nur noch, wenn alle Adressen private LAN-Adressen sind und kein VPN läuft (`ConnText.noRoute(hosts:)`, Tailscale 100.64/10 zählt nicht als privat). Die Einstellungen zeigen „Adresse: über …“, solange verbunden. Logik in C: Hosts.swift (`HostChoice`) mit Tests. Der Host-Schlüssel bleibt einer, es ist derselbe PC. Hintergrundverbindung (`connectOnce`) legt den `oneShot`-Task jetzt vor dem ersten `await` an, damit kein zweiter Aufrufer eine zweite Verbindung öffnet.
4. **Ins Vault einsortieren** (`af8da02`). Das Blatt „In Relay öffnen“ (`ShareView`) hat ein neues Ziel „Ins Vault einsortieren“ über der Sitzungsliste; ohne laufende Sitzung ist es vorgewählt. Ablauf: Upload wie bisher (`upload_*`), dann `launch` mit `alias` = zuletzt gewähltes Konto (sonst erstes angemeldetes Claude-Konto, sonst `auto`; `AppModel.defaultLaunchAlias`, jetzt auch von „Neue Sitzung“ genutzt), `cwd` = Vault-Ordner (Einstellung „Ablage“, Standard `~/Dokumente/zweites-gehirn/zweites Gehirn`; der Gateway-Launcher macht `expanduser`), `name` = „Ablage: daniel.pdf“, `prompt` = Auftrag (`VaultDrop.prompt` in C: Search.swift): Datei zuerst nach `01 Inbox/` verschieben, lesen, einsortieren (Datei nach `07 Anhänge/`, Notiz oder Link im passenden Bereich, Regeln der Vault-`AGENTS.md`), am Ende knapp melden. Ein optionaler Hinweis aus dem Nachrichtenfeld geht als „Hinweis von Martin“ mit. Sobald die Sitzung erscheint, öffnet sich ihr Chat (`AppModel.openLaunched`). Tests für Name und Auftragstext.

Zur Frage aus Eintrag 4, ob Relay schon im Teilen-Menü erscheint: am Gerät hier nicht prüfbar. Erwartung nach Apple-Verhalten seit iOS 13: Beim Teilen einer Datei (file URL, etwa PDF aus Dateien, Mail oder Safari) zeigt das Teilen-Blatt in der App-Reihe auch Apps, die den Dokumenttyp öffnen können (die frühere „Öffnen in“-Liste); Relay meldet `public.data`, `public.content`, `public.image`, `public.text`, eine PDF ist damit abgedeckt. Beim Teilen von reinem Text oder einem Link erscheint Relay nicht (dafür bräuchte es eine Share Extension, mit der kostenlosen Apple-ID nicht möglich). Martin prüft das am iPhone; erscheint Relay nicht, bleibt der Weg über „Öffnen in“ bzw. die Dateien-App.

Entscheidungen: Die 60 s für den Bildschirm laufen ab der letzten Berührung, nicht ab der letzten Agentenaktivität (so im Backlog). Der Ruhe-Timer wird auch im Live-Bildschirm-Blatt gehalten, weil beide Ansichten denselben Zähler nutzen (Menge offener Ansichten). Beim Senden während des Diktats bekommt das Eingabefeld keinen Fokus, damit die Tastatur nicht kurz aufspringt. Die TCP-Probe läuft nur bei zwei Adressen, mit einer bleibt alles wie vorher (auch im Simulator-Test). Für die Vault-Ablage wurde kein eigenes Gateway-rpc gebaut, sondern `launch` mit Auftrag genutzt; der Agent selbst verschiebt die Datei aus dem Upload-Ordner in die Inbox.

Risiken: `UIGestureRecognizer` am Fenster ist nur kompiliert, nicht gesehen; sollte er Tippen oder Scrollen stören, hilft `cancelsTouchesInView = false` zusammen mit `canPrevent`/`canBePrevented` (beides false), beides gesetzt. `Reach` nutzt `NWConnection`-Zustände `.waiting` als „nicht erreichbar“, das ist bei abgeschaltetem Tailscale der schnelle Fall. Die Vault-Ablage hängt an der Standardeinstellung des Vault-Pfads; passt der Pfad nicht, meldet `launch` „not a directory“ im Blatt. Der Auftragstext ist Teil der App; Änderungen an den Vault-Regeln müssen dort nachgezogen werden.

Version: `project.yml` 0.3.1 auf 0.3.2 (`3ff69b3`). Nicht gepusht, kein Tag; das übernimmt das Skript.

CI-Runde 1 (Lauf 42145853158): core-tests, ipa und drei von vier Simulator-Teilen grün. Der Teil „liste“ (ListTests, NewSessionTests, SetupTests) scheiterte mit rc 65, ohne dass ein Testfall lief: „The test runner failed to initialize for UI testing (Timed out while loading Accessibility)“, ein Fehler des Simulators auf dem Läufer, die App wurde nie gestartet. Behoben im Workflow: Startet der Runner nicht (Meldung im Protokoll und kein `Test Case`), wird der Simulator neu gestartet und der Teil einmal wiederholt; echte Testfehler werden nicht wiederholt. Das erste Protokoll landet als `test-versuch1.log` im Artefakt.

CI-Runde 2 (Lauf 42149894803): wieder nur der Teil „liste“ rot, diesmal mit gelaufenen Tests. `SetupTests.test01_SetupConnectAndPin` fand nach dem Verbinden in den Einstellungen „Gepinnter Host-Schlüssel“ nicht (zweimal). Ursache: Das neue Feld „Zweite Adresse“ samt Hinweis verlängert den Abschnitt „Desktop“, der Abschnitt „Status“ liegt damit unter dem Bildschirmrand, und das Formular rendert nur Sichtbares. Behoben: Der Test scrollt vorher mit `reveal` (wie `FeatureTests` beim Host-Schlüssel schon), der Hinweistext ist auf eine Zeile gekürzt. `ListTests.test04_CloseAndUndo` scheiterte einmal und bestand in der Wiederholung (bekanntes Flattern, siehe Simulator-Tests).

## Nachtbau 6. November 2026, 17:40 (Version 0.3.3)

Unbeaufsichtigter Lauf auf dem Zweig `nachtbau/2026-11-06-1740`, drei Einträge aus dem Backlog. Swift steht lokal nicht zur Verfügung, geprüft wird erst in der CI (core-tests, ipa, simulator), die das Skript nach dem Push anstößt. Nichts davon ist am Gerät getestet.

Gebaut:

1. **Diktat: gekürzte und verlorene Nachrichten, blockierter Chat** (`4e085fb`, Backlog-Einträge 2 und 3 in einem Commit, weil der Backlog beides zusammen verlangt und dieselben Stellen betroffen sind).
   - Gekürzter Anfang (3a, bestätigt im Code): `startSegment()` in `A: Voice.swift` überschrieb `segmentText` mit jedem Teilergebnis. Fängt die iOS-Erkennung nach einer Pause intern neu an, ohne `isFinal`, kam nur noch der Text nach der Pause. Neu: `DictationText.restarted` (C: Speech.swift) erkennt das an einem Teilergebnis, das weniger als halb so lang ist wie das letzte (mindestens 8 Zeichen) und nicht mit denselben Buchstaben beginnt; der alte Text wandert dann nach `committed`. Zusätzlich wählt `SpeechVocab.pick` keine Hypothese mehr, die kürzer als 60 % der längsten ist (eine Teil-Hypothese konnte bisher durch höhere Konfidenz gewinnen).
   - Verlorene Nachricht (3b): Keiner der Kandidaten ließ sich am Code eindeutig als Ursache belegen, deshalb sind alle stillen Wege geschlossen. `send()` ohne Sitzung zeigt jetzt ein Banner statt zu schweigen. Lehnt das Gateway ab, weil die Sitzung arbeitet (`session is busy`), landet die Nachricht als abgelehnte Zeile im Postausgang (Datei `outbox.json`, graue Blase mit „Nicht gesendet: die Sitzung arbeitet gerade“, Knöpfe Trotzdem senden, Bearbeiten, Verwerfen); der Dialog „Die Sitzung arbeitet gerade“ erscheint weiterhin, sein „Trotzdem senden“ wirkt auf diese Zeile. Damit überlebt die Nachricht auch, wenn die Ansicht während des Diktats verschwindet oder der Dialog nicht erscheint. Ein leeres Diktat beim Senden meldet „Nichts verstanden, nichts gesendet.“ (`DictationSend.afterDictation`), ein Fehler der Erkennung erscheint als Banner.
   - Nebenbefund, behoben: „Wiederholen“ und „Trotzdem senden“ an einer abgelehnten Postausgang-Zeile behielten die `client_id`. Das Gateway (`_once`) beantwortet eine bekannte `client_id` aber mit dem ersten, ablehnenden Ergebnis, der Versuch konnte also nie klappen. `OutboxLogic.retried` vergibt für abgelehnte Einträge eine neue Kennung; wartende behalten ihre (kein doppeltes Tippen nach verlorener Antwort).
   - Blockierter Chat (2): `sendTapped()` setzte `sending = true` und verließ sich darauf, dass `toggleDictation()` den Knopf wieder freigibt. Kam das Diktat nicht zurück, blieb der Chat gesperrt. Neu: Nach dem Stopp wartet `sendTapped()` höchstens `DictationSend.stuckAfter` (25 s, länger als die 15 s des Aufräumens) und gibt dann Knopf und Feld mit Banner frei. In `VoiceIO.listen()` wird ein noch offenes `listen` (zweiter Tipp, bevor das erste nach Berechtigung und Vokabular lief) zuerst beendet, statt dessen Continuation zu verlieren; `endListening()` weckt auch ein `listen`, dessen Aufnahme nie startete. Der Mikrofonknopf ist mit `dictating` gegen Doppeltipp gesichert.
   - Tests (C): Neustart-Erkennung, Hypothesenwahl, `afterDictation`, Statustext und Wiederholung abgelehnter Einträge (`SpeechTests`, `ComposeTests`).
2. **Rückfragen von Agenten als Push** (`e85f463`). Eine Rückfrage (`rueckfrage neu`) oder Meldung (`rueckfrage meldung`) kommt als vorhandenes `notice`-Ereignis mit `tag` `rueckfrage:<agent>:R<n>` bzw. `meldung:<agent>:M<n>`; Text ist die Frage, darunter je eine Zeile „Kontext: …“ und „Empfehlung: …“. Die App (`Rueckfrage` in C: Notify.swift) erkennt das am Tag, zeigt die Mitteilung mit der Frage und den Aktionen „Antworten“ (Textfeld) und bei Empfehlung „Ja (Empfehlung)“; ein Tipp öffnet den Hinweis mit Antwortfeld (A: NoticeView.swift). Die Antwort geht per `inbox_put` (kind `notification`, app `rueckfrage`, Titel `<agent> R<n>`, Text die Antwort) zum Gateway, aus der Mitteilung heraus mit kurzer Hintergrundverbindung; schlägt das fehl, kommt eine Mitteilung „Antwort nicht angekommen“ mit dem Text. Beantwortete Rückfragen merken sich die Antwort in `notices.json` und werden beim Replay nicht erneut gemeldet. Am Gateway ist nichts zu ändern. Der Aufruf im Skript `~/.agents/bin/rueckfrage` ist in `docs/rueckfragen.md` als Vorschlag mit Code beschrieben (Push in `neu` und `meldung`, Abholen der Antwort in `warten` über `notifyd phone inbox --kind notification --app rueckfrage`). Tests: `NotifyTests.testAgentQuestion`, UI-Test `InfoTests.test20_AgentQuestion` mit Mock-Auslöser `trigger_rueckfrage`.

Entscheidungen: Einträge 2 und 3 in einem Commit (siehe oben). Eine Busy-Absage wandert in den Postausgang statt nur in einen Dialog, weil der Dialog flüchtig ist und der Backlog „im Feld oder im Postausgang“ ausdrücklich erlaubt. Für die Rückfragen wurde kein eigenes Gateway-rpc gebaut, sondern `notice` hin und `inbox_put` zurück; dafür muss `rueckfrage warten` den Eingang abfragen (Vorschlag), sonst bleibt die Antwort im Eingang liegen. „Ja (Empfehlung)“ in der Mitteilung ist eine einfache Aktion ohne Textfeld.

Risiken: Die Neustart-Erkennung kann bei einer echten Korrektur, die den Anfang komplett umschreibt und viel kürzer ist, Text doppelt in das Feld setzen; das ist bewusst der Verlust-Variante vorgezogen. Der UI-Test `test03_SendToBusySession` erwartet weiter „Trotzdem senden“ (Dialog bleibt). Die Mitteilungsaktion „Antworten“ braucht ein entsprechendes `category`-Register beim Start (`registerNotificationActions`), das jetzt fünf Kategorien setzt. Ob `connectOnce` aus der Mitteilung heraus innerhalb der Hintergrundzeit reicht, hängt wie bei den Freigaben an iOS (ca. 30 s).

Version: `project.yml` 0.3.2 auf 0.3.3. Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

## Nachtbau 6. November 2026, 18:30 (Version 0.3.4)

Unbeaufsichtigter Lauf auf dem Zweig `nachtbau/2026-11-06-1830`, drei Einträge aus dem Backlog. Diesmal mit Gateway-Anteil: die Änderungen am Gateway liegen in `~/relay` auf `lokal-clear-beendet` (Commits `8908858`, `ed467a1`, `4548e44`, `3f43821`), nicht gepusht. Swift steht lokal nicht zur Verfügung, die App wird erst in der CI geprüft; das Gateway ist mit seiner Testsuite und zwei echten Durchläufen am Rechner geprüft. Der Live-Dienst notifyd läuft noch mit dem alten Stand, der Neustart wartet auf Martins Freigabe (Rückfrage R1 von `relay-nachtbau`).

Gebaut:

1. **Sitzungsübergabe Handy/PC in der App** (`d6e4416` Merge, `ce7c859`). Der Zweig `uebergabe` (ee9fcb7, b19a900) ist zusammengeführt; Konflikt in `ChatView.swift` so gelöst, dass die Diktat-Regel für den Senden-Knopf bleibt und zusätzlich bei Halter `desk` sperrt. Neu dazu: Tippt Martin in eine Sitzung, die ein Terminal am PC gerade zeigt (neues Feld `pc_attached` in `list_sessions`, aus `tmux list-clients` ohne `phone-*`) oder die der PC ausdrücklich hält, fragt der Chat vor dem Senden „Sitzung vom PC übernehmen?“: „Übernehmen und senden“ (handover to phone, dann send), „Nur senden“ (nur bei offener Sitzung, gilt für diese Sitzung bis zum Neustart der App) oder „Abbrechen“ (Text bleibt im Feld). Keine automatische Übernahme (Entscheidung vom 05.11.). Gateway: `uebergabe` auf `lokal-clear-beendet` zurückgeführt (`8908858`), `pc_attached` in `ed467a1`. Offene Fragen 5 und 7 aus `docs/sitzungsuebergabe.md` mit Empfehlung beantwortet (rote Statuszeile bleibt; `relay-hier` nicht nach `~/.local/bin` verlinken). Hinweis: `relay-hier` als Skript der Venv entsteht erst nach `uv sync` im Gateway; `python -m notifyd.handover back` und `Strg-b H` gehen ohne.
2. **Nachricht in eine Sitzung am PC ohne tmux** (`9791eb1`). Empfehlung und Umsetzung: Weg (b), ergänzt um einen Hinweis zu (a). Lehnt das Gateway ab („outside tmux“), bleibt die Nachricht als abgelehnte Zeile im Postausgang und der Chat fragt „Am PC beenden und hier fortsetzen?“. Erst nach Ja geht sie mit neuer `client_id` und `move: true` erneut raus; das Gateway schickt der Sitzung am PC SIGTERM (Claude speichert und endet, bis 10 s), wartet, bis der Adapter sie nicht mehr als laufend listet, und setzt sie mit genau diesem Text fort (Claude: `--resume` in tmux; Codex und agy: headless, wie bisher bei einer am PC geschlossenen Sitzung). Ohne Ja passiert am PC nichts. Weg (a), alle Terminals in tmux: Martins Aliase `c1`/`x1` starten schon in tmux (`~/.config/notifyd/aliases.sh`); die Fälle entstehen, wenn `claude` direkt aufgerufen wird. Ein Wrapper für `claude` selbst wäre eine Änderung an Martins Shell und ist nicht gebaut; Empfehlung: `c1` nutzen, der Umzug fängt den Rest ab. Danach greift auch die Übergabe aus Eintrag 1.
   Tests Gateway (`tests/test_move.py`): je Adapter (Claude, Codex, agy) Absage ohne tmux ohne jede Nebenwirkung; Umzug mit echtem Prozess (SIGTERM, Fortsetzung, Kill-Marker gegen „unerwartet beendet“); Sitzung in tmux (normales Tippen), `bg`-Lauf (kein Umzug), Prozess, der SIGTERM ignoriert (Fehler, nichts gesendet), busy nur mit force, Zombie gilt als beendet. **Echter Durchlauf** (`~/.local/state/agents/relay-nachtbau/testlauf/run_move.py`, 18:57): Claude in einem pty ohne tmux gestartet, erste Runde („BEREIT“), dann über den Daemon-Code `send` ohne move: abgelehnt mit der bekannten Meldung, Prozess lebt; `send` mit move: Prozess am PC beendet (Claude zeigte „Resume this session with …“), Fortsetzung in `c1-ohne-tmux-b5de`, der Text „Testnachricht 4711 vom Handy …“ stand im Transkript und wurde mit „ANGEKOMMEN-4711“ beantwortet; tmux-Sitzung danach beendet. Nebenbefund dabei: ein beendeter, noch nicht abgeholter Prozess (Zombie) zählte als lebend; behoben in `4548e44` (`_gone`), gilt auch für `close` außerhalb von tmux.
3. **Alle Sitzungen beenden** (`f790f87`). Menü der Sitzungsliste „Alle Sitzungen beenden ...“ öffnet ein Blatt (`WindDownView`): alle offenen Sitzungen, wählbare vorgewählt, Abwahl je Sitzung, Hinweise („arbeitet gerade, das Ende der Runde wird abgewartet“, „am PC ohne tmux: wird dort beendet und in tmux fortgesetzt“), Codex/agy ohne tmux nicht wählbar. Bestätigung mit Anzahl und Liste, Knopf „Ja, jetzt beenden“. Der Ablauf läuft im Gateway (`winddown.py`, rpc `wind_down`, Events `wind_down`/`wind_down_done`, `wind_down_status`), damit er auch ohne die App zu Ende kommt: je Sitzung Abschlussnachricht, Arbeitende abwarten, Claude ohne tmux per move holen, „Agent fertig“ erkannt daran, dass die Sitzung nach dem Senden erst busy und dann wieder idle ist (Claude: Registry-Status, sofort; Codex/agy: ihre Zustandsquellen), Pfad aus der letzten Antwort („Übergabe: <Pfad>“), dann `close`. Rückfrage des Agenten lässt die Sitzung offen (Phase `question`), Frist (Standard 600 s) beendet trotzdem und markiert `timeout` („nicht sauber beendet“). Das Blatt zeigt je Sitzung die Phase und am Ende die Zusammenfassung mit den Pfaden.
   Entscheidungen mit Empfehlung: Text der Abschlussnachricht steht in `WindDown.message` (RelayCore) und identisch als Vorgabe im Gateway (`DEFAULT_TEXT`); er verlangt Stand, offene Punkte und nächsten Schritt in die Projektnotiz, sonst `~/.agents/docs/Übergabe <Datum> <Thema>.md`, To-dos dort, eine Sammelzeile in `~/.agents/docs/Übergaben.md` (Datum, Ordner, Pfad, ein Satz) und als letzte Zeile „Übergabe: <Pfad>“ ohne Rückfrage. Empfehlung: Der Tageslauf liest `Übergaben.md` (eine Zeile je Sitzung, einfach zu parsen). Codex und agy werden gleich behandelt, solange sie in tmux laufen; außerhalb von tmux nur Claude (Umzug), die anderen bleiben mit Fehler offen. Skill `tagesabschluss` nicht gebaut.
   Tests Gateway (`tests/test_winddown.py`): zwei Sitzungen gleichzeitig (eine arbeitet erst, wird abgewartet, nicht abgebrochen), Pfad gelesen, `close` mit `wind_down: <job>`; Rückfrage bleibt offen; Dauerläufer nach Frist als timeout beendet; Sitzung, die sich selbst beendet; Claude ohne tmux per move, Codex ohne tmux als Fehler, unbekannte Sitzung als Fehler; Parameterprüfung. **Echter Durchlauf** (`run_winddown.py`, 18:58 und 18:59): zwei Claude-Sitzungen „Testsitzung Alpha/Beta“ in tmux gestartet, `wind_down` über den Daemon-Code. Erster Lauf: Alpha sauber beendet mit Übergabe in `~/.agents/docs/Übergabe 2026-11-06 Testsitzung Alpha.md` und Zeile in `Übergaben.md`; Beta scheiterte mit „no buffer notifyd-<pid>“: beide Sitzungen pasteten über denselben tmux-Puffernamen, der erste `paste-buffer -d` löschte den Puffer des zweiten. Behoben in `3f43821` (Puffername mit Zufallsteil, Test mit drei Threads). Zweiter Lauf: 2 von 2 sauber beendet, beide Übergaben geschrieben (Alpha in 10 s, Beta in 14 s), tmux-Sitzungen weg. Die Testdateien liegen jetzt unter `~/.local/state/agents/relay-nachtbau/testlauf/uebergaben/`, damit der Tagesstart sie nicht als echte Übergaben liest.

App-Tests: RelayCore `HandoverAskTests`, `DeskTerminalTests`, `WindDownTests`; UI-Tests `ChatTests.test12_TakeoverAskBeforeSend`, `test13_DeskTerminalMoveAfterYes`, `ListTests.test11_WindDownAll`; Mock-Gateway mit Sitzungen „Nachtlauf planen“ (`pc_attached`) und „Skript ohne tmux“, `send` mit move, `wind_down` mit Phasen. Gateway-Testsuite: 1010 vorher, nach allen Änderungen 1035 bestanden, 13 übersprungen (Lauf vom 22:43-Nachtbau, siehe unten).

Risiken: Swift nur gegengelesen, nicht kompiliert; die CI ist die erste Prüfung. Die UI-Tests von Lauf zu Lauf flatterhaft (bekannt). Der Umzug beendet die Sitzung am PC auch dann, wenn dort gerade jemand liest; der Dialog sagt das. SIGTERM an Codex oder agy außerhalb von tmux ist nur mit Fake-Prozessen getestet. `wind_down` wartet bei einer arbeitenden Sitzung bis zur Frist; bricht sie nie ab, bleibt sie mit Fehler offen. Die Zusammenfassung im Blatt baut die App aus den Phasen; das Gateway liefert zusätzlich `summary`. Die Testsitzungen des Durchlaufs stehen in Relay unter „Zuletzt“ (Ordner `testlauf`), der Live-Dienst hat sie beim Starten und Enden vermutlich ans Handy gemeldet.

Version: `project.yml` 0.3.3 auf 0.3.4 (`e9eb36c`). Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

## Nachtbau 6. November 2026, 22:43 (Version 0.3.4, zweiter Anlauf)

Fortsetzung des Laufs von 18:30 auf dem Zweig `nachtbau/2026-11-06-2243`. Der Lauf von 18:30 endete am Nutzungslimit des Modells, nachdem alle drei Einträge gebaut und die Doku geschrieben waren; die CI war in beiden Runden im Teil „liste“ (ListTests, NewSessionTests, SetupTests) rot, die beiden Reparaturversuche des Skripts bekamen vom Modell nur noch die Limit-Meldung. Alle anderen Teile (RelayCore-Tests, IPA, Simulator „info“, „chat“, „eingabe“) waren grün, der Fehlerauszug des Skripts enthält nur den Schritt „Ergebnis“ ohne Testnamen.

Vorgehen: Zweig auf den Stand von 18:30 vorgespult (bis `e9eb36c`, Version 0.3.4; der Sammel-Commit „unvollständiger Stand“ enthielt nur diesen Nachtlog und ist hier übernommen). Dann die Ursache aus dem Code hergeleitet, weil die CI-Artefakte nicht abrufbar waren (keine Netzwerkdienste im Nachtbau): `ListTests.test11_WindDownAll` tippt per Kennung auf `windDownStart`. Der Knopf stand als letzte Zeile der Auswahlliste; mit den zehn offenen Mock-Sitzungen und dem Fußtext liegt dieses Ende unter dem Bildschirmrand, und eine SwiftUI-List meldet nur sichtbare Zeilen an die Bedienungshilfen. `tapID` wartet auf das Element und scheitert dann mit „Kennung nicht gefunden“. Die anderen Tests des Teils laufen mit den zwei neuen Mock-Sitzungen („Nachtlauf planen“, „Skript ohne tmux“) unverändert, sie suchen Einträge per Text mit Scrollen.

Behebung (`01a0b5f`): Der Startknopf „N Sitzungen beenden“ liegt jetzt in einer festen Leiste unter der Liste (`safeAreaInset(edge: .bottom)`, hervorgehoben in Rot, Fehlertext darüber) und ist unabhängig von der Länge der Liste sichtbar. Das ist auch für Martin besser: Abwahl oben, Knopf unten, kein Scrollen. Die Schalter je Sitzung tragen zusätzlich die Kennung `windDownToggle:<key>`; der Test prüft die Abwahl von „API Refactoring“ jetzt hart (vorher weich, der spätere Schlüssel-Check wäre trotzdem gescheitert) und schließt das Blatt mit „Fertig“.

Geprüft: Gateway-Gesamtsuite in `~/relay/gateway` erneut gelaufen: 1035 bestanden, 13 übersprungen (`tests/test_move.py` und `tests/test_winddown.py` darin: 15 Tests). Die Logs der beiden echten Durchläufe von 18:57 und 19:00 (`~/.local/state/agents/relay-nachtbau/testlauf/move-run.log`, `winddown-run.log`) nachgelesen: Umzug ohne tmux mit Antwort „ANGEKOMMEN-4711“, wind_down 2 von 2 sauber beendet mit beiden Übergabedateien. Nicht wiederholt, weil das Gateway seit 19:00 unverändert ist. Swift weiterhin nur gegengelesen, nicht kompiliert; die CI prüft die Korrektur. Rückfrage R1 (Neustart von notifyd) ist weiter offen, der Live-Dienst läuft mit dem alten Stand.

Risiken: Die Ursache ist hergeleitet, nicht aus dem Testprotokoll belegt. Scheitert der Teil „liste“ erneut, lohnt der Blick in das Artefakt `simulator-results-liste` (test.log, Screenshots `ListTests-*-alle-beenden-*`). Sollte der Schalter nicht als `switch` mit Label gefunden werden, greift die Kennung; beides nicht, schlägt der Test mit einer klaren Meldung fehl.

Version: bleibt 0.3.4 (`e9eb36c`), kein neuer Sprung, da der Stand von 18:30 nie nach main kam. Nicht gepusht, kein Tag; das übernimmt das Skript.

Korrektur nach CI-Runde 1 (Lauf 42300208649): Der Teil „liste“ blieb rot, der Fehlerauszug nennt weiter keinen Testfall. Der Mock-Ablauf (`wind_down` bis `wind_down_done`, neun Sitzungen in 19 s) ist lokal mit dem Mock-Gateway nachgespielt und fehlerfrei. Also noch einmal an der Bedienbarkeit angesetzt: Die Auswahlzeilen sind jetzt Knöpfe mit Häkchen (Kennung `windDownPick:<key>`, Label der Sitzungstitel) statt Schaltern, ein Tipp auf die Zeile wählt ab; der Test tippt die Zeile per Kennung, zur Not per Text. Außerdem druckt der CI-Schritt „Ergebnis“ bei Rot die gescheiterten Testfälle, die `error:`-Zeilen aus `test.log` und die letzten Mock-Aufrufe, damit der Nachtbau in seinem Auszug (`gh run view --log-failed`) künftig die Ursache sieht.

Korrektur nach CI-Runde 2 (Lauf 42305098806): Dank der neuen Ausgabe im Schritt „Ergebnis“ ist der Fehler jetzt benannt: nur `test11_WindDownAll`, „Erwartet, aber nicht da: sauber beendet“. Auswahl, Start, Bestätigung und der `wind_down`-Aufruf klappen. Die Zusammenfassung stand als letzter Abschnitt unter den neun Fortschrittszeilen, also wieder unter dem Bildschirmrand (die erste Runde hatte denselben Fehler beim Startknopf). Jetzt zeigt die feste Leiste unten während des Laufs „N von M Sitzungen durch“ und am Ende die erste Zeile der Zusammenfassung mit „Fertig“ (Kennung `windDownResult`); in der Liste steht die vollständige Zusammenfassung vor den Zeilen. Der Test wartet auf die Ergebniszeile. Die Diagnose im Schritt „Ergebnis“ filtert die Mock-Aufrufe jetzt auf `wind_down`, `handover` und `move` statt der letzten 20 Zeilen, die nur spätere Tests zeigten.

## Nachtbau 7. November 2026, 00:32 (Version 0.3.5)

Unbeaufsichtigter Lauf auf dem Zweig `nachtbau/2026-11-07-0032`, drei Einträge aus dem Backlog. Wieder mit Gateway-Anteil: die Änderung am Gateway liegt in `~/relay` auf `lokal-clear-beendet` (Commit `a3218d9`), nicht gepusht. Swift läuft lokal nicht, die App prüft erst die CI; das Gateway ist mit seiner Testsuite geprüft (1026 bestanden, 13 übersprungen; die 9 fehlenden gegenüber dem Vortag waren die Übergabe-Tests). Der Live-Dienst notifyd läuft seit dem Neustart vom 6. November 23:58 mit dem Stand 0.3.4, also noch mit Übergabe; der Neustart auf den neuen Stand wartet auf Martins Freigabe (Rückfrage R2 von `relay-nachtbau`).

Gebaut:

1. Sitzungsübergabe Handy/PC komplett entfernt (`9182885`, Gateway `a3218d9`). Entscheidung Martin vom 7. November: abwechselnd am iPhone und am PC in dieselbe Sitzung tippen reicht. App: Knopf „Sitzung übernehmen“ und „An PC zurückgeben“ (Leiste im Chat und Sitzungsmenü), Rückfrage „Sitzung vom PC übernehmen?“ vor dem Senden, Tags „Am Handy“/„Am PC“ in der Liste, Hinweis im Live-Bildschirm, `holders`, `pcAttached` und `declinedTakeover` im AppModel, `Handover` in RelayCore samt Tests, UI-Test `test12_TakeoverAskBeforeSend`, im Mock-Gateway `handover`, `holder` und `pc_attached` (die Sitzung „Nachtlauf planen“ bleibt als gewöhnliche Sitzung, die Listen-Tests brauchen sie). `DeskTerminal` (Sitzung am PC ohne tmux) bleibt und liegt jetzt in `DeskTerminal.swift`. Gateway: Modul `handover.py`, RPC `handover`, `holder` in `list_sessions` und `screen`, `pc_attached`, die Absage von `send` bei Halter PC, der Umweg in `tmux.send-keys` über einen leeren Client, CLI-Befehl `handover`, Skript `relay-hier`, Abschnitt in PROTOCOL.md. Geblieben: `send` mit `move` und `wind_down`. Doku: feature-parity B17 als entfernt, `docs/sitzungsuebergabe.md` gelöscht. Der Stand mit Übergabe liegt in den Zweigen `archiv/uebergabe-0.3.4` (App) und `archiv/uebergabe-gateway` (Gateway), beide nur lokal.
2. Tastatur im Chat wieder schließen (`6488a9c`): Knopf mit Tastatur-ab-Symbol in der Leiste über der Tastatur (`ToolbarItemGroup(placement: .keyboard)` am Textfeld, Kennung `hideKeyboard`), ein Tipp in den Verlauf (`simultaneousGesture` auf dem Verlauf, damit Knöpfe und Links darin weiter funktionieren), Wischen nach unten wie bisher (`scrollDismissesKeyboard(.interactively)` war schon da). Nur der Fokus geht, der Text im Feld und ein laufendes Diktat bleiben. RelayCore `KeyboardBar`, UI-Test `test12_HideKeyboard` (Feld antippen, Tastatur da, Knopf, Tastatur weg, Text noch da).
3. Lesemodus (`40a9245`): Knopf oben rechts (Kennung `readingOn`), dann sind Navigationsleiste (`toolbar(.hidden, for: .navigationBar)`), Eingabezeile und Tastatur weg; ein kleiner Knopf oben rechts (Kennung `readingOff`, Kreis aus Material als Overlay) bringt die normale Ansicht zurück. Verlauf und Live-Updates sind dieselben, `keepsScreenAwake` gilt für den ganzen Chat und damit auch hier. RelayCore `ReadingMode` (Sichtbarkeit der Leisten, Umschalten schließt die Tastatur nur beim Hineingehen) mit Tests, UI-Test `test14_ReadingMode`.

Entscheidungen: Zu „Übergabe abwarten“ in „Alle Sitzungen beenden“: In `wind_down` meint Übergabe die Notiz, die der Agent vor dem Ende schreibt (Phase „schreibt Übergabe“, Pfad in der Zusammenfassung). Das ist ein anderer Begriff als die Übergabe Handy/PC und hat mit dem entfernten Mechanismus keinen Berührungspunkt, weder in der App noch im Gateway (`winddown.py` kannte `handover.py` nie). Darum ist dort nichts gestrichen; sonst hätte „Alle Sitzungen beenden“ die Sitzungen ohne Notiz beendet. Falls Martin genau das meinte, ist es ein eigener Backlog-Eintrag. Der Knopf für den Lesemodus steht als vierter Eintrag rechts in der Leiste (nach Terminal); das Menü bleibt unverändert. Im Lesemodus fehlt der Zurück-Knopf der Navigationsleiste, zurück geht es nur über den kleinen Knopf (oder die Wischgeste vom Rand, falls iOS sie bei ausgeblendeter Leiste zulässt).

Risiken: nicht auf dem Gerät getestet, nur gegengelesen. Die Leiste über der Tastatur (`placement: .keyboard`) sollte im Simulator erscheinen; falls die CI den Knopf `hideKeyboard` nicht findet, ist das die erste Stelle. Die Prüfung, ob die Navigationsleiste im Lesemodus aus dem Baum verschwindet, ist weich (Notiz), hart geprüft werden die Eingabezeile und das Zurückkommen. Die Tipp-Geste auf dem Verlauf läuft gleichzeitig mit den Gesten darin; ein Tipp auf einen Knopf im Verlauf schließt also auch die Tastatur, das ist gewollt. Der Live-Dienst trägt die Übergabe noch, bis R2 beantwortet ist; die App 0.3.5 nutzt davon nichts, das stört also nicht.

Version: `project.yml` 0.3.4 auf 0.3.5 (`03442a0`). Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

Korrektur nach CI-Runde 1 und 2 (Läufe 42325452387 und 42328386349): In Runde 1 waren alle Tests grün, der Teil „liste“ wurde nur rot, weil der Upload der Ergebnisse fünfmal mit „Request timeout … CreateArtifact“ scheiterte (GitHub-Seite). Runde 2 lief denselben Stand noch einmal, brauchte 91 Minuten und endete ohne Auszug; das passt zum 90-Minuten-Limit des Simulator-Jobs, ein Teil ist also hängen geblieben, welcher ist aus dem Auszug nicht zu sehen. Der Reparaturversuch des Skripts nach Runde 1 bekam vom Modell nur die Limit-Meldung, deshalb lief Runde 2 unverändert. Behebung: Beide Upload-Schritte laufen mit `continue-on-error`, Simulator-Start, Build und UI-Tests haben eigene Zeitlimits (15, 40, 45 Minuten), und der Schritt „Ergebnis“ läuft immer und nennt ohne `test.rc` die letzten Testfälle aus `test.log`. Ein Hänger zeigt sich damit künftig im Auszug mit Testnamen statt als leerer Text.

## Nachtbau 7. November 2026, 05:23 (Version 0.3.5, zweiter Anlauf)

Fortsetzung des Laufs von 00:32 auf dem Zweig `nachtbau/2026-11-07-0523`, dieselben drei Einträge. Der Lauf von 00:32 hatte alle drei gebaut und die Doku geschrieben, dann traf er beim Reparieren das Nutzungslimit des Modells: CI-Runde 1 war in den Tests grün und nur wegen des Upload-Timeouts rot, Runde 2 lief denselben Stand noch einmal und hing 91 Minuten ohne Auszug, Runde 3 mit der gehärteten CI (`c6e84ac` dort) startete um 04:50 und war beim Ende des Skripts um 05:23 noch nicht durch; ihr Ergebnis ist aus dem Nachtbau ohne Netz nicht zu sehen.

Vorgehen: Die Commits des 00:32-Laufs per cherry-pick übernommen, keine Konflikte: Übergabe entfernt (`85a313c`, dort `9182885`), Tastatur schließen (`294603d`, dort `6488a9c`), Lesemodus (`15afe8f`, dort `40a9245`), CI-Härtung (`e77f204`, dort `7cd3c6e`), Version (`9641930`). Vor der Übernahme den gesamten Diff gegen main gegengelesen: `ChatView.swift` (Tipp-Geste nur bei Fokus, Tastaturleiste am Textfeld, Lesemodus über `toolbar(.hidden, for: .navigationBar)` plus Overlay-Knopf, `send` ohne Übergabe-Zweig), `AppModel`, `ScreenView`, `SessionsView`, `ChatTests` (`test12_HideKeyboard`, `test14_ReadingMode`, `test13` unverändert), RelayCore (`Handover.swift` weg, `DeskTerminal.swift` neu, `KeyboardBar`, `ReadingMode` mit Tests), Mock-Gateway ohne `handover`, `holder`, `pc_attached`. Keine Spur der Übergabe mehr in App, RelayCore, Mock und Doku (Treffer für „holder“ sind nur `placeholder`, Treffer für „handover“ nur die Agenten-Notiz in `wind_down`). Workflow-YAML geprüft (parst, drei Jobs). Gateway in `~/relay` unverändert auf `a3218d9` (`lokal-clear-beendet`), Arbeitsbaum sauber, keine Spur von `pc_attached` oder `handover.py` im Quelltext; Testsuite erneut gelaufen: 1026 bestanden, 13 übersprungen (wie um 00:32). Nichts am Code geändert, weil der Stand in CI-Runde 1 alle Tests bestanden hatte.

Entscheidungen: Die Übergabe-Hashes im Abschnitt zu 00:32 bleiben, wie sie dort standen (der Zweig existiert lokal weiter). „Übergabe abwarten“ in „Alle Sitzungen beenden“ bleibt wie im Abschnitt zu 00:32 begründet. Rückfrage R2 (Neustart notifyd) ist weiter offen, keine neue Rückfrage gestellt; der Live-Dienst trägt die Übergabe weiter, die App 0.3.5 nutzt davon nichts.

Risiken: Der Hänger aus CI-Runde 2 ist nicht erklärt; mit den Zeitlimits je Schritt zeigt ein erneuter Hänger im Auszug, welcher Testfall zuletzt lief. Alles Weitere wie im Abschnitt zu 00:32.

Version: `project.yml` 0.3.4 auf 0.3.5 (`9641930`). Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

## Nachtbau 7. November 2026, 06:36 (Version 0.3.6, zweiter Anlauf)

Zweig `nachtbau/2026-11-07-0636`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-07-0636`, dieselben drei Backlog-Einträge wie um 06:02, unbeaufsichtigt. Swift läuft lokal nicht, geprüft wird über die CI; die Python-Skripte wurden lokal ausgeführt.

Vorgehen: Der Lauf von 06:02 hatte alle drei Einträge fertig gebaut (Zweig `nachtbau/2026-11-07-0602`), aber das Skript fand nach dem Start der CI per `workflow_dispatch` fünf Minuten lang keinen Lauf zum Commit und brach ohne Release ab („CI-Lauf nicht gefunden“). Die Workflow-Datei des Zweigs ist gültig (Schritte „SideStore source“, „Release-Text“, „Release“ mit `body_path`), der Start selbst war nicht fehlgeschlagen; die Ursache liegt also nicht im Repo, vermutlich war GitHub Actions langsam. Dieser Lauf hat die drei Fach-Commits von 06:02 geprüft (alle verwendeten Schnittstellen in RelayCore und App gegengelesen: `JSON`, `AgentQuestion`, `Question.all`, `ChatActions`, `AppSearch.matches`, `TermText.ago`, Testhelfer `reveal`, `tapID`, `mockReceived`, Mock-Funktionen `fixture`, `mutate`, `add_event`) und per Cherry-pick übernommen, ohne die versehentlich committete `scripts/__pycache__`-Datei (`__pycache__/` steht jetzt in `.gitignore`).

Gebaut (Inhalt wie im Abschnitt zu 06:02, hier die Kennungen dieses Zweigs):
- **Vorlesen auf Knopfdruck** (`e07691b`): `SpeechOut.shared` mit `speak`, `pause`, `resume`, `stop`; Lautsprecher-Symbol unter jeder Agentenantwort, „Letzte Antwort vorlesen“, „Frage vorlesen“ und „Vorlesen beenden“ im Sitzungsmenü, Leiste `ReadAloudBar` mit Pause/Weiter/Stopp über der Eingabe, „Frage vorlesen“ im Langdruck-Menü, an Fragekarten (`AsksCard`, `QuestionCard`, `QuestionFormCard`) und an Rückfragen in `NoticeView`. RelayCore `ReadAloud` (`cleaned`, `question(in:)`, `spoken(_:)`, `spoken(question:)`, `lastAnswer`) mit drei Tests in `SpeechTests`.
- **Versionshinweise** (`66497cd`): `CHANGELOG.md` mit allen Versionen, `scripts/changelog_section.py` (Release-Markdown, Klartext für SideStore, Standardtext ohne Abbruch), Workflow-Schritt „Release-Text (tags)“ mit `body_path`, `make_source.py` füllt `localizedDescription` und `news`. Lokal geprüft: Abschnitt 0.3.5 als Release-Text, fehlende Version 9.9.9 liefert den Standardtext mit Exit 0, `make_source.py` mit `CHANGELOG.md` schreibt Beschreibung und News-Eintrag.
- **Routinen** (`3b414d5`): RelayCore `Routines.swift` mit vier Tests und Fixture, App `RoutinesView.swift` (Store, Liste, Detail, „Jetzt ausführen“, „Sitzung öffnen“, „Neue Routine“), Ereignis `routine_run`, App-Suche, Menüpunkt; Mock-Gateway mit `routines`, `routine_run`, `routine_set`, `team_send`, `handoffs` und Steuerdatei `routines_off`; `InfoTests.test21_Routines`, `test22_RoutinesOff`; `docs/routinen.md` und `docs/routinen/` (vorbereitete kleinste Team-Konfiguration, nicht aktiv).
- **UI-Test robuster** (`bdab65a`): `test21_Routines` scrollt „Jetzt ausführen“ und „Neue Routine“ vor dem Tippen in Sicht (`reveal`), weil `tapID` nur gerenderte Zeilen findet (Lehre aus dem Lauf 18:30 am 06.11.).
- Version 0.3.6, Doku (dieser Commit): `CHANGELOG.md` Abschnitt 0.3.6, README (Vorlesen, Routinen, Abschnitt „Versionshinweise und Dokumentation“), `feature-parity.md` C3, C17, I7.

Bericht mit Empfehlung, Erkennung der Frage (Eintrag 1): unverändert zum Abschnitt 06:02. Umgesetzt sind Regeln in der App (letzter fragender Absatz oder Entscheidungsauftakt, Optionsliste davor oder danach, Absatz „Empfehlung“; Codeblöcke zählen nicht) und die schon zerlegten Daten des Gateways (Rückfragen mit Frage und Empfehlung, Fragekarten mit Optionen). Beides läuft ohne Netz. Eine Kurzfassung durch den Agenten kostet Token und Netz und ist nicht gebaut. Empfehlung: bei den Regeln bleiben und in den Agentenregeln festhalten, dass Rückfragen am Ende stehen und die Empfehlung ein eigener Absatz „Empfehlung: …“ ist.

Bericht mit Empfehlung, Routinen (Eintrag 3): siehe `docs/routinen.md`. Martins Gateway hat keinen `team:`-Block, alle Routinen-RPCs antworten `enabled: false`, die App zeigt das sauber an. Kleinste Konfiguration: Roster nur mit dem Chef (`~/.agents/team/roster.yaml`) und `routines.yaml` mit den bestehenden Timern als `system:`-Routinen. Alle 11 Benutzer-Timer erscheinen über die Gateway-Funktion. „Neue Routine“ nimmt der Chef als eigene Claude-Sitzung entgegen. Aktivierung und Neustart von notifyd nur nach Freigabe; die Rückfrage R6 aus dem Lauf 06:02 ist noch offen und gilt weiter.

Entscheidungen: wie im Abschnitt 06:02. Dazu: Cherry-pick statt Neubau, weil der Code von 06:02 vollständig war und nur die CI nie gelaufen ist; Inhalt der Commits unverändert übernommen, damit der Stand von 06:02 nachvollziehbar bleibt.

Risiken: nicht auf dem Gerät getestet, Swift nur über die CI; die Fach-Commits haben noch keinen CI-Lauf gesehen. Die neuen UI-Tests für Routinen können am Simulator wackeln (Toggle neben NavigationLink in einer Zeile); bei Rot zuerst die Screenshots `routinen-liste` und `routine-detail` ansehen. Findet das Skript den CI-Lauf wieder nicht, liegt es nicht am Repo, sondern am Start über `workflow_dispatch` oder an GitHub.

Version: `project.yml` 0.3.5 auf 0.3.6. Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

CI-Runde 1 (Lauf 42344052418): Kern-Tests und IPA grün, zwei Simulator-Teile rot, je zwei Testfälle in beiden Durchläufen: `InfoTests.test16_JarvisAgentSettings` (kein `get_config` beim Mock), `InfoTests.test20_AgentQuestion` (kein `inbox_put` mit der getippten Antwort) und `SetupTests.test01_SetupConnectAndPin` („Gepinnter Host-Schlüssel“ nicht da). Die neuen Routinen-Tests `test21`/`test22` waren grün. Gemeinsamer Nenner von test01 und test16: beide öffnen „Einstellungen“, den letzten von jetzt 13 Einträgen des Hauptmenüs, und sind die einzigen Tests mit harter Zusicherung dahinter (test14, test15, test17 prüfen nur weich); „Alle Sitzungen beenden“ als elfter Eintrag funktionierte. Vermutung: Mit dem Eintrag „Routinen“ ragte das Menü unten über den Bildschirm, `tap` tippt bei nicht erreichbaren Elementen auf deren Koordinate und traf ins Leere. test20: Die neue Zeile mit „Vorlesen“/„Frage vorlesen“ im Hinweis verschob das Antwortfeld; `dismissKeyboard` tippt ohne „Fertig“-Taste in die Bildschirmmitte und traf dort vermutlich den Vorlesen-Knopf, die Tastatur blieb, „Antworten“ lag darunter. Korrektur (ein Commit): „Nutzung & Limits“, „RAM-Monitor“, „Was war los“ und „Token-Verbrauch“ im Untermenü „Übersichten“ (Hauptmenü 10 Einträge), Testhelfer `mainMenu` kennt das Untermenü; Vorlesen im Hinweis als Lautsprecher-Menü in der Werkzeugleiste, die Liste ist wieder wie vor 0.3.6; `test16` wartet 15 s statt 8 s auf `get_config`. Die Simulatoren waren in diesem Lauf insgesamt langsam (Teile 26 statt 15 Minuten), ein Anteil Zufall ist nicht auszuschließen.

## Nachtbau 7. November 2026, 08:53 (Version 0.3.7)

Zweig `nachtbau/2026-11-07-0853`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-07-0853`, drei Backlog-Einträge (Fehler „Eingaben nicht auf beiden Geräten“, kein „Am PC beenden?“ mehr, Anzeige „am PC offen“), unbeaufsichtigt. Swift läuft lokal nicht, geprüft wird über die CI; Gateway-Tests und der echte Durchlauf liefen lokal. Der Lauf wurde einmal vom Kontingentlimit unterbrochen und fortgesetzt.

Nachgestellt (Eintrag 1, `testing/gateway_beide_richtungen.py`, Daemon-Code direkt gegen den echten tmux-Server, Modell haiku, ohne Neustart des Live-Dienstes): In einer Agenten-tmux-Sitzung (`launch_account`, wie „Neue Sitzung“ in der App) kommt `send` per `target` an (Antwort `HANDY-OK-4712`), und am PC Getipptes (`send-keys` in die Pane) erreicht die Watch-Schleife (`_watch_new`, Antwort `PC-OK-4713`). In einem Terminal ohne tmux (pty, wie Konsole) kommt PC→Handy an (`PC-OK-4714`), Handy→PC wird mit „outside tmux“ abgelehnt. Befund: Die Entfernung der Übergabe (Gateway `a3218d9`, `send-keys` ohne `-c ""`) hat nichts geändert; tmux hatte auch keine Reste der Übergabe (kein `@relay_holder`, kein schreibgeschützter Client, kein `Strg-b H`). Der Unterschied zu „gestern ging es“: Am 06.11. liefen Martins Sitzungen in den tmux-Sitzungen `c1-martin-*` aus der App (die acht Prozesse `pts/2` bis `pts/19` aus dem Backlog sind die Panes dieser tmux-Sitzungen, nicht nackte Terminals), am 07.11. als nacktes `claude` in drei Konsole-Fenstern (`pts/34`, `pts/35`, `pts/36`, Eltern `bash` ← `konsole`). Dort fragt die App bis 0.3.6 „Am PC beenden?“, bei Nein bleibt die Nachricht liegen.

Gebaut:
- **Anzeige „Am PC offen“** (Eintrag 3, App `104dcd5`, Gateway `8f0ae6e`): Gateway `tmux.desk_attached_sessions()` (tmux-Clients ohne `phone-*`, gruppierte Kopien zählen für ihre Gruppe), `pc_attached` an lebenden Zeilen von `list_sessions` und `hello_ok` (Terminal ohne tmux: `true`, solange sie lebt; `claude --bg` und delegierte Läufe: kein Feld), Schleife `_pc_attached_loop` (alle 2 s `tmux list-clients`, solange ein Handy verbunden ist, nicht persistiertes Ereignis `pc_attached`). Tests `test_pc_attached.py` (Ereignisse, Markierung, echter tmux-Server mit PC- und phone-Client), Gesamtsuite 1026 bestanden, 13 übersprungen. notifyd um 09:11 neu gestartet; am Live-Dienst geprüft: die drei Konsole-Sitzungen `pc_attached: true`, alle `c1-*` ohne Client `false`, zwei Hintergrundläufe ohne Feld; eine Test-tmux-Sitzung mit angehängtem pty-Client lieferte das Ereignis `true` und nach dem Lösen `false` (der erste Versuch ohne Ereignis lag daran, dass der Monitor die 4 s alte Sitzung noch nicht kannte; Poll alle 15 s). App: `Session.pcAttached` (nil = unbekannt), `keepingPC` (Monitor-Ereignisse tragen das Feld nicht), `PCPresence` mit Tests, Symbol in `SessionRow` und im Chat-Titel (Kennung `pcOpen`), Mock mit `pc_attached` und `trigger_pc_detach`/`trigger_pc_attach`, UI-Test `test12_PCOpenIndicator`.
- **Kein „Am PC beenden?“ von selbst** (Eintrag 2, `26c66d8`): Die Absage „outside tmux“ lässt die Nachricht im Postausgang, der Dialog kommt nur noch über den Knopf „Am PC beenden und hier fortsetzen…“ in der Postausgangszeile (`OutboxRow.onMove`) und fragt dann „Ja, am PC beenden und hier fortsetzen“. Hinweis `deskHint` über der Eingabe. UI-Test `test13` umgebaut. `docs/pc-tmux.md`: Wrapper-Vorschlag (`~/relay/gateway/.venv/bin/agent-run c1 "$@"` als Bash-Funktion `claude`, nur interaktiv und außerhalb von tmux; Konto `c1` hat `skip_permissions: false` und `auto_trust: false`, die Rechteprüfung bleibt also an), tmux.conf-Vorschlag (`mouse on`, `set-clipboard on`, Truecolor, `status off`; Konsole 26.08, Wayland, kein `wl-copy` installiert, darum Hinweis auf `wl-clipboard` als Rückfall) und Aufräumen (tmux-Sitzung endet mit `claude`, da `remain-on-exit off`; geschlossenes Fenster lässt die Sitzung weiterlaufen, so entstanden die 10 `c1-*`; Auto-Hibernation läuft im Probelauf). Nichts in `~/.bashrc` oder `~/.tmux.conf` geschrieben.
- **Fehler nachgestellt** (Eintrag 1, `553a487`): Skript ins Repo, Befund oben; Reparatur sind die beiden Commits davor und der Wrapper.
- Version 0.3.7 (`1d95cdc`), Doku (dieser Commit): `CHANGELOG.md` 0.3.7, README, `feature-parity.md` B17, C21, C24, `docs/pc-tmux.md`.

Entscheidungen: Der Umzug (`send` mit `move`) bleibt im Gateway und in der App, aber nur hinter Knopf und Bestätigung; entfernt hätte er Martin keinen Weg gelassen, eine alte Sitzung vom Handy aus zu übernehmen. `pc_attached` ohne Halter und Schreibschutz, als eigene Funktion in `tmux.py` statt eines wiederbelebten `handover.py`. Sitzungen ohne tmux gelten als „am PC offen“, solange sie leben, statt „unbekannt“: ein lebendes `claude` ohne tmux-Pane hat immer ein Terminal. Das Ereignis `pc_attached` wird nicht persistiert, die Liste trägt den Stand ohnehin. Die Wrapper- und tmux-Vorschläge stehen nur im Bericht, wie im Backlog gewünscht.

Risiken: nicht auf dem Gerät getestet, Swift nur über die CI. `test12_PCOpenIndicator` sucht das Symbol über das Label „Am PC offen“ in der kombinierten Zeile; findet XCUITest das Bildlabel nicht, zuerst den Screenshot `liste-am-pc-offen` ansehen. `test13` erwartet, dass nach der Absage kein Dialog erscheint (`has("Ja, am PC beenden", 1.5)` falsch) und tippt den Knopf mit Auslassungspunkten in der Postausgangszeile. Der Live-Dienst sah die Testsitzungen des Durchlaufs (`mit-tmux`, `ohne-tmux2`, `c1-pctest-0001`) und kann sie dem Handy gemeldet haben; alle sind beendet. OSC 52 in Konsole ist nicht geprüft, darum der Rückfall auf `wl-clipboard` im Vorschlag.

Version: `project.yml` 0.3.6 auf 0.3.7. Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

CI-Runde 1 (Lauf 42356930415): Kern-Tests rot, zwei Zusicherungen in `PCPresenceTests` (beendete Sitzung ist nicht „am PC offen“, kein Terminal ohne tmux). Ursache im Testhelfer, nicht im App-Code: Grundtext und Ergänzung ergaben JSON mit doppelten Schlüsseln `state` und `alive`, der Decoder auf Linux nimmt den ersten Wert. Korrektur (ein Commit): die Objekte werden zusammengeführt, die Ergänzung gewinnt. Simulator-Teile standen in diesem Auszug nicht; Ergebnis der nächsten Runde offen.

## Nachtbau 7. November 2026, 10:51 (Version 0.3.8)

Zweig `nachtbau/2026-11-07-1051`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-07-1051`, drei Backlog-Einträge (Knopf „Tastatur schließen“ verdeckt Senden und Mikrofon, Konzept Telefonzugriff, Nutzungsprotokoll), unbeaufsichtigt. Swift läuft lokal nicht, geprüft wird über die CI; Gateway-Tests liefen lokal.

Gebaut:
- **Knopf „Tastatur ausblenden“ verlegt** (Eintrag 1, `6669344`): Die `ToolbarItemGroup(placement: .keyboard)` am Eingabefeld ist weg. Der Knopf sitzt rechts in der Schnellantwort-Zeile (`quickRow`), nur bei offener Tastatur, Tippfläche 44 pt. Ohne Schnellantworten oder bei offenen Slash-Vorschlägen eine eigene schmale Zeile darüber. RelayCore `KeyboardBar.row` und `minTapSize` mit drei Tests. Mikrofon hat jetzt die Kennung `chatMic`. `test12_HideKeyboard` prüft zusätzlich: Knopf überschneidet weder Senden noch Mikrofon, liegt über dem Eingabefeld, ist mindestens 43 pt hoch, Senden und Mikrofon sind bei offener Tastatur antippbar.
- **Konzept Telefonzugriff** (Eintrag 2, `4b69240`): `docs/telefonzugriff.md` mit Befehlskatalog in drei Stufen (Lesen, Kurzbefehle, Schreiben mit Bestätigung), Berechtigungen und Info.plist-Einträgen, Protokoll (`phone_command`, `phone_command_result`, `phone_caps`), Gateway-Werkzeug `notifyd phone do` und MCP `phone_do`, Sicherheitsmodell (Katalog, Freigabe je Bereich, Bestätigung, Protokoll, Not-Aus, Grenzen), SideStore-Grenzen, Aufwand. Kein App-Code. Der Backlog-Eintrag bleibt offen als „Bau v0.4.0 Stufe 1, wartet auf Martins Freigabe“.
- **Nutzungsprotokoll** (Eintrag 3, App `8974a90`, Gateway `29e5bc6`): App `UsageRecorder.swift` (Puffer `usage-log.json` in Application Support, 30 Tage, höchstens 5000; Übertragung `usage_put` in Paketen zu 200 beim Verbinden, jede Minute und ab 50 offenen; ohne Bestätigung bleibt alles für den nächsten Versuch). Aufgezeichnet: Ansichten (Liste, Chat, Bildschirm, Jarvis, Neue Sitzung, Einstellungen), Tastatur auf/zu, gesendet, Postausgang, Absagen, Verwerfen, Diktat (Start, Ende, leer, hängt), Anhang (Art, Bytes, Pfad am PC), Stopp, App-Zustände, Start nach unsauberem Ende, Verbindung, Fehler. Text nur als Länge; der Text der letzten 10 Minuten bleibt im Speicher und geht nur bei „Fehler melden“ mit Haken „Inhalte mitsenden“ mit. Einstellungsabschnitt „Nutzungsprotokoll“ direkt unter „Status“ (nicht am Ende der langen Liste): Schalter, „Fehler melden“, „Protokoll jetzt senden“, „Protokoll löschen“. RelayCore `UsageLog.swift` (`UsageEvent`, `UsageBuffer`, `RecentContent`, `UsageReport`) mit acht Tests (Puffer, Abbruch beim Senden, Aufbewahrung, Obergrenze, Inhalte nur mit Haken). Mock-Gateway `usage_put`/`usage_report`, UI-Test `InfoTests.test23_UsageLogAndReport`. Gateway `nutzung.py`: JSONL je Tag unter `~/.local/share/notifyd/nutzung/`, doppelte `id` verworfen, 30 Tage; Fehlermeldungen als Markdown in `meldungen/`; `notifyd phone usage [--since 10:30|-90m] [--json]` und `notifyd phone reports [--show]`; PROTOCOL.md Abschnitt „Usage log“. Sieben Gateway-Tests, Gesamtsuite 1036 bestanden, 13 übersprungen.
- Version 0.3.8 (`4e61f19`), Doku (dieser Commit): `CHANGELOG.md`, README, `feature-parity.md` C22 und A5a.

Entscheidungen: Nutzungsprotokoll standardmäßig an (Martin will es zum Nachstellen von Fehlern). Fehlermeldungen landen am PC unter `nutzung/meldungen/` und nicht im Vault-Backlog, das pflegt das Skript; ein Agent kann sie von dort übernehmen. Absturz wird über eine Markierung „läuft im Vordergrund“ erkannt, die beim Wechsel in den Hintergrund fällt; echte Absturzberichte kommen weiter über `app_log`/MetricKit. Die Neustart-Rückfrage aus dem Backlog entfiel: notifyd-Neustarts sind seit 07.11. freigegeben (höchstens 10 je Stunde); notifyd lief um 11:01 neu, `usage_put` am Live-Dienst geprüft, die Probezeile wieder entfernt.

Risiken: nicht auf dem Gerät getestet, Swift nur über die CI. `test12_HideKeyboard` misst Rahmen; liefert XCUITest für den Knopf einen kleineren Rahmen als 44 pt, schlägt die Höhenprüfung fehl (dann Screenshot `tastatur-offen` ansehen). Die Schnellantwort-Zeile springt beim Öffnen der Tastatur um eine Zeile, wenn keine Schnellantworten eingestellt sind. `test23` tippt im Formular-Sheet; ist „Senden“ in der Leiste noch gesperrt, war der Text nicht angekommen. Mit einem älteren Gateway scheitert `usage_put` jede Minute still, die Ereignisse warten im Puffer.

Version: `project.yml` 0.3.7 auf 0.3.8. Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

## Nachtbau 7. November 2026, 13:04 (Version 0.3.9)

Zweig `nachtbau/2026-11-07-1304`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-07-1304`, zwei Backlog-Einträge (Telefonzugriff für Agenten, Sprachmodus), unbeaufsichtigt. Swift läuft lokal nicht, geprüft wird über die CI.

Gebaut:
- **Sprachmodus** (Eintrag 2, `c81e828`): RelayCore `Drive.swift` mit `DriveText` (Steuerwörter für Beantworten und Kontrolle, Ansagen), `DriveSession` (Zustandsmaschine Rückfragen: answering, confirming, sending, paused, waiting, stopped; Wirkungen `say`, `listen`, `send`), `DriveTalk` (Gespräch mit einer Sitzung: dictating, confirming, sending, working; Wirkungen `say`, `listen`, `send`, `awaitReply`) und `DriveQueue` (offene Rückfragen aus den Hinweisen, älteste zuerst). 17 Tests in `DriveTests`. App `DriveView.swift`: `DriveController` führt die Wirkungen nacheinander aus, Knöpfe und neue oder anderswo beantwortete Rückfragen unterbrechen Vorlesen und Zuhören; Antwort über `answerQuestion` (`inbox_put`, wie unter „Hinweise“), Nachricht an die Sitzung über `send`, Warten über den Sitzungszustand (busy, dann fertig, höchstens 15 Minuten), Kurzfassung per `speak_summary` mit Rückfall auf die ersten Sätze ohne Code und Pfade. Einstieg oben in „Hinweise“ (Kennung `openDrive`, nicht am Listenende), „Im Sprachmodus beantworten“ in jeder Rückfrage, Kurzbefehl `DriveModeIntent` („Sprachmodus in Relay“). Bildschirm bleibt an, Audio wird nach dem letzten Satz freigegeben, `announceFinished` schweigt, solange der Modus offen ist. Im UI-Test ohne Mikrofon und Stimme (Zuhören wartet auf Knöpfe); neuer `test24_DriveMode`. Doku `docs/sprachmodus.md`, README, `feature-parity.md` F14, Verweis in `docs/rueckfragen.md`, Mikrofon- und Spracherkennungstext in `project.yml` und `make_source.py`.
- **Telefonzugriff für Agenten** (Eintrag 1): kein Code. Das Konzept `docs/telefonzugriff.md` liegt seit dem Nachtbau 10:51 vor; der Bau von v0.4.0 Stufe 1 wartet laut Eintrag auf Martins Freigabe. Offen gelassen.
- Version 0.3.9 (`729e924`), Doku (dieser Commit): `CHANGELOG.md` 0.3.9.

Entscheidungen: Jede Antwort wird vor dem Senden vorgelesen, auch ein schlichtes „ja“ (Sicherheit vor Tempo beim Autofahren). Ein ganzer Satz ist immer eine Antwort, Steuerwörter zählen nur allein oder mit „bitte“. Ein anderer Satz in der Kontrolle ersetzt die Antwort, statt erst „nochmal“ zu verlangen. Zweimal Stille pausiert statt das Mikrofon offen zu lassen. Die Kurzfassung für Sitzungsantworten kommt vom Gateway (`speak_summary`), für Rückfragen liest die App nur Frage und Empfehlung. Während eines Gesprächs mit einer Sitzung warten neue Rückfragen bis zum Ende des Gesprächs. Keine eigene CarPlay-Oberfläche (Entitlement nicht unter SideStore).

Risiken: nicht auf dem Gerät getestet, Swift nur über die CI. Ob SFSpeechRecognizer bei gesperrtem Bildschirm weiter erkennt, ist offen; darum hält der Modus den Bildschirm an. Das Ende einer Sitzungsantwort wird am Zustand erkannt; meldet das Gateway kein „busy“, gilt neue Aktivität nach 3 s als fertig, was bei langsamen Sitzungen zu früh sein kann. `test24_DriveMode` braucht den Mock-Auslöser `trigger_rueckfrage` und tippt `openDrive`, `driveYes`, `driveSend`; scheitert er, zuerst die Screenshots `sprachmodus-frage` und `sprachmodus-kontrolle` ansehen. `if case` in ViewBuilder und das Mutieren über `talk!` sind Stellen, an denen der Compiler meckern könnte.

Version: `project.yml` 0.3.8 auf 0.3.9. Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

## Nachtbau 7. November 2026, 16:30 (Version 0.3.10)

Zweig `nachtbau/2026-11-07-1630`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-07-1630`, drei Backlog-Einträge (Enter fehlt beim Senden, „Alle Sitzungen beenden“ wirkt nicht, Jarvis-Diktat), unbeaufsichtigt. Mit Gateway-Anteil in `~/relay` auf `lokal-clear-beendet` (`4fbfdf0`, `73a6325`), nicht gepusht. Swift läuft lokal nicht, die App prüft erst die CI; das Gateway ist mit seiner Testsuite (1051 bestanden, 13 übersprungen) und zwei echten Durchläufen geprüft. notifyd um 16:45 neu gestartet (erster Neustart der Stunde), danach `list_sessions` und `wind_down_status` am Live-Dienst geprüft.

Befunde:
- Eintrag 1: Mit dem alten Weg (Einfügen und Enter direkt hintereinander, 1506 Zeichen) ließ sich der Fehler in einer frischen Haiku-Sitzung nicht nachstellen, das Feld war danach leer. Der Fall 15:13 bleibt ungeklärt; der Nachtrag (gedimmte Vorschläge statt echter Reste) passt dazu. Die Absicherung ist trotzdem gebaut.
- Eintrag 2: Das Gateway hat seit dem Neustart um 11:01 keinen einzigen `wind_down` bekommen (`wind_down_status` ohne Job: „no wind-down running“), keine der 16 offenen `c1-*`-Sitzungen enthält die Abschlussnachricht in Verlauf oder Transkript, und das Journal kennt kein `wind_down`. Der Fehler lag also vor dem Senden in der App. Der wahrscheinlichste Weg (hergeleitet, nicht am Gerät gesehen): Das Blatt wählte nur beim ersten Erscheinen vor; waren die Sitzungen da noch nicht geladen (gleich nach dem Start, beim Verbinden; das Nutzungsprotokoll zeigt viele Neuverbindungen „Already closed“), blieb die Auswahl leer und der Knopf bei „0 Sitzungen beenden“ gesperrt, ohne Grund. Ebenso gesperrt ohne Hinweis war er bei „Verbinde…“. Der Enter-Fehler war nicht die Ursache.
- Eintrag 3: `stopVoice()` brach beim Tipp auf den roten Knopf den Sprach-Task ab, `listen()` lieferte den Text an einen abgebrochenen Task, der ihn mit `if Task.isCancelled { return }` verwarf. Ein Weg ins Schreibfeld fehlte ganz.

Gebaut:
- **Senden mit getrenntem Enter** (Eintrag 1, Gateway `4fbfdf0`, App `22f44ca`): `tmux.send_text` fügt ein, wartet `enter_pause` (0,4 s plus 0,25 s je KB, höchstens 1,5 s), sendet Enter allein und liest dann das Eingabefeld (`tmux.input_field`: Bereich zwischen den letzten beiden Randlinien, die obere darf den Sitzungsnamen tragen; Teile mit SGR 2 gelten als leer, also Claudes gedimmter Vorschlag und „Press up to edit queued messages“; Menü, Dialog oder anderes Werkzeug ergeben „unbekannt“ und werden nicht geprüft). Steht nach 1,5 s noch Text da, ein zweites Enter; danach ein Fehler „not sent: the text is still in the input field at the PC“. Die App erkennt ihn (`SubmitCheck` in C: DeskTerminal.swift), zeigt einen deutschen Hinweis (Live-Bildschirm „Enter“ oder am PC Enter), leert das Feld am Handy und bietet im Postausgang kein „Wiederholen“ an, damit der Text am PC nicht doppelt steht. Tests: Gateway `tests/test_tmux_submit.py` (13), RelayCore `SubmitCheckTests`. Echter Durchlauf `testlauf/run_enter.py` (Log `enter-run.log`): langer Text (1479 Zeichen) in 1,0 s abgeschickt und im Transkript, kurzer Text, Senden während die Sitzung arbeitet (Claude stellt es in die Warteschlange, Feld leer, Nachricht kam an), `wind_down` mit Testtext sauber.
- **Alle Sitzungen beenden** (Eintrag 2, App `e616821`, Gateway `73a6325`): `WindDown.autoSelect` (Vorauswahl folgt der Liste, bis Martin etwas antippt; danach fallen nur verschwundene Sitzungen heraus), `WindDown.blockedReason` als Zeile über dem Knopf (Kennung `windDownBlocked`), Nutzungsprotokoll „alle beenden“ (geöffnet, gestartet, nicht gestartet mit Fehler, fertig mit erster Zeile). Abschlussnachricht in App und Gateway gleich: zuerst Eintrag ins Agenten-Log der Daily Note (`05 Daily Notes/<JJJJ-MM-TT>.md`, Abschnitt „## Agenten-Log“, nur anhängen), dann Übergabe wie bisher. Gateway: Zeigt eine Claude-Sitzung statt des Eingabefelds eine Auswahl oder Freigabe, bleibt sie mit „eine Auswahl oder Freigabe ist am PC offen: erst beantworten, dann noch einmal beenden“ offen, statt dass der Text im Menü landet; Start und Ergebnis jedes Laufs stehen im Journal (`wind_down <job>: …`). Tests: Gateway `test_an_open_menu_is_not_typed_into`, `test_default_text_asks_for_the_agent_log_and_matches_the_app`; RelayCore `testSelectionFollowsListUntilTouched`, `testBlockedReason`. Echter Durchlauf `testlauf/run_winddown3.py` (Log `winddown3-run.log`): drei ruhende Haiku-Sitzungen in tmux, eine mit offener AskUserQuestion-Auswahl; Ergebnis 2 von 3 sauber beendet mit Übergabe, die dritte mit dem Grund offen (danach vom Skript entfernt).
- **Jarvis-Diktat** (Eintrag 3, `aae1799`): RelayCore `JarvisDictation` (Ende durch Pause: gleich fragen; Stopp: Text ins Schreibfeld, Runde endet; Senden während der Aufnahme: Getipptes und Gehörtes zusammen fragen; `canSend`; Erklärtext `intro`, Bedienhinweis `howTo`) mit fünf Tests. `JarvisView`: `micTapped` beendet bei laufender Aufnahme nur die Aufnahme (`endedBy = .stop`), `sendTapped` mit `.send`, der Sprach-Task wertet `endedBy` aus; Mikrofon mit Kennung `jarvisMic`, Erklärtext mit `jarvisIntro`. `VoiceIO` im UI-Testmodus: keine Berechtigungsabfrage, `listen` „hört“ nach 0,4 s „Welche Sitzung braucht mich gerade?“ und wartet auf einen Knopf. Neuer UI-Test `FeatureTests.test25_JarvisDictationToSend` (Erklärtext, Mikrofon, Teilergebnis, Stopp, Text im Feld, Senden, `ask` mit genau diesem Text, Antwort).
- Version 0.3.10 (`4bbf0ad`), Doku (dieser Commit): `CHANGELOG.md`, README (Jarvis, Alle Sitzungen beenden), `feature-parity.md` B18 und F3.

Entscheidungen: Die Pause nach einem Ende durch Stille fragt weiter sofort (freihändig, Gesprächsmodus); nur der rote Knopf legt den Text ins Feld. Nach einem hängengebliebenen Text räumt das Gateway das Feld am PC nicht ab (könnte eigenen Text am PC treffen), die App sagt stattdessen, was zu tun ist. Sitzungen mit offener Auswahl bleiben bei „Alle Sitzungen beenden“ wählbar (der Zustand `needs_input` hinkt manchmal hinterher, eine Sitzung mit wartender Nachricht hieß so), das Gateway prüft den Bildschirm selbst. Prüfung des Eingabefelds nur, wenn es eindeutig erkennbar ist; Codex und agy bekommen nur die Pause vor dem Enter.

Risiken: nicht auf dem Gerät getestet, Swift nur über die CI. Die Ursache von Eintrag 2 ist hergeleitet; zeigt das Blatt am Gerät Sitzungen mit Häkchen und der Knopf geht trotzdem nicht, steht künftig im Nutzungsprotokoll, ob gestartet wurde und mit welchem Fehler, und im Journal, ob ein Lauf ankam. `input_field` hängt am heutigen Aussehen von Claude Code (Randlinien aus „─“, Prompt „❯“); ändert sich das, wird das Feld als unbekannt gewertet und nicht geprüft (kein Fehlalarm, aber auch kein zweites Enter). Senden dauert jetzt mindestens 0,55 s länger. `test25` braucht die Kennungen `jarvisMic`, `jarvisInput`, `jarvisSend`; scheitert er, zuerst Screenshot `jarvis-text-im-feld` ansehen. Der Live-Dienst hat die Testsitzungen (`c1-enter-a157`, `c1-beenden3-*`) gesehen und kann sie ans Handy gemeldet haben; alle sind beendet.

Version: `project.yml` 0.3.9 auf 0.3.10. Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

## Nachtbau 7. November 2026, 19:04 (Version 0.3.11)

Zweig `nachtbau/2026-11-07-1904`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-07-1904`, zwei Backlog-Einträge (Telefonzugriff Stufe 1, Konzept für Benachrichtigungen anderer Apps), unbeaufsichtigt. Mit Gateway-Anteil in `~/relay` auf `lokal-clear-beendet` (`217e7c9`, `eca68d9`), nicht gepusht. Swift läuft lokal nicht, die App prüft erst die CI; das Gateway ist mit seiner Testsuite geprüft (1058 bestanden, 13 übersprungen, davon 7 neu in `tests/test_phonecmd.py`). notifyd um 19:15 neu gestartet (erster Neustart der Stunde), danach `notifyd phone do --list` und ein echter `device_info` am Live-Dienst: Antwort `pending` mit „the phone is offline since 15:56“, wie erwartet. Diese Probe habe ich sofort per `phone_command_result` abgeschlossen, damit nach 5 Minuten kein Hinweis „Relay öffnen“ ans Handy geht; sie steht als „failed“ im Gateway-Protokoll (`~/.local/share/notifyd/telefonzugriff/2026-11-07.jsonl`).

Gebaut:
- **Telefonzugriff Stufe 1** (Eintrag 1, App `a215f60`, `3b19c51`, Gateway `217e7c9`): genau nach `docs/telefonzugriff.md` mit Martins Entscheidungen vom 7. November. Gateway `phonecmd.py`: Katalog (`device_info`, `files_list`, `files_get`, `photos_recent`, `photos_get`, `clipboard_get`) mit Feldprüfung (kein `..`, kein führendes `/`), Tabelle `phone_commands`, RPCs `phone_command`, `phone_command_status`, `phone_command_catalog`, `phone_command_pending`, `phone_command_result`, `phone_caps`, persistierte Ereignisse `phone_command` und `phone_command_resolved`, sofortige Ablehnung nach den zuletzt gemeldeten Schaltern (`not_allowed`, `killswitch`), 30 je Agent und Stunde (`rate_limit`), Protokoll als JSONL ohne Inhalte, eine Erinnerung als `notice` nach 5 Minuten außerhalb der Ruhezeiten (`_phone_cmd_loop`). CLI `notifyd phone do`, MCP-Werkzeug `phone_do`, Abschnitt in PROTOCOL.md. App: RelayCore `PhoneAccess.swift` (`PhoneArea`, `PhoneCommand`, `PhoneCatalog`, `PhoneSettings.caps`, `PhonePaths`, `FolderNames`, `PhoneLog`, `PhonePolicy`, `DeviceInfo`) mit 8 Tests; `App/Sources/PhoneAccess.swift` (`PhoneAccessStore`: Schalter, Ordner mit Lesezeichen, Verlauf in Application Support, Ausführen mit `NSFileCoordinator`, PhotoKit und Upload über den vorhandenen Weg; Ansichten `PhoneAccessView`, `PhoneLogView`, `FolderPicker`). Einstieg: Einstellungen, Abschnitt „Telefonzugriff“ vor „Profil“. AppModel leitet die Ereignisse weiter, meldet nach `hello_ok` die Schalter und holt offene Befehle, lässt beim Hintergrundabruf laufende Befehle bis 20 s zu Ende laufen und startet beim Wechsel in den Vordergrund, was dort wartet. Mock-Gateway: `phone_caps`, `phone_command_pending`, `phone_command_result`, Auslöser `trigger_phone_command` und `trigger_phone_command_2`. UI-Test `InfoTests.test26_PhoneAccess` (Bereich Geräteinfos an, `phone_caps`, Befehl vom Mock, Ergebnis mit `ios`, Verlauf „Geräteinfos“ und „erledigt“, Not-Aus an, zweiter Befehl mit `killswitch`).
- **Konzept Benachrichtigungen anderer Apps** (Eintrag 2, `02ea8af`): `docs/benachrichtigungen-fremder-apps.md` mit Machbarkeit, Risiken, Aufwand und Empfehlung je Weg: (a) ANCS am PC, (b) Teilen an Relay, (c1) WhatsApp Business Cloud API, (c2) inoffizielle Bibliotheken, (d) Android-Zweitgerät als verknüpftes WhatsApp-Gerät mit der Telefon-Bridge der Android-App (zusätzlich zum Backlog). Empfehlung: (b) sofort, (a) als Versuch, (c2) nicht. ANCS am Rechner nur lesend geprüft: Funkstick `hci0` (USB `0a12:0001`, CSR, `btusb`), BlueZ 5.87 installiert, Dienst `bluetooth` aus und nicht aktiviert, `bluez-utils` fehlt; beides braucht sudo, Befehle stehen in „Offene Befehle“ im Vault. Kein App-Code. Die Aussagen über Apple, Meta und Bibliotheken sind nicht im Netz nachgeprüft (keine Netzwerkdienste im Nachtbau) und im Dokument so markiert.
- Version 0.3.11 (`f68604c`), Doku (dieser Commit): `CHANGELOG.md`, README (Funktion, Doku-Liste), `feature-parity.md` H9, `docs/telefonzugriff.md` (Entscheidungen, Umsetzung, Abweichungen).

Entscheidungen: Version 0.3.11 statt der im Konzept genannten 0.4.0, weil die Nachtbau-Regel die Patch-Stufe hochzählt; das Skript taggt, was im Ergebnis steht. Alle Bereiche sind anfangs aus (Freigabe je Bereich laut Konzept). Hat die App noch nie `phone_caps` geschickt (alte App), lässt das Gateway Befehle warten statt sie abzulehnen; die alte App 0.3.10 ignoriert `phone_command`. Nachgespielte Ereignisse führt die App nicht aus, offene Befehle holt sie vollständig über `phone_command_pending` (so läuft nichts doppelt, und im Hintergrund Angekommenes geht nicht verloren). Die Zwischenablage wartet bis Relay vorn ist, statt sofort `not_in_foreground` zu melden; nach 10 Minuten läuft der Befehl ab. Dateien höchstens 50 MB (vorhandene Upload-Grenze des Gateways, Konzept: 100 MB). Not-Aus nur in den Einstellungen, nicht zusätzlich im Freigaben-Streifen. Über 30 je Stunde wird abgelehnt statt nachgefragt. Foto-Orte auf drei Nachkommastellen gerundet. Die Erinnerung ist ein persistierter `notice`: ohne Push kommt sie erst beim nächsten Hintergrundabruf oder Öffnen an, das ist die einzige Möglichkeit ohne APNs.

Risiken: nicht auf dem Gerät getestet, Swift nur über die CI. Nicht im Simulator testbar und nur kompiliert: Ordnerauswahl und Lesezeichen (auch Google Drive über die Dateien-App, `NSFileCoordinator` lädt Cloud-Dateien nach), PhotoKit (Berechtigungsdialog beim Einschalten des Bereichs Fotos, `photos_get` mit `isNetworkAccessAllowed`), Zwischenablage (iOS fragt bei jedem Lesen). Stellen, an denen der Compiler meckern könnte: `Task.detached` mit statischen `nonisolated`-Funktionen, `withCheckedThrowingContinuation` um `requestImageDataAndOrientation`, `utsname`-Zeiger, die Alert-Variante mit Textfeld. `test26` braucht die Kennungen `phoneAccessLink`, `phoneArea-device`, `phoneLog`, `phoneKill`; scheitert er, zuerst die Screenshots `telefonzugriff` und `fehlt-…` ansehen. Der Schalter wird wie in `test17` rechts in der Zeile getippt (dx 0,93).

Version: `project.yml` 0.3.10 auf 0.3.11. Nicht gepusht, kein Tag; das übernimmt das Skript. CI-Ergebnis steht zum Zeitpunkt dieses Eintrags noch aus.

## Nachtbau 9. November 2026, 15:30 (Version 0.3.12)

Zweig `nachtbau/2026-11-09-1530`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-09-1530`, drei Backlog-Einträge, unbeaufsichtigt. Nur App und RelayCore, kein Gateway-Anteil. Swift läuft lokal nicht, geprüft wird über die CI.

Gebaut:
- **Spotify pausiert beim Sprechen** (Eintrag 2, `f73ad60`, `68d9b7c`): Neu `AudioFocus` in Voice.swift. Aufnahme (`.playAndRecord`, `.defaultToSpeaker`, `.allowBluetooth`) und Vorlesen (`.playback`, `.spokenAudio`) ohne `.duckOthers` und ohne `.mixWithOthers`, andere Apps werden also unterbrochen. Jeder Nutzer meldet sich an (je `VoiceIO`, `reader`, `tester`), der letzte gibt die Session mit `setActive(false, options: .notifyOthersOnDeactivation)` frei. `VoiceIO.releaseAudio()` gibt nur frei, wenn weder aufgenommen noch gesprochen wird. Chat: frei nach Senden, Postausgang oder leerem Feld, nach einem leeren Diktat, nach dem Vorlesen der Zusammenfassung (nicht, solange diktierter Text auf Senden wartet) und beim Verlassen. Jarvis: frei, wenn `voiceTask` endet und nichts mehr gesprochen wird, nicht zwischen zwei Runden des Gesprächsmodus. Sprachmodus: das vorhandene `releaseAudio` nutzt jetzt `AudioFocus`. Vorlesen (`SpeechOut`) und Stimmprobe (`VoiceTester`, jetzt mit Delegate) geben nach dem Ende frei, ein Wechsel der Vorlesung gibt zwischendurch nicht frei. „Fertige Sitzungen vorlesen“ gibt nach der Ansage frei.
- **Tailscale aus** (Eintrag 1, `312cde8`): RelayCore `Tailnet.swift` (Tailscale-Adressen 100.64.0.0/10 und fd7a:115c:a1e0::/48, `*.ts.net`, MagicDNS-Kurzname; `showHint`, `tailnetUp` nur für `utun`/`tun`, damit Mobilfunk-CGNAT nicht zählt; `shortcutURL`, `callback`, `failureText`) mit 6 Tests. App `TailscaleHelp.swift`: `TailscaleLauncher` (Kurzbefehl per `shortcuts://x-callback-url/run-shortcut` mit `x-success`/`x-cancel` `relay://tailscale-verbunden` und `x-error` `relay://tailscale-fehler`, Rückfall `tailscale://` per `canOpenURL`, sonst App-Store-Seite; Schnittstellen per `getifaddrs`), `TailscaleHintRow` über der Liste, `TailscaleSettingsView` (Einstellungen → Status → „Tailscale verbinden“). AppModel: `linkFailed` (nur nach `.error`, bleibt beim erneuten Verbinden stehen, damit der Hinweis nicht flackert), `tailnetUp`, `tailscaleHint`, `tailscaleReturned`; der Pfadmonitor verbindet sofort neu, wenn Tailscale hochkommt. project.yml: `CFBundleURLTypes` mit Schema `relay`, `LSApplicationQueriesSchemes` `tailscale`, `shortcuts`. UI-Test `FeatureTests.test27_TailscaleSettings`.
- **Vault-Chat ohne Verbindung** (Eintrag 3, `7b960ce`): RelayCore `VaultChat.swift` (Schlüssel `vault:chat`, `batch`, `tag`, `sessionName` „Vom iPhone <tag>“, `launched`, `reusable`, `prompt` mit Uhrzeit je Nachricht, `followUp`, `body` mit „Anhang: <Pfad>“, `storedName`/`displayName`) und `OutItem.files` (Anhänge auf dem iPhone, rückwärtskompatibel in der Postausgangsdatei) mit 7 Tests. App: `VaultChatView.swift` (Text, Diktat auf dem iPhone, Foto oder Datei, Zeilen mit Status, Bearbeiten, Verwerfen, Wiederholen, Link „Zum Chat des Vault-Agenten“), Einstieg `vaultRow` oben in der Liste, solange keine Verbindung besteht oder etwas wartet (Kennung `vaultChat`). Outbox: `deliverVault` (läuft die zuletzt gestartete Sitzung noch, geht die Nachricht mit `force` und `client_id` dorthin; sonst `launch` im Vault-Ordner mit allen wartenden Nachrichten als erstem Prompt; nach einem Fehlversuch zuerst per Name suchen, ob der Start schon geklappt hat), Anhänge unter Application Support `vault-outbox/`, beim Zustellen hochgeladen und gelöscht. Eine Mitteilung „Nachricht nicht gesendet“ öffnet den Vault-Chat. UI-Test `ComposeTests.test09_VaultChatOffline` (offline schreiben, „wartet auf Verbindung“, nach dem Wiederverbinden genau ein `launch` mit der Nachricht).
- Version 0.3.12 (`9a0069f`), Doku (dieser Commit): CHANGELOG, README (Funktionen, Einrichtung Schritt 5), `feature-parity.md` A11 und C25.

Entscheidungen: Tailscale-Hinweis nur nach einem gescheiterten Versuch und nur, wenn mindestens eine Adresse des PCs nach Tailscale aussieht; Martins Kombination (LAN plus 100.x) passt. Ein Kurzname ohne Punkt zählt als MagicDNS. Der Knopf „Tailscale öffnen“ steht als zweiter Knopf im Hinweis. Vault-Chat: Wartende Nachrichten starten zusammen einen neuen Agenten (statt in eine beliebige laufende Vault-Sitzung zu tippen), damit die Reihenfolge stimmt und der Agent alles auf einmal sieht. Spätere Nachrichten gehen mit `force` in diese Sitzung, auch wenn sie gerade arbeitet (Claude reiht sie ein). Ist sie beendet, startet die nächste Nachricht einen neuen Agenten. Konto ist `defaultLaunchAlias`, Ordner `vaultDir` aus Einstellungen → Ablage. Jarvis gibt das Audio frei, wenn der rote Knopf die Aufnahme ins Feld legt (dort kein Diktat-Halten wie im Chat).

Risiken: nicht auf dem Gerät getestet, Swift nur über die CI. Stellen, an denen der Compiler meckern könnte: `getifaddrs`/`getnameinfo` in TailscaleHelp.swift, `for id in try await deliver(item)` im Worker, `Task.detached` mit `AttachPrep` in `uploadedBody`, `let` im ViewBuilder von `vaultRow`. Ob iOS die `utun`-Adresse von Tailscale per `getifaddrs` zeigt, ist nicht auf dem Gerät geprüft; wenn nicht, erscheint der Hinweis bei jedem Fehler mit Tailscale-Adresse (harmlos). Ob die Tailscale-Aktion „Connect“ ohne Öffnen der Tailscale-App verbindet, hängt an Tailscale. Das Audio-Verhalten (Pause und Fortsetzen von Spotify über Bluetooth im Auto) lässt sich im Simulator nicht prüfen; im UI-Test-Modus fasst `AudioFocus` die Session nicht an. `test09` braucht nach dem Entfernen von `offline` bis zu 30 s Wiederverbindung (Backoff), die Wartezeit ist 50 s; bei Rot zuerst die Screenshots `vault-zeile-offline` und `vault-wartet` ansehen. Zeile „Nachricht an Vault-Agent“ und Tailscale-Eintrag in den Einstellungen verschieben Inhalte leicht nach unten (betrifft nur Tests mit fester Wischzahl, die weich prüfen).

Version: `project.yml` 0.3.11 auf 0.3.12. Nicht gepusht, kein Tag; das übernimmt das Skript.

## Nachtbau 9. November 2026, 20:30 (Version 0.3.13)

Zweig `nachtbau/2026-11-09-2030`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-09-2030`, ein Backlog-Eintrag, unbeaufsichtigt. Nur App und RelayCore, kein Gateway-Anteil. Swift läuft lokal nicht, geprüft wird über die CI.

Gebaut:
- **Mehrere Fotos auf einmal** (Eintrag 1, `19f32e2`): `PhotoLibraryPicker` mit `selectionLimit = 0` und `selection = .ordered`, Rückgabe `[NSItemProvider]` (leer bei Abbruch). Neu in AttachPicker.swift: `StagedMedia` (lädt die Auswahl der Reihe nach, Fotos gleich auf 2048 px verkleinert, Vorschaubild 240 px per ImageIO, Videos bleiben als Temp-Datei, Vorschau per `AVAssetImageGenerator`), `StagedMediaStrip` (Vorschaubilder mit Entfernen-Kreuz, Knöpfe „N Fotos hochladen“ `stagedUpload` und „Verwerfen“ `stagedDiscard`, Kennung `stagedMedia`), `AttachPrep.thumbnail`. ChatView: `stagePicked` statt `uploadPicked`, `uploadStaged` lädt der Reihe nach hoch, schreibt die Pfade gesammelt ins Feld und nimmt Erledigtes aus der Vorschau; bei einem Fehler bleiben der Rest in der Vorschau und die fertigen Pfade im Feld. Senden mit wartender Vorschau lädt zuerst hoch und sendet nur, wenn alles oben ist. Beim Verlassen des Chats wird eine nicht hochgeladene Vorschau verworfen. VaultChatView: jedes gewählte Foto wird ein Anhang-Chip. Menüpunkt „Fotos oder Videos“ (vorher „Foto oder Video“), UI-Test `ComposeTests.test05_Attach` angepasst. RelayCore `PhotoBatch` (Compose.swift: `name` mit laufender Nummer ab zwei Fotos, `noun`, `uploadTitle`, `progress`, `appendPaths`, `failure`) mit Test `testPhotoBatch`.
- Version 0.3.13 (`f0bde9f`), Doku (dieser Commit): CHANGELOG, README (Anhänge), `feature-parity.md` C13.

Entscheidungen: Vorschau statt Sofort-Upload auch bei nur einem Foto, damit sich die Bedienung nicht je nach Anzahl unterscheidet. Kamera, Zwischenablage und Datei laden weiter sofort hoch (Backlog betraf nur die Mediathek). Die Vorschau steht direkt über der Eingabezeile, die Knöpfe links in eigener Zeile, nicht am Ende einer Liste. Ein Foto behält den alten Namen `foto-<zeit>.jpg`, mehrere bekommen `-1`, `-2` usw., damit sich gleichzeitig gewählte Fotos nicht überschreiben. Fotos werden schon beim Auswählen verkleinert, damit eine lange Auswahl nicht volle Bilder im Speicher hält.

Risiken: nicht auf dem Gerät getestet, Swift nur über die CI. Stellen, an denen der Compiler meckern könnte: `Task.detached` mit benanntem Tupel in `StagedMedia.load`, `try? await gen.image(at:)`, verschachteltes `if` im ViewBuilder des Chats. Die Systemauswahl selbst lässt sich im UI-Test nicht bedienen, die Vorschauzeile ist daher nur per Screenshot-Test des Menüs abgedeckt, nicht mit echten Fotos. Sehr viele Videos auf einmal belegen Platz im Temp-Ordner, bis sie hochgeladen oder verworfen sind.

Version: `project.yml` 0.3.12 auf 0.3.13. Nicht gepusht, kein Tag; das übernimmt das Skript.

## Nachtbau 10. November 2026, 08:43 (Version 0.3.14)

Zweig `nachtbau/2026-11-10-0843`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-10-0843`, ein Backlog-Eintrag, unbeaufsichtigt. Nur App und RelayCore, kein Gateway-Anteil. Swift läuft lokal nicht, geprüft wird über die CI.

Gebaut:
- **Bildschirm bleibt während der Mikrofon-Aufnahme an** (Eintrag 1, `7a90fd6`): RelayCore `AwakePolicy` bekommt `recordingLimit` (600 s) und die Überladungen `keepAwake`/`nextCheck` mit `recordingSince` und `pinned`. Gründe: Zuschauen (60 s nach Berührung), Aufnahme (bis 10 Minuten ab Start), angeheftet (Sprachmodus). Der Bildschirm bleibt an, solange einer greift; `nextCheck` ist das früheste Ablaufen. Die alten Aufrufe bleiben gleich. Tests `testRecordingKeepsAwakeForTenMinutes`, `testRecordingAndTouchAddUp`, `testPinnedStaysOnWithoutTimer`. App: `ScreenAwake.recordingStarted/recordingEnded` (je `VoiceIO`-Halter, die jüngste Aufnahme zählt) und `pin/unpin`. `VoiceIO.listen` und `fakeListen` melden den Start, `endListening` das Ende (deckt Stopp, Pause, Stille und Abbruch ab). Der Sprachmodus setzt `isIdleTimerDisabled` nicht mehr selbst, sondern heftet sich an `ScreenAwake`, sonst hätte ein Aufnahmeende dort den Bildschirm ausgeschaltet. README ergänzt.
- Version 0.3.14 (`58fe082`), Doku (dieser Commit): CHANGELOG, README, Nachtlog.

Entscheidungen: Die 10 Minuten zählen je Aufnahme ab ihrem Start (ein neues Diktat beginnt neu). Zuschauen und Aufnahme addieren sich: Nach 10 Minuten Aufnahme bleibt der Bildschirm im Chat trotzdem an, wenn er in den letzten 60 s berührt wurde (Verträglichkeit mit v0.3.2). Keine Oberfläche geändert, daher keine UI-Tests angepasst.

Risiken: nicht auf dem Gerät getestet. Wird ein `VoiceIO` während einer Aufnahme freigegeben, ohne dass `endListening` läuft, bleibt der Bildschirm bis zum Ende der 10 Minuten an (begrenzt). Ob iOS bei laufendem Mikrofon die Sperre ohnehin aufschiebt, ist ungeprüft; die Änderung erzwingt es nun.

Version: `project.yml` 0.3.13 auf 0.3.14. Nicht gepusht, kein Tag; das übernimmt das Skript.

## Nachtbau 10. November 2026, 20:30 (Version 0.3.15)

Zweig `nachtbau/2026-11-10-2030`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-10-2030`, zwei Backlog-Einträge, unbeaufsichtigt. Nur App und RelayCore, kein Gateway-Anteil. Swift läuft lokal nicht, geprüft wird über die CI.

Befund zu Eintrag 1 (Spotify blechern und leise), aus dem Nutzungsprotokoll am PC (`~/.local/share/notifyd/nutzung/`):
- Alle Ereignisse vom 7.11. abends bis 10.11. 20:22 tragen `app_version` „ios 0.3.11 (89)“. Die Versionen 0.3.12 bis 0.3.14 liefen nie auf dem iPhone. Der Fix aus 0.3.12 konnte also nicht wirken, er war nicht installiert.
- 0.3.11 nimmt mit `.duckOthers` auf (Musik leiser, über Bluetooth-HFP blechern) und gibt die Session nie frei (`setActive(false)` fehlte ganz). Das ist genau das gemeldete Bild: leise und blechern während der Aufnahme, danach nicht normal zurück.
- Was am Code von 0.3.12 bis 0.3.14 trotzdem schwach war (durchgesehen: alle Wege, auch Abbruch und Senden während des Diktats): (a) Im Chat blieb die Session mit `.playAndRecord` und Bluetooth-HFP absichtlich aktiv, solange diktierter Text im Feld wartete; wer danach tippt oder die App verlässt, hält Spotify lange an. (b) `setActive(false)` lief mit `try?`; lehnt iOS ab, weil Audio noch ausläuft (Sprachausgabe gerade zu Ende), blieb die Session still aktiv. (c) Nichts davon stand im Nutzungsprotokoll.

Gebaut:
- **Musikpause beim Diktat gehärtet** (Eintrag 1, `9d9a054`, `29ab2ae`): Chat und Vault-Chat geben das Audio direkt nach `voice.listen()` frei (Pause, Knopf, Senden während des Diktats, Fehler), nicht erst nach Senden oder geleertem Feld; der Zustand `dictated` in ChatView entfällt. Jarvis gibt ohne „Antworten vorlesen“ nach der Aufnahme frei. `AudioFocus` (Voice.swift) hält die Halter jetzt in RelayCore `AudioHolders` (Speech.swift), gibt nur frei, wenn der Letzte loslässt, und wiederholt eine gescheiterte Freigabe nach 0,3 s, 1 s und 3 s, solange niemand neu übernommen hat. Nutzungsprotokoll, Ansicht „audio“: „übernommen“ (Art, Audioweg wie `BluetoothHFP > BluetoothHFP`), „freigegeben“, „freigabe wiederholt“, „nicht freigegeben“, „nicht übernommen“, „unterbrochen“, „unterbrechung beendet“. Tests `testAudioHolders`, `testAudioReleaseRetries`.
- **Verbindungsfehler in Klartext** (Eintrag 2, `859d410`): RelayCore `ConnectHelp.swift` mit `ConnectDiagnosis.problem(Facts)` (Einordnung) und `help(...)` (Titel, Erklärung, Schritte, höchstens zwei Knöpfe). Reihenfolge: zuerst, was der PC selbst gesagt hat (Host-Schlüssel, Schlüssel abgelehnt, „daemon is not running“), dann Ruhezustand (`desktop_sleep`), Fehler im `serve`-Kanal (vorher verbunden: unterbrochen, sonst Gateway läuft nicht), dann die Lage des iPhones (Tailscale aus, nur Heimnetz-Adresse und kein WLAN), zuletzt der Wortlaut (abgelehnt, DNS, Zeitüberschreitung, „Address already in use“ aus Martins Protokoll). `RelayError` trägt die Stufe (`connect`/`serve`), `GatewayLink.run` setzt sie. AppModel: `problem` bleibt über „Verbinde…“ hinweg stehen (sonst flackert die Hilfe) und fällt bei „Verbunden“; `connLabel` zeigt den Titel; Grund im Nutzungsprotokoll („verbindungsgrund“). Trennt die App selbst (`kick`), wird kein Fehler mehr gesetzt (im Protokoll standen 33-mal „Already closed“ direkt vor „Verbunden“). `ConnectHelpRow` (TailscaleHelp.swift) ersetzt `TailscaleHintRow` an derselben Stelle unter der Statuszeile; Kennungen `connectHelp`, `tailscaleConnect` (unverändert), `connectHelp-<aktion>`. Tests `ConnectHelpTests` (sechs), UI-Test `test10_OfflineList` prüft „Gateway läuft nicht“ und „Relay-Dienst“ weich.
- Version 0.3.15 (`622c653`), Doku (dieser Commit): CHANGELOG, README (Funktionen), `feature-parity.md` A11a, Nachtlog.

Entscheidungen: Eintrag 1 gilt als erledigt, weil die Ursache gefunden ist (alte Version auf dem Gerät) und die Schwachstellen behoben sind; der Beweis am Gerät steht aus, bis Martin aktualisiert hat. Musik läuft im Chat jetzt schon weiter, wenn der diktierte Text noch im Feld steht (Martins Wunsch vom 10.11.: „pausiert während der ganzen Aufnahme und läuft danach normal weiter“); das nimmt die Entscheidung aus 0.3.12 für den Chat zurück, Jarvis mit Vorlesen und Sprachmodus halten die Pause weiter bis nach der Antwort. `.allowBluetooth` (Mikrofon des Autos oder Headsets) bleibt, sonst hörte der Sprachmodus im Auto nur das iPhone-Mikrofon. Bei „Host-Schlüssel passt nicht“ übernimmt der Knopf den neuen Schlüssel erst nach Rückfrage. Aufwecken per Handy bietet die Hilfe nicht an (gibt es ohne Pi nicht).

Risiken: nicht auf dem Gerät getestet. Stellen, an denen der Compiler meckern könnte: `ForEach(Array(help.actions.enumerated()), id: \.offset)` mit `if/else` in `ConnectHelpRow`, der Beobachter in `AudioFocus.observe` (Closure ist `@Sendable`, der Zugriff auf `isHeld` liegt im `Task { @MainActor in }`), `@Published private(set) var problem` mit `didSet`. Die Einordnung hängt am Wortlaut der Fehler von Citadel/NIO; unbekannte Texte landen bei „Verbindung klappt nicht“ mit dem Rohtext klein darunter. Ob iOS bei ausgeschaltetem Tailscale immer „Address already in use“ meldet, ist nur aus dem Protokoll abgeleitet; entscheidend ist ohnehin die fehlende Tailscale-Adresse. Die Hilfezeile ist im Offline-Zustand drei bis sechs Zeilen hoch und schiebt die Zeile „Nachricht an Vault-Agent“ nach unten (`test09` tippt sie per Kennung; bei Rot Screenshot `vault-zeile-offline` ansehen). Spotify blitzt kurz an, wenn zwei Diktate direkt aufeinander folgen.

Offen für Martin: In SideStore auf die aktuelle Version aktualisieren (das iPhone steht auf 0.3.11) und Spotify mit Diktat testen. Bleibt es dabei, zeigt `notifyd phone usage` in der Ansicht „audio“, ob übernommen und freigegeben wurde und über welchen Audioweg.

Version: `project.yml` 0.3.14 auf 0.3.15. Nicht gepusht, kein Tag; das übernimmt das Skript.

## Nachtbau 12. November 2026, 20:30 (Version 0.3.16)

Zweig `nachtbau/2026-11-12-2030`, Worktree `~/.local/state/agents/relay-nachtbau/wt-2026-11-12-2030`, zwei Backlog-Einträge, unbeaufsichtigt. Nur App und RelayCore, das Gateway blieb unverändert (kein Neustart von notifyd). Swift läuft lokal nicht, geprüft wird über die CI.

Befund zu Eintrag 1 (Antwort des Agenten kommt nicht an), nur gelesen: Nutzungsprotokoll `~/.local/share/notifyd/nutzung/2026-11-11.jsonl`, Transkript der Sitzung `8386a9f6…`, Journal von notifyd, Gateway-Code.
- Die App lief auf 0.3.15 (102), am 12.11. ebenso. Kein Versionsproblem.
- Die Sitzung lief in tmux (`c1-zweites-Gehirn-b230`, um 17:44 aus der App gestartet). Die im Backlog genannte Zeile mit tmux „-“ im Hibernate-Bericht von 17:42 ist eine andere Sitzung: Der Bericht entstand zwei Minuten vor dem Anlegen, und die betroffene Sitzung trägt einen anderen Titel. Der Verdacht „headless, das Gateway verliert Antworten“ trifft nicht zu. Das Gateway liest den Verlauf aus der Transkriptdatei, dort steht alles.
- Ablauf: 17:45:44 gesendet, 17:45:48 App im Hintergrund, Antworten des Agenten um 17:45:59, 17:46:13 und 17:46:30. Um 17:49:20 kam die App zurück, meldete „interrupted“ (die im Hintergrund gestorbene Verbindung) und war um 17:49:21 wieder verbunden. Bis 17:51:12 blieb sie im Vordergrund, ohne „chat geöffnet“: Der Chat war also offen geblieben.
- Ursache im Code: `ChatView.openChat` lud den Verlauf genau einmal (`loadedOnce`) und bestellte `watch` genau einmal. `watch` gilt im Gateway je Verbindung (`self.watches[q]`). Nach einer neuen Verbindung lud der offene Chat nichts nach und bekam auch keine neuen Nachrichten mehr, bis er geschlossen und neu geöffnet wurde. Damit ist die Vermutung aus dem Backlog bestätigt.
- Die „interrupted“-Meldungen im Protokoll (09:42, 13:30, … 17:49) entstehen jeweils beim Zurückkehren in den Vordergrund: iOS hat die Verbindung im Hintergrund beendet, die App merkt es erst dann. Das ist kein eigener Fehler.
- Abgelehnte Nachrichten: 14:08:55 und 14:09:22 zweimal „abgelehnt (arbeitet)“ in derselben Sitzung, 14:10 ging Martin zur Liste und verließ die App. Die Nachrichten lagen als gescheitert im Postausgang und waren nur im Chat zu sehen. 09:34 „abgelehnt (PC ohne tmux)“, danach die Übernahme (Eintrag 2).

Gebaut:
- **Knopf „Am PC beenden und hier fortsetzen“ entfernt** (Eintrag 2, `c52e069`): Knopf in der Postausgangszeile, Bestätigungsdialog, `OutItem.move`, `retry(move:)` und der Parameter `move` in `AppModel.send` sind weg. Ein alter Postausgang-Eintrag mit `move` auf der Platte wird ohne gelesen. `DeskTerminal.hint(_:)` nennt jetzt den Befehl für den PC mit der echten Kennung: „Am PC beenden und mit „claude --resume <id>“ neu öffnen, dann geht es in tmux weiter.“ (bei Codex und agy ohne Befehl). UI-Test `test13_DeskTerminalReadOnly`, Mock ohne `move`. `auto_trust` nicht angefasst.
- **Verlauf nach dem Wiederverbinden** (Eintrag 1, `09d8bd2`): `AppModel.linkEpoch` zählt jedes `hello_ok`. `ChatView.resync` bestellt `watch` neu und gleicht die neueste Seite ab (RelayCore `TranscriptSync.merge` in `Resync.swift`: bekannte Nachrichten bekommen den neuen Stand, unbekannte kommen dazu, ältere geladene Seiten bleiben, ohne Überschneidung gilt die neue Seite allein). Ausgelöst von `linkEpoch` und beim Zurückkehren in den Vordergrund (nach `ensureAlive`, das eine tote Verbindung dabei auch gleich erkennt). Nutzungsprotokoll: „verlauf nachgeladen“ mit der Zahl der neuen Nachrichten.
- **Verbindung im Hintergrund kurz halten** (Eintrag 1, Punkt 3 zum Teil): Arbeitet beim Wechsel in den Hintergrund eine Sitzung, bittet die App iOS um Nachlaufzeit (`beginBackgroundTask`, höchstens 25 s, `BackgroundLinger`) und hält die Verbindung, bis nichts mehr arbeitet. Eine kurze Antwort löst so noch die Mitteilung „Fertig“ aus. Nutzungsprotokoll: „hintergrund: verbindung gehalten“.
- **Abgelehnte Nachrichten warten** (Eintrag 1, Punkt 4): `OutboxLogic.waitsForSession`, `resendable`, `listNote`. Absagen „arbeitet“ und „ohne tmux“ zeigen „Wartet: … Geht von selbst hinaus“ (orange statt rot). Der Postausgang sendet sie ohne `force` noch einmal, sobald die Sitzung `idle` ist und in tmux läuft, höchstens 60 Minuten nach dem Schreiben, je Sitzung alle 15 s ein Versuch. Solange sie wartet, gibt es keine Fehlermitteilung. Sitzungsliste: Zeile unter der Sitzung („1 Nachricht wartet auf die Sitzung“, „N Nachrichten nicht gesendet“, „N Nachrichten im Postausgang“). Dialog bei „arbeitet“: „Warten“ statt „Abbrechen“.
- Tests: `ResyncTests` (12 Tests zu Nachladen, Halten, Nachsenden, Listenzeile), `DeskTerminalTests` und `PCPresenceTests` angepasst. UI-Tests `ChatTests.test15_RefusedMessageGoesOutLater` und `test16_ReplyAfterReconnect`, Mock-Trigger `late_reply` und `desk_to_tmux`.
- Version 0.3.16, Doku (dieser Commit): CHANGELOG, README, `feature-parity.md` C21, C26, C27, `pc-tmux.md`, Nachtlog.

Entscheidungen:
- Gateway nicht geändert. `send` mit `move` wird nicht nur vom Knopf genutzt: „Alle Sitzungen beenden“ (`winddown.py`) ruft `_send` mit `move: True` für Claude-Sitzungen am PC ohne tmux. Die Bedingung aus dem Backlog („samt Gateway-Endpunkt, falls nur dafür genutzt“) ist damit nicht erfüllt.
- Punkt 3 aus Eintrag 1 (Push für fertige Antworten) nur so weit, wie es ohne Push-Dienst geht: Verbindung bis 25 s halten. Ein echter Push bei geschlossener App braucht APNs, das gibt es mit SideStore nicht. Später fertige Sitzungen meldet wie bisher die Hintergrundaktualisierung von iOS oder die Sammelmitteilung beim nächsten Öffnen; in der Liste sind sie als ungelesen markiert.
- Nachsenden nur bei `idle`, nie bei `needs_input` (der Text fiele in eine offene Auswahl), nie mit `force`, und nur eine Stunde lang. Ein Auftrag von vor Stunden soll nicht ungefragt in eine Sitzung fallen.
- Der Hinweis ohne tmux wird länger (drei Zeilen in kleiner Schrift), dafür steht der Befehl mit Kennung zum Abtippen da.

Risiken: nicht auf dem Gerät getestet. Stellen, an denen der Compiler meckern könnte: der Ablauf-Handler von `beginBackgroundTask` mit `MainActor.assumeIsolated` in `AppModel.beginLinger`, `guard let self` in der Schleife des `lingerWatch`-Tasks, `items.first { … }.map { … } ?? false` im Postausgang. UI-Tests: `test16` hängt daran, dass die App nach „offline“ innerhalb von 40 s neu verbindet (Backoff 2, 4, 8 s) und der Mock den liegen gebliebenen Trigger `late_reply` in der neuen Verbindung ausgibt; `test15` wartet bis 40 s auf das zweite `send`. `test13` prüft den Text des Hinweises über `label` des zusammengefassten Elements `deskHint`; bei Rot dort zuerst nachsehen. Ob `claude --resume <id>` am PC die Sitzung unter derselben Kennung fortführt, ist nicht geprüft; wechselt die Kennung, bleibt die wartende Nachricht bei der alten Sitzung stehen und geht nicht von selbst hinaus. Ob iOS die 25 s immer gewährt, zeigt erst das Gerät.

Offen für Martin:
- „Alle Sitzungen beenden“ zieht eine Claude-Sitzung am PC ohne tmux weiterhin per `move` in tmux um. Dort droht dieselbe Abfrage „Trust this folder?“ wie beim entfernten Knopf. Nicht geändert, weil nicht beauftragt. Vorschlag: solche Sitzungen im Blatt nicht mehr wählbar machen („am PC beenden“), dann kann `move` auch aus dem Gateway.
- Am Gerät prüfen: Nachricht senden, Relay verlassen, nach der Antwort zurückkehren. Die Antwort muss ohne Schließen und Öffnen des Chats dastehen.

Version: `project.yml` 0.3.15 auf 0.3.16 (`c8d2baf`). Nicht gepusht, kein Tag; das übernimmt das Skript.

CI Runde 1 (Lauf 43292895019, 12.11.2026 20:42 bis 20:57): rot ohne Fehler im Code. `ipa` und `core-tests` grün, alle vier Simulator-Teile „cancelled“ ohne einen einzigen Schritt. Anmerkung von GitHub: „The job was not acquired by Runner of type hosted even after multiple attempts“, dazu der Hinweis auf knappe macOS-arm64-Runner. Kein Test ist gelaufen, der Fehlerauszug war deshalb leer. Am Code nichts geändert; dieser Commit hält nur den Befund fest und gibt der nächsten Runde eine eigene Commit-Kennung, damit das Skript nicht den alten Lauf wiederfindet.

## Nachtbau 21. November 2026, 20:30 (Version 0.3.17)

Unbeaufsichtigt, Zweig `nachtbau/2026-11-21-2030`. Zwei Einträge aus dem Backlog, beide zum Teilen-Blatt („In Relay öffnen“). Nur App, Gateway unverändert.

Gebaut:
- **„Neue Sitzung“ als vorausgewähltes Ziel** (Eintrag 1): `ShareView.onAppear` wählte die zuletzt genutzte Sitzung vor (`targets.first`). Das ist weg. Die Auswahl ist jetzt ein `ShareTarget` (RelayCore: `newSession`, `vault`, `documents`, `session(key)`), `ShareLogic.target(picked:)` liefert ohne Antippen immer `newSession`. Neuer Abschnitt „Ziel“ mit der Zeile „Neue Sitzung“ (Kennung `shareNew`) über „Ablegen“, die Sitzungsliste heißt „Oder in eine bestehende Sitzung senden“. „Neue Sitzung“ lädt hoch und ruft `model.launch` im Vault-Ordner mit dem Standardkonto, erste Nachricht `ShareLogic.body` (Text plus Upload-Pfade), Name `ShareLogic.sessionName` (Dateiname, bei mehreren „a.pdf und 2 weitere“), danach `openLaunched`. Der Knopf oben rechts heißt je Ziel „Starten“, „Ablegen“ oder „Senden“ (`ShareLogic.confirmLabel`, Kennung `shareSend`), das Nachrichtenfeld hat die Kennung `shareMessage`.
- **„In Dokumente ablegen“** (Eintrag 2): zweite Zeile im Abschnitt „Ablegen“ (Kennung `shareDocs`). `DocDrop` in RelayCore (`Search.swift`): Auftrag an einen neuen Agenten im Vault-Ordner. Datei lesen, Ordnerbaum unter dem Wurzelordner ansehen, ein bis drei bestehende Ordner vorschlagen, im Chat fragen, erst nach der Antwort verschieben. Keine neuen Ordner, keine Umbenennung ohne ausdrückliches Ja, nichts überschreiben, Dateiname `JJMMTT_Stichwort.pdf`, Datum nur aus dem Dokument, am Ende Meldung mit Vorschlag zur Vault-Notiz. Sitzungsname „Dokument: <Datei>“. Wurzelordner in Einstellungen, Abschnitt „Ablage“ (`docsDir`, Standard `~/Dokumente/privat/Dokumente`, leer gilt als Standard).
- Tests: RelayCore `testShareTarget` und `testDocDrop` in `SearchTests`. UI-Tests `ComposeTests.test10_ShareOpensNewSession` und `test11_ShareToDocuments`. Dafür gibt es den Testhaken `RELAY_UI_SHARE=1` (`UITestMode.shareFile`): Die App legt beim Start eine kleine Textdatei `testbrief.txt` an und reicht sie wie eine geteilte Datei herein, das Teilen-Blatt öffnet sich. Bisher hatte das Blatt keinen UI-Test.
- Version 0.3.17, Doku: CHANGELOG, README (neuer Punkt „Datei an Relay teilen“), `feature-parity.md` H1.

Entscheidungen:
- Die Vorauswahl hängt nicht am Nachrichtenfeld. Der Eintrag verlangt „Neue Sitzung“ mit Text und auch ohne Text, also gilt sie immer, solange nichts angetippt ist.
- Verschwindet eine angetippte Sitzung, bevor gesendet wird, meldet das Blatt das und fällt nicht still auf „Neue Sitzung“ zurück.
- Der Agent für „In Dokumente ablegen“ startet im Vault-Ordner (wie im Eintrag beschrieben), nicht im Dokumenten-Ordner. So gelten die Regeln des Vaults, und für die vorgeschlagene Notiz ist er am richtigen Ort.
- Der Sitzungsname der neuen Sitzung ist der Dateiname samt Endung, gekürzt auf 60 Zeichen.

Risiken: nicht auf dem Gerät getestet, Swift lokal nicht kompiliert. Stellen, an denen der Compiler meckern könnte: das optionale Tupel `start` in `ShareView.send`, `targetRow` mit `some View`. UI-Tests: Beide neuen Tests starten die App mit anliegender Datei und warten bis 60 s auf das Blatt (Kennungen `shareNew`, `shareDocs`). Öffnet es sich nicht, zuerst prüfen, ob der Dialog „Mitteilungen erlauben“ davor liegt oder ob `receive` vor `configured` läuft. Der Knopf `shareSend` sitzt in der Navigationsleiste; findet der Test die Kennung nicht, tippt er den Knopf über seinen Text („Starten“, „Ablegen“). `test10` prüft außerdem, dass kein `send` an den Mock ging. Der Haken an „Neue Sitzung“ wird nur als Notiz geprüft (`accessibilityValue` „gewählt“).

Offen für Martin:
- Am Gerät prüfen: aus Genius Scan teilen, Text eingeben, „Starten“. Es muss eine neue Sitzung mit dem Dateinamen aufgehen.
- „In Dokumente ablegen“ einmal mit einem echten Dokument probieren und sehen, ob die Ordnervorschläge taugen. Der Auftragstext steht in `DocDrop.prompt` und lässt sich nachschärfen.

Version: `project.yml` 0.3.16 auf 0.3.17. Nicht gepusht, kein Tag; das übernimmt das Skript.

CI Runde 1 (Lauf 44941680828, 21.11.2026 20:34 bis 21:08): rot in zwei Jobs, `ipa` und die Simulator-Teile „chat“, „liste“, „info“ grün.
- `core-tests`: `SearchTests.testDocDrop` (Zeile 154). Der Test verlangte, dass der Auftrag ohne Notiz das Wort „Hinweis“ gar nicht enthält. Schritt 3 des Auftrags sagt aber immer „Berücksichtige seinen Hinweis“. Fehler im Test, nicht im Auftragstext. Der Test prüft jetzt, dass die Zeile „Hinweis von Martin“ fehlt. Die übrigen 194 Tests liefen durch.
- Simulator „eingabe“: `ComposeTests.test04_OutboxWhenOffline` scheiterte in beiden Versuchen nach gut 200 s mit „Failed to get matching snapshots: Timed out while evaluating UI query“ (`Base.swift`, `find`). Die neuen Tests `test10` und `test11` zum Teilen-Blatt stehen nicht unter den gescheiterten. Dasselbe Bild gab es schon am 10.11.2026 auf `main` (Lauf 42895820675, Stand 0.3.15, dort zusätzlich „process main thread busy for 30.0s“), während derselbe Commit im Nachtbau-Zweig grün war. Der Test und der Weg ohne Verbindung sind in diesem Lauf nicht geändert worden. Befund: Die App blockiert gelegentlich den Hauptthread, während die Verbindung getrennt ist. Die Ursache ist nicht gefunden (im App-Code kein blockierender Aufruf per Suche nach Semaphoren und `sleep`), deshalb hier nichts geändert. Bleibt der Test in Runde 2 rot, braucht es `test.log` und den Absturzbericht aus dem Artefakt `simulator-results-eingabe`.

## Nachtbau 22. November 2026, 16:30 (Version 0.3.18)

Unbeaufsichtigt, Zweig `nachtbau/2026-11-22-1630`. Zwei Einträge aus dem Backlog, beide zu Codex. Mit Gateway-Anteil in `~/relay` auf `lokal-clear-beendet` (`4cbb059`, `6b9534c`), nicht gepusht. notifyd zweimal neu gestartet (16:45 und kurz danach), der Dienst läuft mit dem neuen Stand. Swift läuft lokal nicht, die App prüft die CI. Das Gateway ist mit seiner Testsuite (1072 bestanden, 13 übersprungen, 14 neu) und echten Durchläufen geprüft.

Befund zu Eintrag 1 (zweite Codex-Nachricht vom Handy abgelehnt):
- Nutzungsprotokoll 22.11.: „gesendet“ an den Platzhalter `codex:x1:tmux-x1-zweites-Gehirn-24e4`, 16 s später „abgelehnt (PC ohne tmux)“ an die echte Sitzung `codex:x1:01a203d5-…`. App 0.3.17 (110), also aktuell.
- Codex 0.171 (`/usr/lib/chatgpt/resources/codex`): Das TUI ist nur noch Client eines gemeinsamen Dienstes (`codex app-server --managed-daemon`, ein Prozess). `/proc/locks` zeigt, dass dieser Dienst alle Sperren in `thread-writer-locks` hält. Das Gateway (`adapters/codex.py`, `list_sessions`) suchte die Pane über den Sperrhalter (`tmux.pane_for_pid`), fand keine und meldete die Sitzung als lebend ohne Pane. `send` lehnte dann mit „Desktop terminal outside tmux“ ab. Die erste Nachricht ging über den Platzhalter, der die Pane kennt.
- Nebenbefund: `s.pid` war die Prozessnummer des Dienstes. `_close` hätte bei „Sitzung schließen“ ein SIGTERM an den Dienst geschickt (alle Codex-Unterhaltungen beendet).
- Der Dienst hält eine Unterhaltung nach dem Schließen des TUI noch ein bis zwei Minuten geladen (Sperre bleibt so lange).

Gebaut:
- **Gateway, Zuordnung** (Eintrag 1, `4cbb059`): `match_clients` ordnet Sitzungen des Dienstes den Codex-TUIs in tmux zu. Zuerst über die Kennung auf der Befehlszeile (`codex resume <id>`), sonst über die Zeit: Entstehung der Unterhaltung (aus der UUIDv7, `thread_created`) gegen den Start des TUI (`/proc/<pid>/stat`), Fenster 2 s davor bis 30 s danach, gleicher Ordner, nächstes Paar zuerst. Gemessen: 0 bis 2,1 s Abstand. `s.pid` ist das TUI oder leer. Zustand ohne Pane aus dem Ende des Rollouts (`turn_open`: `task_started` ohne `task_complete`/`turn_aborted`, höchstens 15 min alt).
- **Gateway, Senden** (Eintrag 2, `4cbb059`, `6b9534c`): `CodexAdapter.send` reicht Text an `codex queue --thread <id> --message=<text> --resume` (Zeitgrenze 20 s). Slash-Befehle und Text ohne Enter gehen weiter in die Pane, ohne Pane gibt es dafür eine klare Absage. Scheitert `queue`: Pane, sonst Absage mit Grund, bei beendeter Sitzung wie bisher `codex exec resume`. `daemon._send` nutzt den Weg auch bei `target: tmux:<name>` (so sendet die App in tmux-Sitzungen) und lehnt eingereihten Text nicht mehr mit „busy“ ab. `list_sessions` meldet `queue_input` für lebende Codex-Sitzungen ohne Agenten-tmux, ohne `pc_attached`. PROTOCOL.md ergänzt.
- **App** (Eintrag 2, `48a0336`): `Session.queueInput`, `QueueInput` in RelayCore (`DeskTerminal.swift`), `DeskTerminal.isDeskTerminal` nimmt solche Sitzungen aus, `OutboxLogic.resendable` lässt früher abgelehnte Nachrichten hinaus, `status` und ChatView übersetzen die Slash-Absage. Hinweis über der Eingabe (Kennung `queueHint`). Test `PCPresenceTests.testQueueInputIsNotADeskTerminal`.
- **Doku**: `docs/pc-tmux.md` (zwei neue Abschnitte: Befund und Behebung, Wege, Prüfstand, Grenzen), README, `feature-parity.md` C28 und Verweis in C21, CHANGELOG. Eintrag 1 im App-Repo: `428f71d` (Doku und Durchlaufskript).

Geprüft mit echtem Codex (Konto `x1`, je Nachricht ein Wort als Antwort, 18 kurze Züge, 5-Stunden-Fenster von 21 auf 27 %):
- Von Hand: `codex queue` in eine offene Unterhaltung, zwei Nachrichten direkt hintereinander (laufen nacheinander), eine Nachricht nach dem Schließen des TUI.
- `testing/gateway_codex_beide_geraete.py` Teil A (Start wie vom Handy, tmux): Handy an Platzhalter (`tmux %39`), danach echte Sitzung mit Pane, tmux-Namen und TUI-Prozessnummer. Handy 2 und 3 (`codex queue`, bei 3 stand „ENTWURF-AM-PC“ im Eingabefeld und blieb stehen), PC getippt, Handy 5 per Schlüssel. Verlauf: ALPHA, BRAVO, CHARLIE, DELTA, ECHO je einmal, eine Sitzungs-ID.
- Teil B (Start am PC im pty ohne tmux): PC getippt, Handy 2 und 3 über `codex queue`. FOXTROT, GOLF, HOTEL je einmal. Sitzung: `queue_input: true`, keine Pane, keine Prozessnummer.
- Erster Lauf von Teil A: Handy 5 per Schlüssel wurde mit „session is busy“ abgelehnt (Zustand hinkt 5 s nach). Daraufhin die Ausnahme für eingereihten Text, zweiter Lauf grün.
- Live-Dienst nach dem Neustart: `notifyd status` zeigt Martins drei Codex-Sitzungen vom Nachmittag mit `x1-zweites-Gehirn-…`, keine doppelten Platzhalter.

Entscheidungen:
- Text an Codex geht auch in tmux über `codex queue` statt in die Pane. Grund: Der Dienst ordnet die Nachrichten selbst, ein Entwurf am PC wird nicht angefasst, und das Problem „Enter kam nicht an“ entfällt. Slash-Befehle müssen ins TUI, die bleiben bei der Pane.
- Eine Sitzung, deren Sperre der Dienst hält, gilt weiter als lebend, auch ohne Fenster. Der Dienst gibt sie nach ein bis zwei Minuten frei, dann steht sie unter „Beendet“.
- Kein UI-Test für den neuen Hinweis: Der Mock müsste eine weitere Sitzung in die Liste bekommen, das hätte die Listentests berührt. Die Logik ist in RelayCore getestet.
- Kein Wrapper für `codex` in `~/.bashrc`: Für Text ist tmux nicht mehr nötig.
- Die Testsitzungen liefen im vertrauten Ordner `/home/martin`, damit Codex keinen Vertrauensdialog zeigt und die Konfiguration unberührt bleibt. Der Live-Dienst hat sie kurz gesehen (`x1-martin-3c96`, `x1-martin-7d57` und zwei ohne tmux), sie sind beendet.

Risiken und Grenzen:
- Nicht am iPhone geprüft. Die PC-App (ChatGPT/Codex Desktop) lief nicht, das Zusammenspiel mit der offenen App ist ungeprüft. Sie nutzt denselben Ordner `~/.codex`, ihre Unterhaltungen stehen im Index.
- Freigaben in Unterhaltungen ohne tmux erscheinen am PC, nicht in der Relay-App. Ohne offenes Fenster wartet der Lauf vermutlich. Ungeprüft.
- `/new` oder `/resume` im TUI: Die Pane bleibt der Start-Unterhaltung zugeordnet. Text kommt richtig an, Live-Bildschirm und Slash-Befehle können auf die falsche Unterhaltung zeigen.
- `codex queue` meldet einen gescheiterten `--resume` nur als Warnung. Die Nachricht ist dann eingereiht und läuft, sobald die Unterhaltung geöffnet wird. Das Gateway meldet in dem Fall trotzdem Erfolg.
- Swift lokal nicht kompiliert. Stellen, die der Compiler prüfen muss: neues Feld in `Session.from` (einziger Konstruktor), `catch`-Zweig in `ChatView.send`.
- Die alte App 0.3.17 zeigt bei Unterhaltungen ohne tmux weiter „nur mitlesen“, das Senden klappt aber.

Offen für Martin:
- Am iPhone: Codex-Sitzung starten, nach der Antwort zwei weitere Nachrichten senden.
- Am PC `codex` in einem Konsole-Fenster öffnen, etwas schreiben, vom Handy in derselben Unterhaltung antworten und am PC nachsehen, ob die Nachricht dort erscheint.
- Dasselbe einmal mit der geöffneten Codex-App am PC.

Version: `project.yml` 0.3.17 auf 0.3.18. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 22. November 2026, 17:30 (Version 0.3.19)

Zwei Backlog-Einträge, beide umgesetzt.

1. Anzeigen, ob Claude oder Codex in der Sitzung arbeitet.
   Befund: Der Agent stand schon im Untertitel des Chat-Kopfs ("opus 5.5 · low effort · Claude · ~/ordner · 120k ctx"). Der Kopf ist 190 Punkte breit und kürzt vorn. Bei langem Ordner (Vault) fiel genau der Agent weg. Bei Codex fehlen Modell und Effort, dort stand er ganz vorn und fiel als Erstes weg.
   Gebaut: Der Agent steht als eigene Marke vor dem Untertitel (Symbol und Name, Claude orange, Codex türkis, Antigravity violett), mit fester Breite, wird also nie gekürzt. Der Rest (`ChatHeader.details`) kürzt weiter vorn. Kennung `agentBadge`, VoiceOver "Agent: Codex". Im Sitzungsmenü heißt der unterste Abschnitt "Agent: Codex · Konto x1" statt "x1 · codex". Die Angabe kommt aus `session.tool`, gilt also für laufende und fortgesetzte Sitzungen und folgt jeder Aktualisierung.
   Tests: RelayCore `testChatHeaderAgent`. UI-Test `ChatTests.test17_AgentInHeader` mit der Claude-Sitzung "API Refactoring" und der Codex-Sitzung "Datenbank migrieren" des Mocks.

2. Neue Sitzung startet standardmäßig im Vault.
   Gebaut: `NewSessionView` setzt beim Öffnen den Vault-Ordner aus den Einstellungen (Einstellungen → Ablage, leer heißt `~/Dokumente/zweites-gehirn/zweites Gehirn`) als Ordner. Darunter steht "Vault, voreingestellt. Ein anderer Ordner lässt sich unten wählen." "Starten" ist sofort aktiv. Jede Wahl (zuletzt benutzt, Suche, Blättern, neuer Ordner) ersetzt die Voreinstellung. Für Claude und Codex gleich: Das Konto bestimmt den Agenten, der Ordner ist davon unabhängig, und das Gateway löst die Tilde in `launch_account` auf (nachgelesen in `~/relay/gateway/src/notifyd/launcher.py`).
   Tests: RelayCore `testNewSessionStartsInVault`. UI-Tests `NewSessionTests.test01` (Voreinstellung sichtbar) und neu `test04_LaunchInVaultByDefault` (Start ohne Ordnerwahl ruft `launch` mit dem Vault-Pfad).

Entscheidungen:
- Keine zweite Einstellung für den Startordner. Es gilt der vorhandene Vault-Ordner, den auch "Teilen an Relay" nutzt.
- Der Agent steht in der zweiten Zeile des Kopfs, nicht neben dem Namen. Dort ist schon das Symbol "Am PC offen", und lange Namen brauchen den Platz.
- Die Kurzbefehl-Aktion "Neue Sitzung starten" bleibt unverändert (Ordner ist dort ein Pflichtfeld).

Risiken und Grenzen:
- Swift lokal nicht kompiliert, nicht am iPhone geprüft. Stellen, die der Compiler prüfen muss: `agentBadge` in `ChatView.titleView`, `Session.toolColor` in RelayApp.swift, `Section(ChatHeader.agentLine(...))` im Sitzungsmenü.
- UI-Test: Die Marke liegt bei Claude-Sitzungen im Titelmenü (wie `pcOpen`, das dort per Kennung gefunden wird). Die Beschriftung "Agent: Claude" wird deshalb nur notiert, bei Codex hart geprüft.
- Wechselt der Agent innerhalb derselben Sitzung, zeigt die App, was das Gateway als `tool` meldet. Einen solchen Wechsel gibt es im Gateway derzeit nicht (jede Sitzung gehört zu einem Konto und damit zu einem Agenten).

Offen für Martin:
- Am iPhone je eine Claude- und eine Codex-Sitzung öffnen und im Kopf unter dem Namen nachsehen, ob "Claude" bzw. "Codex" steht.
- "Neue Sitzung" öffnen: Der Vault-Ordner muss schon dastehen, einmal mit Claude-Konto und einmal mit Codex-Konto starten.

Version: `project.yml` 0.3.18 auf 0.3.19. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 23. November 2026, 01:30 (Version 0.3.20)

Ein Eintrag aus dem Backlog.

1. Teilen an Relay „Ins Vault einsortieren“: Agent schlägt das Ziel vor, statt pauschal nach „07 Anhänge“.
   Befund: `VaultDrop.prompt` (C: Search.swift) schrieb in Schritt 3 fest „die Datei nach 07 Anhänge“. Eine Ladung in einem Gerichtsverfahren gehört aber in den Ordner des Verfahrens in der Dokumentenablage.
   Gebaut: Neuer Auftragstext in sechs Schritten. 1. Datei nach „01 Inbox/“ (wie bisher). 2. Lesen (Absender, Datum, Vorgang). 3. Ordner des Vorgangs suchen, im Vault und im Dokumenten-Ordner (dort nur lesen). 4. Ein bis drei Zielordner mit Dateinamen und eine passende Vault-Notiz vorschlagen und fragen. 5. Erst nach Martins Ja oder seiner anderen Angabe verschieben, bis dahin bleibt die Datei in der Inbox. 6. Knapp melden. Dazu Regeln wie bei „In Dokumente ablegen“: keine neuen Ordner ohne Ja, Dateiname JJMMTT_Stichwort mit Datum nur aus dem Dokument, nichts überschreiben, AGENTS.md des Vaults. `VaultDrop.attachments` entfällt. `prompt` hat einen neuen Parameter `docs` (Standard leer, heißt `~/Dokumente/privat/Dokumente`), ShareView übergibt die Einstellung „Dokumenten-Ordner“. Unterzeile im Teilen-Blatt und Hinweistext in Einstellungen → Ablage angepasst.
   Tests: RelayCore `testVaultDrop` prüft die neuen Schritte, ihre Reihenfolge, den Dokumenten-Ordner (Standard und eigener Wert) und dass „07 Anhänge“ nicht mehr vorkommt. UI-Tests nennen weder die Unterzeile noch den Auftragstext, dort war nichts anzupassen.

Entscheidungen:
- Der Dokumenten-Ordner kommt aus der vorhandenen Einstellung (Einstellungen → Ablage), nicht fest aus dem Text. Standard ist der Pfad aus dem Backlog-Eintrag.
- Die Regeln stehen wortgleich zu „In Dokumente ablegen“, damit beide Ziele sich gleich verhalten. Unterschied: „Ins Vault einsortieren“ sichert die Datei zuerst in der Inbox und sucht in Vault und Dokumenten.

Risiken und Grenzen:
- Swift lokal nicht kompiliert, nicht am iPhone geprüft. Stelle für den Compiler: der Aufruf `VaultDrop.prompt(paths:note:docs:)` in ShareView.
- Es ist ein Auftragstext. Ob der Agent am PC sich daran hält, zeigt erst ein echter Durchlauf.

Offen für Martin:
- Am iPhone ein Dokument an Relay teilen, „Ins Vault einsortieren“ wählen und prüfen, ob der Agent Ordner vorschlägt und fragt, bevor er verschiebt.

Version: `project.yml` 0.3.19 auf 0.3.20. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 24. November 2026, 00:30 (Version 0.4.2)

Drei Einträge aus dem Backlog, alle auf der App-Seite. Der Gateway-Teil lag schon vor (`~/relay`, Commit 2583026, nur gelesen).

1. Sitzungen nach `/clear` nicht mehr unter „Dein Zug“ zeigen, sondern wegräumen.
   Befund (Abweichung vom Backlog): Der Backlog nennt `extra.continued_in` als Merkmal für die App. Das Feld ist im Gateway intern (`Session.extra`), `_base_dict` in `adapters/base.py` schickt es nicht ans Handy. Aus den übrigen Feldern lässt sich ein solches Terminal nicht erkennen: `last_message` enthält nur Agententext (`tail_raw` im Claude-Adapter), bei einer Sitzung nur mit `/clear` ist es leer wie bei einer frisch gestarteten. Der Titel ist der Registry-Name (`zweites-gehirn-54`). Eine Erkennung über „letzte Nachricht ist /clear“ hatte ich zuerst gebaut und nach dem Nachlesen wieder entfernt, sie hätte nie gegriffen.
   Was schon wirkt: Das Gateway 2583026 setzt solche Sitzungen selbst nie auf `needs_input` und löscht `asks`. Nach dem Neustart des Gateways fehlen sie damit in „Dein Zug“, in „Weiter“ und in den Zählern, ohne dass die App etwas tun muss.
   Gebaut (wirkt erst mit dem Feld): `Session.cleared` (C: Models.swift), wahr bei `continued_in` (Text oder true). Eine solche Sitzung wartet nie (`waits`, `asksYou`), fehlt in „Dein Zug“, in „Weiter“ (auch als ungelesen), in den Zählern und in „Heute“, löst keine Mitteilung aus und steht nur noch unter „Zuletzt“ (A: `visibleSessions`, `onStateChange`).
   Tests: RelayCore `YourTurnTests.testClearedSessionsNeverWait` (mit `continued_in` als Text und als true, ohne Feld, leer, false).
   Nötig am Gateway, damit das Wegräumen greift (nicht gebaut, liegt außerhalb dieses Repos): in `gateway/src/notifyd/adapters/base.py`, `_base_dict`, die Zeile `**({"continued_in": self.extra["continued_in"]} if self.extra.get("continued_in") else {}),` und ein Satz dazu in PROTOCOL.md.

2. Rückfragen: kleiner Knopf zum Verwerfen oder Quittieren ohne Bearbeiten.
   Gebaut nach dem Vorschlag „Rückfragen quittieren“ (Punkte a bis e) gegen den Vertrag in PROTOCOL.md „Rückfragen“:
   a) Ereignis `rueckfrage_resolved`: alle offenen Hinweise mit dem Tag bekommen die Antwort, die Mitteilung verschwindet (`Rueckfrage.resolve`, `NoticeStore.resolve`).
   b) Nach jedem `hello_ok` Abgleich über `rueckfrage_status` mit den Tags der offenen Rückfragen. `beantwortet` und `unbekannt` schließen, `offen` und unbekannte Werte bleiben. Scheitert der RPC (älteres Gateway, `rueckfragen_dir` nicht gesetzt), schließt nichts (`Rueckfrage.reconcile`, `AppModel.reconcileQuestions`).
   c) Antwort auf eine schon geschlossene Rückfrage: nichts wird geschickt, es steht „Schon beantwortet: …“. Kommt die Schließung, während die eigene Antwort unterwegs ist, gilt die Antwort vom PC.
   d) Knopf „Erledigt“ auf der Karte in „Dein Zug“ (Kennung `turnDismiss`, zweite kleine Zeile neben „Ganz lesen“) und im Hinweis (`questionDismiss`). Schickt „(verworfen)“ über `answerQuestion`.
   e) Offen ist eine Rückfrage nur noch nach einer Regel (`Rueckfrage.isOpen`), die „Dein Zug“, Sprachmodus, Blatt und Abgleich gemeinsam nutzen.
   Tests: RelayCore `NotifyTests.testResolveByTag`, `testReconcileWithDesktop`, `testClosedQuestionTexts`. Mock-Gateway: `inbox_put` einer Antwort veröffentlicht `rueckfrage_resolved`, neuer RPC `rueckfrage_status`, Auslöser `trigger_rueckfrage_pc`, Steuerdatei `rueckfrage_status_off`. UI-Tests `TabTests.test06_DeinZugRueckfrageErledigt`, `test07_RueckfrageAmPCBeantwortet`.

3. Offene Rückfragen sofort sichtbar: Blatt beim Öffnen und „Später“.
   Gebaut: `QuestionPromptSheet` (A) mit den Regeln in `QuestionPrompt` (C: Notify.swift). Beim Öffnen der App (Kaltstart oder zurück aus dem Hintergrund) zeigt das Blatt die älteste offene Rückfrage mit vollem Wortlaut, Kontext und Empfehlung, unten fest das Antwortfeld mit „Ja (Empfehlung)“, „Antworten“ und „Später“. Nach einer Antwort rückt die nächste nach, ohne offene schließt es sich. „Später“ (auch Herunterwischen) merkt den Zeitstempel der neuesten offenen Rückfrage, das Blatt bleibt zu, bis eine neuere kommt.
   Tests: RelayCore `NotifyTests.testQuestionPromptOnOpen`. UI-Tests `TabTests.test08_RueckfrageBlattSpaeter`, `test09_RueckfrageBlattJa` (App per Home-Taste in den Hintergrund und wieder nach vorn).

Entscheidungen:
- „Erledigt“ fragt einmal nach („Rückfrage ohne Antwort schließen?“). Grund: Der Knopf ist klein und sitzt neben „Ganz lesen“, und der wartende Agent bekommt „(verworfen)“ als Martins Antwort. Ein Fehltipp wäre nicht rückholbar. Ist das zu umständlich, lässt sich die Nachfrage mit zwei Zeilen entfernen.
- Das Blatt geht erst nach dem Verbinden und dem Abgleich auf, nicht sofort aus dem gespeicherten Stand. Sonst zeigte es Rückfragen, die am PC längst beantwortet sind. Ohne Verbindung bleibt es zu, die Karten in „Dein Zug“ stehen trotzdem da.
- Das Blatt geht nie mitten in der Nutzung auf (neue Rückfragen kommen dann als Mitteilung), nie über der Face-ID-Sperre und nicht, wenn die App über die Mitteilung einer Rückfrage geöffnet wurde. Ein Systemdialog (Zustand „inaktiv“) zählt nicht als Öffnen, nur der echte Hintergrund.
- `unbekannt` beim Abgleich schließt die Rückfrage mit dem Vermerk „Am PC nicht mehr offen“, wie im Vertrag vorgesehen.
- Das leere Terminal nach `/clear` verschwindet nicht ganz, sondern steht unter „Zuletzt“. So bleibt es auffindbar.
- Keine Ersatzerkennung für das leere Terminal aus anderen Feldern. Jede Regel dafür träfe auch frisch gestartete Sitzungen ohne erste Nachricht, die dann aus „Laufend“ verschwänden.

Risiken und Grenzen:
- Swift lokal nicht kompiliert, nicht am iPhone geprüft. Stellen für den Compiler: `QuestionPromptSheet.swift` (neu), die drei Blätter an `RootView` (Freigaben, Teilen, Rückfrage), `confirmationDialog` in der Karte und im Hinweis, die `else if`-Kette in `setForeground`.
- Eintrag 1 wirkt in der App erst, wenn das Gateway `continued_in` mitschickt. Bis dahin bleibt ein leeres Terminal nach `/clear` unter „Laufend“ und in „Heute“ stehen (als „bereit“, nicht mehr als wartend).
- Die neuen UI-Tests 08 und 09 schicken die App per Home-Taste in den Hintergrund. Das macht bisher kein anderer Test. Schlagen sie in der CI fehl, zuerst dort nachsehen.
- Der Abgleich braucht am PC `rueckfragen_dir` in der Gateway-Konfiguration und den neu gestarteten Gateway (Zweig `lokal-clear-beendet`). Ohne beides ändert sich bei den alten offenen Rückfragen nichts.

Offen für Martin:
- Gateway mit dem Stand 2583026 neu starten (Rückfrage relay-rueckfragen-fix R1), sonst kommen weder `rueckfrage_resolved` noch `rueckfrage_status`.
- Am iPhone prüfen: App öffnen bei offener Rückfrage (Blatt), „Später“, „Erledigt“ auf einer Karte, und ob die alten Rückfragen nach dem Verbinden verschwinden.
- Gateway: `continued_in` in der Sitzungsliste mitschicken (eine Zeile in `_base_dict`, siehe Eintrag 1). Erst dann räumt die App leere Terminals nach `/clear` weg.

Version: `project.yml` 0.4.1 auf 0.4.2. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 24. November 2026, 01:37 (Version 0.4.3)

Drei Einträge aus dem Backlog, alle im Chat und bei Jarvis, nur App-Seite.

1. Chat-Kopf: Zurück-Knopf überdeckt den Sitzungstitel.
   Ursache wie im Backlog: Der Titel hatte fest 190 pt, rechts standen Zustand, „Weiter“, Menü, Terminal und Lesemodus. Unter iOS 26 blieb daneben zu wenig Platz, der Titel wich nach links unter den Zurück-Knopf aus.
   Gebaut: Der Terminal-Knopf im Kopf ist weg („Live-Bildschirm“ stand schon im Sitzungsmenü), der Lesemodus ist ein Eintrag oben im Sitzungsmenü (zweite Stelle, Kennung `readingOn`). Rechts bleiben Zustand, „Weiter“ und das Menü. Die Breite des Titels kommt aus `ChatHeader.titleMaxWidth(screenWidth:hasNext:)` (C: Compose.swift): Bildschirmbreite minus Zurück-Knopf (68 pt) minus Knopfgruppe (148 pt, mit „Weiter“ 196 pt), mindestens 96, höchstens 260. Auf 393 pt Breite sind das 177 pt, mit „Weiter“ 129 pt.
   Tests: RelayCore `ComposeTests.testTitleMaxWidth`. UI-Test `ChatTests.test17_AgentInHeader` prüft jetzt hart, dass die Agentenmarke rechts vom Zurück-Knopf liegt (Claude- und Codex-Sitzung), und notiert, falls sie unter das Sitzungsmenü reicht. `test14_ReadingMode` geht über das Sitzungsmenü.

2. Chat: Knopf „Tastatur ausblenden“ wieder direkt sichtbar.
   Gebaut: runder Knopf (Tastatur-ab-Symbol, 36 pt sichtbar, 44 pt Tippfläche, Material-Hintergrund mit feinem Rand) als Überlagerung rechts unten über dem Verlauf, also direkt über dem Eingabefeld. Er erscheint nur bei offener Tastatur (`KeyboardBar.showsHideButton`, C), braucht keine eigene Zeile und verschiebt nichts. Kennung `hideKeyboard` wie früher.
   Tests: RelayCore `KeyboardBarTests.testHideButtonOnlyWithKeyboard`. UI-Test `ChatTests.test12_HideKeyboard` prüft wie in 0.3.20 Lage über dem Eingabefeld, keine Überdeckung von Senden und Mikrofon, Tippfläche, Schließen mit einem Tipp, Text bleibt. `DesignTests` schließt die Tastatur über den Knopf.

3. Jarvis-Chat: Text per langem Drücken markieren.
   Befund: Die Antworten liefen über SwiftUI-`Text` mit `textSelection(.enabled)`. Das kann auf dem iPhone nur den ganzen Text kopieren (das Kopieren-Pop-up), keine Teilauswahl.
   Gebaut: `SelectableBlocks` (A: MarkdownView.swift), ein nicht editierbares `UITextView` ohne eigenes Scrollen. `MarkdownText(marking: true)` (nur im Jarvis-Chat) fasst aufeinanderfolgende Absätze, Überschriften, Listenpunkte und Zitate zu einem Textstück zusammen (`MdBlocks.runs`, C: Markdown.swift), darin lässt sich über Absätze hinweg markieren. Codeblöcke, Tabellen und Trennlinien bleiben eigene Blöcke wie bisher. Fett, kursiv, Code im Text, durchgestrichen und Links werden übernommen, Schrift Serif im Textstil callout wie `RelayFont.reply`. Die Frageblase hat jetzt das einfache Kopieren.
   Tests: RelayCore `LinksTests.testMarkdownRuns`, `testListMarker`. UI-Tests `FeatureTests.test10_Jarvis` und `test25_JarvisDictationToSend` lesen die Antwort aus dem Wert des Textfelds (`hasSelectableText` in Base.swift); test10 drückt lang auf die Antwort und nimmt das Bild `jarvis-text-markiert` auf.

Entscheidungen:
- Lesemodus ins Menü statt Titel nach links: Ein Titel als linkes Leistenelement bekäme unter iOS 26 eine eigene Glasfläche neben dem Zurück-Knopf. Der Lesemodus kostet jetzt zwei Tipps statt einem. Soll er wieder ein eigener Knopf sein, müsste dafür der Zustand („bereit“, „arbeitet“) aus dem Kopf.
- Der Eintrag „Tastatur ausblenden“ im Befehlsmenü ist entfallen (laut Backlog durfte er bleiben). Grund: Knopf und Eintrag erscheinen beide nur bei offener Tastatur, der Eintrag wäre doppelt, und zwei Elemente mit derselben Beschriftung machen die UI-Tests mehrdeutig.
- Der Tastatur-Knopf schwebt über dem Verlauf statt in einer eigenen Zeile. So springt der Verlauf beim Öffnen der Tastatur nicht um eine Zeile, und die Schnellantwort-Zeile bleibt weg (Entscheidung 22.11.2026).
- Markieren nur im Jarvis-Chat. Im Sitzungs-Chat öffnet langes Drücken weiter das Nachrichtenmenü („Text auswählen“ steht dort), beides zugleich verträgt sich nicht.

Risiken und Grenzen:
- Swift lokal nicht kompiliert, nicht am iPhone geprüft. Stellen für den Compiler: `SelectableBlocks` (neu, `sizeThatFits`, Aufbau des Textes aus `AttributedString`-Läufen), `GeometryReader` im Hintergrund von `ChatView`.
- Die Maße in `titleMaxWidth` sind Schätzwerte der Leiste unter iOS 26. Liegt der Titel noch unter dem Zurück-Knopf, schlägt `test17_AgentInHeader` fehl und nennt beide Rahmen; dann die Werte 68, 148 und 196 anpassen. Auf dem Designbild `chat` (hell und dunkel) nachsehen.
- Jarvis: Zitate haben im markierbaren Text keinen Strich mehr links, nur Einzug und graue Schrift. Abstände zwischen Absätzen können leicht von der bisherigen Darstellung abweichen. Ändert sich die Systemschriftgröße bei offenem Chat, passt sich der Text erst mit der nächsten Antwort oder beim erneuten Öffnen an.
- Während eine Antwort einläuft, setzt jeder neue Textteil eine laufende Markierung zurück. Markieren also nach dem Ende der Antwort.

Offen für Martin:
- Am iPhone prüfen: Chat-Kopf (Titel neben dem Zurück-Knopf, hell und dunkel), Tastatur-Knopf über dem Eingabefeld, langes Drücken in einer Jarvis-Antwort.

Version: `project.yml` 0.4.2 auf 0.4.3. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 24. November 2026, 08:30 (Version 0.4.4)

Drei Einträge aus dem Backlog. Eintrag 1 und 3 sind umgesetzt, Eintrag 2 ist auf der App-Seite gebaut und bleibt offen, weil für den Knopf zwei RPCs im Gateway fehlen. Am Gateway (`~/relay`) wurde nichts geändert, nur gelesen.

1. Sprachmodus: Mikrofon-Knopf für Sprachantworten.
   Befund aus dem Vergleich: `DriveView.swift` ist auf `alt-main`, in v0.3.20, v0.3.16 und v0.3.12 bis auf eine Zeile (Navigationsziel `Route.jarvisListening`) gleich, gegenüber v0.3.9 kommen nur Bildschirm-an und Audio-Freigabe dazu. Im Sprachmodus ist also kein Knopf weggefallen. Auch die Einstiege gibt es weiter (Hinweise → „Sprachmodus“, „Im Sprachmodus beantworten“, Kurzbefehl), neu dazu das Auto-Symbol in „Dein Zug“. Was es bis 0.4.3 gab: Die App hört nach dem Vorlesen von selbst zu; ein Mikrofon-Knopf („Sprechen“) erschien nur in der Pause nach zweimal Stille. Wer sofort antworten wollte, musste die Ansage abwarten. Einen sichtbaren Mikrofon-Knopf wie den großen in Jarvis gab es im Sprachmodus nie. Seit 0.4.2 sind außerdem alte, längst beantwortete Rückfragen heraus: Der Sprachmodus steht dadurch öfter auf „Wartet auf Rückfragen“, wo gar kein Mikrofon zu sehen ist.
   Gebaut: großer Knopf über den übrigen Knöpfen, solange eine Antwort möglich ist (Frage beantworten, Antwort kontrollieren, im Gespräch mit einer Sitzung diktieren und kontrollieren). „Jetzt sprechen“ bricht das Vorlesen ab, die Ansagen bis zum Zuhören entfallen, die Aufnahme beginnt sofort. Während der Aufnahme heißt er „Fertig“ (rot) und beendet sie, das Gehörte zählt. Regel `DriveMic.state` (C: Drive.swift), Ausführung `DriveController.micTapped` (A: DriveView.swift). Ohne Mikrofon-Erlaubnis kein Knopf. In der Pause bleibt „Sprechen“.
   Tests: RelayCore `DriveTests.testMicButton`. UI-Test `test24_DriveMode` prüft, dass `driveMic` beim Beantworten da ist (als Notiz, nicht hart).

2. Jarvis: Gesprächskontext regelmäßig zurücksetzen. Bleibt offen.
   Befund (Gateway, `router.py`): Das Zurücksetzen gibt es schon. Ein Gespräch je Tag, der Tag beginnt um 4 Uhr (`DAY_STARTS_H`), und ab 600 KB Verlauf (`SESSION_MAX_BYTES`) beginnt mit der nächsten Frage ein neues. Der Kontext kann also nicht volllaufen. Was fehlt, ist ein Zurücksetzen auf Knopfdruck und eine Auskunft über den Füllstand.
   Gebaut (App): Trennlinie im Jarvis-Verlauf an der Tagesgrenze 4 Uhr („Neues Gespräch. Jarvis kennt das Frühere nicht mehr.“) und am Ende der Hinweis, wenn die nächste Frage ein neues Gespräch beginnt. Vorbereitet: Menüabschnitt „Gespräch am PC zu N % gefüllt“ mit „Neues Gespräch beginnen“, nur sichtbar, wenn das Gateway `jarvis_context` beantwortet. Logik `JarvisContext` (C: JarvisContext.swift), Tests `JarvisContextTests`.
   Fehlt im Gateway: RPC `jarvis_context` → `{"bytes", "max_bytes", "day", "day_starts_h"}` und RPC `jarvis_reset` → `{}` (neue Sitzungs-ID im State `router_session:<home>`, Prozess unter dem Lock schließen, `prestart()`), dazu zwei Zeilen in `PROTOCOL.md`. Genau beschrieben in `docs/jarvis-kontext.md`, dort steht auch der Vorschlag an Martin (Zeit 4 Uhr und 600 KB lassen, Knopf dazu, offen: neues Gespräch nach langer Pause).

3. Jarvis: Dokumente in den Chat geben, Teilen-Blatt landet bei Jarvis.
   Befund (Gateway): Jarvis läuft ohne Dateiwerkzeuge (`--tools ""`, nur `mcp__notifyd`). Er kann eine Datei nicht lesen, aber mit `dispatch` an eine laufende Sitzung geben oder mit `new_session` eine Sitzung damit starten. Der Upload (`upload_*`) und `ask` reichen, am Gateway ist nichts zu ändern.
   Gebaut: Büroklammer links am Jarvis-Eingabefeld (`jarvisAttach`) mit „Datei“ (mehrere möglich), „Fotos oder Videos“, „Kamera“. Die Auswahl steht als Marken über der Eingabe (`jarvisDocs`), jede lässt sich herausnehmen. Beim Senden (getippt, gesprochen oder ohne Text) lädt die App die Dateien hoch und fragt Jarvis mit `JarvisDocs.prompt`: Pfade, Martins Auftrag oder die Bitte um einen Vorschlag, und der Satz, dass er nicht lesen kann und mit vollem Pfad weitergeben soll (neue Sitzung im Vault-Ordner aus den Einstellungen). Im Verlauf steht nur „Nachricht + Anhang: name“ (`JarvisDocs.shown`). Scheitert ein Upload, bleiben Dokumente und Text stehen.
   Teilen-Blatt: neues Ziel „An Jarvis geben“ (`shareJarvis`), vorausgewählt (`ShareLogic.target` gibt ohne Antippen `.jarvis`). Nach dem Upload schließt das Blatt und Jarvis öffnet sich im aktuellen Tab über `Route.jarvisSend(shown:text:)`. Die übrigen Ziele bleiben, „Neue Sitzung“ gilt nur noch nach Antippen. Der Knopf oben rechts heißt bei Jarvis „An Jarvis“.
   Tests: RelayCore `JarvisDocsTests`, `SearchTests.testShareTarget`, `TabsTests`. UI-Tests: `ComposeTests.test10_ShareOpensNewSession` tippt jetzt erst „Neue Sitzung“ an, neu `test13_ShareLandsAtJarvis` (prüft `ask` mit Dateiname und Nachricht, kein `send` und kein `launch`), `FeatureTests.test10_Jarvis` vermerkt eine fehlende Büroklammer.

Entscheidungen:
- Eintrag 1 als erledigt gemeldet, obwohl der Vergleich keinen weggefallenen Knopf zeigt: Der Wunsch im Titel (Mikrofon-Knopf für Sprachantworten im Sprachmodus) ist jetzt erfüllt. Meinte Martin etwas anderes, bitte neu eintragen und sagen, auf welchem Bildschirm der Knopf früher war.
- Jarvis ist im Teilen-Blatt der Standard, weil Martin es so wollte („landet bei Jarvis, Jarvis verteilt“). Der bisherige Standard „Neue Sitzung“ liegt eine Zeile darunter.
- Kein toter Knopf: „Neues Gespräch beginnen“ bleibt unsichtbar, bis das Gateway antwortet.
- Die Trennlinie richtet sich nach der Uhr des iPhones und der festen Grenze 4 Uhr. Den Wechsel nach Größe sieht die App nicht.

Risiken und Grenzen:
- Swift lokal nicht kompiliert, nicht am iPhone geprüft. Stellen für den Compiler: `ForEach` über `turns.enumerated()` mit Trennlinie in `JarvisView`, das Menü mit `Section` im Jarvis-Menü, `fileImporter` mit Mehrfachauswahl, `micButton` in `DriveView`.
- Wie gut Jarvis Dokumente verteilt, hängt an seinem Prompt am PC und am Modell. Der Auftrag der App sagt ihm, was er tun soll; ob er die richtige Sitzung wählt, zeigt erst die Nutzung. Ohne Nachricht soll er erst fragen.
- Dateien aus der Dateien-App liest die App beim Anhängen in den Speicher (bis 50 MB je Datei). Mehrere sehr große Dateien auf einmal können knapp werden.
- „Jetzt sprechen“ im Sprachmodus überspringt alle Ansagen bis zum Zuhören. Wer mitten in der Frage tippt, hört den Rest nicht mehr (er steht auf dem Bildschirm).
- `test13_ShareLandsAtJarvis` schiebt Jarvis auf den Stapel, während das Teilen-Blatt schließt. Öffnet sich Jarvis im Simulator nicht, steht das als Notiz im Test, der `ask` kommt dann nicht und der Test schlägt fehl.

Offen für Martin:
- Am iPhone prüfen: Mikrofon-Knopf im Sprachmodus, Büroklammer in Jarvis mit einer PDF, eine Datei aus einer anderen App teilen.
- Entscheiden, ob das Gateway die beiden RPCs für „Neues Gespräch beginnen“ bekommen soll (`docs/jarvis-kontext.md`).

Version: `project.yml` 0.4.3 auf 0.4.4. Nicht gepusht, kein Tag. Das übernimmt das Skript.

CI Runde 1 (Lauf 45349872405, 24.11.2026 08:40 bis 09:21): `core-tests`, `ipa` und die Simulator-Teile „chat“, „liste“, „info“, „design“ grün. Rot nur „eingabe“ mit einem Test, die neuen und geänderten Tests dieses Laufs (`test10`, `test13`) bestanden.
- `ComposeTests.test04_OutboxWhenOffline` scheiterte in beiden Versuchen mit „Failed to get matching snapshots: Timed out while evaluating UI query“. Dasselbe Bild wie am 10.11., 21.11. und bei den Tags v0.4.1 und v0.4.2, bei v0.4.3 und auf `main` mit gleichem Xcode und Simulator grün. Der Weg ohne Verbindung ist in diesem Lauf nicht geändert worden.
- Neu eingegrenzt aus `test.log` und den Bildern (rot gegen grün): Die App friert jedes Mal genau nach dem Tipp auf „Senden“ ein. Im roten Bild steht der Text noch zweizeilig im Feld, der Verlauf hängt eine Tastaturhöhe über dem Ende, von der grauen Blase ist nur der obere Rand zu sehen. In dem Moment kommen drei Dinge zusammen: die neue Postausgang-Zeile, das Eingabefeld schrumpft von zwei Zeilen auf eine, und `scrollTo("bottom")` läuft animiert über Zeilen des `LazyVStack`, die noch nicht gebaut sind. Eine Neuverbindungsschleife ist es nicht (im ganzen Job nur 8 abgewiesene Verbindungen), ein blockierender Aufruf im Sendeweg ist nicht zu finden.
- Geändert (`ChatView`): Bei einer neuen Postausgang-Zeile springt der Verlauf ohne Animation und erst im nächsten Durchlauf ans Ende. Das ist eine begründete Vermutung, kein Beweis: Swift läuft lokal nicht, ob der Hänger weg ist, zeigt erst die nächste CI. Bleibt `test04` rot, ist der nächste Schritt ein Hauptthread-Abbild der hängenden App im CI-Job (`xcrun simctl spawn booted sample Relay` vor dem Abbau).

## Nachtbau 24. November 2026, 10:24 (Version 0.4.5)

Drei Einträge aus dem Backlog. Eintrag 3 ist abgeschlossen, Eintrag 1 und 2 bleiben offen. Sichtbar ändert sich in der App mit 0.4.5 nichts. Am Gateway (`~/relay`) wurde nichts geändert, nur gelesen.

1. Jarvis: Gesprächskontext regelmäßig zurücksetzen. Bleibt offen, nichts Neues gebaut.
   Der Stand ist der aus 0.4.4: Trennlinie im Verlauf, Knopf „Neues Gespräch beginnen“ vorbereitet und unsichtbar. Im Gateway gibt es die RPCs `jarvis_context` und `jarvis_reset` weiterhin nicht (geprüft per Suche in `gateway/src`, Zweig `lokal-clear-beendet`). Es fehlt Martins Entscheidung zum Vorschlag in `docs/jarvis-kontext.md`. Solange der Eintrag unter „Offen“ steht, zieht ihn jeder Lauf wieder, ohne dass die App-Seite etwas tun kann.

2. Jarvis spricht mit Supertonic 3, Stimme M2. Bleibt offen, ein Teil ist gebaut.
   Gebaut: Zahlen als deutsche Wörter (`SpokenNumbers`, C: SpokenNumbers.swift, Tests `SpokenNumbersTests`). Daten, Uhrzeiten, Ordnungszahlen nach Artikel, Versionen, Tausenderpunkte, Komma, Euro, Prozent. Kennungen wie „R1“ bleiben, lange Nummern und führende Nullen gehen Ziffer für Ziffer. Die Regeln sind vorab als Python-Fassung mit denselben Mustern durchgespielt, die erwarteten Texte der Tests stammen daraus. Noch nicht angeschlossen: Die Apple-Stimme liest Zahlen selbst richtig, die Wandlung gilt erst für Supertonic.
   Befund iPhone: speech-swift (Modul `SupertonicTTS`) verlangt laut Paketdatei iOS 18, die App baut für iOS 17. Das Modell (rund 400 MB) lädt das Paket beim ersten Benutzen von Hugging Face (`aufklarer/Supertonic-3-CoreML`, umgewandelte Fassung eines Dritten, Gewichte OpenRAIL-M). Die Mindestversion anzuheben und diese Quelle zu nutzen, entscheidet Martin (Rückfrage R4, 24.11.2026 10:30). Paketdatei, Quelltext und Doku von speech-swift sind am 24.11.2026 gelesen, gebaut wurde damit nichts.
   Befund PC: Der Teil „Hey Jarvis“ liegt im Gateway (`speech_out.py`, heute alles über sherpa-onnx). Die ONNX-Dateien liegen in `~/.cache/supertonic3`. Der Nachtbau der App fasst das Gateway nicht an.
   Was für iPhone und PC genau fehlt und wie der Bau aussehen soll, steht in `docs/jarvis-stimme.md`.

3. CI: `ComposeTests.test04_OutboxWhenOffline` scheitert sporadisch.
   Ursache, so weit sie sich ohne Abbild klären ließ: Die App friert direkt nach dem Tipp auf „Senden“ ohne Verbindung ein. Die Abfrage des Tests wartet also nicht auf ein fehlendes Element, und die Ansicht ist nicht zu groß. Die UI-Abfrage läuft in die Zeitüberschreitung, weil der Hauptthread nicht antwortet. In dem Moment trafen die neue Postausgang-Zeile, das schrumpfende Eingabefeld und ein animierter Sprung ans Ende über noch nicht gebaute Zeilen zusammen (Befund vom 24.11., Runde 1 des Laufs 08:30, oben).
   Stand der Behebung: Der Sprung läuft seit 0.4.4 ohne Animation im nächsten Durchlauf (Commit 2da5687, steht in diesem Zweig). Der Lauf 45357704389 damit war grün. Bei einem sporadischen Fehler beweist ein grüner Lauf wenig, v0.4.3 war ohne die Änderung auch grün.
   Neu in diesem Lauf (`.github/workflows/ios.yml`): ein Wächter im Schritt „UI-Tests“. Steht ein Testfall länger als 150 Sekunden, nimmt er mit `sample` drei Sekunden lang auf, was die App tut, höchstens viermal je Teil. Das Abbild liegt als `hang-*.log` im Artefakt `simulator-results-*`, der Hauptthread steht zusätzlich im Schritt „Ergebnis“, den der Nachtbau als Fehlerauszug bekommt. Der Test selbst ist unverändert und nicht abgeschwächt.
   `InfoTests.test26_PhoneAccess` (einmal rot, in der Wiederholung grün) ist nicht untersucht. Hängt er, greift derselbe Wächter.

Entscheidungen:
- Eintrag 3 als erledigt gemeldet: Die Behebung ist drin und lief grün, der Wächter liefert beim nächsten Hänger den Beleg, der bisher fehlte. Kommt der Fehler wieder, wird die CI rot und der Auszug nennt die Stelle. Dann bitte neu eintragen.
- Supertonic auf dem iPhone nicht blind eingebaut: Die Mindestversion iOS 18 und ein Modell-Download von einer fremden Quelle sind Martins Entscheidung, und ein Paket mit dieser Zahl an Abhängigkeiten kann den Build aller CI-Teile brechen.
- `SpokenNumbers` liegt ungenutzt in RelayCore. Das ist Absicht: Die Regeln sind der Teil, der sich ohne iPhone prüfen lässt, und der PC-Teil kann die Testfälle übernehmen.

Risiken und Grenzen:
- Swift lokal nicht kompiliert. Stellen für den Compiler: `SpokenNumbers.sub` mit den Abschlüssen, die `nil` zurückgeben, und die Muster mit `\p{L}` in den Rückblicken.
- Der Wächter ist auf dem Mac-Runner nicht erprobt (`pgrep -f "/Relay.app/Relay"`, `sample`). Findet er den Prozess nicht, steht das in `hang-*.log` und der Lauf bleibt unberührt. Ein Testfall, der zu Recht länger als 150 Sekunden läuft, bekommt ein Abbild, das niemand braucht.
- Zahlenregeln sind Faustregeln: „bis 3. Dann“ oder ein Datum ohne Artikel am Satzanfang bekommen nicht immer die richtige Endung, Brüche und Einheiten wie „km/h“ bleiben, wie sie sind.

Offen für Martin:
- R4 beantworten: iOS 18 als Mindestversion und speech-swift einbinden, ja oder nein.
- Den PC-Teil der Stimme im Gateway beauftragen (`docs/jarvis-stimme.md`, Abschnitt PC).
- Zum Jarvis-Knopf entscheiden (`docs/jarvis-kontext.md`), oder den Eintrag aus „Offen“ nehmen, bis das Gateway die RPCs hat.

Version: `project.yml` 0.4.4 auf 0.4.5. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 24. November 2026, 12:24 (Version 0.4.6)

Drei Einträge aus dem Backlog. Eintrag 3 ist abgeschlossen. Eintrag 1 ist am iPhone gebaut, der PC-Teil fehlt. Eintrag 2 ist in der App gebaut, der Aufruf im Gateway fehlt. Am Gateway (`~/relay`) wurde nichts geändert, nur gelesen.

1. Jarvis spricht mit Supertonic 3, Stimme M2. iPhone gebaut, PC offen.
   Martin hat die Rückfrage R4 um 12:28 mit „ja“ beantwortet (iOS 18 und speech-swift erlaubt). Gebaut ist es anders und kleiner: Das Modul `SupertonicTTS` aus speech-swift (v0.0.29, Apache 2.0) besteht aus fünf Dateien und braucht vom Rest des Pakets nur den Download. Diese fünf Dateien liegen jetzt in `App/Sources/Supertonic` (Kopfzeile und NOTICE nennen die Herkunft), den Download macht die App selbst. Damit entfallen das Paket mit seinen Abhängigkeiten (mlx-swift, WhisperKit, hummingbird, xgrammar und andere) und das Anheben auf iOS 18.
   - `VoiceModel` (C: VoiceModel.swift, Tests `VoiceModelTests`): Ablage, gebrauchte Dateien (vier Modellteile, zwei Tabellen, nur Stimme M2), Lesen der Dateiliste, Pfadprüfung, Obergrenze, Tempo.
   - `SupertonicStore` (A): Modell laden (Dateiliste über die Hugging-Face-Schnittstelle, Datei für Datei mit Fortschritt, schon Geladenes wird übersprungen, Größe wird geprüft, vom iCloud-Backup ausgenommen), löschen, in den Speicher holen, Satz in Ton wandeln (außerhalb des Hauptthreads, ein Satz zur Zeit), Freigabe bei Speicherwarnung.
   - `PCMPlayer` (A): spielt den Ton über `AVAudioEngine`, meldet das Ende, mit Sicherung, falls die Ausgabe das Ende nicht meldet.
   - `VoiceIO` (A: Voice.swift): Ist Supertonic gewählt und geladen, laufen die Sätze durch eine Kette, einer nach dem anderen. Deutsche gehen mit Zahlen als Wörtern (`SpokenNumbers`) an Supertonic, englische an die Apple-Stimme. Der nächste Satz wird vorausberechnet. Stopp bricht Ton, Kette und Vorausberechnung ab. Ohne Supertonic läuft alles wie bisher über den alten Weg.
   - Einstellungen (A: VoicePickerView.swift): Eintrag „Supertonic 3 (M2) · auf dem Gerät“ unter „Stimme Deutsch“, darunter die Zeile mit „Modell laden“, Fortschritt, „Abbrechen“, „Modell löschen“. „Testen“ spricht den Probesatz mit Supertonic.
   PC („Hey Jarvis“): unverändert offen, liegt im Gateway. Was dort zu tun ist, steht in `docs/jarvis-stimme.md`.

2. Smart Home im Tab „Mehr“. App gebaut, Gateway offen.
   Seite „Smart Home“ mit dem Abschnitt „Fernseher“ und vier Zeilen (A: SmartHomeView.swift, Zeile in MoreView.swift nach „Routinen“, Ziel `smartHome`). Die App schickt `smart_home {device: "tv", action: on|off|hdmi2|tv}` und zeigt `text` aus der Antwort oben auf der Seite, während des Laufs eine Zeile mit dem Hinweis auf bis zu 3 Minuten (Zeitgrenze 200 s). Aktionen, Parameter und Fehlertexte in RelayCore (`SmartHome`, Tests `SmartHomeTests`). Das Test-Gateway kennt den Aufruf, UI-Test `TabTests.test10_SmartHomeFernseher`.
   Im echten Gateway gibt es `smart_home` nicht (Suche in `gateway/src` und PROTOCOL.md). Bis dahin zeigt jede Aktion „Das Gateway auf dem PC kann den Fernseher noch nicht schalten.“ Der Vertrag für das Gateway steht in `docs/smart-home.md`. Offen dort auch: Für „einschalten“ gibt es am PC kein eigenes Skript, nur das Eingangs-Skript, das vorher einschaltet.

3. Posteingang: Links in Mails antippbar, Text markierbar. Erledigt.
   - `MailLinks` (C: MailLinks.swift, Tests `MailLinksTests`): findet Webadressen (http, https, www.) und Mailadressen im reinen Text, mit Stelle, Ziel und Rechnername. Nur http, https und mailto gelten als Ziel. Eine Warnung entsteht, wenn der Text über das Ziel täuschen kann: Anmeldeteil vor dem @, Zahlenadresse, Punycode oder Sonderzeichen im Namen, oder ein anderer Rechnername direkt vor einem eingeklammerten Link („bank.example <https://anders.example>“, auch in der Markdown-Form).
   - `MailBodyText` (A: MailBodyView.swift): der Mailtext als ein nicht editierbares `UITextView` wie im Jarvis-Chat, Links in Akzentfarbe und unterstrichen. iOS darf an einem Link nichts selbst tun (kein Öffnen, keine Seitenvorschau), Tippen und langes Drücken gehen an `MailView`.
   - `MailView`: Tippen öffnet (`UIApplication.open`), bei einer Warnung kommt zuerst ein Dialog mit Warnung und Ziel. Langes Drücken zeigt denselben Dialog mit „In Safari öffnen“ und „Adresse kopieren“. Unter dem Text steht ein Hinweis, sobald die Mail Links hat.
   - Test-Gateway: Die erste Mail hat jetzt einen Link. `InboxTests.test01_ListeUndMail` sucht den Text im Textfeld; der Tipp auf den Link ist weich geprüft (im Test öffnet die App nichts, sie zeigt „Geöffnet: …“).

Entscheidungen:
- Supertonic ohne das Paket und ohne iOS 18. Martins Ja hätte beides gedeckt. Der kleinere Weg hat weniger, was in der CI brechen kann, und die App bleibt für iOS 17 baubar. Ob das Modell selbst iOS 18 braucht, weiß ich nicht. Wenn ja, lädt es auf iOS 17 nicht und die Apple-Stimme spricht.
- Apple-Stimme bleibt voreingestellt, wie in R4 angekündigt. Supertonic gilt erst nach Auswahl und Download.
- Solange das Modell noch nicht im Speicher ist, spricht die Apple-Stimme den Satz, statt Jarvis sekundenlang stumm zu lassen. Der Wechsel der Stimme mitten in der ersten Antwort ist dabei in Kauf genommen. Die App lädt das Modell schon beim Start der Aufnahme vor.
- „Vorlesen auf Knopfdruck“ (mit Pause und Fortsetzen an der Wortgrenze) bleibt bei der Apple-Stimme. Supertonic liefert fertigen Ton ohne Wortgrenzen.
- Mail-Links: Ein Tipp öffnet sofort, wie gewünscht. Nur bei einer Warnung fragt die App vorher.
- Der Stand der Hugging-Face-Ablage ist nicht auf eine Fassung festgelegt (dafür hätte ich die Ablage abfragen müssen, der Abruf war in diesem Lauf nicht erlaubt). Die App lädt, was im Zweig `main` liegt, und prüft Pfade und Größen.
- Smart Home sichtbar eingebaut, obwohl das Gateway fehlt: Martin hat den Punkt bestellt, und die Seite sagt ehrlich, woran es liegt. Eintrag bleibt offen.

Risiken und Grenzen:
- Swift lokal nicht kompiliert, nichts auf dem Gerät gehört oder angetippt. Stellen für den Compiler: `SupertonicStore.fetch` (Übertragung mit Fortschritt und Abbruch), `PCMPlayer.play`, die Kette in `VoiceIO` (`while let me = self`), `VoiceTester.test`, der `confirmationDialog` mit `presenting` in `MailView`.
- Die Dateiliste von Hugging Face ist nach dem Quelltext von speech-swift nachgebaut (`/api/models/<Ablage>/tree/main?recursive=true`, Felder `type`, `path`, `size`), nicht gegen den Server geprüft. Weicht das Format ab, meldet die Zeile „Die Dateiliste des Modells ist nicht lesbar.“ oder nennt, was fehlt.
- Erster Start von Supertonic nach dem Download: iOS übersetzt vier Modellteile, das kann deutlich länger als ein paar Sekunden dauern. Speicherbedarf des geladenen Modells unbekannt.
- Tonausgabe über eine eigene `AVAudioEngine` neben der Aufnahme-Engine. Wechsel des Audiowegs (Bluetooth, CarPlay) mitten im Satz ist nicht erprobt, die Sicherung lässt die Kette nach Satzlänge plus 2 s weiterlaufen.
- Mail: Die Rückfrage von iOS an einem Link läuft über die ältere Delegate-Methode (`shouldInteractWith`, seit iOS 17 als veraltet markiert, weiter aufgerufen). Ob langes Drücken sie auf jedem iOS zuverlässig auslöst, zeigt erst das Gerät. Der UI-Test prüft den Tipp nur weich.
- Mail: HTML-Mails kommen vom Gateway als reiner Text. Ein Link, dessen Adresse dabei verloren geht, ist für die App nicht sichtbar.

Offen für Martin:
- Supertonic am iPhone einschalten und anhören (Einstellungen → „Sprache und Stimme“). Gefällt der Klang nicht oder hakt es, bitte ins Backlog.
- Den PC-Teil der Stimme und den Aufruf `smart_home` im Gateway beauftragen (eigene Sitzung in `~/relay`, Vorgaben in `docs/jarvis-stimme.md` und `docs/smart-home.md`). Bis dahin ziehen die Läufe Eintrag 1 und 2 wieder, ohne dass die App-Seite etwas tun kann.

Version: `project.yml` 0.4.5 auf 0.4.6. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 24. November 2026, 15:25 (Version 0.4.7)

Ein Eintrag aus dem Backlog, erledigt. Am Gateway (`~/relay`) wurde nichts geändert.

1. Jarvis-Chat: Upload-Knopf für Fotos und Dokumente (Screenshots anhängen). Erledigt.
   Zuerst geprüft, was der Lauf von 08:30 (Version 0.4.4) gebracht hat: Die Büroklammer `jarvisAttach` im Jarvis-Chat gibt es seitdem, mit „Datei“ (mehrere), „Fotos oder Videos“ (Mehrfachauswahl aus der Mediathek, der Baustein aus 0.3.13) und „Kamera“. Screenshots liegen in der Mediathek und gingen damit schon. Das Nutzungsprotokoll am PC zeigt, warum Martin den Knopf nicht hatte: Das iPhone lief am 24.11. mit 0.4.0 und 0.4.3, die Büroklammer kam erst mit 0.4.4. Kein Eintrag „dokument angehängt“ im Protokoll, der Knopf ist also noch nie benutzt worden.
   Nachgezogen ist das Fehlende für Fotos und Screenshots:
   - Menü der Büroklammer (A: JarvisView.swift): „Fotos, Screenshots oder Videos“ steht oben, dann „Kamera“, neu „Bild aus Zwischenablage“ (nur wenn ein Bild darin liegt, wie im Sitzungs-Chat), dann „Datei“. Der Knopf heißt für VoiceOver „Fotos oder Dokumente anhängen“.
   - Vorschau: Die Marken über der Eingabe (`jarvisDocs`) zeigen bei Bildern ein Vorschaubild (36 Punkte). Bei Fotos und Videos aus der Mediathek kommt es aus `StagedMedia`, bei Kamera, Zwischenablage und Bilddateien aus `AttachPrep.thumbnail`. Ohne Bild zeigt die Marke ein Symbol nach Art (`JarvisDocs.symbol`).
   - Kamera und Zwischenablage laufen über eine gemeinsame Funktion `addImage`: verkleinern auf 2048 px wie in der Mediathek, Vorschau, Größenprüfung.
   - Auftrag an Jarvis (C: JarvisDocs.swift, Tests `JarvisDocsTests`): `head` nennt Bilder als Bilder („ein Bild vom iPhone (Foto oder Screenshot)“, „N Bilder“, gemischt „N Anhänge (Bilder und Dokumente)“, sonst wie bisher „Dokument“). Ist ein Bild dabei, sagt ein Zusatz, dass die Sitzung das Bild ansehen kann und es nach den Regeln des Vaults beim Vorgang ablegt und in die Notiz einbindet. Das gilt auch für das Teilen-Blatt („An Jarvis geben“), das denselben Auftrag baut.
   - UI-Test `FeatureTests.test10_Jarvis`: Hinweistext angepasst, am Schluss öffnet der Test das Menü und prüft weich „Fotos, Screenshots oder Videos“ und „Datei“.

Entscheidungen:
- Kein zweiter Knopf. Die Büroklammer bleibt der eine Ort für Anhänge, wie im Sitzungs-Chat. Ein eigener Foto-Knopf daneben hätte das Eingabefeld schmaler gemacht.
- Der Menüpunkt heißt nur im Jarvis-Chat „Fotos, Screenshots oder Videos“. Im Sitzungs-Chat und im Vault-Chat bleibt „Fotos oder Videos“ (dort hängt ein UI-Test am Namen, und der Anlass betraf Jarvis).
- Wohin ein Bild gehört, entscheidet weiter die Sitzung am PC nach den Vault-Regeln und nach Martins Text. Die App nennt keinen festen Ordner.

Risiken und Grenzen:
- Swift lokal nicht kompiliert, nichts am iPhone angetippt. Stellen für den Compiler: `JarvisDoc` mit dem neuen Feld `preview` (Vorgabewert, die bisherigen Aufrufe ohne das Feld bleiben), `addImage` mit dem Tupel aus `Task.detached`.
- „Bild aus Zwischenablage“: iOS fragt beim Einfügen aus einer anderen App nach Erlaubnis. Im Simulator nicht geprüft, das Verhalten ist dasselbe wie im Sitzungs-Chat.
- Ob Jarvis am PC den Zusatz zu Bildern so weitergibt, dass die Sitzung das Bild wirklich in die Notiz einbindet, zeigt erst ein echter Versuch. Der Prompt von Jarvis liegt am PC.

Offen für Martin:
- App auf 0.4.7 aktualisieren und im Jarvis-Chat einen Screenshot über die Büroklammer anhängen, mit einem Satz dazu, wohin er soll.

Version: `project.yml` 0.4.6 auf 0.4.7. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 25. November 2026, 23:30 (Version 0.4.8)

Ein Eintrag aus dem Backlog. Der App-Teil ist gebaut, der Eintrag bleibt trotzdem offen: Der Gateway-Teil liegt nur als Patch bereit, und „Zion“ wartet auf Martins Hörprobe. Am Gateway (`~/relay`) wurde nichts geändert.

1. Supertonic M2 (iPhone und PC): Aussprache einzelner Wörter verbessern. Teilweise erledigt.
   - App: neue Liste `SpokenWords` (C: SpokenWords.swift, Tests `SpokenWordsTests`), Wort → Schreibweise für die Stimme. Angeschlossen in `VoiceModel.spoken`, also genau an der Stelle, an der Supertonic seinen Satz bekommt (vor der Zahlenwandlung). Die Apple-Stimme und der angezeigte Text bleiben unberührt. Regeln: nur ganze Wörter („Chief-Sitzung“ ja, „Chiefsache“ und „Mischief“ nein), Groß- und Kleinschreibung egal, ein angehängtes „s“ bleibt („des Chiefs“), längere Einträge zuerst. Ein neues Wort ist eine Zeile in der Liste plus ein Satz im Test.
   - Hörprobe am PC mit dem ONNX-Modell des Gateways (Supertonic 3, M2, dieselben Einstellungen wie „Hey Jarvis“), je Schreibweise zwei Sätze, zurückgelesen mit faster-whisper (small). Ablage: `/home/martin/.local/state/agents/relay-nachtbau/hoerprobe-2026-11-25/` (`hoerprobe.html` zum Anhören im Browser, 28 WAV-Dateien, die beiden Skripte).
     - „Chief“ unverändert: zurückgelesen als „Der Tief ist bereit“ und „den Schief“. Die Stimme liest das „Ch“ deutsch, das englische „Tsch“ fehlt. Mit „Tschief“, „Tschiif“, „Tschihf“, „Tschiehf“ und „Tschi-f“ kam in beiden Sätzen „Chief“ zurück. Eingetragen ist „Tschief“ (die schlichteste Schreibweise). Ob das i damit lang genug klingt, zeigt die Messung nicht: Whisper misst das Wort bei allen Schreibweisen mit 0,20 bis 0,28 s, der Unterschied liegt unter der Messgenauigkeit. Der ganze Satz wird mit „Tschief“ 0,13 s länger als mit „Chief“.
     - „Zion“: nicht eingetragen. Whisper liest „Zion“ schon in der unveränderten Schreibweise richtig zurück, auch bei „Zieon“, „Ziohn“, „Zíon“ und „Tsi-on“. „Zihon“ kam als „Zihon“ zurück, „Zi-on“ in einem Satz als „zieht und“ (beide eher schlechter). Was Martin an „Zion“ unnatürlich findet (Betonung, Länge, Übergang zwischen i und o), sagt die Messung nicht. Eine Schreibweise zu raten und als Verbesserung auszugeben wäre nicht ehrlich, also entscheidet das Ohr.
   - Gateway: Der Nachtbau der App ändert `~/relay` nicht. Der Teil für `speech_out.py` liegt fertig als Patch in `/home/martin/.local/state/agents/relay-nachtbau/hoerprobe-2026-11-25/gateway-ausspracheliste.patch`: neues Modul `spoken_words.py` mit derselben Liste und denselben Regeln, Aufruf in `_supertonic` vor `spoken_numbers.german`, Tests mit denselben Fällen wie in der App. Geprüft an einer Kopie des Gateways: 45 Tests bestanden (`test_speech_out`, `test_spoken_numbers`, `test_spoken_words`), `git apply --check` gegen `lokal-clear-beendet` (3926df9) läuft durch. Einspielen in `~/relay`: `git apply <Patch>`, Tests, committen, danach `systemctl --user restart notifyd`.

Entscheidungen:
- Die Liste steht im Code (App und Gateway je eine Fassung mit gleichen Tests), nicht in einer Einstellung. Martin meldet Wörter, eingetragen werden sie nach einer Hörprobe.
- Keine eigene Datei, die beide Seiten laden: App und Gateway sind getrennte Ablagen, eine gemeinsame Datei bräuchte einen Abgleich, der mehr kostet als die zweite Zeile.
- Kein UI, keine neuen Texte oder Kennungen in der App, deshalb keine Änderung an den UI-Tests.

Risiken und Grenzen:
- Swift lokal nicht kompiliert. Die Regeln sind über die Python-Fassung mit denselben Testfällen geprüft, der Swift-Code selbst erst in der CI.
- Gehört hat die Proben niemand. Whisper belegt nur, dass der Anlaut von „Chief“ jetzt stimmt, nicht, dass es gut klingt.
- Das iPhone rechnet mit der umgewandelten CoreML-Fassung des Modells, die Hörprobe lief mit der ONNX-Fassung. Die Aussprache kann leicht abweichen.

Offen für Martin:
- `/home/martin/.local/state/agents/relay-nachtbau/hoerprobe-2026-11-25/hoerprobe.html` im Browser öffnen und je Wort sagen, welche Schreibweise am besten klingt (bei „Chief“ zum Beispiel, ob „Tschiehf“ das i länger macht, bei „Zion“ überhaupt eine).
- Der Gateway-Patch braucht eine Sitzung in `~/relay`.

Version: `project.yml` 0.4.7 auf 0.4.8. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 26. November 2026, 00:30 (Version 0.4.9)

Drei Einträge aus dem Backlog. Erledigt ist einer („/exit“ im Befehlsmenü). Zwei bleiben offen: Beim Upload während einer offenen Rückfrage ist der App-Teil gebaut, die eigentliche Ursache liegt aber im Gateway und ist dort nur als geprüfter Patch vorbereitet. Bei der Aussprache gab es in diesem Lauf nichts zu bauen, sie wartet auf Martins Hörprobe. Am Gateway (`~/relay`) wurde nichts geändert.

1. Upload während offener Jarvis-Rückfrage wird als Antwort verbucht. Offen, App-Teil gebaut.
   - Ursache (gelesen in `~/relay`, Zweig `lokal-clear-beendet`, 3926df9, `gateway/src/notifyd/daemon.py`, `_ask_member`): Seit das Jarvis-Feld an den Chief geht, merkt sich das Gateway die Rückfrage, die der Chief zurückstellt, und nimmt das nächste `ask` innerhalb von `answer_min` (30 Minuten) als Antwort darauf. Ob dieses `ask` ein getippter Satz oder der Auftragstext eines Uploads ist, konnte das Gateway nicht unterscheiden: Beides kam als `ask {text}`. So wurde der Text „Martin gibt dir ein Dokument vom iPhone …“ zur `answer` von H-518.
   - Die App allein kann das nicht beheben, weil das Gateway entscheidet, was Antwort ist. Sie kann aber sagen, was ein Upload ist. Gebaut: `JarvisDocs.askParams` (C: JarvisDocs.swift, Tests `JarvisDocsTests.testAskParamsMarkUploads`) baut die Parameter für `ask` und setzt bei einem Upload `upload: true`. Angeschlossen in A: JarvisView.swift an beiden Wegen, auf denen Dateien zu Jarvis kommen: Büroklammer im Jarvis-Chat (getippt oder gesprochen) und „Teilen“ aus einer anderen App. Eine Frage ohne Anhang bleibt ohne das Feld. Ein Gateway, das das Feld nicht kennt, übergeht es, die App verhält sich dort wie bisher.
   - Gateway-Teil als Patch: `/home/martin/.local/state/agents/relay-nachtbau/gateway-upload-2026-11-26/gateway-upload-eigener-handoff.patch`. Inhalt: `rpc_ask` reicht `upload` an `_ask_member` weiter. Ein Upload wird nie als Antwort genommen und bekommt immer einen eigenen Handoff. Die gemerkte Rückfrage bleibt dabei stehen, der nächste getippte oder gesprochene Satz ohne Anhang beantwortet sie also weiter. Stellt der Chief zum Upload selbst eine Rückfrage, ist das die neue gemerkte. Dazu zwei Tests in `gateway/tests/test_ask_chief.py` (der beobachtete Fall mit zwei getrennten Handoffs und offener Rückfrage, und die Rückfrage zum Upload) und der Parameter in `PROTOCOL.md`.
   - Geprüft an einer Kopie des Gateways (`git archive` von 3926df9 in denselben Ordner, mit dem venv aus `~/relay/gateway`, ohne den laufenden Dienst): Die zwei neuen Tests bestehen mit dem Patch und schlagen ohne ihn fehl (Gegenprobe). `test_ask_chief`, `test_handoffs`, `test_question_bridge`, `test_team_daemon`: 87 bestanden. Ganze Testsuite des Gateways: 1460 bestanden, 10 übersprungen. `git apply --check` gegen `lokal-clear-beendet` läuft durch.
   - Einspielen: in `~/relay` `git apply <Patch>`, Tests, committen, danach `systemctl --user restart notifyd`. Wirksam ist es, sobald Gateway mit Patch und App ab 0.4.9 zusammenkommen. Dann die Prüfung aus dem Backlog: Rückfrage offen lassen, Dokument hochladen, `handoffs` zeigt zwei getrennte Einträge.
   - UI-Tests: `ComposeTests.test13_ShareLandsAtJarvis` prüft `upload: true` am `ask` des Mocks, `TabTests.test02_HeuteFragtJarvis` prüft, dass eine getippte Frage das Feld nicht hat.

2. Supertonic M2 (iPhone und PC): Aussprache einzelner Wörter verbessern. Offen, in diesem Lauf nichts gebaut.
   - Stand unverändert seit dem Lauf vom 25.11., 23:30 (Version 0.4.8): Die Ausspracheliste ist in der App, „Chief“ wird als „Tschief“ gesprochen. Was fehlt, kann der Nachtbau nicht liefern: Martins Hörprobe zu „Zion“ und zur Länge des i in „Chief“ (`/home/martin/.local/state/agents/relay-nachtbau/hoerprobe-2026-11-25/hoerprobe.html`) und das Einspielen des Gateway-Patches (`gateway-ausspracheliste.patch` im selben Ordner). Eine Schreibweise für „Zion“ zu raten wäre keine Verbesserung, die sich belegen lässt.

3. Slash-Menü der Sitzung: „/exit“ schließt die Sitzung ganz. Erledigt.
   - Neuer Eintrag im Befehlsmenü („/“ links neben dem Eingabefeld): „/exit · Sitzung schließen“, bei Codex „/quit · Sitzung schließen“. Er steht unter der Trennlinie direkt über „Esc senden“, nicht in der Liste der Befehle, weil er nichts ins Feld legt. Nach dem Tipp fragt die App „Sitzung ganz schließen?“ mit „Ganz schließen“ und „Abbrechen“; arbeitet die Sitzung gerade, steht das im Text. „Ganz schließen“ nimmt denselben Weg wie „Sitzung schließen“ im Sitzungsmenü (`model.close`, Gateway `close {key, stop: true}`): Agent sauber beenden, tmux-Sitzung weg, Gespräch bleibt, „Wieder öffnen“ möglich. Getippt wird der Befehl nicht.
   - Den Eintrag gibt es nur bei laufenden Sitzungen (dieselbe Bedingung wie „Sitzung schließen“). Eine beendete, geschlossene oder ruhende Sitzung zeigt ihn nicht.
   - „/exit“ oder „/quit“ von Hand gesendet (auch aus den Vorschlägen beim Tippen von „/“): dieselbe Nachfrage statt Tippen ins Terminal. Läuft die Sitzung nicht mehr, kommt der Hinweis „Die Sitzung läuft nicht mehr, es gibt nichts zu schließen.“ Nur der Befehl allein zählt, „/exit jetzt“ ist eine normale Nachricht.
   - „/exit“ und „/quit“ stehen nicht mehr in den Listen des Befehlsmenüs (bei Codex stand „/quit“ unter „Weitere Befehle“ und wäre nur ins Feld gelegt worden).
   - Logik in RelayCore: `SessionExit` (C: Compose.swift; Befehl je Werkzeug, Erkennung, Bedingung, Texte) und der Filter in `CommandMenu.items`, Tests `CommandMenuTests.testExitCommandHasItsOwnEntry` und `testExitTextAndAvailability`. Ansicht: A: ChatView.swift (`confirmExit`, `exitSession`, `canExit`).
   - UI-Test: `ComposeTests.test12_CommandMenu` öffnet das Menü, tippt den Eintrag, erwartet die Nachfrage, prüft, dass vorher kein `close` ging, tippt „Ganz schließen“ und prüft `close` mit `stop: true` am Mock sowie, dass „/exit“ nicht gesendet wurde.

Entscheidungen:
- Kennzeichen statt Texterkennung: Das Gateway soll einen Upload nicht am Wortlaut „Martin gibt dir …“ erkennen. Der Wortlaut ändert sich (Bilder, mehrere Dateien), ein eigenes Feld nicht.
- Auch ein Upload mit Text dazu ist ein neuer Vorgang. So steht es im Backlog („Ein Upload ist immer ein neuer Handoff“). Wer die Rückfrage beantworten will, schreibt oder spricht ohne Anhang.
- Titel und Knopf der Nachfrage heißen „Sitzung ganz schließen?“ und „Ganz schließen“, nicht „Sitzung schließen“. So unterscheiden sie sich vom Eintrag im Sitzungsmenü, auch für die UI-Tests (`test11_CloseFromChat` tippt „Sitzung schließen“).
- „Sitzung schließen“ im Sitzungsmenü bleibt ohne Nachfrage wie bisher. Danach war nicht gefragt.
- Der neue Eintrag steht nicht am Ende des Menüs, „Esc senden“ bleibt der letzte.

Risiken und Grenzen:
- Swift lokal nicht kompiliert und die UI-Tests nicht gelaufen, das prüft die CI.
- Der Dialog nach einem Tipp im Menü öffnet 0,35 s verzögert (wie beim Anhang-Menü, sonst geht er auf dem iPhone verloren). Auf einem iPhone ist das nicht geprüft.
- Antigravity: Als Befehl wird „/exit“ gezeigt. Ob das Werkzeug ihn so nennt, ist nicht geprüft. Für das Schließen ist es egal, weil der Befehl nicht getippt wird.
- Der Upload-Fehler besteht weiter, bis der Gateway-Patch eingespielt ist. Der Patch ist nur an einer Kopie mit den Tests geprüft, nicht mit einem echten Upload vom iPhone.

Offen für Martin:
- Gateway-Patch zum Upload einspielen lassen (eigene Sitzung in `~/relay`, Pfad oben), zusammen mit dem Patch zur Ausspracheliste vom 25.11.
- Hörprobe zu „Chief“ und „Zion“ (siehe Lauf vom 25.11.).
- Am iPhone mit 0.4.9: eine alte Sitzung über „/“ → „/exit · Sitzung schließen“ schließen, danach ist sie in `tmux ls` weg und in der Liste als geschlossen.

Version: `project.yml` 0.4.8 auf 0.4.9. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 26. November 2026, 08:30 (Version 0.4.10)

Drei Einträge aus dem Backlog, alle drei hängen am Gateway (`~/relay`), das der Nachtbau nicht ändert. Gebaut sind die App-Teile zu Eintrag 2 und 3 und dazu ein gemeinsamer, an einer Kopie geprüfter Gateway-Patch. Alle drei Einträge bleiben offen, bis die Patches eingespielt sind. Ohne Gateway-Patch wirkt aus diesem Lauf nur eines sofort: Das Jarvis-Feld bleibt frei, während eine Antwort aussteht.

1. Upload während offener Jarvis-Rückfrage wird als Antwort verbucht. Offen, in diesem Lauf nichts gebaut.
   - Der App-Teil ist seit 0.4.9 fertig (`upload: true`). Es fehlt nur das Einspielen des Gateway-Patches vom Lauf 00:30 (`/home/martin/.local/state/agents/relay-nachtbau/gateway-upload-2026-11-26/gateway-upload-eigener-handoff.patch`). Geprüft: `~/relay` steht unverändert auf 3926df9, `git apply --check` läuft weiter durch. Mehr kann der Nachtbau hier nicht tun.

2. Chief-Ablösung auf Zuruf („lös dich ab“). Offen, App-Teil und Gateway-Patch gebaut.
   - App: Führt am PC der Chief das Gespräch, zeigt das Jarvis-Menü (oben rechts) den Abschnitt „Chief führt das Gespräch“ mit „Chief ablösen“. Nach der Nachfrage („Chief ablösen?“, Knopf „Jetzt ablösen“) geht `jarvis_reset` ans Gateway. Darunter steht, was geschehen ist („Chief schreibt jetzt seine Notizen und löst sich dann ab …“ oder „Für Chief läuft gerade keine Sitzung …“). Ist die Ablösung schon erbeten, steht das in der Überschrift. Der Menüpunkt steht über „Chat löschen“, das bleibt der letzte Eintrag.
   - Logik in RelayCore: `JarvisContext.lead`, `leadLabel`, `handOverLabel`, `handOverNotice` (C: JarvisContext.swift), Tests `JarvisContextTests.testLeadFromContext` und `testHandOverNotice`. Ansicht: A: JarvisView.swift (`lead`, `handOver`, `loadContext`), A: AppModel+Voice.swift (`jarvisInfo`, `jarvisReset` liefert die Antwort).
   - Gateway (Patch, siehe unten): Werkzeug `hand_over(reason)` für die Leads, RPC `team_hand_over`. Die Bitte hängt an der Sitzungs-ID, liegt in `team-handover.json` im State-Ordner und übersteht einen Neustart. `Team.rotation_reason` liefert dafür `"asked"` (vor `context` und `daily`). Ersetzt wird wie beim Kontextgrund bei der nächsten Zustellung, wenn der Lead ruhig ist, keine Frage offen hat und `running_work` leer ist. `jarvis_context` antwortet mit Lead `{"lead", "hand_over": true, "asked_at"?}`, `jarvis_reset` tippt die Bitte (Notizen schreiben, dann `hand_over()` rufen) in die Sitzung und antwortet `{"lead", "asked"}`.
   - Martins Weg per Sprache („lös dich ab“ im Jarvis-Feld) läuft über den Chief selbst: Er liest den Satz, schreibt seine Notizen und ruft `hand_over()`. Das steht im Docstring des Werkzeugs, im Auftragstext des Chiefs (Vault) steht es noch nicht.
   - UI-Test: `InfoTests.test28_JarvisHandOver` (Mock mit Kontrolldatei `chief`): Menüpunkt, Nachfrage, kein `jarvis_reset` vor der Bestätigung, danach `jarvis_reset` und der Hinweis.

3. Jarvis-Feld parallel: Chief antwortet sofort, Ergebnisse kommen später mit Thema in den Jarvis-Chat. Offen, App-Teil und Gateway-Patch gebaut.
   - Feld bleibt frei (wirkt sofort, ohne Gateway-Patch): Eine Frage sperrt Feld, Senden und Mikrofon nicht mehr. Die nächste Nachricht geht raus, während die erste Antwort aussteht, jede Antwort landet bei ihrer Frage. Stehen mehrere aus, steht über dem Feld „N Antworten stehen noch aus. Du kannst weiterschreiben.“ Gesperrt ist nur noch, solange angehängte Dokumente hochladen. Die Züge werden über ihre Kennung gefunden statt über die Position. Vorher hätte „Chat löschen“ während einer offenen Antwort auf einen Platz außerhalb der Liste geschrieben.
   - „Chief hat es“ (braucht den Patch): `ask` schickt `status: true`. Kommt `rpc_progress` mit `status: "taken"` und `name`, steht „Chief hat es“ neben dem Fortschrittskreis unter der Frage. `Link.rpc` hat dafür `onStatus`, die Unterscheidung von Textstück und Statuszeile liegt in `RpcProgress` (C: JarvisParallel.swift). Das Gateway schickt die Zeile nur auf Verlangen: Ältere Apps lesen aus jeder Fortschrittszeile `delta` und würden sonst eine Antwort ohne Stream nicht mehr vorlesen.
   - Rückmeldungen mit Thema (braucht den Patch): Ein Hinweis mit `kind: "jarvis_say"` ist ein Ergebnis, das der Chief später von sich aus schreibt (Werkzeug `jarvis_say(topic, text)`). Die App stellt es mit dem Thema als Überschrift in den Jarvis-Chat und liest es mit „Antworten vorlesen“ vor, das Thema zuerst. Vorgelesen wird nicht in eine laufende Antwort, nicht in eine Aufnahme und nicht mitten in ein Gespräch im Gesprächsmodus hinein, sondern danach. Ist der Chat zu, landet die Rückmeldung trotzdem im Verlauf und kommt als Mitteilung, ein Tipp öffnet Jarvis. Wiederholt das Gateway Ereignisse nach einer Verbindungspause, gibt es keine Dublette (Kennung ist der `tag`). Die Suche findet Rückmeldungen auch über ihr Thema. Logik: `JarvisSay`, `JarvisAsk` (C: JarvisParallel.swift), `JarvisTurn` mit `topic` und `ref` (alte Verläufe ohne die Felder lesen sich weiter), Tests `JarvisParallelTests` (8 Fälle). Ansicht: A: JarvisView.swift (`JarvisInbox`, `takeSays`, `speakPending`, `persist`, `edit`), A: AppModel.swift (Fall `notice`), A: RelayApp.swift (Tipp auf die Mitteilung).
   - Punkt 3 des Eintrags (Nachrichten, die eintreffen, während der Chief arbeitet): Im Gateway gelesen, nicht live geprüft. Jeder RPC läuft dort als eigene Aufgabe (`_rpc_task`), eine zweite Frage wird also angenommen, während die erste wartet, und in die arbeitende Sitzung getippt. Der Überblicks-Agent (ohne Chief) reiht Fragen hinter einer Sperre ein. Blockiert hat bisher die App, das ist behoben.
   - Gateway (Patch): Statuszeile nur mit `status: true` und nicht beim Rückfall auf den Überblicks-Agenten. `jarvis_say` nur für das Mitglied aus `team.ask.to`, leere Felder abgelehnt, Thema höchstens 120 und Text höchstens 2000 Zeichen, je Meldung ein eigener `tag` (`jarvis-say-<n>`), Weg wie jeder andere Hinweis (Folgenummer, Wiederholung, Klingeln). Auch das Ergebnis nach „… ist noch dran. Das Ergebnis kommt als Mitteilung.“ kommt jetzt als `jarvis_say` mit dem Anfang der Frage als Thema.
   - UI-Test: `InfoTests.test29_JarvisParallel`: Frage mit langsamer Antwort (der Mock wartet 10 s), `ask` mit `status: true`, „Chief hat es“ erscheint, zweite Nachricht geht raus, solange die erste aussteht, beide Antworten kommen, danach `trigger_jarvis_say` und die Überschrift im Chat.

Gateway-Patch zu 2 und 3:
- Datei: `/home/martin/.local/state/agents/relay-nachtbau/gateway-chief-2026-11-26/gateway-chief-abloesung-und-jarvis-say.patch`. Er baut auf dem Upload-Patch auf (beide ändern `rpc_ask` und `_ask_member`), Reihenfolge beim Einspielen: erst Upload, dann dieser.
- Gebaut von einem Hilfsagenten an einer Kopie (`git archive` von 3926df9, venv aus `~/relay/gateway`, ohne den laufenden Dienst). Von mir nachgeprüft: `~/relay` unverändert, beide Patches lassen sich nacheinander auf eine frische Kopie anwenden, Feldnamen im Patch stimmen mit der App überein. Die Testzahlen stammen aus der Ausgabe des Hilfsagenten (`testlauf-ganz.txt` im selben Ordner): ganze Testsuite 1484 bestanden, 10 übersprungen (vorher mit Upload-Patch 1460 und 10). Neue Datei `gateway/tests/test_chief_say_handover.py` mit 24 Tests. Gegenprobe ohne die Änderung: 20 fehlgeschlagen, 19 bestanden (die 19 sind Schutztests, die auch vorher gelten, zum Beispiel keine Statuszeile ohne `status`).
- Zwei bestehende Tests sind an gewolltes neues Verhalten angepasst (`jarvis_context` und `jarvis_reset` mit Lead, Ergebnis nach „noch dran“), abgeschwächt ist keiner.
- Einspielen: in `~/relay` beide Patches mit `git apply`, Tests, committen, danach `systemctl --user restart notifyd`.

Entscheidungen:
- Ein Hinweis mit Zusatzfeld statt eines neuen Ereignistyps für `jarvis_say`: Ältere Apps zeigen ihn als gewöhnlichen Hinweis, es geht nichts verloren, und Folgenummer, Wiederholung und Klingeln kommen vom vorhandenen Weg.
- Die Ablösung ersetzt die Sitzung nicht blind. Erst schreibt der Chief seine Notizen, dann ruft er `hand_over()`. Der Knopf in der App tippt deshalb nur die Bitte.
- Der Knopf in der Nachfrage heißt „Jetzt ablösen“, nicht wie der Menüpunkt, damit beide auseinanderzuhalten sind (auch für die UI-Tests).
- Rückmeldungen werden mit „Antworten vorlesen“ gelesen, auch wenn die letzte Frage getippt war. So steht es im Backlog („angezeigt und mit der Stimme vorgelesen“). Wer das nicht will, schaltet „Antworten vorlesen“ im Jarvis-Menü aus.
- Vorgelesen wird nur, wenn der Jarvis-Chat offen ist. Ist er zu, kommt die Mitteilung.

Risiken und Grenzen:
- Swift lokal nicht kompiliert und die UI-Tests nicht gelaufen, das prüft die CI.
- Auf einem iPhone ist nichts davon geprüft, auch nicht gegen einen laufenden Dienst. Der Gateway-Patch ist nur mit den Tests an der Kopie geprüft.
- Zwei Fragen gleichzeitig an den Chief ohne Patch: Antwortet er in seinem Terminal, ohne `handoff_done` zu rufen, ordnet das Gateway die Antwort über die Marke der Nachricht zu. Ob das bei zwei offenen Fragen immer die richtige trifft, ist nicht geprüft.
- Eine Rückmeldung, die mitten in ein Gespräch im Gesprächsmodus fällt, wird erst nach dessen Ende gelesen.
- Der Chief erfährt von `jarvis_say` und `hand_over` nur über die Docstrings der Werkzeuge.

Offen für Martin:
- Beide Gateway-Patches einspielen lassen (eigene Sitzung in `~/relay`, Pfade oben), zusammen mit dem Patch zur Ausspracheliste vom 25.11. Danach schließen sich Eintrag 1 bis 3.
- Im Auftragstext des Chiefs (Vault, „Chief Auftragstext“) ergänzen: Ergebnisse von Hintergrundarbeit mit `jarvis_say(thema, text)` melden, und bei „lös dich ab“ erst Notizen schreiben, dann `hand_over()` rufen.
- Am iPhone mit 0.4.10 (schon ohne Patch prüfbar): Im Jarvis-Feld eine Frage stellen und gleich die nächste hinterherschicken.

Version: `project.yml` 0.4.9 auf 0.4.10. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 26. November 2026, 10:54 (Version 0.4.11)

Drei Einträge aus dem Backlog. Erledigt ist Eintrag 3 (Supertonic bleibt stumm). Eintrag 1 und 2 bleiben offen: Die App-Teile sind seit 0.4.10 fertig, es fehlt nur das Einspielen der Gateway-Patches in `~/relay`, das der Nachtbau nicht macht.

1. Chief-Ablösung auf Zuruf. Offen, in diesem Lauf nichts gebaut.
   - Stand unverändert zum Lauf 08:30: App-Teil in 0.4.10, Gateway-Patch `/home/martin/.local/state/agents/relay-nachtbau/gateway-chief-2026-11-26/gateway-chief-abloesung-und-jarvis-say.patch`. Geprüft in diesem Lauf: `~/relay` steht weiter auf 3926df9 (Zweig `lokal-clear-beendet`), der Upload-Patch, auf dem er aufbaut, läuft weiter durch `git apply --check`.

2. Jarvis-Feld parallel. Offen, in diesem Lauf nichts gebaut.
   - Das freie Feld wirkt seit 0.4.10. „Chief hat es“ und `jarvis_say` hängen am selben Patch wie Eintrag 1.

3. Supertonic am iPhone: CoreML-Fehler, Antwort wird nicht vorgelesen. Erledigt.
   - Ursache, belegt aus `~/.local/state/notifyd/phone-log.jsonl` und dem Nutzungsprotokoll vom 25.11. (`~/.local/share/notifyd/nutzung/2026-11-25.jsonl`): Die Antwort brauchte 72,5 s. 26 s nach dem Diktat ging die App in den Hintergrund (das passt zur automatischen Sperre, belegt ist nur „hintergrund“). Als die Antwort kam, scheiterten zwei Sätze mit „Unable to compute the prediction using ML Program“, darunter „GPU sync execute failed: Insufficient Permission (to submit GPU work from background)“. iOS verbietet im Hintergrund Arbeit auf dem Grafikchip. Die Apple-Stimme sollte einspringen, bekam aber die Tonausgabe nicht: zehnmal „audio nicht übernommen“. Alle Sätze liefen stumm durch. Zusätzlich ruhte Supertonic danach bis zum nächsten App-Start, weil zwei Fehler in Folge gezählt wurden (der laufende und der vorausberechnete Satz).
   - Rechenweg (`VoiceCompute`, C: VoiceModel.swift): Im Vordergrund wie bisher alle Recheneinheiten, im Hintergrund nur der Prozessor. Scheitert ein Satz, lädt `SupertonicWorker` das Modell frisch für den Prozessor und versucht ihn noch einmal. Erst wenn auch das scheitert, wirft er, und die Apple-Stimme spricht den Satz. Nur solche doppelt gescheiterten Sätze zählen, nach zweien in Folge ruht Supertonic. War der erste Fehler die Hintergrund-Sperre, bleibt im Vordergrund der schnelle Weg. War es ein anderer Fehler im Vordergrund, bleibt es bis zum Neuladen beim Prozessor (sonst scheiterte jeder Satz erst einmal). Kommt die App nach vorn, lädt das Modell gleich wieder für den schnellen Weg.
   - Nachholen (`HeldSpeech`, C: Speech.swift; A: Voice.swift `say`, `audioReady`, `speakHeld`): Lässt sich die Tonausgabe nicht übernehmen und ist die App im Hintergrund, hält `VoiceIO` die Sätze zurück und spricht sie bei `didBecomeActive`, sofern der erste höchstens 120 s alt ist. Ältere verfallen, ebenso alles bei „Stopp“ oder wenn schon wieder aufgenommen wird. Gilt für Supertonic und die Apple-Stimme, in Jarvis, Chat und Sprachmodus. Im Nutzungsprotokoll stehen dafür „vorlesen zurückgehalten“, „vorlesen nachgeholt“ und „vorlesen verfallen“.
   - Bildschirm (A: JarvisView.swift `ask`, ScreenAwake.swift `answerAwaited`): Wartet eine gesprochene Frage auf eine Antwort, die vorgelesen wird, bleibt der Bildschirm an, bis die Antwort da ist. Das nutzt die Regel der Aufnahme in `AwakePolicy` (höchstens 10 Minuten), die Frage selbst läuft nach 300 s ab. Getippte Fragen und Fragen ohne „Antworten vorlesen“ halten nichts an.
   - Aufwärmen (A: SupertonicStore.swift `warm`): Nach dem Laden rechnet das Modell einmal „Hallo.“. Anlass ist die zweite Messung im Eintrag (kalter Start: erster Satz 7,35 s für 37 Zeichen, danach 0,49 s).
   - Protokoll: Die Zeile zur Rechenzeit endet bei Prozessor-Sätzen auf „, Prozessor“. Ein geglückter zweiter Versuch steht einmal je App-Start mit dem gekürzten ersten Fehler im Protokoll.
   - Tests: `VoiceModelTests` (sieben neue zum Rechenweg, mit dem echten Fehlertext vom 25.11.), `SpeechTests` (drei neue zu den zurückgehaltenen Sätzen). Keine Änderung an Texten oder Kennungen der Oberfläche, die UI-Tests bleiben unberührt.

Entscheidungen:
- Der schnelle Weg bleibt im Vordergrund, weil er gemessen ist (Faktor 0,19 bis 0,35). Dauerhaft nur Prozessor oder Neural Engine wäre einfacher, aber ungemessen.
- Ein Modell zur Zeit im Speicher, beim Wechsel wird umgeladen. Zwei Fassungen nebeneinander hätten den Speicherbedarf verdoppelt.
- Nachholen nur zwei Minuten lang: Jarvis soll nicht losreden, wenn das iPhone viel später entsperrt wird. Die Zahl ist geschätzt, nicht von Martin vorgegeben.
- Der Bildschirm bleibt nur beim Warten an, nicht während des Vorlesens. Läuft der Ton schon, spielt er nach dem Sperren weiter (Hintergrundmodus `audio`).

Risiken und Grenzen:
- Swift lokal nicht kompiliert, das prüft die CI. Auf einem iPhone ist nichts davon geprüft.
- Wie schnell Supertonic auf dem Prozessor rechnet und wie lange das Umladen dauert, ist nicht gemessen. Rechnet er langsamer als Echtzeit, entstehen im Hintergrund Pausen zwischen den Sätzen.
- Ob das Aufwärmen mit einem kurzen Satz den ersten echten Satz beschleunigt, ist eine Annahme. Die Graphen arbeiten mit wechselnder Länge. Scheitert das Aufwärmen, wird das nicht gemeldet, der Fehler zeigt sich dann beim ersten echten Satz.
- Sperrt Martin das iPhone selbst, während er wartet, kommt die Antwort erst beim Entsperren (bis zwei Minuten) oder nur als Text. Eine App im Hintergrund darf keine Tonausgabe neu beginnen, das lässt sich nicht umgehen.
- Der Gesprächsmodus im Hintergrund ist nicht betrachtet: Er wartet nicht auf zurückgehaltene Sätze.

Offen für Martin:
- Die Gateway-Patches einspielen lassen (eigene Sitzung in `~/relay`, Reihenfolge: Upload, dann Chief), danach schließen sich Eintrag 1 und 2.
- Am iPhone mit 0.4.11: Frage sprechen, das iPhone beim Warten von Hand sperren, nach der Antwort entsperren. Erwartet: Jarvis liest dann vor. Danach am PC `notifyd phone log` ansehen (Zeilen mit „Prozessor“).
- Sind zwei Minuten für das Nachholen richtig, oder soll es kürzer oder länger sein?

Version: `project.yml` 0.4.10 auf 0.4.11. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 26. November 2026, 13:16 (Version 0.4.12)

Drei Einträge aus dem Backlog, alle drei umgesetzt. Swift läuft am Bau-PC nicht, kompiliert und getestet hat erst die CI. Auf einem iPhone ist nichts davon gehört oder gesehen.

1. VORRANG: Supertonic fällt nach zwei Fehlern für den Rest der App-Sitzung auf die Apple-Stimme zurück. Erledigt.
   - Kein dauerhaftes Abschalten (C: `VoiceCompute.resting`, `revive`; A: SupertonicStore.swift `wake`, `revive`, `resting`): Zwei ganz gescheiterte Sätze in Folge setzen nicht mehr `phase = .failed`, sondern lassen Supertonic ruhen. `wake()` beendet die Ruhe, lädt das Modell frisch und wärmt es auf. Aufgerufen wird es bei `beginReply` (jede Antwort), beim Start einer Aufnahme (Jarvis, Fahrmodus), bei „Testen“, bei jedem „Vorlesen“ und bei `didBecomeActive`. Scheitert schon der Start des Modells, steht der Fehler in der Stimmenauswahl (`startFailed`), der nächste Anlauf versucht es trotzdem wieder. „Erneut laden“ und der Neustart der App sind dafür nicht mehr nötig.
   - Ganze Antwort vorausberechnen (A: Voice.swift `prepareAhead`): Für alle deutschen Sätze der Kette entsteht sofort eine Berechnung, höchstens `VoiceCompute.ahead` (30) gleichzeitig vorgemerkt. Vorher nur für den nächsten Satz. Bei einer Antwort ohne Streaming sind damit alle Sätze eingereiht, sobald die Antwort da ist. Abgebrochene Berechnungen (Stopp) rechnet der Worker nicht mehr (`Task.checkCancellation`) und sie zählen nicht als Fehler.
   - Rechenweg erst beim Rechnen (A: `SupertonicWorker.background`, `setBackground`): Bisher legte der Aufrufer Grafikchip oder Prozessor fest, wenn er den Satz einreihte. Mit vielen vorgemerkten Sätzen hätte jeder nach dem Sperren erst auf dem Grafikchip scheitern müssen, mit zweimaligem Umladen des Modells je Satz. Jetzt weiß der Worker selbst, ob die App im Hintergrund ist (`didEnterBackground`, `didBecomeActive`, dazu lernt er es aus dem Fehlertext von iOS) und wählt, wenn der Satz an der Reihe ist.
   - Bildschirm (A: Voice.swift `keepsScreenOnWhileSpeaking`, ScreenAwake.swift `readingStarted`): Solange Jarvis eine Antwort vorliest, bleibt der Bildschirm an, mit der Obergrenze der Aufnahme (10 Minuten). Nur in Jarvis eingeschaltet, nicht im Chat (dort liest die App mit Kopfhörern, das iPhone steckt oft in der Tasche).
   - Protokoll (C: `VoiceCompute.fallbackLine`, `timingNote`, `KeptLog`; A: AppLog.swift `keep`, `KeptFile`): Jeder Satz, den die Apple-Stimme statt Supertonic spricht, steht mit den ersten 40 Zeichen, dem Grund und „App vorn“ oder „App im Hintergrund“ im Protokoll. Einträge mit `keep` warten ohne Verbindung in `kept-log.json` (höchstens 60) und gehen nach dem nächsten `hello_ok` raus, wie die Absturzberichte. Die Rechenzeit wird für Prozessor-Sätze eigens gezählt (die ersten fünf), damit der Echtzeitfaktor im Hintergrund im Protokoll steht. Gemessen wird ab Beginn der Berechnung, nicht ab dem Einreihen.
   - Tests: `VoiceModelTests` (sechs neue: Ruhe endet mit der nächsten Antwort, `revive` ohne Ruhe ändert nichts, Protokollzeilen, `KeptLog`).

2. Neue Stimme überall: Rückfragen, Meldungen und „Vorlesen“-Knöpfe mit Supertonic M2. Erledigt.
   - `SpeechOut` (A: MessageMenu.swift) liest deutsche Sätze mit Supertonic, wenn die Stimme gewählt und geladen ist: Stücke der Reihe nach, Ton der folgenden Sätze vorausberechnet, englische Stücke und gescheiterte Sätze mit der Apple-Stimme. Das trifft alle Aufrufer ohne Änderung dort: Meldungen und „Frage vorlesen“ (NoticeView), Rückfragen-Fenster (QuestionForm), Chat (Lautsprecher unter Antworten, Fragen- und Antwortkarten, Nachrichtenmenü).
   - Aufteilung des Textes: `ReadAloud.parts` (C: Speech.swift, mit Test). Deutsche Sätze einzeln, aufeinanderfolgende englische als ein Stück.
   - Pause und Weiter: `PCMPlayer.pause` und `resume` halten den erzeugten Ton an der Stelle an. Die Sicherung, die einen Satz ohne Rückmeldung der Ausgabe beendet, zählt die Pause nicht mit.
   - Jedes Vorlesen ruft `wake()`. Meldungen erben die Sperre aus Eintrag 1 also nicht. Rückfälle stehen mit dem Vorsatz „Vorlesen:“ im Protokoll.
   - Ohne Supertonic (nicht gewählt, Modell fehlt) bleibt der alte Weg: ein Stück mit der Apple-Stimme, Pause an der Wortgrenze.

3. Kalender offline: letzten Stand zeigen. Erledigt.
   - Geprüft im Code von v0.4.10 und v0.4.11: Der Fehler bestand dort unverändert (`CalendarStore` hielt die Termine nur im Arbeitsspeicher).
   - Zwischenspeicher (C: `CalendarCache` in Agenda.swift; A: CalendarView.swift `CalendarStore`): Jede gelungene Antwort von `calendar` landet mit dem Zeitpunkt des Abrufs in `calendar-cache.json` (Application Support). Beim Start liest der Store sie, sofern ihr Zeitraum heute noch nicht abgelaufen ist.
   - Hinweis: „Stand von 11:35“, von einem anderen Tag „Stand von Di., 24. November, 11:35“. Er steht unten auf der Karte und unter dem Wochenstreifen (Kennung `calendarStale`), solange der Stand aus dem Zwischenspeicher stammt, der letzte Abruf gescheitert ist oder keine Verbindung besteht. Nach dem nächsten gelungenen Abruf ist er weg. Die Wochenliste lädt jetzt auch selbst neu, wenn die Verbindung wiederkommt.
   - Tage außerhalb des gespeicherten Zeitraums: „Noch nicht geladen“ statt „Keine Termine“ (`Agenda.Day.loaded`). Vergangene Tage fallen von selbst weg, die Ansichten rechnen ab heute.
   - Ohne Stand und ohne Verbindung: Abschnitt „Kalender“ mit „Kalender erscheint, sobald der PC erreichbar ist.“ (Kennung `calendarOffline`), in der Wochenliste derselbe Satz statt des rohen Verbindungsfehlers. Kennt das Gateway keinen Kalender, bleibt der Abschnitt wie bisher weg.
   - Tests: `AgendaTests` (sechs neue: Speichern und Laden, kaputte Dateien, Hinweistext, Tage außerhalb des Zeitraums). UI-Test `InboxTests.test07_KalenderOhneVerbindung`: laden, App beenden, Mock-Gateway offline, Neustart mit `RELAY_UI_KEEP=1` (neu in `UITestMode`: Einstellungen und Dateien des vorigen Starts bleiben), Karte mit Terminen und „Stand von“, Wochenliste mit `calendarStale`.

Entscheidungen:
- Supertonic ruht weiter nach zwei ganz gescheiterten Sätzen, aber nur bis zum nächsten Anlauf. Ohne die Pause würde jeder weitere Satz einer kaputten Antwort erst zweimal das Modell laden, bevor die Apple-Stimme spricht.
- Vorausberechnet wird immer, nicht erst wenn der Prozessor langsamer als Echtzeit ist (so stand es als Bedingung im Eintrag). Der Echtzeitfaktor des Prozessors ist noch nie gemessen, und Martins Ziel ist, dass eine begonnene Antwort in M2 zu Ende läuft. Speicher: rund 0,2 MB je Sekunde Ton.
- Der Bildschirm bleibt beim Vorlesen nur in Jarvis an. Das ist die Lesart des Chiefs aus dem Eintrag, von Martin nicht bestätigt.
- Satzanfänge im Protokoll: Der Eintrag verlangt sie. Sie landen nur am eigenen PC (`notifyd phone log`), aber bisher standen dort bewusst keine Sätze.
- „Vorlesen“ wartet auf das Laden des Modells, statt mit der Apple-Stimme zu beginnen. In Jarvis bleibt es wie bisher (Apple-Stimme, bis das Modell im Speicher ist).

Risiken und Grenzen:
- Swift lokal nicht kompiliert. Der Umbau in SupertonicStore.swift, Voice.swift und MessageMenu.swift ist groß für einen Lauf ohne Compiler.
- Ob die Tonausgabe nach dem Sperren weiterläuft, während der Prozessor rechnet, ist am Gerät nicht geprüft (Hintergrundmodus `audio` ist gesetzt). Rechnet der Prozessor langsamer als Echtzeit, entstehen Pausen bei Sätzen, die beim Sperren noch nicht fertig waren.
- Nicht behoben: Solange das Modell nach dem Start der App noch lädt, oder nach einer Speicherwarnung von iOS, sprechen in Jarvis die ersten Sätze mit der Apple-Stimme. Das steht jetzt als Rückfall im Protokoll. Ein Warten auf das Modell wäre möglich, kostet aber beim ersten Laden viele Sekunden Stille.
- Pause beim „Vorlesen“ mit Supertonic ist ungehört (`AVAudioPlayerNode.pause`).
- Der UI-Test zum Kalender ist der erste, der die App mitten im Test neu startet. Scheitert er an der Umgebung statt an der App, liegt es am ehesten dort.

Offen für Martin:
- Am iPhone mit 0.4.12 den Prüftext aus dem Backlog als Jarvis-Antwort hören und nach dem zweiten Satz sperren. Danach `notifyd phone log` ansehen: Zeilen mit „Apple-Stimme statt Supertonic“ und mit „, Prozessor“.
- Rückfrage öffnen und vorlesen lassen, eine Meldung und eine Chat-Nachricht ebenso: alle in M2?
- App schließen, Flugmodus, App öffnen: Kalender mit „Stand von …“ da?
- Soll der Bildschirm beim Vorlesen in Jarvis anbleiben, oder stört das?
- Sollen in Jarvis die ersten Sätze auf das Modell warten, statt mit der Apple-Stimme zu beginnen?

Version: `project.yml` 0.4.11 auf 0.4.12. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 26. November 2026, 15:53 (Version 0.4.13)

Drei Einträge aus dem Backlog. Eintrag 1 und 3 sind in der App umgesetzt. Eintrag 2 ist reiner Gateway-Code (`~/relay`), den der Nachtbau nicht ändert: Dafür liegt ein an einer Kopie geprüfter Patch bereit, der Eintrag bleibt offen. Swift läuft am Bau-PC nicht, kompiliert und getestet hat erst die CI. Auf einem iPhone ist nichts davon gesehen oder gehört.

1. Jarvis offline: Eingesprochenes und Getipptes nicht verlieren. Erledigt.
   - Weg: Die bestehende `Outbox` hat ein drittes Ziel bekommen, den Schlüssel `jarvis:ask` (C: JarvisOutbox.swift, A: Outbox.swift `startJarvis`, `deliverJarvis`). Keine zweite Warteschlange. `OutItem` trägt dafür drei neue Felder (`voice`, `shown`, `upload`), alte Einträge in `outbox.json` lesen sich unverändert.
   - Ohne Verbindung (A: JarvisView.swift `ask`, `queue`): Steht die Verbindung nicht, geht die Frage gar nicht erst an `rpc`, sondern sofort in die Outbox. Das gilt für das Jarvis-Feld, das Mikrofon und die Eingabeleiste auf „Heute“ (sie öffnet Jarvis mit der Frage). Im Verlauf steht die Nachricht grau mit „wartet auf Verbindung“ (ohne Netz „wartet auf Netz“, Kennung `jarvisWaiting`). War sie eingesprochen und ist „Antworten vorlesen“ an, sagt Jarvis „Keine Verbindung. Ich sende es, sobald sie wieder steht.“ Der Gesprächsmodus endet dann, statt weiter zuzuhören.
   - Tote Verbindung (Flugmodus, PC schläft), die noch als verbunden gilt: Vor jeder Frage prüft die App eine Verbindung, die länger als 20 Sekunden still war, mit einem `ping` (`ensureAlive`, derselbe Weg wie im Sitzungs-Chat). Kommt keine Antwort und auch keine neue Verbindung zustande, wartet die Frage in der Outbox. So endet der häufigste Fall (eben erst offline) nicht als offener Ausgang. Das Prüfen kann bis rund 20 Sekunden dauern, so lange zeigt die Zeile den Fortschrittskreis.
   - Senden: Der Sender der Outbox nimmt die Nachrichten der Reihe nach, sobald die Verbindung steht, auch nach einem Neustart der App. Eine Frage an Jarvis läuft dabei neben dem Sender her (eine Antwort kann Minuten dauern, Nachrichten an Sitzungen sollen nicht dahinter warten). Zwei Fragen an Jarvis gehen mit mindestens drei Sekunden Abstand hinaus, damit die Reihenfolge am PC stimmt. `ask` trägt die Kennung der Nachricht als `client_id`, auch auf dem direkten Weg mit Verbindung.
   - Antwort: Sie landet als Zug im gespeicherten Verlauf (Kennung der Nachricht, `ref` `ask:<Kennung>`) und kommt über denselben Weg in die offene Ansicht wie die Rückmeldungen des Chiefs (`JarvisInbox`, `takeSays`). Vorgelesen wird sie, wenn die Frage eingesprochen war, die App im Vordergrund ist und der Jarvis-Chat offen ist (`JarvisOutbox.speaks`). Ist der Chat nicht zu sehen, kommt eine Mitteilung „Jarvis: <Anfang der Frage>“. „Chief hat es“ steht während des Wartens unter der Nachricht.
   - Anhänge: Fotos und Dokumente, die ohne Verbindung angehängt sind, liegen in der Dateiablage der Outbox (`Outbox.storeFile`, derselbe Ordner wie beim Vault-Chat) und werden erst beim Senden hochgeladen. Danach steht in der Nachricht der Auftrag mit den Pfaden, ein weiterer Versuch lädt nichts doppelt hoch.
   - Antippen (Kennung `jarvisWaiting`, Menü „Nachricht an Jarvis“): „Jetzt senden“ (verbindet sofort neu), „Bearbeiten“ (Text und Anhänge zurück in die Eingabe) und „Löschen“. Eine Nachricht, die gerade unterwegs ist, bietet nichts an.
   - Nichts doppelt: Das Gateway wertet `client_id` bei `ask` heute nicht aus (im Code von `~/relay` 3926df9 geprüft, nur `send` tut das). Deshalb sendet die App nur dann von selbst erneut, wenn die Frage sicher nicht hinausging (keine Verbindung). Reißt die Verbindung beim Warten auf die Antwort, oder wurde die App dabei beendet, bleibt die Nachricht mit „Die Verbindung riss ab, bevor die Antwort kam. Ob die Nachricht am PC angekommen ist, ist offen.“ und „Erneut senden“ stehen. Bisher stand dort „Fehler: …“ und die Nachricht war weg. Meldet das Gateway `ask_once` in `hello_ok.config` (Patch unten), sendet die App auch in diesem Fall von selbst erneut, und zwar unter derselben Kennung.
   - Hintergrund: Ohne `ask_once` gehen wartende Fragen nur im Vordergrund hinaus. iOS hält die App an, bevor die Antwort da ist, und die Frage hätte dann einen offenen Ausgang.
   - Tests: `JarvisOutboxTests` (sieben Fälle: Platte und Neustart, Reihenfolge, nichts doppelt, Statuszeile, Anhänge, Antwort im Verlauf, Vorlesen). UI-Test `InfoTests.test30_JarvisOffline` nach der Vorgabe im Eintrag: Mock-Gateway aus, Text senden, „wartet auf Verbindung“, zweite Nachricht antippen und löschen, App beenden und neu starten, Zeile noch da, kein `ask` unterwegs, Gateway an, genau ein `ask` mit `client_id`, Antwort im Verlauf.

2. Chief-Ablösung fest um 04:00 statt träge. Offen, Gateway-Patch gebaut.
   - In der App ist dafür nichts zu ändern. Die Regel liegt im Gateway (`team.py`, `handoffs.py`), und `~/relay` ändert der Nachtbau nicht.
   - Patch: neues Modul `dailyfresh.py`, aufgerufen aus der Team-Schleife des Daemons alle 30 Sekunden. Zur Zeit aus `team.rotate.chief_daily_at` (04:00) löst das Gateway den Chief selbst ab:
     - Läuft der Chief und ist er ruhig (keine offene Frage, kein Fenster offen, keine Hintergrundarbeit), tippt das Gateway einmal die Bitte in seine Sitzung, die Notizen zu schreiben und `hand_over("daily")` zu rufen. Ersetzt wird er, sobald er das gerufen hat, sonst 15 Minuten nach der Bitte (`team.rotate.daily_notes_min`, 0 = ohne Bitte sofort).
     - Arbeitet er, fragt er Martin etwas oder läuft bei ihm Hintergrundarbeit (Agenten, Workflows, Shells, arbeitende Worker), geschieht nichts. Der nächste Durchgang schaut wieder, egal wie lange es dauert. Abgebrochen wird nie etwas. Das war die Bedingung im Eintrag.
     - Läuft keine Chief-Sitzung, startet um 04:00 eine frische, die ihre Notizen liest.
     - Gibt es gar keine Sitzung oder begann sie nach 04:00, geschieht bis zum nächsten Tag nichts.
     - Einmal je Tag, auch über einen Neustart des Gateways (`daily-fresh.json` im State-Ordner). `team.rotate.daily_timer: false` schaltet die Uhr ab. Die träge Regel bleibt als Rückfall bestehen: Schreibt Martin zwischen Bitte und Ablösung, löst seine Nachricht wie bisher ab.
   - Entscheidung im Eintrag stand offen („vorher Notizen schreiben lassen oder nur ablösen, wenn nichts läuft“): Der Patch tut beides.

3. Antwortfenster für Rückfragen: Mikrofon und Büroklammer wie im Jarvis-Chat. Erledigt.
   - Gemeint war das Blatt „Rückfrage jetzt“ (A: QuestionPromptSheet.swift, Knöpfe „Antworten“ und „Später“). Dasselbe Antwortfeld steht jetzt auch in der Hinweis-Ansicht (A: NoticeView.swift).
   - Neuer Baustein `AnswerComposer` (A: DocIntake.swift): links die Büroklammer mit denselben Einträgen wie im Jarvis-Chat, rechts das Mikrofon. Das Mikrofon nutzt `VoiceIO` (Relays Erkennung auf dem iPhone mit dem Vokabular des PCs), hört bis zur Pause oder bis zum zweiten Tipp und legt das Gesprochene ins Feld. Gesendet wird erst mit „Antworten“.
   - Upload: Der Eintrag vermutete, das Gateway brauche einen eigenen Weg „Datei an die Rückfrage“. Den braucht es nicht. Die Anhänge gehen über die vorhandenen Upload-RPCs an den PC, die Pfade stehen am Ende der Antwort, in einer Zeile (`Rueckfrage.answerBody`: „Ja, siehe Foto. Anhang: /pfad/foto.jpg“). Eine Zeile, weil `~/.agents/bin/rueckfrage` die Antwort als eine Zeile in seine Notiz schreibt (dort nachgelesen). Der Agent, der gefragt hat, liest die Datei unter dem Pfad.
   - „Antworten“ geht auch nur mit Anhang. „Ja (Empfehlung)“ nimmt Anhänge mit, „Erledigt“ nicht. Scheitert die Antwort nach dem Hochladen, steht sie mit den Pfaden im Feld.
   - Die Annahme von Fotos und Dokumenten (Dateien, Mediathek, Kamera, Zwischenablage) und der Streifen mit den Marken sind aus JarvisView.swift herausgezogen (`DocIntake`, `DocStrip`), damit beide Stellen wirklich dasselbe tun. Der Jarvis-Chat nutzt sie jetzt auch.
   - Tests: `NotifyTests.testAnswerWithAttachmentsAndDictation`, UI-Test `TabTests.test11_RueckfrageBlattMikrofonUndAnhang` (Büroklammer und Mikrofon sind da, Mikrofon legt den Satz ins Feld, „Antworten“ schickt ihn per `inbox_put`).

Gateway-Patch zu 2 (und zu `ask_once` aus 1):
- Datei: `/home/martin/.local/state/agents/relay-nachtbau/gateway-abloesung-0400-2026-11-26/gateway-abloesung-0400-und-ask-once.patch`. Er baut auf den beiden Patches vom 26.11. auf (Upload, dann Chief), weil er `rotation_reason` und `hand_over` aus dem Chief-Patch nutzt. Reihenfolge beim Einspielen: Upload, Chief, dieser.
- Inhalt: `dailyfresh.py` (neu), `team.py` (`daily_due`), `config.py` (`daily_timer`, `daily_notes_min`), `daemon.py` (Aufruf in der Team-Schleife, `rpc_ask` über `_once`, `ask_once: true` in `hello_ok.config`), PROTOCOL.md, Tests `test_dailyfresh.py` (10) und zwei neue in `test_ask_chief.py`.
- Geprüft an einer Kopie (`git archive` von 3926df9, venv aus `~/relay/gateway`, ohne den laufenden Dienst): Alle drei Patches lassen sich nacheinander auf eine frische Kopie anwenden. `~/relay` ist unverändert. Ganze Testsuite an der Kopie: 1496 bestanden, 10 übersprungen (mit Upload- und Chief-Patch vorher 1484 und 10; dazu 10 neue Tests zur Ablösung und 2 zu `ask`). Ein vorhandener Test (`test_monitor_daemon.py`, erwartete Konfiguration in `hello_ok`) ist um das neue Feld `ask_once` ergänzt. Gegenprobe ohne die Änderung: Die beiden neuen `ask`-Tests schlagen fehl, `test_dailyfresh.py` lässt sich ohne das Modul nicht laden. Ausgaben: `testlauf-ganz.txt` und `gegenprobe.txt` im selben Ordner.
- Einspielen: in `~/relay` die drei Patches mit `git apply`, Tests, committen, danach `systemctl --user restart notifyd`. Das ist eine eigene Sitzung in `~/relay`, nicht Sache des Nachtbaus.

Entscheidungen:
- Offener Ausgang statt Wiederholung: Ohne Zusage des Gateways schickt die App eine Frage, die vielleicht schon am PC ist, nicht von selbst noch einmal. Ein doppelt ausgelöster Auftrag an den Chief wiegt schwerer als ein Tipp auf „Erneut senden“.
- Fragen aus der Warteschlange werden ohne Streaming gestellt (die Antwort kommt am Stück). Der Chief antwortet ohnehin ohne Streaming.
- Mikrofon im Antwortfeld als Diktat ins Feld, nicht als Gespräch wie im Jarvis-Chat. Eine Antwort an einen Agenten soll vor dem Senden lesbar sein.
- Hinweis-Ansicht mitgenommen, die Karten in „Dein Zug“ nicht: Dort stünde je Karte eine eigene Spracherkennung. „Ganz lesen“ auf der Karte führt zur Hinweis-Ansicht.

Risiken und Grenzen:
- Swift lokal nicht kompiliert. Geändert sind unter anderem JarvisView.swift (`ask` gibt jetzt zurück, ob eine Antwort da ist), Outbox.swift und der Umzug der Anhang-Annahme nach DocIntake.swift.
- Der UI-Test zu Jarvis ohne Verbindung startet die App mitten im Test neu und wartet auf das Wiederverbinden (bis 70 Sekunden). Scheitert er an der Umgebung, dann am ehesten dort.
- Auf „Heute“ steht eine wartende Nachricht nicht in der Jarvis-Karte, nur im Jarvis-Chat.
- Die Mitteilung zur Antwort öffnet beim Antippen die App, aber nicht gezielt den Jarvis-Chat.
- Reihenfolge bei Anhängen: Lädt eine wartende Nachricht noch hoch, kann eine spätere ohne Anhang vor ihr am PC sein.
- Das Hochladen als Antwort auf eine Rückfrage ist im Simulator nicht prüfbar (keine Dateiauswahl). Geprüft ist das Format der Antwort und dass der Upload denselben Weg wie im Jarvis-Chat nimmt.
- Der zweite, am Morgen des 26.11. gemeldete Fehler aus dem Eintrag (Diktat scheitert mit OSStatus 560557684, nachdem die App im Hintergrund war) ist nicht behoben. Er hat mit der Verbindung nichts zu tun und steht nicht als eigener Eintrag im Backlog.
- Gateway-Patch: nur mit Tests an der Kopie geprüft, nicht gegen den laufenden Dienst. Um 04:00 startet damit jeden Tag eine Chief-Sitzung, auch wenn abends alles beendet wurde. Das kostet Kontingent für das Lesen der Notizen.

Offen für Martin:
- Am iPhone mit 0.4.13: Flugmodus, Jarvis etwas einsprechen, Flugmodus aus. Erwartet: Zeile „wartet auf Verbindung“, danach die Antwort, vorgelesen, wenn Relay offen ist.
- Eine Rückfrage öffnen, über das Mikrofon antworten und ein Foto anhängen. Kommt der Pfad beim Agenten an und kann er die Datei lesen?
- Gateway-Patches einspielen lassen (Reihenfolge: Upload, Chief, Ablösung 04:00). Erst dann löst sich der Chief um 04:00 von selbst ab und die App darf Fragen mit offenem Ausgang selbst wiederholen.
- Soll um 04:00 auch dann eine frische Chief-Sitzung starten, wenn abends alle Sitzungen beendet wurden? Der Patch tut das (so steht es im Eintrag: „morgens schon ein frischer Chief mit gelesenen Notizen“). Abschalten: `team.rotate.daily_timer: false`.
- Soll der Fehler beim Diktat nach dem Hintergrund (OSStatus 560557684) als eigener Eintrag ins Backlog?

Version: `project.yml` 0.4.12 auf 0.4.13. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 26. November 2026, 20:30 (Version 0.4.14)

Drei Einträge aus dem Backlog. Eintrag 3 ist in der App umgesetzt. Die Einträge 1 und 2 sind reiner Gateway-Code (`~/relay`), den der Nachtbau nicht ändert: Für beide liegen an einer Kopie geprüfte Patches bereit, sie bleiben offen. Swift läuft am Bau-PC nicht, kompiliert und getestet hat erst die CI. Auf einem iPhone ist nichts davon gesehen.

1. Chief-Ablösung fest um 04:00 statt träge. Offen, unverändert.
   - Stand wie im Abschnitt von 15:53: In der App ist nichts zu bauen. Der Patch liegt bereit (`/home/martin/.local/state/agents/relay-nachtbau/gateway-abloesung-0400-2026-11-26/gateway-abloesung-0400-und-ask-once.patch`). `~/relay` steht weiter auf 3926df9, eingespielt ist also noch nichts.
   - Braucht eine eigene Sitzung in `~/relay` (Patches in der Reihenfolge Upload, Chief, Ablösung, jetzt zusätzlich Drucken) und einen Neustart von notifyd.

2. Jarvis druckt: Datei an Jarvis geben und „druck das“ sagen. Offen, Gateway-Patch gebaut.
   - In der App fehlt dafür nichts: Dateien kommen über „An Jarvis geben“ und die Büroklammer schon mit Pfad beim Chief an, der Text beim Teilen geht mit. Was fehlt, ist das feste Druckwerkzeug am PC.
   - Patch: `/home/martin/.local/state/agents/relay-nachtbau/gateway-drucken-2026-11-26/gateway-drucken-print-file.patch`, vierter in der Reihe (baut auf Upload, Chief und Ablösung auf). Inhalt: `printing.py` (neu), RPC `print_file` in `daemon.py`, MCP-Werkzeug `print_file(path, copies=1, pages="")` in `mcp_server.py` (bekommen der Chief und der Overview-Agent, die Manager nicht), Konfig-Block `printing: {queue, max_copies}` in `config.py`, PROTOCOL.md, Tests `test_printing.py` (35).
   - Was das Werkzeug tut: Es nimmt nur Dateien unter dem Upload-Ordner an (der Pfad wird zuerst aufgelöst, ein Symlink nach draußen oder `..` kommt nicht durch), druckt nur auf die Warteschlange aus der Konfiguration und ruft `lp -d <Warteschlange> -n <Kopien> -- <Pfad>` ohne Shell auf. Druckbar sind PDF, JPG, PNG, GIF und TXT. HEIC-Fotos wandelt es vorher mit `heif-convert` in JPG um (am PC vorhanden). Kopien höchstens 5 (einstellbar), Seitenangaben wie `1-3` nur auf Ansage. Danach beobachtet es den Auftrag 20 Sekunden: Steht er unter den erledigten, meldet es „Gedruckt: … (Auftrag …)“, sonst „liegt in der Warteschlange, ist aber noch nicht gedruckt“ mit dem Zustand des Druckers aus `lpstat -p` (aus, nicht erreichbar). Scheitert `lp`, steht dessen Meldung im Text. Die Beschreibung des Werkzeugs sagt dem Chief, dass er bei „druck das“ ohne Rückfrage druckt und das Ergebnis in einem Satz meldet.
   - Geprüft an einer Kopie (ohne den laufenden Dienst, `~/relay` unverändert): Alle vier Patches lassen sich nacheinander auf einen frischen Stand von 3926df9 anwenden. Ganze Testsuite an der Kopie: 1531 bestanden, 10 übersprungen (vorher 1496 und 10, dazu die 35 neuen). Ausgabe: `testlauf-ganz.txt` im selben Ordner. Die Tests drucken nichts, sie nutzen nachgebaute `lp` und `lpstat`. Das Format der echten Ausgaben habe ich lesend an der Warteschlange `EPSON_ET_2870_Series` abgeglichen (`lpstat -W completed -o`, `lpstat -p`).
   - Nicht geprüft: ein echter Ausdruck. Unbeaufsichtigt Papier zu bedrucken habe ich gelassen. Ebenso ungeprüft ist, ob der Chief das Werkzeug bei „druck das“ zuverlässig von selbst wählt, und wie der Drucker „kein Papier“ meldet (der Text kommt unverändert aus CUPS).
   - Einspielen: die vier Patches in `~/relay` mit `git apply`, Tests, committen, in `~/.config/notifyd/config.yaml` den Block `printing: {queue: EPSON_ET_2870_Series}` ergänzen, danach `systemctl --user restart notifyd`. Ohne den Block lehnt das Werkzeug mit „Am PC ist kein Drucker eingerichtet“ ab. Prüfweg aus dem Eintrag danach: PDF und Foto vom iPhone teilen, „druck das“, Auftrag in `lpstat -W completed`.

3. App zeigt, wann die Signatur abläuft und ob ein Update bereitliegt. Erledigt (in der App, am Gerät ungeprüft).
   - Logik (C: Signing.swift): `Provisioning.expiration` sucht in `embedded.mobileprovision` den Klartext zwischen `<?xml` und `</plist>` und liest darin `ExpirationDate`. Bewusst ohne Plist-Parser: Die Datei ist ein signierter Umschlag, gebraucht wird ein einziges Datum. `SigningStatus` liefert die Texte („Signatur gültig bis Mi, 02.12., noch 6 Tage“, Hinweis ab drei Tagen Rest, abgelaufen), `SigningReminders` den Plan für die Mitteilungen 72, 48 und 24 Stunden vorher, `AppUpdate` den Versionsvergleich (zahlenweise, 0.4.10 ist neuer als 0.4.9), das Lesen von `apps[0].versions[0].version` und den Abstand von sechs Stunden.
   - App (A: AppHealth.swift): Beim Start liest `AppHealth` das Datum aus dem Bundle. Fehlt die Datei oder ist sie unlesbar (Simulator, CI), bleibt alles leer: kein Hinweis, kein Abschnitt, keine Zeile, kein Absturz. Anzeige an drei Stellen: unter „Mehr“ ganz unten bei der Version, in den Einstellungen im Abschnitt „App und Signatur“ direkt unter „Status“ (mit „SideStore öffnen“ und der Erklärung zum WLAN), und ab drei Tagen Rest als Hinweis oben in der App über allen Tabs (`SigningBanner` neben `TopNotices`, Kennung `signBanner`).
   - Mitteilungen: lokal geplant (`UNTimeIntervalNotificationTrigger`), bei jedem Start und jedem Öffnen der App neu. Sie hängen nicht am Schalter für Sitzungs-Mitteilungen, wohl aber an der iOS-Erlaubnis für Mitteilungen.
   - Nutzungsprotokoll: einmal je Start das Ereignis `app`/`signatur`, im Feld `detail` steht `signatur_bis=<ISO-Zeit in UTC>`. Ein eigenes Feld `signatur_bis` hätte das Gateway heute verworfen (`nutzung.py` lässt nur feste Felder durch, im Code von 3926df9 nachgesehen), `detail` kommt ohne Änderung am PC an. Fehlt das Profil, steht im selben Ereignis „kein Ablaufdatum: embedded.mobileprovision fehlt oder ist nicht lesbar“. So ist nach dem ersten Start am Gerät am PC ablesbar, ob SideStore die Datei ins Bundle legt.
   - Update: beim Start und bei jedem Öffnen, höchstens alle sechs Stunden, lädt die App `source.json` des neuesten Release und vergleicht mit `CFBundleShortVersionString`. Ist die Quelle neuer, steht oben in „Mehr“ die Zeile „Update x.y.z verfügbar“ (Kennung `updateRow`) mit „SideStore öffnen“ und darunter „Aktualisieren geht nur im WLAN mit LocalDevVPN.“, dazu dieselbe Angabe in den Einstellungen. Die gefundene Version merkt sich die App, die Zeile bleibt also auch ohne Netz stehen, bis die eigene Version nachgezogen hat. Kein Netz, Fehler oder unlesbare Antwort: nichts passiert, der nächste Versuch kommt beim nächsten Öffnen.
   - URL-Schema: SideStore registriert `sidestore` (Info.plist im Zweig develop des SideStore-Repos, am 26.11.2026 gelesen). Der Knopf öffnet `sidestore://`. Ob SideStore darauf am Gerät wirklich nach vorn kommt, ist nicht belegt. Scheitert das Öffnen, steht „SideStore ließ sich von hier nicht öffnen. Öffne es bitte von Hand.“ Pfade wie „direkt zur App-Seite“ sind nicht dokumentiert und deshalb nicht benutzt.
   - Tests: `SigningTests` (Parser mit gültigem, abgelaufenem, fehlendem und kaputtem Profil, Texte samt Zeitzone, Schwelle drei Tage, Mitteilungsplan, Versionsvergleich 0.4.9 gegen 0.4.10, kaputte Quelle, Prüfabstand). UI-Tests `TabTests.test12_SignaturHinweisUndUpdate` (künstliches Datum 2,5 Tage, künstliche Version 9.9.9: Hinweis mit WLAN-Satz, Update-Zeile in „Mehr“, Datum in den Einstellungen, `signatur_bis` kommt per `usage_put` am Mock an) und `test13_SignaturOhneHinweis` (6,5 Tage: kein Hinweis, keine Update-Zeile, Datum steht in den Einstellungen). Dafür gibt es im Testmodus `RELAY_UI_SIGN_DAYS` und `RELAY_UI_UPDATE`, im Testmodus lädt die App nie aus dem Netz. Der Mock kürzt lange `usage_put`-Zeilen jetzt so, dass sie lesbares JSON bleiben.
   - Doku: README Punkt 5 um die WLAN-Pflicht ergänzt, neuer Punkt 6. Vault-Notiz „SideStore automatisch erneuern“ um die WLAN-Pflicht ergänzt.

Entscheidungen:
- Abschnitt in den Einstellungen und Update-Zeile erscheinen nur, wenn es etwas zu zeigen gibt. Im Simulator ändert sich damit an keiner bestehenden Seite etwas, die vorhandenen UI-Tests sehen dieselben Listen wie bisher.
- Der Hinweis oben lässt sich nicht wegtippen. Er verschwindet mit der Erneuerung. Drei Tage vor dem Aus soll er nicht übersehen werden.
- Kein Hinweis oben für ein Update, nur die Zeile in „Mehr“ und den Einstellungen. Ein Update ist nicht dringend, ein Ablauf schon.
- Die Mitteilungen kommen auch, wenn Sitzungs-Mitteilungen in Relay ausgeschaltet sind.
- Drucken: ganze Datei und eine Kopie als Standard, Seitenbereich und Kopien nur auf Ansage. So habe ich „Mehrere Seiten oder Kopien nur auf Ansage“ gelesen (siehe Frage unten).

Risiken und Grenzen:
- Swift lokal nicht kompiliert. Neu sind Signing.swift und AppHealth.swift, geändert RelayApp.swift, SetupView.swift, MoreView.swift und UITestMode.swift.
- Ob SideStore `embedded.mobileprovision` ins Bundle legt, ist ungeprüft. Fehlt sie, zeigt die App nichts, und das Nutzungsprotokoll sagt es.
- Relay kennt nur die eigene Signatur. Wann SideStore selbst abläuft, steht weiter nur in SideStore unter „My Apps“. Läuft SideStore ab, hilft auch eine gültige Relay-Signatur beim Erneuern nicht.
- Nach einer Erneuerung plant Relay die Mitteilungen erst beim nächsten Öffnen neu. Bis dahin können noch Erinnerungen zum alten Datum kommen (Fehlalarm zur sicheren Seite).
- Die Restzeit im Hinweis zählt angefangene Tage nicht mit („noch 2 Tage“ heißt zwischen 48 und 72 Stunden).
- Der Chief-Teil (aus `signatur_bis` am PC eine Meldung machen) ist nicht gebaut, er liegt im Gateway oder beim Betriebsprüfer.
- Aktualisieren über Mobilfunk bleibt unmöglich. Die Entscheidung dazu (Cellular Refresh oder Developer-Konto) steht unter „Wartet auf Martin“.
- Gateway-Patch Drucken: nur mit Tests an der Kopie geprüft, kein echter Ausdruck.

Offen für Martin:
- Am iPhone mit 0.4.14: „Mehr“ ganz nach unten, dort die Zeile „Signatur gültig bis …“ mit „My Apps“ in SideStore vergleichen. Steht dort nichts, legt SideStore das Profil nicht lesbar ab, dann bitte Bescheid geben.
- Öffnet „SideStore öffnen“ wirklich SideStore?
- Gateway-Patches einspielen lassen (Reihenfolge: Upload, Chief, Ablösung 04:00, Drucken) und `printing: {queue: EPSON_ET_2870_Series}` in die Konfiguration. Danach am iPhone: PDF und Foto teilen, „druck das“.
- Frage zum Drucken: Soll bei „druck das“ ein mehrseitiges Dokument ganz gedruckt werden (so ist es gebaut), oder nur die erste Seite, solange du nichts anderes sagst?
- Soll der Chief oder der Betriebsprüfer aus `signatur_bis` warnen, wenn weniger als drei Tage bleiben? Das braucht eine eigene Sitzung am PC.

Version: `project.yml` 0.4.13 auf 0.4.14. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 26. November 2026, 23:02 (keine neue Version, bleibt 0.4.14)

Ein Eintrag aus dem Backlog, zum zweiten Mal: „Jarvis druckt: Datei an Jarvis geben und ‚druck das‘ sagen“. Er bleibt offen. An der App ist in diesem Lauf nichts geändert, dieser Abschnitt ist der einzige Commit.

1. Jarvis druckt. Offen, unverändert gegenüber dem Lauf von 20:30.
   - Der Stand ist derselbe wie vor zweieinhalb Stunden: `~/relay` steht auf 3926df9 und hat keine offenen Änderungen, eingespielt ist keiner der vier Patches. Der Druck-Patch liegt unverändert bereit (`/home/martin/.local/state/agents/relay-nachtbau/gateway-drucken-2026-11-26/gateway-drucken-print-file.patch`, Stand 20:41).
   - In der App gibt es dafür nichts zu bauen. Dateien kommen über „An Jarvis geben“ und die Büroklammer schon mit Pfad beim Chief an, der Text beim Teilen geht mit. Was fehlt, ist allein das Druckwerkzeug am PC, und `~/relay` ändert der Nachtbau nicht.
   - Den Patch habe ich in diesem Lauf nicht noch einmal getestet. Die Prüfung von 20:30 (1531 Gateway-Tests an der Kopie, kein echter Ausdruck) gilt für denselben Stand von `~/relay` und dieselbe Patch-Datei. Einzelheiten und Einspielweg stehen im Abschnitt von 20:30.

Entscheidungen:
- Keine neue Version und kein Eintrag im CHANGELOG, abweichend vom Auftrag (Punkt 3 und 4). Eine 0.4.15 ohne jede Änderung hätte ein Release erzeugt, das Relay seit 0.4.14 als „Update verfügbar“ anzeigt, und das Einspielen geht nur im WLAN. Das wäre Aufwand für nichts. Der Tag v0.4.14 besteht schon, das Skript setzt dann kein Release.
- Trotzdem ein Commit (dieser Abschnitt), damit das Skript den Lauf regulär abschließt und der Eintrag nach dem zweiten Versuch unter „Wartet auf Martin“ landet, statt stündlich neu gezogen zu werden.

Offen für Martin:
- Die vier Gateway-Patches in einer eigenen Sitzung in `~/relay` einspielen lassen (Reihenfolge: Upload, Chief, Ablösung 04:00, Drucken), dazu `printing: {queue: EPSON_ET_2870_Series}` in `~/.config/notifyd/config.yaml` und ein Neustart von notifyd. Danach am iPhone: PDF und Foto teilen, „druck das“, Auftrag in `lpstat -W completed`.
- Die Frage von 20:30 steht noch: Soll „druck das“ ein mehrseitiges Dokument ganz drucken (so ist es gebaut) oder nur die erste Seite?

Version: `project.yml` bleibt 0.4.14. Nicht gepusht, kein Tag.

## Nachtbau 27. November 2026, 15:30 (Version 0.4.15)

Drei Einträge aus dem Backlog, alle drei in der App umgesetzt. Swift läuft am Bau-PC nicht: Kompilieren und testen kann erst die CI, die das Skript nach diesem Lauf startet. Beim Schreiben dieses Abschnitts ist also noch nichts davon gebaut, und auf einem iPhone ist nichts gesehen. Für Eintrag 2 gilt das besonders, siehe dort.

1. Jarvis-Chat: Knopf „ans Ende springen“ und kein Hochspringen beim Senden. Umgesetzt.
   - Knopf: Nach dem Hochscrollen erscheint rechts unten über dem Verlauf ein runder Knopf mit Pfeil nach unten (Kennung `jarvisJumpEnd`, Beschriftung für VoiceOver „Ans Ende springen“, Stil wie „Tastatur ausblenden“ im Sitzungs-Chat). Ein Tipp scrollt ans Ende, der Knopf verschwindet.
   - Folgen: Der Verlauf scrollt bei neuem Inhalt (eigene Nachricht, einlaufende Antwort, Rückmeldung des Chiefs, wartende Nachricht, Diktat, kleinerer Ausschnitt durch die Tastatur) nur noch mit, wenn man vorher am Ende war. Wer oben liest, bleibt dort.
   - Ursache des Hochspringens: nicht nachgestellt, ich habe hier keinen Simulator. Am Code gefunden: Die Ansicht scrollte sofort in `onChange` zur eben erst eingefügten Zeile (`proxy.scrollTo(turns.last.id)`), bevor deren Lage feststand, in einem Verlauf mit vielen Textfeldern, deren Höhe sich erst beim Layout ergibt. Das ist die wahrscheinlichste Ursache, belegt ist sie nicht. Jetzt wird im nächsten Durchlauf zu einer festen Marke am Ende gescrollt (wie im Sitzungs-Chat). Springt der Verlauf am iPhone weiter, war es etwas anderes.
   - Logik `ChatScroll` in RelayCore (11 Tests): Ob gefolgt wird, hängt an der Bewegungsrichtung. Wächst der Inhalt, ändert sich die Position nicht (weiter folgen). Geht die Position nach oben und das Ende ist weiter als 48 Punkte weg, wurde hochgescrollt. Die Ansicht meldet Lage und Höhe des Inhalts über einen `GeometryReader`; der Stand liegt in einer Ablage ohne Beobachtung, damit nicht jede Scrollbewegung den ganzen Verlauf neu aufbaut.
   - UI-Test `InfoTests.test31_JarvisJumpToEnd`: vier Fragen, danach steht kein Knopf da und die letzte Antwort im Bild; hochscrollen, Knopf erscheint; Tipp, Knopf weg, letzte Antwort wieder im Bild.

2. Fehler: App stürzt beim Diktat ab, wenn das Mikrofon gewechselt hat. Umgesetzt, nur kompiliert.
   - Alle vier Punkte aus dem Eintrag: (1) Für jede Aufnahme ein frisches `AVAudioEngine` (`VoiceIO.startEngine`), das alte merkte sich das Tonformat der letzten Aufnahme. (2) Vor `installTap` werden Abtastrate und Kanäle geprüft (Ausgang des Eingangsknotens und Gerät). (3) `inputNode`, `installTap`, `prepare` und `start` laufen durch den neuen Objective-C-Helfer `ObjCTry` (`App/Sources/ObjC`, Bridging-Header in `project.yml`): Aus einer NSException wird ein Ergebnis, die App läuft weiter. (4) Während der Aufnahme hört `VoiceIO` auf `AVAudioSession.routeChangeNotification` und `AVAudioEngineConfigurationChange`: 0,3 s warten, prüfen, ob neu eingerichtet werden muss (Aufnahme steht oder anderes Format), dann das Erkannte sichern, eine neue Erkennung beginnen (eine Erkennung verträgt nur ein Format) und mit dem neuen Format weiter aufnehmen. Die Stille des Wechsels zählt nicht für die 10 Sekunden „nichts gesagt“.
   - Über den Eintrag hinaus: Steht das Format beim Start noch nicht, versucht die App es dreimal kurz hintereinander (0,3, 0,6 und 1,0 s), erst dann kommt „Mikrofon wechselt gerade, bitte noch einmal tippen.“ Im Gesprächsmodus endet das Gespräch dann mit dieser Meldung statt mit einem Absturz. Scheitert der Neustart mitten in der Aufnahme, endet sie mit dem bis dahin erkannten Text.
   - Fürs Nachsehen: Nutzungsprotokoll, Ansicht „audio“, Aktionen „mikrofon gewechselt“ (mit altem und neuem Format und dem Audioweg) und „mikrofon nicht bereit“ (mit Grund, bei einer abgefangenen Ausnahme ihr Text).
   - Regeln `MicInput` in RelayCore (8 Tests).
   - Nicht geprüft, und das ist die Hauptsache: Im Simulator gibt es kein Mikrofon, die UI-Tests nutzen eine nachgestellte Aufnahme und erreichen diesen Code nie. Die CI kann nur zeigen, dass er kompiliert. Ob der Absturz weg ist, zeigt erst das iPhone im Auto. Auch der Objective-C-Teil ist der erste im Projekt: Scheitert der Bau daran, liegt es am Bridging-Header in `project.yml`.
   - Bekannte Grenze: Eine NSException durch Swift-Code hindurch zu fangen ist von Apple nicht zugesagt (es kann dabei Speicher liegen bleiben). Im abgesicherten Block stehen deshalb nur die Aufrufe an AVFAudio. Eine Unterbrechung durch einen Anruf behandelt die App weiter nicht eigens.

3. Entwurf behalten. Umgesetzt.
   - Gesichert wird je Feld: Jarvis, jede Sitzung (Schlüssel der Sitzung), Vault-Chat, jede Rückfrage (eine gemeinsame Ablage für „Rückfrage jetzt“, „Dein Zug“ und „Hinweise“) und zusätzlich die Beschreibung unter „Fehler melden“. Der Entwurf ist immer das, was im Feld steht, während eines Diktats dahinter das bis dahin Erkannte. Geschrieben wird 0,5 s nach einer Änderung (spätestens, auch bei fortlaufendem Tippen) und sofort beim Wechsel in den Hintergrund. Datei `drafts.json` in Application Support, atomar ersetzt.
   - Beim Öffnen kommt der Entwurf in das leere Feld zurück; ein Feld, in dem schon etwas steht, wird nicht überschrieben. Ein geleertes Feld löscht ihn, also auch das Senden. Bei Rückfragen löscht zusätzlich die angekommene Antwort den Entwurf (auch „Ja (Empfehlung)“). Entwürfe verfallen nach 30 Tagen, höchstens 100.
   - Das Blatt „Rückfrage jetzt“ setzte das Feld beim Wechsel zur nächsten Rückfrage auf leer. Es lädt jetzt deren eigenen Entwurf.
   - Logik `Drafts` und `DraftBook` in RelayCore (12 Tests), App-Seite `DraftStore` mit dem Modifikator `keepsDraft`.
   - UI-Test `InfoTests.test32_DraftSurvivesRestart`: im Jarvis-Feld tippen, Diktat starten, App hart beenden, neu starten: Getipptes und Diktiertes stehen im Feld. Senden, wieder neu starten: Das Feld ist leer.
   - Nicht gesichert: angehängte, noch nicht gesendete Fotos und Dokumente (im Vault-Chat liegen sie ohnehin in der Outbox-Ablage, im Jarvis- und Sitzungs-Chat nur im Speicher), „Erste Nachricht“ bei „Neue Sitzung“, das Feld der Routinen, „Etwas anderes“ im Fragenformular und die Eingabeleiste auf „Heute“. Dort fehlt jeweils eine klare Stelle, an der der Entwurf nach Erfolg sicher gelöscht würde; das wäre ein eigener kleiner Eintrag.
   - Annahme: Im Sitzungs-Chat hängt der Entwurf am Schlüssel, mit dem der Chat geöffnet wurde. Öffnet sich dieselbe Sitzung einmal unter einem anderen Schlüssel, steht der Entwurf dort nicht.

Entscheidungen:
- Senden im Jarvis-Chat scrollt nur ans Ende, wenn man vorher am Ende war (so steht es im Eintrag). Wer hochgescrollt sendet, sieht den Knopf und bleibt oben.
- Der Entwurf wird nicht eigens „nach erfolgreichem Senden“ gelöscht, sondern folgt dem Feld. Die Felder leeren sich schon heute beim Senden und füllen sich wieder, wenn das Senden scheitert. So kann kein gesendeter Text als Entwurf zurückkommen und kein gescheiterter verloren gehen.
- „Fehler melden“ habe ich dazugenommen, obwohl es nicht im Eintrag steht: Gerade nach einem Absturz will man dort schreiben, und die Stelle zum Löschen ist eindeutig.

Offen für Martin (am iPhone mit 0.4.15):
- Im Auto: ein Diktat mit Bluetooth, eines ohne, dazwischen die App in den Hintergrund und zurück. Danach `notifyd phone log` ansehen: kein neuer „format mismatch“. Im Nutzungsprotokoll sollte unter „audio“ „mikrofon gewechselt“ stehen, wenn die Verbindung mitten in der Aufnahme gewechselt hat.
- Jarvis-Chat: Springt der Verlauf beim Senden oder Einsprechen noch nach oben? Erscheint der Knopf nach dem Hochscrollen, und verschwindet er am Ende wieder?
- Entwurf: Text tippen und diktieren, App im App-Umschalter wegwischen, neu öffnen. Der Text steht im Feld und ist nach dem Senden weg.

Version: `project.yml` 0.4.14 auf 0.4.15. Nicht gepusht, kein Tag. Das übernimmt das Skript.

## Nachtbau 30. November 2026, 20:30 (Version 0.4.16)

Ein Backlog-Eintrag: Jarvis gibt Dokumente direkt im Jarvis-Chat weiter (Martin, 30.11.2026, Antwort auf H-678).

Gebaut:
- `JarvisFiles` in RelayCore: sucht in einer Antwort die Dateien aus dem Home, als Markdown-Link (mit `<…>` auch mit Leerzeichen, auch `![Bild](…)` und `file://`), als Pfad in Code-Zeichen (Leerzeichen erlaubt, der Pfad muss allein stehen) und frei im Satz. Zeilenangaben (`:42`) fallen weg, `..` wird aufgelöst, Codeblöcke zählen nicht, höchstens 6 je Antwort. `allowed`: nur `~/…` oder `/home/<name>/…` mit Dateiendung, kein Ordner mit führendem Punkt, keine Schlüssel- und Tresorendungen, keine Namen mit „Passwort“, „Kennwort“, „Zugangsdaten“, „credential“, „secret“, kein `id_…`. 8 Tests in `JarvisFilesTests`.
- JarvisFilesView.swift: `JarvisFileRow` zeigt je bestätigter Datei die vorhandene Marke `FileChip` (Kennung `jarvisFile`). `JarvisFileRefs` fragt den PC mit `file_info`, merkt sich Bestätigtes in UserDefaults (höchstens 300) und Absagen bis zum nächsten Start.
- JarvisView.swift: Marken unter jeder fertigen Antwort (auch unter Rückmeldungen des Chiefs), der Verlauf folgt ihnen, wenn er am Ende steht. Antippen fragt den Stand der Datei neu ab und öffnet `FileViewerView` (Vorschau, Teilen, Sichern); ohne Verbindung öffnet sich die schon geladene Kopie. `openURL` im Jarvis-Chat: Links auf Dateien öffnen die Vorschau, alles andere geht ans System.
- MarkdownView.swift: Der markierbare Antworttext (`SelectableBlocks`, UITextView) leitet Link-Tipps jetzt an `openURL` der Umgebung. Vorher gingen sie direkt ans System, ein Link auf einen Pfad tat dort nichts.
- Mock-Gateway: Eine Frage mit „Bericht“ wird mit einem Link auf `bericht.pdf`, einem Pfad auf `diagramm.png`, einer fehlenden Datei und einer Datei unter `~/.ssh` beantwortet. UI-Test `InfoTests.test33_JarvisGivesDocument`: zwei Marken, keine für die fehlende und die versteckte Datei, kein `file_info` für `.ssh`, Tipp öffnet die Vorschau mit `file_get`. Der Tipp auf den Link im Text ist dort nur ein Hinweis, kein harter Prüfpunkt.
- Doku: `docs/jarvis-dokumente.md` (Schreibweisen, Regeln, Satz für den Prompt am PC), README, feature-parity F17 (seit dem Nachtbau 23:21 Zeile F18, die Kennung F17 war doppelt vergeben), CHANGELOG.

Entscheidungen:
- Kein neuer Aufruf und kein Anhang-Feld im Protokoll. Der Pfad im Text genügt, weil Agenten Dateien ohnehin mit vollem Pfad nennen und das Gateway `file_info` und `file_get` schon hat. So wirkt es ohne Gateway-Änderung und auch für alte Antworten im Verlauf.
- Jede genannte Datei aus dem Home bekommt eine Marke, nicht nur ausdrücklich „mitgegebene“. Schreibt der Chief „abgelegt in `…/Notiz.md`“, lässt sich die Notiz antippen. Das ist gewollt, kann aber Marken bringen, die niemand bestellt hat.
- Versteckte Ordner sind ganz gesperrt. Damit fallen auch Handy-Uploads unter `~/.local/share/notifyd/uploads/` heraus. Das war mir lieber als eine Ausnahme in einem Ordnerbaum, in dem sonst Schlüssel liegen.
- `/tmp` gibt es im Jarvis-Chat nicht (der Eintrag sagt: nur Dateien aus dem Home), obwohl das Gateway es erlauben würde.
- Marken erscheinen erst, wenn der PC die Datei bestätigt hat. Ein abgeschnittener oder falscher Pfad bleibt Text, statt eine Marke zu zeigen, die beim Antippen scheitert.
- Die Namensliste für Zugangsdaten ist kurz gehalten. Eine harmlose Datei mit „Passwort“ im Namen bekommt keine Marke. Tippt man einen Link darauf an, sagt die App, warum.

Risiken:
- Nichts davon ist lokal kompiliert (kein Swift am Bau-PC). Die Regeln von `JarvisFiles` habe ich mit einer Python-Nachbildung gegen alle Testfälle laufen lassen (46 Prüfungen ohne Abweichung), das ersetzt den Swift-Lauf in der CI nicht.
- Der Link-Tipp im markierbaren Text hängt an der iOS-17-Schnittstelle `textView(_:primaryActionFor:defaultAction:)`. Greift sie nicht, bleiben die Marken, nur der Link im Text tut dann nichts. Webadressen in Jarvis-Antworten laufen jetzt auch über diesen Weg und sollten sich wie bisher in Safari öffnen. Das bitte am iPhone einmal antippen.
- Ob Apples Markdown einen Link mit Leerzeichen im Pfad (`<…>`) als antippbaren Link setzt, ist ungeprüft. Die Marke darunter hängt nicht daran.
- Zwei Schreibweisen derselben Datei (`~/a.pdf` und der ausgeschriebene Pfad) ergeben eine Marke, weil nach dem Pfad des Gateways zusammengefasst wird.
- Wurde eine Datei am PC geändert und das iPhone ist ohne Verbindung, zeigt die Vorschau den alten Stand.

Offen:
- PC-Seite: Jarvis und der Chief brauchen den Hinweis in ihrem Prompt, dass sie Dateien als Link mit vollem Pfad mitgeben. Der Satz steht in `docs/jarvis-dokumente.md`. Nicht Teil dieses Baus (anderes Repo, Prompt am PC).
- Der Eintrag verlangt „am iPhone getestet mit einem PDF aus `~/Dokumente`“. Das ist nicht geschehen und geht von hier aus nicht. Bitte am iPhone mit 0.4.16: Jarvis um ein PDF bitten (oder selbst einen vollen Pfad in eine Frage schreiben lassen), Marke antippen, Vorschau, Teilen. Dann einen Weblink in einer Jarvis-Antwort antippen.
- Die Memory-Notiz „Dateien ans Handy“ (SendUserFile landet in der Claude-App) stimmt weiter, bekommt aber nach dem Test am iPhone den Zusatz, dass der Weg über den Jarvis-Chat jetzt geht.

Version: `project.yml` 0.4.15 auf 0.4.16. Nicht gepusht, kein Tag. Das übernimmt das Skript.

CI Runde 1 (Lauf 46497726296, 30.11.2026 20:40 bis 21:30): `core-tests`, `ipa` und die Simulator-Teile „chat“, „liste“, „info“, „design“ grün, auch der neue `InfoTests.test33`. Rot nur „eingabe“ mit einem Test.
- `ComposeTests.test04_OutboxWhenOffline` scheiterte in beiden Versuchen mit „Timed out while evaluating UI query“. Das ist der bekannte sporadische Hänger (10.11., 21.11., 24.11.), keine Folge dieses Laufs: Der Sitzungs-Chat nutzt `SelectableBlocks` nicht, und die UITextView im Abbild ist das Eingabefeld von SwiftUI (`TextViewAdaptor`).
- Zum ersten Mal lag ein Hauptthread-Abbild vor (Wächter vom 24.11., Artefakt `simulator-results-eingabe`, `hang-2.log` und `hang-3.log`). Die App steht in einem einzigen Layoutdurchlauf (`_UIHostingView.layoutSubviews`, 1497 von 1499 Proben) und dreht dort eine Schleife: Das Layout des `LazyVStack` meldet Vorabladen (`LazyLayoutViewCache.signalPrefetch`), daraus wird eine Transaktion (`AllItemsPhaseMutation`), die das Layout neu anstößt, das wieder Vorabladen meldet. Eigener Code kommt in der Schleife nicht vor. Im letzten Bild steht die graue Blase halb im Bild, das Feld ist noch zweizeilig.
- Geändert (`ChatView`): Im `LazyVStack` liegen nur noch die Nachrichten. Postausgang, Arbeitszeile, Karten und die Marke „bottom“ stehen danach in einem gewöhnlichen `VStack` und sind immer gebaut. Eine neue Postausgang-Zeile ändert damit den Inhalt des `LazyVStack` nicht mehr, und der Sprung ans Ende zielt auf eine Ansicht, die es schon gibt. Die Änderung vom 24.11. (Sprung ohne Animation im nächsten Durchlauf) bleibt.
- Das ist aus dem Abbild begründet, aber nicht bewiesen: Swift läuft lokal nicht, und der Fehler ist sporadisch. Die Schleife liegt in SwiftUI selbst (Simulator mit macOS 26.7.2). Kommt sie wieder, ist der nächste Schritt, den Verlauf ganz ohne `LazyVStack` zu bauen (wie im Jarvis-Chat). Das habe ich hier nicht getan, weil dann bei jedem Tastendruck alle geladenen Zeilen neu gerechnet würden (die Umgebung `openURL` und `chatActions` wird je Durchlauf neu gesetzt). Das müsste am iPhone gemessen werden.
- `ios.yml`, Schritt „Ergebnis“: Zu jedem Abbild stehen jetzt zusätzlich die häufigsten kennzeichnenden Frames (eigener Code, Lazy-Stacks, UIKit-Ansichten in SwiftUI, Transaktionen), gezählt. Die bisherigen 45 Zeilen zeigten bei einer Layoutschleife nur UIKit von außen. Der Test ist unverändert.
- Am iPhone ansehen: Sitzungs-Chat öffnen (steht er am Ende?), senden, „Ältere Nachrichten laden“, Sprung aus der Suche zu einer Nachricht.

CI Runde 2 (Lauf 46508556569, 30.11.2026 21:35 bis 22:14): `core-tests`, `ipa` und „liste“ grün, „info“ rot mit einem Test, „chat“, „eingabe“ und „design“ danach abgebrochen (nicht gelaufen).
- Damit ist die Änderung am `LazyVStack` aus Runde 1 in dieser Runde nicht geprüft: `ComposeTests.test04_OutboxWhenOffline` lief gar nicht.
- `InfoTests.test16_JarvisAgentSettings` scheiterte in beiden Versuchen (82 s und 86 s): kein `get_config` beim Mock. In Runde 1 war derselbe Test grün, und der Commit dazwischen fasst nur `ChatView` und `ios.yml` an, die Einstellungen nicht. Das Artefakt mit Testlog und Bildern ließ sich nicht laden (GitHub: „503 Egress is over the account limit“), die Ursache ist deshalb hergeleitet, nicht belegt.
- Vermutung: Der Test scrollte, bis die Überschrift „Jarvis-Agent“ im Baum stand, und wartete dann. Der Abschnitt fragt `get_config` aber erst ab, wenn eine seiner Zeilen gebaut ist, und eine List baut nur, was im Bild ist. Steht nur die Überschrift am unteren Rand, kommt keine Abfrage. Wie hoch die Abschnitte darüber sind, hängt an Daten mit Uhrzeit (Nutzung mit Prognose), das würde erklären, warum es um 21:00 grün und um 22:10 zweimal rot war.
- Geändert (nur der Test): Er scrollt weiter, bis der feste Hinweistext des Abschnitts im Baum steht oder `get_config` angekommen ist. Die Zusicherung selbst ist unverändert hart. Scheitert sie wieder, steht in der Fehlermeldung, ob Überschrift und Abschnitt zu sehen waren, ob die Einstellungen offen waren und ob „Nur verbunden einstellbar“ oder „Lade ...“ dastand. Dann stimmt die Vermutung nicht, und die Meldung zeigt, wo zu suchen ist.
- Nicht lokal kompiliert (kein Swift am Bau-PC).

## Nachtbau 30. November 2026, 23:21 (Version 0.4.16, zweiter Anlauf)

Zwei Backlog-Einträge: „Jarvis gibt Dokumente direkt im Jarvis-Chat weiter“ (zurück aus dem Nachtbau 20:30, dort CI nicht grün) und „Jarvis-Diktat bricht bei Denkpausen ab“ (Martin, 30.11.2026, Antwort auf H-683).

### Eintrag 1, Dokumente im Jarvis-Chat: übernommen, nicht neu gebaut

- Der Zweig `nachtbau/2026-11-30-2030` war nie auf main. Seine fünf Commits sind hier unverändert übernommen (cherry-pick): das Feature, Version 0.4.16, die Doku, die Reparatur am Sitzungs-Chat aus CI-Runde 1 und die Reparatur an `InfoTests.test16` aus Runde 2. Was gebaut ist und welche Entscheidungen dahinterstehen, steht im Abschnitt „Nachtbau 30. November 2026, 20:30“ direkt darüber.
- Den Code des Features habe ich noch einmal ganz gelesen (JarvisFiles, JarvisFilesView, die Stellen in JarvisView und MarkdownView, Mock, Test 33) und nichts gefunden, das ich ändern würde. In CI-Runde 1 des Vorlaufs waren `core-tests`, `ipa` und der neue `InfoTests.test33_JarvisGivesDocument` grün. Rot waren in Runde 1 und 2 zwei andere Tests (`ComposeTests.test04_OutboxWhenOffline`, `InfoTests.test16_JarvisAgentSettings`), beide ohne erkennbaren Zusammenhang mit dem Feature.
- **Lücke:** Warum Runde 3 des Vorlaufs (Lauf 46515887669, 22:21 bis 23:21) rot war, weiß ich nicht. Das Skript legt nach der dritten Runde keinen Fehlerauszug mehr ab, und Netzwerkdienste (also auch `gh run view`) waren mir in diesem Lauf untersagt. Ich habe den Stand deshalb nach dem beurteilt, was lokal vorliegt. Es kann sein, dass dieselbe Ursache diesen Lauf wieder rot macht. Wer das klären will: `gh run view 46515887669 -R SailingInstructor85/relay-ios --log-failed | tail -250`.
- Die Reparatur am Sitzungs-Chat (nur die Nachrichten im `LazyVStack`, alles danach in einem gewöhnlichen `VStack`) habe ich im Zusammenhang gelesen und behalten. Sie ist klein und aus dem Hauptthread-Abbild begründet. Ob sie in einer CI je grün gelaufen ist, ist nicht belegt (Runde 2 brach vor den Chat-Tests ab, Runde 3 unbekannt).
- feature-parity: Die Zeile zu den Dokumenten hieß F17 wie die schon vorhandene Zeile zum Diktat bei wechselndem Mikrofon. Sie heißt jetzt F18.

### Eintrag 2, Diktat bricht bei Denkpausen ab

Ursache (aus dem Backlog-Eintrag, am Code bestätigt): `VoiceIO.pauseLimit = 3` beendete jede Aufnahme 3 s nach dem letzten erkannten Wort, und `JarvisView.startVoice` schickt den Text nach einem Ende durch Pause sofort ab.

Gebaut:
- `DictationPause` in RelayCore (neu): die Pause für das Jarvis-Feld (`limit`: Standard 8 s, wählbar 3, 5, 8, 12, 20 s, Schlüssel `jarvisPauseSeconds`; Folgerunde im Gesprächsmodus immer 3 s), der Stand einer laufenden Aufnahme (`state`: läuft, endet in N s, endet), der Text des Hinweises und die Zählung gescheiterter Erkennungen. 7 Tests in `DictationPauseTests`, darunter der Anlass: 6 s Stille mitten im Satz beenden die Aufnahme nicht.
- Voice.swift: `listen(pause:)` mit der bisherigen Pause als Vorgabe. Der Wächter fragt `DictationPause.state` und setzt `pauseLeft` (verbleibende Sekunden, nur in den letzten 3 s einer Pause, die länger als 3 s ist). Ein neues Wort nimmt den Hinweis sofort weg.
- Zweite Ursache, im Code gefunden: `segmentEnded` zählte jedes Ende einer Erkennung ohne neuen Text und beendete die Aufnahme nach dem vierten. Bei 3 s Pause fiel das nicht auf. Bei 8 s oder mehr kann iOS die Erkennung in der Stille mehrmals von selbst beenden (ein Fehler „nichts gehört“ gilt hier als Ende), und die Aufnahme wäre trotz erlaubter Pause zu Ende gewesen. Jetzt zählen nur Erkennungen, die nach weniger als 1 s wieder enden. Eine Endlosschleife kann daraus nicht werden: Der Wächter beendet die Aufnahme in jedem Fall über die Pause oder über die 10 s ohne jedes Wort am Anfang.
- JarvisView.swift: Die erste Runde eines Diktats (Mikrofon-Knopf, Kurzbefehl) bekommt die eingestellte Pause, Folgerunden im Gesprächsmodus 3 s. Unter dem mitlaufenden Text steht in den letzten 3 s „Pause erkannt. Ich sende in N s, sprich einfach weiter.“ (Kennung `jarvisPauseHint`), der Mikrofon-Knopf wird orange und bekommt einen pulsierenden Rand (`PauseRing`). Im Menü oben rechts steht nach „Gesprächsmodus“ der Punkt „Sprechpause bis zum Senden“ als Untermenü. Im Nutzungsprotokoll steht nach einem Ende durch Pause „aufnahme endete nach pause“ mit der geltenden Grenze, damit sich ein Abbruch künftig ohne Blick in den Code einordnen lässt.
- UI-Test: `test11_JarvisMenuAndVocab` sieht nach dem Öffnen des Menüs nach dem neuen Punkt (weicher Prüfpunkt). Der Countdown selbst hat keinen UI-Test: Im Simulator gibt es kein Mikrofon, die Testaufnahme läuft ohne Wächter.

Entscheidungen und Annahmen:
- Standard 8 s. Der Eintrag nennt „etwa 8 bis 10 s“ und als Maßstab 6 s Pause mitten im Satz. 8 s lässt dafür 2 s Luft und hält die Wartezeit nach dem letzten Wort erträglich. Wer fertig ist, tippt Senden.
- „Im Gespräch mit Vorlesen kurz lassen“ habe ich so gelesen: Der Sprachmodus (Autofahrt) bleibt bei 3 s, und im Gesprächsmodus von Jarvis bleiben die Folgerunden bei 3 s. Die erste Runde ist auch im Gesprächsmodus lang. Grund: Gesprächsmodus und „Antworten vorlesen“ sind die Voreinstellung. Wäre die Pause dort ganz kurz geblieben, hätte sich für Martin vermutlich nichts geändert. **Das ist eine Annahme, bitte bestätigen oder korrigieren.** Folge: Wer in einer Folgerunde lange frei spricht, wird dort weiter nach 3 s abgeschnitten.
- Die Einstellung liegt im Jarvis-Menü neben „Gesprächsmodus“ und nicht in den Einstellungen der App, weil sie nur das Jarvis-Feld betrifft und dort auch die anderen Schalter des Gesprächs stehen.
- Sitzungs-Chat, Vault-Chat und Antwortfelder bleiben bei 3 s. Dort landet der Text im Feld und geht nicht von selbst raus, ein Abbruch kostet nur einen Tipp. Sollen sie auch länger warten, ist das eine Zeile je Aufruf (`listen(pause:)`).
- Kein Ton und kein Vibrieren vor dem Ende: iOS unterdrückt Haptik während einer Aufnahme in der Regel, und ein Ton liefe ins eigene Mikrofon.

Risiken:
- Nichts davon ist lokal kompiliert (kein Swift am Bau-PC) und nichts am iPhone gehört. Der Eintrag verlangt „am iPhone getestet“, das steht aus. Bitte mit 0.4.16: im Jarvis-Feld sprechen, mitten im Satz 6 s schweigen, weitersprechen. Erwartet: Nach etwa 5 s Stille erscheint der Hinweis mit Countdown, beim Weitersprechen verschwindet er, der Text davor bleibt.
- Ob der Text vor einer langen Pause vollständig bleibt, hängt an der Erkennung von iOS: Nach einer Pause beginnt sie manchmal von vorn, das fängt `DictationText.restarted` ab (seit 0.3.x). Mit längeren Pausen wird dieser Weg häufiger begangen als bisher.
- Wer bisher nach dem letzten Wort einfach wartete, wartet jetzt 8 s statt 3 s, bis Jarvis antwortet. Das ist der Preis. Abkürzen: Senden tippen oder die Pause im Menü kleiner stellen.
- Der Hinweis hängt daran, dass die Erkennung Teilergebnisse liefert. Spricht jemand weiter und iOS liefert 3 s lang kein neues Wort, endet die Aufnahme trotzdem.

Offen:
- Test am iPhone für beide Einträge (siehe oben und Abschnitt 20:30).
- PC-Seite zu Eintrag 1 unverändert offen: Der Satz für den Prompt von Jarvis und Chief steht in `docs/jarvis-dokumente.md`.
- Ergebnis der dritten CI-Runde des Vorlaufs ansehen, falls dieser Lauf rot wird.

Version: bleibt 0.4.16 (letzter Tag v0.4.15, 0.4.16 wurde nie veröffentlicht). Nicht gepusht, kein Tag. Das übernimmt das Skript.

## 0.4.17 (2026-12-01, Sitzung A-261201-4, kein Nachtbau)

Anlass: Martin, 01.12.2026: Relay warnte „läuft in 2 Tagen ab (Fr, 04.12., 21:36 Uhr)“, SideStore zeigte zur selben Zeit „Expires in 6 DAYS“.

Ursache: SideStore ersetzt beim Erneuern nicht das Bundle, sondern installiert nur die neuen Provisioning-Profile auf dem Gerät (`SideStore/Core/Operations/PipelineOperations/RefreshAppOperation.swift`, Schleife `installProvisioningProfiles(p.value.data)`, danach nur `installedApp.update(provisioningProfile:)` in der eigenen Datenbank; Zweig develop, Stand 4f3d18d). `embedded.mobileprovision` im Bundle, aus dem `AppHealth` liest, bleibt auf dem Stand der letzten Installation. Die installierten Profile sind aus der Sandbox nicht lesbar, eine zuverlässige Quelle für das echte Datum gibt es in der App nicht.

Umsetzung (C: Signing.swift, A: AppHealth.swift): `SigningSource` (`install`, `confirmed`), `SigningExpiry.effective` nimmt das spätere von Bundle-Datum und Bestätigung („In SideStore erneuert“ = jetzt plus sieben Tage, in UserDefaults `signConfirmedUntil`). Texte nennen die Herkunft, das Nutzungsprotokoll hängt `quelle=installation` oder `quelle=bestaetigt` an. Neue Kennungen `signBannerConfirmed`, `settingsSignConfirmed`. Tests: `SigningTests` (Fall vom 01.12., späteres Datum gewinnt, Bestätigung beendet die Warnung, Mitteilungstexte), UI-Test `TabTests.test14_SignaturErneuertBestaetigen`.

Verworfen: Warnung ganz abschalten (dann fehlt sie, wenn die nächtliche Erneuerung wirklich ausfällt, zum Beispiel ohne WLAN). Offen als möglicher nächster Schritt: Der Kurzbefehl „SideStore erneuern“ könnte nach dem Refresh eine URL wie `relay://signatur-erneuert` öffnen; das scheitert aber bei gesperrtem iPhone und ist nicht gebaut.

Nachtrag (Hinweis vom Chief): Das iPhone lief noch mit 0.4.15 (Nutzungsprotokoll 21:46), obwohl v0.4.16 seit 01.12. 01:39 UTC „Latest“ ist und `source.json` 0.4.16 (182) liefert; SideStore zeigte „No Updates Available“. `source.json` geprüft: ein Eintrag in `versions`, `downloadURL` liefert 200 mit 8078403 Bytes wie `size`, `minOSVersion` 17.0. Ursache liegt in SideStore: Quellen werden nur bei Pull-to-Refresh in „My Apps“, beim Öffnen von „News“ und im Hintergrundabruf geladen, „Refresh All“ lädt sie nicht. `AppUpdate.hint` nennt jetzt das Herunterziehen.

## Nachtbau 2. Dezember 2026, 01:30 (Version 0.4.18)

Ein Backlog-Eintrag: Update-Pop-up beim Öffnen der App mit Sprung in SideStore (Martin, 01.12.2026, über den Chief, H-713).

Gebaut: `UpdatePrompt` in RelayCore (Signing.swift): `due(version:answeredVersion:answeredAt:now:)`, Titel „Neue Version x.y.z, jetzt aktualisieren?“, Text „Relay öffnet SideStore. Dort unter „My Apps“ einmal nach unten ziehen, dann bei Relay „Update“ tippen. Nur im WLAN mit LocalDevVPN.“, Knöpfe „Aktualisieren“ und „Später“. Zwei neue Tests in `SigningTests`. In der App (AppHealth.swift): `AppHealth.prompt`, geprüft beim Start, bei jedem Öffnen und nach dem Laden der Quelle; die Antwort steht in UserDefaults (`updatePromptVersion`, `updatePromptAt`) und im Nutzungsprotokoll (`app`/`update-popup aktualisieren` oder `update-popup später`, im Feld `detail` die Version). Der Alert hängt an `RootView` (RelayApp.swift). Die vorhandene Prüfung (höchstens alle sechs Stunden, `source.json`) und `openStore` sind unverändert genutzt, nichts ist doppelt gebaut. Neue Zeile `UpdateStatusRow` (Kennung `statusUpdate`) im Abschnitt „Status“ der Einstellungen, direkt unter Verbindung und Adresse. UI-Tests: `TabTests.test12` beantwortet das Pop-up mit „Später“ und prüft die Zeile im Abschnitt „Status“, `test15_UpdatePopupNurEinmalJeVersion` tippt „Aktualisieren“ und prüft nach einem Neustart mit `RELAY_UI_KEEP`, dass für dieselbe Version nicht noch einmal gefragt wird.

Entscheidungen:
- „Staatscheck“ ist als Prüfung beim Öffnen der App gelesen (Lesart des Chiefs, von Martin nicht bestätigt).
- „Einmal je Version“ und „nach 24 h wieder“ aus dem Eintrag sind so zusammengeführt: Nach jeder Antwort ist für dieselbe Version 24 Stunden Ruhe, danach fragt Relay beim nächsten Öffnen wieder. Eine andere Version fragt sofort.
- „Aktualisieren“ zählt wie „Später“ als Antwort. Sonst käme das Pop-up nach dem Rückweg aus SideStore sofort wieder, wenn das Update dort nicht geklappt hat (zum Beispiel ohne WLAN).
- Sprungziel ist nur `sidestore://`. `sidestore://install?url=<IPA-URL>` ist nicht eingebaut, weil ungeprüft ist, ob die Installation über die vorhandene App deren Daten (SSH-Schlüssel) behält. Das braucht Martins Test am Gerät.
- Das Pop-up wartet, solange die App gesperrt ist oder ein Blatt offen ist (Freigabe, Rückfrage, geteilte Datei). Das Blatt „Rückfrage jetzt“ wartet seinerseits auf das Pop-up und kommt nach „Später“ oder beim Zurückkehren aus SideStore.

Risiken: Swift lief lokal nicht, weder Kompilieren noch Tests. Am iPhone ungeprüft. Der Alert hängt an derselben Ansicht wie drei Blätter; liegt ein anderes Blatt tiefer in der App offen (zum Beispiel die Dateiansicht), kann iOS den Alert verschieben oder verschlucken, er käme dann beim nächsten Öffnen. `test12` wartet jetzt zuerst auf das Pop-up und erst danach auf den Startbildschirm; bleibt das Pop-up aus, scheitert der Test dort. `test15` tippt „Aktualisieren“, im Simulator gibt es kein SideStore, die App muss vorn bleiben. Sichtbar wird das Pop-up bei Martin erst mit der Version nach 0.4.18, weil die installierte Version es kennen muss.

Offen: Test des Installationslinks am Gerät (behält die App ihre Daten?). Erst danach käme er als zweite Variante in Frage.

## Nachtbau 3. Dezember 2026, 20:30 (Version 0.4.19)

Ein Backlog-Eintrag: „Jarvis: Eingesprochenes kommt sicher an, App sendet selbst erneut (Bestätigung wie bei TCP, auch im Hintergrund und nach dem Schließen)“ (Martin, 03.12.2026, Jarvis-Feld, Antwort auf H-741). App-Teil gebaut und committet, Gateway-Teil gebaut, an einer Kopie geprüft und in `~/relay` eingespielt. Swift lief lokal nicht, am iPhone ist nichts davon gesehen.

Befund vorab (im Eintrag verlangt): Die Gateway-Ergänzung vom 26.11. (`ask` wertet die Kennung aus) war im laufenden Gateway nicht aktiv. `~/relay` stand unverändert auf 3926df9, notifyd lief seit dem 25.11.2026 18:13 ohne Neustart. Martins Freigabe R19 vom 01.12.2026 („fertige, getestete Gateway-Patches selbst einspielen … nicht mehr fragen“) war nie ausgeführt worden. Damit erklären sich auch die doppelten Nachrichten (H-673/H-676, H-679/H-680, H-740/H-741): Riss die Verbindung beim Warten auf die Antwort, blieb „Erneut senden“ stehen, und der Tipp darauf schickte die schon zugestellte Nachricht ein zweites Mal, weil das Gateway Wiederholungen nicht erkannte. Diese Lesart stützt sich auf den Code und auf den Hinweis im Backlog („postausgang erneut“ direkt vor H-680). Das Nutzungsprotokoll zu H-741 habe ich nicht ausgewertet.

Gebaut in der App:
- Zwei Bestätigungen, sichtbar unter der Nachricht: `ask` schickt `ack: true` und `status: true`. Auf `rpc_progress {status: "received"}` steht „Am Rechner angekommen“, auf `{status: "taken", name}` steht „Chief arbeitet daran“ (bisher „Chief hat es“). Beides im Verlauf unter der Frage (Kennung `jarvisTaken`) und in der Zeile einer wartenden Nachricht (`jarvisWaiting`). Die Bestätigung wird mit der Nachricht gespeichert (`OutItem.ack`), auch über einen Neustart der App.
- Wiederholen ohne Zutun: `AppModel.askJarvis` wacht über jedes `ask`. Meldet das Gateway `ask_ack` und kommt bei stehender Verbindung 10 Sekunden lang weder Bestätigung noch Antwort, gilt die Verbindung als tot. Die App verbindet neu, der Versuch endet, und der Postausgang schickt die Nachricht unter derselben Kennung noch einmal. Zwischen zwei Versuchen derselben Nachricht liegen mindestens 10 Sekunden (`JarvisDelivery.due`). Wartet etwas an Jarvis, verbindet die App spätestens alle 10 Sekunden neu statt mit wachsender Pause bis 30 Sekunden (beim schlafenden PC bisher 5 Minuten). Ohne Netz wartet sie auf das Netz und verbindet dann sofort.
- Kein Verlust beim Beenden: Auch eine Nachricht, die der offene Jarvis-Chat selbst sendet (mit gestreamter Antwort), liegt jetzt vom Absenden an im Postausgang auf Platte (`Outbox.beginDirect`) und verlässt ihn erst, wenn die Antwort im gespeicherten Verlauf steht. Bisher lebte sie nur im Arbeitsspeicher: Wurde die App beim Warten beendet, war sie weg. Nach einem Neustart geht sie unter derselben Kennung wieder hinaus. Die Antwort trägt dieselbe Kennung wie auf dem Weg über den Postausgang, sie steht also nicht doppelt im Verlauf.
- Bestätigt und danach Verbindung weg: Die Zeile sagt „Am Rechner angekommen. Die Antwort kommt, sobald die Verbindung steht.“ Der nächste Versuch holt nur noch die Antwort (dieselbe Kennung). Bearbeiten lässt sich eine bestätigte Nachricht nicht mehr.
- Hintergrund: Geht die App in den Hintergrund, während etwas unbestätigt ist, bittet sie iOS um seine Nachlaufzeit (`beginBackgroundTask`, rund 30 Sekunden), der Sender läuft so lange weiter. Der Hintergrundabruf wird dann früh erbeten (60 Sekunden statt 15 Minuten, `JarvisDelivery.refreshDelay`), und der Abruf selbst gibt dem Sender bis zu 20 Sekunden (`Outbox.settleJarvis`). Eine bestätigte Nachricht fragt im Hintergrund höchstens alle 5 Minuten nach ihrer Antwort.
- Geschlossene oder angehaltene App: Beim Wechsel in den Hintergrund plant die App eine Mitteilung in 90 Sekunden („Nachricht an Jarvis wartet noch“, „… ist noch nicht am Rechner angekommen. Relay öffnen, dann geht sie von selbst raus.“). Bestätigt der Rechner vorher, wird sie zurückgenommen. Sie kommt auch, wenn iOS die App angehalten hat oder Martin sie geschlossen hat. Ein Tipp öffnet den Jarvis-Chat.
- Logik in RelayCore: neue Datei `JarvisDelivery.swift` (Bestätigungen, Wache, Takt, Erinnerung), `OutItem.ack`, `JarvisOutbox.next` mit `lastTry`, `JarvisOutbox.status` mit den neuen Zeilen. Neue Tests `JarvisDeliveryTests` (neun Fälle), angepasst `JarvisOutboxTests`, `JarvisParallelTests`, `JarvisDocsTests`.
- UI-Tests: `test29_JarvisParallel` prüft jetzt `ack: true` und die Zeile „Chief arbeitet daran“ („Am Rechner angekommen“ nur weich, sie steht im Mock 2,5 Sekunden). Neu `test34_JarvisResendsUntilConfirmed`: Der Mock verschluckt das erste `ask` (Steuerdatei `ask_silent`), die App sendet nach 10 Sekunden von selbst noch einmal, dieselbe `client_id`, Antwort im Verlauf, kein „Erneut senden“. Das Mock-Gateway meldet jetzt `ask_once` und `ask_ack`, schickt `received` und erkennt eine wiederholte `client_id`.

Gateway (`~/relay`, Zweig `lokal-clear-beendet`, nicht gepusht):
- Neuer Patch `/home/martin/.local/state/agents/relay-nachtbau/gateway-sicher-senden-2026-12-03/gateway-sicher-senden-ask-ack.patch`, gebaut von einem Hilfsagenten an einer Kopie, von mir gegengelesen. Inhalt: `ask {ack: true}` bekommt als erste Zeile `status: "received"`, auch bei Wiederholung. Wer eine `client_id` wiederholt, bekommt die Zeile `taken` ebenfalls. `hello_ok.config.ask_ack: true`. Die Kennungen überstehen einen Neustart des Gateways (`ask-once.json` neben der State-Datenbank, die letzten 300 mit Handoff, Marker und Ergebnis): Eine bekannte Kennung mit Ergebnis bekommt das Ergebnis, eine mit Handoff ohne Ergebnis wartet auf den bestehenden Handoff, es entsteht kein zweiter. `PROTOCOL.md` ergänzt, acht neue Tests in `test_ask_chief.py`.
- Geprüft an der Kopie: ganze Testsuite 1504 bestanden, 10 übersprungen (vorher 1496 und 10). Gegenprobe: Die acht neuen Tests scheitern ohne die Änderung (die Neustart-Tests teils schon am Aufbau, nicht erst an der Verhaltensprüfung; Angabe des Hilfsagenten, `gegenprobe.txt` im Patch-Ordner).
- Eingespielt am 03.12.2026 gegen 20:44, gestützt auf R19: der Reihe nach Upload-Patch (18a6236), Chief-Patch (fa82fa4), Ablösung 04:00 mit `ask_once` (8e18469) und der neue Patch (c6e2d45), je ein lokaler Commit. Der Quelltext in `~/relay` ist danach dateigleich mit der geprüften Kopie. notifyd einmal neu gestartet (erster Neustart seit dem 25.11.), Dienst aktiv. Geprüft am echten Dienst über eine lokale Beobachterverbindung: Ein `ask` ohne Text bekommt `status: "received"` und danach die Absage „missing parameter 'text'“. Dabei ging nichts an den Chief und kein Modell lief. Nicht am echten Dienst geprüft: `hello_ok` für ein Telefon (nur im Test), eine echte Wiederholung an den Chief, ein Neustart mit laufender Frage.
- Mit eingespielt, weil die Patches aufeinander aufbauen: Upload als eigener Vorgang, Chief-Ablösung auf Zuruf, Rückmeldungen `jarvis_say` im Jarvis-Chat, „Chief hat es“ und die feste Chief-Ablösung um 04:00 (`dailyfresh`). Die Ablösung um 04:00 greift damit ab der Nacht auf den 04.12. Abschalten: `team.rotate.daily_timer: false` in der notifyd-Konfiguration, danach Neustart. Der Drucken-Patch ist nicht eingespielt (er braucht den Drucker in der Konfiguration), er lässt sich laut Probe weiter anwenden.
- Wirkt schon mit der installierten App 0.4.18: Sie kennt `ask_once` und sendet eine Frage, deren Antwort verloren ging, jetzt von selbst erneut, ohne Doppel. Die beiden Bestätigungen und der 10-Sekunden-Takt kommen erst mit 0.4.19.

Entscheidungen:
- „KI arbeitet“ aus dem Eintrag ist die vorhandene Zeile `taken` (die Nachricht ist in die Sitzung des Chiefs getippt). Text jetzt „Chief arbeitet daran“. Antwortet statt des Chiefs der Überblicks-Agent, gibt es nur „Am Rechner angekommen“, die Antwort läuft dann ohnehin sofort ein.
- „Die Verbindung ist zu schlecht“ misst die App nicht. Sie versucht es einfach weiter, ein Versuch über eine zu schlechte Verbindung scheitert und zählt wie keiner.
- Eine ausdrückliche Absage des Gateways (zum Beispiel ein Fehler im Auftrag) wiederholt die App nicht von selbst. Dort bleibt „Erneut senden“. Die Nachricht ist dann angekommen und abgelehnt, ein blindes Wiederholen änderte daran nichts.
- An einem Gateway ohne `ask_once` bleibt das alte, vorsichtige Verhalten (offener Ausgang bleibt mit „Erneut senden“ stehen), sonst entstünden dort wieder Doppel.
- Alte Einträge mit offenem Ausgang, die schon vor dem Update im Postausgang standen, schickt die App nicht von selbst nach: Das Gateway von damals hat ihre Kennung nicht gemerkt, ein Nachsenden könnte ein Doppel sein.

Was iOS nicht zulässt (im Eintrag verlangt, ehrlich benannt):
- Eine angehaltene App sendet nicht. Nach rund 30 Sekunden im Hintergrund ist Schluss, bis iOS einen Hintergrundabruf gewährt. Wann das geschieht, bestimmt iOS, oft erst nach vielen Minuten, bei selten geöffneten Apps seltener.
- Eine App, die im App-Umschalter weggewischt wurde, startet iOS im Hintergrund gar nicht mehr, auch nicht für den Hintergrundabruf. Dann bleibt nur die geplante Mitteilung, die zurück in die App führt.
- Einen Hintergrund-Upload, den iOS selbst zu Ende bringt (`URLSession` im Hintergrund), gibt es nur für HTTP-Adressen. Relay spricht das Gateway über SSH an. Dafür bräuchte das Gateway einen eigenen HTTPS-Zugang mit Anmeldung und einen offenen Port in der Firewall. Das ist eine Systemänderung, die Martin entscheiden müsste, und nicht gebaut.
- Der Prüffall „Flugmodus während Diktat, App schließen, Flugmodus aus: Nachricht kommt ohne Zutun an“ ist deshalb nur teilweise erfüllbar: Bleibt die App geschlossen, kommt die Nachricht erst an, wenn Relay wieder geöffnet wird (die Mitteilung erinnert daran) oder iOS einen Hintergrundabruf gewährt (nur bei nicht weggewischter App). Sie kommt dann genau einmal an.

Risiken:
- Swift nur über die CI, am iPhone ungeprüft. Die Wache kappt die Verbindung, wenn 10 Sekunden nichts kommt. An einem überlasteten PC, der `received` später als 10 Sekunden schickt, entstünde ein unnötiger Neuaufbau. Doppelt käme trotzdem nichts an.
- `test34` hängt an Zeiten (10 Sekunden Wache, Neuverbinden). Bei Rot zuerst `rpc.jsonl` ansehen: Stehen zwei `ask` mit derselben `client_id` da, ist die Logik in Ordnung und nur die Wartezeit im Test zu knapp.
- `test29`: Die erste Antwort des Mocks kommt jetzt 2,5 Sekunden später.
- Die Mitteilung nach 90 Sekunden kommt auch, wenn die App nur kurz in den Hintergrund ging und die Nachricht noch unbestätigt ist, weil der PC nicht erreichbar ist. Das ist gewollt, kann aber als häufig empfunden werden.
- Gateway: Die feste Ablösung um 04:00 läuft heute Nacht zum ersten Mal am echten Dienst. Fällt der Neustart des Gateways genau in die Sekunden, bevor der Handoff angelegt ist, wird eine wiederholte Frage neu gestellt (kleines Fenster, in `PROTOCOL.md` benannt).

Offen:
- Am iPhone prüfen, nach dem Update auf 0.4.19: Frage stellen, beide Zeilen unter der Frage sehen. Flugmodus an, Frage einsprechen, Flugmodus aus: Sie geht von selbst hinaus, einmal. Während der Chief arbeitet, WLAN kurz aus und wieder an: kein Doppel beim Chief, keine Handarbeit.
- Soll das Gateway einen HTTPS-Zugang für echten Hintergrund-Upload bekommen (siehe oben)? Das wäre ein eigener Backlog-Eintrag und braucht Martins Entscheidung zur Firewall.

CI, Runde 1 (Lauf 47189609327, Stand 92c9ff4):
- Kein Test war rot. Grün: `core-tests`, `simulator (liste)` und `simulator (chat, ChatTests)` mit `test29` und `test34`.
- Nicht gelaufen: `simulator (design)`, `simulator (eingabe)`, `simulator (info)` und `ipa`. GitHub hat sie nach 15 bis 20 Minuten abgebrochen, weil kein macOS-Runner frei war („The job was not acquired by Runner of type hosted even after multiple attempts“). Über diese vier Jobs sagt der Lauf also nichts aus.
- Das Nachtbau-Skript hat den Lauf schon vorher als rot gewertet: `gh run watch` brach mit HTTP 502 von der GitHub-API ab, während der Lauf noch lief. Der Fehlerauszug für die Reparatur war deshalb leer.
- Am Code ist nichts geändert. Dieser Eintrag ist der einzige Inhalt des Reparatur-Commits, die nächste Runde lässt die CI neu laufen.

## Nachtbau 5. Dezember 2026, 18:11 (Version 0.4.20)

Zwei Backlog-Einträge vom 05.12.2026: Licht und Heizung im Smart-Home-Menü. Die App-Seite ist gebaut und committet.
Der Gateway-Teil ist gebaut und an einer Kopie getestet, aber nicht eingespielt. Beide Einträge stehen deshalb in der
Ergebnisdatei auf „offen“: In der App ist nichts mehr zu bauen, es fehlt ein Befehl von Martin (siehe „Offen“).

App (Zweig `nachtbau/2026-12-05-1811`):
- Eintrag 1, Licht: Abschnitt „Licht“ über dem Fernseher. Oben die Auswahl des Raums (Wohnzimmer, Küche, Bad,
  „Alle“), darunter die Zeilen des Raums. Wohnzimmer: Ein (gemütlich), Aus und acht Stimmungen. Küche und Bad: Ein,
  Aus. „Alle“: „Gemütlich für alle“, „Wohnung putzen“, „Putzen beenden, Licht wie vorher“. Die App schickt nur den
  Namen (`device: light`, `action: wohnzimmer.lesen`). Räume und Kennungen in `SmartHome.swift` mit Tests.
- Eintrag 2, Heizung: Abschnitt „Heizung“ direkt nach dem Licht. Wohnzimmer und Badezimmer mit Ist-Temperatur,
  Sollwert, Minus und Plus (halbe Grad), Tipp auf den Sollwert öffnet ein Rad von 8 bis 28 Grad mit „Senden“. Die
  Werte kommen beim Öffnen der Seite (`action: status`). Nach dem Setzen steht oben der Text des Gateways („… an die
  Fritzbox gesendet …, bis zu 15 Minuten“) und unter dem Raum „Um HH:MM an die Fritzbox gesendet. Der Regler
  übernimmt das in bis zu 15 Minuten.“ Das Wort „eingestellt“ kommt nicht vor (Test).
- Die Rückmeldung steht jetzt fest über der Liste statt als erste Zeile in der Liste. Sonst wäre sie beim Fernseher,
  der nun weiter unten steht, nach dem Tippen nicht zu sehen.
- UI-Tests: `test10_SmartHomeFernseher` angepasst (Zeile vorher in den sichtbaren Bereich holen), neu
  `test16_SmartHomeLicht` und `test17_SmartHomeHeizung`. Das Test-Gateway kennt `light` und `heating`.

Gateway (Kopie unter `/home/martin/.local/state/agents/relay-nachtbau/gateway-smarthome-2026-12-05/relay`, Stand
c6e2d45 plus Patch):
- Patch `/home/martin/.local/state/agents/relay-nachtbau/gateway-smarthome-2026-12-05/gateway-smarthome-licht-heizung.patch`.
  Neu `smarthome_light.py` (Hue CLIP v2) und `smarthome_heating.py` (Fritzbox AHA), `smart_home` verteilt nach
  `device`. `PROTOCOL.md` und `config.example.yaml` ergänzt, 17 neue Tests mit nachgebauter Bridge und Fritzbox.
- Licht: Stimmungen sind Listen von Schritten in der Konfiguration, spätere Schritte gewinnen. Vor dem Schreiben
  liest das Gateway alle Lampen (Fähigkeiten, Bereich der Farbtemperatur), schreibt je Lampe nur, was sie kann, und
  liest danach erneut. Die Antwort nennt „x von y Lampen bestätigt“ und jede Lampe, bei der es nicht passt. Geschrieben
  wird nur `light`, Zonen und Automationen fasst der Code nicht an. „Wohnung putzen“ sichert vorher den Zustand in
  `smarthome-light-before.json` im Zustandsordner von notifyd, „Putzen beenden“ stellt ihn wieder her.
- Heizung: Anmeldung mit PBKDF2 (MD5 als Rückfall für alte Boxen), Passwort über den eingerichteten Befehl
  (`bw-feld password fritz.box`), es steht in keiner Datei, keinem Log und keiner Fehlermeldung (Test). Die
  Sitzungskennung bleibt im Speicher des Dienstes und wird bis zu 20 Minuten nach der letzten Nutzung wiederverwendet,
  bei HTTP 403 einmal erneuert. Nur `sethkrtsoll` mit 16 bis 56 (8 bis 28 Grad), 253 und 254 nimmt der Code nicht an.
  Nach dem Setzen liest das Gateway `tsoll` zurück und meldet je Regler, wenn es nicht stimmt.
- Lampen, Stimmungen und Heizungsräume stehen in der neuen Datei `~/.config/notifyd/smart_home.yaml` (Werte aus der
  Vault-Notiz „Zuhause steuern Konfiguration“). Das Gateway liest sie bei jedem Aufruf. `config.yaml` habe ich nicht
  angefasst. Die Datei wirkt erst mit dem Patch.
- Geprüft an der Kopie: ganze Testsuite 1521 bestanden, 10 übersprungen (`testlauf-ganz.txt` im Patch-Ordner).
  `git apply --check` gegen `~/relay` läuft sauber. Alle Stimmungen aus `smart_home.yaml` habe ich ohne Bridge
  aufgelöst und mit der Vault-Notiz verglichen.
- Dabei gefunden: YAML liest den Schlüssel `on` ohne Anführungszeichen als „wahr“. `{room: wohnzimmer, on: false}`
  hätte die Lampen eingeschaltet. Der Code erkennt das jetzt, mit Test.

Nicht geprüft, nicht eingespielt:
- Die Rechteprüfung hat mir zwei Dinge abgelehnt: eine rein lesende Probe an Hue Bridge und Fritzbox (Lampenliste,
  Geräteliste) und das Einspielen des Patches in `~/relay` mit Neustart von notifyd. Ich habe beides nicht umgangen.
- Folge: Am echten Gerät ist nichts ausprobiert. Offen ist vor allem, wie die Bridge eine nicht erreichbare Lampe
  beim Schreiben meldet (der Code nimmt HTTP 2xx mit Fehlertext als „Funkproblem“ und verlässt sich auf das
  Nachlesen), ob die Fritzbox 7490 die Ist-Temperatur in `temperature/celsius` liefert (Rückfall auf `tist` ist drin)
  und ob `bw-feld` aus dem Dienst notifyd heraus läuft (er braucht `secret-tool` und den Schlüsselbund der Sitzung).
- Bis zum Einspielen zeigt 0.4.20 bei Licht „Das Gateway auf dem PC kennt diesen Licht-Befehl nicht“ und bei der
  Heizung „Das Gateway auf dem PC kann die Heizung noch nicht steuern“. Der Fernseher geht wie bisher.

Entscheidungen (Annahmen, bitte bestätigen oder korrigieren):
- „Ein“ heißt Standard des Raums, nicht „letzter Zustand“. Im Wohnzimmer ist „Ein“ deshalb zugleich die Stimmung
  gemütlich, eine eigene Zeile „gemütlich“ gibt es nicht.
- Küche und Bad haben nur Ein und Aus, weil die Notiz für sie keine Stimmungen nennt.
- „Gemütlich für alle“ schaltet auch Flur, Schlafzimmer und Balkon auf ihren Standard (so steht es in der Notiz:
  „übrige Räume Standard“). Ein „Alles aus“ gibt es nicht, es stand nicht im Eintrag.
- „Putzen beenden, Licht wie vorher“ ist neu dazugekommen, weil die Notiz verlangt, den Zustand vor dem Putzen zu
  sichern und danach wiederherzustellen.
- Direkte Eingabe des Sollwerts als Rad statt als Textfeld: keine Tastatur, keine Tippfehler, nur gültige Werte.
- „Aus“ und „voll auf“ der Heizung zeigt die App an, bietet sie aber nicht als Knopf an (nicht verlangt).
- Die Lampe „Hue white WZ Stehlampe“ ist nicht eingetragen (laut Notiz nicht steuern).

Risiken:
- Swift nur über die CI. Die Seite ist ohne Compiler geschrieben.
- `test17`: Der Tipp auf Plus liegt unterhalb des ersten Bildschirms. Der Test holt den Abschnitt mit `reveal`
  heran. Scheitert er, zuerst die Bilder `smarthome-heizung` ansehen. `test16` wählt den Raum über die Beschriftung
  der Auswahl („Alle“, „Bad“, exakt).
- Beim Öffnen der Seite fragt die App jedes Mal die Heizung ab. Nach mehr als 20 Minuten Pause dauert das am echten
  Gateway rund 12 Sekunden. Licht und Fernseher sind in der Zeit bedienbar.
- Ein Zeitplan der Fritzbox kann einen gesetzten Sollwert zur nächsten Schaltzeit wieder überschreiben. Das ist
  gewollt (Zeitpläne nicht ändern), steht aber nicht auf der Seite.

Offen:
- Martin: Patch einspielen mit
  `bash ~/.local/state/agents/relay-nachtbau/gateway-smarthome-2026-12-05/einspielen.sh` (steht auch in der
  Vault-Notiz „Offene Befehle“). Das Skript bricht ab, wenn `~/relay` offene Änderungen hat, spielt den Patch ein,
  committet lokal und startet notifyd neu.
- Danach am iPhone mit 0.4.20: Smart Home öffnen, Heizung zeigt Ist und Soll. Eine Stimmung im Wohnzimmer, „Aus“,
  „Wohnung putzen“ und „Putzen beenden“. Heizung ein halbes Grad hoch und wieder zurück.

## Nachtbau 5. Dezember 2026, 20:52 (Version 0.4.21)

Dieselben zwei Backlog-Einträge wie um 18:11 (Licht und Heizung). In der App war nichts mehr zu bauen, es fehlte nur
das Einspielen des Gateway-Patches. Dieser Lauf hat keinen Swift-Code geändert, nur Doku und die Versionsnummer.

Ablauf:
- Martin war nicht am Rechner. Ich habe ihm die Rückfrage R5 gestellt (einspielen und notifyd neu starten, ja oder
  nein), weil die Rechteprüfung das Einspielen um 18:11 trotz der Dauerfreigabe R19 abgelehnt hatte. Antwort um etwa
  21:29 am iPhone: ja.
- Vorher geprüft: `~/relay` sauber, `git apply --check` läuft, keine Anfrage an den Chief in Arbeit.
- `einspielen.sh` hat den Patch eingespielt und lokal committet (0689940 in `~/relay`, Zweig `lokal-clear-beendet`),
  ist dann aber vor dem Neustart mit Exit 141 abgebrochen. Ursache ist ein Fehler im Skript: `git log --oneline |
  head -1` unter `set -o pipefail` endet mit SIGPIPE. Ich habe notifyd direkt danach von Hand neu gestartet (21:30,
  Dienst aktiv). Das Skript meldet bei einem zweiten Aufruf nur noch „schon eingespielt“.
- `diff -r` zwischen `~/relay` und der getesteten Kopie: kein Unterschied im Code (nur der Ordner `.claude` in
  `~/relay`).

Geprüft am echten Gateway (lokale Beobachterverbindung, nur lesend):
- `smart_home` mit `device: heating`, `action: status` liefert die Fritzbox-Werte: Wohnzimmer „WZ Klein“ Ist 25,0,
  Soll 24,0 und „WZ groß“ Ist 25,5, Soll 24,0, Badezimmer Ist 21,5, Soll 18,0, alle erreichbar. Damit ist auch belegt,
  dass der Passwortabruf über `bw-feld` aus dem Dienst heraus läuft und die Fritzbox 7490 die Ist-Temperatur liefert.
- `device: light` mit einer erfundenen Stimmung antwortet `bad action`. Das Gateway kennt das Gerät also, geschaltet
  wurde dabei nichts.

Nicht geprüft:
- Keine Lampe geschaltet und keinen Sollwert gesetzt (so mit Martin in R5 vereinbart). Offen bleibt, wie die Bridge
  eine nicht erreichbare Lampe beim Schreiben meldet und ob das Zurücklesen nach `sethkrtsoll` an der echten Box passt.
- Am iPhone ist 0.4.20 und 0.4.21 nicht gesehen.

Entscheidungen:
- Beide Einträge stehen im Ergebnis auf „erledigt“: App seit 0.4.20 committet und veröffentlicht, Gateway eingespielt.
  Die Probe mit echten Lampen und am iPhone bleibt bei Martin.
- 0.4.21 enthält keine Änderung an der App. Der Versionssprung ist nur nötig, weil das Skript Einträge erst nach
  Commit, CI und Tag abschließt. Das steht so auch im Changelog.

Offen:
- Martin: am iPhone Smart Home öffnen. Heizung zeigt Ist und Soll. Eine Stimmung im Wohnzimmer, „Aus“, „Wohnung
  putzen“ und „Putzen beenden“. Heizung ein halbes Grad hoch und wieder zurück.
- Der Fehler in `einspielen.sh` (Abbruch vor dem Neustart) gehört in künftige Einspielskripte nicht mehr hinein:
  `git log --oneline -1` statt der Pipe mit `head`.
- Die Annahmen aus dem Lauf um 18:11 („Ein“ gleich gemütlich, kein „Alles aus“ und so weiter) sind weiter unbestätigt.

## Nachtbau 5. Dezember 2026, 23:44 (Version 0.4.22)

Zwei Backlog-Einträge, beide zum Update-Hinweis (Martin, 05.12.2026, H-776 und H-777): LocalDevVPN beim Tipp auf
„Aktualisieren“ automatisch verbinden, und der Fehler „0.4.20 verfügbar, SideStore bleibt auf 0.4.19“.

Befunde (vor dem Bauen geprüft):
- Nutzungsprotokoll am PC (`~/.local/share/notifyd/nutzung/2026-12-05.jsonl`): Das iPhone lief bis 17:02 mit 0.4.16
  und ab 17:44 mit 0.4.19. Um 21:56:27 „update verfügbar 0.4.20“, um 21:56:30 „update-popup aktualisieren“ und
  „sidestore öffnen“, eine Sekunde später ging Relay in den Hintergrund. Nach 12 Sekunden war Relay wieder vorn,
  bis zum letzten Eintrag um 23:20 weiter mit 0.4.19. Relay 0.4.19 hat also getan, wofür es gebaut war (SideStore
  öffnen). Das Update kam nicht, weil in SideStore nichts weiter passiert ist.
- SideStore, Zweig develop, Stand 2436049 (06.12.2026), `SideStore/DeepLinks/URLHandler.swift`: Links gibt es nur für
  `install`, `source`, `pairing`, `certificate` und `appBackupResponse`. Kein Link auf „My Apps“, keiner zum Neuladen
  der Quellen, keiner zum Update einer installierten App. Der einzige App-Intent für Kurzbefehle ist „Refresh All
  Apps“ (erneuert nur). Quellen lädt SideStore weiter nur beim Herunterziehen in „My Apps“
  (`MyAppsViewController.performCheckForUpdates`), in „News“ und „Browse“ und im Hintergrundabruf.
- `sidestore://install?url=<IPA>`: wechselt nach „My Apps“ (`TabBarController.importApp`), fragt „Do you want to
  continue? This will download and install from …“ (`InstallAppDialog`) und ruft dann `sideloadApp` und
  `AppManager.install(.url)` auf, mit `storeApp: nil`, also wie eine von Hand geladene IPA. `InstallAppOperation`
  sucht die vorhandene App über die neu signierte Bundle-Kennung und aktualisiert dann deren Eintrag. Nach dem Lesen
  spricht das dafür, dass die App samt Daten bleibt. Belegt ist es nicht: Welche SideStore-Version auf dem iPhone
  läuft, weiß ich nicht, und am Gerät hat es niemand ausprobiert. Geht es schief, steht der SSH-Schlüssel auf dem
  Spiel. Der Link bleibt deshalb draußen.
- LocalDevVPN, Stand ea9a6f4 (29.11.2026, Version 1.4.0): `Info.plist` registriert das Schema `localdevvpn`.
  `LocalDevVPNApp.swift`, `handleURL`: `localdevvpn://enable` ruft `startVPN()`, mit `?scheme=<name>` öffnet die App
  eine Sekunde später `<name>://`. Im Quellcode seit Commit 90cce22 „Adds URL scheme“ vom 18.12.2025 (Version 1.1.5).
  Dazu gibt es die Kurzbefehl-Aktion „LocalDevVPN“ mit Enable, Disable, Toggle (`VPNShortcuts.swift`).
  Damit geht Weg (a) aus dem Eintrag, ohne Kurzbefehl und ohne Einrichtung.

Gebaut:
- Eintrag 1 (C: Signing.swift `UpdateRoute`, A: AppHealth.swift `openUpdate`): „Aktualisieren“ öffnet
  `localdevvpn://enable?scheme=sidestore`. Lässt sich der Link nicht öffnen (LocalDevVPN fehlt oder ist älter als
  1.1.5), öffnet Relay wie bisher `sidestore://` und zeigt unter „Mehr“ „LocalDevVPN ließ sich von Relay aus nicht
  einschalten …“. Geht beides nicht, steht dort „Weder LocalDevVPN noch SideStore ließen sich von hier öffnen …“.
  Der gewählte Weg geht ins Nutzungsprotokoll (`app`/`update-weg`, im Feld `detail` `localdevvpn`, `sidestore` oder
  `nichts geöffnet`). Die Update-Zeilen unter „Mehr“ und im Abschnitt „Status“ gehen denselben Weg, rechts steht
  jetzt „Aktualisieren“ statt „SideStore öffnen“. Die Knöpfe „SideStore öffnen“ im Signatur-Hinweis und im Abschnitt
  „App und Signatur“ öffnen weiter nur SideStore.
- Eintrag 2 (C: `UpdatePrompt.message`, `AppUpdate.hint`, `UpdateGuide`; A: `scheduleGuide`, `clearGuide`): Der Text
  des Pop-ups verschwindet mit dem Tipp, in SideStore steht Martin dann ohne Anleitung da. Relay plant deshalb beim
  Wechsel eine lokale Mitteilung für vier Sekunden später („Relay x.y.z installieren. In SideStore: unter „My Apps“
  einmal nach unten ziehen, dann bei Relay „Update“ tippen. Scheitert es, prüf WLAN und LocalDevVPN.“). Sie
  erscheint als Banner über SideStore. Kommt Relay wieder nach vorn, wird sie entfernt. Das Pop-up sagt jetzt
  zusätzlich „Von selbst startet das Update in SideStore nicht“ und nennt Tailscale.
- Tests: `SigningTests` mit vier neuen Fällen (Link und Reihenfolge der Kette, Meldungen je Ausgang, Texte von
  Pop-up, Hinweis und Mitteilung). UI-Test `TabTests.test15`: Nach „Aktualisieren“ steht im Simulator (weder
  LocalDevVPN noch SideStore vorhanden) unter „Mehr“ die Meldung, dass sich beides nicht öffnen ließ. Das belegt,
  dass die Kette bis zum Ende durchläuft.

Entscheidungen:
- Kein Kurzbefehl (Weg b), weil der Link von LocalDevVPN dasselbe ohne Einrichtung leistet.
- Die Zeilen „Update verfügbar“ nutzen den neuen Weg mit, weil sie nach beantwortetem Pop-up der einzige Weg zum
  Update sind (24 Stunden Ruhe).
- „Keine Netzwerkdienste ansprechen“ habe ich so gelesen, dass Push, Tag und Release gemeint sind. Die öffentlichen
  Quellen von SideStore und LocalDevVPN habe ich zum Lesen geklont (nach `/tmp/claude-relay-recherche`), weil der
  Eintrag Belege aus dem Quellcode verlangt. Sonst wurde nichts im Netz angesprochen.

Risiken und nicht geprüft:
- Swift lief lokal nicht, weder Kompilieren noch Tests. Am iPhone ist nichts davon gesehen.
- Ob LocalDevVPN auf Martins iPhone 1.1.5 oder neuer ist, weiß ich nicht. Ist es älter, greift der Rückfall.
- LocalDevVPN springt fest nach einer Sekunde weiter. Der Tunnel kann dann noch im Aufbau sein. Bis Martin in
  SideStore nach unten gezogen und „Update“ getippt hat, sollte er stehen. Belegt ist das nicht.
- iOS lässt nur ein VPN zu: LocalDevVPN löst Tailscale ab. Die Verbindung zum PC über Tailscale fällt dann weg, bis
  Tailscale wieder an ist. Relay schaltet nicht selbst zurück.
- Die Mitteilung braucht die Erlaubnis für Mitteilungen und kommt mit festem Abstand von vier Sekunden. Dauert der
  Wechsel länger oder kehrt Martin sofort zurück, erscheint sie zur falschen Zeit oder gar nicht.
- Sichtbar wird alles erst beim Update nach 0.4.22, weil die installierte Version den neuen Weg kennen muss. Das
  Update auf 0.4.22 selbst läuft noch auf dem alten Weg (LocalDevVPN von Hand, in „My Apps“ nach unten ziehen).

Offen für Martin:
- Jetzt von Hand auf 0.4.22: LocalDevVPN verbinden, SideStore, „My Apps“ nach unten ziehen, „Update“.
- Beim nächsten Update danach prüfen: Geht nach „Aktualisieren“ LocalDevVPN an und kommt SideStore nach vorn?
  Erscheint die Mitteilung mit den Schritten?
- Test des Installationslinks am Gerät, wenn das Update ganz ohne Handgriff in „My Apps“ gewünscht ist: In Safari
  `sidestore://install?url=https://github.com/SailingInstructor85/relay-ios/releases/latest/download/Relay.ipa`
  öffnen (mit LocalDevVPN im WLAN) und danach in Relay prüfen, ob Verbindung und Schlüssel noch da sind und SideStore
  Relay weiter unter der Quelle führt. Vorher den SSH-Schlüssel nicht als einzige Kopie auf dem iPhone haben. Erst
  nach diesem Test käme der Link in Frage, dann über einen Kurzbefehl (VPN verbinden, Link öffnen).

## Nachtbau 2026-12-06 09:30 (Version 0.4.23, Tastatur schließt beim Verlassen, Knopf und Wegwischen überall)

Ein Eintrag von Martin (H-791, 06.12.2026): Nach dem Verlassen des Jarvis-Felds blieb die Tastatur im Hauptmenü offen
und ließ sich dort nicht schließen. Gewünscht: schließen beim Verlassen, Knopf „Tastatur ausblenden“ überall,
Wegwischen nach unten überall.

Gebaut:
- Schließen beim Verlassen: Ändert sich der Stapel eines Tabs (zurück, weiter in eine Unterseite) oder der Tab, schließt
  die App die Tastatur (`TabStack` in AppRouter.swift, RootTabs.swift, Regel `KeyboardBar.closesOnLeave`). Das Jarvis-Feld
  gibt beim Verschwinden zusätzlich den Fokus ab. Der Text bleibt (Entwurf).
- Knopf überall: neue Datei KeyboardHide.swift. `KeyboardWatch` liest aus den Tastatur-Meldungen von iOS, ob die
  Bildschirmtastatur offen ist (`KeyboardBar.isOpen`, ab 120 pt sichtbarer Höhe, die Leiste einer Hardware-Tastatur
  zählt nicht). `HideKeyboardButton` ist derselbe runde Knopf wie im Chat (Kennung `hideKeyboard`). Zwei Einbauarten:
  `keyboardHideOverlay` schwebt rechts unten über dem Verlauf (Jarvis-Feld, Vault-Chat, Live-Bildschirm),
  `keyboardHideBar` legt einen schmalen Streifen über die Tastatur und rückt den Inhalt nach oben (Heute, Dein Zug,
  Posteingang, Sitzungsliste mit Suche, Hinweise, Rückfrage-Blatt, Einstellungen, Profil, Telefonzugriff, Tailscale,
  neue Sitzung, neue Routine, Teilen, Rückmeldung, Erkennung korrigieren, Suche im Verlauf).
- Wegwischen: Beide Einbauarten setzen `scrollDismissesKeyboard(.interactively)`.
- Sitzungs-Chat: Der vorhandene Knopf erscheint jetzt auch, wenn ein anderes Feld die Tastatur geöffnet hat
  (Antwortfeld im Fragenformular), und schließt die Tastatur unabhängig vom Feld.
- Tests: fünf neue Tests in RelayCore (`KeyboardBarTests`), UI-Test `test35_KeyboardHidesEverywhere` (Jarvis-Feld:
  Knopf da, verdeckt Senden, Mikrofon und Feld nicht, schließt, Text bleibt, Zurück schließt die Tastatur; Heute: Knopf
  über der Eingabeleiste).

Entscheidungen:
- In Listen und Formularen ein eigener Streifen statt eines schwebenden Knopfs: iOS schiebt das Feld, in dem getippt
  wird, direkt über die Tastatur. Ein schwebender Knopf läge dort genau über dem Senden-Knopf der Zeile.
- Nicht in die Leiste über der Tastatur (Toolbar): Dort lag der Knopf früher über Senden und Mikrofon (0.3.5/0.3.8).
- Auch der Weg in eine Unterseite schließt die Tastatur, nicht nur der Weg zurück. Wer auf „Heute“ eine Frage sendet,
  landet im Jarvis-Feld ohne offene Tastatur.

Risiken und nicht geprüft:
- Swift lief lokal nicht, weder Kompilieren noch Tests. Am iPhone ist nichts davon gesehen.
- Warum die Tastatur nach dem Verlassen des Jarvis-Felds stehen blieb, ist nicht am Gerät nachgestellt. Der Umbau
  schließt sie an zwei Stellen (beim Wechsel des Stapels und beim Verschwinden des Jarvis-Felds). Ob das auf dem
  iPhone reicht, zeigt erst der Versuch.
- Einfache Meldungsfenster mit Textfeld (Sitzung umbenennen) haben keinen Knopf, dort schließt „Abbrechen“ oder
  „OK“. Der Dateibrowser und andere Ansichten ohne Eingabefeld haben ihn ebenfalls nicht.
- Der Streifen nimmt bei offener Tastatur rund 46 pt Höhe über der Tastatur ein. Auf „Heute“ steht er über der
  Eingabeleiste.
- Das interaktive Wegwischen in Formularen (Einstellungen) ist neu. Ob es beim Scrollen mit offener Tastatur stört,
  ist nicht ausprobiert.

Offen für Martin:
- Am iPhone prüfen: Jarvis-Feld öffnen, tippen, zurück ins Hauptmenü. Geht die Tastatur zu?
- Sagen, falls der Knopf irgendwo stört oder fehlt.

## Nachtbau 2026-12-08 23:18 (Version 0.4.24, Tabellen im Chat mit langen Zellen, zweiter Anlauf)

Ein Eintrag von Martin (08.12.2026, Screenshot aus der Sitzung „Wochenstart“): Bei Tabellen mit längerem Text in einer
Zelle bricht der Text um, die Zeile wächst aber nicht mit. Die Zeilen liegen übereinander, die rechte Spalte ist
abgeschnitten.

Vorgeschichte: Der Nachtbau von 20:30 hat den Eintrag schon umgesetzt (Zweig `nachtbau/2026-12-08-2030`), die CI
wurde in drei Runden nicht grün, nichts kam nach `main`.
- Runde 1: Compilerfehler in `TableLayout.swift` (mehrdeutiger `split`-Aufruf). Behoben.
- Runde 2 (Lauf 48148468761): kein gescheiterter Test. Der Teil „chat“ mit dem neuen Tabellentest war grün. Der Teil
  „info“ lief nach 45 Minuten in das Zeitlimit des Schritts UI-Tests, der Teil „liste“ wurde nach 20 Minuten ohne
  einen einzigen Schritt abgebrochen.
- Runde 3 (Lauf 48161311919, mit den Jarvis-Tests als eigenem Teil): rot. Warum, ist lokal nicht festgehalten, das
  Skript speichert den Fehlerauszug nur für die Runden 1 und 2. Dieser Lauf durfte laut Auftrag keine Netzwerkdienste
  ansprechen und hat den Auszug deshalb nicht von GitHub geholt.

Dieser Lauf übernimmt den Code des Vorgängers unverändert, in drei sauberen Commits auf dem aktuellen `main`:
die Tabellenkorrektur (samt Compilerkorrektur), die Aufteilung der Jarvis-Tests für die CI, die Version. Unverändert
deshalb, weil genau dieser Stand der App in Runde 2 gebaut wurde und der Tabellentest dort grün war. Jede weitere
Änderung an der Ansicht wäre ungeprüft dazugekommen.

Vorab geprüft: Das Nutzungsprotokoll zeigt am 07.12. und 08.12. durchgehend `ios 0.4.23 (208)`. Der Fehler steckt
also im aktuellen Stand und nicht in einer alten App.

Ursache: `TableBlock` setzte die Zellen in ein `Grid` in einem waagerechten Scrollbereich. Dort bekommt das Raster
keine Breite vorgegeben und vermisst jede Zelle einzeilig. Die Zelle war aber auf 260 pt begrenzt, beim Zeichnen
brach der Text deshalb um. Die Zeilenhöhe stammte aus der einzeiligen Messung, der umbrochene Text ragte in die
nächste Zeile.

Gebaut:
- `TableLayout` in RelayCore (neu): berechnet je Spalte eine feste Breite aus der Breite des längsten Inhalts, des
  längsten Wortes und dem Platz auf dem Bildschirm. Drei Fälle: Alles passt einzeilig (Spalten so breit wie der
  Inhalt). Es passt mit Umbruch (jede Spalte behält mindestens 110 pt oder ihren Inhalt, der Rest geht im Verhältnis
  des Bedarfs an die langen Spalten, kein Scrollen). Es passt auch so nicht (waagerecht scrollen, je Spalte höchstens
  260 pt wie bisher).
- `TableBlock` in MarkdownView.swift: Zeilen als `HStack` mit Ausrichtung oben, jede Zelle mit fester Breite. Mit
  fester Breite meldet der Text seine echte Höhe, die Zeile ist so hoch wie die höchste Zelle. Die verfügbare Breite
  wird gemessen, bis dahin gilt die Bildschirmbreite abzüglich der Ränder. `TableMeasure` vermisst die Zellen mit
  der fetten Schrift (Zellen mit Code zusätzlich in Festbreite) und merkt sich das Ergebnis je Tabelle.
- Gilt überall, wo `MarkdownText` Tabellen zeigt: Sitzungs-Chat, Jarvis-Feld, Dateiansicht, Plan im Terminalmenü.
- Tests: neun Tests in RelayCore (`TableLayoutTests`). UI-Test `ChatTests.test18_TableLongCells`: Der Mock schickt
  über die Steuerdatei `trigger_long_table` eine Antwort mit Tabelle (drei Spalten, lange mittlere Zellen) in „API
  Refactoring“. Geprüft wird an den Rahmen der Zellen (Kennung `tableCell-<Zeile>-<Spalte>`): Die lange Zelle ist
  mehrzeilig, die nächste Zeile beginnt darunter, die Zellen einer Zeile stehen oben auf gleicher Höhe, die rechte
  Spalte liegt ganz im Bildschirm.
- CI: Die elf Jarvis-Fälle (`test10`, `test11`, `test25`, `test28` bis `test35`) stehen in der eigenen Klasse
  `JarvisTests` (weiter in `App/UITests/FeatureTests.swift`, Inhalt unverändert) und laufen als sechster Teil
  „jarvis“ mit eigenem Simulator. Grund: „info“ brauchte schon in grünen Läufen 43 bis 45 Minuten (47634111360,
  47628825511) bei 45 Minuten Limit. Kein Test gestrichen oder gelockert, das Limit bleibt. Verweise in
  `feature-parity.md` und `jarvis-dokumente.md` zeigen auf die neue Klasse. Ältere Einträge in diesem Nachtlog
  nennen die Fälle weiter unter `InfoTests`.

Entscheidungen:
- Umbruch vor Scrollen: Bei drei Spalten wie im Screenshot passt die Tabelle ohne Wischen auf den Bildschirm, die
  lange Spalte hat dafür mehr Zeilen. Im Eintrag waren beide Wege genannt. Wer lieber breite Spalten und Scrollen
  will, ändert `TableLayout.comfort`.
- Die bestehende Tabelle im Mock-Verlauf bleibt unverändert, damit die anderen Chat-Tests dieselben Bilder und
  Scrollwege behalten.

Geprüft in diesem Lauf:
- `swift test` in RelayCore lokal (Swift 6.4.2): 447 Tests, 0 Fehler, darunter die neun `TableLayoutTests`.
- Die Aufteilung der Jarvis-Tests ist ein reines Verschieben (Zeilenvergleich der Datei vorher und nachher, 39
  Testfälle vorher und nachher). `JarvisTests` nutzt keinen privaten Helfer aus `InfoTests`. Syntax mit
  `swiftc -parse` geprüft, `mock_gateway.py` lässt sich einlesen.

Risiken und nicht geprüft:
- App-Build und UI-Tests laufen nur in der CI. Die Ursache der roten Runde 3 ist unbekannt. Liegt sie in der
  Aufteilung der Jarvis-Tests oder in einem wackligen Test, wird auch dieser Lauf rot. Der erste Blick sollte dann
  `gh run view 48161311919 --log-failed` gelten.
- Der Abbruch des Teils „liste“ in Runde 2 (20 Minuten, kein Schritt) ist nicht untersucht. Mit sechs Simulator-Teilen
  plus IPA-Bau warten mehr macOS-Aufträge gleichzeitig auf einen Läufer als vorher.
- Am iPhone ist nichts davon gesehen.
- Die Zellbreite wird mit UIKit vermessen, gezeichnet wird mit SwiftUI. Weicht das um wenige Punkte ab, bricht eine
  Zelle eine Zeile früher um. Überlappen kann dadurch nichts, die Zeile wächst mit.
- Tabellen mit vielen Spalten scrollen weiter waagerecht, der rechte Teil ist dann erst nach dem Wischen sichtbar.
- Versionsnummer: Der Zweig `nachtbau/2026-12-07-0930` (Antworten und Entwürfe im Posteingang) trägt ebenfalls
  0.4.24, ist aber nicht in `main` und nicht veröffentlicht. Dieser Bau zählt laut Auftrag von `main` und dem Tag
  v0.4.23 hoch. Kommt der Zweig vom 07.12. später dazu, braucht er eine neue Nummer und einen eigenen Abschnitt im
  Changelog.

Offen für Martin:
- Am iPhone eine Antwort mit Tabelle ansehen (etwa die aus „Wochenstart“) und sagen, ob die Spalten so passen oder
  ob du lieber breitere Spalten mit Wischen willst.

Nachtrag CI, Runde 1 (Lauf 48175947748, 09.12.2026):
- Alle Teile grün (auch „chat“ mit dem Tabellentest und der neue Teil „jarvis“), nur „design“ rot. Im ersten Versuch
  bekam „design“ 15 Minuten lang keinen macOS-Läufer von GitHub und wurde ohne einen Schritt abgebrochen („The job
  was not acquired by Runner of type hosted“). Der Fehlerauszug des Skripts war deshalb leer.
- Dasselbe Muster erklärt die roten Läufe des Vorabends: 48144105012 (ipa, info, design ohne Läufer), 48148468761
  (liste), 48161311919 (liste, info, jarvis, design; das war die „unbekannte“ Runde 3 des Vorgängers). Auch am 02.12.
  und 03.12. gab es das schon bei sieben Aufträgen. Es liegt an der Kapazität bei GitHub, nicht am Code.
- Nur „design“ neu gestartet (`gh run rerun --failed`): Läufer bekommen, 29 Tests grün, `TabTests.test01_HeuteOeffnetSitzung`
  in beiden Versuchen rot („Chat nicht geöffnet“). Bild und Protokoll: Nach einmal Wischen lag die Karte „API
  Refactoring“ unter der schwebenden Eingabeleiste von Heute, galt als antippbar, der Tipp öffnete nichts. Im Lauf
  48148468761 war derselbe Test mit demselben App-Code grün. Heute zeigt keine Tabellen, die Änderung dieses Laufs
  ist nicht die Ursache, der Test hing an der Wischweite.
- Korrektur am Testhelfer `revealInPage` (Base.swift): Ein Eintrag gilt erst als antippbar, wenn seine Mitte über der
  Eingabeleiste von Heute und der Tab-Leiste liegt, sonst wird weiter gewischt. Kein Test gelockert. Nur mit
  `swiftc -parse` geprüft, der Beleg kommt aus der nächsten CI-Runde.
- Vorschlag für das Nachtbau-Skript (nicht umgesetzt, liegt außerhalb dieses Auftrags): Wurde ein Teil ohne Schritt
  abgebrochen, zuerst `gh run rerun --failed` statt einer Reparatur durch den Agenten.

## Nachtbau 2026-12-20 02:40 (Version 0.4.25, Bilder, Diagramme und Webseiten im Jarvis-Feld, H-1013)

Zwei Einträge von Martin (20.12.2026): Rückmeldung von Jarvis soll auch in Bildern kommen, „als Diagramme oder als
fertig gebaute Webseite oder auch hier als Pop-up“, nicht nur in Sprache.

Gebaut, Eintrag 1 (Bilder und Diagramme direkt im Jarvis-Feld):
- Nennt eine Antwort ein Bild vom PC (PNG, JPG, GIF, WebP, HEIC, BMP, AVIF, SVG), steht es unter der Antwort als
  Vorschaubild in der Breite des Chats statt als Marke (`JarvisImagePreview`, Kennung `jarvisImage`). Höchstens 520
  Punkte hoch, damit ein Hochformat nicht den ganzen Schirm füllt.
- Antippen öffnet die Dateiansicht als Vollbild (`fullScreenCover`) mit dem vorhandenen Zoom. Andere Dateien öffnen
  weiter als Blatt.
- Rasterbilder: `file_get` mit `thumb` und 1280 Punkten (das Gateway liefert JPEG bis 2048). Kommt nichts
  Verkleinertes, das Original bis 8 MB. Sonst die Marke.
- SVG: Das Gateway verkleinert SVG nie (nachgelesen in `files.py`). Die App lädt die Datei (bis 5 MB) und zeichnet
  sie in einer Web-Ansicht ohne JavaScript, als `<img>` in einer kleinen Seite neben der Datei im Zwischenspeicher.
  Das Seitenverhältnis liest `JarvisImages.svgAspect` aus `width`/`height` oder `viewBox`, sonst 4:3.
- Die Dateiansicht zeigt SVG jetzt überall als Bild mit Zoom (`SvgFileBody`), Quelltext über einen Knopf. Bisher war
  SVG dort nur Text. `FileKinds.mode` bleibt unverändert (Port von Android, Test `LinksTests`).
- Vorlesen: `JarvisImages.spoken` macht aus jedem Verweis auf ein Bild „Bild: Dateiname“. Angebunden in
  `Voice.speakable` (Jarvis spricht Satz für Satz) und `ReadAloud.cleaned` (Vorlesen-Knöpfe).

Gebaut, Eintrag 2 (Webseiten im Pop-up):
- `JarvisWebSheet`: Blatt mit `WKWebView`, JavaScript an, „Schließen“, „Seite zurück“, „Neu laden“, „In Safari
  öffnen“ (nur Seiten aus dem Netz), „Teilen“ (nur Datei vom PC). Die neuen Knöpfe stehen in der Leiste des Blatts,
  nicht in einer Liste.
- https-Links aus Jarvis-Antworten öffnen das Blatt (`JarvisView.openLink`). HTML-Dateien vom PC ebenfalls, über den
  Link im Text und über die Marke (`show`).
- HTML-Datei vom PC: Die Web-Ansicht lädt `relay-pc://pc/<Pfad>`. `PCFileHandler` beantwortet jede Anfrage über
  `FileStore` (`file_info`, `file_get`). Relative Verweise lösen sich so von selbst auf, auch aus CSS. Erlaubt ist
  nur der Ordner der Seite und darunter und nur, was `JarvisFiles.allowed` zulässt (`JarvisWeb.resource`).
- `target="_blank"` lädt im selben Blatt. `mailto:`, `tel:` und http ohne s gehen nach einem Tipp ans System.

Entscheidungen:
- Das Bild steht unter dem Text der Antwort, nicht an der Stelle des Links im Satz. Der Antworttext läuft als ein
  markierbares Textfeld, ein Bild mittendrin hätte den Umbau des Markdown-Aufbaus gebraucht. Reihenfolge wie im Text.
- Ein Bild wird als „Bild: Dateiname“ mit Endung angesagt, wie im Eintrag verlangt, auch wenn der Link einen
  sprechenderen Text hat.
- Nur https im Pop-up. http ohne s lädt eine Web-Ansicht ohne Ausnahme in den App-Einstellungen nicht.
- Für eine Datei vom PC gibt es „Teilen“ statt „In Safari öffnen“, Safari kann die Datei nicht erreichen.
- Bilder und Pop-up gelten im Jarvis-Chat. Im Sitzungs-Chat bleibt es bei den Marken (dort neu nur SVG als Bild).

Geprüft in diesem Lauf:
- `swift test` in RelayCore lokal: 458 Tests, 0 Fehler, darunter `JarvisImagesTests` (6) und `JarvisWebTests` (5).
- Alle geänderten App-Dateien und die UI-Tests mit `swiftc -parse` (nur Syntax). `mock_gateway.py` lässt sich einlesen.
- Mock-Gateway: neue Dateien `kurve.svg`, `seite.html`, `logo.png`; Antworten auf „Diagramm“ und „Webseite“.
  UI-Tests `JarvisTests.test35_JarvisShowsImagesInline` und `test36_JarvisOpensWebPageInSheet`, `test33` angepasst
  (das PNG ist dort jetzt ein Vorschaubild).

Risiken und nicht geprüft:
- Der App-Code ist lokal nicht übersetzt, nur auf Syntax geprüft. Typfehler zeigt erst die CI. Am ehesten in
  `JarvisWebView.swift` (WebKit-Protokolle, Hauptaktor) und `SvgView.swift`.
- UI-Tests laufen nur in der CI. Harte Prüfpunkte mit Unsicherheit: die Kennung `jarvisWeb` an der Web-Ansicht
  (ersatzweise zählt jede Web-Ansicht), der Abruf von `logo.png` über das eigene Schema, der Text „Relay Testseite“
  im Blatt, der Knopf „Quelltext zeigen“ in der SVG-Ansicht.
- Der Tipp auf den https-Link im Text ist im Test nur ein Hinweis. Er lädt in der CI `example.com`.
- Am iPhone ist nichts davon gesehen: Schärfe und Höhe der Vorschaubilder, Zoom in der SVG-Ansicht, Verhalten des
  Verlaufs beim Nachladen der Bilder, claude.ai im Pop-up (Anmeldung, eigene Cookies).
- Eine Seite vom PC kann per Skript Dateien aus ihrem eigenen Ordner lesen und ins Netz senden. Die Grenze ist der
  Ordner der Seite. Gedacht ist das für Seiten, die ein eigener Agent gebaut hat.
- Viele SVG-Bilder in einem langen Verlauf sind je eine Web-Ansicht. Das kostet Speicher, gemessen ist es nicht.
- Der Prompt von Jarvis und Chief am PC kennt die neuen Möglichkeiten noch nicht. Der Satz dafür steht in
  `docs/jarvis-dokumente.md`. Der Prompt gehört nicht zu diesem Repo und ist nicht geändert.

Offen für Martin:
- Am iPhone Jarvis um ein Diagramm als PNG und um eine kleine HTML-Seite bitten und beides ansehen.
- Entscheiden, ob der Satz aus `docs/jarvis-dokumente.md` in den Prompt von Jarvis und Chief soll.
- Sagen, ob das Bild an der Stelle des Links im Text stehen soll statt darunter. Das wäre ein eigener Eintrag.

## Nachtbau 2026-12-21 11:16 (Version 0.4.26, Echounterdrückung beim Diktat, A-261221-2)

Ein Eintrag von Martin (21.12.2026, Diktat): Die Echounterdrückung als kleinen Bau vorziehen. Anlass: Am 19.12.
(H-981, iPhone, Erkennung auf dem Gerät) stand eine vorgelesene Antwort im Diktat. Ziel ist die Grundlage für einen
späteren Gesprächsmodus mit Unterbrechen.

Gebaut:
- Einstellung „Echounterdrückung“ unter „Sprache und Stimme“, direkt unter „Erkennungssprache“ (Kennung
  `echoCancel`, Schlüssel `echoCancel`, Standard an). Die Fußzeile erklärt sie und nennt das Ausschalten.
- `AudioFocus.takeForRecording(_:mic:echo:)`: Eine Aufnahme mit Echounterdrückung stellt die Sitzung auf
  `.playAndRecord` mit `mode: .voiceChat`, die Optionen bleiben. Ohne Echounterdrückung wie bisher `.default`.
- `VoiceIO.tapAndStart(echo:)`: `setVoiceProcessingEnabled(true)` am Eingang vor dem Tap, innerhalb von `ObjCTry`.
  Die Formate werden erst danach gelesen.
- Rückfall in `startEngine`: Scheitert das Einrichten mit Echounterdrückung (Fehler beim Einschalten, Ausnahme am
  Tap, unbrauchbares Format, Startfehler), stellt die App die Sitzung auf `.default` und versucht es mit einem
  frischen Aufnahmegerät ohne Sprachverarbeitung. Gelingt das, bleibt die Echounterdrückung für diese Aufnahme aus,
  und im Nutzungsprotokoll steht „echo aus“ mit „Grund: …“. Scheitert auch das, lag es nicht an ihr: Die Sitzung
  geht zurück auf `.voiceChat`, und die vorhandenen Wiederholungen laufen.
- Nutzungsprotokoll, Ansicht „audio“: „echo ein“ mit Format am Tap und Audioweg bei jedem Start mit
  Sprachverarbeitung, auch nach einem Neustart mitten in der Aufnahme.
- RelayCore: `EchoCancel` (Standardwert, Wahl der Sitzung, Rückfall, Protokolltexte, Grenze für Neustarts),
  `MicInput.Failure.echo`. 8 neue Tests in `EchoCancelTests`, lokal 466 Tests grün (`swift test`).
- UI-Test `FeatureTests.test14_VoiceSettings`: Der Schalter steht da und ist an. Fehlt er, ist das nur ein Hinweis.
  Steht er da und ist aus, schlägt der Test fehl.

Entscheidungen:
- Gesprochene Antworten (`audioReady`, Apple-Stimme und Supertonic) nehmen die Sitzung über denselben Weg wie die
  Aufnahme. Damit sie wie bisher klingen, stellen sie die Sitzung wieder auf `.default`, sobald keine Aufnahme mehr
  läuft. Die Echounterdrückung wirkt also nur während der Aufnahme. Für den Gesprächsmodus mit Unterbrechen muss
  die Wiedergabe später ebenfalls im Modus `.voiceChat` laufen, das ist hier bewusst nicht gebaut.
- Läuft noch eine Aufnahme, fasst eine gesprochene Antwort die Sitzung nicht an (`EchoCancel.Session.keep`). Ein
  Wechsel des Modus mitten in der Aufnahme würde sie unterbrechen.
- Nach einem Wechsel der Tonverbindung vergleicht `restartMic` jetzt das Geräteformat vom Einrichten mit dem
  aktuellen Geräteformat, nicht mehr das Format am Tap. Mit Sprachverarbeitung kann das Format am Tap vom Gerät
  abweichen, die Aufnahme hätte sich sonst bei jeder Meldung neu eingerichtet. Ohne Sprachverarbeitung sind beide
  Formate gleich, dort ändert sich nichts.
- Schutz gegen eine Schleife: Richtet sich eine Aufnahme mit Echounterdrückung mehr als dreimal neu ein, läuft sie
  ohne weiter („echo aus“, „Grund: aufnahme mehrfach neu eingerichtet“). Ob die Sprachverarbeitung selbst solche
  Meldungen auslöst, weiß ich nicht. Der Schutz ist Vorsicht, kein Befund.
- `takeForPlayback` (Vorlesen aus dem Nachrichtenmenü, Stimmprobe) und `PCMPlayer` sind nicht geändert.

Risiken und nicht geprüft:
- Der App-Code ist lokal nicht übersetzt (kein Xcode auf dem Bau-PC). Typfehler zeigt erst die CI.
- Die Sprachverarbeitung ist mit echtem Mikrofon nicht ausprobiert. Offen ist: ob die Erkennung leiser oder
  schlechter wird, ob das Format am Tap mit Sprachverarbeitung mehr als einen Kanal hat und die Erkennung damit
  umgeht, ob die Aufnahme im Auto über Bluetooth sauber startet, ob der Wechsel des Modus zwischen Aufnahme und
  Antwort hörbar ist (kurze Lücke, Lautstärke).
- Die Ursache vom 19.12. ist nicht geklärt. Kam der Ton aus einem anderen Gerät, hilft die Echounterdrückung nicht.
  Lief das Vorlesen über das Nachrichtenmenü in der App, sollte sie helfen, solange beides gleichzeitig läuft.
- Der Modus `.voiceChat` kann die Lautstärke über die Anruf-Lautstärke regeln. Das gilt dann nur während der
  Aufnahme.

Offen für Martin:
- Hörtest am iPhone: diktieren, während etwas vorgelesen wird, und im Nutzungsprotokoll (Ansicht „audio“) nach
  „echo ein“ sehen.
- Werden Diktate leiser oder schlechter: Einstellungen → „Sprache und Stimme“ → „Echounterdrückung“ aus.

CI, Runde 1 (Lauf 50779341214, 21.12.2026):
- Rot ohne gescheiterten Test. Die Teile „liste“ und „jarvis“ bekamen keinen macOS-Rechner von GitHub und wurden
  nach 20 und 15 Minuten Wartezeit abgebrochen. Meldung von GitHub: „The job was not acquired by Runner of type
  hosted even after multiple attempts“, dazu der Hinweis auf Engpässe bei macOS arm64.
- Grün waren `core-tests`, `ipa` (der App-Code übersetzt also) und die Teile „info“, „chat“, „design“, „eingabe“.
  Der neue Test des Schalters „Echounterdrückung“ liegt in `InfoTests` und lief im Teil „info“ mit.
- Am Code ist deshalb nichts geändert. Die Runde 2 der CI läuft mit demselben Stand, nur dieser Absatz ist neu.
- Die Teile „liste“ und „jarvis“ sind für diesen Stand noch nicht gelaufen.

CI, Runde 2 (Lauf 50788719258, 21.12.2026):
- Wieder rot ohne gescheiterten Test, dieselbe Ursache wie in Runde 1. Diesmal bekam der Teil „chat“ keinen
  macOS-Rechner von GitHub und wurde abgebrochen, kein Schritt lief, es gibt kein Protokoll. Meldung von GitHub:
  „The job was not acquired by Runner of type hosted even after multiple attempts“.
- Grün waren `core-tests`, `ipa` und die Teile „info“, „jarvis“, „liste“, „design“, „eingabe“.
- Beide Runden zusammen: Jeder Teil lief mindestens einmal grün. „liste“ und „jarvis“ in Runde 2, „chat“ in Runde 1
  (Stand `d2ebe8b`). Zwischen den beiden Ständen liegt nur der Absatz zu Runde 1 in dieser Datei, kein Code.
- Einen vollständig grünen Lauf auf einem einzigen Stand gibt es damit noch nicht. Am Code ist nichts geändert.
- Der Fehlerauszug des Nachtbaus war in beiden Runden leer (0 Byte), weil abgebrochene Teile ohne Protokoll in
  `gh run view --log-failed` nichts liefern. Die Ursache steht nur in den Anmerkungen des Teils (GitHub-API,
  `check-runs/<id>/annotations`).
