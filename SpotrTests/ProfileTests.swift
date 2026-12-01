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

    func testProfilePhotoChangesFingerprintOnlyWhenThere() {
        // Bez fotky stejny otisk jako pred buildem 11 (profil se po aktualizaci nenahrava znovu).
        let plain = ProfileFields(nickname: "K", sports: ["bmx"])
        XCTAssertEqual(ProfileFields(nickname: "K", sports: ["bmx"], photoHash: "").fingerprint, plain.fingerprint)
        let withPhoto = ProfileFields(nickname: "K", sports: ["bmx"], photoHash: "abc")
        XCTAssertNotEqual(withPhoto.fingerprint, plain.fingerprint)
        XCTAssertNotEqual(withPhoto.fingerprint, ProfileFields(nickname: "K", sports: ["bmx"], photoHash: "def").fingerprint)
        XCTAssertFalse(ProfileFields(nickname: "", sports: [], photoHash: "abc").isEmpty)
    }

    func testProfileWithoutPhotoDoesNotSendAvatarField() {
        // Pole avatar jen kdyz fotka je, at profil funguje i se schematem bez tohoto pole.
        let record = CKRecord(recordType: "Profile", recordID: CKRecord.ID(recordName: "profile.me"))
        ProfileFields(nickname: "Honza", sports: ["skate"]).write(to: record)
        XCTAssertFalse(record.allKeys().contains("avatar"))
        XCTAssertFalse(record.changedKeys().contains("avatar"))
        let file = FileManager.default.temporaryDirectory.appending(path: "avatar-test.jpg")
        try? Data([1, 2, 3]).write(to: file)
        ProfileFields(nickname: "Honza", sports: ["skate"], photoHash: "abc", photoURL: file).write(to: record)
        XCTAssertNotNil(record["avatar"] as? CKAsset)
        XCTAssertEqual(ProfileFields(record: record).photoURL, file)
    }
}
