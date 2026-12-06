import Foundation

// Oslava moderatora (2026-12-06, Krystof: "animovany podani rukou ... gratulky, stal ses moderatorem").
// Kdo poprve ziska Moderaci (LVL 21 z verejnych bodu, nebo sama rozpoznana role Moderator), uvidi jednou
// okno s podanim rukou, co ted muze, a tlacitko rovnou do Moderace. Jednou na ucet a telefon.
//
// Tady je jen cista logika (testy `ModeratorWelcomeTests`). Okno je v `ModeratorWelcomeView.swift`,
// fronta oznameni v `BadgeTracker`.

/// Proc jezdec ziskal moderaci: level (hlasuje o novych spotech) a / nebo role Moderator.
struct ModeratorWelcome: Equatable {
    /// Level, kterym moderaci ziskal (21+). Nil = jen role Moderator.
    var level: Int?
    /// Role Moderator z CloudKit Console (rozhoduje i o nahlasenich).
    var isRole: Bool
}

enum ModeratorWelcomeRule {
    /// Ma se ted ukazat oslava? Jen kdyz jezdec moderaci ma, zname jeho ucet (iCloud id) a na tomhle
    /// telefonu ji pro ten ucet jeste nevidel. Bez uctu se ceka (id prijde chvili po spusteni).
    static func welcome(isRole: Bool, points: Int, accountID: String, shown: Set<String>) -> ModeratorWelcome? {
        guard !accountID.isEmpty, !shown.contains(accountID) else { return nil }
        let byLevel = ModeratorAccess.canVote(points: points)
        guard byLevel || isRole else { return nil }
        return ModeratorWelcome(level: byLevel ? RiderLevel.level(for: points) : nil, isRole: isRole)
    }

    /// Fronta oznameni s oslavou moderatora: kdyz ji prinesl level, nahradi bezne oznameni levelu 21+
    /// (oslava ukazuje level sama), at nejdou dve oznameni za sebou o tomtez. Oslava jde jen jednou.
    static func merged(_ queue: [Milestone]) -> [Milestone] {
        var result: [Milestone] = []
        var hasWelcome = false
        for item in queue {
            if case .moderator = item {
                if hasWelcome { continue }
                hasWelcome = true
            }
            result.append(item)
        }
        let byLevel = result.contains { if case .moderator(let w) = $0 { w.level != nil } else { false } }
        guard byLevel else { return result }
        return result.filter { if case .riderLevel(let n) = $0 { n < ModeratorAccess.minLevel } else { true } }
    }
}

/// Pro ktere ucty uz oslava na tomhle telefonu probehla (UserDefaults, mimo iCloud).
struct ModeratorWelcomeMemory {
    static let key = "moderator.welcomeShown"
    var defaults: UserDefaults = .standard

    var shown: Set<String> { Set(defaults.stringArray(forKey: Self.key) ?? []) }

    func markShown(_ accountID: String) {
        guard !accountID.isEmpty else { return }
        defaults.set(Array(shown.union([accountID])).sorted(), forKey: Self.key)
    }

    func reset() { defaults.removeObject(forKey: Self.key) }
}
