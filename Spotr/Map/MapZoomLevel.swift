import MapKit

/// Jak moc je mapa priblizena. Podle toho se spoty kresli jinak (jako v `design/preview.html`):
/// z dalky shluky s barevnym kolacem, stredne barevne tecky, zblizka ikonky typu.
enum MapZoomLevel: Int, Comparable {
    /// Mesto a dal: spoty blizko sebe se slouci do shluku s poctem.
    case far
    /// Ctvrt: kazdy spot je tecka v barve kategorie (pri malo spotech ikonka, viz `MidZoomStyle`).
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

    /// Kresli se spot jako ikonka typu (pin)? Zblizka vzdy, z dalky nikdy (shluky a tecky).
    /// Stredne podle poctu spotu ve vyrezu (`MidZoomStyle`), zvyraznene spoty (Nove a Top) vzdy.
    func showsIcon(badge: PinBadge, midStyle: MidZoomStyle) -> Bool {
        switch self {
        case .far: false
        case .close: true
        case .mid: midStyle == .icons || badge.isHighlight
        }
    }

    static func < (a: MapZoomLevel, b: MapZoomLevel) -> Bool { a.rawValue < b.rawValue }
}

/// Vzhled stredni urovne (polozoom) podle toho, kolik spotu je ve vyrezu mapy.
/// Malo spotu: rovnou ikonky jako zblizka. Hodne: tecky a ikonky jen u Novych a Top spotu.
/// Mezi prahy je rezerva, at se mapa pri posouvani neprepina sem a tam (Krystof 2026-12-02).
enum MidZoomStyle: Equatable {
    case icons
    case dots

    /// Ikonky, kdyz je ve vyrezu nejvys tolik spotu.
    static let iconsUpTo: Int = {
        #if DEBUG
        // `-midIconsUpTo <n>` (jen Debug): nizsi prah, at jdou tecky vyzkouset i na par ukazkovych spotech.
        let custom = UserDefaults.standard.integer(forKey: "midIconsUpTo")
        if custom > 0 { return custom }
        #endif
        return 25
    }()
    /// Zpatky na tecky, az kdyz je jich vic nez tolik (rezerva 10 spotu).
    static let dotsAbove = iconsUpTo + 10

    /// Dalsi vzhled podle poctu viditelnych spotu. Mezi 26 a 35 zustava, co bylo.
    func next(visible: Int) -> MidZoomStyle {
        switch self {
        case .icons: visible > Self.dotsAbove ? .dots : .icons
        case .dots: visible <= Self.iconsUpTo ? .icons : .dots
        }
    }
}
