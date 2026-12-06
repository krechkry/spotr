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
        // Radsi nechat projit: slaba jistota neblokuje (tesne pod prahem je to jen sporne, projde taky).
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["food": 0.37, "bread": 0.37]), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["animal": 0.22, "parrot": 0.22]), .ok)
        XCTAssertNil(PhotoCheckRules.decide(labels: ["flower": 0.65, "plant": 0.65]).reason)
        XCTAssertEqual(PhotoCheckRules.decide(labels: [:]), .ok)
    }

    func testSpotInPictureRescues() {
        // Pes pred schody je porad fotka spotu.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["animal": 0.9, "dog": 0.9, "stairs": 0.7]), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["drink": 0.7, "skatepark": 0.65]), .ok)
    }

    // MARK: Interier bytu (2026-12-02, stena s obkladem a parketami prosla jako spot)

    func testHomeWallIsBlocked() {
        // Skutecne vysledky Vision: stena z Krystofova screenshotu (structure by ji jinak zachranilo).
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["structure": 0.65, "wood_processed": 0.65, "material": 0.09, "outdoor": 0.02]), .blocked(.home))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["structure": 0.54, "wood_processed": 0.54]), .blocked(.home))
        // Slaby pokoj nebo domaci nabytek, kdyz neni venku a nic nepripomina spot.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["interior_room": 0.1, "bathroom": 0.1, "brick": 0.18]), .blocked(.home))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["sofa": 0.35, "textile": 0.3]), .blocked(.home))
    }

    func testOfficeWithWindowIsBlocked() {
        // Kancelar se dvema lidmi a pocitacem (zverejnila se v buildu 17), za oknem je venek.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["people": 0.89, "computer_monitor": 0.71, "structure": 0.55, "desk": 0.54,
                                                       "interior_room": 0.47, "window": 0.25, "outdoor": 0.05]), .blocked(.home))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["people": 0.68, "computer_monitor": 0.57, "desk": 0.47, "interior_room": 0.24,
                                                       "outdoor": 0.18]), .blocked(.home))
        // Rimsa u kavarny venku: pokoj 0,25 a zidle, ale zadny stul s pocitacem. Neblokuje se,
        // jen sporne pro moderaci (jediny sporny z 484 skutecnych spotu).
        let ledge = PhotoCheckRules.decide(labels: ["structure": 0.53, "plant": 0.51, "furniture": 0.45, "chair": 0.43,
                                                    "interior_room": 0.25, "outdoor": 0.17])
        XCTAssertNil(ledge.reason)
        XCTAssertEqual(ledge.code, "?home")
    }

    func testIndoorSpotsPass() {
        // Skutecne spoty z testovaci mapy uvnitr nebo pod strechou (outdoor pod 0,1).
        let spots: [[String: Float]] = [
            // Schody s drevenym zabradlim.
            ["structure": 0.92, "stairs": 0.87, "wood_processed": 0.70, "fence": 0.46, "outdoor": 0.05],
            // Drevena lavicka.
            ["structure": 0.78, "wood_processed": 0.71, "furniture": 0.57, "bench": 0.57, "outdoor": 0.08],
            // Graffiti pod strechou.
            ["document": 0.53, "handwriting": 0.53, "graffiti": 0.43, "wood_processed": 0.40, "structure": 0.40],
            // Bedna u rampy pod strechou (IMG_6765).
            ["structure": 0.25, "door": 0.25, "fence": 0.12, "wood_processed": 0.04, "outdoor": 0.04],
            // Nejasna fotka bez znaku spotu, ale ani bytu.
            ["structure": 0.46, "wood_processed": 0.16, "door": 0.13, "outdoor": 0.04],
            // Kryty skatepark s drevenymi rampami.
            ["wood_processed": 0.8, "skatepark": 0.35, "recreation": 0.4],
            // Garaze.
            ["garage": 0.5, "wood_processed": 0.5],
        ]
        for labels in spots {
            XCTAssertEqual(PhotoCheckRules.decide(labels: labels), .ok, "\(labels)")
        }
    }

    // MARK: Lidi a sporne (2026-12-02)

    func testMostlyPeopleIsBlocked() {
        // Kancelar se dvema zenami: postavy 0,33 a 0,27 obrazku (dohromady 0,60), obliceje z boku male.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["people": 0.95, "jacket": 0.93], largestFace: 0.03,
                                              largestPerson: 0.54, peopleArea: 0.95), .blocked(.people))
        // Skupinka: zadna postava pres 0,25, dohromady pres 0,35.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["people": 0.9], largestPerson: 0.2, peopleArea: 0.4), .blocked(.people))
        // Crew na schodech zblizka: jasny spot, jen sporne (podiva se moderator).
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["stairs": 0.9, "people": 0.9], largestPerson: 0.3, peopleArea: 0.3), .unsure(.people))
    }

    func testRidersFromDistancePass() {
        // Na 484 fotkach spotu je postava nejvys 0,08 obrazku.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["stairs": 0.88, "people": 0.92], largestPerson: 0.04, peopleArea: 0.08), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["people": 0.68, "grass": 0.85, "outdoor": 0.86], largestPerson: 0.01, peopleArea: 0.03), .ok)
    }

    func testUnsureJustBelowThresholds() {
        // Jidlo tesne pod prahem 0,6.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["food": 0.5]), .unsure(.food))
        // Rimsa u kavarny (pokoj 0,25 a venku jen 0,17): projde, ale moderator se podiva.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["interior_room": 0.25, "chair": 0.43, "outdoor": 0.17]), .unsure(.home))
        // Postava zblizka bez spotu.
        XCTAssertEqual(PhotoCheckRules.decide(labels: [:], largestPerson: 0.15), .unsure(.people))
        // Sporna fotka projde (zadny duvod bloku).
        XCTAssertNil(PhotoVerdict.unsure(.food).reason)
        XCTAssertEqual(PhotoVerdict.unsure(.food).unsureReason, .food)
    }

    func testVerdictCodeRoundTrip() {
        for verdict in [PhotoVerdict.ok, .blocked(.home), .blocked(.people), .unsure(.home), .unsure(.screenshot)] {
            XCTAssertEqual(PhotoVerdict(code: verdict.code), verdict)
        }
        XCTAssertEqual(PhotoVerdict.unsure(.home).code, "?home")
        XCTAssertNil(PhotoVerdict(code: "nonsense"))
    }

    func testOutdoorWoodIsNotInterior() {
        // Drevena rampa venku: venku pravidlo interieru neplati.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["wood_processed": 0.8, "outdoor": 0.6, "structure": 0.7]), .ok)
        XCTAssertFalse(PhotoCheckRules.looksLikeHomeInterior(["wood_processed": 0.8, "outdoor": 0.3]))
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
        XCTAssertTrue(ScreenshotHint.isScreenshot(userComment: "Screenshot", cameraMake: nil, width: 100, height: 100))
        XCTAssertTrue(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: nil, width: 1179, height: 2556))
        XCTAssertTrue(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: nil, width: 2556, height: 1179))
        // Fotka z telefonu: fotoaparat je v metadatech.
        XCTAssertFalse(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: "Apple", width: 1179, height: 2556))
        XCTAssertFalse(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: nil, width: 1600, height: 1200))
        XCTAssertFalse(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: "Apple", width: 4032, height: 3024))
    }

    /// Krystofuv pripad (2026-12-02): ulozeny obrazek ze Spotify Wrapped, JPEG 1080 x 1920 bez EXIF fotoaparatu.
    func testSavedAppImageInScreenSizeIsScreenshot() {
        XCTAssertTrue(ScreenshotHint.isScreenshot(userComment: nil, cameraMake: nil, width: 1080, height: 1920))
        XCTAssertEqual(PhotoOrigin.classify(userComment: nil, cameraMake: nil, cameraModel: nil, hasExposure: false,
                                            width: 1080, height: 1920), .screenshot)
        // Fotka z iPhonu ve stejnych rozmerech (orezana) ma znacku: neni screenshot.
        XCTAssertEqual(PhotoOrigin.classify(userComment: nil, cameraMake: "Apple", cameraModel: "iPhone 14 Pro", hasExposure: true,
                                            width: 1080, height: 1920), .camera)
    }

    func testPhotoOrigin() {
        XCTAssertEqual(PhotoOrigin.classify(userComment: nil, cameraMake: "Apple", cameraModel: "iPhone 14 Pro", hasExposure: true,
                                            width: 4032, height: 3024), .camera)
        // Staci jeden udaj fotoaparatu (nektere appky znacku smazou, expozice zustane).
        XCTAssertEqual(PhotoOrigin.classify(userComment: nil, cameraMake: nil, cameraModel: nil, hasExposure: true,
                                            width: 4032, height: 3024), .camera)
        XCTAssertEqual(PhotoOrigin.classify(userComment: nil, cameraMake: " ", cameraModel: "Pixel 8", hasExposure: false,
                                            width: 4000, height: 3000), .camera)
        // Zadny udaj fotoaparatu: stazeny nebo ulozeny obrazek.
        XCTAssertEqual(PhotoOrigin.classify(userComment: nil, cameraMake: nil, cameraModel: nil, hasExposure: false,
                                            width: 1600, height: 1200), .noCamera)
    }

    func testNoCameraInfoIsUnsure() {
        // Jinak by prosla: aspon sporne, moderator se podiva.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["stairs": 0.9], noCameraInfo: true), .unsure(.screenshot))
        XCTAssertEqual(PhotoCheckRules.decide(labels: [:], noCameraInfo: true), .unsure(.screenshot))
        // Blok a jine sporne maji prednost.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["food": 0.9], noCameraInfo: true), .blocked(.food))
        XCTAssertEqual(PhotoCheckRules.decide(labels: [:], largestPerson: 0.15, noCameraInfo: true), .unsure(.people))
        // S udaji fotoaparatu beze zmeny.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["stairs": 0.9]), .ok)
    }

    // MARK: Text pres velkou cast obrazku

    func testBigTextIsGraphic() {
        // Spotify Wrapped na Macu: text 0,20, stitky document a screenshot 0,44.
        let spotify: [String: Float] = ["document": 0.44, "screenshot": 0.44, "sign": 0.07]
        XCTAssertEqual(PhotoCheckRules.decide(labels: spotify, textArea: 0.20), .blocked(.document))
        XCTAssertEqual(PhotoCheckRules.decide(labels: [:], textArea: 0.14), .unsure(.document))
    }

    func testSignsAndGraffitiOnSpotsPass() {
        // Velka cedule knihkupectvi bez znaku spotu (nejvic textu na 484 spotech bez znaku spotu).
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["structure": 0.53, "outdoor": 0.48, "building": 0.48], textArea: 0.104), .ok)
        // Graffiti nebo cedule na spotu: znak spotu, text se neresi vubec.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["graffiti": 0.69, "art": 0.69], textArea: 0.5), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["stairs": 0.76, "structure": 0.77], textArea: 0.3), .ok)
    }

    func testDrawingIsBlocked() {
        // Kresba tuzkou z Upravit (2026-12-06, Vision na Macu): art a illustrations 0,60.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["art": 0.6, "illustrations": 0.6, "document": 0.04]), .blocked(.drawing))
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["painting": 0.7]), .blocked(.drawing))
        // Malby a graffiti na spotech: "art" az 0,93, illustrations a painting nejvys 0,22.
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["art": 0.76, "outdoor": 0.97, "painting": 0.09]), .ok)
        XCTAssertEqual(PhotoCheckRules.decide(labels: ["art": 0.3, "painting": 0.22, "stairs": 0.7]), .ok)
        XCTAssertEqual(PhotoVerdict(code: "drawing"), .blocked(.drawing))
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
        // Appka jeste nevidela moji fotku s polohou: tip u fotky bez polohy i u pridani bez fotky (obe false).
        XCTAssertTrue(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: false, hasSeenLocatedPhoto: false, dismissed: false))
        // Fotka polohu ma, screenshot, schovany tip: nic.
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: true, isScreenshot: false, hasSeenLocatedPhoto: false, dismissed: false))
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: true, hasSeenLocatedPhoto: false, dismissed: false))
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: false, hasSeenLocatedPhoto: false, dismissed: true))
        // Uz nekdy videla fotku s polohou: tip nikdy, ani u novejsi fotky bez polohy.
        XCTAssertFalse(LocationTipRule.shouldShow(photoHasLocation: false, isScreenshot: false, hasSeenLocatedPhoto: true, dismissed: false))
    }
}
