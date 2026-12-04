import Foundation

// Vyskova mapa: cista logika bez MapKitu a UIKitu, at jde otestovat (`ElevationTests`).
// Data jsou volne vyskove dlazdice Terrain Tiles (Mapzen, na AWS Open Data) ve formatu Terrarium:
// kazdy pixel PNG nese vysku v metrech zakodovanou do barvy. Appka je v telefonu prevede na metry,
// najde nejnizsi a nejvyssi misto ve vyrezu a prebarvi je barevnou skalou modra > zelena > zluta > cervena.

/// Dlazdice mapy ve schematu z / x / y (stejne jako Apple, Google a OpenStreetMap).
struct TileKey: Hashable {
    let z: Int
    let x: Int
    let y: Int
}

/// Format Terrarium a adresa dlazdic.
enum Terrarium {
    /// Dlazdice existuji jen do zoomu 15 (asi 5 m na pixel). Bliz se zvetsuje (overzoom).
    static let maxZoom = 15
    /// Velikost dlazdice v pixelech.
    static let tileSize = 256

    /// Volne dlazdice na AWS, zdarma a bez klice.
    static func url(_ key: TileKey) -> URL {
        URL(string: "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/\(key.z)/\(key.x)/\(key.y).png")!
    }

    /// Vyska v metrech z barvy pixelu: R * 256 + G + B / 256 - 32768.
    static func meters(r: UInt8, g: UInt8, b: UInt8) -> Double {
        Double(r) * 256 + Double(g) + Double(b) / 256 - 32768
    }

    /// Cely obrazek na vysky. `pixels` jsou bajty po radcich, `bytesPerPixel` 3 (RGB) nebo 4 (RGBA),
    /// `redOffset` kde v pixelu zacina cervena (0 u RGBA a RGB, 1 u ARGB).
    static func decode(pixels: [UInt8], width: Int, height: Int, bytesPerRow: Int,
                       bytesPerPixel: Int, redOffset: Int = 0) -> ElevationGrid? {
        guard width > 0, height > 0, bytesPerPixel >= 3, redOffset + 2 < bytesPerPixel,
              pixels.count >= (height - 1) * bytesPerRow + width * bytesPerPixel else { return nil }
        var values = [Float](repeating: 0, count: width * height)
        for row in 0..<height {
            let start = row * bytesPerRow
            for col in 0..<width {
                let p = start + col * bytesPerPixel + redOffset
                values[row * width + col] = Float(meters(r: pixels[p], g: pixels[p + 1], b: pixels[p + 2]))
            }
        }
        return ElevationGrid(width: width, height: height, values: values)
    }

    /// Odkud vzit data pro dlazdici. Do zoomu 15 primo, bliz z nadrazene dlazdice na zoomu 15:
    /// `origin` je levy horni roh vyrezu v pixelech nadrazene dlazdice a `size` jeho strana.
    static func source(for key: TileKey) -> (tile: TileKey, originX: Double, originY: Double, size: Double) {
        guard key.z > maxZoom else { return (key, 0, 0, Double(tileSize)) }
        let shift = key.z - maxZoom
        let parent = TileKey(z: maxZoom, x: key.x >> shift, y: key.y >> shift)
        let parts = 1 << shift
        let size = Double(tileSize) / Double(parts)
        return (parent, Double(key.x - parent.x * parts) * size, Double(key.y - parent.y * parts) * size, size)
    }
}

/// Vysky jedne dlazdice v metrech, po radcich odshora.
struct ElevationGrid: Equatable {
    let width: Int
    let height: Int
    let values: [Float]

    /// Vyska v bode (pixely, i mezi pixely): plynule mezi ctyrmi sousednimi pixely (bilinearne), na okraji krajni pixel.
    func value(x: Double, y: Double) -> Float {
        let fx = min(max(x - 0.5, 0), Double(width - 1))
        let fy = min(max(y - 0.5, 0), Double(height - 1))
        let x0 = Int(fx), y0 = Int(fy)
        let x1 = min(x0 + 1, width - 1), y1 = min(y0 + 1, height - 1)
        let tx = Float(fx - Double(x0)), ty = Float(fy - Double(y0))
        let top = values[y0 * width + x0] * (1 - tx) + values[y0 * width + x1] * tx
        let bottom = values[y1 * width + x0] * (1 - tx) + values[y1 * width + x1] * tx
        return top * (1 - ty) + bottom * ty
    }

    /// Ctvercovy vyrez (`originX`, `originY`, strana `size` v pixelech) prepocitany na `output` x `output` pixelu.
    /// Pouziva se pro overzoom i pro ostrejsi dlazdice na Retina displeji.
    func resampled(originX: Double, originY: Double, size: Double, output: Int) -> [Float] {
        var result = [Float](repeating: 0, count: output * output)
        let step = size / Double(output)
        for row in 0..<output {
            let y = originY + (Double(row) + 0.5) * step
            for col in 0..<output {
                result[row * output + col] = value(x: originX + (Double(col) + 0.5) * step, y: y)
            }
        }
        return result
    }
}

