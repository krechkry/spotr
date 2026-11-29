import MapKit

/// Lehka kopie spotu pro mapu. SwiftUI predava pole techto hodnot, mapa si podle `id` hlida zmeny.
struct SpotPin: Equatable, Identifiable {
    let id: UUID
    let name: String
    let type: SpotType
    let latitude: Double
    let longitude: Double

    init(_ spot: Spot) {
        id = spot.id
        name = spot.name
        type = spot.type
        latitude = spot.latitude
        longitude = spot.longitude
    }
}

/// Spot jako anotace na `MKMapView`.
final class SpotAnnotation: NSObject, MKAnnotation {
    let id: UUID
    let type: SpotType
    let name: String
    @objc dynamic var coordinate: CLLocationCoordinate2D

    init(_ pin: SpotPin) {
        id = pin.id
        type = pin.type
        name = pin.name
        coordinate = CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude)
    }
}
