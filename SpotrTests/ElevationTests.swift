import XCTest
import MapKit
@testable import Spotr

/// Vyskova mapa (2026-12-04): Terrarium, barevna skala, rozsah vyrezu, overzoom, 3D bez rozbiti zoomu spotu
/// a prekreslovani bez blikani (kdy prebarvit, dlazdice, fronta s opakovanim).
/// Vsechna data jsou vymyslena.
final class ElevationTests: XCTestCase {
    func testTerrariumMeters() {
        // 0 m je R 128, G 0, B 0.
        XCTAssertEqual(Terrarium.meters(r: 128, g: 0, b: 0), 0)
        // 250,5 m: 32768 + 250 = 33018 = 128 * 256 + 250, B 128 = pul metru.
        XCTAssertEqual(Terrarium.meters(r: 128, g: 250, b: 128), 250.5)
        // Pod morem.
        XCTAssertEqual(Terrarium.meters(r: 127, g: 156, b: 0), -100)
    }

    func testDecodeRGBAndRGBA() {
        // 2 x 1 pixely: 0 m a 300 m (128, 1 * 256 + 44 = 300).
        let rgb: [UInt8] = [128, 0, 0, 129, 44, 0]
        let grid = Terrarium.decode(pixels: rgb, width: 2, height: 1, bytesPerRow: 6, bytesPerPixel: 3)
        XCTAssertEqual(grid?.values, [0, 300])
        let argb: [UInt8] = [255, 128, 0, 0, 255, 129, 44, 0]
        let grid2 = Terrarium.decode(pixels: argb, width: 2, height: 1, bytesPerRow: 8, bytesPerPixel: 4, redOffset: 1)
        XCTAssertEqual(grid2?.values, [0, 300])
        XCTAssertNil(Terrarium.decode(pixels: [1, 2], width: 2, height: 1, bytesPerRow: 6, bytesPerPixel: 3))
    }

    func testURL() {
        XCTAssertEqual(Terrarium.url(TileKey(z: 15, x: 17_697, y: 11_101)).absoluteString,
                       "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/15/17697/11101.png")
    }

    func testOverzoomSource() {
        // Do zoomu 15 primo cela dlazdice.
        let direct = Terrarium.source(for: TileKey(z: 14, x: 5, y: 7))
        XCTAssertEqual(direct.tile, TileKey(z: 14, x: 5, y: 7))
        XCTAssertEqual(direct.size, 256)
        // Zoom 17: ctvrtina nadrazene dlazdice na zoomu 15.
        let over = Terrarium.source(for: TileKey(z: 17, x: 4 * 100 + 3, y: 4 * 200 + 1))
        XCTAssertEqual(over.tile, TileKey(z: 15, x: 100, y: 200))
        XCTAssertEqual(over.size, 64)
        XCTAssertEqual(over.originX, 192)
        XCTAssertEqual(over.originY, 64)
    }

    func testResampleIsSmooth() {
        // 2 x 2: vlevo 0 m, vpravo 100 m. Zvetseni na 4 x 4 jde plynule zleva doprava.
        let grid = ElevationGrid(width: 2, height: 2, values: [0, 100, 0, 100])
        let big = grid.resampled(originX: 0, originY: 0, size: 2, output: 4)
        XCTAssertEqual(big.count, 16)
        let row = Array(big[0..<4])
        XCTAssertEqual(row.first, 0)
        XCTAssertEqual(row.last, 100)
        XCTAssertEqual(row, row.sorted())
        XCTAssertEqual(Array(big[4..<8]), row)
    }

    func testColorScale() {
        XCTAssertEqual(ElevationScale.color(at: 0), ElevationScale.stops.first?.color)
        XCTAssertEqual(ElevationScale.color(at: 1), ElevationScale.stops.last?.color)
        XCTAssertEqual(ElevationScale.color(at: -3), ElevationScale.color(at: 0))
        XCTAssertEqual(ElevationScale.color(at: .nan), ElevationScale.color(at: 0))
        // Nizko modra, uprostred zluta az zelena, nahore cervena.
        let low = ElevationScale.color(at: 0.05), high = ElevationScale.color(at: 0.9), mid = ElevationScale.color(at: 0.55)
        XCTAssertGreaterThan(low.b, low.r)
        XCTAssertGreaterThan(high.r, high.b)
        XCTAssertGreaterThan(mid.g, mid.b)
        XCTAssertEqual(ElevationScale.table(count: 256).count, 256)
        // Body skaly jdou po sobe.
        let ts = ElevationScale.stops.map(\.t)
        XCTAssertEqual(ts, ts.sorted())
    }

