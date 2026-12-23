import XCTest
@testable import Spotr

/// Testy importu na malych vymyslenych souborech v `Fixtures/`.
final class ImportTests: XCTestCase {
    private func fixture(_ name: String) throws -> Data {
        let bundle = Bundle(for: Self.self)
        let parts = name.split(separator: ".", maxSplits: 1).map(String.init)
        let url = try XCTUnwrap(bundle.url(forResource: parts[0], withExtension: parts[1]), "chybi \(name)")
        return try Data(contentsOf: url)
    }

    private func parse(_ name: String) throws -> ImportBatch {
        try ImportParser.parse(try fixture(name), filename: name)
    }

    // MARK: KML

    func testMyMapsKML() throws {
        let batch = try parse("mymaps.kml")
        XCTAssertEqual(batch.format, .kml)
        XCTAssertEqual(batch.title, "Testovací mapa")
        // 5 bodu (vcetne plochy prevedene na bod), cara se preskoci
        XCTAssertEqual(batch.places.count, 5)
        XCTAssertEqual(batch.skipped, 1)

        let rail = try XCTUnwrap(batch.places.first { $0.name.hasPrefix("Zábradlí") })
        XCTAssertEqual(rail.latitude, 50.0801, accuracy: 1e-6)
        XCTAssertEqual(rail.longitude, 14.4101, accuracy: 1e-6)
        XCTAssertEqual(rail.layer, "Raily")
        XCTAssertEqual(rail.colorHex, "E65100")
        XCTAssertEqual(rail.note, "Hladký dopad & dobrý nájezd\nJezdit ráno\nPovrch: dlažba")
        // Stejna fotka v popisu i v gx_media_links se nezdvoji
        XCTAssertEqual(rail.photoURLs.map(\.absoluteString), ["https://example.com/photos/rail1.jpg", "https://example.com/photos/rail2.jpg"])

        let box = try XCTUnwrap(batch.places.first { $0.name == "Mramorová bedna" })
        XCTAssertEqual(box.layer, "Bedny")
        XCTAssertEqual(box.colorHex, "0288D1")

        let area = try XCTUnwrap(batch.places.first { $0.name == "Plac" })
        XCTAssertEqual(area.latitude, 50.11, accuracy: 1e-6)
        XCTAssertEqual(area.longitude, 14.41, accuracy: 1e-6)

        let custom = try XCTUnwrap(batch.places.first { $0.name == "Vlastní styl" })
        XCTAssertEqual(custom.colorHex, "00FF00")
    }

    func testKMLColor() {
        XCTAssertEqual(KMLParser.rgb(fromKML: "ff646000"), "006064")
        XCTAssertEqual(KMLParser.rgb(fromKML: "nonsense"), nil)
    }

    // MARK: KMZ

    func testKMZWithEmbeddedPhoto() throws {
        let data = try fixture("photos.kmz")
        XCTAssertTrue(ZipReader.isZip(data))
        let entries = ZipReader.entries(data)
        XCTAssertEqual(Set(entries.keys), ["doc.kml", "images/icon-1.png", "images/spot 1.png"])

        let batch = try ImportParser.parse(data, filename: "photos.kmz")
        XCTAssertEqual(batch.format, .kmz)
        XCTAssertEqual(batch.title, "KMZ s fotkou")
        XCTAssertEqual(batch.places.count, 2)
        let withPhoto = try XCTUnwrap(batch.places.first { $0.name == "Spot s fotkou" })
        XCTAssertEqual(withPhoto.embeddedPhotos, ["images/spot%201.png"])
        XCTAssertEqual(withPhoto.colorHex, "E8413A")
        XCTAssertEqual(withPhoto.note, "Fotka je v souboru")
        // V archivu zustane jen fotka spotu, ne ikonka stylu
        XCTAssertEqual(batch.archive.count, 1)
        let png = try XCTUnwrap(batch.embeddedData("images/spot%201.png"))
        XCTAssertTrue(png.starts(with: [0x89, 0x50, 0x4E, 0x47]))
    }

    // MARK: GPX

