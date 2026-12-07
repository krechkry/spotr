import Foundation
import Observation

/// Podklad mapy v prepinaci vpravo nahore.
enum MapStyle: String, CaseIterable, Identifiable {
    /// Ztlumena obycejna mapa (s reliefem a budovami v 3D).
    case standard
    /// Satelit se jmeny ulic (s reliefem a budovami v 3D).
    case satellite
    /// Obycejna mapa s barevnou vrstvou vysek (jen 2D), at je videt, kde jsou kopce.
    case elevation

    var id: String { rawValue }

    /// Jde mapu sklopit do 3D? Vyskova mapa je jen plocha.
    var allows3D: Bool { self != .elevation }

    /// Ulozena volba. Do 2026-12-04 si appka pamatovala jen letecka ano / ne (`map.isAerial`).
    static func restore(saved: String?, oldAerial: Bool) -> MapStyle {
        if let saved, let style = MapStyle(rawValue: saved) { return style }
        return oldAerial ? .satellite : .standard
    }
}

/// Prikaz pro kameru mapy.
enum MapCameraCommand {
    /// Sklopit do 3D.
    case tilt
    /// Zpet na plochou mapu severem nahoru.
    case flat
    #if DEBUG
    /// Jen pro testovani: posun o `dx`, `dy` sirek obrazovky a zoom `zoom` krat (jako tah prstem).
    case demoMove(dx: Double, dy: Double, zoom: Double)
    /// Jen pro testovani: sklopit o `pitch` stupnu (jako pusteni skoro rovne, overeni dosnapovani).
    case demoPitch(Double)
    /// Vybere pin podle jmena stejne jako tuknuti prstem (`-tapSpotNamed`).
    case demoSelect(String)
    #endif
}

/// Sklopeni a otoceni mapy pro kompas a volbu 3D. Meni se jen pri vetsi zmene, at se pri tahani mapy
/// neprekresluje cela obrazovka (cte to jen kompas a prepinac mapy).
@Observable
final class MapCameraState {
    static let shared = MapCameraState()

    /// Sklon mapy pri volbe 3D (stupne od svislice). MapKit ho z velke vysky sam zmensi.
    static let tiltPitch: Double = 60

    private(set) var pitch: Double = 0
    private(set) var heading: Double = 0

    /// Provede prikaz na mape (nastavuje `SpotMapView`).
    @ObservationIgnored var perform: (MapCameraCommand) -> Void = { _ in }

    var isTilted: Bool { pitch > 5 }

    /// Pod timto sklonem (stupne) se mapa po pusteni sama dosklopi na uplne plochou, at omylem nezustane
    /// v trosce 3D pri navratu dvema prsty dolu (Krystof 2026-12-04).
    static let snapFlatBelow: Double = 12

    /// Ma se mapa po pusteni dosnapovat na plochou? Ano jen pri malem, ale ne nulovem sklonu.
    static func snapsToFlat(pitch: Double) -> Bool {
        pitch > 0.5 && pitch < snapFlatBelow
    }
    /// Kompas je videt, kdyz je mapa sklopena nebo otocena.
    var showsCompass: Bool { Self.showsCompass(pitch: pitch, heading: heading) }

    static func showsCompass(pitch: Double, heading: Double) -> Bool {
        let h = heading.truncatingRemainder(dividingBy: 360)
        return pitch > 1 || min(abs(h), 360 - abs(h)) > 1
    }

    func update(pitch: Double, heading: Double) {
        if abs(pitch - self.pitch) > 0.5 || (pitch == 0) != (self.pitch == 0) { self.pitch = pitch }
        if abs(heading - self.heading) > 0.5 || (heading == 0) != (self.heading == 0) { self.heading = heading }
    }
}
