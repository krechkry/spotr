import XCTest
@testable import Spotr

/// Uklid mezipameti komunity a rychla kontrola v kole zverejnovani (od 2026-12-19, `CommunityCache.swift`).
final class CommunityCacheTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 2_000_000_000)
    private func days(_ n: Double) -> Date { now.addingTimeInterval(-n * 86_400) }

    // MARK: - Dlazdice

    func testKeptTilesDropsOldOnes() {
        let visits = TileVisits(["u2fk": days(1), "u2fm": days(29), "u2fs": days(31)])
        XCTAssertEqual(CommunityCacheRule.keptTiles(visits, now: now), ["u2fk", "u2fm"])
    }

    func testKeptTilesLimitsCountToNewest() {
        var dates: [String: Date] = [:]
        for i in 0..<(CommunityCacheRule.maxTiles + 5) { dates["t\(i)"] = days(Double(i) / 100) }
        let kept = CommunityCacheRule.keptTiles(TileVisits(dates), now: now)
        XCTAssertEqual(kept.count, CommunityCacheRule.maxTiles)
        XCTAssertTrue(kept.contains("t0"))
        XCTAssertFalse(kept.contains("t\(CommunityCacheRule.maxTiles + 4)"))
    }

    func testVisitsRecordAndForget() {
        var visits = TileVisits()
        visits.record(["a", "", "b"], at: days(2))
        visits.record(["a"], at: days(1))
        XCTAssertEqual(visits.dates, ["a": days(1), "b": days(2)])
        visits.forget(["b"])
        XCTAssertEqual(Array(visits.dates.keys), ["a"])
        XCTAssertEqual(TileVisits.decode(visits.encoded()), visits)
        XCTAssertEqual(TileVisits.decode("nonsense"), TileVisits())
    }

    // MARK: - Co smazat

    func testEvictsOldUnknownAndKeepsProtectedAndVisible() {
        let fresh = UUID(), old = UUID(), unknown = UUID(), protected = UUID(), visible = UUID()
        let items: [CommunityCacheRule.Item] = [
            .init(id: fresh, geohash: "new1", isProtected: false),
            .init(id: old, geohash: "old1", isProtected: false),
            .init(id: unknown, geohash: "none", isProtected: false),
            .init(id: protected, geohash: "old1", isProtected: true),
            .init(id: visible, geohash: "here", isProtected: false),
        ]
        let visits = TileVisits(["new1": days(3), "old1": days(45)])
        let evicted = CommunityCacheRule.evict(items, visits: visits, now: now, keepTiles: ["here"])
        XCTAssertEqual(Set(evicted), [old, unknown])
    }

    func testEvictAllKeepsOnlyProtected() {
        let a = UUID(), b = UUID()
        let items: [CommunityCacheRule.Item] = [.init(id: a, geohash: "x", isProtected: false), .init(id: b, geohash: "x", isProtected: true)]
        XCTAssertEqual(CommunityCacheRule.evictAll(items), [a])
    }

    func testPhotosToDeleteSkipsSharedAndDuplicates() {
        let photos = CommunityCacheRule.photosToDelete(evicted: [["p1", "p2"], ["p2", "p3"]], kept: ["p3", "own"])
        XCTAssertEqual(photos, ["p1", "p2"])
    }

    func testCleanupOncePerDay() {
        XCTAssertTrue(CommunityCacheRule.isDue(lastRun: nil, now: now))
        XCTAssertFalse(CommunityCacheRule.isDue(lastRun: days(0.5), now: now))
        XCTAssertTrue(CommunityCacheRule.isDue(lastRun: days(1), now: now))
        // Hodiny posunute dozadu: radsi uklidit.
        XCTAssertTrue(CommunityCacheRule.isDue(lastRun: now.addingTimeInterval(3600), now: now))
    }

    // MARK: - Misto v telefonu

    func testPhotoIDFromFileName() {
        XCTAssertEqual(StorageUsage.photoID(fromFileName: "ABC.jpg"), "ABC")
        XCTAssertEqual(StorageUsage.photoID(fromFileName: "ABC-thumb.jpg"), "ABC")
        XCTAssertEqual(StorageUsage.photoID(fromFileName: "ABC-public.jpg"), "ABC")
        XCTAssertEqual(StorageUsage.photoID(fromFileName: "ABC-public-thumb.jpg"), "ABC")
        XCTAssertEqual(StorageUsage.photoID(fromFileName: "video-ABC.mp4"), "video-ABC")
        XCTAssertEqual(StorageUsage.photoID(fromFileName: "video-ABC-public.mp4"), "video-ABC")
        XCTAssertNil(StorageUsage.photoID(fromFileName: "noextension"))
    }

    func testOtherIsNeverNegative() {
        XCTAssertEqual(StorageUsage(myPhotos: 10, communityPhotos: 5, database: 1, caches: 1, total: 20).other, 3)
        XCTAssertEqual(StorageUsage(myPhotos: 10, total: 5).other, 0)
    }

    // MARK: - Kolo zverejnovani

    private func snapshot() -> PublishRound.Snapshot {
        PublishRound.Snapshot(photoIDs: ["a", "b"], publishedPhotoIDs: ["a", "b"], privatePhotoIDs: [], geohash: "u2fk", tile: "u2fk",
                              reviewRaw: "", uploadedFingerprint: "f1", currentFingerprint: "f1", hasPhotoChecks: false)
    }

    private func upToDate(_ s: PublishRound.Snapshot, exists: Set<String> = ["a", "b", "c"], rejected: Set<String> = []) -> Bool {
        PublishRound.isUpToDate(s, exists: { exists.contains($0) }, isRejected: { rejected.contains($0) })
    }

    func testUnchangedSpotIsUpToDate() {
        XCTAssertTrue(upToDate(snapshot()))
    }

    func testChangesNeedTheFullRound() {
        var s = snapshot(); s.currentFingerprint = "f2"
        XCTAssertFalse(upToDate(s), "zmeneny spot")
        s = snapshot(); s.uploadedFingerprint = ""; s.currentFingerprint = ""
        XCTAssertFalse(upToDate(s), "nikdy nenahrany")
        s = snapshot(); s.photoIDs.append("c")
        XCTAssertFalse(upToDate(s), "nova fotka")
        s = snapshot(); s.photoIDs = ["a"]
        XCTAssertFalse(upToDate(s), "smazana fotka")
        XCTAssertFalse(upToDate(snapshot(), rejected: ["b"]), "zamitnuta fotka")
        s = snapshot(); s.tile = "u2fm"
        XCTAssertFalse(upToDate(s), "jina dlazdice")
        s = snapshot(); s.reviewRaw = ReviewState.check.rawValue
        XCTAssertFalse(upToDate(s), "ceka na rozhodnuti o moderaci")
        s = snapshot(); s.hasPhotoChecks = true
        XCTAssertFalse(upToDate(s), "fotky ve fronte moderatora")
    }

    func testPrivateMissingOrRejectedNewPhotoIsNoWork() {
        var s = snapshot(); s.photoIDs.append("c"); s.privatePhotoIDs = ["c"]
        XCTAssertTrue(upToDate(s), "jen pro me")
        s = snapshot(); s.photoIDs.append("d")
        XCTAssertTrue(upToDate(s), "fotka jeste neni v telefonu")
        s = snapshot(); s.photoIDs.append("c")
        XCTAssertTrue(upToDate(s, rejected: ["c"]), "neprosla moderaci")
    }
}
