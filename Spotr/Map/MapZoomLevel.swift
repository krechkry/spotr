import MapKit

/// Jak moc je mapa priblizena. Podle toho se spoty kresli jinak (jako v `design/preview.html`):
/// z dalky shluky s barevnym kolacem, stredne barevne tecky, zblizka ikonky typu.
enum MapZoomLevel: Int, Comparable {
    /// Mesto a dal: spoty blizko sebe se slouci do shluku s poctem.
    case far
    /// Ctvrt: kazdy spot je tecka v barve kategorie.
    case mid
    /// Ulice: kazdy spot ma ikonku sveho typu.
    case close

    /// Hranice podle vysky vyrezu mapy ve stupnich zemepisne sirky (1 stupen je asi 111 km).
    static let farAbove = 0.05    // vyrez vyssi nez asi 5,5 km
    static let closeBelow = 0.014 // vyrez nizsi nez asi 1,5 km

    init(region: MKCoordinateRegion) {
        let span = region.span.latitudeDelta
        if span > Self.farAbove {
            self = .far
        } else if span < Self.closeBelow {
            self = .close
        } else {
            self = .mid
        }
    }

    /// Slucuji se spoty do shluku? Z dalky vzdy, zblizka jen prekryvajici se ikonky, tecky ne.
    var clusters: Bool { self != .mid }

    static func < (a: MapZoomLevel, b: MapZoomLevel) -> Bool { a.rawValue < b.rawValue }
}
