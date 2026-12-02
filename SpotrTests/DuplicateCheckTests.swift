import XCTest
@testable import Spotr

/// Duplicitni spoty pri pridani: okruh 40 m, stejna fotka i dal, razeni a odmitnute spoty.
final class DuplicateCheckTests: XCTestCase {
    private let lat = 50.0800
    private let lon = 14.4300
    /// Asi 1 m na sever ve stupnich.
    private let meter = 1.0 / 111_195

    private let photoA: UInt64 = 0xF0F0_AAAA_1234_5678
    private let photoB: UInt64 = 0x0F0F_5555_8765_4321

    private func spot(_ north: Double, hashes: [UInt64] = []) -> DuplicateCheck.Existing {
        DuplicateCheck.Existing(id: UUID(), latitude: lat + north * meter, longitude: lon, hashes: hashes)
    }

    func testSpotWithinRadiusIsCandidate() {
        let near = spot(12)
        let edge = spot(39)
        let far = spot(60)
        let result = DuplicateCheck.candidates(latitude: lat, longitude: lon, hashes: [], among: [far, edge, near])
        XCTAssertEqual(result.map(\.id), [near.id, edge.id])
        XCTAssertEqual(result[0].meters, 12, accuracy: 0.5)
        XCTAssertTrue(result[0].isLikely)
        XCTAssertFalse(result[1].isLikely, "39 m je jen 'neni to tenhle?', ne skoro jiste")
    }

    func testSamePhotoFarFromPinIsCandidateAndFirst() {
        let near = spot(10)
        // Stejna fotka, jen o par bitu jinak (zmensena a znovu zkomprimovana kopie), 500 m daleko.
        let same = spot(500, hashes: [photoA ^ 0b1011])
        let result = DuplicateCheck.candidates(latitude: lat, longitude: lon, hashes: [photoA], among: [near, same])
        XCTAssertEqual(result.map(\.id), [same.id, near.id])
        XCTAssertTrue(result[0].samePhoto)
        XCTAssertTrue(result[0].isLikely)
        XCTAssertFalse(result[1].samePhoto)
    }

    func testDifferentPhotoFarAwayIsNotCandidate() {
        let other = spot(500, hashes: [photoB])
        XCTAssertTrue(DuplicateCheck.candidates(latitude: lat, longitude: lon, hashes: [photoA], among: [other]).isEmpty)
    }

    func testSamePhotoBeyondAreaIsIgnored() {
        let veryFar = spot(5000, hashes: [photoA])
        XCTAssertTrue(DuplicateCheck.candidates(latitude: lat, longitude: lon, hashes: [photoA], among: [veryFar]).isEmpty)
    }

    func testFlatImageHashNeverMatches() {
        // Cerna fotka: otisk same nuly by se "shodoval" s kazdou jinou cernou fotkou.
        let black = spot(800, hashes: [0])
        XCTAssertTrue(DuplicateCheck.candidates(latitude: lat, longitude: lon, hashes: [0], among: [black]).isEmpty)
        XCTAssertFalse(DuplicateCheck.isUsable(0))
        XCTAssertFalse(DuplicateCheck.isUsable(.max))
        XCTAssertTrue(DuplicateCheck.isUsable(photoA))
    }

    func testIgnoredAndLimit() {
        let spots = (1...5).map { spot(Double($0) * 5) }
        let result = DuplicateCheck.candidates(latitude: lat, longitude: lon, hashes: [], among: spots, ignoring: [spots[0].id])
        XCTAssertEqual(result.count, DuplicateCheck.maxCandidates)
        XCTAssertEqual(result.map(\.id), Array(spots[1...3].map(\.id)))
    }

    func testHashDistance() {
        XCTAssertEqual(DuplicateCheck.distance(photoA, photoA), 0)
        XCTAssertEqual(DuplicateCheck.distance(0b1111, 0b0101), 2)
        // Ruzne fotky se lisi zhruba v polovine bitu, daleko nad prahem.
        XCTAssertGreaterThan(DuplicateCheck.distance(photoA, photoB), DuplicateCheck.samePhotoBits)
    }

    func testDHash() {
        // Svetla vlevo, tmava vpravo: kazdy bod je svetlejsi nez soused vpravo, vsechny bity 1.
        let falling = (0..<8).flatMap { _ in (0..<9).map { UInt8(255 - $0 * 20) } }
        XCTAssertEqual(DuplicateCheck.dHash(gray: falling), .max)
        let rising = (0..<8).flatMap { _ in (0..<9).map { UInt8($0 * 20) } }
        XCTAssertEqual(DuplicateCheck.dHash(gray: rising), 0)
        XCTAssertNil(DuplicateCheck.dHash(gray: [1, 2, 3]))
    }

    func testFingerprintSurvivesResave() throws {
        // Stejny obrazek ulozeny jako original a jako mensi kopie (jako PhotoStore) ma skoro stejny otisk.
        let size = 600
        let context = try XCTUnwrap(CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 0.2, green: 0.3, blue: 0.4, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        for i in 0..<12 {
            context.setFillColor(red: Double(i % 3) / 2, green: Double(i % 4) / 3, blue: Double(i % 5) / 4, alpha: 1)
            context.fill(CGRect(x: i * 47 % 500, y: i * 83 % 480, width: 60 + i * 9, height: 40 + i * 11))
        }
        let image = try XCTUnwrap(context.makeImage())
        let folder = FileManager.default.temporaryDirectory
        let original = folder.appendingPathComponent("dup-original.png")
        let small = folder.appendingPathComponent("dup-small.jpg")
        try UIImage(cgImage: image).pngData()?.write(to: original)
        let resized = UIGraphicsImageRenderer(size: CGSize(width: 150, height: 150)).image { _ in
            UIImage(cgImage: image).draw(in: CGRect(x: 0, y: 0, width: 150, height: 150))
        }
        try resized.jpegData(compressionQuality: 0.6)?.write(to: small)
        let a = try XCTUnwrap(PhotoFingerprint.hash(of: original))
        let b = try XCTUnwrap(PhotoFingerprint.hash(of: small))
        XCTAssertTrue(DuplicateCheck.isUsable(a))
        XCTAssertLessThanOrEqual(DuplicateCheck.distance(a, b), DuplicateCheck.samePhotoBits)
    }
}