/// Barva RGB 0 az 255.
struct RGB: Equatable {
    let r: UInt8
    let g: UInt8
    let b: UInt8
}

/// Barevna skala jako na vzoru vyskove mapy Prahy: modra (nizko), tyrkysova, zelena, zluta, oranzova, cervena (vysoko).
enum ElevationScale {
    /// Body skaly: poloha 0 az 1 a barva. Mezi nimi plynuly prechod.
    static let stops: [(t: Double, color: RGB)] = [
        (0.00, RGB(r: 28, g: 30, b: 170)),
        (0.09, RGB(r: 30, g: 95, b: 235)),
        (0.19, RGB(r: 40, g: 185, b: 240)),
        (0.28, RGB(r: 35, g: 190, b: 155)),
        (0.38, RGB(r: 55, g: 170, b: 60)),
        (0.48, RGB(r: 150, g: 205, b: 55)),
        (0.56, RGB(r: 245, g: 228, b: 50)),
        (0.68, RGB(r: 248, g: 160, b: 40)),
        (0.81, RGB(r: 232, g: 72, b: 30)),
        (0.92, RGB(r: 200, g: 22, b: 22)),
        (1.00, RGB(r: 130, g: 0, b: 12)),
    ]

    /// Barva pro polohu 0 (nejnizsi misto vyrezu) az 1 (nejvyssi).
    static func color(at t: Double) -> RGB {
        let t = t.isNaN ? 0 : min(max(t, 0), 1)
        guard let upper = stops.firstIndex(where: { $0.t >= t }), upper > 0 else { return stops[0].color }
        let a = stops[upper - 1], b = stops[upper]
        let f = (t - a.t) / (b.t - a.t)
        func mix(_ x: UInt8, _ y: UInt8) -> UInt8 { UInt8((Double(x) + (Double(y) - Double(x)) * f).rounded()) }
        return RGB(r: mix(a.color.r, b.color.r), g: mix(a.color.g, b.color.g), b: mix(a.color.b, b.color.b))
    }

    /// Predpocitana tabulka barev (rychle prebarveni dlazdice).
    static func table(count: Int = 256) -> [RGB] {
        (0..<count).map { color(at: Double($0) / Double(count - 1)) }
    }
}

/// Rozsah vysek ve vyrezu: nejnizsi a nejvyssi misto. Skala se mu prizpusobi, at je videt i maly kopec.
struct ElevationRange: Equatable {
    var low: Double
    var high: Double

    /// Nejmensi rozsah v metrech. Na rovine by jinak barvy ukazovaly jen sum v datech.
    static let minimumSpan = 12.0
    /// Kolik nejnizsich a nejvyssich vzorku ignorovat (chyby v datech, komin, jeden pixel).
    static let trim = 0.005

    /// Rozsah ze vzorku vysek. Bez platnych vzorku nil. Hodnoty pod -11 000 m jsou chyby v datech.
    static func of(_ samples: [Float]) -> ElevationRange? {
        let valid = samples.filter { $0.isFinite && $0 > -11_000 && $0 < 9_000 }.sorted()
        guard !valid.isEmpty else { return nil }
        let cut = Int(Double(valid.count) * trim)
        var range = ElevationRange(low: Double(valid[cut]), high: Double(valid[valid.count - 1 - cut]))
        if range.high - range.low < minimumSpan {
            let middle = (range.high + range.low) / 2
            range = ElevationRange(low: middle - minimumSpan / 2, high: middle + minimumSpan / 2)
        }
        return range
    }

    var span: Double { max(high - low, 0.001) }

    /// Poloha vysky ve skale 0 az 1.
    func position(of meters: Double) -> Double {
        min(max((meters - low) / span, 0), 1)
    }

    /// Hodnoty pro legendu: nejnizsi, prostredni a nejvyssi, zaokrouhlene na metry.
    var legendValues: [Int] {
        [Int(low.rounded()), Int(((low + high) / 2).rounded()), Int(high.rounded())]
    }
}

/// Obdelnik na mape v jednotkach celeho sveta: x a y od 0 do 1 (levy horni roh je 180 W, 85 N).
struct WorldRect: Equatable {
    var minX: Double
    var minY: Double
    var maxX: Double
    var maxY: Double

    var width: Double { maxX - minX }

    /// Obdelnik zvetseny na kazdou stranu o `fraction` sirky a vysky, oriznuty na svet (prednacteni okoli).
    func expanded(by fraction: Double) -> WorldRect {
        let dx = width * fraction, dy = (maxY - minY) * fraction
        return WorldRect(minX: max(minX - dx, 0), minY: max(minY - dy, 0), maxX: min(maxX + dx, 1), maxY: min(maxY + dy, 1))
    }
}

