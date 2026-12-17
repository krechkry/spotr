import XCTest
@testable import Spotr

/// Smazana fotka v Upravit (od 2026-12-17, tester z TestFlightu: vlastni fotky nesly smazat).
final class DeletedPhotoTests: XCTestCase {
    func testMergeDoesNotBringBackDeletedPhoto() {
        // Starsi verze spotu ze serveru ma jeste fotku B, kterou jsem prave smazal: zpatky neprijde.
        XCTAssertEqual(SpotFields.mergedPhotos(server: ["A", "B", "C"], local: ["A", "C"], deleted: ["B"]), ["A", "C"])
        // Fotka pridana nekym z crew zaroven zustane.
        XCTAssertEqual(SpotFields.mergedPhotos(server: ["A", "B", "X"], local: ["A"], deleted: ["B"]), ["A", "X"])
        // Bez seznamu smazanych jako drive.
        XCTAssertEqual(SpotFields.mergedPhotos(server: ["A", "B"], local: ["A"]), ["A", "B"])
    }

    func testFetchedSpotDropsDeletedPhotos() {
        XCTAssertEqual(DeletedPhotos.without(["B"], in: ["A", "B", "C"]), ["A", "C"])
        XCTAssertEqual(DeletedPhotos.without([], in: ["A", "B"]), ["A", "B"])
    }

    func testRememberKeepsNewestWithoutDuplicates() {
        XCTAssertEqual(DeletedPhotos.appending(["B", "C"], to: ["A", "B"]), ["A", "B", "C"])
        XCTAssertEqual(DeletedPhotos.appending(["D"], to: ["A", "B", "C"], limit: 3), ["B", "C", "D"])
        let defaults = UserDefaults(suiteName: "DeletedPhotoTests")!
        defaults.removePersistentDomain(forName: "DeletedPhotoTests")
        DeletedPhotos.remember(["x1"], in: defaults)
        DeletedPhotos.remember([], in: defaults)
        DeletedPhotos.remember(["x2", "x1"], in: defaults)
        XCTAssertEqual(DeletedPhotos.all(in: defaults), ["x1", "x2"])
        defaults.removePersistentDomain(forName: "DeletedPhotoTests")
    }

    func testDeletedPublishedPhotoLeavesPublicDatabase() {
        // Zverejneny spot: fotku B jsem smazal v Upravit, C zamitla moderace, A zustava.
        let removed = PublishRound.photosToRemove(published: ["A", "B", "C"], photoIDs: ["A", "C"], isRejected: { $0 == "C" })
        XCTAssertEqual(removed, ["B", "C"])
        // Verejny zaznam spotu po odebrani zna jen A.
        XCTAssertEqual(PhotoOrder.publicOrder(photoIDs: ["A", "C"], published: ["A"]), ["A"])
        XCTAssertEqual(PublishRound.photosToRemove(published: ["A"], photoIDs: ["A"], isRejected: { _ in false }), [])
    }
}
