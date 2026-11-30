import Foundation

/// Rozdeli fotky na spoty podle polohy: fotky do 30 m od sebe jsou jeden spot (jiny uhel stejne
/// prekazky). Treba 32 fotek, z toho 7 druhych uhlu, da 25 spotu.
///
/// Kazda fotka se pripoji ke skupine, jejiz stred je nejbliz a do 30 m, jinak zalozi novou.
/// Stred skupiny je prumer jejich fotek, takze se skupina "neplazi" po ulici jako retez.
/// Fotky bez polohy se neseskupuji, vraci se zvlast.
enum PhotoGrouper {
    struct Item {
        let latitude: Double?
        let longitude: Double?
        let date: Date?

        var hasLocation: Bool { latitude != nil && longitude != nil }
    }

    struct Result: Equatable {
        /// Skupiny fotek s polohou (indexy do vstupu), serazene podle casu prvni fotky.
        var groups: [[Int]]
        /// Fotky bez polohy (indexy do vstupu).
        var withoutLocation: [Int]
    }

    /// GPS v telefonu byva mimo i 15 m, dve fotky jedne prekazky z ruznych stran tak muzou byt 30 m od sebe.
    static let radius: Double = 30

    static func group(_ items: [Item], radius: Double = radius) -> Result {
        // Podle casu, at jdou spoty v poradi, jak je clovek fotil. Bez casu na konec, v puvodnim poradi.
        let order = items.indices.sorted { a, b in
            switch (items[a].date, items[b].date) {
            case let (x?, y?): return x == y ? a < b : x < y
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return a < b
            }
        }

        var groups: [[Int]] = []
        var centers: [(lat: Double, lon: Double)] = []
        var withoutLocation: [Int] = []

        for i in order {
            guard let lat = items[i].latitude, let lon = items[i].longitude else {
                withoutLocation.append(i)
                continue
            }
            var best: (index: Int, meters: Double)?
            for (g, c) in centers.enumerated() {
                let d = GeoMath.meters(lat, lon, c.lat, c.lon)
                if d <= radius, d < (best?.meters ?? .infinity) { best = (g, d) }
            }
            if let best {
                groups[best.index].append(i)
                let n = Double(groups[best.index].count)
                let c = centers[best.index]
                centers[best.index] = (c.lat + (lat - c.lat) / n, c.lon + (lon - c.lon) / n)
            } else {
                groups.append([i])
                centers.append((lat, lon))
            }
        }
        return Result(groups: groups, withoutLocation: withoutLocation.sorted())
    }
}