    func testRangeFitsVisibleArea() {
        // Praha: reka 177 m, kopce do 389 m a jeden chybny pixel.
        var samples = (0..<1000).map { Float(177 + Double($0) * 212 / 999) }
        samples.append(5000)
        samples.append(-32768)
        let range = ElevationRange.of(samples)!
        XCTAssertEqual(range.low, 177, accuracy: 2)
        XCTAssertEqual(range.high, 389, accuracy: 2)
        XCTAssertEqual(range.position(of: 177), 0, accuracy: 0.01)
        XCTAssertEqual(range.position(of: 500), 1)
        XCTAssertEqual(range.legendValues.count, 3)
    }

    func testRangeOnFlatGroundHasMinimumSpan() {
        let range = ElevationRange.of([200, 201, 202, 200])!
        XCTAssertEqual(range.high - range.low, ElevationRange.minimumSpan, accuracy: 0.001)
        XCTAssertEqual((range.high + range.low) / 2, 201, accuracy: 0.001)
        XCTAssertNil(ElevationRange.of([]))
        XCTAssertNil(ElevationRange.of([.nan, -40_000]))
    }

    // MARK: Bez blikani (FIX 2026-12-04, build 24)

    func testRecolorOnlyOnBigChange() {
        let now = ElevationRange(low: 180, high: 380) // rozsah 200 m, 8 % = 16 m
        // Bez barev: hned.
        XCTAssertEqual(ElevationRange.recolor(current: nil, view: now), now)
        // Posun po Praze: vyrez uvnitr rozsahu nebo kousek venku, barvy zustanou.
        XCTAssertNil(ElevationRange.recolor(current: now, view: ElevationRange(low: 183, high: 377)))
        XCTAssertNil(ElevationRange.recolor(current: now, view: ElevationRange(low: 200, high: 380)))
        XCTAssertNil(ElevationRange.recolor(current: now, view: ElevationRange(low: 170, high: 392)))
        // Vyrez vybocuje vic nez o 8 %: prebarvit.
        XCTAssertNotNil(ElevationRange.recolor(current: now, view: ElevationRange(low: 160, high: 380)))
        XCTAssertNotNil(ElevationRange.recolor(current: now, view: ElevationRange(low: 180, high: 420)))
        // Priblizeni na rovinu: rozsah ve vyrezu pod polovinou, prebarvit (jinak by vsechno bylo jedna barva).
        XCTAssertEqual(ElevationRange.recolor(current: now, view: ElevationRange(low: 200, high: 290)),
                       ElevationRange(low: 200, high: 290))
        XCTAssertNil(ElevationRange.recolor(current: now, view: ElevationRange(low: 200, high: 310)))
    }

    func testTileWorldRectAndAncestor() {
        let key = TileKey(z: 3, x: 5, y: 2)
        XCTAssertEqual(key.worldRect, WorldRect(minX: 5.0 / 8, minY: 2.0 / 8, maxX: 6.0 / 8, maxY: 3.0 / 8))
        XCTAssertEqual(key.ancestor(1), TileKey(z: 2, x: 2, y: 1))
        XCTAssertEqual(key.ancestor(3), TileKey(z: 0, x: 0, y: 0))
        XCTAssertEqual(key.ancestor(9), TileKey(z: 0, x: 0, y: 0))
        XCTAssertEqual(key.ancestor(0), key)
        // Ctyri mensi dlazdice presne pokryji dlazdici.
        XCTAssertEqual(Set(key.children.map { $0.ancestor(1) }), [key])
        XCTAssertEqual(Set(key.children).count, 4)
        // Okoli vyrezu: o pul na kazdou stranu, ne za okraj sveta.
        let wide = WorldRect(minX: 0.4, minY: 0.4, maxX: 0.6, maxY: 0.5).expanded(by: 0.5)
        XCTAssertEqual(wide.minX, 0.3, accuracy: 1e-12)
        XCTAssertEqual(wide.maxY, 0.55, accuracy: 1e-12)
        XCTAssertEqual(WorldRect(minX: 0, minY: 0, maxX: 1, maxY: 1).expanded(by: 0.5), WorldRect(minX: 0, minY: 0, maxX: 1, maxY: 1))
        // Nadrazena dlazdice obsahuje celou dlazdici.
        let parent = key.ancestor(2).worldRect
        XCTAssertLessThanOrEqual(parent.minX, key.worldRect.minX)
        XCTAssertGreaterThanOrEqual(parent.maxY, key.worldRect.maxY)
    }