    func testGPX() throws {
        let batch = try parse("spots.gpx")
        XCTAssertEqual(batch.format, .gpx)
        XCTAssertEqual(batch.title, "Testovací GPX")
        XCTAssertEqual(batch.places.map(\.name), ["Brno downrail", "Bank u řeky"])
        XCTAssertEqual(batch.skipped, 1)
        XCTAssertEqual(batch.places[0].typeHint, "rail")
        XCTAssertEqual(batch.places[0].note, "Osm schodů a zábradlí")
        XCTAssertEqual(batch.places[1].note, "Večer osvětlené")
    }

    // MARK: GeoJSON

    func testGeoJSON() throws {
        let batch = try parse("spots.geojson")
        XCTAssertEqual(batch.format, .geojson)
        XCTAssertEqual(batch.title, "Testovací GeoJSON")
        XCTAssertEqual(batch.places.count, 3)
        XCTAssertEqual(batch.skipped, 1)
        let gap = batch.places[0]
        XCTAssertEqual(gap.name, "Gap přes schody")
        XCTAssertEqual(gap.latitude, 50.0301, accuracy: 1e-6)
        XCTAssertEqual(gap.longitude, 14.5001, accuracy: 1e-6)
        XCTAssertEqual(gap.colorHex, "E8413A")
        XCTAssertEqual(gap.layer, "Gapy")
        let takeout = try XCTUnwrap(batch.places.first { $0.name == "Takeout místo" })
        XCTAssertEqual(takeout.latitude, 50.0401, accuracy: 1e-6)
        XCTAssertEqual(takeout.longitude, 14.5101, accuracy: 1e-6)
    }

    // MARK: CSV

    func testCzechExcelCSV() throws {
        let batch = try parse("spots-cz.csv")
        XCTAssertEqual(batch.format, .csv)
        XCTAssertEqual(batch.places.count, 2)
        XCTAssertEqual(batch.skipped, 1)
        let first = batch.places[0]
        XCTAssertEqual(first.name, "Schody, Žižkov")
        XCTAssertEqual(first.note, "Dva řádky\npopisu")
        XCTAssertEqual(first.latitude, 50.0871, accuracy: 1e-6)
        XCTAssertEqual(first.longitude, 14.4512, accuracy: 1e-6)
        XCTAssertEqual(first.layer, "Schody")
    }

    func testCSVCoordinateColumnAndURL() throws {
        let batch = try parse("coords.csv")
        XCTAssertEqual(batch.places.map(\.name), ["Spot A", "Spot B", "Spot C"])
        XCTAssertEqual(batch.places[0].latitude, 50.0811, accuracy: 1e-6)
        XCTAssertEqual(batch.places[1].longitude, 14.4222, accuracy: 1e-6)
        XCTAssertEqual(batch.places[2].latitude, 50.0833, accuracy: 1e-6)
        XCTAssertEqual(batch.places[2].longitude, 14.4233, accuracy: 1e-6)
    }

    func testCSVWithoutHeader() throws {
        let csv = "50.1011,14.4011,Bez hlavicky\n50.1022,14.4022,Druhy\n"
        let batch = try ImportParser.parse(Data(csv.utf8), filename: "a.csv")
        XCTAssertEqual(batch.places.count, 2)
        XCTAssertEqual(batch.places[0].latitude, 50.1011, accuracy: 1e-6)
        XCTAssertEqual(batch.places[0].longitude, 14.4011, accuracy: 1e-6)
    }

    func testTakeoutCSVWithoutCoordinates() throws {
        XCTAssertThrowsError(try parse("takeout.csv")) { error in
            guard case ImportError.noCoordinates = error else { return XCTFail("cekal jsem noCoordinates, prislo \(error)") }
        }
    }

    func testUnknownFile() {
        XCTAssertThrowsError(try ImportParser.parse(Data("<html><body>nic</body></html>".utf8), filename: "x.html"))
    }

    // MARK: Odkazy

    func testLinkClassification() throws {
        let viewer = try XCTUnwrap(LinkImporter.firstURL(in: "Moje mapa https://www.google.com/maps/d/viewer?mid=ABC123_x&ll=50,14&z=12"))
        XCTAssertEqual(LinkImporter.classify(viewer), .myMaps("ABC123_x"))
        let edit = try XCTUnwrap(URL(string: "https://www.google.com/maps/d/u/0/edit?mid=XYZ&usp=sharing"))
        XCTAssertEqual(LinkImporter.classify(edit), .myMaps("XYZ"))
        let short = try XCTUnwrap(URL(string: "https://maps.app.goo.gl/abcdEFGH"))
        XCTAssertEqual(LinkImporter.classify(short), .shortLink(short))
        let list = try XCTUnwrap(URL(string: "https://www.google.com/maps/placelists/list/AbCdEfGh123?g_ep=x"))
        XCTAssertEqual(LinkImporter.classify(list), .googleList("AbCdEfGh123"))
        XCTAssertNil(LinkImporter.classify(try XCTUnwrap(URL(string: "https://example.com/maps/d/viewer?mid=1"))))
        XCTAssertEqual(LinkImporter.myMapsExportURL(mid: "XYZ").absoluteString, "https://www.google.com/maps/d/kml?mid=XYZ")
    }

