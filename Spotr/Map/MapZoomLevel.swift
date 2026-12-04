import MapKit

/// Jak moc je mapa priblizena. Podle toho se spoty kresli jinak:
/// z dalky shluky s barevnym kolacem a poctem, bliz tecky a ikonky podle mista na obrazovce (`IconRoom`),
/// uplne zblizka jen ikonky.
enum MapZoomLevel: Int, Comparable {
    /// Mesto a dal: spoty blizko sebe se slouci do shluku s poctem. Jedina uroven se shluky.
    case far
    /// Ctvrt az ulice: ikonka tam, kde se neprekryva se sousedni, jinak tecka. Nove a Top vzdy ikonka.
    case mid
    /// Par domu: vsechny spoty jako ikonky (prekryvaji se uz jen spoty skoro na stejnem miste).
    case close

    /// Hranice podle vysky vyrezu mapy ve stupnich zemepisne sirky (1 stupen je asi 111 km).
    static let farAbove = 0.05      // vyrez vyssi nez asi 5,5 km
    static let closeBelow = 0.0015  // vyrez nizsi nez asi 170 m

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

    /// Slucuji se spoty do shluku? Jen z dalky. Bliz uz zadne shluky s cislem (Krystof 2026-12-02).
    var clusters: Bool { self == .far }

    /// Kresli se spot jako ikonka typu (pin)? Z dalky nikdy, zblizka vzdy.
    /// Mezi tim Nove a Top vzdy, ostatni jen kdyz maji na obrazovce misto (`hasRoom` z `IconRoom`).
    func showsIcon(badge: PinBadge, hasRoom: Bool) -> Bool {
        switch self {
        case .far: false
        case .close: true
        case .mid: badge.isHighlight || hasRoom
        }
    }

    static func < (a: MapZoomLevel, b: MapZoomLevel) -> Bool { a.rawValue < b.rawValue }
}

/// Ma ikonka spotu na obrazovce misto, nebo by se prekryvala se sousednim spotem?
/// Rozhoduje skutecna vzdalenost na obrazovce proti velikosti ikonky, ne pocet spotu (Krystof 2026-12-02:
/// "tecky, dokud nemaji dost prostoru zobrazit spoty bez prekryti nebo s minimalnim prekrytim").
///
/// "Mista" je vzdalenost k nejblizsimu sousedovi v ikonkach: 1 = ikonky se presne dotykaji, 0,5 = prekryv
/// o polovinu. Vodorovne a svisle zvlast (ikonka je vyssi nez sirsi), plati vetsi z obou.
/// Nejblizsi sousedi se pocitaji jednou pro cele pole spotu v bodech mapy (`nearestReach`), pri zoomu se jen
/// nasobi meritkem, takze i tisice spotu jsou pri kazdem pohybu jen jedno nasobeni na spot.
enum IconRoom {
    /// Velikost ikonky na obrazovce pro vypocet prekryvu (telo pinu, bez hrotu a stitku).
    static let iconWidth: Double = 40
    static let iconHeight: Double = 44

    /// Tecka se zmeni na ikonku, az kdyz ma aspon tolik mista (prekryv nejvys 10 %).
    static let showAbove = 0.9
    /// Ikonka se zmeni zpatky na tecku, az kdyz ma min nez tolik (rezerva, at to pri zoomu neblika).
    static let hideBelow = 0.75

    /// Ikonka, nebo tecka. `wasIcon` je, co se ukazovalo dosud: mezi prahy zustava.
    static func showsIcon(room: Double, wasIcon: Bool) -> Bool {
        wasIcon ? room >= hideBelow : room >= showAbove
    }

    /// Kolik mista ma spot pri danem meritku (body obrazovky na bod mapy).
    static func room(reach: Double, scale: Double) -> Double {
        reach * scale
    }

    /// Pro kazdy bod vzdalenost k nejblizsimu sousedovi v bodech mapy, prepoctena na velikost ikonky:
    /// max(|dx| / sirka, |dy| / vyska). Bez souseda nekonecno. Body serazene podle x a hledani jen
    /// do vzdalenosti, ktera jeste muze byt bliz nez dosud nejblizsi soused.
    static func nearestReach(_ points: [MKMapPoint]) -> [Double] {
        let n = points.count
        var best = [Double](repeating: .infinity, count: n)
        guard n > 1 else { return best }
        let order = points.indices.sorted { points[$0].x < points[$1].x }
        for (rank, i) in order.enumerated() {
            let p = points[i]
            // Doprava a doleva, dokud muze byt soused bliz nez dosud nejblizsi.
            for step in [1, -1] {
                var k = rank + step
                while k >= 0 && k < n {
                    let q = points[order[k]]
                    let dx = abs(q.x - p.x) / iconWidth
                    if dx >= best[i] { break }
                    best[i] = min(best[i], max(dx, abs(q.y - p.y) / iconHeight))
                    k += step
                }
            }
        }
        return best
    }
}

/// Sklopena mapa (3D) jako plocha: vyrez se stredem obrazovky a meritkem uprostred.
/// Ve sklopene mape saha skutecny vyrez az k obzoru. Zoom spotu (`MapZoomLevel`, `IconRoom`) a stahovani
/// komunity ale maji pocitat s tim, co je uprostred, jako by se jezdec dival shora.
enum FlatView {
    /// `mapPointsPerPoint` = kolik bodu mapy je jeden bod obrazovky uprostred.
    static func region(center: MKMapPoint, size: CGSize, mapPointsPerPoint: Double) -> MKCoordinateRegion {
        let width = Double(size.width) * mapPointsPerPoint
        let height = Double(size.height) * mapPointsPerPoint
        return MKCoordinateRegion(MKMapRect(x: center.x - width / 2, y: center.y - height / 2, width: width, height: height))
    }
}
