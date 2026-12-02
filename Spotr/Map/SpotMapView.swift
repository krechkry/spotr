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
        private var pins: [UUID: SpotPin] = [:]
        private var annotations: [UUID: SpotAnnotation] = [:]
        /// Vzdalenost kazdeho spotu k nejblizsimu sousedovi v ikonkach pri meritku 1 (`IconRoom.nearestReach`).
        /// Pocita se jen pri zmene spotu, pri zoomu se jen nasobi meritkem.
        private var reach: [UUID: Double] = [:]
        /// Spoty, ktere maji na obrazovce misto na ikonku (pamet kvuli rezerve mezi prahy, at to neblika).
        private var roomy: Set<UUID> = []
        /// Meritko pri poslednim rozhodnuti (body obrazovky na bod mapy).
        private var lastScale: Double = 0

        init(onSelect: @escaping (UUID) -> Void, onSelectMany: @escaping ([UUID]) -> Void,
             onRegionChange: @escaping (MKCoordinateRegion) -> Void) {
            self.onSelect = onSelect
            self.onSelectMany = onSelectMany
            self.onRegionChange = onRegionChange
        }

        func mapView(_ map: MKMapView, regionDidChangeAnimated animated: Bool) {
            onRegionChange(map.region)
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
            var changed: [UUID] = []
            if !remove.isEmpty || !add.isEmpty {
                // Jiny filtr nebo nove spoty: jini sousede. Napred spocitat, at nove piny hned vi, jestli ikonka.
                recomputeReach()
                if lastScale > 0 { changed = updateRoom(scale: lastScale) }
            }
            if !remove.isEmpty { map.removeAnnotations(remove) }
            if !add.isEmpty { map.addAnnotations(add) }
            reconfigure(changed, on: map, animated: true)
        }

        // MARK: Zobrazeni podle priblizeni

        func mapViewDidChangeVisibleRegion(_ map: MKMapView) {
            let newLevel = MapZoomLevel(region: map.region)
            // Misto na obrazovce se meni jen se zoomem: posouvani mapy nic neprepina.
            let scale = Self.scale(of: map)
            var changed: [UUID] = []
            if scale > 0, lastScale == 0 || abs(scale / lastScale - 1) > 0.02 {
                changed = updateRoom(scale: scale)
            }
            guard newLevel != level else {
                if level == .mid { reconfigure(changed, on: map, animated: true) }
                return
            }
            let old = level
            level = newLevel
            if old.clusters != newLevel.clusters {
                // Zapnuti nebo vypnuti shluku: MapKit cte `clusteringIdentifier` jen pri pridani anotace.
                let all = Array(annotations.values)
                map.removeAnnotations(all)
                map.addAnnotations(all)
            } else {
                reconfigure(annotations.keys, on: map, animated: true)
            }
        }

        /// Body obrazovky na bod mapy (cim vic, tim je mapa priblizenejsi).
        private static func scale(of map: MKMapView) -> Double {
            let width = map.visibleMapRect.size.width
            return width > 0 ? Double(map.bounds.width) / width : 0
        }

        /// Nejblizsi sousede vsech spotu (jen pri zmene spotu). Tisice spotu jsou par milisekund.
        private func recomputeReach() {
            let ids = Array(pins.keys)
            let points = ids.map { id -> MKMapPoint in
                let pin = pins[id]!
                return MKMapPoint(CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude))
            }
            reach = Dictionary(uniqueKeysWithValues: zip(ids, IconRoom.nearestReach(points)))
            roomy.formIntersection(reach.keys)
        }

        /// Rozhodne pro vsechny spoty, jestli maji pri tomhle meritku misto na ikonku. Vrati ty, u kterych se to zmenilo.
        private func updateRoom(scale: Double) -> [UUID] {
            lastScale = scale
            var changed: [UUID] = []
            for (id, reach) in reach {
                let was = roomy.contains(id)
                let now = IconRoom.showsIcon(room: IconRoom.room(reach: reach, scale: scale), wasIcon: was)
                guard now != was else { continue }
                if now { roomy.insert(id) } else { roomy.remove(id) }
                changed.append(id)
            }
            return changed
        }

        private func showsIcon(_ spot: SpotAnnotation) -> Bool {
            level.showsIcon(badge: spot.badge, hasRoom: roomy.contains(spot.id))
        }

        /// Prekresli spoty, ktere maji view (jsou videt nebo blizko), jen kdyz se u nich neco zmenilo.
        private func reconfigure(_ ids: some Sequence<UUID>, on map: MKMapView, animated: Bool) {
            let animate = animated && !UIAccessibility.isReduceMotionEnabled
            for id in ids {
                guard let annotation = annotations[id],
                      let view = map.view(for: annotation) as? SpotAnnotationView else { continue }
                let icon = showsIcon(annotation)
                guard icon != view.showsIcon || view.level != level else { continue }
                if animate && icon != view.showsIcon {
                    // Tecka a ikonka se kratce prolnou.
                    UIView.transition(with: view, duration: 0.2, options: [.transitionCrossDissolve, .allowUserInteraction]) {
                        view.configure(level: self.level, showsIcon: icon)
                    }
                } else {
                    view.configure(level: level, showsIcon: icon)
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
            if let spot = annotation as? SpotAnnotation {
                (view as? SpotAnnotationView)?.configure(level: level, showsIcon: showsIcon(spot))
            }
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
                if spread < 0.002 {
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
                // Spoty skoro na stejnem miste (na obrazovce do 10 bodu) se pod sebou nedaji trefit: vyber ze seznamu.
                let stacked = stackedSpots(around: spot, on: map)
                if stacked.count > 1 {
                    onSelectMany(stacked)
                } else {
                    onSelect(spot.id)
                }
            }
        }

        private func stackedSpots(around spot: SpotAnnotation, on map: MKMapView) -> [UUID] {
            let center = map.convert(spot.coordinate, toPointTo: map)
            var ids = [spot.id]
            for case let other as SpotAnnotation in map.annotations(in: map.visibleMapRect) where other.id != spot.id {
                let p = map.convert(other.coordinate, toPointTo: map)
                if hypot(p.x - center.x, p.y - center.y) < 10 { ids.append(other.id) }
            }
            return ids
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
