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

/// Proc spot z importu zustal pri hromadnem smazani.
enum ImportKeepReason: Equatable {
    /// Je verejny v komunite (smazani by ho nestahlo z verejne databaze).
    case published
    /// Je v crew (vidi ho ostatni).
    case crew
    /// Je v nekterem mem seznamu.
    case list
}

/// Cista logika spravce importu (Moje importy v menu). Bez databaze, kvuli testum.
enum ImportLibrary {
    /// Spot je moje importovany (ne cizi komunitni a ne ukazkovy).
    static func isImported(_ spot: Spot) -> Bool {
        !spot.importSource.isEmpty && !spot.isCommunity && !spot.isSample
    }

    /// Vsechny importy, nejnovejsi nahore (bez data na konci podle abecedy).
    static func summaries(of spots: [Spot]) -> [ImportSummary] {
        var counts: [String: Int] = [:]
        var dates: [String: Date] = [:]
        for spot in spots where isImported(spot) {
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
    static func spots(of name: String, in spots: [Spot]) -> [Spot] {
        spots.filter { isImported($0) && $0.importSource == name }
    }

    /// Proc spot pri smazani celeho importu zustane. Nil = jde smazat.
    /// Bezpecne pravidlo (2026-12-02): zverejnene, v crew a v seznamech se nemazou, smazat jdou
    /// jednotlive na karte spotu.
    static func keepReason(isPublished: Bool, isInCrew: Bool, isInList: Bool) -> ImportKeepReason? {
        if isPublished { return .published }
        if isInCrew { return .crew }
        if isInList { return .list }
        return nil
    }

    static func keepReason(_ spot: Spot, listedIDs: Set<UUID>) -> ImportKeepReason? {
        keepReason(isPublished: spot.publishedAt != nil, isInCrew: !spot.zoneName.isEmpty, isInList: listedIDs.contains(spot.id))
    }

    /// Ktere spoty importu se smazou a ktere zustanou.
    static func deletionPlan(_ spots: [Spot], listedIDs: Set<UUID>) -> (delete: [Spot], keep: [Spot]) {
        var delete: [Spot] = []
        var keep: [Spot] = []
        for spot in spots {
            if keepReason(spot, listedIDs: listedIDs) == nil { delete.append(spot) } else { keep.append(spot) }
        }
        return (delete, keep)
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

    /// Zdroj zmizel (vsechny jeho spoty smazane): pryc i z filtru. Kdyz byl jediny vybrany,
    /// filtr zdroju se zrusi a je videt vse.
    mutating func forgetSource(_ key: String) {
        sources.remove(key)
    }
}
