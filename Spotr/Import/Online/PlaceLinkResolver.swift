import Foundation
import MapKit

/// Vlozeny nebo sdileny odkaz (od 2026-12-09): seznam do importu, nebo jedno misto pro pridani spotu.
/// Cteni odkazu je v `PlaceLink` (cista logika), tady jen sit: rozbaleni zkraceneho odkazu
/// a dohledani mista podle jmena nebo adresy pres Apple Mapy.
///
/// Soukromi: odkaz se rozbaluje jen po akci jezdce (Nacist v importu, Sdilet > Spotr), nic se
/// neuklada a poloha jezdce se nepouziva.
extension LinkImporter {
    enum Target: Equatable {
        /// My Maps nebo seznam z Google Map: text (nebo rozbaleny odkaz) pro `load(_:)`.
        case mapList(String)
        /// Jedno misto: otevre se pridani spotu s pinem na nem.
        case place(PlaceLink.Place)
    }

    /// Odkaz na My Maps nebo na seznam ulozenych mist (to bere import jako dosud).
    static func isMapList(_ url: URL) -> Bool {
        switch classify(url) {
        case .myMaps, .googleList: true
        default: false
        }
    }

    /// Co s textem z pole importu nebo ze sdileni: seznam, nebo jedno misto.
    static func target(of text: String) async throws -> Target {
        if let url = firstURL(in: text), isMapList(url) { return .mapList(text) }
        guard var parsed = PlaceLink.parse(text) else { throw unreadable(text) }
        if case .shortLink(let short) = parsed {
            let long = try await expand(short)
            if isMapList(long) { return .mapList(long.absoluteString) }
            guard let p = PlaceLink.parse(url: long, sharedText: text), p != .shortLink(long) else {
                throw ImportError.noPlace
            }
            parsed = p
        }
        switch parsed {
        case .place(let place):
            return .place(place)
        case .search(let query, let near, let name):
            return .place(try await search(query, near: near, name: name))
        case .shortLink:
            throw ImportError.noPlace
        }
    }

    /// Odkaz do map, ze ktereho nejde polohu zjistit, nebo neco uplne jineho.
    private static func unreadable(_ text: String) -> ImportError {
        PlaceLink.urls(in: text).contains(where: PlaceLink.isMapLink) ? .noPlace : .notALink
    }

    /// Rozbali zkraceny odkaz (`maps.app.goo.gl`, `maps.apple/p/`): jde po presmerovanich, dokud
    /// nedojde na plnou adresu. Napred HEAD (bez stahovani stranky), kdyz ho server neumi, GET
    /// bez nasledovani presmerovani (stahne se jen kratka odpoved s presmerovanim).
    static func expand(_ url: URL) async throws -> URL {
        var current = url
        var method = "HEAD"
        let stopper = RedirectStopper()
        let session = URLSession(configuration: .ephemeral, delegate: stopper, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }
        var steps = 0
        while steps < 8 {
            steps += 1
            var request = URLRequest(url: current, timeoutInterval: 20)
            request.httpMethod = method
            let response: URLResponse
            do {
                (_, response) = try await session.data(for: request)
            } catch {
                throw ImportError.download(String(localized: "check your internet connection."))
            }
            guard let http = response as? HTTPURLResponse else { return current }
            if (300..<400).contains(http.statusCode),
               let location = http.value(forHTTPHeaderField: "Location"),
               let next = URL(string: location, relativeTo: current)?.absoluteURL {
                current = next
                if !PlaceLink.isShortLink(next) { return next }
                continue
            }
            // Server HEAD neumi: zkusit jeste jednou GET.
            if method == "HEAD", http.statusCode >= 400 {
                method = "GET"
                continue
            }
            if http.statusCode >= 400 { throw ImportError.noPlace }
            return current
        }
        return current
    }

    /// Misto podle jmena nebo adresy (odkaz bez souradnic) pres Apple Mapy. Jmeno ze sdileni
    /// ma prednost pred jmenem z hledani.
    static func search(_ query: String, near: PlaceLink.Place?, name: String?) async throws -> PlaceLink.Place {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = [.pointOfInterest, .address]
        if let near {
            request.region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: near.latitude, longitude: near.longitude),
                latitudinalMeters: 20_000, longitudinalMeters: 20_000
            )
        }
        let response: MKLocalSearch.Response
        do {
            response = try await MKLocalSearch(request: request).start()
        } catch {
            if (error as? MKError)?.code == .placemarkNotFound { throw ImportError.noPlace }
            throw ImportError.download(String(localized: "check your internet connection."))
        }
        guard let item = response.mapItems.first else { throw ImportError.noPlace }
        let c = item.placemark.coordinate
        let found = item.name.flatMap { PlaceLink.isPlaceholder($0) ? nil : $0 }
        return PlaceLink.Place(latitude: c.latitude, longitude: c.longitude, name: name ?? found ?? query)
    }
}
