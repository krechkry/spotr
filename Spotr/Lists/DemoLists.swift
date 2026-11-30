#if DEBUG
import Foundation
import SwiftData

/// Jen pro zkouseni v simulatoru (`-demoLists`): seznamy, crew spot od "Honzy" a hodnoceni,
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

        // Crew seznam od nekoho jineho: zona s cizim vlastnikem, spot pridany "Honzou".
        let crew = SpotList(name: "BCN trip")
        crew.zoneName = "crew-demo"
        crew.zoneOwner = "_demoOwner"
        crew.ownerNickname = "Honza"
        crew.memberCount = 3
        context.insert(crew)
        let zone = SyncZone(name: "crew-demo", owner: "_demoOwner")
        for (index, spot) in spots.dropFirst(5).prefix(3).enumerated() {
            spot.zone = zone
            spot.addedByID = index == 0 ? "_demoOwner" : "_demoPetr"
            spot.addedByName = index == 0 ? "Honza" : "Petr"
            context.insert(SpotRating(spotID: spot.id, authorID: "_demoOwner", authorName: "Honza", stars: 5, zone: zone))
            context.insert(SpotRating(spotID: spot.id, authorID: "_demoPetr", authorName: "Petr", stars: 3 + index % 2, zone: zone))
        }
        try? context.save()
    }
}
#endif
