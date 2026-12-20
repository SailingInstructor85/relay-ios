import XCTest
@testable import RelayCore

final class JarvisWebTests: XCTestCase {
    func testWhichLinksOpenInThePopup() {
        XCTAssertEqual(JarvisWeb.page(for: "https://claude.ai/public/artifacts/abc"), .web("https://claude.ai/public/artifacts/abc"))
        XCTAssertEqual(JarvisWeb.page(for: "HTTPS://Example.com"), .web("HTTPS://Example.com"))
        XCTAssertEqual(JarvisWeb.page(for: "~/Dokumente/Auswertung/seite.html"), .local("~/Dokumente/Auswertung/seite.html"))
        XCTAssertEqual(JarvisWeb.page(for: "~/Dokumente/seite.html", home: "/home/martin"), .local("/home/martin/Dokumente/seite.html"))
        XCTAssertEqual(JarvisWeb.page(for: "file:///home/m/Mein%20Ordner/index.HTM"), .local("/home/m/Mein Ordner/index.HTM"))
        // nicht ins Pop-up: http ohne s, www. wird zu https, andere Schemata, andere Dateien, versteckte Ordner, außerhalb des Home
        XCTAssertNil(JarvisWeb.page(for: "http://example.com/a"))
        XCTAssertEqual(JarvisWeb.page(for: "www.example.com/a"), .web("https://www.example.com/a"))
        XCTAssertNil(JarvisWeb.page(for: "mailto:a@example.com"))
        XCTAssertNil(JarvisWeb.page(for: "~/Dokumente/bericht.pdf"))
        XCTAssertNil(JarvisWeb.page(for: "~/.cache/seite.html"))
        XCTAssertNil(JarvisWeb.page(for: "/etc/seite.html"))
        XCTAssertNil(JarvisWeb.page(for: "https://"))
        XCTAssertNil(JarvisWeb.page(for: "#anker"))
    }

    func testLocalURLRoundTrip() {
        let page = "/home/martin/Dokumente/Mein Bericht/Übersicht 100%.html"
        let url = JarvisWeb.localURL(page)
        XCTAssertTrue(url.hasPrefix("relay-pc://pc/home/martin/Dokumente/Mein%20Bericht/"), url)
        XCTAssertFalse(url.contains(" "))
        XCTAssertEqual(JarvisWeb.resource(url, page: page), page)
        XCTAssertEqual(JarvisWeb.resource(JarvisWeb.localURL("~/a/seite.html"), page: "~/a/seite.html"), "~/a/seite.html")
    }

    func testResourcesOnlyFromThePagesFolder() {
        let page = "/home/martin/Dokumente/Bericht/seite.html"
        XCTAssertEqual(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht/logo.png", page: page), "/home/martin/Dokumente/Bericht/logo.png")
        XCTAssertEqual(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht/bilder/a%20b.jpg?v=3#x", page: page), "/home/martin/Dokumente/Bericht/bilder/a b.jpg")
        XCTAssertEqual(JarvisWeb.resource("RELAY-PC://PC/home/martin/Dokumente/Bericht/stil.css", page: page), "/home/martin/Dokumente/Bericht/stil.css")
        // nicht: ein Ordner höher (auch über ..), ein Nachbarordner mit gleichem Anfang, versteckte Ordner, Schlüssel,
        // Dateien ohne Endung, fremder Rechnername, fremdes Schema
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/geheim.png", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht/../geheim.png", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht/%2e%2e/geheim.png", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht2/a.png", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht/.git/a.png", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht/server.key", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht/daten", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/home/martin/Dokumente/Bericht/", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://anders/home/martin/Dokumente/Bericht/logo.png", page: page))
        XCTAssertNil(JarvisWeb.resource("https://pc/home/martin/Dokumente/Bericht/logo.png", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc", page: page))
        XCTAssertNil(JarvisWeb.resource("relay-pc://pc/etc/passwd.txt", page: "/etc/seite.html"))
    }

    func testMimeAndText() {
        XCTAssertEqual(JarvisWeb.mime("/a/seite.html"), "text/html")
        XCTAssertEqual(JarvisWeb.mime("/a/stil.CSS"), "text/css")
        XCTAssertEqual(JarvisWeb.mime("/a/app.js"), "text/javascript")
        XCTAssertEqual(JarvisWeb.mime("/a/logo.png"), "image/png")
        XCTAssertEqual(JarvisWeb.mime("/a/kurve.svg"), "image/svg+xml")
        XCTAssertEqual(JarvisWeb.mime("/a/schrift.woff2"), "font/woff2")
        XCTAssertEqual(JarvisWeb.mime("/a/daten.bin"), "application/octet-stream")
        XCTAssertTrue(JarvisWeb.isText("text/html"))
        XCTAssertTrue(JarvisWeb.isText("image/svg+xml"))
        XCTAssertFalse(JarvisWeb.isText("image/png"))
    }

    func testTitleAndNavigation() {
        XCTAssertEqual(JarvisWeb.title(.local("/home/m/Dokumente/Mein Bericht.html")), "Mein Bericht.html")
        XCTAssertEqual(JarvisWeb.title(.web("https://www.example.com/a/b?c=1")), "example.com")
        XCTAssertEqual(JarvisWeb.title(.web("https://claude.ai")), "claude.ai")
        XCTAssertTrue(JarvisWeb.staysInside("https://example.com/"))
        XCTAssertTrue(JarvisWeb.staysInside("relay-pc://pc/home/m/a.html"))
        XCTAssertTrue(JarvisWeb.staysInside("about:blank"))
        XCTAssertFalse(JarvisWeb.staysInside("http://example.com/"))
        XCTAssertFalse(JarvisWeb.staysInside("mailto:a@example.com"))
        XCTAssertFalse(JarvisWeb.staysInside("tel:+4989123"))
    }
}
