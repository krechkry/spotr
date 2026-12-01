import XCTest
@testable import Spotr

/// Spoty verejne jako vychozi, povinne udaje a rozpracovane spoty (build 15).
final class DefaultPublicTests: XCTestCase {

    func testRequiredAndBonus() {
        let draft = SpotCompleteness(hasType: true, name: "Prior", hasPhoto: true, note: "", bust: .unknown, hasBestTime: false)
        XCTAssertFalse(draft.isReady)
        XCTAssertEqual(draft.missingRequired, [String(localized: "description")])

        let ready = SpotCompleteness(hasType: true, name: "Prior", hasPhoto: true, note: "Bedna u Prioru", bust: .unknown, hasBestTime: false)
        XCTAssertTrue(ready.isReady)
        XCTAssertFalse(ready.isComplete)
        XCTAssertEqual(ready.bonusFilled, 0)
        XCTAssertEqual(ready.missingBonus.count, 2)

        let full = SpotCompleteness(hasType: true, name: "Prior", hasPhoto: true, note: "Bedna", bust: .chill, hasBestTime: true)
        XCTAssertTrue(full.isReady)
        XCTAssertTrue(full.isComplete)
        XCTAssertEqual(full.required.count, 4)
        XCTAssertEqual(full.bonus.count, 2)
    }

    func testPhotoFromImportedMapIsNeverOwn() {
        // Stazena z mapy: nikdy vlastni.
        XCTAssertFalse(PhotoOwnership.isOwn(imported: true, markedOwn: false, spotIsImport: true))
        XCTAssertFalse(PhotoOwnership.isOwn(imported: true, markedOwn: false, spotIsImport: false))
        // Spot z importu: vlastni je jen fotka pridana v appce (i u starsich importu bez znacky).
        XCTAssertFalse(PhotoOwnership.isOwn(imported: false, markedOwn: false, spotIsImport: true))
        XCTAssertTrue(PhotoOwnership.isOwn(imported: false, markedOwn: true, spotIsImport: true))
        // Muj spot pridany v appce: vsechny fotky.
        XCTAssertTrue(PhotoOwnership.isOwn(imported: false, markedOwn: false, spotIsImport: false))
    }

    func testAutoPublishRule() {
        XCTAssertTrue(AutoPublishRule.isCandidate(autoPublish: true, isPublished: false, isCommunity: false, inCrew: false, isReady: true))
        // Nesdilet verejne, uz verejny, cizi, v crew, rozpracovany: ne.
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: false, isPublished: false, isCommunity: false, inCrew: false, isReady: true))
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: true, isPublished: true, isCommunity: false, inCrew: false, isReady: true))
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: true, isPublished: false, isCommunity: true, inCrew: false, isReady: true))
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: true, isPublished: false, isCommunity: false, inCrew: true, isReady: true))
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: true, isPublished: false, isCommunity: false, inCrew: false, isReady: false))
    }

    func testImportedSpotWithoutOwnPhotoIsDraft() {
        let spot = Spot(name: "Rail", type: .railFlat, note: "Zabradli u schodu", latitude: 50, longitude: 14)
        spot.importSource = "Google My Maps: test"
        spot.photoIDs = ["imported-\(UUID().uuidString)"]
        XCTAssertFalse(spot.hasOwnPhoto)
        XCTAssertTrue(spot.isDraft)
        XCTAssertFalse(SpotCompleteness(spot: spot).isReady)
    }

    func testOldOwnSpotWithPhotoAndNoteIsReady() {
        let spot = Spot(name: "Bedna", type: .boxFlat, note: "Hladka bedna", latitude: 50, longitude: 14)
        spot.photoIDs = ["own-\(UUID().uuidString)"]
        XCTAssertTrue(spot.hasOwnPhoto)
        XCTAssertFalse(spot.isDraft)
        // Stary hotovy spot se sam nezverejni (autoPublish je jen u novych spotu a importu).
        XCTAssertFalse(spot.autoPublish)
    }
}
