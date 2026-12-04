import MapKit
import ImageIO
import UIKit

/// Stahovani a mezipamet vyskovych dlazdic Terrarium (AWS Terrain Tiles).
/// Kazda dlazdice se stahne jednou: na disk do mezipameti appky (Caches/ElevationTiles, system ji muze pri
/// nedostatku mista smazat) a prevedene vysky do pameti (NSCache, pri nedostatku pameti se sama zmensi).
/// Stejna dlazdice pozadovana vickrat najednou se stahuje jednou.
actor ElevationTileStore {
    static let shared = ElevationTileStore()

    /// Nejvetsi velikost mezipameti na disku, pak se mazou nejstarsi dlazdice.
    private let diskLimit = 150 * 1024 * 1024

    /// Prevedene vysky v pameti (jedna dlazdice asi 256 kB, nejvys asi 40 MB).
    private let memory: NSCache<NSString, GridBox> = {
        let cache = NSCache<NSString, GridBox>()
        cache.countLimit = 160
        return cache
    }()
    private var running: [TileKey: Task<ElevationGrid?, Never>] = [:]
    private var pruned = false

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.httpMaximumConnectionsPerHost = 6
        return URLSession(configuration: config)
    }()

    private let folder: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let url = caches.appendingPathComponent("ElevationTiles", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    private final class GridBox {
        let grid: ElevationGrid
        init(_ grid: ElevationGrid) { self.grid = grid }
    }

    private nonisolated static func name(_ key: TileKey) -> NSString { "\(key.z)-\(key.x)-\(key.y)" as NSString }

    /// Vysky dlazdice (nejvys zoom 15): z pameti, z disku, nebo ze site. Bez internetu a bez mezipameti nil.
    func grid(_ key: TileKey) async -> ElevationGrid? {
        await load(key, network: true)
    }

    /// Vysky dlazdice jen z pameti nebo z disku, bez site (rychle predkresleni pri prebarveni).
    func cachedGrid(_ key: TileKey) async -> ElevationGrid? {
        await load(key, network: false)
    }

    private func load(_ key: TileKey, network: Bool) async -> ElevationGrid? {
        if let box = memory.object(forKey: Self.name(key)) { return box.grid }
        if let task = running[key] { return network ? await task.value : nil }
        let file = folder.appendingPathComponent("\(Self.name(key)).png")
        let session = session
        let task = Task.detached(priority: .userInitiated) { () -> ElevationGrid? in
            if let data = try? Data(contentsOf: file), let grid = ElevationImage.decode(data) {
                return grid
            }
            guard network,
                  let (data, response) = try? await session.data(from: Terrarium.url(key)),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let grid = ElevationImage.decode(data) else { return nil }
            try? data.write(to: file, options: .atomic)
            return grid
        }
        running[key] = task
        let grid = await task.value
        running[key] = nil
        if let grid { memory.setObject(GridBox(grid), forKey: Self.name(key)) }
        if !pruned {
            pruned = true
            Task.detached(priority: .background) { [folder, diskLimit] in
                ElevationTileStore.prune(folder: folder, limit: diskLimit)
            }
        }
        return grid
    }

    /// Smaze nejstarsi dlazdice, kdyz je mezipamet na disku vetsi nez limit (jednou za spusteni).
    private nonisolated static func prune(folder: URL, limit: Int) {
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey]
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys) else { return }
        let info = files.compactMap { url -> (URL, Int, Date)? in
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return nil }
            return (url, values.fileSize ?? 0, values.contentModificationDate ?? .distantPast)
        }
        var total = info.reduce(0) { $0 + $1.1 }
        guard total > limit else { return }
        for (url, size, _) in info.sorted(by: { $0.2 < $1.2 }) where total > limit * 3 / 4 {
            try? FileManager.default.removeItem(at: url)
            total -= size
        }
    }
}

