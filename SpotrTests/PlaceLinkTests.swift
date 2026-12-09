import XCTest
@testable import Spotr

/// Odkaz na jedno misto z Map (od 2026-12-09). Jen vymyslene odkazy a souradnice v Praze, bez site.
final class PlaceLinkTests: XCTestCase {
    private func place(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> PlaceLink.Place? {
        guard case .place(let p) = PlaceLink.parse(text) else {
            XCTFail("Neni misto: \(text) -> \(String(describing: PlaceLink.parse(text)))", file: file, line: line)
            return nil
        }
        return p
    }

    private func assertPlace(_ text: String, _ lat: Double, _ lon: Double, name: String? = nil,
                             file: StaticString = #filePath, line: UInt = #line) {
        guard let p = place(text, file: file, line: line) else { return }
        XCTAssertEqual(p.latitude, lat, accuracy: 0.00001, "sirka: \(text)", file: file, line: line)
        XCTAssertEqual(p.longitude, lon, accuracy: 0.00001, "delka: \(text)", file: file, line: line)
        XCTAssertEqual(p.name, name, "jmeno: \(text)", file: file, line: line)
    }

    // MARK: Google

    func testGoogleQueryCoordinates() {
        assertPlace("https://maps.google.com/?q=50.0875,14.4213", 50.0875, 14.4213)
        assertPlace("https://maps.google.com/maps?q=loc:50.0875,14.4213", 50.0875, 14.4213)
        assertPlace("https://www.google.com/maps?ll=50.0875,14.4213&z=17", 50.0875, 14.4213)
        assertPlace("https://www.google.com/maps/search/?api=1&query=50.0875%2C14.4213", 50.0875, 14.4213)
        assertPlace("https://www.google.cz/maps?q=50.0875,+14.4213", 50.0875, 14.4213)
    }

    func testGoogleMapCenter() {
        assertPlace("https://www.google.com/maps/@50.0875,14.4213,17z", 50.0875, 14.4213)
        assertPlace("https://www.google.com/maps/@50.0875,14.4213,120m/data=!3m1!1e3", 50.0875, 14.4213)
    }

    func testGooglePlaceExactBeatsCenter() {
        let link = "https://www.google.com/maps/place/Vymyslen%C3%BD+park/@50.0900,14.4100,15z/data=!4m6!3m5!1s0x0:0x0!8m2!3d50.0875!4d14.4213!16s%2Fg%2F000"
        assertPlace(link, 50.0875, 14.4213, name: "Vymyslený park")
    }

    func testGooglePlaceWithoutExact() {
        assertPlace("https://www.google.com/maps/place/Demo+Plaza/@50.0811,14.4280,17z", 50.0811, 14.4280, name: "Demo Plaza")
    }

    func testGooglePlaceCoordinatesInPath() {
        assertPlace("https://www.google.com/maps/place/50.0875,14.4213/@50.0875,14.4213,17z", 50.0875, 14.4213)
        // Pripnuty spendlik se stupni v ceste
        assertPlace("https://www.google.com/maps/place/50%C2%B005'15.0%22N+14%C2%B025'16.7%22E/@50.0875,14.4213,17z/data=!3m1!4b1!4m4!3m3!8m2!3d50.0875!4d14.421306",
                    50.0875, 14.421306)
    }

    func testGoogleSearchPath() {
        assertPlace("https://www.google.com/maps/search/50.0875,+14.4213", 50.0875, 14.4213)
        assertPlace("https://www.google.com/maps/search/50.0875,+14.4213?entry=tts", 50.0875, 14.4213)
    }

    func testGoogleNameOnlyNeedsSearch() {
        let parsed = PlaceLink.parse("https://maps.google.com/?q=Demo+skatepark,+Vymyslena+12,+Praha&ftid=0x0:0x1")
        XCTAssertEqual(parsed, .search(query: "Demo skatepark, Vymyslena 12, Praha", near: nil, name: nil))
    }

    func testGoogleConsentPage() {
        let inner = "https://www.google.com/maps/place/Demo/@50.0875,14.4213,17z"
        let consent = "https://consent.google.com/m?continue=" + inner.addingPercentEncoding(withAllowedCharacters: .alphanumerics)! + "&gl=CZ"
        assertPlace(consent, 50.0875, 14.4213, name: "Demo")
    }

    func testMyMapsIsNotAPlace() {
        XCTAssertNil(PlaceLink.parse("https://www.google.com/maps/d/viewer?mid=1AbCdEf&ll=50.08,14.42&z=12"))
    }

    // MARK: Zkracene odkazy

    func testShortLinks() {
        for link in ["https://maps.app.goo.gl/AbCdEf123", "https://goo.gl/maps/AbCdEf123", "https://maps.apple/p/AbCdEf.123"] {
            XCTAssertEqual(PlaceLink.parse(link), .shortLink(URL(string: link)!), link)
        }
        XCTAssertFalse(PlaceLink.isShortLink(URL(string: "https://goo.gl/AbCd")!))
    }

    func testSharedTextNameAndShortLink() {
        // Po rozbaleni zkraceneho odkazu se jmeno vezme z textu sdileni.
        let text = "Demo skatepark\nVymyšlená 12, 170 00 Praha 7\nhttps://maps.app.goo.gl/AbCdEf123"
        XCTAssertEqual(PlaceLink.parse(text), .shortLink(URL(string: "https://maps.app.goo.gl/AbCdEf123")!))
        let long = URL(string: "https://maps.google.com/?q=50.1001,14.4202&ftid=0x0:0x1")!
        XCTAssertEqual(PlaceLink.parse(url: long, sharedText: text),
                       .place(.init(latitude: 50.1001, longitude: 14.4202, name: "Demo skatepark")))
    }

    func testDroppedPinHasNoName() {
        assertPlace("Dropped pin\nhttps://maps.google.com/?q=50.0875,14.4213", 50.0875, 14.4213)
        assertPlace("Umístěný špendlík\nhttps://maps.google.com/?q=50.0875,14.4213", 50.0875, 14.4213)
    }

    // MARK: Apple

    func testAppleMaps() {
        assertPlace("https://maps.apple.com/?ll=50.0875,14.4213&q=Demo%20Plaza", 50.0875, 14.4213, name: "Demo Plaza")
        assertPlace("https://maps.apple.com/?address=Vymyslena%2012,%20Praha&ll=50.0875,14.4213&q=Demo", 50.0875, 14.4213, name: "Demo")
        assertPlace("https://maps.apple.com/place?coordinate=50.0875,14.4213&name=Demo%20Ledge", 50.0875, 14.4213, name: "Demo Ledge")
        assertPlace("https://maps.apple.com/?ll=50.0875,14.4213&q=Dropped%20Pin", 50.0875, 14.4213)
        assertPlace("https://maps.apple.com/?q=50.0875,14.4213", 50.0875, 14.4213)
    }

    func testAppleAddressNeedsSearch() {
        XCTAssertEqual(PlaceLink.parse("https://maps.apple.com/?address=Vymyslena%2012,%20Praha"),
                       .search(query: "Vymyslena 12, Praha", near: nil, name: nil))
        XCTAssertEqual(PlaceLink.parse("https://maps.apple.com/?q=Demo%20Plaza&sll=50.08,14.42"),
                       .search(query: "Demo Plaza", near: .init(latitude: 50.08, longitude: 14.42), name: "Demo Plaza"))
    }

    // MARK: Hole souradnice a geo:

    func testBareCoordinates() {
        assertPlace("50.0875, 14.4213", 50.0875, 14.4213)
        assertPlace("50.0875 14.4213", 50.0875, 14.4213)
        assertPlace("50.0875N, 14.4213E", 50.0875, 14.4213)
        assertPlace("50.0875° N, 14.4213° E", 50.0875, 14.4213)
        assertPlace("N 50.0875 E 14.4213", 50.0875, 14.4213)
        assertPlace("-33.8688, 151.2093", -33.8688, 151.2093)
        assertPlace("33.8688S 70.6693W", -33.8688, -70.6693)
    }

    func testDegreesMinutesSeconds() {
        assertPlace("50°05'15.0\"N 14°25'16.8\"E", 50.0875, 14.4213333)
        assertPlace("50° 5.25' N, 14° 25.28' E", 50.0875, 14.4213333)
    }

    func testCoordinatesWithNameAbove() {
        assertPlace("Demo ledge za školou\n50.0875, 14.4213", 50.0875, 14.4213, name: "Demo ledge za školou")
    }

    func testGeoURI() {
        assertPlace("geo:50.0875,14.4213", 50.0875, 14.4213)
        assertPlace("geo:50.0875,14.4213?z=17", 50.0875, 14.4213)
        assertPlace("geo:0,0?q=50.0875,14.4213(Demo%20Rail)", 50.0875, 14.4213, name: "Demo Rail")
        XCTAssertEqual(PlaceLink.parse("geo:0,0?q=Demo+Plaza"), .search(query: "Demo Plaza", near: nil, name: nil))
    }

    // MARK: Co neni misto

    func testNotAPlace() {
        XCTAssertNil(PlaceLink.parse(""))
        XCTAssertNil(PlaceLink.parse("Ahoj, sraz v sobotu ve 14.30"))
        XCTAssertNil(PlaceLink.parse("https://example.com/maps/place/x"))
        XCTAssertNil(PlaceLink.parse("Praha 7, 170 00"))
        XCTAssertNil(PlaceLink.parse("99.5, 14.42"))
        XCTAssertNil(PlaceLink.parse("0.0, 0.0"))
        XCTAssertNil(PlaceLink.parse("https://www.google.com/maps?cid=1234567890"))
        XCTAssertTrue(PlaceLink.isMapLink(URL(string: "https://www.google.com/maps?cid=1234567890")!))
        XCTAssertFalse(PlaceLink.isMapLink(URL(string: "https://example.com/maps")!))
    }

    func testLongLineIsNotAName() {
        let long = String(repeating: "Tohle je dlouha zprava. ", count: 6)
        assertPlace(long + "\n50.0875, 14.4213", 50.0875, 14.4213)
    }
}
