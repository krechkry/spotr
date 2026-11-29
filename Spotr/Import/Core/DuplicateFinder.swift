import Foundation

/// Hleda importovana mista blizko spotu, ktere uz v telefonu jsou. Pouziva mrizku (bunky asi 55 m),
/// takze i 1000 novych proti tisicum ulozenych je hned.
struct DuplicateFinder {
    struct Existing {
        let id: UUID
        let name: String
        let latitude: Double
        let longitude: Double
    }

    struct Match: Equatable {
        let existingID: UUID
        let existingName: String
        let meters: Double
    }

    static let radius: Double = 25

    private let cell = 0.0005 // stupne, asi 55 m sirky
    private var grid: [Key: [Existing]] = [:]

    private struct Key: Hashable {
        let x: Int
        let y: Int
    }

    init(existing: [Existing]) {
        for e in existing { grid[key(e.latitude, e.longitude), default: []].append(e) }
    }

    private func key(_ lat: Double, _ lon: Double) -> Key {
        Key(x: Int((lon / cell).rounded(.down)), y: Int((lat / cell).rounded(.down)))
    }

    /// Nejblizsi existujici spot do 25 m, nebo nil.
    func nearest(_ lat: Double, _ lon: Double) -> Match? {
        let k = key(lat, lon)
        // Na delce se bunka zuzuje (v Praze asi na 35 m), proto 2 bunky do stran.
        var best: (Existing, Double)?
        for dx in -2...2 {
            for dy in -1...1 {
                for e in grid[Key(x: k.x + dx, y: k.y + dy)] ?? [] {
                    let d = GeoMath.meters(lat, lon, e.latitude, e.longitude)
                    if d <= Self.radius, d < (best?.1 ?? .infinity) { best = (e, d) }
                }
            }
        }
        return best.map { Match(existingID: $0.0.id, existingName: $0.0.name, meters: $0.1) }
    }

    /// Duplicity pro vsechna mista: id importovaneho mista -> nejblizsi existujici spot.
    func matches(for places: [ImportedPlace]) -> [UUID: Match] {
        var result: [UUID: Match] = [:]
        for p in places {
            if let m = nearest(p.latitude, p.longitude) { result[p.id] = m }
        }
        return result
    }
}
