import XCTest
@testable import RelayCore

final class JarvisImagesTests: XCTestCase {
    func testWhichFilesAreImages() {
        for n in ["a.png", "b.JPG", "c.jpeg", "d.svg", "~/Bilder/e.webp", "/home/m/f.heic", "g.gif"] {
            XCTAssertTrue(JarvisImages.isImage(n), n)
        }
        for n in ["a.pdf", "b.html", "c.txt", "png", "d.png.zip", "ordner/"] {
            XCTAssertFalse(JarvisImages.isImage(n), n)
        }
        XCTAssertTrue(JarvisImages.isSvg("Kurve.SVG"))
        XCTAssertFalse(JarvisImages.isSvg("kurve.png"))
    }

    func testSpokenSaysImageAndNameNotPath() {
        // Markdown-Link, eingebundenes Bild, Code-Zeichen und freier Pfad
        XCTAssertEqual(JarvisImages.spoken("Hier ist das [Diagramm](~/Dokumente/Auswertung/umsatz.png)."), "Hier ist das Bild: umsatz.png.")
        XCTAssertEqual(JarvisImages.spoken("![Umsatz](<~/Dokumente/Mein Ordner/umsatz 2026.jpg>)"), "Bild: umsatz 2026.jpg")
        XCTAssertEqual(JarvisImages.spoken("Es liegt unter `/home/martin/Bilder/kurve.svg`, schau mal."), "Es liegt unter Bild: kurve.svg, schau mal.")
        XCTAssertEqual(JarvisImages.spoken("Siehe ~/Bilder/foto.jpeg."), "Siehe Bild: foto.jpeg.")
        XCTAssertEqual(JarvisImages.spoken("[a](~/x/a.png) und [b](~/x/b.png)"), "Bild: a.png und Bild: b.png")
    }

    func testSpokenLeavesEverythingElse() {
        // andere Dateien, Webadressen, versteckte Ordner und Text ohne Pfad bleiben unverändert
        for t in ["Der [Bericht](~/Dokumente/bericht.pdf) ist fertig.", "Siehe https://example.com/bild.png und [Seite](https://example.com/a.png).",
                  "`~/.config/geheim.png` bleibt am PC.", "Kein Pfad, nur km/h und und/oder.", "Relativ: docs/bild.png", "`convert ~/a.png ~/b.png`"] {
            XCTAssertEqual(JarvisImages.spoken(t), t)
        }
    }

    func testReadAloudAndStreamedSentenceUseIt() {
        let read = ReadAloud.cleaned("Fertig.\n\n![Umsatz](~/Dokumente/umsatz.png)\n\nUnd der [Verlauf](~/Dokumente/verlauf.svg) dazu, außerdem `~/Dokumente/kva.pdf`.")
        XCTAssertEqual(read, "Fertig.\n\nBild: umsatz.png\n\nUnd der Bild: verlauf.svg dazu, außerdem kva.pdf.")
    }

    func testSvgAspect() {
        XCTAssertEqual(JarvisImages.svgAspect("<?xml version=\"1.0\"?>\n<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"460.8pt\" height=\"345.6pt\" viewBox=\"0 0 100 100\">")!, 460.8 / 345.6, accuracy: 0.0001)
        XCTAssertEqual(JarvisImages.svgAspect("<svg viewBox='0 0 800 200' xmlns='http://www.w3.org/2000/svg'><rect stroke-width=\"3\"/></svg>")!, 4, accuracy: 0.0001)
        XCTAssertEqual(JarvisImages.svgAspect("<svg width=\"100%\" height=\"100%\" viewBox=\"0,0,300,600\">")!, 0.5, accuracy: 0.0001)
        // verschiedene Einheiten: nur die viewBox zählt
        XCTAssertEqual(JarvisImages.svgAspect("<svg width=\"10cm\" height=\"300px\" viewBox=\"0 0 50 100\">")!, 0.5, accuracy: 0.0001)
        XCTAssertNil(JarvisImages.svgAspect("<svg xmlns=\"http://www.w3.org/2000/svg\"><circle r=\"4\"/></svg>"))
        XCTAssertNil(JarvisImages.svgAspect("kein Bild"))
        XCTAssertNil(JarvisImages.svgAspect("<svg width=\"0\" height=\"10\">"))
        // die Breite eines Kindelements zählt nicht
        XCTAssertNil(JarvisImages.svgAspect("<svg><rect width=\"10\" height=\"5\"/></svg>"))
    }

    func testSvgPage() {
        let page = JarvisImages.svgPage(fileName: "meine kurve's.svg", zoom: false)
        XCTAssertTrue(page.contains("src='meine%20kurve%27s.svg'"), page)
        XCTAssertTrue(page.contains("user-scalable=no"))
        XCTAssertTrue(JarvisImages.svgPage(fileName: "a.svg", zoom: true).contains("user-scalable=yes"))
    }
}
