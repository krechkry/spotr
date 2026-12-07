#if DEBUG
import Foundation
import SwiftData

/// Jen pro mereni v simulatoru (`-demoManySpots <pocet>`): tisice vymyslenych spotu po Praze, Brne a CR,
/// mix mych (cast z vymysleneho importu, cast rozpracovanych) a komunitnich (cast Novych a s hodnocenim).
/// Nic skutecneho, jmena "Demo hromada N". Zalozi se jen jednou (podle jmena prvniho spotu).
@MainActor
enum DemoManySpots {
    static let importName = "Demo hromada"

    static func make(count: Int, in context: ModelContext) {
        let marker = "\(importName) 0"
        let existing = (try? context.fetchCount(FetchDescriptor<Spot>(predicate: #Predicate { $0.name == marker }))) ?? 0
        guard existing == 0 else { return }
        var rng = DemoRandom(seed: 42)
        let types: [SpotType] = [.railFlat, .railDown, .boxFlat, .boxDown, .manualPad, .stairs, .gap, .drop, .quarter, .bank, .wallride, .other]
        // Stred, rozptyl ve stupnich a podil spotu.
        let areas: [(lat: Double, lon: Double, spread: Double, share: Double)] = [
            (50.083, 14.437, 0.08, 0.55),  // Praha
            (49.195, 16.608, 0.05, 0.15),  // Brno
            (49.820, 18.262, 0.04, 0.07),  // Ostrava
            (49.747, 13.377, 0.03, 0.05),  // Plzen
            (49.80, 15.5, 1.2, 0.18),      // cela CR
        ]
        let now = Date()
        for i in 0..<count {
            var pick = rng.next(), area = areas[0]
            for candidate in areas {
                if pick < candidate.share { area = candidate; break }
                pick -= candidate.share
            }
            let lat = area.lat + rng.gauss() * area.spread * 0.6
            let lon = area.lon + rng.gauss() * area.spread
            let spot = Spot(name: "\(importName) \(i)", type: types[i % types.count], latitude: lat, longitude: lon)
            spot.geohash = Geohash.encode(latitude: lat, longitude: lon)
            let kind = rng.next()
            if kind < 0.4 {
                // Cizi verejny spot (mezipamet komunity).
                spot.isCommunity = true
                spot.zone = .community
                spot.addedByID = "_demoMany\(i % 7)"
                spot.addedByName = "Demo"
                spot.publishedAt = now.addingTimeInterval(-Double(i % 60) * 86_400)
                if i % 25 == 0 {
                    for n in 0..<3 {
                        context.insert(SpotRating(spotID: spot.id, authorID: "_demoManyRater\(n)", authorName: "Demo", stars: 5, zone: .community))
                    }
                }
            } else {
                // Muj spot, vetsina z importu, cast s popisem.
                if kind < 0.85 {
                    spot.importSource = importName
                    spot.importedAt = now
                }
                if i % 3 == 0 { spot.note = "Demo popis." }
                if i % 4 == 0 { spot.publishedAt = now.addingTimeInterval(-Double(i % 30) * 86_400) }
            }
            context.insert(spot)
        }
        try? context.save()
        print("DemoManySpots: \(count) spots")
    }
}

/// Opakovatelna nahoda (stejna data pri kazdem mereni).
struct DemoRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    /// 0 az 1.
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }

    /// Normalni rozdeleni (Box-Muller), rozumne orezane.
    mutating func gauss() -> Double {
        let u = max(next(), 1e-9), v = next()
        return max(-3, min(3, (-2 * log(u)).squareRoot() * cos(2 * .pi * v)))
    }
}
#endif
