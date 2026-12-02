import SwiftUI
import MapKit

/// Mapa spotu. Pouziva `MKMapView`, protoze umi nativne shlukovat tisice anotaci
/// (SwiftUI `Map` to v iOS 17 neumi).
struct SpotMapView: UIViewRepresentable {
    var spots: [SpotPin]
    /// Letecka mapa (satelit se jmeny ulic) misto ztlumene obycejne mapy.
    var isAerial = false
    /// Kam mapu posunout (napr. na nove ulozeny spot). Kazdy novy pozadavek ma jine `id`.
    var focus: MapFocus? = nil
    var onSelect: (UUID) -> Void
    /// Tuknuti na shluk spotu skoro na stejnem miste (nejdou rozdelit priblizenim): vyber ze seznamu.
    var onSelectMany: ([UUID]) -> Void = { _ in }
    /// Vyrez mapy po kazdem posunuti (bez prekresleni SwiftUI).
    var onRegionChange: (MKCoordinateRegion) -> Void = { _ in }

    /// Zacatek: Praha z vysky, at jsou videt shluky.
    static let startRegion = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 50.083, longitude: 14.437),
        span: MKCoordinateSpan(latitudeDelta: 0.16, longitudeDelta: 0.16)
    )

    /// Podklad mapy. Obycejna je ztlumena bez restauraci, obchodu a dalsiho sumu, at vyniknou spoty.
    /// Letecka je satelit se jmeny ulic (hybrid), taky bez obchodu.
    static func configuration(isAerial: Bool) -> MKMapConfiguration {
        if isAerial {
            let config = MKHybridMapConfiguration(elevationStyle: .flat)
            config.pointOfInterestFilter = .excludingAll
            config.showsTraffic = false
            return config
        }
        let config = MKStandardMapConfiguration(elevationStyle: .flat, emphasisStyle: .muted)
        config.pointOfInterestFilter = .excludingAll
        config.showsTraffic = false
        return config
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelect: onSelect, onSelectMany: onSelectMany, onRegionChange: onRegionChange)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator

        map.preferredConfiguration = Self.configuration(isAerial: isAerial)
        context.coordinator.isAerial = isAerial
        map.pointOfInterestFilter = .excludingAll
        map.selectableMapFeatures = []
        map.showsUserLocation = false
        map.isPitchEnabled = false

        map.register(SpotAnnotationView.self, forAnnotationViewWithReuseIdentifier: SpotAnnotationView.reuseID)
        map.register(SpotClusterView.self, forAnnotationViewWithReuseIdentifier: SpotClusterView.reuseID)

        map.setRegion(Self.startRegion, animated: false)
        context.coordinator.level = MapZoomLevel(region: Self.startRegion)
        context.coordinator.sync(spots, on: map)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.onSelect = onSelect
        context.coordinator.onSelectMany = onSelectMany
        context.coordinator.onRegionChange = onRegionChange
        if context.coordinator.isAerial != isAerial {
            context.coordinator.isAerial = isAerial
            map.preferredConfiguration = Self.configuration(isAerial: isAerial)
        }
        context.coordinator.sync(spots, on: map)
        if let focus, focus.id != context.coordinator.lastFocusID {
            context.coordinator.lastFocusID = focus.id
            map.setRegion(focus.region, animated: true)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var onSelect: (UUID) -> Void
        var onSelectMany: ([UUID]) -> Void
        var onRegionChange: (MKCoordinateRegion) -> Void
        var lastFocusID: UUID?
        var isAerial = false
        var level: MapZoomLevel = .far
        /// Vzhled polozoomu (ikonky nebo tecky), drzi se i mimo stredni uroven, at se po navratu neprepina.
        var midStyle: MidZoomStyle = .dots
        private var pins: [UUID: SpotPin] = [:]
        private var annotations: [UUID: SpotAnnotation] = [:]

        init(onSelect: @escaping (UUID) -> Void, onSelectMany: @escaping ([UUID]) -> Void,
             onRegionChange: @escaping (MKCoordinateRegion) -> Void) {
            self.onSelect = onSelect
            self.onSelectMany = onSelectMany
            self.onRegionChange = onRegionChange
        }

        func mapView(_ map: MKMapView, regionDidChangeAnimated animated: Bool) {
            onRegionChange(map.region)
            // Pocet spotu ve vyrezu se prepocita az po dojeti mapy, ne pri kazdem pohybu prstu.
            updateMidStyle(on: map, animated: true)
        }

        /// Srovna anotace na mape se seznamem spotu: nove prida, smazane odebere, zmenene vymeni.
        func sync(_ newPins: [SpotPin], on map: MKMapView) {
            let incoming = Dictionary(newPins.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            var remove: [SpotAnnotation] = []
            var add: [SpotAnnotation] = []
            for (id, annotation) in annotations where incoming[id] != pins[id] {
                remove.append(annotation)
                annotations[id] = nil
            }
            for (id, pin) in incoming where annotations[id] == nil {
                let annotation = SpotAnnotation(pin)
                annotations[id] = annotation
                add.append(annotation)
            }
            pins = incoming
            if !remove.isEmpty { map.removeAnnotations(remove) }
            if !add.isEmpty { map.addAnnotations(add) }
            // Jiny filtr nebo nove spoty: ve vyrezu jich muze byt jinak.
            if !remove.isEmpty || !add.isEmpty { updateMidStyle(on: map, animated: true) }
        }

        // MARK: Zobrazeni podle priblizeni

        func mapViewDidChangeVisibleRegion(_ map: MKMapView) {
            let newLevel = MapZoomLevel(region: map.region)
            guard newLevel != level else { return }
            let old = level
            level = newLevel
            if newLevel == .mid {
                // Prichod do polozoomu: hned rozhodnout, jestli ikonky nebo tecky (bez prekresleni, to prijde nize).
                midStyle = midStyle.next(visible: visibleCount(on: map))
            }
            if old.clusters != newLevel.clusters {
                // Zapnuti nebo vypnuti shluku: MapKit cte `clusteringIdentifier` jen pri pridani anotace.
                let all = Array(annotations.values)
                map.removeAnnotations(all)
                map.addAnnotations(all)
            } else {
                // Jen jina velikost: staci prekreslit, co je videt.
                for annotation in annotations.values {
                    (map.view(for: annotation) as? SpotAnnotationView)?.configure(level: newLevel, midStyle: midStyle)
                }
            }
        }

        /// Kolik spotu je prave ve vyrezu mapy. Prochazi jen body v pameti, i s tisici spotu je to zlomek milisekundy.
        private func visibleCount(on map: MKMapView) -> Int {
            let rect = map.visibleMapRect
            var count = 0
            for pin in pins.values where rect.contains(MKMapPoint(CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude))) {
                count += 1
            }
            return count
        }

        /// V polozoomu prepne mezi ikonkami a teckami podle poctu spotu ve vyrezu (s rezervou, viz `MidZoomStyle`).
        func updateMidStyle(on map: MKMapView, animated: Bool) {
            guard level == .mid else { return }
            let style = midStyle.next(visible: visibleCount(on: map))
            guard style != midStyle else { return }
            midStyle = style
            let animate = animated && !UIAccessibility.isReduceMotionEnabled
            for annotation in annotations.values {
                guard let view = map.view(for: annotation) as? SpotAnnotationView else { continue }
                if animate {
                    UIView.transition(with: view, duration: 0.22, options: [.transitionCrossDissolve, .allowUserInteraction]) {
                        view.configure(level: .mid, midStyle: style)
                    }
                } else {
                    view.configure(level: .mid, midStyle: style)
                }
            }
        }

        func mapView(_ map: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            if let cluster = annotation as? MKClusterAnnotation {
                let view = map.dequeueReusableAnnotationView(withIdentifier: SpotClusterView.reuseID, for: cluster)
                (view as? SpotClusterView)?.configure()
                return view
            }
            guard annotation is SpotAnnotation else { return nil }
            let view = map.dequeueReusableAnnotationView(withIdentifier: SpotAnnotationView.reuseID, for: annotation)
            (view as? SpotAnnotationView)?.configure(level: level, midStyle: midStyle)
            return view
        }

        /// Pin pri objeveni "doskoci" na mapu.
        func mapView(_ map: MKMapView, didAdd views: [MKAnnotationView]) {
            guard !UIAccessibility.isReduceMotionEnabled else { return }
            for (i, view) in views.enumerated() {
                view.transform = CGAffineTransform(scaleX: 0.4, y: 0.4)
                UIView.animate(
                    withDuration: 0.42, delay: min(Double(i) * 0.012, 0.3),
                    usingSpringWithDamping: 0.55, initialSpringVelocity: 0.8,
                    options: [.allowUserInteraction]
                ) {
                    view.transform = .identity
                }
            }
        }

        // MARK: Tuknuti

        func mapView(_ map: MKMapView, didSelect annotation: MKAnnotation) {
            if let cluster = annotation as? MKClusterAnnotation {
                map.deselectAnnotation(cluster, animated: false)
                let members = cluster.memberAnnotations
                let lats = members.map(\.coordinate.latitude), lons = members.map(\.coordinate.longitude)
                let spread = max((lats.max() ?? 0) - (lats.min() ?? 0), (lons.max() ?? 0) - (lons.min() ?? 0))
                if map.region.span.latitudeDelta < 0.004, spread < 0.0002 {
                    // Spoty skoro na stejnem miste (do 20 m) uz zblizka nejdou rozdelit: vyber ze seznamu.
                    onSelectMany(members.compactMap { ($0 as? SpotAnnotation)?.id })
                } else if spread < 0.002 {
                    // Husty shluk (do 200 m): priblizit na ulici, at se ikonky rozestoupi.
                    let meters = max(spread * 111_000 * 2.5, 160)
                    map.setRegion(MKCoordinateRegion(center: cluster.coordinate, latitudinalMeters: meters, longitudinalMeters: meters), animated: true)
                } else {
                    // Priblizit tak, aby byly videt vsechny spoty ze shluku.
                    map.showAnnotations(members, animated: true)
                }
                return
            }
            if let spot = annotation as? SpotAnnotation {
                map.deselectAnnotation(spot, animated: false)
                onSelect(spot.id)
            }
        }
    }
}

/// Pozadavek na posunuti mapy. Spot ma byt videt v horni polovine, protoze dolni zakryje karta.
struct MapFocus: Equatable {
    let id = UUID()
    let region: MKCoordinateRegion

    static func onSpot(_ coordinate: CLLocationCoordinate2D, meters: CLLocationDistance = 500) -> MapFocus {
        let region = MKCoordinateRegion(center: coordinate, latitudinalMeters: meters, longitudinalMeters: meters)
        let shifted = CLLocationCoordinate2D(
            latitude: coordinate.latitude - region.span.latitudeDelta * 0.22,
            longitude: coordinate.longitude
        )
        return MapFocus(region: MKCoordinateRegion(center: shifted, span: region.span))
    }

    static func == (a: MapFocus, b: MapFocus) -> Bool { a.id == b.id }
}
