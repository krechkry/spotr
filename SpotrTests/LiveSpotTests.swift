import XCTest
import SwiftData
@testable import Spotr

/// Pad buildu 28 pri otevreni zebricku (2026-12-06): `Community.syncPublished` drzel spoty z jednoho
/// nacteni pres dlouhe cekani (nahravani fotek) a pak cetl spot, ktery se mezitim smazal.
/// SwiftData pak spadne ("backing data was detached from a context"). Ted se po kazdem cekani
/// spot nacte znovu podle id (`ModelContext.liveSpot`) a smazany se preskoci.
@MainActor
final class LiveSpotTests: XCTestCase {
    private func makeContext() throws -> (ModelContainer, ModelContext) {
        let container = try ModelContainer(for: Spot.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        return (container, container.mainContext)
    }

    private func published(_ name: String, in context: ModelContext) -> Spot {
        let spot = Spot(name: name, type: .railFlat, latitude: 50.08, longitude: 14.42)
        spot.photoIDs = ["\(name)-photo"]
        spot.publishedAt = Date()
        context.insert(spot)
        return spot
    }

    /// Stejny prubeh jako pri padu: kolo prochazi zverejnene spoty, mezi nimi ceka a behem cekani
    /// se jeden spot smaze a ulozi. Kolo ho preskoci a nespadne.
    func testSpotDeletedDuringRoundIsSkipped() async throws {
        let (container, context) = try makeContext()
        _ = container
        let a = published("A", in: context)
        let b = published("B", in: context)
        let c = published("C", in: context)
        try context.save()
        XCTAssertEqual(Set(Community.publishedSpotIDs(in: context, me: "me")), [a.id, b.id, c.id])
        // Poradi pevne: B prijde na radu az po cekani u A.
        let ids = [a.id, b.id, c.id]
        let deletedID = b.id

        var visited: [String] = []
        for id in ids {
            guard let spot = context.liveSpot(id) else { continue }
            visited.append(spot.name)
            // Cekani jako nahravani fotky, behem nej jezdec smaze spot B (karta nebo Moje importy).
            await Task.yield()
            if id == a.id {
                context.delete(b)
                try context.save()
            }
            // Po cekani znovu: spot, na kterem kolo pracuje, porad existuje a jde cist.
            guard let again = context.liveSpot(id) else { continue }
            XCTAssertFalse(again.publishedPhotoIDs.contains("x"))
        }

        XCTAssertNil(context.liveSpot(deletedID))
        XCTAssertEqual(visited, ["A", "C"])
        XCTAssertEqual(Set(Community.publishedSpotIDs(in: context, me: "me")).count, 2)
    }

    /// Smazany, ale jeste neulozeny spot uz taky neni.
    func testPendingDeleteIsGone() throws {
        let (container, context) = try makeContext()
        _ = container
        let spot = published("A", in: context)
        try context.save()
        let id = spot.id
        XCTAssertNotNil(context.liveSpot(id))
        context.delete(spot)
        XCTAssertNil(context.liveSpot(id))
        try context.save()
        XCTAssertNil(context.liveSpot(id))
        XCTAssertNil(context.liveSpot(UUID()))
    }

    /// Do kola jdou jen moje zverejnene spoty (ne soukrome ani cizi z komunity).
    func testPublishedSpotIDsOnlyMine() throws {
        let (container, context) = try makeContext()
        _ = container
        let mine = published("Moje", in: context)
        let privateSpot = Spot(name: "Soukromy", type: .stairs, latitude: 50.1, longitude: 14.4)
        context.insert(privateSpot)
        let foreign = published("Cizi", in: context)
        foreign.isCommunity = true
        try context.save()
        XCTAssertEqual(Community.publishedSpotIDs(in: context, me: "me"), [mine.id])
    }

    /// Audit 2026-12-23: verejny spot kamarada v crew ma u mne taky datum zverejneni (z iCloudu crew).
    /// Kolo zverejnovani ho bralo jako muj a zkousel ho nahrat pod mym jmenem. Ted jen moje spoty.
    func testFriendsCrewSpotIsNotMyPublishedSpot() throws {
        let (container, context) = try makeContext()
        _ = container
        let mine = published("Moje", in: context)
        mine.addedByID = "me"
        let old = published("Bez autora", in: context)
        let friends = published("Kamarad", in: context)
        friends.addedByID = "friend"
        friends.zoneName = "crew-zone"
        try context.save()
        XCTAssertEqual(Set(Community.publishedSpotIDs(in: context, me: "me")), [mine.id, old.id])
        XCTAssertEqual(Community.publishedSpots(in: context, me: "me").count, 2)
    }

    /// Spot zmizel uprostred nahravani: uz nahrane fotky se zapisou, at je konec kola smaze z verejne databaze.
    func testForgetKeepsUploadedPhotosForCleanup() {
        var round = PublishRound(pushed: ["old": ["p1"]])
        round.forget("old", uploaded: ["p1", "p2"])
        XCTAssertEqual(round.pushed["old"], ["p1", "p2"])
        round.forget("new", uploaded: [])
        XCTAssertEqual(round.pushed["new"], [])
        round.forget("new", uploaded: ["p3"])
        XCTAssertEqual(round.pushed["new"], ["p3"])
    }
}
