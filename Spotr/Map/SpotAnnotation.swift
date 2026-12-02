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

    init(_ spot: Spot, isTop: Bool = false) {
        id = spot.id
        name = spot.name
        type = spot.type
        latitude = spot.latitude
        longitude = spot.longitude
        if isTop {
            badge = .top
        } else if spot.isPublic && Highlight.isNew(publishedAt: spot.publishedAt) {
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
    let name: String
    let badge: PinBadge
    let isGone: Bool
    @objc dynamic var coordinate: CLLocationCoordinate2D

    init(_ pin: SpotPin) {
        id = pin.id
        type = pin.type
        name = pin.name
        badge = pin.badge
        isGone = pin.isGone
        coordinate = CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude)
    }
}
