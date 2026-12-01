import XCTest
import CoreLocation
@testable import Spotr

/// Filtr fotek pro komunitu, Overeno na miste a tip na polohu u fotek (2026-12-01).
final class PhotoCheckTests: XCTestCase {

    // MARK: Rozpoznani: skutecne vysledky Vision (zaokrouhlene) z testovacich fotek

    func testStreetSpotsPass() {
        // Schody s jezdcem a autem, rampa se zabradlim, noc, graffiti s "dokumentem" 0,53, skatepark s lidmi.
        let spots: [[String: Float]] = [
            ["structure": 0.91, "stairs": 0.88, "outdoor": 0.8, "people": 0.6, "adult": 0.58],
            ["conveyance": 0.85, "structure": 0.8, "fence": 0.5, "sky": 0.94, "car": 0.67],
            ["night_sky": 0.4, "structure": 0.55, "light": 0.3, "outdoor": 0.4],
            ["art": 0.86, "graffiti": 0.85, "document": 0.53, "handwriting": 0.53, "structure": 0.7],
            ["skatepark": 0.7, "skateboarding": 0.6, "people": 0.82, "adult": 0.82],
            ["plant": 0.85, "grass": 0.7, "land": 0.6, "furniture": 0.78, "bench": 0.4],
        ]
        for labels in spots {
            XCTAssertEqual(PhotoCheckRules.decide(labels: labels), .ok, "\(labels)")
        }
    }

