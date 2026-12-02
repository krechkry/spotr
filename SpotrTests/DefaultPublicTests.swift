import XCTest
@testable import Spotr

/// Spoty verejne jako vychozi, povinne udaje a rozpracovane spoty (build 15, povinne od 2026-12-02).
final class DefaultPublicTests: XCTestCase {

    func testRequiredAndBonus() {
        // Od 2026-12-02 je povinna jen fotka, nazev a typ. Popis je bonus.
        let noPhoto = SpotCompleteness(hasType: true, name: "Prior", hasPhoto: false, note: "Bedna", hasBestTime: true)
        XCTAssertFalse(noPhoto.isReady)
        XCTAssertEqual(noPhoto.missingRequired, [String(localized: "photo")])

        let ready = SpotCompleteness(hasType: true, name: "Prior", hasPhoto: true, note: "", hasBestTime: false)
        XCTAssertTrue(ready.isReady)
        XCTAssertFalse(ready.isComplete)
        XCTAssertEqual(ready.bonusFilled, 0)
        XCTAssertEqual(ready.missingBonus, [String(localized: "description"), String(localized: "best time")])

        let full = SpotCompleteness(hasType: true, name: "Prior", hasPhoto: true, note: "Bedna", hasBestTime: true)
        XCTAssertTrue(full.isReady)
        XCTAssertTrue(full.isComplete)
        XCTAssertEqual(full.required.count, 3)
        XCTAssertEqual(full.bonus.count, 2)
        // Poradi jako ve formulari: fotka, nazev, typ, popis, nejlepsi doba. Vyhazovani se nepocita.
        XCTAssertEqual(full.items.map(\.id), ["photo", "name", "type", "description", "bestTime"])
    }

    func testOwnSpotWithoutDescriptionIsReadyAndPublishes() {
        // Drive rozpracovany jen kvuli popisu: ted hotovy, s autoPublish se sam zverejni.
        let spot = Spot(name: "Bedna", type: .boxFlat, latitude: 50, longitude: 14)
        spot.photoIDs = ["own-\(UUID().uuidString)"]
        spot.autoPublish = true
        XCTAssertFalse(spot.isDraft)
        XCTAssertTrue(AutoPublishRule.isCandidate(autoPublish: spot.autoPublish, isPublished: false, isCommunity: false,
                                                   inCrew: false, isReady: SpotCompleteness(spot: spot).isReady))
        // Import bez vlastni fotky zustane rozpracovany, i kdyz ma popis.
        let imported = Spot(name: "Rail", type: .railFlat, latitude: 50, longitude: 14)
        imported.importSource = "Google My Maps: test"
        imported.photoIDs = ["imported-\(UUID().uuidString)"]
        imported.autoPublish = true
        XCTAssertTrue(imported.isDraft)
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: true, isPublished: false, isCommunity: false,
                                                    inCrew: false, isReady: SpotCompleteness(spot: imported).isReady))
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
