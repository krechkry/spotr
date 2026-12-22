import Foundation
import MapKit

// Ktere oblasti komunity stahnout pro vyrez mapy (od 1.2.1, 2026-12-22). Cista logika, testy `TilePlanTests`.
//
// Drive se cizi spoty stahovaly jen zblizka: nejvys 16 dlazdic (asi 35 km sirky na telefonu), jinak hlaska
// "Pribliz mapu". Jezdec, ktery projizdel oddalenou mapu (treba z Prahy na Brno nebo do Maroka), spoty
// komunity nevidel vubec a nevedel proc. Ted se stahuje vzdy cely vyrez:
// - zblizka dlazdice se 4 znaky geohashe (jako dosud), po davkach v jednom dotazu "geohash je jeden z techto",
// - z dalky hrubsi oblasti (kratsi geohash, dotaz "geohash zacina na"), aby dotazu bylo malo i nad Evropou,
// - napred to, co je nejbliz stredu obrazovky.
// Zaznamy ve verejne databazi se nemeni: pole `geohash` ma dal 4 znaky, hrubsi oblast je jeho zacatek.

extension Geohash {
    /// Velikost bunky (stupne sirky a delky) a pocet radku a sloupcu na celem svete pro dany pocet znaku.
    static func grid(precision: Int) -> (lat: Double, lon: Double, rows: Int, cols: Int) {
        let bits = precision * 5
        let lonBits = (bits + 1) / 2, latBits = bits / 2
        let rows = 1 << latBits, cols = 1 << lonBits
        return (180 / Double(rows), 360 / Double(cols), rows, cols)
    }

    /// Bunky dane presnosti, ktere pokryvaji obdelnik (i pres 180. poledik). Nil = vic nez `limit`.
    static func cells(minLat: Double, maxLat: Double, minLon: Double, maxLon: Double,
                      precision: Int, limit: Int) -> [String]? {
        guard let (rows, cols) = cellRange(minLat: minLat, maxLat: maxLat, minLon: minLon, maxLon: maxLon, precision: precision),
              rows.count * cols.count <= limit else { return nil }
        let g = grid(precision: precision)
        var result: [String] = []
        result.reserveCapacity(rows.count * cols.count)
        for row in rows {
            for col in cols {
                let wrapped = ((col % g.cols) + g.cols) % g.cols
                result.append(encode(latitude: -90 + (Double(row) + 0.5) * g.lat,
                                     longitude: -180 + (Double(wrapped) + 0.5) * g.lon, precision: precision))
            }
        }
        return result
    }

    /// Pocet bunek dane presnosti v obdelniku (bez vypisovani).
    static func cellCount(minLat: Double, maxLat: Double, minLon: Double, maxLon: Double, precision: Int) -> Int {
        guard let (rows, cols) = cellRange(minLat: minLat, maxLat: maxLat, minLon: minLon, maxLon: maxLon, precision: precision) else { return 0 }
        return rows.count * cols.count
    }

    private static func cellRange(minLat: Double, maxLat: Double, minLon: Double, maxLon: Double,
                                  precision: Int) -> (ClosedRange<Int>, ClosedRange<Int>)? {
        guard minLat.isFinite, maxLat.isFinite, minLon.isFinite, maxLon.isFinite, maxLat >= minLat, maxLon >= minLon else { return nil }
        let g = grid(precision: precision)
        let top = Double(g.rows) - 1
        let row0 = Int(max(0, min(top, ((max(minLat, -90) + 90) / g.lat).rounded(.down))))
        let row1 = Int(max(0, min(top, ((min(maxLat, 90) + 90) / g.lat).rounded(.down))))
        let cols: ClosedRange<Int>
        if maxLon - minLon >= 360 {
            cols = 0...(g.cols - 1)
        } else {
            let col0 = Int(((minLon + 180) / g.lon).rounded(.down))
            let col1 = Int(((maxLon + 180) / g.lon).rounded(.down))
            cols = col0...max(col0, min(col1, col0 + g.cols - 1))
        }
        return (row0...row1, cols)
    }

    /// Stred bunky (sirka, delka).
    static func center(of hash: String) -> (lat: Double, lon: Double)? {
        var lat = (-90.0, 90.0), lon = (-180.0, 180.0)
        var even = true
        for char in hash {
            guard let value = alphabetIndex[char] else { return nil }
            for shift in stride(from: 4, through: 0, by: -1) {
                let bit = (value >> shift) & 1 == 1
                if even {
                    let mid = (lon.0 + lon.1) / 2
                    if bit { lon.0 = mid } else { lon.1 = mid }
                } else {
                    let mid = (lat.0 + lat.1) / 2
                    if bit { lat.0 = mid } else { lat.1 = mid }
                }
                even.toggle()
            }
        }
        return ((lat.0 + lat.1) / 2, (lon.0 + lon.1) / 2)
    }

    private static let alphabetIndex: [Character: Int] = {
        var result: [Character: Int] = [:]
        for (i, c) in "0123456789bcdefghjkmnpqrstuvwxyz".enumerated() { result[c] = i }
        return result
    }()

