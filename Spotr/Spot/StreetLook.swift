import SwiftUI
import MapKit

/// Pohled z ulice na karte spotu: nahled Apple Look Around (jen kdyz tam Apple ma pokryti)
/// a tlacitko, ktere otevre Google Street View na miste spotu.
/// Pracuje jen se souradnicemi spotu, nikdy s polohou uzivatele.
struct StreetLookSection: View {
    let latitude: Double
    let longitude: Double

    /// Scena Look Around. Nacita se az pri otevreni karty, `nil` = neni pokryti (nebo se jeste nacita).
    @State private var scene: MKLookAroundScene?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let scene {
                Text("Pohled z ulice")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                // Tuk na nahled otevre Look Around pres celou obrazovku.
                LookAroundPreview(initialScene: scene, allowsNavigation: true, showsRoadLabels: true,
                                  pointsOfInterest: .excludingAll, badgePosition: .bottomTrailing)
                    .frame(height: 170)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .transition(.opacity)
            }
            Button {
                UIApplication.shared.open(StreetView.googleURL(latitude: latitude, longitude: longitude))
            } label: {
                Label("Otevřít ve Street View", systemImage: "binoculars.fill")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .foregroundStyle(Color.accentColor)
                    .background(Color(uiColor: .secondarySystemFill),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .animation(.smooth(duration: 0.25), value: scene != nil)
        .task(id: "\(latitude),\(longitude)") {
            scene = nil
            let request = MKLookAroundSceneRequest(
                coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
            )
            // Bez pokryti nebo bez internetu prijde chyba nebo nil: sekce se proste neukaze.
            scene = try? await request.scene
        }
    }
}

/// Odkazy na Google Street View (verejny odkaz bez API klice a bez knihoven).
enum StreetView {
    /// Otevre appku Google Maps, kdyz je v telefonu, jinak web, rovnou v pohledu z ulice na danem miste.
    static func googleURL(latitude: Double, longitude: Double) -> URL {
        let viewpoint = String(format: "%.6f,%.6f", latitude, longitude)
        return URL(string: "https://www.google.com/maps/@?api=1&map_action=pano&viewpoint=\(viewpoint)")!
    }
}
