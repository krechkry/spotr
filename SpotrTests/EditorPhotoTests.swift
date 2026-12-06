import XCTest
@testable import Spotr

/// Filtr fotek pro fotky pridane v Upravit (2026-12-06).
final class EditorPhotoTests: XCTestCase {

    func testAsksOnlyForSpotsThatCanGoPublic() {
        XCTAssertTrue(EditorPhotoRule.shouldAsk(isCommunity: false, inCrew: false))
        XCTAssertFalse(EditorPhotoRule.shouldAsk(isCommunity: false, inCrew: true))
        XCTAssertFalse(EditorPhotoRule.shouldAsk(isCommunity: true, inCrew: false))
    }

    func testRemoveDropsOnlyBadPhotos() {
        let outcome = EditorPhotoRule.resolve(saved: ["A", "B", "C"], blocked: ["B"], keepPrivate: false)
        XCTAssertEqual(outcome.added, ["A", "C"])
        XCTAssertEqual(outcome.discarded, ["B"])
        XCTAssertEqual(outcome.keptPrivate, [])
    }

    func testKeepPrivateKeepsOrderAndMarksBadPhotos() {
        let outcome = EditorPhotoRule.resolve(saved: ["A", "B", "C"], blocked: ["C", "A"], keepPrivate: true)
        XCTAssertEqual(outcome.added, ["A", "B", "C"])
        XCTAssertEqual(outcome.discarded, [])
        XCTAssertEqual(outcome.keptPrivate, ["A", "C"])
    }

    func testPrivatePhotosOnSave() {
        // Nova soukroma fotka se prida, bez dvojic.
        XCTAssertEqual(EditorPhotoRule.privatePhotos(existing: ["X"], keptPrivate: ["B", "X"], photoIDs: ["A", "B", "X"]), ["X", "B"])
        // Fotka "jen pro me" smazana jeste v uprave: nic.
        XCTAssertEqual(EditorPhotoRule.privatePhotos(existing: [], keptPrivate: ["B"], photoIDs: ["A"]), [])
    }

    func testEditorSheetContent() {
        let content = NotSpotContent(editing: [nil, nil], reason: .drawing)
        XCTAssertTrue(content.isEditing)
        XCTAssertFalse(content.isAll)
        XCTAssertEqual(content.count, 2)
        XCTAssertEqual(content.reason, .drawing)
    }
}
