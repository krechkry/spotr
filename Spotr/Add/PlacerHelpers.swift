import SwiftUI
import MapKit
import CoreLocation

/// Hledani adresy nebo mista pres Apple (MKLocalSearch). Hleda se kolem toho, co je zrovna videt na mape.
/// Uz pri psani nabizi navrhy (`MKLocalSearchCompleter`), Enter hleda cely text.
/// Pri pridani spotu i podniky (`.places`), lupa na mape jen adresy, ulice, mesta a ctvrti (`.addresses`).
@MainActor
final class AddressSearch: NSObject, ObservableObject, MKLocalSearchCompleterDelegate {
    @Published var results: [MKMapItem] = []
    /// Navrhy pri psani: misto nebo adresa, po vyberu se dohleda poloha.
    @Published var suggestions: [MKLocalSearchCompletion] = []
    @Published var isSearching = false
    @Published var didFindNothing = false
    let scope: PlaceSearchScope
    private var search: MKLocalSearch?
    private let completer = MKLocalSearchCompleter()

    init(scope: PlaceSearchScope = .places) {
        self.scope = scope
        super.init()
        completer.resultTypes = scope.completerTypes
        completer.delegate = self
    }

    /// Text v poli hledani se zmenil: obnovit navrhy.
    func type(_ text: String, near region: MKCoordinateRegion) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        results = []
        didFindNothing = false
        guard !query.isEmpty else {
            suggestions = []
            completer.cancel()
            return
        }
        completer.region = scope == .addresses ? PlaceSearchRules.biasRegion(region) : region
        completer.queryFragment = query
    }

    /// Vybrany navrh: dohleda polohu mista.
    func place(for suggestion: MKLocalSearchCompletion) async -> MKMapItem? {
        isSearching = true
        defer { isSearching = false }
        let request = MKLocalSearch.Request(completion: suggestion)
        request.resultTypes = scope.searchTypes
        let response = try? await MKLocalSearch(request: request).start()
        return response.flatMap { keep($0.mapItems).first }
    }

    /// Lupa na mape: podniky a jine POI pryc (kdyby je Apple presto poslal).
    private func keep(_ items: [MKMapItem]) -> [MKMapItem] {
        items.filter { PlaceSearchRules.keeps(scope, isPointOfInterest: $0.pointOfInterestCategory != nil) }
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let scope = self.scope
        let shown = completer.results.filter {
            scope == .places || !PlaceSearchRules.looksLikeBusiness(title: $0.title)
        }
        let results = PlaceSearchRules.unique(shown) { $0.title + "|" + $0.subtitle }
        Task { @MainActor in self.suggestions = results }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in self.suggestions = [] }
    }

    func run(_ text: String, near region: MKCoordinateRegion) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { clear(); return }
        search?.cancel()
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.region = region
        request.resultTypes = scope.searchTypes
        let search = MKLocalSearch(request: request)
        self.search = search
        isSearching = true
        didFindNothing = false
        suggestions = []
        search.start { [weak self] response, _ in
            Task { @MainActor in
                guard let self, self.search === search else { return }
                self.isSearching = false
                self.results = Array(self.keep(response?.mapItems ?? []).prefix(6))
                self.didFindNothing = self.results.isEmpty
            }
        }
    }

    func clear() {
        search?.cancel()
        search = nil
        completer.cancel()
        suggestions = []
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

    /// Druh mista (adresa, ulice, ctvrt, mesto...) podle podrobnosti adresy.
    var placeKind: PlaceKind {
        let p = placemark
        return PlaceSearchRules.kind(of: .init(
            houseNumber: p.subThoroughfare, street: p.thoroughfare, district: p.subLocality,
            city: p.locality, region: p.administrativeArea, country: p.country
        ))
    }

    /// Vyrez mapy na misto: mesto oddalene, ulice a adresa zblizka.
    var searchRegion: MKCoordinateRegion {
        let radius = (placemark.region as? CLCircularRegion)?.radius
        return PlaceSearchRules.region(center: placemark.coordinate, kind: placeKind, radius: radius)
    }
}

/// Navrhy pri psani (misto nebo adresa) v karte pod polem hledani. Po vyberu se dohleda poloha.
struct PlaceSuggestionList: View {
    @ObservedObject var search: AddressSearch
    var onPick: (MKMapItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(search.suggestions.enumerated()), id: \.offset) { index, suggestion in
                Button {
                    Task {
                        if let item = await search.place(for: suggestion) { onPick(item) }
                    }
                } label: {
                    PlaceRow(title: suggestion.title, subtitle: suggestion.subtitle)
                }
                .buttonStyle(.plain)
                if index < search.suggestions.count - 1 { Divider().padding(.leading, 16) }
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// Vysledky hledani po Enter.
struct PlaceResultList: View {
    @ObservedObject var search: AddressSearch
    var onPick: (MKMapItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(search.results.enumerated()), id: \.offset) { index, item in
                Button {
                    onPick(item)
                } label: {
                    PlaceRow(title: item.name ?? String(localized: "Place"), subtitle: item.addressLine)
                }
                .buttonStyle(.plain)
                if index < search.results.count - 1 { Divider().padding(.leading, 16) }
            }
        }
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

private struct PlaceRow: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.body.weight(.semibold))
            if !subtitle.isEmpty {
                Text(subtitle).font(.footnote).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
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
