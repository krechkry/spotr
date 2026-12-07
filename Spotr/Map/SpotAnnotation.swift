import MapKit

/// Lehka kopie spotu pro mapu. SwiftUI predava pole techto hodnot, mapa si podle `id` hlida zmeny.
struct SpotPin: Equatable, Identifiable {
    let id: UUID
    let name: String
    let type: SpotType
    let latitude: Double
    let longitude: Double
    /// Stitek u ikonky zblizka: Novy nebo Top verejny spot (faze 3).
    var badge: PinBadge = .none
    /// Zbourany nebo zmetalovany spot: pin je vybledly.
    var isGone = false

    init(id: UUID, name: String, type: SpotType, latitude: Double, longitude: Double, badge: PinBadge = .none, isGone: Bool = false) {
        self.id = id
        self.name = name
        self.type = type
        self.latitude = latitude
        self.longitude = longitude
        self.badge = badge
        self.isGone = isGone
    }

    init(_ spot: Spot, isTop: Bool = false, now: Date = Date()) {
        id = spot.id
        name = spot.name
        type = spot.type
        latitude = spot.latitude
        longitude = spot.longitude
        if isTop {
            badge = .top
        } else if spot.isPublic && Highlight.isNew(publishedAt: spot.publishedAt, now: now) {
            badge = .new
        } else if spot.isDraft {
            // Rozpracovany spot (chybi typ, nazev, vlastni fotka nebo popis): tise odliseny.
            badge = .draft
        }
        isGone = spot.status?.isGone ?? false
    }
}

enum PinBadge: Hashable {
    case none, new, top, draft

    /// Novy nebo Top spot: na mape vynikne i v teckach (ikonka se stitkem, navrch).
    var isHighlight: Bool { self == .new || self == .top }
}

/// Spot jako anotace na `MKMapView`.
final class SpotAnnotation: NSObject, MKAnnotation {
    let id: UUID
    let type: SpotType
    private(set) var name: String
    private(set) var badge: PinBadge
    private(set) var isGone: Bool
    @objc dynamic var coordinate: CLLocationCoordinate2D

    init(_ pin: SpotPin) {
        id = pin.id
        type = pin.type
        name = pin.name
        badge = pin.badge
        isGone = pin.isGone
        coordinate = CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude)
    }

    /// Zmena jmena, stitku nebo stavu: anotace zustava na mape, jen se prekresli (bez odebrani a pridani,
    /// to by MapKit nutilo znovu skladat shluky).
    func update(_ pin: SpotPin) {
        name = pin.name
        badge = pin.badge
        isGone = pin.isGone
    }
}

/// Jak se zmenu pinu promitne na mape (cista logika, testy `MapPerformanceTests`).
enum PinChange: Equatable {
    /// Stejny pin: nic.
    case none
    /// Jine jmeno, stitek nebo stav: prekreslit na miste.
    case refresh
    /// Jiny typ (barva ve shluku) nebo poloha: odebrat a pridat znovu.
    case replace

    static func between(_ old: SpotPin, _ new: SpotPin) -> PinChange {
        if old == new { return .none }
        if old.type != new.type || old.latitude != new.latitude || old.longitude != new.longitude { return .replace }
        return .refresh
    }
}
