import XCTest
import MapKit
@testable import Spotr

/// Hledani na mape (lupa): druh mista, zoom podle druhu, jen adresy bez podniku. Mista jsou vymyslena.
final class PlaceSearchTests: XCTestCase {
    typealias F = PlaceSearchRules.Fields

    func testKindFromMostDetailedField() {
        XCTAssertEqual(PlaceSearchRules.kind(of: F(houseNumber: "12", street: "Dlouha", city: "Mesto")), .address)
        XCTAssertEqual(PlaceSearchRules.kind(of: F(street: "Dlouha", district: "Horni", city: "Mesto")), .street)
        XCTAssertEqual(PlaceSearchRules.kind(of: F(district: "Horni", city: "Mesto", country: "Zeme")), .district)
        XCTAssertEqual(PlaceSearchRules.kind(of: F(city: "Mesto", region: "Kraj", country: "Zeme")), .city)
        XCTAssertEqual(PlaceSearchRules.kind(of: F(region: "Kraj", country: "Zeme")), .region)
        XCTAssertEqual(PlaceSearchRules.kind(of: F(country: "Zeme")), .country)
    }

    func testEmptyFieldsDoNotCount() {
        XCTAssertEqual(PlaceSearchRules.kind(of: F(houseNumber: " ", street: "", city: "Mesto")), .city)
        // Uplne prazdny vysledek: radsi zoom jako na mesto nez na dum.
        XCTAssertEqual(PlaceSearchRules.kind(of: F()), .city)
    }

    func testZoomGetsCloserForSmallerPlaces() {
        let kinds: [PlaceKind] = [.country, .region, .city, .district, .street, .address]
        let meters = kinds.map { PlaceSearchRules.meters(for: $0, radius: nil) }
        XCTAssertEqual(meters, meters.sorted(by: >))
    }

    func testRadiusIsClampedByKind() {
        // Mesto s malym polomerem neskonci na jedne ulici.
        XCTAssertEqual(PlaceSearchRules.meters(for: .city, radius: 100), PlaceKind.city.meterRange.lowerBound)
        // Adresa s velkym polomerem neukaze cele mesto.
        XCTAssertEqual(PlaceSearchRules.meters(for: .address, radius: 5_000), PlaceKind.address.meterRange.upperBound)
        // Rozumny polomer mesta se pouzije (prumer s rezervou).
        XCTAssertEqual(PlaceSearchRules.meters(for: .city, radius: 10_000), 22_000, accuracy: 0.1)
        // Nesmyslny polomer = vychozi vyrez.
        XCTAssertEqual(PlaceSearchRules.meters(for: .street, radius: 0), PlaceKind.street.defaultMeters)
        XCTAssertEqual(PlaceSearchRules.meters(for: .street, radius: .infinity), PlaceKind.street.defaultMeters)
    }

    func testRegionIsCenteredOnPlace() {
        let center = CLLocationCoordinate2D(latitude: 50, longitude: 14)
        let region = PlaceSearchRules.region(center: center, kind: .address, radius: nil)
        XCTAssertEqual(region.center.latitude, 50, accuracy: 0.0001)
        XCTAssertEqual(region.center.longitude, 14, accuracy: 0.0001)
        XCTAssertLessThan(region.span.latitudeDelta, 0.01)
    }

    func testMapSearchDropsBusinesses() {
        XCTAssertFalse(PlaceSearchRules.keeps(.addresses, isPointOfInterest: true))
        XCTAssertTrue(PlaceSearchRules.keeps(.addresses, isPointOfInterest: false))
        // Pri pridani spotu se podniky dal hledaji (spot u obchodaku).
        XCTAssertTrue(PlaceSearchRules.keeps(.places, isPointOfInterest: true))
        XCTAssertEqual(PlaceSearchScope.addresses.completerTypes, .address)
        XCTAssertEqual(PlaceSearchScope.addresses.searchTypes, .address)
        XCTAssertTrue(PlaceSearchScope.places.completerTypes.contains(.pointOfInterest))
    }

    func testBiasRegionHasSensibleSize() {
        let center = CLLocationCoordinate2D(latitude: 50, longitude: 14)
        let tiny = PlaceSearchRules.biasRegion(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 0.001, longitudeDelta: 0.001)))
        XCTAssertEqual(tiny.span.latitudeDelta, 0.18, accuracy: 0.0001)
        let huge = PlaceSearchRules.biasRegion(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 120, longitudeDelta: 300)))
        XCTAssertEqual(huge.span.longitudeDelta, 40, accuracy: 0.0001)
        XCTAssertEqual(huge.center.latitude, 50, accuracy: 0.0001)
    }

    func testDuplicateSuggestionsShownOnce() {
        let items = ["Dlouha, Mesto", "dlouha, mesto", "Kratka, Mesto", "A", "B", "C", "D", "E"]
        let out = PlaceSearchRules.unique(items, key: { $0 })
        XCTAssertEqual(out, ["Dlouha, Mesto", "Kratka, Mesto", "A", "B", "C", "D"])
    }

    func testBusinessesNamedLikeAddressesAreHidden() {
        XCTAssertTrue(PlaceSearchRules.looksLikeBusiness(title: "Kavarna, Dlouha ulice"))
        XCTAssertTrue(PlaceSearchRules.looksLikeBusiness(title: "Obchodní Centrum Horní"))
        XCTAssertTrue(PlaceSearchRules.looksLikeBusiness(title: "Hotel Mesto"))
        XCTAssertTrue(PlaceSearchRules.looksLikeBusiness(title: "Dlouhá Nemocnice"))
        XCTAssertTrue(PlaceSearchRules.looksLikeBusiness(title: "Kavarna Drive Thru"))
        XCTAssertFalse(PlaceSearchRules.looksLikeBusiness(title: "Dlouhá 12"))
        XCTAssertFalse(PlaceSearchRules.looksLikeBusiness(title: "Horní Mesto"))
        XCTAssertFalse(PlaceSearchRules.looksLikeBusiness(title: "Springfield, IL"))
        XCTAssertFalse(PlaceSearchRules.looksLikeBusiness(title: "12, Dlouha"))
        XCTAssertFalse(PlaceSearchRules.looksLikeBusiness(title: "Hotelova"))
    }
}
