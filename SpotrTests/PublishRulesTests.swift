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

    // MARK: 2: neuspesne stazeni fotky se do restartu nezkusilo

    /// Driv: jednou selhalo = do restartu appky nikdy. Ted po pauze znovu.
    func testFailedPhotoRetriesAfterPause() {
        var memory = PhotoFetchMemory()
        let start = Date(timeIntervalSince1970: 1_000)
        XCTAssertTrue(memory.canTry("p1|f", now: start))
        memory.failed("p1|f", at: start)
        XCTAssertFalse(memory.canTry("p1|f", now: start.addingTimeInterval(5)))
        XCTAssertTrue(memory.canTry("p1|f", now: start.addingTimeInterval(PhotoFetchMemory.retryAfter)))
        XCTAssertTrue(memory.canTry("p2|f", now: start.addingTimeInterval(5)))
    }

    /// Navrat do appky: vsechno hned znovu a karta se ma nacist znovu (jen kdyz neco selhalo).
    func testForegroundForgetsFailures() {
        var memory = PhotoFetchMemory()
        let start = Date(timeIntervalSince1970: 1_000)
        XCTAssertFalse(memory.forgetAll())
        memory.failed("p1|v", at: start)
        XCTAssertTrue(memory.forgetAll())
        XCTAssertTrue(memory.canTry("p1|v", now: start.addingTimeInterval(1)))
    }

    /// Smazana fotka (zaznam neni) se nezkousi dokola, ani po navratu do appky. Uspech zapomene chybu.
    func testGonePhotoIsNotRetried() {
        var memory = PhotoFetchMemory()
        let start = Date(timeIntervalSince1970: 1_000)
        memory.failed("gone|f", at: start, isGone: true)
        _ = memory.forgetAll()
        XCTAssertFalse(memory.canTry("gone|f", now: start.addingTimeInterval(3_600)))
        memory.failed("p1|t", at: start)
        memory.succeeded("p1|t")
        XCTAssertTrue(memory.canTry("p1|t", now: start))
    }

    // MARK: B (build 50): dalsi pokus i pro fotky, ktere selhaly pozdeji

    /// Fotka, ktera selhala o chvili pozdeji (tady 2 s), byla pri jedinem pokusu jeste v pauze a uz se nezkusila.
    /// Ted se po pokusu naplanuje dalsi podle nejstarsi chyby, ktera jeste ceka, dokud nejaka ceka.
    func testRetryIsPlannedUntilAllFailuresAreTried() {
        var memory = PhotoFetchMemory()
        let start = Date(timeIntervalSince1970: 1_000)
        XCTAssertNil(memory.nextRetry(now: start))
        memory.failed("p1|f", at: start)
        memory.failed("p2|f", at: start.addingTimeInterval(2))
        XCTAssertEqual(memory.nextRetry(now: start) ?? -1, PhotoFetchMemory.retryAfter, accuracy: 0.001)

        // Prvni pokus: p1 uz smi, p2 je porad v pauze. Dalsi pokus za 2 s.
        let first = start.addingTimeInterval(PhotoFetchMemory.retryAfter)
        XCTAssertTrue(memory.canTry("p1|f", now: first))
        XCTAssertFalse(memory.canTry("p2|f", now: first))
        let next = memory.retryFired(now: first) ?? -1
        XCTAssertEqual(next, 2, accuracy: 0.001)
        XCTAssertTrue(memory.canTry("p1|f", now: first))

        // Druhy pokus: p2 smi a uz nic neceka.
        let second = first.addingTimeInterval(2)
        XCTAssertTrue(memory.canTry("p2|f", now: second))
        XCTAssertNil(memory.retryFired(now: second))

        // p1 pri druhem pokusu selhal znovu: zase podle nej.
        memory.failed("p1|f", at: second)
        XCTAssertEqual(memory.nextRetry(now: second) ?? -1, PhotoFetchMemory.retryAfter, accuracy: 0.001)
    }

    /// Stara chyba, kterou karta uz nezkusila (karta zavrena), nevede k pokusum dokola.
    func testOldFailureDoesNotLoopRetries() {
        var memory = PhotoFetchMemory()
        let start = Date(timeIntervalSince1970: 1_000)
        memory.failed("p1|f", at: start)
        let late = start.addingTimeInterval(PhotoFetchMemory.retryAfter * 10)
        XCTAssertEqual(memory.nextRetry(now: late), PhotoFetchMemory.minimumDelay)
        XCTAssertNil(memory.retryFired(now: late))
        XCTAssertTrue(memory.canTry("p1|f", now: late))
        // Smazana fotka se nepocita.
        memory.failed("gone|f", at: late, isGone: true)
        XCTAssertNil(memory.nextRetry(now: late))
    }

    // MARK: 6: verejny spot kamarada z crew

    /// Muj spot (i bez autora, pridany pred iCloudem) nahrava muj telefon. Kamaraduv spot z crew ne,
    /// i kdyz ma datum zverejneni (prislo z iCloudu crew).
    func testOnlyMySpotsUploadHere() {
        XCTAssertTrue(PublishOwner.uploadsHere(isPublished: true, addedByID: "me", me: "me"))
        XCTAssertTrue(PublishOwner.uploadsHere(isPublished: true, addedByID: "", me: "me"))
        XCTAssertFalse(PublishOwner.uploadsHere(isPublished: true, addedByID: "friend", me: "me"))
        XCTAssertFalse(PublishOwner.uploadsHere(isPublished: false, addedByID: "me", me: "me"))
    }

    /// Zaznam kamarada (zapsany do seznamu nahranych starsim buildem) se nemaze, ani s roli Moderator.
    func testFriendsPublicRecordIsNotDeleted() {
        XCTAssertFalse(PublishOwner.deletes(creatorID: "friend", me: "me"))
        XCTAssertTrue(PublishOwner.deletes(creatorID: "me", me: "me"))
        XCTAssertTrue(PublishOwner.deletes(creatorID: nil, me: "me"))
        XCTAssertFalse(PublishOwner.deletes(creatorID: "", me: ""))
    }

    // MARK: A (build 50): spot kamarada v crew zverejnuje a rusi jen on sam

    /// Zakladatel crew mohl v Upravit zverejnit kamaraduv spot (zona crew je jeho). Ted jen muj spot.
    func testFriendsCrewSpotCannotBeSharedByOthers() {
        XCTAssertFalse(PublishControl.canShare(isCommunity: false, isPublished: false, zoneIsMine: true, isRemoved: false,
                                               addedByID: "friend", me: "me"))
        XCTAssertTrue(PublishControl.canShare(isCommunity: false, isPublished: false, zoneIsMine: true, isRemoved: false,
                                              addedByID: "me", me: "me"))
        // Spot bez autora (pridany pred iCloudem) je muj.
        XCTAssertTrue(PublishControl.canShare(isCommunity: false, isPublished: false, zoneIsMine: true, isRemoved: false,
                                              addedByID: "", me: "me"))
        // Jako drive: verejny, cizi zona, odstraneny moderatorem nebo cizi verejny spot ne.
        XCTAssertFalse(PublishControl.canShare(isCommunity: false, isPublished: true, zoneIsMine: true, isRemoved: false,
                                               addedByID: "me", me: "me"))
        XCTAssertFalse(PublishControl.canShare(isCommunity: false, isPublished: false, zoneIsMine: false, isRemoved: false,
                                               addedByID: "me", me: "me"))
        XCTAssertFalse(PublishControl.canShare(isCommunity: false, isPublished: false, zoneIsMine: true, isRemoved: true,
                                               addedByID: "me", me: "me"))
        XCTAssertFalse(PublishControl.canShare(isCommunity: true, isPublished: false, zoneIsMine: true, isRemoved: false,
                                               addedByID: "", me: "me"))
    }

    /// Prestat sdilet videl kazdy clen crew. Ted jen autor spotu.
    func testOnlyAuthorCanStopSharing() {
        XCTAssertTrue(PublishControl.canStop(isPublished: true, addedByID: "me", me: "me"))
        XCTAssertTrue(PublishControl.canStop(isPublished: true, addedByID: "", me: "me"))
        XCTAssertFalse(PublishControl.canStop(isPublished: true, addedByID: "friend", me: "me"))
        XCTAssertFalse(PublishControl.canStop(isPublished: false, addedByID: "me", me: "me"))
    }

    /// Spot zverejneny z jineho telefonu (review se nesynchronizuje, je prazdne) a jeste nenahrany: kdyz ve verejne
    /// databazi neni, jde pres moderaci jako novy (check), ne rovnou ven. Kdyz tam je, nahraje se jako drive.
    func testUnknownUnuploadedSpotGoesThroughReview() {
        XCTAssertTrue(PublishReview.needsServerCheck(reviewRaw: "", uploadedFingerprint: ""))
        XCTAssertFalse(PublishReview.needsServerCheck(reviewRaw: "", uploadedFingerprint: "abc"))
        XCTAssertFalse(PublishReview.needsServerCheck(reviewRaw: ReviewState.check.rawValue, uploadedFingerprint: ""))
        XCTAssertFalse(PublishReview.needsServerCheck(reviewRaw: ReviewState.pending.rawValue, uploadedFingerprint: ""))

        let missing = PublishReview.reviewAfterServerCheck(recordExists: false)
        XCTAssertEqual(missing, ReviewState.check.rawValue)
        XCTAssertEqual(PublishReview.step(reviewRaw: missing, failedUploads: 0), .decide)
        let exists = PublishReview.reviewAfterServerCheck(recordExists: true)
        XCTAssertEqual(PublishReview.step(reviewRaw: exists, failedUploads: 0), .keep)
    }

    // MARK: 5: neuspesne nahrani zverejneneho spotu se samo neopakovalo

    /// Kolo s chybou: dalsi pokus sam po pauze, ktera se prodluzuje, nejvys nekolikrat. Uspesne kolo vynuluje.
    func testFailedPublishRoundRetriesWithGrowingPause() {
        var retry = PublishRetry()
        XCTAssertNil(retry.roundFinished(failed: false))
        var delays: [TimeInterval] = []
        while let delay = retry.roundFinished(failed: true) { delays.append(delay) }
        XCTAssertEqual(delays, PublishRetry.delays)
        XCTAssertEqual(delays, delays.sorted())
        // Po navratu do appky zase od kratke pauzy.
        retry.reset()
        XCTAssertEqual(retry.roundFinished(failed: true), PublishRetry.delays[0])
        XCTAssertNil(retry.roundFinished(failed: false))
        XCTAssertEqual(retry.roundFinished(failed: true), PublishRetry.delays[0])
    }

    /// Karta: muj zverejneny spot bez nahraneho otisku ceka na nahrani. Nahrany ne, kamaraduv z crew ne.
    func testCardShowsWaitingForUpload() {
        XCTAssertTrue(PublishOwner.isWaitingForUpload(isPublished: true, addedByID: "me", me: "me", uploadedFingerprint: ""))
        XCTAssertFalse(PublishOwner.isWaitingForUpload(isPublished: true, addedByID: "me", me: "me", uploadedFingerprint: "abc"))
        XCTAssertFalse(PublishOwner.isWaitingForUpload(isPublished: true, addedByID: "friend", me: "me", uploadedFingerprint: ""))
        XCTAssertFalse(PublishOwner.isWaitingForUpload(isPublished: false, addedByID: "me", me: "me", uploadedFingerprint: ""))
    }

    // MARK: 8: novy spot bez moderatora, kdyz se nenahrala fotka

    /// Driv: fotka se nenahrala, rozhodlo se nad zbytkem (treba nad prazdnym seznamem) a spot sel ven
    /// bez moderatora. Ted se novy spot nenahraje, dokud nejsou nahore vsechny fotky.
    func testNewSpotWaitsUntilAllPhotosUploaded() {
        XCTAssertEqual(PublishReview.step(reviewRaw: ReviewState.check.rawValue, failedUploads: 1), .wait)
        XCTAssertEqual(PublishReview.step(reviewRaw: ReviewState.check.rawValue, failedUploads: 0), .decide)
    }

    /// Spot uz rozhodnuty (schvaleny nebo ceka) se nahrava jako drive, i kdyz nejaka fotka selhala.
    func testDecidedSpotKeepsUploading() {
        XCTAssertEqual(PublishReview.step(reviewRaw: "", failedUploads: 2), .keep)
        XCTAssertEqual(PublishReview.step(reviewRaw: ReviewState.pending.rawValue, failedUploads: 1), .keep)
        XCTAssertEqual(PublishReview.step(reviewRaw: ReviewState.approved.rawValue, failedUploads: 0), .keep)
    }

    // MARK: C (build 50): fotka, ze ktere nejde vyrobit verejna kopie

    /// Driv novy spot s takovou fotkou cekal na nahrani navzdy. Ted se fotka vynecha po `limit` pokusech v popredi,
    /// pokusy na pozadi se nepocitaji (export videa tam muze byt docasne omezeny).
    func testPhotoIsSkippedAfterRepeatedCopyFailures() {
        var memory = PublicCopyFailures()
        XCTAssertFalse(memory.failed("v1", inForeground: false))
        XCTAssertFalse(memory.failed("v1", inForeground: false))
        XCTAssertFalse(memory.isSkipped("v1"))
        for _ in 1..<PublicCopyFailures.limit {
            XCTAssertFalse(memory.failed("v1", inForeground: true))
        }
        XCTAssertTrue(memory.failed("v1", inForeground: true))
        XCTAssertTrue(memory.isSkipped("v1"))
        XCTAssertFalse(memory.isSkipped("p2"))
        // Pamet prezije novy start appky.
        let data = try! JSONEncoder().encode(memory)
        XCTAssertTrue(try! JSONDecoder().decode(PublicCopyFailures.self, from: data).isSkipped("v1"))
    }

    /// Docasna chyba: kopie se pak povede a pocita se znovu od nuly.
    func testCopySuccessResetsFailures() {
        var memory = PublicCopyFailures()
        memory.failed("p1", inForeground: true)
        memory.failed("p1", inForeground: true)
        memory.succeeded("p1")
        XCTAssertFalse(memory.failed("p1", inForeground: true))
        XCTAssertFalse(memory.isSkipped("p1"))
    }

    /// Novy spot: vynechana fotka uz na nahrani neceka. Kdyz nezbude zadna nahrana fotka, spot nejde ven.
    func testNewSpotWithoutPreparablePhotoIsNotPublished() {
        let check = ReviewState.check.rawValue
        XCTAssertEqual(PublishReview.step(reviewRaw: check, failedUploads: 0, uploadedPhotos: 0, skippedPhotos: 1), .noPhoto)
        XCTAssertEqual(PublishReview.step(reviewRaw: check, failedUploads: 0, uploadedPhotos: 2, skippedPhotos: 1), .decide)
        // Dokud se nektera fotka jeste zkousi, spot ceka.
        XCTAssertEqual(PublishReview.step(reviewRaw: check, failedUploads: 1, uploadedPhotos: 0, skippedPhotos: 1), .wait)
        // Spot zverejneny schvalne bez fotek (zadna vynechana) jde ven jako drive.
        XCTAssertEqual(PublishReview.step(reviewRaw: check, failedUploads: 0, uploadedPhotos: 0, skippedPhotos: 0), .decide)
        // Uz schvaleny spot se nahrava dal, jen bez vynechane fotky.
        XCTAssertEqual(PublishReview.step(reviewRaw: "", failedUploads: 0, uploadedPhotos: 0, skippedPhotos: 1), .keep)
    }

    // MARK: 9: pojistka bez pole review pri kazde chybe

    /// Vypadek site uz neposle spot bez pole review (tedy bez moderatora). Kolo to zkusi znovu cele.
    func testNetworkErrorDoesNotDropReviewField() {
        XCTAssertFalse(SchemaFallback.applies(to: CKError(.networkUnavailable)))
        XCTAssertFalse(SchemaFallback.applies(to: CKError(.networkFailure)))
        XCTAssertFalse(SchemaFallback.applies(to: CKError(.serviceUnavailable)))
        XCTAssertFalse(SchemaFallback.applies(to: CKError(.requestRateLimited)))
        XCTAssertFalse(SchemaFallback.applies(to: CKError(.notAuthenticated)))
        XCTAssertFalse(SchemaFallback.applies(to: URLError(.notConnectedToInternet)))
    }

    /// Vnitrni chyba serveru (CloudKit ji hlasi i jako serverRejectedRequest) neni chyba schematu:
    /// spot nejde ven bez pole review, kolo se zopakuje cele.
    func testServerRejectedRequestDoesNotDropReviewField() {
        XCTAssertFalse(SchemaFallback.applies(to: CKError(.serverRejectedRequest)))
        let id = CKRecord.ID(recordName: "spot.x")
        let partial = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: [id: CKError(.serverRejectedRequest)]])
        XCTAssertFalse(SchemaFallback.applies(to: partial))
    }

    /// Server odmitl nezname pole (neni v produkcnim schematu): pojistka plati, i zabalena v castecne chybe.
    func testSchemaErrorUsesFallback() {
        XCTAssertTrue(SchemaFallback.applies(to: CKError(.invalidArguments)))
        let id = CKRecord.ID(recordName: "spot.x")
        let partial = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: [id: CKError(.invalidArguments)]])
        XCTAssertTrue(SchemaFallback.applies(to: partial))
        let partialNetwork = CKError(.partialFailure, userInfo: [CKPartialErrorsByItemIDKey: [id: CKError(.networkFailure)]])
        XCTAssertFalse(SchemaFallback.applies(to: partialNetwork))
    }

    // MARK: E (build 50): chyba nahrani prebite fotky pro moderatora

    /// Prebita fotka se nenahrala nebo nema zaznam ve fronte: kolo je neuspesne a samo se zopakuje.
    func testFailedPhotoCheckUploadFailsRound() {
        var route = PhotoCheckRoute()
        route.sentForCheck(uploaded: true, queued: true)
        XCTAssertFalse(route.failed)
        route.sentForCheck(uploaded: false, queued: false)
        XCTAssertTrue(route.failed)

        var queueFailed = PhotoCheckRoute()
        queueFailed.sentForCheck(uploaded: true, queued: false)
        XCTAssertTrue(queueFailed.failed)
        // Dalsi uspech chybu nesmaze.
        queueFailed.sentForCheck(uploaded: true, queued: true)
        XCTAssertTrue(queueFailed.failed)

        var retry = PublishRetry()
        XCTAssertEqual(retry.roundFinished(failed: queueFailed.failed), PublishRetry.delays[0])
    }
}
