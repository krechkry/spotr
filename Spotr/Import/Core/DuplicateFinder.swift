import Foundation

/// Hleda importovana mista blizko spotu, ktere uz v telefonu jsou. Pouziva mrizku (bunky asi 55 m),
/// takze i 1000 novych proti tisicum ulozenych je hned.
struct DuplicateFinder {
    struct Existing {
        let id: UUID
        let name: String
        let latitude: Double
        let longitude: Double
        /// Cizi verejny spot z mezipameti komunity (`Spot.isCommunity`).
        var isCommunity = false
        /// Ukazkovy spot (`Spot.isSample`).
        var isSample = false
    }

    /// Spoty, do kterych se importovane misto smi sloucit (od 2026-12-23). Cizi verejny spot ne:
    /// je to jen mezipamet komunity, dalsi stazeni mapy by muj popis a fotky prepsalo a misto by
    /// nebylo v Moje importy. Ukazkove spoty ne, kdyz se pri importu mazou.
    static func mergePool(_ existing: [Existing], deletingSamples: Bool) -> [Existing] {
        existing.filter { !$0.isCommunity && !(deletingSamples && $0.isSample) }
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

    /// Existujici spot do 25 m, nebo nil. Prednost ma spot se stejnym nazvem (na jednom miste byva
    /// vic spotu, treba rail a schody vedle sebe), jinak nejblizsi.
    func nearest(_ lat: Double, _ lon: Double, name: String = "") -> Match? {
        let k = key(lat, lon)
        let wanted = ImportText.key(name)
        // Na delce se bunka zuzuje (v Praze asi na 35 m), proto 2 bunky do stran.
        var best: (Existing, Double, Bool)?
        for dx in -2...2 {
            for dy in -1...1 {
                for e in grid[Key(x: k.x + dx, y: k.y + dy)] ?? [] {
                    let d = GeoMath.meters(lat, lon, e.latitude, e.longitude)
                    guard d <= Self.radius else { continue }
                    let sameName = !wanted.isEmpty && ImportText.key(e.name) == wanted
                    if let b = best {
                        if b.2 && !sameName { continue }
                        if b.2 == sameName && d >= b.1 { continue }
                    }
                    best = (e, d, sameName)
                }
            }
        }
        return best.map { Match(existingID: $0.0.id, existingName: $0.0.name, meters: $0.1) }
    }

    /// Duplicity pro vsechna mista: id importovaneho mista -> nejblizsi existujici spot.
    func matches(for places: [ImportedPlace]) -> [UUID: Match] {
        var result: [UUID: Match] = [:]
        for p in places {
            if let m = nearest(p.latitude, p.longitude, name: p.name) { result[p.id] = m }
        }
        return result
    }
}