    func testGoogleListParsing() throws {
        let result = try XCTUnwrap(GoogleSavedList.parse(try fixture("google-list.json")))
        XCTAssertEqual(result.title, "Moje spoty")
        // Pripnuty spendlik dostane nazev z poznamky, souradnice ani "Dropped pin" nazev nejsou.
        // Jen adresa dostane nazev ze zacatku poznamky, skutecny nazev zustava. Poznamka je vzdy popis.
        XCTAssertEqual(result.places.map(\.name), ["Rail u parku", "Schody u řeky", "Steep bank gap", "", "", "Nice stairsets", "Testovací altán"])
        XCTAssertEqual(result.places[5].note, "nice stairsets, ledges, wallrides, instant bust")
        XCTAssertEqual(result.places[6].note, "bank to wall, ledges")
        XCTAssertEqual(TypeGuess.types(for: result.places[6].typeHint), [.boxFlat, .wallride, .bank])
        XCTAssertEqual(result.places[0].latitude, 50.0911, accuracy: 1e-6)
        XCTAssertEqual(result.places[0].note, "Krátký rail")
        XCTAssertEqual(result.places[2].note, "")
        XCTAssertEqual(Set(TypeGuess.types(for: result.places[2].typeHint)), [.gap, .bank])
        XCTAssertTrue(GoogleSavedList.isPlaceholder("50°06'22.0\"N 14°27'34.4\"E"))
        XCTAssertFalse(GoogleSavedList.isPlaceholder("Gogolův altář"))
        XCTAssertTrue(GoogleSavedList.isAddress("Na Pastvinách 252/4"))
        XCTAssertTrue(GoogleSavedList.isAddress("Praha 10"))
        XCTAssertFalse(GoogleSavedList.isAddress("Gogolův altář"))
        XCTAssertEqual(GoogleSavedList.shortName(from: "old racing starting point, concrete bank"), "Old racing starting point")
        XCTAssertEqual(GoogleSavedList.shortName(from: "wodden bank/wallride on a cycling route next to the big old bridge"), "Wodden bank/wallride on a cycling…")
    }

    func testBustGuess() {
        XCTAssertEqual(BustGuess.level(for: "crazy wallride sculpture, instant bust"), .instant)
        XCTAssertEqual(BustGuess.level(for: "Vyhazují hned"), .instant)
        XCTAssertEqual(BustGuess.level(for: "chill spot, no bust"), .chill)
        XCTAssertEqual(BustGuess.level(for: "Security on weekdays"), .sometimes)
        XCTAssertNil(BustGuess.level(for: "big wide stairset with a square rail"))
        XCTAssertEqual(BustGuess.level(for: "Guards kick you out after 10 minutes"), .sometimes)
        XCTAssertEqual(BustGuess.level(for: "you get kicked out instantly"), .instant)
        XCTAssertEqual(BustGuess.level(for: "never kicked out here"), .chill)
        XCTAssertEqual(BustGuess.level(for: "Občas vyhazuje ochranka"), .sometimes)
        XCTAssertNil(BustGuess.level(for: "guard rail along the road"))
    }