    func testTilingZoomAndTiles() {
        // Meritko 1 = mapa v plnem rozliseni MapKitu (zoom 20), 2^-5 = zoom 15, maly zoom nedosahne pod 0.
        XCTAssertEqual(ElevationTiling.zoom(zoomScale: pow(2, -5)), 15)
        XCTAssertEqual(ElevationTiling.zoom(zoomScale: pow(2, -8)), 12)
        // Mezi mocninami dvou nahoru, jako MapKit (meritko vyrezu 2^-6,28 kresli jako 2^-6).
        XCTAssertEqual(ElevationTiling.zoom(zoomScale: pow(2, -5) * 1.2), 16)
        XCTAssertEqual(ElevationTiling.zoom(zoomScale: pow(2, -6.281)), 14)
        XCTAssertEqual(ElevationTiling.zoom(zoomScale: pow(2, -7.018)), 13)
        XCTAssertEqual(ElevationTiling.zoom(zoomScale: 1), ElevationTiling.maxZoom)
        XCTAssertEqual(ElevationTiling.zoom(zoomScale: 1e-12), 0)
        XCTAssertEqual(ElevationTiling.zoom(zoomScale: 0), 0)
        // Obdelnik presne na dlazdici: jen ta jedna (ne i sousedni za hranou).
        let key = TileKey(z: 12, x: 2210, y: 1387)
        XCTAssertEqual(ElevationTiling.tiles(in: key.worldRect, zoom: 12), [key])
        // O zoom vys: ctyri dlazdice.
        XCTAssertEqual(ElevationTiling.tiles(in: key.worldRect, zoom: 13).count, 4)
        XCTAssertEqual(ElevationTiling.tiles(in: WorldRect(minX: 0.5, minY: 0.5, maxX: 0.5, maxY: 0.6), zoom: 4), [])
    }

    func testTileQueueNewestFirstAndLimit() {
        var queue = TileQueue(limit: 3, maxActive: 2)
        let a = TileKey(z: 10, x: 1, y: 1), b = TileKey(z: 10, x: 2, y: 1)
        let c = TileKey(z: 10, x: 3, y: 1), d = TileKey(z: 10, x: 4, y: 1)
        for key in [a, b, c, d] { queue.push(key, now: 0) }
        // Nejstarsi (a) se zahodil, nejnovejsi jde prvni.
        XCTAssertEqual(queue.pending, [b, c, d])
        XCTAssertEqual(queue.next(), d)
        XCTAssertEqual(queue.next(), c)
        // Dve bezi, dalsi az po dokonceni.
        XCTAssertNil(queue.next())
        // Bezici dlazdice se znovu nezaradi.
        XCTAssertFalse(queue.push(d, now: 0))
        XCTAssertNil(queue.finish(d, ok: true, now: 1))
        XCTAssertEqual(queue.next(), b)
        // Znovu pozadana dlazdice jde na zacatek.
        queue.push(a, now: 1)
        queue.push(c, now: 1) // c jeste bezi
        XCTAssertEqual(queue.pending, [a])
    }

    func testTileQueueRetriesFailedTileLater() {
        var queue = TileQueue()
        let key = TileKey(z: 14, x: 8848, y: 5550)
        queue.push(key, now: 0)
        XCTAssertEqual(queue.next(), key)
        // Bez internetu: znovu za 2 s, pak 4 s, nejvys minuta.
        XCTAssertEqual(queue.finish(key, ok: false, now: 0), 2)
        XCTAssertFalse(queue.push(key, now: 1))
        XCTAssertTrue(queue.push(key, now: 2.5))
        XCTAssertEqual(queue.next(), key)
        XCTAssertEqual(queue.finish(key, ok: false, now: 3), 4)
        XCTAssertFalse(queue.push(key, now: 6))
        XCTAssertTrue(queue.push(key, now: 7.5))
        XCTAssertEqual(TileQueue.retryDelay(failures: 20), 60)
        // Povedlo se: dalsi pozadavek hned.
        XCTAssertEqual(queue.next(), key)
        XCTAssertNil(queue.finish(key, ok: true, now: 8))
        XCTAssertTrue(queue.push(key, now: 8))
    }

