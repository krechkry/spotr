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

    var isActive: Bool { !types.isEmpty || onlyMine || !sources.isEmpty }

    /// Kolik voleb je zapnutych (cislo na tlacitku filtru). Cela kategorie se pocita jako jedna.
    var activeCount: Int {
        let typeCount = SpotCategory.allCases.reduce(0) { sum, category in
            switch selection(of: category) {
            case .none: sum
            case .all: sum + 1
            case .some: sum + category.types.filter(types.contains).count
            }
        }
        return typeCount + (onlyMine ? 1 : 0) + sources.count
    }

    func matches(_ spot: Spot) -> Bool {
        matches(types: spot.allTypes, isSample: spot.isSample, source: SpotSource.key(for: spot))
    }

    /// Stejne jako `matches(_:)`, jen bez databaze (kvuli testum).
    func matches(types spotTypes: [SpotType], isSample: Bool, source: String) -> Bool {
        if onlyMine && isSample { return false }
        if !sources.isEmpty && !sources.contains(source) { return false }
        if !types.isEmpty && !spotTypes.contains(where: types.contains) { return false }
        return true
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

    // MARK: Kategorie (cipy nahore)

    enum Selection { case none, some, all }

    /// Jak moc je kategorie vybrana: zadny jeji typ, jen nektere, nebo vsechny.
    func selection(of category: SpotCategory) -> Selection {
        let own = category.types
        let picked = own.filter(types.contains).count
        if picked == 0 { return .none }
        return picked == own.count ? .all : .some
    }

    /// Tuknuti na cip kategorie: kdyz je cela vybrana, zrusi ji, jinak vybere vsechny jeji typy.
    mutating func toggle(_ category: SpotCategory) {
        let own = Set(category.types)
        if selection(of: category) == .all {
            types.subtract(own)
        } else {
            types.formUnion(own)
        }
    }

    mutating func toggle(_ type: SpotType) {
        if types.contains(type) { types.remove(type) } else { types.insert(type) }
    }

    mutating func toggleSource(_ key: String) {
        if sources.contains(key) { sources.remove(key) } else { sources.insert(key) }
    }
}

extension SpotCategory {
    /// Typy, ktere patri do kategorie, ve stejnem poradi jako `SpotType.allCases`.
    var types: [SpotType] { SpotType.allCases.filter { $0.category == self } }
}

/// Odkud spot je: pridany v appce, z importu (podle jmena mapy nebo souboru), nebo ukazkovy.
struct SpotSource: Identifiable, Equatable {
    static let appKey = ""
    static let sampleKey = "\u{1}sample"

    let key: String
    let count: Int

    var id: String { key }

    var name: String {
        switch key {
        case Self.appKey: String(localized: "Added in the app")
        case Self.sampleKey: String(localized: "Sample spots")
        default: key
        }
    }

    static func key(for spot: Spot) -> String {
        spot.isSample ? sampleKey : spot.importSource
    }

    /// Vsechny zdroje mezi spoty: napred pridane v appce, pak importy podle abecedy, ukazkove nakonec.
    static func all(in spots: [Spot]) -> [SpotSource] {
        var counts: [String: Int] = [:]
        for spot in spots { counts[key(for: spot), default: 0] += 1 }
        func rank(_ key: String) -> Int { key == appKey ? 0 : (key == sampleKey ? 2 : 1) }
        return counts
            .map { SpotSource(key: $0.key, count: $0.value) }
            .sorted { a, b in
                rank(a.key) != rank(b.key)
                    ? rank(a.key) < rank(b.key)
                    : a.key.localizedStandardCompare(b.key) == .orderedAscending
            }
    }
}
