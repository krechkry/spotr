import SwiftUI
import MapKit
import CoreLocation
import Observation

/// Moje poloha na hlavni mape (od verze 1.2): povoleni a stav sledovani pro tlacitko.
/// Samotne sledovani dela `MKMapView` (`userTrackingMode`, modra tecka a kuzel smeru kresli MapKit).
/// Poloha se jen ukazuje na mape: nic se neuklada (ani do UserDefaults) a nikam neposila.
/// Pravidla tuknuti a ikonky jsou v `MyLocationRules.swift`.
@MainActor
@Observable
final class MyLocation: NSObject, CLLocationManagerDelegate {
    static let shared = MyLocation()

    /// Soucasne sledovani (hlasi ho mapa, i kdyz ho jezdec vypne posunem prstem).
    private(set) var tracking: LocationTracking = .off
    private(set) var permission: LocationPermission = .notAsked
    /// Otevrene vysvetleni (zakazana nebo omezena poloha).
    var explanation: LocationButtonAction?

    /// Prepne sledovani na mape (nastavuje `SpotMapView`).
    @ObservationIgnored var apply: (LocationTracking) -> Void = { _ in }
    /// Jen kvuli povoleni: polohu samu cte mapa.
    @ObservationIgnored private let manager = CLLocationManager()
    /// Appka se prave ptala na povoleni: po odpovedi rovnou ukazat polohu.
    @ObservationIgnored private var isAsking = false

    override init() {
        super.init()
        manager.delegate = self
        permission = Self.permission(of: manager.authorizationStatus)
    }

    /// Tuk na tlacitko.
    func tap() {
        permission = Self.permission(of: manager.authorizationStatus)
        let action = LocationButtonRule.action(permission: permission, tracking: tracking,
                                               headingAvailable: CLLocationManager.headingAvailable())
        switch action {
        case .ask:
            isAsking = true
            manager.requestWhenInUseAuthorization()
        case .explainDenied, .explainRestricted:
            explanation = action
        case .track(let mode):
            apply(mode)
        }
    }

    /// Mapa zmenila sledovani (tukem, posunem prstem, otevrenou kartou...).
    func trackingChanged(_ mode: LocationTracking) {
        if tracking != mode { tracking = mode }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.authorizationChanged(status) }
    }

    private func authorizationChanged(_ status: CLAuthorizationStatus) {
        let new = Self.permission(of: status)
        if permission != new { permission = new }
        if new == .denied || new == .restricted, tracking != .off { apply(.off) }
        guard isAsking, new != .notAsked else { return }
        isAsking = false
        if let mode = LocationButtonRule.afterAnswer(new) { apply(mode) }
    }

    nonisolated static func permission(of status: CLAuthorizationStatus) -> LocationPermission {
        switch status {
        case .notDetermined: .notAsked
        case .denied: .denied
        case .restricted: .restricted
        default: .allowed
        }
    }
}

extension LocationTracking {
    init(_ mode: MKUserTrackingMode) {
        switch mode {
        case .follow: self = .follow
        case .followWithHeading: self = .followWithHeading
        default: self = .off
        }
    }

    var mapKit: MKUserTrackingMode {
        switch self {
        case .off: .none
        case .follow: .follow
        case .followWithHeading: .followWithHeading
        }
    }
}

/// Kulate tlacitko vpravo dole nad "+" (pod kompasem): prazdna sipka = mapa za mnou nejede,
/// plna modra = jede za mnou, sipka s carou = i se smerem pohledu.
struct MyLocationButton: View {
    private var location: MyLocation { MyLocation.shared }

    var body: some View {
        Button {
            location.tap()
        } label: {
            Image(systemName: LocationButtonRule.symbol(permission: location.permission, tracking: location.tracking))
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(LocationButtonRule.isActive(location.tracking) ? Color.blue : Color.primary)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("My location")
        .accessibilityValue(Text(stateText))
        .alert(alertTitle, isPresented: isExplaining) {
            if location.explanation == .explainDenied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                }
                Button("Cancel", role: .cancel) {}
            } else {
                Button("OK", role: .cancel) {}
            }
        } message: {
            if location.explanation == .explainDenied {
                Text("To see where you are on the map, allow location for Spotr in Settings (While Using the App). Your location is only shown on the map, never saved or sent anywhere.")
            } else {
                Text("Location is restricted on this iPhone (for example by Screen Time), so Spotr can't show where you are.")
            }
        }
    }

    private var alertTitle: LocalizedStringKey { "Location is off for Spotr" }

    private var isExplaining: Binding<Bool> {
        Binding(get: { location.explanation != nil }, set: { if !$0 { location.explanation = nil } })
    }

    private var stateText: LocalizedStringKey {
        switch location.tracking {
        case .off: "Off"
        case .follow: "The map follows you"
        case .followWithHeading: "The map follows you and turns where you look"
        }
    }
}
