import XCTest
import UIKit
@testable import Spotr

/// Verejna kopie fotky (od 2026-12-02): u mojeho zverejneneho spotu se ukazuje rozmazana verze,
/// stejna jako ve verejne databazi. Original zustava (iCloud, crew, otisk fotky, zruseni zverejneni).
final class PublicCopyTests: XCTestCase {
    // MARK: Co se ukaze kdy

    func testPrivateSpotShowsOriginal() {
        XCTAssertEqual(PublicCopyRule.shown(isCommunity: false, isPublished: false, photoIsPublished: false), .original)
        // Po zruseni zverejneni (spot uz neni verejny) zase original, i kdyby fotka zustala v seznamu.
        XCTAssertEqual(PublicCopyRule.shown(isCommunity: false, isPublished: false, photoIsPublished: true), .original)
    }

    func testPublishedSpotShowsPublicCopyOnlyForPublishedPhotos() {
        XCTAssertEqual(PublicCopyRule.shown(isCommunity: false, isPublished: true, photoIsPublished: true), .publicCopy)
        // Fotka, ktera ve verejne databazi neni (filtr ji nepustil, cizi z importu, jeste se nahrava): original.
        XCTAssertEqual(PublicCopyRule.shown(isCommunity: false, isPublished: true, photoIsPublished: false), .original)
    }

    func testCommunitySpotUsesCopyOnlyWhenPresent() {
        XCTAssertEqual(PublicCopyRule.shown(isCommunity: true, isPublished: false, photoIsPublished: false), .publicIfAvailable)
        // U ciziho spotu se nic nestahuje navic, soubor uz je verejna verze.
        XCTAssertFalse(PublicCopyRule.shouldFetch(.publicIfAvailable, hasPublicCopy: false, reblurDone: true))
    }

    func testFetchMissingCopyOnlyAfterReblur() {
        XCTAssertTrue(PublicCopyRule.shouldFetch(.publicCopy, hasPublicCopy: false, reblurDone: true))
        // Pred prenahranim starych fotek by se stahla stara nerozmazana verze.
        XCTAssertFalse(PublicCopyRule.shouldFetch(.publicCopy, hasPublicCopy: false, reblurDone: false))
        XCTAssertFalse(PublicCopyRule.shouldFetch(.publicCopy, hasPublicCopy: true, reblurDone: true))
        XCTAssertFalse(PublicCopyRule.shouldFetch(.original, hasPublicCopy: false, reblurDone: true))
    }

    func testSpotPhotoShown() {
        let spot = Spot(name: "Test", type: .railDown, latitude: 50, longitude: 14)
        spot.photoIDs = ["a", "b"]
        XCTAssertEqual(spot.photoShown("a"), .original)
        spot.publishedAt = Date()
        spot.publishedPhotoIDs = ["a"]
        XCTAssertEqual(spot.photoShown("a"), .publicCopy)
        XCTAssertEqual(spot.photoShown("b"), .original)
    }

    // MARK: Jednorazove prenahrani starych fotek

    func testReblurCandidates() {
        let local: Set<String> = ["a", "b", "c", "s1"]
        let ids = PublicCopyRule.reblurCandidates(published: [["a", "b"], ["b", "gone"], ["c"]], suggested: ["s1", "s-gone", "a"], exists: local.contains)
        XCTAssertEqual(ids, ["a", "b", "c", "s1"])
    }

    func testOnlyMyRecordsAreRewritten() {
        XCTAssertTrue(PublicCopyRule.isMine(creatorID: "_me", me: "_me"))
        // Schvalena fotka od nekoho jineho na mem spotu: jeho zaznam, prepsat nejde.
        XCTAssertFalse(PublicCopyRule.isMine(creatorID: "_other", me: "_me"))
        XCTAssertFalse(PublicCopyRule.isMine(creatorID: "", me: ""))
    }

    // MARK: Soubory

