import XCTest
import CloudKit
@testable import Spotr

/// Profil (prezdivka a na cem jezdim) a poradi sportu.
final class ProfileTests: XCTestCase {
    func testSportListDropsUnknownAndDuplicates() {
        XCTAssertEqual(Sport.list(["scoot", "bmx", "surf", "scoot"]), [.scoot, .bmx])
    }

    func testMySportsComeFirst() {
        XCTAssertEqual(Sport.ordered(mine: [.scoot, .bmx]), [.scoot, .bmx, .skate, .inline, .mtb])
        XCTAssertEqual(Sport.ordered(mine: []), Sport.allCases)
    }

    func testProfileFingerprintWithoutSportsStaysTheSame() {
        // Stary profil jen s prezdivkou se po aktualizaci nema nahravat znovu.
        XCTAssertEqual(ProfileFields(nickname: "Krystof", sports: []).fingerprint, SyncHash.of("Krystof"))
        XCTAssertNotEqual(ProfileFields(nickname: "Krystof", sports: ["bmx"]).fingerprint, SyncHash.of("Krystof"))
        XCTAssertNotEqual(
            ProfileFields(nickname: "K", sports: ["bmx", "scoot"]).fingerprint,
            ProfileFields(nickname: "K", sports: ["scoot", "bmx"]).fingerprint
        )
    }

    func testProfileRecordRoundTrip() {
        let record = CKRecord(recordType: "Profile", recordID: CKRecord.ID(recordName: "profile.me"))
        let profile = ProfileFields(nickname: "Honza", sports: ["skate", "bmx"])
        profile.write(to: record)
        XCTAssertEqual(ProfileFields(record: record), profile)
        XCTAssertTrue(ProfileFields(nickname: "", sports: []).isEmpty)
        XCTAssertFalse(ProfileFields(nickname: "", sports: ["bmx"]).isEmpty)
    }
}