/// Prevod obrazku: PNG Terrarium na vysky a vysky na barevny obrazek.
enum ElevationImage {
    /// PNG dlazdice na vysky. Pixely se ctou presne, bez prevodu barev (jinak by se vysky posunuly).
    static func decode(_ data: Data) -> ElevationGrid? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let width = image.width, height = image.height
        if image.bitsPerComponent == 8, image.bitsPerPixel == 24 || image.bitsPerPixel == 32,
           let raw = image.dataProvider?.data as Data? {
            let alpha = image.alphaInfo
            let byteOrder = image.bitmapInfo.intersection(.byteOrderMask)
            let defaultOrder = byteOrder.rawValue == 0 || byteOrder == .byteOrder32Big
            if defaultOrder {
                let first = alpha == .first || alpha == .premultipliedFirst || alpha == .noneSkipFirst
                return Terrarium.decode(pixels: [UInt8](raw), width: width, height: height,
                                        bytesPerRow: image.bytesPerRow, bytesPerPixel: image.bitsPerPixel / 8,
                                        redOffset: image.bitsPerPixel == 32 && first ? 1 : 0)
            }
        }
        // Jiny format: prekreslit do RGBA bez spravy barev (stejne cisla jako v souboru).
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = image.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB),
                  space.model == .rgb,
                  let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: bytesPerRow, space: space,
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        return Terrarium.decode(pixels: pixels, width: width, height: height, bytesPerRow: bytesPerRow, bytesPerPixel: 4)
    }

    /// Ctvercove vysky na obrazek v barvach skaly (bez PNG, rovnou na kresleni).
    static func image(_ values: [Float], side: Int, range: ElevationRange, table: [RGB]) -> UIImage? {
        let pixels = ElevationColoring.rgba(values, range: range, table: table)
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return UIImage(cgImage: image)
    }

    /// Nakreslena dlazdice mapy (i zvetseny kus dlazdice na zoomu 15) s danym rozsahem barev.
    static func tile(_ key: TileKey, grid: ElevationGrid, range: ElevationRange, table: [RGB]) -> UIImage? {
        let source = Terrarium.source(for: key)
        let side = ElevationTiling.imageSide
        let values = grid.resampled(originX: source.originX, originY: source.originY, size: source.size, output: side)
        return image(values, side: side, range: range, table: table)
    }
}