/// Jak zjistit rozsah vysek ve vyrezu: par dlazdic pres vyrez a vzorky z nich.
enum ElevationSampling {
    /// Zoom dlazdic na vzorky: vyrez pres zhruba 2 az 3 dlazdice, nejvys 15 (bliz uz data nejsou).
    static func zoom(for rect: WorldRect) -> Int {
        guard rect.width > 0 else { return Terrarium.maxZoom }
        let z = Int(log2(2.5 / rect.width).rounded())
        return min(max(z, 0), Terrarium.maxZoom)
    }

    /// Dlazdice, ktere vyrez zakryvaji.
    static func tiles(covering rect: WorldRect, zoom: Int) -> [TileKey] {
        let n = 1 << zoom
        func index(_ v: Double) -> Int { min(max(Int(floor(v * Double(n))), 0), n - 1) }
        var keys: [TileKey] = []
        for y in index(rect.minY)...index(rect.maxY) {
            for x in index(rect.minX)...index(rect.maxX) {
                keys.append(TileKey(z: zoom, x: x, y: y))
            }
        }
        return keys
    }

    /// Vzorky vysek z dlazdic, jen body uvnitr vyrezu. `stride` = kazdy kolikaty pixel.
    static func samples(in rect: WorldRect, grids: [TileKey: ElevationGrid], stride: Int = 4) -> [Float] {
        var result: [Float] = []
        for (key, grid) in grids {
            let n = Double(1 << key.z)
            for row in Swift.stride(from: stride / 2, to: grid.height, by: stride) {
                let y = (Double(key.y) + (Double(row) + 0.5) / Double(grid.height)) / n
                guard y >= rect.minY && y <= rect.maxY else { continue }
                for col in Swift.stride(from: stride / 2, to: grid.width, by: stride) {
                    let x = (Double(key.x) + (Double(col) + 0.5) / Double(grid.width)) / n
                    guard x >= rect.minX && x <= rect.maxX else { continue }
                    result.append(grid.values[row * grid.width + col])
                }
            }
        }
        return result
    }
}

/// Prebarveni vysek na pixely RGBA (pruhlednost resi az vrstva na mape).
enum ElevationColoring {
    static func rgba(_ values: [Float], range: ElevationRange, table: [RGB]) -> [UInt8] {
        var pixels = [UInt8](repeating: 255, count: values.count * 4)
        let last = Double(table.count - 1)
        for (i, v) in values.enumerated() {
            let c = table[Int((range.position(of: Double(v)) * last).rounded())]
            pixels[i * 4] = c.r
            pixels[i * 4 + 1] = c.g
            pixels[i * 4 + 2] = c.b
        }
        return pixels
    }
}

// MARK: Prekreslovani bez blikani (FIX 2026-12-04, build 24)
// Vrstva se kresli po dlazdicich sama (`ElevationRenderer`). Kazda dlazdice si pamatuje, s jakym rozsahem barev
// je nakreslena. Kdyz dlazdice chybi, kresli se zvetseny kus nadrazene dlazdice, kdyz ma stare barvy, kresli se
// stare a mezitim se pripravi nove. Nic se tedy nemaze driv, nez je nahrada.

extension ElevationRange {
    /// Prebarvit, kdyz vyrez vybocuje ze soucasneho rozsahu o vic nez 8 % rozsahu na kterekoli strane...
    static let recolorOutside = 0.08
    /// ...nebo kdyz je rozsah ve vyrezu mensi nez polovina soucasneho (priblizeni na rovinu, barvy by byly mdle).
    static let recolorNarrower = 0.5

    /// Pravidlo, kdy prebarvit mapu po dokonceni pohybu. Vrati novy rozsah, nebo nil (barvy nechat).
    /// Mala zmena se neprebarvuje: vysky kousek mimo rozsah maji krajni barvu, to oko nepozna.
    static func recolor(current: ElevationRange?, view: ElevationRange) -> ElevationRange? {
        guard let current else { return view }
        let margin = current.span * recolorOutside
        if view.low < current.low - margin || view.high > current.high + margin { return view }
        if view.span < current.span * recolorNarrower { return view }
        return nil
    }
}

extension TileKey {
    /// Dlazdice ve svete 0 az 1.
    var worldRect: WorldRect {
        let n = Double(1 << z)
        return WorldRect(minX: Double(x) / n, minY: Double(y) / n, maxX: Double(x + 1) / n, maxY: Double(y + 1) / n)
    }

    /// Ctyri dlazdice o zoom vys (nahrada po oddaleni, kdyz jsou v pameti mensi dlazdice a vetsi jeste ne).
    var children: [TileKey] {
        [TileKey(z: z + 1, x: x * 2, y: y * 2), TileKey(z: z + 1, x: x * 2 + 1, y: y * 2),
         TileKey(z: z + 1, x: x * 2, y: y * 2 + 1), TileKey(z: z + 1, x: x * 2 + 1, y: y * 2 + 1)]
    }

