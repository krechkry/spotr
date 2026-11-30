import XCTest
import CloudKit
import SwiftData
@testable import Spotr

/// Street knowledge: odkazy jen YouTube a Vimeo, cas ve videu, zapis do iCloudu, razeni podle sportu.
@MainActor
final class KnowledgeTests: XCTestCase {
    // MARK: Odkazy

    func testYouTubeLinks() {
        let cases: [(String, String, Int?)] = [
            ("https://www.youtube.com/watch?v=abcDEF12345", "abcDEF12345", nil),
            ("youtu.be/abcDEF12345?t=83", "abcDEF12345", 83),
            ("https://m.youtube.com/watch?v=abcDEF12345&t=1m23s", "abcDEF12345", 83),
            ("https://youtube.com/shorts/abcDEF12345", "abcDEF12345", nil),
            ("https://www.youtube.com/embed/abcDEF12345?start=90", "abcDEF12345", 90),
            ("  https://youtu.be/abc-DEF_123  ", "abc-DEF_123", nil),
        ]
        for (text, id, seconds) in cases {
            let link = VideoLink.parse(text)
            XCTAssertEqual(link?.site, .youtube, text)
            XCTAssertEqual(link?.id, id, text)
            XCTAssertEqual(link?.seconds, seconds, text)
        }
    }

    func testVimeoLinks() {
        XCTAssertEqual(VideoLink.parse("https://vimeo.com/123456789")?.id, "123456789")
        XCTAssertEqual(VideoLink.parse("vimeo.com/channels/staffpicks/123456789#t=42s")?.seconds, 42)
        let unlisted = VideoLink.parse("https://vimeo.com/123456789/abcdef1234")
        XCTAssertEqual(unlisted?.hash, "abcdef1234")
        XCTAssertEqual(VideoLink.parse("https://player.vimeo.com/video/123456789?h=ff00aa")?.hash, "ff00aa")
    }

    func testOtherLinksAreRejectedWithReason() {
        XCTAssertEqual(VideoLink.check("https://www.instagram.com/reel/Cx123/"), .failure(.otherSite("Instagram")))
        XCTAssertEqual(VideoLink.check("https://vm.tiktok.com/abc"), .failure(.otherSite("TikTok")))
        XCTAssertEqual(VideoLink.check("https://example.com/video.mp4"), .failure(.otherSite("example.com")))
        XCTAssertEqual(VideoLink.check(""), .failure(.empty))
        XCTAssertEqual(VideoLink.check("hello there"), .failure(.notALink))
        XCTAssertEqual(VideoLink.check("https://www.youtube.com/@somechannel"), .failure(.noVideo))
        XCTAssertEqual(VideoLink.check("https://vimeo.com/channels/staffpicks"), .failure(.noVideo))
    }

    func testOpensAtTheRightTime() {
        let youtube = VideoLink.parse("https://youtu.be/abcDEF12345?t=10")!
        XCTAssertEqual(youtube.url(at: 83)?.absoluteString, "https://www.youtube.com/watch?v=abcDEF12345&t=83s")
        XCTAssertEqual(youtube.url(at: 0)?.absoluteString, "https://www.youtube.com/watch?v=abcDEF12345")
        let vimeo = VideoLink.parse("https://vimeo.com/123456789/abcdef1234")!
        XCTAssertEqual(vimeo.url(at: 125)?.absoluteString, "https://vimeo.com/123456789/abcdef1234#t=125s")
    }

    // MARK: Cas

    func testTimeParsing() {
        XCTAssertEqual(VideoTime.parse("1:23"), 83)
        XCTAssertEqual(VideoTime.parse("0:05"), 5)
        XCTAssertEqual(VideoTime.parse("1:02:03"), 3723)
        XCTAssertEqual(VideoTime.parse("90"), 90)
        XCTAssertEqual(VideoTime.parse("1m30s"), 90)
        XCTAssertEqual(VideoTime.parse("1h2m3s"), 3723)
        XCTAssertEqual(VideoTime.parse("45s"), 45)
        XCTAssertNil(VideoTime.parse("1:75"))
        XCTAssertNil(VideoTime.parse("abc"))
        XCTAssertNil(VideoTime.parse("1:"))
        XCTAssertNil(VideoTime.parse("12x"))
        XCTAssertEqual(VideoTime.format(83), "1:23")
        XCTAssertEqual(VideoTime.format(5), "0:05")
        XCTAssertEqual(VideoTime.format(3723), "1:02:03")
    }

    // MARK: iCloud a razeni

    func testRecordRoundTrip() {
        let fields = KnowledgeFields(spotID: UUID().uuidString, kind: "video", sport: "scoot", title: "Part", rider: "Ondra",
                                     when: "2024", url: "https://vimeo.com/1", seconds: 42, authorID: "_a", authorName: "A",
                                     createdAt: Date(timeIntervalSince1970: 1_700_000_000))
        let record = CKRecord(recordType: SyncKind.knowledge.recordType, recordID: CKRecord.ID(recordName: SyncKind.knowledge.recordName("x")))
        fields.write(to: record)
        XCTAssertEqual(KnowledgeFields(record: record), fields)
        XCTAssertEqual(SyncKind.parse("knowledge.\(fields.spotID)")?.0, .knowledge)
    }

    func testMySportFirst() throws {
        let container = try ModelContainer(for: SpotKnowledge.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = ModelContext(container)
        let spotID = UUID()
        func make(_ kind: KnowledgeKind, _ sport: Sport, _ title: String, _ age: TimeInterval) -> SpotKnowledge {
            let item = SpotKnowledge(spotID: spotID, kind: kind, sport: sport, zone: .main)
            item.title = title
            item.createdAt = Date(timeIntervalSince1970: 1_000_000 - age)
            context.insert(item)
            return item
        }
        let items = [
            make(.video, .bmx, "bmx video", 0),
            make(.abd, .bmx, "bmx old", 50),
            make(.abd, .bmx, "bmx new", 10),
            make(.abd, .scoot, "scoot", 0),
            make(.abd, .skate, "skate", 0),
        ]
        let groups = KnowledgeOrder.groups(items, mySports: [.scoot])
        XCTAssertEqual(groups.map(\.0), [.scoot, .bmx, .skate])
        XCTAssertEqual(groups[1].1.map(\.title), ["bmx new", "bmx old", "bmx video"])
    }

    func testKnowledgeMovesAndDisappearsWithItsSpot() throws {
        let container = try ModelContainer(
            for: Spot.self, SpotList.self, ListEntry.self, SpotRating.self, SpotKnowledge.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        let context = ModelContext(container)
        let spot = Spot(name: "Rail", type: .railFlat, latitude: 50, longitude: 14)
        context.insert(spot)
        let item = SpotKnowledge(spotID: spot.id, kind: .abd, sport: .bmx, zone: .main)
        context.insert(item)
        let crew = SyncZone(name: "crew-x", owner: "")
        ListActions.move(spot, to: crew, in: context)
        XCTAssertEqual(item.zone, crew)
        ListActions.cleanUp(afterDeleting: spot.id, in: context)
        try context.save()
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SpotKnowledge>()), 0)
    }
}