/// Barevna vyskova vrstva pres Apple mapu. Dlazdice se barvi podle rozsahu vysek ve vyrezu (`range`), ktery
/// nastavuje `ElevationController`. Kresli je `ElevationRenderer` z pameti nakreslenych dlazdic: dokud neni nova
/// dlazdice hotova, zustava videt stara (i se starymi barvami) nebo zvetseny kus nadrazene, mapa tedy neblika.
final class ElevationOverlay: NSObject, MKOverlay, @unchecked Sendable {
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: 0, longitude: 0) }
    var boundingMapRect: MKMapRect { .world }

    weak var renderer: MKOverlayRenderer?

    private let lock = NSLock()
    private var _range: ElevationRange?
    /// Cislo rozsahu barev, zvysi se pri kazdem prebarveni. Dlazdice s jinym cislem ma stare barvy.
    private var _rangeID = 0
    private var queue = TileQueue()
    private let table = ElevationScale.table()

    /// Nakreslene dlazdice (jedna 256 kB, nejvys 64 MB, pri nedostatku pameti se cache sama zmensi).
    private let images: NSCache<NSString, TileImage> = {
        let cache = NSCache<NSString, TileImage>()
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    final class TileImage {
        let image: UIImage
        let rangeID: Int
        init(image: UIImage, rangeID: Int) {
            self.image = image
            self.rangeID = rangeID
        }
    }

    var range: ElevationRange? { lock.withLock { _range } }
    var rangeID: Int { lock.withLock { _rangeID } }

    func image(for key: TileKey) -> TileImage? {
        images.object(forKey: Self.name(key))
    }

    /// Prebarvit: novy rozsah naraz s predem nakreslenymi dlazdicemi ve vyrezu.
    func apply(_ range: ElevationRange?, prepared: [TileKey: UIImage]) {
        let id = lock.withLock {
            _range = range
            _rangeID += 1
            return _rangeID
        }
        for (key, image) in prepared { remember(key, image, id: id) }
    }

    /// Nakreslit dlazdice s novym rozsahem jen z vysek v pameti nebo na disku (bez site, at je to rychle).
    func prepare(_ keys: [TileKey], range: ElevationRange) async -> [TileKey: UIImage] {
        let table = table
        return await withTaskGroup(of: (TileKey, UIImage?).self) { group in
            for key in keys {
                group.addTask(priority: .userInitiated) {
                    guard let grid = await ElevationTileStore.shared.cachedGrid(Terrarium.source(for: key).tile) else {
                        return (key, nil)
                    }
                    return (key, ElevationImage.tile(key, grid: grid, range: range, table: table))
                }
            }
            var result: [TileKey: UIImage] = [:]
            for await (key, image) in group { if let image { result[key] = image } }
            return result
        }
    }

    /// Dlazdice chybi nebo ma stare barvy: zaradit do fronty (nejnovejsi pozadavek jde prvni).
    func request(_ key: TileKey) {
        let added = lock.withLock { queue.push(key, now: CFAbsoluteTimeGetCurrent()) }
        if added { pump() }
    }

    private func pump() {
        while let key = lock.withLock({ queue.next() }) {
            Task.detached(priority: .userInitiated) { [weak self] in await self?.load(key) }
        }
    }

    private func load(_ key: TileKey) async {
        let grid = await ElevationTileStore.shared.grid(Terrarium.source(for: key).tile)
        let (range, id) = lock.withLock { (_range, _rangeID) }
        var ok = false
        if let grid, let range, let image = ElevationImage.tile(key, grid: grid, range: range, table: table) {
            remember(key, image, id: id)
            ok = true
            redraw(key)
        }
        let retry = lock.withLock { queue.finish(key, ok: ok, now: CFAbsoluteTimeGetCurrent()) }
        if let retry {
            // Bez dat (sit, chyba): po case znovu prekreslit, kresleni si dlazdici vyzada znovu. Zadny bily ctverec.
            DispatchQueue.main.asyncAfter(deadline: .now() + retry) { [weak self] in self?.redraw(key) }
        }
        pump()
    }

    private func remember(_ key: TileKey, _ image: UIImage, id: Int) {
        let side = ElevationTiling.imageSide
        images.setObject(TileImage(image: image, rangeID: id), forKey: Self.name(key), cost: side * side * 4)
    }

    private func redraw(_ key: TileKey) {
        DispatchQueue.main.async { [weak self] in
            self?.renderer?.setNeedsDisplay(Self.mapRect(key))
        }
    }

    private static func name(_ key: TileKey) -> NSString { "\(key.z)/\(key.x)/\(key.y)" as NSString }

    /// Dlazdice v bodech mapy MapKitu.
    static func mapRect(_ key: TileKey) -> MKMapRect {
        let world = MKMapSize.world.width
        let r = key.worldRect
        return MKMapRect(x: r.minX * world, y: r.minY * world, width: r.width * world, height: (r.maxY - r.minY) * world)
    }

    /// Obdelnik MapKitu ve svete 0 az 1.
    static func worldRect(_ mapRect: MKMapRect) -> WorldRect {
        let world = MKMapSize.world.width
        return WorldRect(minX: mapRect.minX / world, minY: mapRect.minY / world,
                         maxX: mapRect.maxX / world, maxY: mapRect.maxY / world)
    }
}

