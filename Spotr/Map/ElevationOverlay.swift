import MapKit
import ImageIO
import UIKit

/// Stahovani a mezipamet vyskovych dlazdic Terrarium (AWS Terrain Tiles).
/// Kazda dlazdice se stahne jednou: na disk do mezipameti appky (Caches, system ji muze pri nedostatku
/// mista smazat) a prevedene vysky do pameti. Stejna dlazdice pozadovana vickrat najednou se stahuje jednou.
actor ElevationTileStore {
    static let shared = ElevationTileStore()

    /// Kolik prevedenych dlazdic drzet v pameti (jedna je asi 256 kB).
    private let memoryLimit = 96
    /// Nejvetsi velikost mezipameti na disku, pak se mazou nejstarsi dlazdice.
    private let diskLimit = 150 * 1024 * 1024

    private var memory: [TileKey: ElevationGrid] = [:]
    private var order: [TileKey] = []
    private var running: [TileKey: Task<ElevationGrid?, Never>] = [:]
    private var pruned = false

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.httpMaximumConnectionsPerHost = 6
        return URLSession(configuration: config)
    }()

    private let folder: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let url = caches.appendingPathComponent("ElevationTiles", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    /// Vysky dlazdice (nejvys zoom 15). Bez internetu a bez mezipameti nil.
    func grid(_ key: TileKey) async -> ElevationGrid? {
        if let grid = memory[key] {
            touch(key)
            return grid
        }
        if let task = running[key] { return await task.value }
        let file = folder.appendingPathComponent("\(key.z)-\(key.x)-\(key.y).png")
        let session = session
        let task = Task.detached(priority: .userInitiated) { () -> ElevationGrid? in
            if let data = try? Data(contentsOf: file), let grid = ElevationImage.decode(data) {
                return grid
            }
            guard let (data, response) = try? await session.data(from: Terrarium.url(key)),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let grid = ElevationImage.decode(data) else { return nil }
            try? data.write(to: file, options: .atomic)
            return grid
        }
        running[key] = task
        let grid = await task.value
        running[key] = nil
        if let grid { remember(key, grid) }
        if !pruned {
            pruned = true
            Task.detached(priority: .background) { [folder, diskLimit] in
                ElevationTileStore.prune(folder: folder, limit: diskLimit)
            }
        }
        return grid
    }

    private func remember(_ key: TileKey, _ grid: ElevationGrid) {
        memory[key] = grid
        touch(key)
        while order.count > memoryLimit {
            memory[order.removeFirst()] = nil
        }
    }

    private func touch(_ key: TileKey) {
        order.removeAll { $0 == key }
        order.append(key)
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

    /// Ctvercove vysky na obrazek PNG v barvach skaly.
    static func png(_ values: [Float], side: Int, range: ElevationRange, table: [RGB]) -> Data? {
        let pixels = ElevationColoring.rgba(values, range: range, table: table)
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: side * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return UIImage(cgImage: image).pngData()
    }
}

/// Barevna vyskova vrstva pres Apple mapu. Dlazdice se prebarvuji podle rozsahu vysek ve vyrezu (`range`),
/// ktery nastavuje `ElevationController`. Nad zoomem 15 se zvetsuje vyrez z dlazdice na zoomu 15.
final class ElevationOverlay: MKTileOverlay {
    private let lock = NSLock()
    private var _range: ElevationRange?
    private let table = ElevationScale.table()

    var range: ElevationRange? {
        get { lock.withLock { _range } }
        set { lock.withLock { _range = newValue } }
    }

    init() {
        super.init(urlTemplate: nil)
        tileSize = CGSize(width: Terrarium.tileSize, height: Terrarium.tileSize)
        minimumZ = 0
        maximumZ = 21
        canReplaceMapContent = false
    }

    override func loadTile(at path: MKTileOverlayPath, result: @escaping (Data?, Error?) -> Void) {
        guard let range else {
            result(nil, nil)
            return
        }
        let key = TileKey(z: path.z, x: path.x, y: path.y)
        let source = Terrarium.source(for: key)
        // Na Retina displeji dvojnasobne rozliseni, at jsou prechody barev hladke.
        let side = Terrarium.tileSize * Int(min(max(path.contentScaleFactor, 1), 2).rounded())
        let table = table
        Task.detached(priority: .userInitiated) {
            guard let grid = await ElevationTileStore.shared.grid(source.tile) else {
                result(nil, URLError(.cannotLoadFromNetwork))
                return
            }
            let values = grid.resampled(originX: source.originX, originY: source.originY, size: source.size, output: side)
            result(ElevationImage.png(values, side: side, range: range, table: table), nil)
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

/// Ridi vyskovou vrstvu na mape: po posunu mapy zjisti rozsah vysek ve vyrezu a prebarvi dlazdice.
final class ElevationController {
    let overlay = ElevationOverlay()
    weak var renderer: MKTileOverlayRenderer?
    private var task: Task<Void, Never>?
    private(set) var isOn = false

    /// Pruhlednost barevne vrstvy: ulice a nazvy musi zustat citelne.
    static let alpha: CGFloat = 0.5

    func setOn(_ on: Bool, map: MKMapView, region: MKCoordinateRegion) {
        guard on != isOn else { return }
        isOn = on
        if on {
            regionChanged(region, map: map, delay: 0)
        } else {
            task?.cancel()
            map.removeOverlay(overlay)
            overlay.range = nil
            ElevationLegendModel.shared.range = nil
            ElevationLegendModel.shared.isLoading = false
            ElevationLegendModel.shared.failed = false
        }
    }

    func makeRenderer() -> MKOverlayRenderer {
        let renderer = MKTileOverlayRenderer(tileOverlay: overlay)
        renderer.alpha = Self.alpha
        self.renderer = renderer
        return renderer
    }

    /// Po posunu mapy (s kratkym zpozdenim, at se pri tahani nepocita porad dokola).
    func regionChanged(_ region: MKCoordinateRegion, map: MKMapView, delay: Double = 0.25) {
        guard isOn else { return }
        task?.cancel()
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
            guard let range = ElevationRange.of(ElevationSampling.samples(in: rect, grids: grids, stride: stride)) else {
                legend.failed = grids.isEmpty
                return
            }
            legend.failed = false
            let old = self.overlay.range
            if !map.overlays.contains(where: { $0 === self.overlay }) {
                self.overlay.range = range
                map.addOverlay(self.overlay, level: .aboveRoads)
            } else if let old, old.isClose(to: range) {
                legend.range = old
                return
            } else {
                self.overlay.range = range
                self.renderer?.reloadData()
            }
            legend.range = range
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
