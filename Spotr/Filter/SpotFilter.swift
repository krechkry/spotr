import Foundation

/// Co je na mape videt (krok 1.5). Prazdny vyber typu nebo zdroju = vsechno.
/// Appka si filtr pamatuje i po zavreni (`load` / `save`).
///
/// Spot projde filtrem, kdyz aspon jeden jeho typ (hlavni nebo dalsi) je ve vyberu,
/// takze "Schody" ukazou i rail, ktery ma schody jako dalsi typ.
struct SpotFilter: Equatable, Codable {
    /// Vybrane typy. Prazdne = vsechny typy.
    var types: Set<SpotType> = []
    /// Jen moje: spoty, ktere jsem pridal ja (v appce i importem), tedy bez ukazkovych.
    /// Ve fazi 3 navic bez spotu od komunity.
    var onlyMine = false
    /// Vybrane zdroje (`SpotSource.key`). Prazdne = vsechny zdroje.
    var sources: Set<String> = []
    /// Jen spoty z jednoho seznamu (faze 2). Nil = vsechny spoty.
    var listID: UUID?
    /// Jen spoty jedne crew (vsechny jeji spoty, i mimo seznamy). Nil = vsechny spoty.
    var crewID: UUID?
    /// Jen nove verejne spoty (zverejnene za posledni 2 tydny, faze 3).
    var onlyNew = false
    /// Jen Top spoty (nejlepe hodnocene, faze 3).
    var onlyTop = false

    var isActive: Bool { !types.isEmpty || onlyMine || !sources.isEmpty || listID != nil || crewID != nil || onlyNew || onlyTop }

    /// Kolik voleb je zapnutych (cislo na tlacitku filtru). Kazdy typ se pocita zvlast, vsechny typy jsou si rovny.
    var activeCount: Int {
        types.count + (onlyMine ? 1 : 0) + sources.count + (listID != nil ? 1 : 0) + (crewID != nil ? 1 : 0) + (onlyNew ? 1 : 0) + (onlyTop ? 1 : 0)
    }

    init() {}

    /// - Parameters:
    ///   - listMembers: spoty vybraneho seznamu (`listID`) nebo crew (`crewID`). Nil = seznam se nehlida.
    ///   - topIDs: Top spoty (podle hodnoceni), kvuli `onlyTop`.
    func matches(_ spot: Spot, listMembers: Set<UUID>? = nil, topIDs: Set<UUID> = [], myID: String = "") -> Bool {
        if listID != nil || crewID != nil, let listMembers, !listMembers.contains(spot.id) { return false }
        let isMine = !spot.isSample && !spot.isCommunity && !spot.isAddedByOther(myID: myID)
        return matches(
            types: spot.allTypes, isSample: spot.isSample, source: SpotSource.key(for: spot),
            isMine: isMine, isNew: spot.isPublic && Highlight.isNew(publishedAt: spot.publishedAt), isTop: topIDs.contains(spot.id)
        )
    }

    /// Stejne jako `matches(_:)`, jen bez databaze (kvuli testum).
    func matches(types spotTypes: [SpotType], isSample: Bool, source: String, isMine: Bool? = nil, isNew: Bool = false, isTop: Bool = false) -> Bool {
        if onlyMine && !(isMine ?? !isSample) { return false }
        if onlyNew && !isNew { return false }
        if onlyTop && !isTop { return false }
        if !sources.isEmpty && !sources.contains(source) { return false }
        if !types.isEmpty && !spotTypes.contains(where: types.contains) { return false }
        return true
    }

    // Ulozeny filtr ze starsi verze nema nove volby: chybejici hodnoty = vypnuto.
    private enum CodingKeys: String, CodingKey { case types, onlyMine, sources, listID, crewID, onlyNew, onlyTop }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        types = try c.decodeIfPresent(Set<SpotType>.self, forKey: .types) ?? []
        onlyMine = try c.decodeIfPresent(Bool.self, forKey: .onlyMine) ?? false
        sources = try c.decodeIfPresent(Set<String>.self, forKey: .sources) ?? []
        listID = try c.decodeIfPresent(UUID.self, forKey: .listID)
        crewID = try c.decodeIfPresent(UUID.self, forKey: .crewID)
        onlyNew = try c.decodeIfPresent(Bool.self, forKey: .onlyNew) ?? false
        onlyTop = try c.decodeIfPresent(Bool.self, forKey: .onlyTop) ?? false
    }

    // MARK: Pamatovani

    private static let storageKey = "mapFilter"

    /// Posledni filtr. Kdyz ulozeny nejde precist (treba zmizel typ), vrati prazdny filtr.
    static func load(from defaults: UserDefaults = .standard) -> SpotFilter {
        guard let data = defaults.data(forKey: storageKey),
              let filter = try? JSONDecoder().decode(SpotFilter.self, from: data)
        else { return SpotFilter() }
        return filter
    }

    func save(to defaults: UserDefaults = .standard) {
        if isActive, let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.storageKey)
        } else {
            defaults.removeObject(forKey: Self.storageKey)
        }
    }

    // MARK: Volby

    /// Tuknuti na typ v celem filtru: prida ho, nebo odebere.
    mutating func toggle(_ type: SpotType) {
        if types.contains(type) { types.remove(type) } else { types.insert(type) }
    }

    mutating func toggleSource(_ key: String) {
        if sources.contains(key) { sources.remove(key) } else { sources.insert(key) }
    }
}

/// Odkud spot je: pridany v appce, z importu (podle jmena mapy nebo souboru), nebo ukazkovy.
struct SpotSource: Identifiable, Equatable {
    static let appKey = ""
    static let sampleKey = "\u{1}sample"
    /// Verejne spoty od ostatnich (faze 3).
    static let communityKey = "\u{1}community"

    let key: String
    let count: Int

    var id: String { key }

    var name: String {
        switch key {
        case Self.appKey: String(localized: "Added in the app")
        case Self.sampleKey: String(localized: "Sample spots")
        case Self.communityKey: String(localized: "Community")
        default: key
        }
    }

    static func key(for spot: Spot) -> String {
        if spot.isCommunity { return communityKey }
        return spot.isSample ? sampleKey : spot.importSource
    }

    /// Vsechny zdroje mezi spoty: napred pridane v appce, pak importy podle abecedy, ukazkove nakonec.
    static func all(in spots: [Spot]) -> [SpotSource] {
        var counts: [String: Int] = [:]
        for spot in spots { counts[key(for: spot), default: 0] += 1 }
        func rank(_ key: String) -> Int {
            switch key {
            case appKey: 0
            case communityKey: 1
            case sampleKey: 3
            default: 2
            }
        }
        return counts
            .map { SpotSource(key: $0.key, count: $0.value) }
            .sorted { a, b in
                rank(a.key) != rank(b.key)
                    ? rank(a.key) < rank(b.key)
                    : a.key.localizedStandardCompare(b.key) == .orderedAscending
            }
    }
}
