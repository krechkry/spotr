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

    /// Ulozit v Upravit nesmi smazat fotky, ktere ke spotu pribyly behem upravy (od 2026-12-23).
    func testSaveKeepsPhotosThatArrivedDuringEditing() {
        // Pri otevreni A, B. V uprave odebrano B a pridano N. Mezitim se stahla fotka D z importu.
        let result = EditorPhotoRule.savedPhotos(current: ["A", "B", "D"], original: ["A", "B"], draft: ["A", "N"])
        XCTAssertEqual(result.photoIDs, ["A", "N", "D"])
        XCTAssertEqual(result.removed, ["B"])
        // Jak to bylo: odebrane = fotky spotu, ktere nejsou v uprave, takze i D (a smazala by se i v iCloudu).
        let old = ["A", "B", "D"].filter { !["A", "N"].contains($0) }
        XCTAssertEqual(old, ["B", "D"])
        XCTAssertFalse(result.removed.contains("D"))
        // Bez zmen ve fotkach: nic se neodebere, nova fotka zustane.
        let same = EditorPhotoRule.savedPhotos(current: ["A", "D"], original: ["A"], draft: ["A"])
        XCTAssertEqual(same.photoIDs, ["A", "D"])
        XCTAssertEqual(same.removed, [])
        // Nove poradi z upravy plati.
        XCTAssertEqual(EditorPhotoRule.savedPhotos(current: ["A", "B"], original: ["A", "B"], draft: ["B", "A"]).photoIDs, ["B", "A"])
        // Fotka smazana mezitim jinde (druhy telefon) se ulozenim upravy nevrati.
        let deleted = EditorPhotoRule.savedPhotos(current: ["A"], original: ["A", "B"], draft: ["A", "B"])
        XCTAssertEqual(deleted.photoIDs, ["A"])
        XCTAssertEqual(deleted.removed, [])
    }

    func testEditorSheetContent() {
        let content = NotSpotContent(editing: [nil, nil], reason: .drawing)
        XCTAssertTrue(content.isEditing)
        XCTAssertFalse(content.isAll)
        XCTAssertEqual(content.count, 2)
        XCTAssertEqual(content.reason, .drawing)
    }
}
