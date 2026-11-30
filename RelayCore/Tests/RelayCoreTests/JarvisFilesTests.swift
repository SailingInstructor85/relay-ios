import XCTest
@testable import RelayCore

final class JarvisFilesTests: XCTestCase {
    func testMarkdownLinkCodeSpanAndBarePath() {
        let a = """
        Hier ist der Kostenvoranschlag: [Kostenvoranschlag](~/Dokumente/Auto/kva.pdf).
        Das Foto liegt unter `/home/martin/Dokumente/Mein Auto/schaden 1.jpg` und die Rechnung unter /home/martin/Dokumente/Auto/rechnung.pdf.
        """
        XCTAssertEqual(JarvisFiles.paths(in: a), ["~/Dokumente/Auto/kva.pdf", "/home/martin/Dokumente/Mein Auto/schaden 1.jpg", "/home/martin/Dokumente/Auto/rechnung.pdf"])
    }

    func testHomeExpandsTildeAndMergesDuplicates() {
        // dieselbe Datei einmal mit ~ und einmal ausgeschrieben: eine Marke
        let a = "Siehe [KVA](~/Dokumente/kva.pdf), also `/home/martin/Dokumente/kva.pdf`."
        XCTAssertEqual(JarvisFiles.paths(in: a, home: "/home/martin"), ["/home/martin/Dokumente/kva.pdf"])
        XCTAssertEqual(JarvisFiles.paths(in: a), ["~/Dokumente/kva.pdf", "/home/martin/Dokumente/kva.pdf"])
    }

    func testLinkWithSpacesNeedsAngleBrackets() {
        let a = "Bitte: [Vertrag](<~/Dokumente/zweites Gehirn/Vertrag 2026.pdf>) und [Bild](</home/m/Bilder/Köln (1).png> \"Titel\")"
        XCTAssertEqual(JarvisFiles.paths(in: a), ["~/Dokumente/zweites Gehirn/Vertrag 2026.pdf", "/home/m/Bilder/Köln (1).png"])
        // eingebundenes Bild und file://-Adresse zählen auch, %20 wird gelesen
        XCTAssertEqual(JarvisFiles.paths(in: "![Scan](~/Scans/a.png) [b](file:///home/m/Mein%20Ordner/b.pdf)"), ["~/Scans/a.png", "/home/m/Mein Ordner/b.pdf"])
    }

    func testLineSuffixSentenceEndAndDots() {
        XCTAssertEqual(JarvisFiles.paths(in: "Steht in `~/Projekte/app/main.py:42`."), ["~/Projekte/app/main.py"])
        XCTAssertEqual(JarvisFiles.paths(in: "Abgelegt in ~/Dokumente/a/../b/brief.pdf."), ["~/Dokumente/b/brief.pdf"])
        XCTAssertEqual(JarvisFiles.paths(in: "(siehe /home/m/Dokumente/x.pdf)"), ["/home/m/Dokumente/x.pdf"])
        XCTAssertEqual(JarvisFiles.paths(in: "**~/Dokumente/fett.pdf**"), ["~/Dokumente/fett.pdf"])
    }

    func testOnlyFilesFromHome() {
        // Ordner, Dateien ohne Endung, relative Pfade, /tmp, /etc, /root und Webadressen sind keine Dokumente
        let a = """
        Ordner `~/Dokumente/Auto/`, Skript `~/bin/start`, relativ `docs/nachtlog.md`, `/tmp/x.pdf`, `/etc/hosts.txt`, `/root/a.pdf`,
        https://example.com/home/martin/a.pdf und https://example.com/~martin/b.pdf, dazu km/h und und/oder.
        """
        XCTAssertEqual(JarvisFiles.paths(in: a), [])
        XCTAssertEqual(JarvisFiles.paths(in: "Ohne Schrägstrich kein Pfad."), [])
        XCTAssertFalse(JarvisFiles.allowed("/home/a.pdf"))
        XCTAssertFalse(JarvisFiles.allowed("~/../etc/a.pdf"))
        XCTAssertNil(JarvisFiles.clean("~/../../etc/passwd.txt"))
    }

    func testNothingHiddenNothingSecret() {
        for p in ["~/.ssh/id_rsa.pub", "~/.config/app/einstellungen.json", "/home/m/.local/share/notifyd/uploads/a.pdf", "~/Dokumente/.geheim/a.pdf",
                  "~/Dokumente/server.pem", "~/Dokumente/tresor.kdbx", "~/Projekte/app/prod.env", "~/Dokumente/Passwörter.txt",
                  "~/Dokumente/passwort-liste.pdf", "~/Dokumente/Zugangsdaten Bank.pdf", "~/Dokumente/client_secret.json", "~/Dokumente/id_ed25519.txt"] {
            XCTAssertFalse(JarvisFiles.allowed(p), p)
            XCTAssertEqual(JarvisFiles.paths(in: "Datei: `\(p)`"), [], p)
        }
        for p in ["~/Dokumente/kva.pdf", "/home/m/Bilder/foto.HEIC", "~/Dokumente/zweites Gehirn/Notiz.md", "~/a.txt"] {
            XCTAssertTrue(JarvisFiles.allowed(p), p)
        }
    }

    func testCodeBlocksAreSkippedAndCountIsLimited() {
        let a = """
        Ausgabe:
        ```
        /home/m/Dokumente/liste1.pdf
        /home/m/Dokumente/liste2.pdf
        ```
        Gemeint ist `/home/m/Dokumente/echt.pdf`.
        """
        XCTAssertEqual(JarvisFiles.paths(in: a), ["/home/m/Dokumente/echt.pdf"])
        let many = (1...10).map { "`~/Dokumente/d\($0).pdf`" }.joined(separator: ", ")
        let got = JarvisFiles.paths(in: many)
        XCTAssertEqual(got.count, JarvisFiles.maxPerAnswer)
        XCTAssertEqual(got.first, "~/Dokumente/d1.pdf")
    }

    func testCodeSpanMustBeThePathItself() {
        // ein Befehl in Code-Zeichen ist kein Dokument, auch wenn ein Pfad darin vorkommt, der eigene Pfad schon
        XCTAssertEqual(JarvisFiles.paths(in: "Starte `python3 ~/Projekte/app/run.py --schnell`."), [])
        XCTAssertEqual(JarvisFiles.paths(in: "Starte ` ~/Projekte/app/run.py `."), ["~/Projekte/app/run.py"])
    }
}
