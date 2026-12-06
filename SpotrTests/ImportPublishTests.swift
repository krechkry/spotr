import XCTest
@testable import Spotr

/// Zverejneni hotovych spotu z importu jednou nabidkou (od 2026-12-06, Krystof: varianta 1).
final class ImportPublishTests: XCTestCase {

    private func candidate(isImport: Bool = true, isPublished: Bool = false, isCommunity: Bool = false, inCrew: Bool = false,
                           isRemoved: Bool = false, alreadyApproved: Bool = false, isReady: Bool = true) -> Bool {
        ImportPublishRule.isCandidate(isImport: isImport, isPublished: isPublished, isCommunity: isCommunity, inCrew: inCrew,
                                      isRemoved: isRemoved, alreadyApproved: alreadyApproved, isReady: isReady)
    }

    func testOnlyReadyPrivateImportedSpotsAreOffered() {
        XCTAssertTrue(candidate())
        XCTAssertFalse(candidate(isImport: false), "vlastni spoty maji svoje pravidlo (autoPublish)")
        XCTAssertFalse(candidate(isPublished: true))
        XCTAssertFalse(candidate(isCommunity: true))
        XCTAssertFalse(candidate(inCrew: true), "crew je k neverejnemu sdileni, stejne jako dosud")
        XCTAssertFalse(candidate(isRemoved: true))
        XCTAssertFalse(candidate(alreadyApproved: true), "uz odsouhlaseny ceka jen na fotku")
        XCTAssertFalse(candidate(isReady: false), "rozpracovane se nenabizi")
    }

    func testReadyCountsPhotoStillDownloading() {
        // Hned po importu se fotky z mapy teprve stahuji: spot s fotkou na ceste je hotovy.
        XCTAssertTrue(ImportPublishRule.isReady(name: "Rail", hasPhoto: false, hasPhotoComing: true))
        XCTAssertTrue(ImportPublishRule.isReady(name: "Rail", hasPhoto: true, hasPhotoComing: false))
        XCTAssertFalse(ImportPublishRule.isReady(name: "Rail", hasPhoto: false, hasPhotoComing: false))
        XCTAssertFalse(ImportPublishRule.isReady(name: "  ", hasPhoto: true, hasPhotoComing: false))
    }

    func testOfferAfterImportOnlyOncePerImport() {
        XCTAssertTrue(ImportPublishRule.offersAfterImport(source: "Google My Maps: Praha", ready: 12, offered: []))
        XCTAssertFalse(ImportPublishRule.offersAfterImport(source: "Google My Maps: Praha", ready: 0, offered: []))
        XCTAssertFalse(ImportPublishRule.offersAfterImport(source: "Google My Maps: Praha", ready: 12, offered: ["Google My Maps: Praha"]))
        XCTAssertFalse(ImportPublishRule.offersAfterImport(source: "", ready: 3, offered: []))
    }

    func testLaunchOfferForOldImportsInOneQuestion() {
        let offer = ImportPublishRule.launchOffer(readyBySource: ["B mapa": 3, "A mapa": 2, "Prazdna": 0, "Hotova": 4],
                                                  offered: ["Hotova"])
        XCTAssertEqual(offer?.sources, ["A mapa", "B mapa"])
        XCTAssertEqual(offer?.count, 5)
        XCTAssertNil(ImportPublishRule.launchOffer(readyBySource: ["A mapa": 2], offered: ["A mapa"]))
        XCTAssertNil(ImportPublishRule.launchOffer(readyBySource: [:], offered: []))
    }

    func testApprovedImportPublishesOnItsOwnUnapprovedNever() {
        // Bez souhlasu se import nezverejni ani se starym autoPublish z buildu pred 27.
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: true, importApproved: false, isPublished: false, isCommunity: false,
                                                    inCrew: false, isImport: true, isReady: true))
        // Po Ano v nabidce ano, ale jen hotovy, neverejny a ne v crew.
        XCTAssertTrue(AutoPublishRule.isCandidate(autoPublish: false, importApproved: true, isPublished: false, isCommunity: false,
                                                   inCrew: false, isImport: true, isReady: true))
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: false, importApproved: true, isPublished: false, isCommunity: false,
                                                    inCrew: false, isImport: true, isReady: false))
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: false, importApproved: true, isPublished: true, isCommunity: false,
                                                    inCrew: false, isImport: true, isReady: true))
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: false, importApproved: true, isPublished: false, isCommunity: false,
                                                    inCrew: true, isImport: true, isReady: true))
        // Souhlas importu neplati pro vlastni spot (ten ma svoje autoPublish).
        XCTAssertFalse(AutoPublishRule.isCandidate(autoPublish: false, importApproved: true, isPublished: false, isCommunity: false,
                                                    inCrew: false, isImport: false, isReady: true))
    }

    func testSpotSharesWhenReadyAfterApproval() {
        let spot = Spot(name: "Rail", type: .railFlat, latitude: 50, longitude: 14)
        spot.importSource = "Google My Maps: test"
        spot.photoIDs = ["imported-\(UUID().uuidString)"]
        spot.autoPublish = true
        XCTAssertFalse(spot.sharesWhenReady)
        spot.importPublishApproved = true
        XCTAssertTrue(spot.sharesWhenReady)
        spot.zoneName = "crew-zone"
        XCTAssertFalse(spot.sharesWhenReady)
    }

    func testReadySpotsText() {
        Loc.testLanguage = "cs"
        defer { Loc.testLanguage = nil }
        XCTAssertEqual(CountText.readySpots(1), "1 hotový spot")
        XCTAssertEqual(CountText.readySpots(3), "3 hotové spoty")
        XCTAssertEqual(CountText.readySpots(12), "12 hotových spotů")
    }
}