/// Kresli vyskovou vrstvu po dlazdicich. MapKit vola `draw` na pozadi a drzi nakreslene, dokud nove neni hotove.
final class ElevationRenderer: MKOverlayRenderer {
    override func draw(_ mapRect: MKMapRect, zoomScale: MKZoomScale, in context: CGContext) {
        guard let layer = overlay as? ElevationOverlay else { return }
        let zoom = ElevationTiling.zoom(zoomScale: zoomScale)
        let id = layer.rangeID
        // Presah o bod obrazovky, at mezi dlazdicemi nejsou tenke svetle cary.
        let bleed = 1 / Double(zoomScale)
        context.interpolationQuality = .medium
        UIGraphicsPushContext(context)
        defer { UIGraphicsPopContext() }
        for key in ElevationTiling.tiles(in: ElevationOverlay.worldRect(mapRect), zoom: zoom) {
            let area = rect(for: ElevationOverlay.mapRect(key)).insetBy(dx: -bleed, dy: -bleed)
            if let tile = layer.image(for: key) {
                tile.image.draw(in: area)
                if tile.rangeID != id { layer.request(key) }
                continue
            }
            layer.request(key)
            // Nez bude hotova: zvetseny kus nejblizsi nadrazene dlazdice, kterou uz mame.
            var covered = false
            for levels in Swift.stride(from: 1, through: min(ElevationTiling.fallbackLevels, key.z), by: 1) {
                let parent = key.ancestor(levels)
                guard let tile = layer.image(for: parent) else { continue }
                context.saveGState()
                context.clip(to: area)
                tile.image.draw(in: rect(for: ElevationOverlay.mapRect(parent)))
                context.restoreGState()
                covered = true
                break
            }
            // Po oddaleni: ctyri mensi dlazdice, pokud uz jsou nakreslene.
            if !covered, key.z < ElevationTiling.maxZoom {
                for child in key.children {
                    guard let tile = layer.image(for: child) else { continue }
                    tile.image.draw(in: rect(for: ElevationOverlay.mapRect(child)).insetBy(dx: -bleed, dy: -bleed))
                    covered = true
                }
            }
            // Nic neni: hrubou dlazdici o 2 zoomy niz (jedna misto 16) si vyzadat jako prvni.
            if !covered, key.z >= 2 { layer.request(key.ancestor(2)) }
        }
    }
}

/// Stav vyskove mapy pro legendu (rozsah ve vyrezu, nacitani, chyba).
@Observable
final class ElevationLegendModel {
    static let shared = ElevationLegendModel()
    var range: ElevationRange?
    var isLoading = false
    /// Data se nepodarilo stahnout (bez internetu).
    var failed = false
}

/// Ridi vyskovou vrstvu na mape: po dokonceni pohybu zjisti rozsah vysek ve vyrezu a jen pri vyrazne zmene
/// (`ElevationRange.recolor`) prebarvi. Nove barvy se nejdriv nakresli z pameti a pak se prepnou naraz.
final class ElevationController {
    let overlay = ElevationOverlay()
    private var task: Task<Void, Never>?
    private var prefetch: Task<Void, Never>?
    private(set) var isOn = false

    /// Pruhlednost barevne vrstvy: ulice a nazvy musi zustat citelne.
    static let alpha: CGFloat = 0.5
    /// Jak dlouho po dokonceni pohybu pockat, nez se zjisti rozsah vysek (dalsi pohyb to zrusi).
    static let settleDelay = 0.4

    func setOn(_ on: Bool, map: MKMapView, region: MKCoordinateRegion) {
        guard on != isOn else { return }
        isOn = on
        if on {
            regionChanged(region, map: map, delay: 0)
        } else {
            task?.cancel()
            prefetch?.cancel()
            map.removeOverlay(overlay)
            overlay.apply(nil, prepared: [:])
            ElevationLegendModel.shared.range = nil
            ElevationLegendModel.shared.isLoading = false
            ElevationLegendModel.shared.failed = false
        }
    }

    func makeRenderer() -> MKOverlayRenderer {
        let renderer = ElevationRenderer(overlay: overlay)
        renderer.alpha = Self.alpha
        overlay.renderer = renderer
        return renderer
    }