    /// Lezi dlazdice `hash` v nektere z oblasti `keys` (oblast muze byt i hrubsi, kratsi geohash)?
    static func isCovered(_ hash: String, by keys: Set<String>) -> Bool {
        guard !hash.isEmpty, !keys.isEmpty else { return false }
        var prefix = ""
        for char in hash {
            prefix.append(char)
            if keys.contains(prefix) { return true }
        }
        return false
    }
}

/// Jedno stazeni: davka dlazdic se 4 znaky (dotaz "geohash je jeden z techto"), nebo jedna hrubsi oblast
/// (kratsi geohash, dotaz "geohash zacina na").
struct TileUnit: Hashable {
    let keys: [String]

    /// Hrubsi oblast (jeden kratsi geohash), jinak nil.
    var prefix: String? {
        keys.count == 1 && keys[0].count < Geohash.precision ? keys[0] : nil
    }
}

/// Plan stahovani pro vyrez mapy.
enum TilePlan {
    /// Zblizka nejvys tolik dlazdic se 4 znaky (cela CR na telefonu je asi 230). Vic = hrubsi oblasti.
    static let maxFineTiles = 400
    /// Dlazdic v jednom dotazu (CloudKit bere v "je jeden z" nejvys 250 hodnot).
    static let tilesPerQuery = 100
    /// Hrubsich oblasti nejvys tolik (jedna oblast = jeden dotaz).
    static let maxCoarseCells = 48

    struct Box: Equatable {
        var minLat: Double, maxLat: Double, minLon: Double, maxLon: Double
        var centerLat: Double { (minLat + maxLat) / 2 }
        var centerLon: Double { (minLon + maxLon) / 2 }

        init(minLat: Double, maxLat: Double, minLon: Double, maxLon: Double) {
            self.minLat = max(-90, minLat); self.maxLat = min(90, maxLat)
            self.minLon = minLon; self.maxLon = maxLon
        }

        init(_ region: MKCoordinateRegion) {
            let c = region.center, s = region.span
            self.init(minLat: c.latitude - s.latitudeDelta / 2, maxLat: c.latitude + s.latitudeDelta / 2,
                      minLon: c.longitude - s.longitudeDelta / 2, maxLon: c.longitude + s.longitudeDelta / 2)
        }
    }

    /// Kolik znaku geohashe pro vyrez: 4 zblizka, z dalky mene (vetsi oblasti), aby dotazu bylo malo.
    static func precision(for box: Box) -> Int {
        let count = { (p: Int) in Geohash.cellCount(minLat: box.minLat, maxLat: box.maxLat, minLon: box.minLon, maxLon: box.maxLon, precision: p) }
        if count(Geohash.precision) <= maxFineTiles { return Geohash.precision }
        for p in stride(from: Geohash.precision - 1, through: 2, by: -1) where count(p) <= maxCoarseCells { return p }
        return 1
    }

    /// Vsechny oblasti vyrezu (pro uklid mezipameti: co je videt, se nemaze).
    static func keys(for box: Box) -> [String] {
        let p = precision(for: box)
        return Geohash.cells(minLat: box.minLat, maxLat: box.maxLat, minLon: box.minLon, maxLon: box.maxLon,
                             precision: p, limit: .max) ?? []
    }

    /// Co stahnout, napred stred obrazovky. `needs` rekne, jestli oblast jeste neni cerstve stazena.
    static func units(for box: Box, needs: (String) -> Bool) -> [TileUnit] {
        let p = precision(for: box)
        let cells = keys(for: box).filter(needs)
        let sorted = byDistance(cells, from: box)
        guard p == Geohash.precision else { return sorted.map { TileUnit(keys: [$0]) } }
        return stride(from: 0, to: sorted.count, by: tilesPerQuery).map {
            TileUnit(keys: Array(sorted[$0..<min($0 + tilesPerQuery, sorted.count)]))
        }
    }

    /// Oblasti seradene od stredu vyrezu (stejna vzdalenost: podle jmena, at je poradi stale stejne).
    static func byDistance(_ cells: [String], from box: Box) -> [String] {
        let lat0 = box.centerLat, lon0 = box.centerLon
        let scale = max(0.1, cos(lat0 * .pi / 180))
        func distance(_ hash: String) -> Double {
            guard let c = Geohash.center(of: hash) else { return .greatestFiniteMagnitude }
            var dLon: Double = abs(c.lon - lon0).truncatingRemainder(dividingBy: 360)
            if dLon > 180 { dLon = 360 - dLon }
            let dLat: Double = c.lat - lat0
            let x: Double = dLon * scale
            return dLat * dLat + x * x
        }
        let scored: [(hash: String, distance: Double)] = cells.map { ($0, distance($0)) }
        let sorted = scored.sorted { a, b in
            a.distance == b.distance ? a.hash < b.hash : a.distance < b.distance
        }
        return sorted.map(\.hash)
    }
}

/// Ukazatel stahovani na mape (od 1.2.1): stahuje se, nebo se nepovedlo (s Zkusit znovu).
enum CommunityLoadState: Equatable {
    case idle
    case loading
    case failed

    static func make(loading: Bool, failed: Bool) -> CommunityLoadState {
        if loading { return .loading }
        return failed ? .failed : .idle
    }
}