    func testSamplingTilesAndSamples() {
        let rect = WorldRect(minX: 0.5, minY: 0.5, maxX: 0.5 + 1.0 / 1024, maxY: 0.5 + 1.0 / 1024)
        let zoom = ElevationSampling.zoom(for: rect)
        XCTAssertEqual(zoom, 11)
        XCTAssertEqual(ElevationSampling.zoom(for: WorldRect(minX: 0, minY: 0, maxX: 1e-9, maxY: 1e-9)), 15)
        let keys = ElevationSampling.tiles(covering: rect, zoom: zoom)
        XCTAssertEqual(keys.count, 9) // 3 x 3 dlazdice
        // Vzorky jen z bodu ve vyrezu: dlazdice mimo vyrez nic neprida.
        let inside = TileKey(z: 11, x: 1024, y: 1024)
        let outside = TileKey(z: 11, x: 10, y: 10)
        let grid = ElevationGrid(width: 8, height: 8, values: [Float](repeating: 250, count: 64))
        let far = ElevationGrid(width: 8, height: 8, values: [Float](repeating: 999, count: 64))
        let samples = ElevationSampling.samples(in: rect, grids: [inside: grid, outside: far], stride: 2)
        XCTAssertFalse(samples.isEmpty)
        XCTAssertTrue(samples.allSatisfy { $0 == 250 })
    }

    func testColoring() {
        let range = ElevationRange(low: 0, high: 100)
        let table = ElevationScale.table()
        let pixels = ElevationColoring.rgba([0, 100], range: range, table: table)
        XCTAssertEqual(pixels.count, 8)
        XCTAssertEqual(pixels[0], table.first!.r)
        XCTAssertEqual(pixels[6], table.last!.b)
        XCTAssertEqual(pixels[3], 255)
    }

    func testMapStyleRestore() {
        XCTAssertEqual(MapStyle.restore(saved: "elevation", oldAerial: true), .elevation)
        XCTAssertEqual(MapStyle.restore(saved: nil, oldAerial: true), .satellite)
        XCTAssertEqual(MapStyle.restore(saved: "nesmysl", oldAerial: false), .standard)
        XCTAssertFalse(MapStyle.elevation.allows3D)
        XCTAssertTrue(MapStyle.satellite.allows3D)
    }

    func testCompassOnlyWhenTiltedOrRotated() {
        XCTAssertFalse(MapCameraState.showsCompass(pitch: 0, heading: 0))
        XCTAssertFalse(MapCameraState.showsCompass(pitch: 0, heading: 359.5))
        XCTAssertTrue(MapCameraState.showsCompass(pitch: 40, heading: 0))
        XCTAssertTrue(MapCameraState.showsCompass(pitch: 0, heading: 90))
    }

    func testAlmostFlatMapSnapsToFlat() {
        // Pusteno skoro rovne: dosnapovat na plochou.
        XCTAssertTrue(MapCameraState.snapsToFlat(pitch: 5))
        XCTAssertTrue(MapCameraState.snapsToFlat(pitch: 11.5))
        // Uz plocha, nebo opravdu 3D: nechat.
        XCTAssertFalse(MapCameraState.snapsToFlat(pitch: 0))
        XCTAssertFalse(MapCameraState.snapsToFlat(pitch: 0.3))
        XCTAssertFalse(MapCameraState.snapsToFlat(pitch: MapCameraState.snapFlatBelow))
        XCTAssertFalse(MapCameraState.snapsToFlat(pitch: 30))
        XCTAssertFalse(MapCameraState.snapsToFlat(pitch: MapCameraState.tiltPitch))
    }

    func testFlatViewMatchesFlatMap() {
        // Sklopena mapa s meritkem jako plocha 0,03 stupne vysoka: zoom spotu zustane stredni (tecky a ikonky).
        let center = MKMapPoint(CLLocationCoordinate2D(latitude: 50.08, longitude: 14.43))
        let flat = MKCoordinateRegion(center: center.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03))
        let rect = MKMapRect(origin: MKMapPoint(CLLocationCoordinate2D(latitude: 50.095, longitude: 14.415)),
                             size: MKMapSize(width: 0, height: 0))
        let height = MKMapPoint(CLLocationCoordinate2D(latitude: 50.065, longitude: 14.43)).y - rect.origin.y
        let size = CGSize(width: 400, height: 800)
        let region = FlatView.region(center: center, size: size, mapPointsPerPoint: height / 800)
        XCTAssertEqual(region.span.latitudeDelta, flat.span.latitudeDelta, accuracy: 0.001)
        XCTAssertEqual(region.center.latitude, 50.08, accuracy: 0.001)
        XCTAssertEqual(MapZoomLevel(region: region), .mid)
    }
}