    /// Po dokonceni pohybu mapy (s kratkym zpozdenim, at se pri dalsim pohybu nepocita porad dokola).
    func regionChanged(_ region: MKCoordinateRegion, map: MKMapView, delay: Double = ElevationController.settleDelay) {
        guard isOn else { return }
        task?.cancel()
        prefetch?.cancel()
        let rect = Self.worldRect(region)
        task = Task { @MainActor [weak self, weak map] in
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled else { return }
            let legend = ElevationLegendModel.shared
            legend.isLoading = true
            let zoom = ElevationSampling.zoom(for: rect)
            let keys = ElevationSampling.tiles(covering: rect, zoom: zoom)
            let grids = await withTaskGroup(of: (TileKey, ElevationGrid?).self) { group in
                for key in keys { group.addTask { (key, await ElevationTileStore.shared.grid(key)) } }
                var all: [TileKey: ElevationGrid] = [:]
                for await (key, grid) in group { if let grid { all[key] = grid } }
                return all
            }
            guard !Task.isCancelled, let self, let map, self.isOn else { return }
            legend.isLoading = false
            let stride = max(1, Int((Double(keys.count) * 65_536 / 40_000).squareRoot()))
            guard let view = ElevationRange.of(ElevationSampling.samples(in: rect, grids: grids, stride: stride)) else {
                legend.failed = grids.isEmpty
                return
            }
            legend.failed = false
            let onMap = map.overlays.contains { $0 === self.overlay }
            let visible = ElevationOverlay.worldRect(map.visibleMapRect)
            let tileZoom = ElevationTiling.zoom(zoomScale: Double(map.bounds.width) / map.visibleMapRect.width)
            self.prefetch = Task.detached(priority: .utility) { await Self.prefetch(around: visible, zoom: tileZoom) }
            guard let range = ElevationRange.recolor(current: onMap ? self.overlay.range : nil, view: view) else {
                legend.range = self.overlay.range
                return
            }
            // Dlazdice ve vyrezu nakreslit s novymi barvami predem, pak prepnout naraz (bez prazdne mapy).
            let tiles = ElevationTiling.tiles(in: visible, zoom: tileZoom)
            let prepared = await self.overlay.prepare(tiles, range: range)
            guard !Task.isCancelled, self.isOn else { return }
            self.overlay.apply(range, prepared: prepared)
            if onMap {
                self.overlay.renderer?.setNeedsDisplay()
            } else {
                map.addOverlay(self.overlay, level: .aboveRoads)
            }
            legend.range = range
        }
    }

    /// Po zastaveni mapy stahnout vysky okoli (pul obrazovky na kazdou stranu), at je dalsi posun hned barevny.
    /// Dve dlazdice najednou, at prednacteni nebrzdi to, na co se jezdec diva. Dalsi pohyb ho zrusi.
    private static func prefetch(around rect: WorldRect, zoom: Int) async {
        let sources = ElevationTiling.tiles(in: rect.expanded(by: 0.5), zoom: zoom).map { Terrarium.source(for: $0).tile }
        var seen = Set<TileKey>()
        let keys = sources.filter { seen.insert($0).inserted }
        for start in Swift.stride(from: 0, to: keys.count, by: 2) {
            guard !Task.isCancelled else { return }
            await withTaskGroup(of: Void.self) { group in
                for key in keys[start..<min(start + 2, keys.count)] {
                    group.addTask { _ = await ElevationTileStore.shared.grid(key) }
                }
            }
        }
    }

    /// Vyrez mapy v jednotkach sveta 0 az 1.
    static func worldRect(_ region: MKCoordinateRegion) -> WorldRect {
        let world = MKMapSize.world
        let topLeft = MKMapPoint(CLLocationCoordinate2D(
            latitude: min(region.center.latitude + region.span.latitudeDelta / 2, 85),
            longitude: max(region.center.longitude - region.span.longitudeDelta / 2, -180)))
        let bottomRight = MKMapPoint(CLLocationCoordinate2D(
            latitude: max(region.center.latitude - region.span.latitudeDelta / 2, -85),
            longitude: min(region.center.longitude + region.span.longitudeDelta / 2, 180)))
        return WorldRect(minX: topLeft.x / world.width, minY: topLeft.y / world.height,
                         maxX: bottomRight.x / world.width, maxY: bottomRight.y / world.height)
    }
}
