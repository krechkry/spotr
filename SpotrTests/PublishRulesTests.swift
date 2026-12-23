import XCTest
import CloudKit
@testable import Spotr

/// Opravy z auditu komunity a moderace (2026-12-23, verze 1.2.1), `PublishRules.swift`.
final class PublishRulesTests: XCTestCase {
    // MARK: 1: sede fotky u ciziho spotu hned po startu

    /// Hned po startu appka zna jen fotky ze stazenych dlazdic (zatim zadne). Karta ciziho spotu
    /// z mezipameti chtela fotku a ta se nestahla. Fotka ciziho spotu v mezipameti je znama.
    func testPhotoOfCachedCommunitySpotIsKnownBeforeTilesLoad() {
        XCTAssertTrue(PhotoFetchRule.isKnown("p1", known: [], cachedCommunityPhotos: ["p1", "p2"]))
        XCTAssertTrue(PhotoFetchRule.isKnown("p3", known: ["p3"], cachedCommunityPhotos: []))
    }

    /// Moje soukroma fotka, ktera v telefonu chybi, se ve verejne databazi dal nehleda.
    func testUnknownPhotoIsNotFetched() {
        XCTAssertFalse(PhotoFetchRule.isKnown("mine", known: ["p3"], cachedCommunityPhotos: ["p1"]))
    }

    /// Odmitnuta fotka, ktera prisla se stazenou dlazdici: karta se zkusi nacist znovu. Jina ne.
    func testRefusedPhotoRetriesAfterTilesLoad() {
        XCTAssertTrue(PhotoFetchRule.shouldRetry(refused: ["p1"], nowKnown: ["p1", "p2"]))
        XCTAssertFalse(PhotoFetchRule.shouldRetry(refused: ["mine"], nowKnown: ["p1", "p2"]))
        XCTAssertFalse(PhotoFetchRule.shouldRetry(refused: [], nowKnown: ["p1"]))
    }
}
