import Foundation

/// Co je na mape videt (krok 1.5). Prazdny vyber typu nebo zdroju = vsechno.
/// Appka si filtr pamatuje i po zavreni (`load` / `save`).
///
/// Spot projde filtrem, kdyz aspon jeden jeho typ (hlavni nebo dalsi) je ve vyberu,
/// takze "Schody" ukazou i rail, ktery ma schody jako dalsi typ.
struct SpotFilter: Equatable, Codable {
    /// Vybrane typy. Prazdne = vsechny typy.
    var types: Set<SpotType> = []
    /// Vybrane zdroje (`SpotSource.key`). Prazdne = vsechny zdroje.
    var sources: Set<String> = []
    /// Jen spoty z jednoho seznamu (faze 2). Nil = vsechny spoty.
    var listID: UUID?
    /// Jen spoty jedne crew (vsechny jeji spoty, i mimo seznamy). Nil = vsechny spoty.
    var crewID: UUID?
    /// Verejne spoty: moje zverejnene i cizi komunitni (od 2026-12-02, nahradilo Jen moje, Nove a Top).
    var showPublic = true
    /// Soukrome spoty: moje nezverejnene (i ukazkove a crew spoty, ktere nejsou verejne).
    var showPrivate = true

    var isActive: Bool { !types.isEmpty || !sources.isEmpty || listID != nil || crewID != nil || !showPublic || !showPrivate }

    /// Kolik voleb je zapnutych (cislo na tlacitku filtru). Kazdy typ se pocita zvlast, cela vybrana hlavni
    /// kategorie (treba vsechny Street spoty) jako jedna volba. Vypnute Verejne nebo Soukrome se pocita jako jedna volba.
    var activeCount: Int {
        typeChoiceCount + sources.count + (listID != nil ? 1 : 0) + (crewID != nil ? 1 : 0) + (showPublic && showPrivate ? 0 : 1)
    }

    init() {}

    /// - Parameters:
    ///   - listMembers: spoty vybraneho seznamu (`listID`) nebo crew (`crewID`). Nil = seznam se nehlida.
    func matches(_ spot: Spot, listMembers: Set<UUID>? = nil) -> Bool {
        if listID != nil || crewID != nil, let listMembers, !listMembers.contains(spot.id) { return false }
        return matches(types: spot.allTypes, isSample: spot.isSample, source: SpotSource.key(for: spot), isPublic: spot.isPublic)
    }

    /// Stejne jako `matches(_:)`, jen bez databaze (kvuli testum).
    func matches(types spotTypes: [SpotType], isSample: Bool, source: String, isPublic: Bool = false) -> Bool {
        if isPublic ? !showPublic : !showPrivate { return false }
        if !sources.isEmpty && !sources.contains(source) { return false }
        if !types.isEmpty && !spotTypes.contains(where: types.contains) { return false }
        return true
    }

    // Ulozeny filtr ze starsi verze nema nove volby: chybejici hodnoty = vychozi. Stara pole
    // onlyMine, onlyNew a onlyTop (do 2026-12-02) se ignoruji.
    private enum CodingKeys: String, CodingKey { case types, sources, listID, crewID, showPublic, showPrivate }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        types = Self.types(fromStored: try c.decodeIfPresent([String].self, forKey: .types) ?? [])
        sources = try c.decodeIfPresent(Set<String>.self, forKey: .sources) ?? []
        listID = try c.decodeIfPresent(UUID.self, forKey: .listID)
        crewID = try c.decodeIfPresent(UUID.self, forKey: .crewID)
        showPublic = try c.decodeIfPresent(Bool.self, forKey: .showPublic) ?? true
        showPrivate = try c.decodeIfPresent(Bool.self, forKey: .showPrivate) ?? true
        // Obe vypnute by schovaly vsechno: radsi obe zapnout.
        if !showPublic && !showPrivate { showPublic = true; showPrivate = true }
    }

    /// Typy z ulozeneho filtru. Bikepark je od verze 1.1 soucast Skate/bikeparku. Kdo mel vybrane cele Pumptracky
    /// (i s bikeparkem), tomu zustanou jen Pumptracky, at mu nepribudou vsechny skateparky. Neznamy typ se vynecha.
    static func types(fromStored stored: [String]) -> Set<SpotType> {
        var ids = Set(stored)
        if ids.isSuperset(of: SpotGroup.pumptrack.types.map(\.rawValue)) { ids.remove(SpotType.legacyBikepark) }
        return Set(ids.compactMap(SpotType.init(rawValue:)))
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

    // MARK: Hlavni kategorie (od 2026-12-05)

    /// Tuknuti na hlavni kategorii (Skate/bikeparky, Pumptracky, Street spoty): kdyz je cela vybrana, zrusi ji,
    /// jinak vybere vsechny jeji typy.
    mutating func toggle(_ group: SpotGroup) {
        let all = Set(group.types)
        if all.isSubset(of: types) { types.subtract(all) } else { types.formUnion(all) }
    }

    /// Fajfka u hlavni kategorie: cela vybrana modre, cast vybrana pomlckou, nic vybrane nikde matne sede.
    func state(of group: SpotGroup) -> CheckState {
        let picked = group.types.filter(types.contains).count
        if picked == group.types.count { return .selected }
        if picked > 0 { return .partial }
        return types.isEmpty ? .allByDefault : .off
    }

    /// Typy pro cislo na tlacitku: cela vybrana kategorie je jedna volba.
    private var typeChoiceCount: Int {
        SpotGroup.allCases.reduce(0) { sum, group in
            let picked = group.types.filter(types.contains).count
            return sum + (picked == group.types.count && picked > 1 ? 1 : picked)
        }
    }

    /// Verejne zapnout nebo vypnout. Posledni zapnutou z dvojice Verejne / Soukrome vypnout nejde
    /// (nebylo by videt nic), vrati false.
    @discardableResult
    mutating func togglePublic() -> Bool {
        if showPublic && !showPrivate { return false }
        showPublic.toggle()
        return true
    }

    /// Soukrome zapnout nebo vypnout, stejne pravidlo jako `togglePublic`.
    @discardableResult
    mutating func togglePrivate() -> Bool {
        if showPrivate && !showPublic { return false }
        showPrivate.toggle()
        return true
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