    func testSkateparks() throws {
        XCTAssertTrue(SkateparkGuess.isSkatepark(text: "Smíchov skatepark"))
        XCTAssertTrue(SkateparkGuess.isSkatepark(text: "skatepark Kobylisy"))
        XCTAssertTrue(SkateparkGuess.isSkatepark(text: "Skejtpark u školy"))
        XCTAssertTrue(SkateparkGuess.isSkatepark(text: "Old skate park"))
        XCTAssertTrue(SkateparkGuess.isSkatepark(text: "Plechová hala"))
        XCTAssertTrue(SkateparkGuess.isSkatepark(text: "DIY park pod mostem"))
        XCTAssertTrue(SkateparkGuess.isSkatepark(text: "Indoor"))
        // Street spot kousek od parku neni park.
        XCTAssertFalse(SkateparkGuess.isSkatepark(text: "concrete bank next to skatepark"))
        XCTAssertFalse(SkateparkGuess.isSkatepark(text: "Ledge u skateparku"))
        XCTAssertFalse(SkateparkGuess.isSkatepark(text: "Rail u parku"))
        XCTAssertFalse(SkateparkGuess.isSkatepark(text: "Hubba 8 stairs"))

        // Skupina skoro cela ze skateparku dostane vychozi "Neimportovat", street skupina ne.
        func place(_ name: String, _ color: String) -> ImportedPlace {
            ImportedPlace(name: name, latitude: 50.08, longitude: 14.42, layer: "Spots", colorHex: color)
        }
        let places = [
            place("Smíchov skatepark", "FFD600"), place("Braník skatepark", "FFD600"), place("Vysoplaza", "FFD600"),
            place("Hubba 8 stairs", "006064"), place("Ledge u skateparku", "006064"), place("Kobylisy skatepark", "006064"),
        ]
        let parks = Set(places.filter(SkateparkGuess.isSkatepark).map(\.id))
        XCTAssertEqual(parks.count, 3)
        XCTAssertEqual(SkateparkGuess.groupsToSkip(places, skateparks: parks), ["Spots|FFD600"])
        // Jedna skupina = cely soubor, ten se nevypina.
        XCTAssertEqual(SkateparkGuess.groupsToSkip(Array(places.prefix(3)), skateparks: parks), [])
    }

    func testCoordinateInText() throws {
        let a = try XCTUnwrap(ImportText.coordinate(in: "https://www.google.com/maps/place/X/@50.1,14.2,17z/data=!3d50.0812!4d14.4213"))
        XCTAssertEqual(a.lat, 50.0812, accuracy: 1e-6)
        XCTAssertEqual(a.lon, 14.4213, accuracy: 1e-6)
        let b = try XCTUnwrap(ImportText.coordinate(in: "50,0871; 14,4512"))
        XCTAssertEqual(b.lon, 14.4512, accuracy: 1e-6)
        XCTAssertNil(ImportText.coordinate(in: "nic"))
    }

    // MARK: Typy a duplicity

    /// Typ vrstvy podle jejiho jmena (od 1.0.1): misto Random jib rovnou rail, ledge..., jinak Podle jmena (nil).
    func testLayerTypeGuess() {
        XCTAssertEqual(LayerType.guess(layer: "Rails"), .railFlat)
        XCTAssertEqual(LayerType.guess(layer: "Raily"), .railFlat)
        XCTAssertEqual(LayerType.guess(layer: "Ledges"), .boxFlat)
        XCTAssertEqual(LayerType.guess(layer: "Bedny"), .boxFlat)
        XCTAssertEqual(LayerType.guess(layer: "Transitions"), .quarter)
        XCTAssertEqual(LayerType.guess(layer: "Banks"), .bank)
        XCTAssertEqual(LayerType.guess(layer: "Stairs & gaps"), .gap)
        XCTAssertEqual(LayerType.guess(layer: "Skateparks"), .skatepark)
        XCTAssertNil(LayerType.guess(layer: "Moje spoty"))
        XCTAssertNil(LayerType.guess(layer: ""))
    }

    func testLayerTypeWithSpotNames() {
        // Podle jmena: typ ze jmena spotu, bez odhadu Random jib.
        XCTAssertEqual(LayerType.types(layer: nil, guessed: [.gap, .stairs]), [.gap, .stairs])
        XCTAssertEqual(LayerType.types(layer: nil, guessed: []), [.other])
        // Vrstva Rail: spot bez odhadu nebo s jinym typem je rail, ostatni typy za nim.
        XCTAssertEqual(LayerType.types(layer: .railFlat, guessed: []), [.railFlat])
        XCTAssertEqual(LayerType.types(layer: .railFlat, guessed: [.stairs]), [.railFlat, .stairs])
        // Jmeno rika presneji to same (handrail ve vrstve Rails): vyhraje jmeno.
        XCTAssertEqual(LayerType.types(layer: .railFlat, guessed: [.railDown, .stairs]), [.railDown, .stairs])
        // Park je jen park.
        XCTAssertEqual(LayerType.types(layer: .skatepark, guessed: [.quarter]), [.skatepark])
    }

