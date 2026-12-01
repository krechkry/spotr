import Foundation

/// Jeden prispevek do komunity s datem a body (spot, schvalena fotka, update stavu).
struct ContributionEvent: Equatable {
    let date: Date
    let points: Int
}

/// Level jezdce (2026-12-01). Pravidlo jednou vetou: level roste za body z poslednich 52 tydnu
/// a z jednoho tydne se pocita nejvic 100 bodu, takze vic nez jeden velky import pomaha
/// prispivat pravidelne.
///
/// - Body zustavaji jako ve fazi 3 (`Contributions`): spot 10, fotka 3, popis 2, update 2.
///   Celkove body a zebricek "Celkem" se nemeni, velky import je tam videt cely.
/// - XP = soucet bodu po tydnech, kazdy tyden nejvic `weeklyCap`. Import 3211 spotu je
///   jeden silny tyden (100 XP, jako 10 spotu), ne level navzdy.
/// - Pocita se jen poslednich `windowWeeks` tydnu: kdo prestane prispivat, level mu
///   pomalu klesa (nejstarsi tydny vypadavaji), kdo prispiva porad, drzi se.
/// - Tydny v rade (`streak`): aktivni tyden = aspon jeden prispevek. Rozbehnuty tyden
///   radu neprerusi, dokud neskonci.
/// - Zebricek "Posledni 4 tydny" (`recentXP`): XP z tohoto a 3 predchozich tydnu.
struct RiderLevel: Equatable, Codable {
    static let weeklyCap = 100
    static let windowWeeks = 52
    static let recentWeeks = 4

    /// XP z poslednich 52 tydnu (s tydennim stropem).
    var xp = 0
    /// XP z poslednich 4 tydnu (s tydennim stropem), pro zebricek za posledni mesic.
    var recentXP = 0
    /// Aktivni tydny v rade (vcetne tohoto, kdyz uz je aktivni).
    var streak = 0
    /// Aktivni tydny za poslednich 52 tydnu.
    var activeWeeks = 0

    var level: Int { Self.level(forXP: xp) }

    /// XP potrebne na zacatek levelu: 1 = 0, 2 = 10, 3 = 30, 4 = 60, 5 = 100, 10 = 450, 20 = 1900.
    /// Prvni spot (10 bodu) da hned level 2, dalsi levely chteji postupne vic.
    static func threshold(level: Int) -> Int { 5 * level * (level - 1) }

    static func level(forXP xp: Int) -> Int {
        var level = 1
        while threshold(level: level + 1) <= xp { level += 1 }
        return level
    }

    /// Kolik XP chybi do dalsiho levelu a jak daleko jsem (0...1).
    var progress: Double {
        let start = Self.threshold(level: level), end = Self.threshold(level: level + 1)
        return Double(xp - start) / Double(end - start)
    }

    var xpToNext: Int { Self.threshold(level: level + 1) - xp }

    /// Tyden od pondeli (2001-01-01 byl pondeli, UTC). Stejne cislo na vsech telefonech.
    static func week(of date: Date) -> Int {
        Int((date.timeIntervalSinceReferenceDate / (7 * 86_400)).rounded(.down))
    }

    static func compute(_ events: [ContributionEvent], now: Date = Date()) -> RiderLevel {
        let current = week(of: now)
        var perWeek: [Int: Int] = [:]
        for event in events where event.points > 0 {
            let w = week(of: event.date)
            // Budouci data (spatne hodiny v telefonu) se pocitaji do tohoto tydne.
            perWeek[min(w, current), default: 0] += event.points
        }
        var result = RiderLevel()
        for (w, points) in perWeek {
            let age = current - w
            let capped = min(points, weeklyCap)
            if age < windowWeeks {
                result.xp += capped
                result.activeWeeks += 1
            }
            if age < recentWeeks { result.recentXP += capped }
        }
        // Rada: od tohoto tydne, nebo od minuleho, kdyz tento jeste nic nema.
        var w = perWeek[current] != nil ? current : current - 1
        while perWeek[w] != nil {
            result.streak += 1
            w -= 1
        }
        return result
    }

    /// Prezdivka levelu podle pasma (jen pro radost).
    var title: String {
        switch level {
        case ..<3: String(localized: "Rookie", comment: "Level title")
        case 3..<6: String(localized: "Local", comment: "Level title")
        case 6..<10: String(localized: "Explorer", comment: "Level title")
        case 10..<15: String(localized: "Veteran", comment: "Level title")
        default: String(localized: "OG", comment: "Level title")
        }
    }
}
