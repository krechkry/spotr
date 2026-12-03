import Foundation

/// Jeden import ve strance Moje importy (od 2026-12-02): jmeno zdroje, pocet spotu a kdy byl.
struct ImportSummary: Identifiable, Equatable {
    /// `Spot.importSource`, zaroven klic zdroje ve filtru.
    let name: String
    let count: Int
    /// Posledni import (nebo slouceni) do tohoto zdroje. Nil u starych spotu bez data.
    let importedAt: Date?

    var id: String { name }
}

/// Co se stane se spoty importu pri smazani celeho importu (pravidlo od 2026-12-03).
struct ImportDeletionPlan {
    /// Smazou se uplne: z telefonu, z iCloudu, ze seznamu i z crew.
    var delete: [Spot] = []
    /// Zverejnene v komunite: zustanou, jen uz nepatri k importu (smazani by je nestahlo z verejne databaze).
    var detach: [Spot] = []
    /// Kolik smazanych spotu je v crew (zmizi i ostatnim clenum).
    var inCrew = 0
    /// Kolik smazanych spotu je v nekterem seznamu.
    var inList = 0
}

/// Cista logika spravce importu (Moje importy v menu). Bez databaze, kvuli testum.
enum ImportLibrary {
    /// Spot je moje importovany: ne cizi komunitni, ne ukazkovy a ne od nekoho jineho z crew
    /// (jeho import neni muj a smazat ho nemam).
    static func isImported(_ spot: Spot, myID: String) -> Bool {
        !spot.importSource.isEmpty && !spot.isCommunity && !spot.isSample && !spot.isAddedByOther(myID: myID)
    }

    /// Vsechny importy, nejnovejsi nahore (bez data na konci podle abecedy).
    static func summaries(of spots: [Spot], myID: String) -> [ImportSummary] {
        var counts: [String: Int] = [:]
        var dates: [String: Date] = [:]
        for spot in spots where isImported(spot, myID: myID) {
            counts[spot.importSource, default: 0] += 1
            if let date = spot.importedAt, date > (dates[spot.importSource] ?? .distantPast) {
                dates[spot.importSource] = date
            }
        }
        return counts
            .map { ImportSummary(name: $0.key, count: $0.value, importedAt: dates[$0.key]) }
            .sorted { a, b in
                switch (a.importedAt, b.importedAt) {
                case let (x?, y?) where x != y: return x > y
                case (_?, nil): return true
                case (nil, _?): return false
                default: return a.name.localizedStandardCompare(b.name) == .orderedAscending
                }
            }
    }

    /// Spoty jednoho importu.
    static func spots(of name: String, in spots: [Spot], myID: String) -> [Spot] {
        spots.filter { isImported($0, myID: myID) && $0.importSource == name }
    }

    /// Spot pri smazani celeho importu zustane: jen kdyz je zverejneny v komunite. Pravidlo od
    /// 2026-12-03 (Krystof: "Nechavej jen ty verejne."), nahrazuje bezpecne pravidlo z 2026-12-02,
    /// ktere nechavalo i spoty v crew a v seznamech (import pak nesel smazat ani nahrat znovu nacisto).
    static func stays(isPublished: Bool) -> Bool { isPublished }

    /// Ktere spoty importu se smazou a ktere zustanou (bez prislusnosti k importu).
    static func deletionPlan(_ spots: [Spot], listedIDs: Set<UUID>) -> ImportDeletionPlan {
        var plan = ImportDeletionPlan()
        for spot in spots {
            if stays(isPublished: spot.isPublished) {
                plan.detach.append(spot)
            } else {
                plan.delete.append(spot)
                if !spot.zoneName.isEmpty { plan.inCrew += 1 }
                if listedIDs.contains(spot.id) { plan.inList += 1 }
            }
        }
        return plan
    }

    /// Seznamy, ve kterych byly jen mazane spoty: po smazani by zustaly prazdne (typicky seznam,
    /// ktery vznikl pri importu). `entries` jsou dvojice seznam a spot.
    static func emptiedLists(entries: [(listID: UUID, spotID: UUID)], deleting: Set<UUID>) -> Set<UUID> {
        var all: Set<UUID> = []
        var kept: Set<UUID> = []
        for entry in entries {
            all.insert(entry.listID)
            if !deleting.contains(entry.spotID) { kept.insert(entry.listID) }
        }
        return all.subtracting(kept)
    }

    /// Nove jmeno importu: na jeden radek, oriznute, bez mezer okolo. Prazdne = neplatne.
    static func cleanName(_ name: String) -> String {
        TextLimits.clean(name, .importName).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension SpotFilter {
    /// Zdroj je schovany: ve filtru jsou vybrane jine zdroje a tenhle ne.
    func isSourceHidden(_ key: String) -> Bool {
        !sources.isEmpty && !sources.contains(key)
    }

    /// Schova jeden zdroj z mapy (Moje importy > Schovat z mapy): vybere vsechny ostatni zdroje.
    /// Kdyz zadny jiny zdroj neni, nejde to (mapa by byla prazdna) a vrati false.
    @discardableResult
    mutating func hideSource(_ key: String, allKeys: [String]) -> Bool {
        let others = Set(allKeys).subtracting([key])
        guard !others.isEmpty else { return false }
        var next = sources.isEmpty ? others : sources.subtracting([key])
        if next.isEmpty { next = others }
        sources = next
        return true
    }

    /// Ukaze zdroj zase na mape. Kdyz jsou pak vybrane vsechny zdroje, filtr zdroju se zrusi.
    mutating func showSource(_ key: String, allKeys: [String]) {
        guard isSourceHidden(key) else { return }
        sources.insert(key)
        if sources.isSuperset(of: allKeys) { sources = [] }
    }

    /// Import se prejmenoval: filtr zdroju si pamatuje nove jmeno.
    mutating func renameSource(_ old: String, to new: String) {
        guard sources.contains(old) else { return }
        sources.remove(old)
        sources.insert(new)
    }

    /// Zdroj zmizel (import smazany): pryc i z filtru. Kdyz byl jediny vybrany,
    /// filtr zdroju se zrusi a je videt vse.
    mutating func forgetSource(_ key: String) {
        sources.remove(key)
    }
}
