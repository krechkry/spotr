import Foundation
import MapKit

/// Co se hleda: pri pridani spotu i podniky a mista (`places`), lupa na mape jen adresy,
/// ulice, mesta, obce a ctvrti (`addresses`), zadne firmy ani restaurace.
enum PlaceSearchScope: Sendable {
    case places
    case addresses

    var completerTypes: MKLocalSearchCompleter.ResultType {
        switch self {
        case .places: [.address, .pointOfInterest]
        case .addresses: .address
        }
    }

    var searchTypes: MKLocalSearch.ResultType {
        switch self {
        case .places: [.address, .pointOfInterest]
        case .addresses: .address
        }
    }
}

/// Druh nalezeneho mista podle toho, jak podrobna je adresa. Urcuje, jak blizko mapa priblizi.
enum PlaceKind: Equatable {
    case country
    case region
    case city
    case district
    case street
    case address

    /// Vychozi vyska vyrezu v metrech, kdyz vysledek nerekne velikost mista.
    var defaultMeters: Double {
        switch self {
        case .country: 900_000
        case .region: 150_000
        case .city: 12_000
        case .district: 2_500
        case .street: 700
        case .address: 350
        }
    }

    /// Nejmensi a nejvetsi vyrez: mesto nesmi skoncit na jedne ulici, adresa na celem meste.
    var meterRange: ClosedRange<Double> {
        switch self {
        case .country: 200_000...3_000_000
        case .region: 40_000...600_000
        case .city: 3_000...30_000
        case .district: 1_000...8_000
        case .street: 300...2_500
        case .address: 250...700
        }
    }
}

/// Cista pravidla hledani na mape (testy `PlaceSearchTests`).
enum PlaceSearchRules {
    /// Udaje z vysledku hledani, ze kterych se pozna druh mista (z `CLPlacemark`).
    struct Fields: Equatable {
        var houseNumber: String? = nil
        var street: String? = nil
        var district: String? = nil
        var city: String? = nil
        var region: String? = nil
        var country: String? = nil
    }

    /// Nejpodrobnejsi udaj urcuje druh: cislo domu = adresa, ulice, ctvrt, mesto, kraj, zeme.
    static func kind(of fields: Fields) -> PlaceKind {
        func has(_ value: String?) -> Bool { !(value?.trimmingCharacters(in: .whitespaces).isEmpty ?? true) }
        if has(fields.houseNumber) { return .address }
        if has(fields.street) { return .street }
        if has(fields.district) { return .district }
        if has(fields.city) { return .city }
        if has(fields.region) { return .region }
        if has(fields.country) { return .country }
        return .city
    }

    /// Vyska vyrezu v metrech: z velikosti mista (polomer z vysledku), ale v mezich podle druhu.
    static func meters(for kind: PlaceKind, radius: Double?) -> Double {
        guard let radius, radius.isFinite, radius > 0 else { return kind.defaultMeters }
        let range = kind.meterRange
        return min(max(radius * 2.2, range.lowerBound), range.upperBound)
    }

    /// Vyrez mapy na nalezene misto.
    static func region(center: CLLocationCoordinate2D, kind: PlaceKind, radius: Double?) -> MKCoordinateRegion {
        let meters = meters(for: kind, radius: radius)
        return MKCoordinateRegion(center: center, latitudinalMeters: meters, longitudinalMeters: meters)
    }

    /// Podnik, restaurace a jine POI se v hledani na mape neukazuji.
    static func keeps(_ scope: PlaceSearchScope, isPointOfInterest: Bool) -> Bool {
        scope == .places || !isPointOfInterest
    }

    /// Navrh, ktery vypada jako podnik, i kdyz ho Apple posle jako adresu: "Starbucks, Thinford Lane"
    /// (nazev, carka, ulice) nebo nazev se slovem jako hotel, nemocnice, obchodni centrum, drive thru.
    /// Mesto se statem za carkou ("Springfield, IL") a ulice jako "Hotelova" zustavaji.
    static func looksLikeBusiness(title: String) -> Bool {
        let plain = title.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let words = plain.split { !$0.isLetter && !$0.isNumber }.map(String.init)
        if words.contains(where: businessWords.contains) { return true }
        let pairs = zip(words, words.dropFirst()).map { "\($0) \($1)" }
        if pairs.contains(where: businessPairs.contains) { return true }
        guard let comma = title.firstIndex(of: ",") else { return false }
        let head = title[..<comma].trimmingCharacters(in: .whitespaces)
        let tail = title[title.index(after: comma)...].trimmingCharacters(in: .whitespaces)
        // Cislo domu pred carkou ("12, Dlouha") je adresa.
        if head.allSatisfy({ $0.isNumber || $0 == "/" || $0.isWhitespace }) { return false }
        // Zkratka statu nebo kraje za carkou ("Starbuck, WA") je mesto.
        if (1...3).contains(tail.count) && tail.allSatisfy({ $0.isUppercase }) { return false }
        return !tail.isEmpty
    }

    private static let businessWords: Set<String> = [
        "hotel", "hostel", "restaurace", "restaurant", "kavarna", "cafe", "pizzeria", "bistro",
        "nemocnice", "hospital", "mall", "supermarket", "hypermarket",
    ]
    private static let businessPairs: Set<String> = [
        "obchodni centrum", "nakupni centrum", "nakupni park", "shopping center", "shopping centre", "drive thru",
    ]

    /// Okoli pro navrhy: aspon 20 km, at z detailu ulice najde i sousedni ctvrt, a nejvic 40 stupnu.
    static func biasRegion(_ visible: MKCoordinateRegion) -> MKCoordinateRegion {
        let minDelta = 0.18, maxDelta = 40.0
        let span = MKCoordinateSpan(
            latitudeDelta: min(max(visible.span.latitudeDelta, minDelta), maxDelta),
            longitudeDelta: min(max(visible.span.longitudeDelta, minDelta), maxDelta)
        )
        return MKCoordinateRegion(center: visible.center, span: span)
    }

    /// Stejny navrh dvakrat (stejny nazev i podnadpis) se ukaze jen jednou.
    static func unique<T>(_ items: [T], key: (T) -> String, limit: Int = 6) -> [T] {
        var seen = Set<String>()
        var out: [T] = []
        for item in items where seen.insert(key(item).lowercased()).inserted {
            out.append(item)
            if out.count == limit { break }
        }
        return out
    }
}
