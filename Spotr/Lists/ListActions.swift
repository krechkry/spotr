import Foundation
import SwiftData

/// Prace se seznamy: zalozeni, pridani a odebrani spotu, prevod na crew seznam.
/// Synchronizaci neresi: po ulozeni ji `CloudSync` najde sama.
@MainActor
enum ListActions {
    enum AddResult: Equatable {
        case added
        case alreadyThere
        /// Spot uz je v jine crew (spot muze lezet jen v jedne crew zone). Jmeno crew.
        case inOtherCrew(String)
        /// Cizi spot z crew nejde presunout do jine crew.
        case notMine
    }

    /// Jmeno seznamu nebo crew: bez mezer okolo, na jeden radek, nejvic `TextKind.listName` znaku.
    static func cleanName(_ name: String) -> String {
        TextLimits.clean(name.trimmingCharacters(in: .whitespacesAndNewlines), .listName)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func create(name: String, in context: ModelContext) -> SpotList {
        let list = SpotList(name: cleanName(name))
        context.insert(list)
        try? context.save()
        return list
    }

    /// Je spot v seznamu? Clenstvi drzi `ListEntry` (u crew seznamu v zone crew).
    static func contains(_ list: SpotList, spot: Spot, entryKeys: Set<String>) -> Bool {
        entryKeys.contains(ListEntry.key(listID: list.id, spotID: spot.id))
    }

    /// Id spotu v seznamu. U crew seznamu jen spoty, ktere opravdu lezi v zone crew.
    static func spotIDs(in list: SpotList, spots: [Spot], entries: [ListEntry]) -> Set<UUID> {
        let ids = Set(entries.filter { $0.listID == list.id }.map(\.spotID))
        guard let zone = list.crewZone else { return ids }
        return Set(spots.filter { ids.contains($0.id) && $0.zone == zone }.map(\.id))
    }

    /// Id spotu v crew (vsechny spoty v zone crew, i ty, ktere nejsou v zadnem jejim seznamu).
    static func spotIDs(in crew: SpotCrew, spots: [Spot]) -> Set<UUID> {
        let zone = crew.zone
        return Set(spots.filter { $0.zone == zone }.map(\.id))
    }

    /// Jmeno crew pro zonu (do hlasky "spot uz je v crew X").
    static func crewName(of zone: SyncZone, in context: ModelContext) -> String {
        ((try? context.fetch(FetchDescriptor<SpotCrew>())) ?? []).first { $0.zone == zone }?.name ?? ""
    }

    @discardableResult
    static func add(_ spot: Spot, to list: SpotList, myID: String, in context: ModelContext) -> AddResult {
        let key = ListEntry.key(listID: list.id, spotID: spot.id)
        let existing = (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.key == key }))) ?? []
        if let zone = list.crewZone {
            if spot.zone != zone {
                if !spot.zone.name.isEmpty { return .inOtherCrew(crewName(of: spot.zone, in: context)) }
                if spot.isAddedByOther(myID: myID) { return .notMine }
                // Spot se presune do zony crew, ze soukromych seznamu nezmizi.
                move(spot, to: zone, in: context)
            } else if !existing.isEmpty {
                return .alreadyThere
            }
            for entry in existing { context.delete(entry) }
            context.insert(ListEntry(listID: list.id, spotID: spot.id, zone: zone))
            try? context.save()
            return .added
        }
        guard existing.isEmpty else { return .alreadyThere }
        context.insert(ListEntry(listID: list.id, spotID: spot.id))
        try? context.save()
        return .added
    }

    /// Odebere spot ze seznamu. Z crew seznamu muze odebirat kdokoli z crew. Muj spot, ktery uz neni
    /// v zadnem jinem seznamu crew, se vrati do moji soukrome zony (crew ho prestane videt).
    static func remove(_ spot: Spot, from list: SpotList, myID: String, in context: ModelContext) {
        let key = ListEntry.key(listID: list.id, spotID: spot.id)
        for entry in (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.key == key }))) ?? [] {
            context.delete(entry)
        }
        if let zone = list.crewZone, spot.zone == zone, !spot.isAddedByOther(myID: myID) {
            let spotID = spot.id
            let listID = list.id
            let crewLists = Set(((try? context.fetch(FetchDescriptor<SpotList>())) ?? []).filter { $0.zone == zone }.map(\.id))
            let elsewhere = ((try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.spotID == spotID }))) ?? [])
                .contains { $0.listID != listID && crewLists.contains($0.listID) }
            if !elsewhere { move(spot, to: .main, in: context) }
        }
        try? context.save()
    }

    /// Jde spot ze seznamu odebrat? Ano, crew seznamy upravuji vsichni clenove.
    static func canRemove(_ spot: Spot, from list: SpotList, myID: String) -> Bool { true }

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

    // MARK: Crew

    /// Nova crew (zatim bez pozvanky, tu udela `CloudSync.share`).
    static func createCrew(name: String, nickname: String, in context: ModelContext) -> SpotCrew {
        let crew = SpotCrew(name: cleanName(name))
        crew.ownerNickname = nickname
        context.insert(crew)
        try? context.save()
        return crew
    }

    /// Novy spot pridany, kdyz je na mape vybrana crew: patri do crew (bez seznamu).
    static func addToCrew(_ spot: Spot, crew: SpotCrew, myID: String, in context: ModelContext) {
        guard spot.zone == .main, !spot.isAddedByOther(myID: myID), !spot.isSample, !spot.isCommunity else { return }
        move(spot, to: crew.zone, in: context)
        try? context.save()
    }

    /// Novy seznam v crew: uvidi ho hned vsichni clenove.
    static func createList(name: String, in crew: SpotCrew, nickname: String, in context: ModelContext) -> SpotList {
        let list = SpotList(name: cleanName(name))
        list.zoneName = crew.zoneName
        list.zoneOwner = crew.zoneOwner
        list.ownerNickname = nickname
        context.insert(list)
        try? context.save()
        return list
    }

    /// Soukromy seznam do crew: moje spoty z nej se presunou do zony crew, clenstvi taky.
    /// Spoty z jine crew (nebo cizi) v seznamu nezustanou, crew by je stejne nevidela.
    static func moveToCrew(_ list: SpotList, crew: SpotCrew, myID: String, in context: ModelContext) {
        moveToCrew(list, zone: crew.zone, myID: myID, in: context)
        try? context.save()
    }

    static func moveToCrew(_ list: SpotList, zone: SyncZone, myID: String, in context: ModelContext) {
        let listID = list.id
        let entries = (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.listID == listID }))) ?? []
        let spots = Dictionary(((try? context.fetch(FetchDescriptor<Spot>())) ?? []).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for entry in entries {
            guard let spot = spots[entry.spotID] else { context.delete(entry); continue }
            if spot.zone == .main && !spot.isAddedByOther(myID: myID) && !spot.isSample {
                move(spot, to: zone, in: context)
            }
            if spot.zone == zone {
                entry.zone = zone
            } else {
                context.delete(entry)
            }
        }
        list.zoneName = zone.name
        list.zoneOwner = zone.owner
        list.recordData = nil
    }

    /// Smaze seznam. Spoty zustanou (u crew seznamu dal v crew). Crew seznam zmizi cele crew.
    static func deleteList(_ list: SpotList, in context: ModelContext) {
        let listID = list.id
        for entry in (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.listID == listID }))) ?? [] {
            context.delete(entry)
        }
        context.delete(list)
        try? context.save()
    }

    /// Smaze soukromy seznam. Spoty zustanou.
    static func deletePrivate(_ list: SpotList, in context: ModelContext) {
        guard !list.isCrew else { return }
        deleteList(list, in: context)
    }

    /// Prevod crew seznamu z doby pred crew skupinami (build 5 a 6): kazda zona se seznamy bez `SpotCrew`
    /// dostane crew se stejnym jmenem. Stary crew seznam (zona "crew-<id seznamu>") obsahoval vsechny
    /// spoty sve zony, ted dostane jejich clenstvi. Vraci, jestli se neco zmenilo.
    @discardableResult
    static func migrateLegacyCrews(in context: ModelContext) -> Bool {
        let lists = ((try? context.fetch(FetchDescriptor<SpotList>())) ?? []).filter(\.isCrew)
        guard !lists.isEmpty else { return false }
        var crews = Set(((try? context.fetch(FetchDescriptor<SpotCrew>())) ?? []).map(\.zone))
        var changed = false
        var spots: [Spot]?
        var entryKeys: Set<String>?
        for list in lists where !crews.contains(list.zone) {
            let zone = list.zone
            let crew = SpotCrew(id: SpotList.crewID(fromZoneName: zone.name) ?? list.id, zone: zone, name: list.name)
            crew.createdAt = list.createdAt
            crew.shareURL = list.shareURL
            crew.memberCount = list.memberCount
            crew.ownerNickname = list.ownerNickname
            context.insert(crew)
            crews.insert(zone)
            changed = true
            guard zone.name == SpotList.crewZoneName(for: list.id) else { continue }
            if spots == nil { spots = (try? context.fetch(FetchDescriptor<Spot>())) ?? [] }
            if entryKeys == nil { entryKeys = Set(((try? context.fetch(FetchDescriptor<ListEntry>())) ?? []).map(\.key)) }
            for spot in spots ?? [] where spot.zone == zone {
                let key = ListEntry.key(listID: list.id, spotID: spot.id)
                guard !(entryKeys?.contains(key) ?? false) else { continue }
                context.insert(ListEntry(listID: list.id, spotID: spot.id, zone: zone))
                entryKeys?.insert(key)
            }
        }
        if changed { try? context.save() }
        return changed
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