    func testClearNonSpotsAreBlocked() {
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["food": 0.91, "dessert": 0.91, "gingerbread": 0.91]), .blocked(.food))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["animal": 0.98, "mammal": 0.98, "zebra": 0.98, "outdoor": 0.12]), .blocked(.animal))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["document": 0.71, "printed_page": 0.71]), .blocked(.document))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["screenshot": 0.8]), .blocked(.screen))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["interior_room": 0.9, "living_room": 0.85]), .blocked(.home))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["plant": 0.93, "flower": 0.93, "rose": 0.93]), .blocked(.flower))
    }

    func testUnsureStaysOk() {
        // Radsi nechat projit: slaba jistota neblokuje.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["food": 0.37, "bread": 0.37]), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["animal": 0.22, "parrot": 0.22]), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["flower": 0.65, "plant": 0.65]), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: [:]), .ok)
    }

    func testSpotInPictureRescues() {
        // Pes pred schody je porad fotka spotu.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["animal": 0.9, "dog": 0.9, "stairs": 0.7]), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["drink": 0.7, "skatepark": 0.65]), .ok)
    }

    func testPortraitAndSelfie() {
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["people": 0.9], largestFace: 0.1), .blocked(.portrait))
        // Selfie i se schody za zady.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["stairs": 0.8], largestFace: 0.3), .blocked(.portrait))
        // Jezdec na zabradli: maly oblicej, se spotem projde.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["stairs": 0.8, "people": 0.7], largestFace: 0.08), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["people": 0.7], largestFace: 0.01), .ok)
    }

    func testScreenshotAlwaysBlocked() {
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["stairs": 0.9], isScreenshot: true), .blocked(.screenshot))
    }

    func testStrongestReasonWins() {
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["food": 0.95, "kitchen_room": 0.65]), .blocked(.food))
    }

    // MARK: Screenshot z metadat

    func testScreenshotHint() {
        XCTAssertTrue(ScreenshotHint.isScreenshot(userComment: "Screenshot", cameraMake: nil, width: 100, height: 100, isPNG: false))
        XCTAssertTrue(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: nil, width: 1179, height: 2556, isPNG: true))
        XCTAssertTrue(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: nil, width: 2556, height: 1179, isPNG: true))
        // Fotka z telefonu: fotoaparat je v metadatech.
        XCTAssertFalse(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: "Apple", width: 1179, height: 2556, isPNG: true))
        // Zmensena fotka bez metadat s rozmery jako iPhone 8 (skutecny pripad z testovaci mapy) projde.
        XCTAssertFalse(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: nil, width: 1334, height: 750, isPNG: false))
        XCTAssertFalse(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: nil, width: 1600, height: 1200, isPNG: true))
        XCTAssertFalse(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: "Apple", width: 4032, height: 3024, isPNG: false))
    }

    // MARK: Overeno na miste

    private let pin = CLLocationCoordinate2D(latitude: 50.08576, longitude: 14.31044)

    private func moved(_ meters: Double) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: pin.latitude + meters / 111_000, longitude: pin.longitude)
    }

    func testOnSiteClassification() {
        XCTAssertEqual(OnSiteCheck.classify(photo: nil, pin: pin), .noLocation)
        XCTAssertEqual(OnSiteCheck.classify(photo: moved(30), pin: pin), .onSite)
        XCTAssertEqual(OnSiteCheck.classify(photo: moved(240), pin: pin), .onSite)
        XCTAssertEqual(OnSiteCheck.classify(photo: moved(600), pin: pin), .nearby)
        XCTAssertEqual(OnSiteCheck.classify(photo: moved(3000), pin: pin), .far)
    }

    func testVerifiedNeedsOnePhotoAtPin() {
        XCTAssertTrue(OnSiteCheck.isVerified(photos: [nil, moved(3000), moved(50)], pin: pin))
        XCTAssertFalse(OnSiteCheck.isVerified(photos: [nil, moved(600)], pin: pin))
        XCTAssertFalse(OnSiteCheck.isVerified(photos: [], pin: pin))
    }

    func testFarPhotoOnlyWhenNoneIsClose() {
        XCTAssertNotNil(OnSiteCheck.farPhoto(photos: [moved(3000), nil], pin: pin))
        XCTAssertNil(OnSiteCheck.farPhoto(photos: [moved(3000), moved(100)], pin: pin))
        XCTAssertNil(OnSiteCheck.farPhoto(photos: [nil], pin: pin))
    }

    func testVerifiedGoesPublicOnlyAsYesNo() {
        let spot = Spot(name: "Prior", type: .boxFlat, latitude: pin.latitude, longitude: pin.longitude)
        spot.publishedAt = Date()
        var fields = PublicSpotFields.make(from: spot, authorID: "me", authorName: "K")
        XCTAssertNil(fields.verified)
        let before = fields.fingerprint
        spot.verifiedOnSite = true
        fields = PublicSpotFields.make(from: spot, authorID: "me", authorName: "K")
        XCTAssertEqual(fields.verified, true)
        XCTAssertNotEqual(fields.fingerprint, before)
        XCTAssertEqual(fields.withoutVerified.fingerprint, before)
    }

    func testVerifiedSpotGivesPoints() {
        var stats = BadgeStats()
        stats.photoSpots = 1
        let base = RiderPoints.total(stats)
        stats.verifiedSpots = 1
        XCTAssertEqual(RiderPoints.total(stats), base + RiderPoints.verifiedSpot)
    }

    // MARK: Tip "Zapni polohu u fotek"

    func testLocationTipRule() {
        let now = Date()
        // Appka jeste nevidela fotku s polohou: tip.
        XCTAssertTrue(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: false, photoDate: now, lastLocatedPhotoDate: nil, dismissed: false))
        // Fotka polohu ma, screenshot, schovany tip: nic.
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: true, isScreenshot: false, photoDate: now, lastLocatedPhotoDate: nil, dismissed: false))
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: true, photoDate: now, lastLocatedPhotoDate: nil, dismissed: false))
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: false, photoDate: now, lastLocatedPhotoDate: nil, dismissed: true))
        // Poloha byla zapnuta: stara fotka bez polohy tip nedostane, novejsi ano (asi polohu vypnul).
        let earlier = now.addingTimeInterval(-86_400)
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: false, photoDate: earlier, lastLocatedPhotoDate: now, dismissed: false))
        XCTAssertTrue(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: false, photoDate: now, lastLocatedPhotoDate: earlier, dismissed: false))
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: false, photoDate: nil, lastLocatedPhotoDate: earlier, dismissed: false))
    }
}
