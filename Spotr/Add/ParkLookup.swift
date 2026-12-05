import Foundation
import MapKit

/// Hleda skatepark, pumptrack nebo bikepark u pinu v Apple Mapach a v OpenStreetMap (od 2026-12-05).
/// Posila se jen poloha pinu (ne poloha jezdce), bez klicu a bez uctu. Pravidla v `ParkLookupRules`.
enum ParkLookup {
    /// Nabidky u pinu, napred nejblizsi. Chyba site nebo zadny vysledek = prazdne pole.
    static func candidates(near coordinate: CLLocationCoordinate2D) async -> [ParkCandidate] {
        async let apple = appleResults(near: coordinate)
        async let osm = osmCandidates(near: coordinate)
        let (a, o) = await (apple, osm)
        return ParkLookupRules.candidates(apple: a, osm: o, latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    // MARK: Apple Mapy

    /// Jen Apple Mapy (kdyz typ jeste neni vybrany, OSM se neptame).
    static func appleCandidates(near coordinate: CLLocationCoordinate2D) async -> [ParkCandidate] {
        let found = await appleResults(near: coordinate)
        return ParkLookupRules.candidates(apple: found, osm: [], latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    private static func appleResults(near coordinate: CLLocationCoordinate2D) async -> [ParkCandidate] {
        var items: [(MKMapItem, Bool)] = []
        if #available(iOS 18.0, *) {
            let request = MKLocalPointsOfInterestRequest(center: coordinate, radius: ParkLookupRules.radius)
            request.pointOfInterestFilter = MKPointOfInterestFilter(including: [.skatePark])
            if let response = try? await MKLocalSearch(request: request).start() {
                items += response.mapItems.map { ($0, true) }
            }
        }
        // Pumptrack a bikepark Apple jako kategorii nema, hleda se textem v malem okoli pinu.
        let region = MKCoordinateRegion(center: coordinate, latitudinalMeters: 1200, longitudinalMeters: 1200)
        await withTaskGroup(of: [MKMapItem].self) { group in
            for query in ["skatepark", "pumptrack", "bikepark"] {
                group.addTask {
                    let request = MKLocalSearch.Request()
                    request.naturalLanguageQuery = query
                    request.region = region
                    request.resultTypes = .pointOfInterest
                    return (try? await MKLocalSearch(request: request).start())?.mapItems ?? []
                }
            }
            for await found in group {
                items += found.map { item in
                    (item, MKPointOfInterestCategory.skatePark18.map { $0 == item.pointOfInterestCategory } ?? false)
                }
            }
        }
        return items.compactMap { item, isSkatePark in
            let name = item.name ?? ""
            guard let type = ParkLookupRules.appleType(name: name, isSkateParkCategory: isSkatePark) else { return nil }
            let c = item.placemark.coordinate
            var info = ParkInfo(source: .apple)
            info.address = item.addressLine
            info.website = item.url?.absoluteString ?? ""
            return ParkCandidate(id: "apple:\(name)@\(String(format: "%.5f,%.5f", c.latitude, c.longitude))",
                                 name: TextLimits.clean(name, .spotName), type: type,
                                 latitude: c.latitude, longitude: c.longitude, info: info.cleaned)
        }
    }

    // MARK: OpenStreetMap

    private static func osmCandidates(near coordinate: CLLocationCoordinate2D) async -> [ParkCandidate] {
        let query = ParkLookupRules.overpassQuery(latitude: coordinate.latitude, longitude: coordinate.longitude)
        var request = URLRequest(url: ParkLookupRules.overpassURL, timeoutInterval: 12)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let body = "data=" + (query.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")
        request.httpBody = Data(body.utf8)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return [] }
        return ParkLookupRules.parseOverpass(data)
    }
}

private extension MKPointOfInterestCategory {
    /// Kategorie Skatepark je az od iOS 18. Na iOS 17 se nic neshoduje.
    static var skatePark18: MKPointOfInterestCategory? {
        if #available(iOS 18.0, *) { return .skatePark }
        return nil
    }
}