    /// Nadrazena dlazdice o `levels` zoomu niz.
    func ancestor(_ levels: Int) -> TileKey {
        let levels = min(max(levels, 0), z)
        return TileKey(z: z - levels, x: x >> levels, y: y >> levels)
    }
}

/// Ktere dlazdice kreslit: zoom podle meritka mapy a dlazdice v obdelniku.
enum ElevationTiling {
    /// Nad zoomem 18 se uz jen zvetsuje (data jsou do 15, 18 je osminasobek, dost na plynule barvy).
    static let maxZoom = 18
    /// Strana nakreslene dlazdice v pixelech. Data maji 256 pixelu na dlazdici, vic by jen zdrzovalo.
    static let imageSide = 256
    /// Kolik zoomu niz hledat nahradni (zvetsenou) dlazdici, nez je ta prava hotova.
    static let fallbackLevels = 6

    /// Zoom dlazdic pro meritko MapKitu (`zoomScale` = body obrazovky na bod mapy, svet ma 2^28 bodu,
    /// dlazdice 256 bodu): z = 28 - 8 + log2(zoomScale), zaokrouhleno nahoru. MapKit vrstvu kresli s meritkem
    /// zaokrouhlenym nahoru na mocninu dvou (overeno v simulatoru), predkresleni tak trefi stejne dlazdice.
    static func zoom(zoomScale: Double) -> Int {
        guard zoomScale > 0, zoomScale.isFinite else { return 0 }
        return min(max(Int((20 + log2(zoomScale) - 1e-6).rounded(.up)), 0), maxZoom)
    }

    /// Dlazdice, ktere obdelnik zasahuje (hrana obdelniku na hrane dlazdice se nepocita).
    static func tiles(in rect: WorldRect, zoom: Int) -> [TileKey] {
        let n = 1 << zoom
        let tiny = 1e-9
        func index(_ v: Double) -> Int { min(max(Int(floor(v * Double(n))), 0), n - 1) }
        guard rect.maxX > rect.minX, rect.maxY > rect.minY else { return [] }
        var keys: [TileKey] = []
        for y in index(rect.minY)...index(rect.maxY - tiny) {
            for x in index(rect.minX)...index(rect.maxX - tiny) {
                keys.append(TileKey(z: zoom, x: x, y: y))
            }
        }
        return keys
    }
}

/// Fronta kresleni dlazdic: nejnovejsi pozadavek prvni (to, na co se jezdec prave diva), nejvys `maxActive`
/// najednou, stare pozadavky nad `limit` se zahodi. Nepovedena dlazdice se zkusi znovu po case (bez bileho ctverce).
struct TileQueue {
    let limit: Int
    let maxActive: Int
    private(set) var pending: [TileKey] = []
    private(set) var active: Set<TileKey> = []
    private var failures: [TileKey: (count: Int, at: Double)] = [:]

    /// Vlastni init: automaticky by kvuli soukromemu `failures` nebyl videt mimo soubor (starsi Swift v CI).
    init(limit: Int = 64, maxActive: Int = 8) {
        self.limit = limit
        self.maxActive = maxActive
    }

    /// Prvni opakovani po 2 s, pak dvojnasobne az po minutu (bez internetu se nezahlti).
    static func retryDelay(failures: Int) -> Double {
        min(2 * pow(2, Double(max(failures, 1) - 1)), 60)
    }

    /// Pridat pozadavek. False, kdyz uz bezi nebo nedavno selhal a jeste se nema zkouset znovu.
    @discardableResult
    mutating func push(_ key: TileKey, now: Double) -> Bool {
        guard !active.contains(key) else { return false }
        if let failed = failures[key], now - failed.at < Self.retryDelay(failures: failed.count) { return false }
        pending.removeAll { $0 == key }
        pending.append(key)
        if pending.count > limit { pending.removeFirst(pending.count - limit) }
        return true
    }

    /// Dalsi dlazdice ke kresleni, kdyz je volno.
    mutating func next() -> TileKey? {
        guard active.count < maxActive, let key = pending.popLast() else { return nil }
        active.insert(key)
        return key
    }

    /// Dlazdice dokreslena (`ok`), nebo se nepovedla (bez dat). Vrati, za kolik sekund ji zkusit znovu.
    @discardableResult
    mutating func finish(_ key: TileKey, ok: Bool, now: Double) -> Double? {
        active.remove(key)
        if ok {
            failures[key] = nil
            return nil
        }
        let count = (failures[key]?.count ?? 0) + 1
        failures[key] = (count, now)
        return Self.retryDelay(failures: count)
    }
}
