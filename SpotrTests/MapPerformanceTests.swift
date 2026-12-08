import XCTest
import MapKit
@testable import Spotr

/// Vykon mapy s tisici spotu a shluky po startu (2026-12-07): zmena pinu na miste, okraj shluku,
/// opakovani stazeni dlazdic, levne "rozpracovany". Vsechno vymyslena data.
@MainActor
final class MapPerformanceTests: XCTestCase {

    private func pin(_ id: UUID = UUID(), name: String = "Rail", type: SpotType = .railFlat,
                     lat: Double = 50.08, lon: Double = 14.43, badge: PinBadge = .none, gone: Bool = false) -> SpotPin {
        SpotPin(id: id, name: name, type: type, latitude: lat, longitude: lon, badge: badge, isGone: gone)
    }

    // MARK: Zmena pinu

    func testSamePinDoesNothing() {
        let id = UUID()
        XCTAssertEqual(PinChange.between(pin(id), pin(id)), PinChange.none)
    }

    func testNameBadgeOrStatusRedrawsInPlace() {
        let id = UUID()
        XCTAssertEqual(PinChange.between(pin(id), pin(id, name: "Jiny nazev")), .refresh)
        XCTAssertEqual(PinChange.between(pin(id), pin(id, badge: .draft)), .refresh)
        XCTAssertEqual(PinChange.between(pin(id, badge: .new), pin(id, badge: .top)), .refresh)
        XCTAssertEqual(PinChange.between(pin(id), pin(id, gone: true)), .refresh)
    }

    func testTypeOrPositionReplacesAnnotation() {
        let id = UUID()
        // Typ je barva ve shluku, poloha meni shluk: odebrat a pridat znovu.
        XCTAssertEqual(PinChange.between(pin(id), pin(id, type: .boxFlat)), .replace)
        XCTAssertEqual(PinChange.between(pin(id), pin(id, lat: 50.081)), .replace)
        XCTAssertEqual(PinChange.between(pin(id), pin(id, lon: 14.431)), .replace)
    }

    func testAnnotationUpdateKeepsIdentityAndPosition() {
        let id = UUID()
        let annotation = SpotAnnotation(pin(id))
        annotation.update(pin(id, name: "Novy", badge: .top, gone: true))
        XCTAssertEqual(annotation.id, id)
        XCTAssertEqual(annotation.name, "Novy")
        XCTAssertEqual(annotation.badge, .top)
        XCTAssertTrue(annotation.isGone)
        XCTAssertEqual(annotation.coordinate.latitude, 50.08)
    }

    // MARK: Okraj shluku

    func testClusterPieParts() {
        let parts = ClusterPie.parts([2, 0, 1, 1])
        XCTAssertEqual(parts.count, 4)
        XCTAssertEqual(parts[0].start, 0)
        XCTAssertEqual(parts[0].end, 0.5)
        // Barva bez spotu: prazdny oblouk.
        XCTAssertEqual(parts[1].start, parts[1].end)
        XCTAssertEqual(parts[2].start, 0.5)
        XCTAssertEqual(parts[2].end, 0.75)
        XCTAssertEqual(parts[3].end, 1)
    }

    func testClusterPieEmpty() {
        let parts = ClusterPie.parts([0, 0])
        XCTAssertTrue(parts.allSatisfy { $0.start == 0 && $0.end == 0 })
    }

    func testClusterPieCoversWholeCircle() {
        let parts = ClusterPie.parts([7, 3, 11, 0, 5, 1, 2])
        XCTAssertEqual(parts.last?.end ?? 0, 1, accuracy: 1e-12)
        for (a, b) in zip(parts, parts.dropFirst()) {
            XCTAssertEqual(a.end, b.start, accuracy: 1e-12)
        }
    }

    // MARK: Stahovani dlazdic po chybe

    func testTileRetryDelays() {
        XCTAssertNil(TileRetry.delay(afterFailures: 0))
        XCTAssertEqual(TileRetry.delay(afterFailures: 1), 2)
        XCTAssertEqual(TileRetry.delay(afterFailures: 2), 5)
        XCTAssertEqual(TileRetry.delay(afterFailures: 5), 40)
        // Pak uz jen pri dalsim posunu mapy nebo navratu do appky.
        XCTAssertNil(TileRetry.delay(afterFailures: 6))
        // Server chce pockat dele.
        XCTAssertEqual(TileRetry.delay(afterFailures: 1, retryAfter: 30), 30)
        XCTAssertEqual(TileRetry.delay(afterFailures: 3, retryAfter: 1), 10)
    }

    func testRegionWithoutSizeIsNotUsed() {
        let center = CLLocationCoordinate2D(latitude: 50.08, longitude: 14.43)
        XCTAssertTrue(TileRetry.isUsable(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.16))))
        XCTAssertFalse(TileRetry.isUsable(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 0, longitudeDelta: 0))))
        XCTAssertFalse(TileRetry.isUsable(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: .nan, longitudeDelta: 0.1))))
    }

    // MARK: Rozpracovany spot a Top

    func testCheapReadyMatchesFullCompleteness() {
        for name in ["", "  ", "Rail u skoly"] {
            for hasPhoto in [false, true] {
                for note in ["", "Popis"] {
                    let full = SpotCompleteness(hasType: true, name: name, hasPhoto: hasPhoto, note: note, hasBestTime: false)
                    XCTAssertEqual(SpotCompleteness.isReady(name: name, hasPhoto: hasPhoto), full.isReady, "\(name) \(hasPhoto) \(note)")
                }
            }
        }
    }

    func testDraftBadgeOnPin() {
        let spot = Spot(name: "Rail u skoly", type: .railFlat, latitude: 50.08, longitude: 14.43)
        XCTAssertTrue(spot.isDraft)
        XCTAssertEqual(SpotPin(spot).badge, .draft)
        spot.photoIDs = ["demo-photo"]
        XCTAssertFalse(spot.isDraft)
        XCTAssertEqual(SpotPin(spot).badge, PinBadge.none)
    }

    func testTopNeedsThreeGoodRatings() {
        let top = UUID(), few = UUID(), low = UUID()
        let ratings: [(UUID, Int)] = [(top, 5), (top, 5), (top, 4), (few, 5), (few, 5), (low, 3), (low, 4), (low, 4)]
        XCTAssertEqual(MapPins.topIDs(ratings), [top])
    }

    // MARK: Vybrany spot (od 1.0.1)

    func testSelectionNotifiesOnlyOnChange() {
        let selection = MapSelection()
        var calls: [UUID?] = []
        selection.onChange = { calls.append($0) }
        let a = UUID(), b = UUID()
        selection.spotID = a
        selection.spotID = a
        selection.spotID = b
        selection.spotID = nil
        XCTAssertEqual(calls, [a, b, nil])
    }

    func testPickedPinGrowsAndShrinks() {
        let view = SpotAnnotationView(annotation: SpotAnnotation(pin()), reuseIdentifier: SpotAnnotationView.reuseID)
        view.configure(level: .close, showsIcon: true)
        let size = view.frame.size
        view.setPicked(true, animated: false)
        XCTAssertTrue(view.isPicked)
        XCTAssertEqual(view.zPriority, .max)
        // Pin sam velikost nemeni (MapKit podle ni pocita srazky), zvetsuje se jen obsah.
        view.configure(level: .close, showsIcon: true)
        XCTAssertEqual(view.frame.size, size)
        view.prepareForReuse()
        XCTAssertFalse(view.isPicked)
    }
}
