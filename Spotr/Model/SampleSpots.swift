import Foundation
import SwiftData

/// Ukazkove spoty. Od buildu 4 je nove instalace nedostanou a u starych instalaci se pri spusteni smazou
/// (Krystof 2026-11-30: na mape maji byt jen skutecne spoty). V Debug buildu je jde pro simulator
/// vratit argumentem `-sampleSpots`. Polohy jsou nahodne rozhazene kolem nekolika mist v Praze a Brne
/// (seedovany generator, takze pokazde stejne), nejsou to skutecne spoty.
enum SampleSpots {
    /// Pri spusteni: ukazkove spoty pryc. Kdo si k ukazkovemu spotu pridal fotky, o ty neprijde:
    /// takovy spot zustane jako jeho vlastni.
    static func removeAll(from context: ModelContext) {
        let samples = (try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.isSample }))) ?? []
        guard !samples.isEmpty else { return }
        for spot in samples {
            if spot.photoIDs.isEmpty && spot.pendingPhotoURLs.isEmpty {
                context.delete(spot)
            } else {
                spot.isSample = false
            }
        }
        try? context.save()
    }

    #if DEBUG
    /// Jen pro simulator (`-sampleSpots`): ukazkove spoty do prazdne databaze.
    static func insertIfEmpty(into context: ModelContext) {
        let count = (try? context.fetchCount(FetchDescriptor<Spot>())) ?? 0
        guard count == 0 else { return }
        for spot in make() { context.insert(spot) }
        try? context.save()
    }

    /// Stred, rozptyl ve stupnich a pocet spotu.
    private static let areas: [(lat: Double, lon: Double, spread: Double, count: Int)] = [
        (50.0990, 14.4180, 0.0060, 14), // Holesovice a Letna
        (50.0760, 14.4370, 0.0050, 10), // Vinohrady
        (50.0920, 14.4510, 0.0050, 9),  // Karlin
        (50.0700, 14.4040, 0.0050, 8),  // Smichov
        (50.1040, 14.4760, 0.0045, 6),  // Liben
        (50.0550, 14.4370, 0.0060, 5),  // Pankrac
        (49.1950, 16.6080, 0.0060, 8),  // Brno centrum
    ]

    /// Jak casto ktery typ (jako v nahledu `design/preview.html`).
    private static let weights: [(SpotType, Int)] = [
        (.railFlat, 4), (.railDown, 6), (.boxFlat, 6), (.boxDown, 3), (.stairs, 5),
        (.gap, 3), (.quarter, 2), (.bank, 3), (.wallride, 2), (.other, 1),
    ]

    private static let notes: [SpotType: String] = [
        .railFlat: String(localized: "Flat rail by the sidewalk, good run-up."),
        .railDown: String(localized: "Handrail down an 8 stair."),
        .boxFlat: String(localized: "Marble ledge, the edges grind well."),
        .boxDown: String(localized: "Sloped ledge along a ramp."),
        .stairs: String(localized: "Wide stairs, smooth tiles at the bottom."),
        .gap: String(localized: "Gap between two platforms."),
        .quarter: String(localized: "Curved wall, smooth concrete."),
        .bank: String(localized: "Banked slab, you can ride it from both sides."),
        .wallride: String(localized: "Sloped wall by the underpass."),
        .other: String(localized: "Stone sculpture you can ride."),
    ]

    static func make() -> [Spot] {
        var rng = SeededRandom(seed: 11)
        let bag = weights.flatMap { Array(repeating: $0.0, count: $0.1) }
        var spots: [Spot] = []
        for area in areas {
            for _ in 0..<area.count {
                let type = bag[Int(rng.next() * Double(bag.count))]
                let lat = area.lat + rng.gauss() * area.spread * 0.7
                let lon = area.lon + rng.gauss() * area.spread
                spots.append(Spot(
                    name: "\(type.name) \(spots.count + 1)",
                    type: type,
                    note: (notes[type] ?? "") + " " + String(localized: "Sample spot."),
                    latitude: lat,
                    longitude: lon,
                    isSample: true
                ))
            }
        }
        return spots
    }
    #endif
}

/// Jednoduchy deterministicky generator (mulberry32), at jsou ukazkove spoty pokazde na stejnem miste.
struct SeededRandom {
    private var state: UInt32

    init(seed: UInt32) { state = seed }

    mutating func next() -> Double {
        state = state &+ 0x6D2B79F5
        var t = state
        t = (t ^ (t >> 15)) &* (t | 1)
        t ^= t &+ ((t ^ (t >> 7)) &* (t | 61))
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }

    mutating func gauss() -> Double {
        var u = 0.0, v = 0.0
        while u == 0 { u = next() }
        while v == 0 { v = next() }
        return (-2 * log(u)).squareRoot() * cos(2 * .pi * v)
    }
}