    func testTypeGuess() {
        XCTAssertEqual(TypeGuess.types(for: "habba 8 stairs"), [.boxDown, .stairs])
        XCTAssertEqual(TypeGuess.types(for: "ledge + 5 stairs"), [.boxFlat, .stairs])
        XCTAssertEqual(TypeGuess.types(for: "Gap over the ledge"), [.gap, .boxFlat])
        XCTAssertEqual(TypeGuess.types(for: "Rail u schodů"), [.railDown, .stairs])
        XCTAssertEqual(TypeGuess.types(for: "Mramorová bedna"), [.boxFlat])
        XCTAssertEqual(TypeGuess.types(for: "Kobylisy old skatepark"), [.skatepark])
        XCTAssertEqual(TypeGuess.types(for: "QP u garáží"), [.quarter])
        XCTAssertEqual(TypeGuess.types(for: "manual pad with cool wallrides"), [.manualPad, .wallride])
        XCTAssertEqual(TypeGuess.types(for: "ledge to manual"), [.manualPad, .boxFlat])
        XCTAssertEqual(TypeGuess.types(for: "all kinds of jibby stuff"), [.other])
        XCTAssertEqual(TypeGuess.types(for: "crazy wallride sculpture, instant bust"), [.wallride, .other])
        XCTAssertEqual(SpotType.other.name, "Random jib")
    }

    /// Anglicke poznamky z cizich map (Spotr je celoevropsky).
    func testEnglishTypeGuess() {
        XCTAssertEqual(TypeGuess.types(for: "Kinked handrails, 12 stair"), [.railDown, .stairs])
        XCTAssertEqual(TypeGuess.types(for: "Banister down the steps"), [.railDown, .stairs])
        XCTAssertEqual(TypeGuess.types(for: "manny pad and planters"), [.manualPad, .boxFlat])
        XCTAssertEqual(TypeGuess.types(for: "Concrete wedge"), [.bank])
        XCTAssertEqual(TypeGuess.types(for: "Halfpipe under the bridge"), [.quarter])
        XCTAssertEqual(TypeGuess.types(for: "Big drops off the loading dock"), [.drop])
        XCTAssertEqual(TypeGuess.types(for: "Bollard jumps"), [.other])
        // Ceske poznamky dal funguji stejne.
        XCTAssertEqual(TypeGuess.types(for: "Zábradlí na schodech"), [.railDown, .stairs])
        XCTAssertEqual(TypeGuess.types(for: "Obrubník a lavička"), [.boxFlat])
    }

    /// Nove typy Curved wallride a Drop (2026-11-30).
    func testCurvedWallrideAndDropGuess() {
        XCTAssertEqual(TypeGuess.types(for: "Curved wallride by the river"), [.curvedWallride])
        XCTAssertEqual(TypeGuess.types(for: "curved wall"), [.curvedWallride])
        XCTAssertEqual(TypeGuess.types(for: "Zakřivená zeď u garáží"), [.curvedWallride])
        // Obycejny wallride zustava wallride.
        XCTAssertEqual(TypeGuess.types(for: "wallride"), [.wallride])
        XCTAssertEqual(TypeGuess.types(for: "Drop off the bank"), [.drop, .bank])
        XCTAssertEqual(TypeGuess.types(for: "dropin from the roof"), [.drop])
        XCTAssertEqual(TypeGuess.types(for: "drop in"), [.drop])
        XCTAssertEqual(TypeGuess.types(for: "Seskok z rampy"), [.drop, .quarter])
        // Gap s dropem: hlavni je gap.
        XCTAssertEqual(TypeGuess.types(for: "gap to drop"), [.gap, .drop])
        XCTAssertEqual(SpotType(rawValue: "curved-wallride"), .curvedWallride)
        XCTAssertEqual(SpotType(rawValue: "drop"), .drop)
    }

