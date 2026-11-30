import Foundation
import SwiftData

/// Prace se seznamy: zalozeni, pridani a odebrani spotu, prevod na crew seznam.
/// Synchronizaci neresi: po ulozeni ji `CloudSync` najde sama.
@MainActor
enum ListActions {
    enum AddResult: Equatable {
        case added
        case alreadyThere
        /// Spot uz je v jinem crew seznamu (spot muze lezet jen v jedne crew zone).
        case inOtherCrew(String)
        /// Cizi spot z crew nejde presunout do jineho crew seznamu.
        case notMine
    }

    static func create(name: String, in context: ModelContext) -> SpotList {
        let list = SpotList(name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        context.insert(list)
        try? context.save()
        return list
    }

    /// Je spot v seznamu? Crew seznam = spot lezi v jeho zone, soukromy = ma zaznam `ListEntry`.
    static func contains(_ list: SpotList, spot: Spot, entryKeys: Set<String>) -> Bool {
        if let zone = list.crewZone { return spot.zone == zone }
        return entryKeys.contains(ListEntry.key(listID: list.id, spotID: spot.id))
    }

    /// Id spotu v seznamu.
    static func spotIDs(in list: SpotList, spots: [Spot], entries: [ListEntry]) -> Set<UUID> {
        if let zone = list.crewZone {
            return Set(spots.filter { $0.zone == zone }.map(\.id))
        }
        return Set(entries.filter { $0.listID == list.id }.map(\.spotID))
    }

    @discardableResult
    static func add(_ spot: Spot, to list: SpotList, myID: String, in context: ModelContext) -> AddResult {
        if let zone = list.crewZone {
            if spot.zone == zone { return .alreadyThere }
            if !spot.zone.name.isEmpty {
                let other = (try? context.fetch(FetchDescriptor<SpotList>()))?
                    .first { $0.crewZone == spot.zone }?.name ?? ""
                return .inOtherCrew(other)
            }
            if spot.isAddedByOther(myID: myID) { return .notMine }
            move(spot, to: zone, in: context)
            // Ze soukromych seznamu spot nezmizi, jen ted lezi v zone crew.
            try? context.save()
            return .added
        }
        let key = ListEntry.key(listID: list.id, spotID: spot.id)
        let existing = (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.key == key }))) ?? []
        guard existing.isEmpty else { return .alreadyThere }
        context.insert(ListEntry(listID: list.id, spotID: spot.id))
        try? context.save()
        return .added
    }

    /// Odebere spot ze seznamu. Z crew seznamu jde odebrat jen vlastni spot (vrati se do moji zony).
    static func remove(_ spot: Spot, from list: SpotList, myID: String, in context: ModelContext) {
        if let zone = list.crewZone {
            guard spot.zone == zone, !spot.isAddedByOther(myID: myID) else { return }
            move(spot, to: .main, in: context)
        } else {
            let key = ListEntry.key(listID: list.id, spotID: spot.id)
            for entry in (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.key == key }))) ?? [] {
                context.delete(entry)
            }
        }
        try? context.save()
    }

    /// Jde spot z crew seznamu odebrat? Jen vlastni.
    static func canRemove(_ spot: Spot, from list: SpotList, myID: String) -> Bool {
        list.isCrew ? !spot.isAddedByOther(myID: myID) : true
    }

    /// Presune spot do jine zony v iCloudu (i s hodnocenimi). Fotky se nahraji znovu do nove zony.
    static func move(_ spot: Spot, to zone: SyncZone, in context: ModelContext) {
        spot.zone = zone
        spot.recordData = nil
        let id = spot.id
        for rating in (try? context.fetch(FetchDescriptor<SpotRating>(predicate: #Predicate { $0.spotID == id }))) ?? [] {
            rating.zone = zone
            rating.recordData = nil
        }
        for item in (try? context.fetch(FetchDescriptor<SpotKnowledge>(predicate: #Predicate { $0.spotID == id }))) ?? [] {
            item.zone = zone
            item.recordData = nil
        }
    }

    /// Ze soukromeho seznamu udela crew seznam: spoty se presunou do zony crew (moje spoty z moji zony,
    /// spoty z jinych crew seznamu zustanou, kde jsou).
    static func moveToCrew(_ list: SpotList, zone: SyncZone, myID: String, in context: ModelContext) {
        let listID = list.id
        let entries = (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.listID == listID }))) ?? []
        let ids = Set(entries.map(\.spotID))
        for spot in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] where ids.contains(spot.id) {
            if spot.zone == .main && !spot.isAddedByOther(myID: myID) && !spot.isSample {
                move(spot, to: zone, in: context)
            }
        }
        for entry in entries { context.delete(entry) }
        list.zoneName = zone.name
        list.zoneOwner = zone.owner
        list.recordData = nil
    }

    /// Smaze soukromy seznam. Spoty zustanou.
    static func deletePrivate(_ list: SpotList, in context: ModelContext) {
        guard !list.isCrew else { return }
        let listID = list.id
        for entry in (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.listID == listID }))) ?? [] {
            context.delete(entry)
        }
        context.delete(list)
        try? context.save()
    }

    /// Spot se smazal: pryc i jeho clenstvi v seznamech a hodnoceni.
    static func cleanUp(afterDeleting spotID: UUID, in context: ModelContext) {
        for entry in (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.spotID == spotID }))) ?? [] {
            context.delete(entry)
        }
        for rating in (try? context.fetch(FetchDescriptor<SpotRating>(predicate: #Predicate { $0.spotID == spotID }))) ?? [] {
            context.delete(rating)
        }
        for item in (try? context.fetch(FetchDescriptor<SpotKnowledge>(predicate: #Predicate { $0.spotID == spotID }))) ?? [] {
            context.delete(item)
        }
    }

    // MARK: Hodnoceni

    /// Moje hodnoceni spotu (1 az 5), 0 = smazat.
    static func rate(_ spot: Spot, stars: Int, in context: ModelContext) {
        let sync = CloudSync.shared
        // Verejny spot: hodnoceni jde do verejne databaze, jen s iCloudem (jeden clovek = jedno hodnoceni).
        if spot.isPublic && !Community.shared.canContribute {
            Community.shared.notice = String(localized: "Sign in to iCloud to rate community spots.")
            return
        }
        let zone = spot.isPublic ? SyncZone.community : spot.zone
        let author = sync.authorID
        let key = SpotRating.key(spotID: spot.id, authorID: author)
        let existing = ((try? context.fetch(FetchDescriptor<SpotRating>(predicate: #Predicate { $0.key == key }))) ?? []).first
        if stars <= 0 {
            if let existing { context.delete(existing) }
        } else if let existing {
            existing.stars = min(stars, 5)
            existing.authorName = sync.nickname
            existing.updatedAt = Date()
            existing.zone = zone
        } else {
            context.insert(SpotRating(spotID: spot.id, authorID: author, authorName: sync.nickname, stars: min(stars, 5), zone: zone))
        }
        try? context.save()
        if spot.isPublic { Community.shared.saveRating(spot, stars: min(stars, 5)) }
    }
}
