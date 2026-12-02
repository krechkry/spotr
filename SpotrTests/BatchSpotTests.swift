import XCTest
import CoreLocation
@testable import Spotr

/// Vic fotek najednou: druha kontrola duplicit (po spocitani otisku fotek) neprepise volbu jezdce.
final class BatchSpotTests: XCTestCase {
    private let lat = 50.0800
    private let lon = 14.4300
    /// Asi 1 m na sever ve stupnich.
    private let meter = 1.0 / 111_195
    private let photoHash: UInt64 = 0xF0F0_AAAA_1234_5678
    private let file = URL(fileURLWithPath: "/tmp/batch-test.jpg")

    private func batchSpot() -> BatchSpot {
        BatchSpot(photos: [NewSpotPhoto(file: file, thumbnail: nil, coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lon))])
    }

    private func existing(_ north: Double, hashes: [UInt64] = []) -> DuplicateCheck.Existing {
        DuplicateCheck.Existing(id: UUID(), latitude: lat + north * meter, longitude: lon, hashes: hashes)
    }

    /// Spot 35 m od fotek: napred jen otazka. Po otiscich se ukaze, ze je to stejna fotka.
    private func pools() -> (near: [DuplicateCheck.Existing], full: [DuplicateCheck.Existing], id: UUID) {
        let id = UUID()
        let near = [DuplicateCheck.Existing(id: id, latitude: lat + 35 * meter, longitude: lon)]
        let full = [DuplicateCheck.Existing(id: id, latitude: lat + 35 * meter, longitude: lon, hashes: [photoHash ^ 0b101])]
        return (near, full, id)
    }

    func testUntouchedRowFollowsSamePhoto() {
        let (near, full, id) = pools()
        var spot = batchSpot()
        spot.findCandidates(in: near, hashes: [:])
        XCTAssertEqual(spot.matchID, id)
        XCTAssertFalse(spot.addToExisting, "35 m bez stejne fotky je jen otazka")
        spot.findCandidates(in: full, hashes: [file: photoHash])
        XCTAssertTrue(spot.addToExisting, "Nikdo nic nerozhodl: stejna fotka predvybere Ano")
    }

    func testAnswerNoStaysAfterFingerprints() {
        let (near, full, _) = pools()
        var spot = batchSpot()
        spot.findCandidates(in: near, hashes: [:])
        spot.addToExisting = false
        spot.decided = true
        spot.findCandidates(in: full, hashes: [file: photoHash])
        XCTAssertFalse(spot.addToExisting, "Jezdec odpovedel Ne, novy spot")
        XCTAssertFalse(spot.mergesIntoExisting)
        XCTAssertTrue(spot.match?.samePhoto ?? false, "Kandidat se jen doplni o stejnou fotku")
    }

    func testFilledNameAndDetailsStayVisible() {
        let (near, full, _) = pools()
        var spot = batchSpot()
        spot.findCandidates(in: near, hashes: [:])
        spot.name = "Letna rail"
        spot.details.note = "Smooth"
        spot.findCandidates(in: full, hashes: [file: photoHash])
        XCTAssertFalse(spot.mergesIntoExisting, "Vyplneny nazev a podrobnosti se nesmi schovat")
        XCTAssertEqual(spot.name, "Letna rail")
    }

    func testChosenOtherSpotStays() {
        let a = existing(10)
        let b = existing(20)
        var spot = batchSpot()
        spot.findCandidates(in: [a, b], hashes: [:])
        XCTAssertEqual(spot.matchID, a.id)
        spot.matchID = b.id
        spot.addToExisting = true
        spot.decided = true
        // Druhe spusteni: u spotu a se nasla stejna fotka (byl by prvni).
        let aSame = DuplicateCheck.Existing(id: a.id, latitude: a.latitude, longitude: a.longitude, hashes: [photoHash])
        spot.findCandidates(in: [aSame, b], hashes: [file: photoHash])
        XCTAssertEqual(spot.matchID, b.id)
        XCTAssertTrue(spot.addToExisting)
    }

    func testNewQuestionAfterDecisionDefaultsToNewSpot() {
        // Jezdec vyplnil nazev, kandidat zadny. Otisk pak najde stejnou fotku 500 m daleko.
        let far = existing(500, hashes: [photoHash])
        let farNoHash = DuplicateCheck.Existing(id: far.id, latitude: far.latitude, longitude: far.longitude)
        var spot = batchSpot()
        spot.findCandidates(in: [farNoHash], hashes: [:])
        XCTAssertNil(spot.matchID)
        spot.name = "Moje bedna"
        spot.findCandidates(in: [far], hashes: [file: photoHash])
        XCTAssertEqual(spot.matchID, far.id, "Otazka se ukaze")
        XCTAssertFalse(spot.addToExisting, "Ale vychozi je novy spot, nazev zustane")
    }
}