    func testDuplicates() {
        let existing = [
            DuplicateFinder.Existing(id: UUID(), name: "Stary", latitude: 50.08, longitude: 14.42),
        ]
        let finder = DuplicateFinder(existing: existing)
        // asi 11 m severne
        XCTAssertNotNil(finder.nearest(50.0801, 14.42))
        // asi 21 m vychodne (v Praze je 0.0003 stupne delky asi 21 m)
        let east = finder.nearest(50.08, 14.4203)
        XCTAssertNotNil(east)
        XCTAssertEqual(east?.meters ?? 0, 21.4, accuracy: 1)
        // asi 33 m: uz ne
        XCTAssertNil(finder.nearest(50.0803, 14.42))
    }

    func testDuplicatePrefersSameName() {
        let rail = DuplicateFinder.Existing(id: UUID(), name: "Hockey rail", latitude: 50.08, longitude: 14.42)
        let ledge = DuplicateFinder.Existing(id: UUID(), name: "Ledge", latitude: 50.08003, longitude: 14.42)
        let finder = DuplicateFinder(existing: [rail, ledge])
        XCTAssertEqual(finder.nearest(50.08004, 14.42, name: "hockey RAIL")?.existingID, rail.id)
        XCTAssertEqual(finder.nearest(50.08004, 14.42, name: "Neco jineho")?.existingID, ledge.id)
    }

    /// Import nesmi sloucit moje misto do ciziho verejneho spotu (od 2026-12-23): dalsi stazeni
    /// komunity by muj popis a fotky prepsalo. Muj spot na stejnem miste se slouci dal.
    func testImportDoesNotMergeIntoCommunitySpot() {
        let theirs = DuplicateFinder.Existing(id: UUID(), name: "Cizi rail", latitude: 50.08, longitude: 14.42, isCommunity: true)
        let place = (lat: 50.0801, lon: 14.42) // asi 11 m
        // Bez pravidla (jak to bylo): cizi spot se nabidne ke slouceni.
        XCTAssertNotNil(DuplicateFinder(existing: [theirs]).nearest(place.lat, place.lon))
        // S pravidlem: nic ke slouceni, misto bude novy muj spot.
        let pool = DuplicateFinder.mergePool([theirs], deletingSamples: false)
        XCTAssertNil(DuplicateFinder(existing: pool).nearest(place.lat, place.lon))
        // Muj spot vedle ciziho: slouci se do meho, i kdyz je cizi bliz.
        let mine = DuplicateFinder.Existing(id: UUID(), name: "Muj rail", latitude: 50.0803, longitude: 14.42) // asi 22 m od mista
        let both = DuplicateFinder.mergePool([theirs, mine], deletingSamples: false)
        XCTAssertEqual(DuplicateFinder(existing: both).nearest(place.lat, place.lon)?.existingID, mine.id)
        // Ukazkove spoty jen kdyz se nemazou.
        let sample = DuplicateFinder.Existing(id: UUID(), name: "Ukazka", latitude: 50.08, longitude: 14.42, isSample: true)
        XCTAssertEqual(DuplicateFinder.mergePool([sample], deletingSamples: false).count, 1)
        XCTAssertTrue(DuplicateFinder.mergePool([sample], deletingSamples: true).isEmpty)
    }

    /// 1000 spotu se nacte a projde duplicitami rychle (nic se nezasekne).
    func testThousandPlacesPerformance() throws {
        var kml = #"<?xml version="1.0" encoding="UTF-8"?><kml xmlns="http://www.opengis.net/kml/2.2"><Document><name>Velka</name><Folder><name>Vse</name>"#
        for i in 0..<1500 {
            let lat = 50.0 + Double(i % 40) * 0.002
            let lon = 14.3 + Double(i / 40) * 0.003
            kml += "<Placemark><name>Spot \(i) rail</name><description><![CDATA[<img src=\"https://example.com/\(i).jpg\"/><br>Popis \(i)]]></description><Point><coordinates>\(lon),\(lat),0</coordinates></Point></Placemark>"
        }
        kml += "</Folder></Document></kml>"
        let start = Date()
        let batch = try ImportParser.parse(Data(kml.utf8), filename: "velka.kml")
        XCTAssertEqual(batch.places.count, 1500)
        let existing = batch.places.prefix(500).map { DuplicateFinder.Existing(id: UUID(), name: $0.name, latitude: $0.latitude + 0.00005, longitude: $0.longitude) }
        let matches = DuplicateFinder(existing: Array(existing)).matches(for: batch.places)
        XCTAssertEqual(matches.count, 500)
        XCTAssertLessThan(Date().timeIntervalSince(start), 5)
    }
}
