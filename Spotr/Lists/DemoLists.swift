#if DEBUG
import Foundation
import SwiftData

/// Jen pro zkouseni v simulatoru (`-demoLists`): soukromy seznam, crew od "Honzy" se dvema seznamy a hodnoceni,
/// at jde UI seznamu a hodnoceni videt bez dvou iCloud uctu. Nic z toho se nenahrava
/// (bez iCloudu synchronizace nebezi).
enum DemoLists {
    static func make(in context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<SpotList>())) ?? 0
        guard existing == 0 else { return }
        let spots = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).sorted { $0.name < $1.name }
        guard spots.count >= 8 else { return }

        let street = SpotList(name: "Praha street")
        context.insert(street)
        for spot in spots.prefix(5) { context.insert(ListEntry(listID: street.id, spotID: spot.id)) }

        // Crew od nekoho jineho ("Honza") se dvema seznamy, spoty pridane Honzou a Petrem.
        let crewID = UUID(uuidString: "0D3B5C1E-0000-4000-8000-00000000DE70")!
        let zone = SyncZone(name: SpotList.crewZoneName(for: crewID), owner: "_demoOwner")
        let crew = SpotCrew(id: crewID, zone: zone, name: "BCN crew")
        crew.ownerNickname = "Honza"
        crew.memberCount = 3
        context.insert(crew)
        let trip = SpotList(name: "BCN trip")
        trip.zoneName = zone.name
        trip.zoneOwner = zone.owner
        trip.ownerNickname = "Honza"
        context.insert(trip)
        let plazas = SpotList(name: "Plazas")
        plazas.zoneName = zone.name
        plazas.zoneOwner = zone.owner
        context.insert(plazas)
        for (index, spot) in spots.dropFirst(5).prefix(3).enumerated() {
            spot.zone = zone
            spot.addedByID = index == 0 ? "_demoOwner" : "_demoPetr"
            spot.addedByName = index == 0 ? "Honza" : "Petr"
            context.insert(ListEntry(listID: trip.id, spotID: spot.id, zone: zone))
            if index == 2 { context.insert(ListEntry(listID: plazas.id, spotID: spot.id, zone: zone)) }
            context.insert(SpotRating(spotID: spot.id, authorID: "_demoOwner", authorName: "Honza", stars: 5, zone: zone))
            context.insert(SpotRating(spotID: spot.id, authorID: "_demoPetr", authorName: "Petr", stars: 3 + index % 2, zone: zone))
        }
        // Moje crew uz sdilena (jako po "Vytvorit pozvanku"), at jde zkouset "Pozvat do crew" (`-menuPage mycrew`).
        let mine = SpotCrew(name: "Test crew")
        mine.shareURL = "https://www.icloud.com/share/0demo_spotr_crew"
        mine.memberCount = 1
        context.insert(mine)
        let mineList = SpotList(name: "Test seznam 1")
        mineList.zoneName = mine.zoneName
        context.insert(mineList)
        for spot in spots.dropFirst(8).prefix(2) {
            spot.zone = mine.zone
            context.insert(ListEntry(listID: mineList.id, spotID: spot.id, zone: mine.zone))
        }
        try? context.save()
    }

    /// Ukazkove street knowledge (vymyslene triky, jezdci a videa, jen na zkouseni UI).
    @MainActor static func knowledge(for spot: Spot, in context: ModelContext) {
        let id = spot.id
        let existing = (try? context.fetchCount(FetchDescriptor<SpotKnowledge>(predicate: #Predicate { $0.spotID == id }))) ?? 0
        guard existing == 0 else { return }
        let myID = CloudSync.shared.authorID
        let myName = CloudSync.shared.nickname
        func add(_ kind: KnowledgeKind, _ sport: Sport, _ title: String, rider: String, when: String, url: String = "", seconds: Int = 0, by author: (String, String)? = nil) {
            let item = SpotKnowledge(spotID: id, kind: kind, sport: sport, zone: spot.zone)
            item.title = title
            item.rider = rider
            item.when = when
            item.url = url
            item.seconds = seconds
            item.authorID = author?.0 ?? myID
            item.authorName = author?.1 ?? myName
            context.insert(item)
        }
        add(.abd, .bmx, "Double peg to 180 out", rider: "Honza K.", when: "2019", by: ("_demoOwner", "Honza"))
        add(.abd, .bmx, "Feeble to tailwhip out", rider: "Petr", when: "5/2023")
        add(.video, .bmx, "Demo street part", rider: "Honza K.", when: "2021", url: "https://www.youtube.com/watch?v=Demo1234abc", seconds: 83)
        add(.abd, .scoot, "Bri flip down the gap", rider: "Ondra", when: "2024")
        add(.video, .skate, "Demo skate edit", rider: "", when: "2018", url: "https://vimeo.com/123456789", seconds: 42, by: ("_demoPetr", "Petr"))
        try? context.save()
    }
}
#endif