    func testPublicCopyIsBlurredAndOriginalStays() throws {
        let id = try XCTUnwrap(PhotoStore.save(imageData: checkerboard()))
        defer { PhotoStore.delete([id]) }
        let originalBefore = try Data(contentsOf: PhotoStore.url(for: id, .full))
        let thumbBefore = try Data(contentsOf: PhotoStore.url(for: id, .thumb))
        XCTAssertFalse(PhotoStore.hasPublicCopy(id))

        // Pevna oblast uprostred (Vision v simulatoru nefunguje), jinak stejny vypocet jako pri nahrani.
        XCTAssertTrue(PhotoStore.makePublicCopy(id, debugRegions: [CGRect(x: 0.3, y: 0.3, width: 0.4, height: 0.4)]))
        XCTAssertTrue(PhotoStore.hasPublicCopy(id))
        XCTAssertTrue(FileManager.default.fileExists(atPath: PhotoStore.publicURL(for: id, .thumb).path))
        // Original a nahled originalu (otisk pro duplicity, iCloud, crew) se nezmenily.
        XCTAssertEqual(try Data(contentsOf: PhotoStore.url(for: id, .full)), originalBefore)
        XCTAssertEqual(try Data(contentsOf: PhotoStore.url(for: id, .thumb)), thumbBefore)

        // Verejna kopie: mensi (1200 px) a uprostred rozmazana (sachovnice se slije), roh zustava ostry.
        let copy = try XCTUnwrap(PhotoStore.load(id, .full, shown: .publicCopy)?.cgImage)
        XCTAssertLessThanOrEqual(max(copy.width, copy.height), Int(PhotoStore.publicSize))
        XCTAssertLessThan(contrast(copy, around: CGPoint(x: 0.5, y: 0.5)), 60)
        XCTAssertGreaterThan(contrast(copy, around: CGPoint(x: 0.1, y: 0.1)), 150)
        // Original ukazuje dal ostrou sachovnici.
        let original = try XCTUnwrap(PhotoStore.load(id, .full, shown: .original)?.cgImage)
        XCTAssertGreaterThan(contrast(original, around: CGPoint(x: 0.5, y: 0.5)), 150)

        // Zruseni zverejneni: kopie pryc, ukazuje se original.
        PhotoStore.deletePublicCopies([id])
        XCTAssertFalse(PhotoStore.hasPublicCopy(id))
        XCTAssertTrue(PhotoStore.exists(id))
    }

    func testDeletingPhotoRemovesPublicCopy() throws {
        let id = try XCTUnwrap(PhotoStore.save(imageData: checkerboard()))
        XCTAssertTrue(PhotoStore.makePublicCopy(id, debugRegions: [CGRect(x: 0, y: 0, width: 0.2, height: 0.2)]))
        PhotoStore.delete([id])
        XCTAssertFalse(PhotoStore.hasPublicCopy(id))
        XCTAssertFalse(FileManager.default.fileExists(atPath: PhotoStore.publicURL(for: id, .thumb).path))
    }

    // MARK: Pomocne

    /// Cernobila sachovnice 1600 x 1200 (ctverce 20 px), at je rozmazani poznat podle kontrastu.
    private func checkerboard() -> Data {
        let size = CGSize(width: 1600, height: 1200)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            UIColor.black.setFill()
            for x in stride(from: 0, to: Int(size.width), by: 20) {
                for y in stride(from: 0, to: Int(size.height), by: 20) where (x / 20 + y / 20) % 2 == 0 {
                    ctx.fill(CGRect(x: x, y: y, width: 20, height: 20))
                }
            }
        }
        return image.jpegData(compressionQuality: 0.95)!
    }

    /// Rozdil nejsvetlejsiho a nejtmavsiho pixelu (0 az 255) ve ctverci 40 px kolem bodu (0 az 1).
    private func contrast(_ image: CGImage, around point: CGPoint) -> Int {
        let side = 40
        var pixels = [UInt8](repeating: 0, count: side * side)
        let context = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side,
                                space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        let x = CGFloat(image.width) * point.x - CGFloat(side) / 2
        let y = CGFloat(image.height) * point.y - CGFloat(side) / 2
        context.draw(image, in: CGRect(x: -x, y: -y, width: CGFloat(image.width), height: CGFloat(image.height)))
        return Int(pixels.max()!) - Int(pixels.min()!)
    }
}
