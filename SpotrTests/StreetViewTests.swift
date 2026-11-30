import XCTest
@testable import Spotr

/// Odkaz na Google Street View u spotu.
final class StreetViewTests: XCTestCase {
    func testGoogleStreetViewURL() {
        let url = StreetView.googleURL(latitude: 50.0755381, longitude: 14.4378005)
        XCTAssertEqual(
            url.absoluteString,
            "https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=50.075538,14.437800"
        )
    }

    func testNegativeCoordinatesUseDotAndMinus() {
        let url = StreetView.googleURL(latitude: -33.8567844, longitude: -151.213108)
        XCTAssertTrue(url.absoluteString.hasSuffix("viewpoint=-33.856784,-151.213108"))
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertEqual(items.first { $0.name == "map_action" }?.value, "pano")
    }
}
