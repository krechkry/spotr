import SwiftUI
import MapKit
import CoreLocation

/// Hledani adresy nebo mista pres Apple (MKLocalSearch). Hleda se kolem toho, co je zrovna videt na mape.
@MainActor
final class AddressSearch: ObservableObject {
    @Published var results: [MKMapItem] = []
    @Published var isSearching = false
    @Published var didFindNothing = false
    private var search: MKLocalSearch?

    func run(_ text: String, near region: MKCoordinateRegion) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { clear(); return }
        search?.cancel()
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = region
        request.resultTypes = [.address, .pointOfInterest]
        let search = MKLocalSearch(request: request)
        self.search = search
        isSearching = true
        didFindNothing = false
        search.start { [weak self] response, _ in
            Task { @MainActor in
                guard let self, self.search === search else { return }
                self.isSearching = false
                self.results = Array((response?.mapItems ?? []).prefix(6))
                self.didFindNothing = self.results.isEmpty
            }
        }
    }

    func clear() {
        search?.cancel()
        search = nil
        results = []
        isSearching = false
        didFindNothing = false
    }
}

extension MKMapItem {
    /// Druhy radek vysledku hledani: ulice a mesto.
    var addressLine: String {
        let p = placemark
        let street = [p.thoroughfare, p.subThoroughfare].compactMap { $0 }.joined(separator: " ")
        return [street.isEmpty ? nil : street, p.locality].compactMap { $0 }.joined(separator: ", ")
    }
}

/// Jednorazove zjisteni polohy telefonu, jen kdyz uzivatel tukne na tlacitko.
/// Poloha slouzi jen k posunuti mapy, nikam se neuklada.
@MainActor
final class LocateMe: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var isLocating = false
    @Published var isDenied = false
    private let manager = CLLocationManager()
    private var onFound: ((CLLocationCoordinate2D) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func locate(_ onFound: @escaping (CLLocationCoordinate2D) -> Void) {
        self.onFound = onFound
        switch manager.authorizationStatus {
        case .notDetermined:
            isLocating = true
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            isDenied = true
        default:
            isLocating = true
            manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.isLocating else { return }
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways:
                manager.requestLocation()
            case .denied, .restricted:
                self.isLocating = false
                self.isDenied = true
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let coordinate = locations.last?.coordinate else { return }
        Task { @MainActor in
            self.isLocating = false
            self.onFound?(coordinate)
            self.onFound = nil
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.isLocating = false }
    }
}

/// Nazev ulice pod pinem (jako navrh nazvu spotu), zjistuje se az kdyz se mapa zastavi.
@MainActor
final class StreetName: ObservableObject {
    @Published var street: String?
    private let geocoder = CLGeocoder()
    private var task: Task<Void, Never>?

    func clear() {
        task?.cancel()
        geocoder.cancelGeocode()
        street = nil
    }

    func update(for coordinate: CLLocationCoordinate2D) {
        task?.cancel()
        task = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            geocoder.cancelGeocode()
            let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            let placemark = try? await geocoder.reverseGeocodeLocation(location).first
            guard !Task.isCancelled else { return }
            street = placemark?.thoroughfare ?? placemark?.name
        }
    }
}

extension MKCoordinateRegion {
    /// Vyrez kolem bodu o dane vysce v metrech.
    static func around(_ center: CLLocationCoordinate2D, meters: CLLocationDistance) -> MKCoordinateRegion {
        MKCoordinateRegion(center: center, latitudinalMeters: meters, longitudinalMeters: meters)
    }

    func contains(_ c: CLLocationCoordinate2D, margin: Double = 1) -> Bool {
        abs(c.latitude - center.latitude) <= span.latitudeDelta / 2 * margin
            && abs(c.longitude - center.longitude) <= span.longitudeDelta / 2 * margin
    }
}
