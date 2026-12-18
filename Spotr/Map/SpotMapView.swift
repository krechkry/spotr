import SwiftUI
import MapKit

/// Mapa spotu. Pouziva `MKMapView`, protoze umi nativne shlukovat tisice anotaci
/// (SwiftUI `Map` to v iOS 17 neumi).
struct SpotMapView: UIViewRepresentable {
    var spots: [SpotPin]
    /// Podklad: obycejna, letecka nebo vyskova mapa.
    var style: MapStyle = .standard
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
    /// Letecka je satelit se jmeny ulic (hybrid), taky bez obchodu. Obe s relefem a budovami od Applu,
    /// ve sklopene mape (3D) jsou videt kopce a domy. Vyskova mapa je plocha obycejna s barevnou vrstvou.
    static func configuration(style: MapStyle) -> MKMapConfiguration {
        if style == .satellite {
            let config = MKHybridMapConfiguration(elevationStyle: .realistic)
            config.pointOfInterestFilter = .excludingAll
            config.showsTraffic = false
            return config
        }
        let config = MKStandardMapConfiguration(elevationStyle: style == .elevation ? .flat : .realistic, emphasisStyle: .muted)
        config.pointOfInterestFilter = .excludingAll
        config.showsTraffic = false
        return config
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onSelect: onSelect, onSelectMany: onSelectMany, onRegionChange: onRegionChange)
    }

    func makeUIView(context: Context) -> MKMapView {
        MapPerf.start()
        let map = SizedMapView()
        map.delegate = context.coordinator

        map.preferredConfiguration = Self.configuration(style: style)
        context.coordinator.style = style
        map.pointOfInterestFilter = .excludingAll
        map.selectableMapFeatures = []
        // Modra tecka az po tuknuti na Moje poloha (`MyLocationButton`, od verze 1.2), ne hned po startu.
        map.showsUserLocation = false
        // Sklopeni dvema prsty nahoru (3D). Vyskova mapa je jen 2D. Kompas je vlastni (`MapCompassButton`).
        map.isPitchEnabled = style.allows3D
        map.showsCompass = false
        context.coordinator.map = map
        MapCameraState.shared.perform = { [weak coordinator = context.coordinator] command in
            coordinator?.perform(command)
        }
        // Tlacitko Moje poloha: sledovani polohy dela MapKit (od verze 1.2).
        MyLocation.shared.apply = { [weak coordinator = context.coordinator] mode in
            coordinator?.track(mode)
        }
        // Vybrany spot (otevrena karta) se zvetsi primo na pinu, bez prepoctu pinu (od 1.0.1).
        context.coordinator.pickedID = MapSelection.shared.spotID
        MapSelection.shared.onChange = { [weak coordinator = context.coordinator] id in
            coordinator?.pick(id)
        }
        // Otevrena karta: pin doprostred volne mapy nad ni, jen posunem (od verze 1.2).
        MapSelection.shared.onCenter = { [weak coordinator = context.coordinator] coordinate, top, cardTop in
            coordinator?.center(on: coordinate, top: top, cardTop: cardTop)
        }

        map.register(SpotAnnotationView.self, forAnnotationViewWithReuseIdentifier: SpotAnnotationView.reuseID)
        map.register(SpotClusterView.self, forAnnotationViewWithReuseIdentifier: SpotClusterView.reuseID)

        map.setRegion(Self.startRegion, animated: false)
        context.coordinator.level = MapZoomLevel(region: Self.startRegion)
        context.coordinator.sync(spots, on: map)
        context.coordinator.elevation.setOn(style == .elevation, map: map, region: Self.startRegion)
        // Spoty az s hotovou velikosti mapy (pri vytvoreni ma nulovou). Tester hlasil, ze se po startu
        // shluky neukazaly, dokud mapou nepohnul (2026-12-07): ted vyrez znovu, piny a vyrez i komunite.
        map.onFirstLayout = { [weak coordinator = context.coordinator, weak map] in
            guard let coordinator, let map else { return }
            coordinator.mapGotSize(map)
        }
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.onSelect = onSelect
        context.coordinator.onSelectMany = onSelectMany
        context.coordinator.onRegionChange = onRegionChange
        if context.coordinator.style != style {
            context.coordinator.style = style
            map.preferredConfiguration = Self.configuration(style: style)
            map.isPitchEnabled = style.allows3D
            if !style.allows3D { context.coordinator.perform(.flat) }
            context.coordinator.elevation.setOn(style == .elevation, map: map, region: Coordinator.flatRegion(of: map))
        }
        context.coordinator.sync(spots, on: map)
        if let focus, focus.id != context.coordinator.lastFocusID {
            context.coordinator.lastFocusID = focus.id
            // Mapa ma ukazat neco jineho (hledani, novy spot): sledovani polohy konci, jinak by utekla zpatky.
            context.coordinator.stopTracking()
            map.setRegion(focus.region, animated: true)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var onSelect: (UUID) -> Void
        var onSelectMany: ([UUID]) -> Void
        var onRegionChange: (MKCoordinateRegion) -> Void
        var lastFocusID: UUID?
        var style: MapStyle = .standard
        weak var map: MKMapView?
        /// Barevna vyskova vrstva (jen u vyskove mapy).
        let elevation = ElevationController()
        var level: MapZoomLevel = .far
        /// Vybrany spot (otevrena karta): jeho pin je o kousek vetsi (`SpotAnnotationView.setPicked`).
        var pickedID: UUID?
        /// Mapa uz ma velikost (po prvnim rozvrzeni). Do te doby se piny jen pamatuji.
        private var hasSize = false
        private var waitingPins: [SpotPin]?
        /// Posledni seznam pinu: stejny seznam se znovu neprochazi.
        private var lastPins: [SpotPin] = []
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
            let region = Self.flatRegion(of: map)
            #if DEBUG
            if MapPerf.isOn {
                print("MapRegion span=\(region.span.latitudeDelta)x\(region.span.longitudeDelta) bounds=\(map.bounds.size) tiles=\(Geohash.tiles(for: region)?.count ?? -1)")
            }
            #endif
            onRegionChange(region)
            elevation.regionChanged(region, map: map)
            // Skoro plocha mapa po pusteni: dosklopit na uplne plochou (smer severu zustava).
            // Ne pri sledovani polohy: novy vyrez by ho vypnul a pri chuzi by se mapa porad prenastavovala.
            if MapCameraState.snapsToFlat(pitch: map.camera.pitch),
               LocationButtonRule.allowsSnapToFlat(LocationTracking(map.userTrackingMode)) {
                let camera = map.camera
                let flat = MKMapCamera(lookingAtCenter: camera.centerCoordinate,
                                       fromDistance: camera.centerCoordinateDistance, pitch: 0, heading: camera.heading)
                map.setCamera(flat, animated: !UIAccessibility.isReduceMotionEnabled)
            }
        }

        func mapView(_ map: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if overlay === elevation.overlay { return elevation.makeRenderer() }
            return MKOverlayRenderer(overlay: overlay)
        }

        // MARK: 3D a kompas

        /// Sklopit do 3D, nebo zpet na plochou mapu na sever (tuk na kompas, volba v prepinaci mapy).
        func perform(_ command: MapCameraCommand) {
            guard let map else { return }
            let camera = map.camera
            let animate = !UIAccessibility.isReduceMotionEnabled
            switch command {
            case .tilt:
                guard style.allows3D else { return }
                stopTracking()
                let tilted = MKMapCamera(lookingAtCenter: camera.centerCoordinate,
                                         fromDistance: camera.centerCoordinateDistance,
                                         pitch: MapCameraState.tiltPitch, heading: camera.heading)
                map.setCamera(tilted, animated: animate)
            case .flat:
                // Sledovani polohy se smerem: kompas jen vrati sever nahoru a mapa jede za mnou dal (jako Apple Mapy).
                let tracking = LocationTracking(map.userTrackingMode)
                if LocationButtonRule.trackingAfterCompassTap(tracking, isTilted: camera.pitch > 0.5) == .follow {
                    map.setUserTrackingMode(.follow, animated: animate)
                    return
                }
                guard camera.pitch > 0.5 || camera.heading.truncatingRemainder(dividingBy: 360) != 0 else { return }
                // Srovnani kamery sledovani ukonci (jinak by MapKit mapu hned zase natocil a posunul).
                if tracking != .off { map.setUserTrackingMode(.none, animated: false) }
                let flat = MKMapCamera(lookingAtCenter: camera.centerCoordinate,
                                       fromDistance: camera.centerCoordinateDistance, pitch: 0, heading: 0)
                map.setCamera(flat, animated: animate)
            #if DEBUG
            case .demoMove(let dx, let dy, let zoom):
                var rect = map.visibleMapRect
                rect.origin.x += rect.width * dx
                rect.origin.y += rect.height * dy
                let width = rect.width / zoom, height = rect.height / zoom
                rect = MKMapRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height)
                map.setVisibleMapRect(rect, animated: true)
            case .demoSelect(let name):
                if let spot = annotations.values.first(where: { $0.name.localizedCaseInsensitiveContains(name) }) {
                    map.selectAnnotation(spot, animated: false)
                }
            case .demoPitch(let pitch):
                map.setCamera(MKMapCamera(lookingAtCenter: camera.centerCoordinate, fromDistance: camera.centerCoordinateDistance,
                                          pitch: pitch, heading: camera.heading), animated: true)
            #endif
            }
        }

        /// Vyrez, jako by mapa byla plocha a nesklopena: stred obrazovky a meritko uprostred.
        /// Ve sklopene mape je `map.region` obrovsky (az k obzoru), zoom spotu i stahovani komunity by se rozbily.
        static func flatRegion(of map: MKMapView) -> MKCoordinateRegion {
            guard map.camera.pitch > 0.5 || map.camera.heading != 0,
                  let perPoint = centerMapPointsPerScreenPoint(of: map) else { return map.region }
            return FlatView.region(center: MKMapPoint(map.centerCoordinate), size: map.bounds.size, mapPointsPerPoint: perPoint)
        }

        /// Kolik bodu mapy je jeden bod obrazovky uprostred (vodorovne, tam sklopeni nemeni meritko).
        private static func centerMapPointsPerScreenPoint(of map: MKMapView) -> Double? {
            let mid = CGPoint(x: map.bounds.midX, y: map.bounds.midY)
            let a = MKMapPoint(map.convert(CGPoint(x: mid.x - 50, y: mid.y), toCoordinateFrom: map))
            let b = MKMapPoint(map.convert(CGPoint(x: mid.x + 50, y: mid.y), toCoordinateFrom: map))
            let distance = hypot(b.x - a.x, b.y - a.y)
            return distance.isFinite && distance > 0 ? distance / 100 : nil
        }

        /// Srovna anotace na mape se seznamem spotu: nove prida, smazane odebere, zmenene vymeni.
        func sync(_ newPins: [SpotPin], on map: MKMapView) {
            guard hasSize else {
                waitingPins = newPins
                return
            }
            MapPerf.measure("sync") { syncNow(newPins, on: map) }
        }

        /// Mapa poprve dostala velikost: vyrez znovu (pri nulove velikosti ho MapKit nemusi spravne nastavit),
        /// pak piny a vyrez komunite, at se stahnou cizi spoty bez posunuti mapy.
        func mapGotSize(_ map: MKMapView) {
            guard !hasSize else { return }
            hasSize = true
            if map.region.span.latitudeDelta > SpotMapView.startRegion.span.latitudeDelta * 4 {
                map.setRegion(SpotMapView.startRegion, animated: false)
            }
            level = MapZoomLevel(region: Self.flatRegion(of: map))
            lastScale = Self.scale(of: map)
            if let waiting = waitingPins {
                waitingPins = nil
                sync(waiting, on: map)
            }
            let region = Self.flatRegion(of: map)
            onRegionChange(region)
            elevation.regionChanged(region, map: map)
        }

        private func syncNow(_ newPins: [SpotPin], on map: MKMapView) {
            // Stejne piny (SwiftUI prekreslilo obrazovku kvuli necemu jinemu): nic.
            guard newPins != lastPins else { return }
            lastPins = newPins
            let incoming = Dictionary(newPins.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            var remove: [SpotAnnotation] = []
            var add: [SpotAnnotation] = []
            var refreshed: [UUID] = []
            for (id, annotation) in annotations {
                guard let pin = incoming[id], let old = pins[id] else {
                    remove.append(annotation)
                    annotations[id] = nil
                    continue
                }
                switch PinChange.between(old, pin) {
                case .none: break
                case .refresh:
                    annotation.update(pin)
                    refreshed.append(id)
                case .replace:
                    remove.append(annotation)
                    annotations[id] = nil
                }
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
            reconfigure(refreshed, on: map, animated: false, force: true)
        }

        // MARK: Zobrazeni podle priblizeni

        func mapViewDidChangeVisibleRegion(_ map: MKMapView) {
            MapPerf.measure("region") { visibleRegionChanged(map) }
        }

        private func visibleRegionChanged(_ map: MKMapView) {
            MapCameraState.shared.update(pitch: map.camera.pitch, heading: map.camera.heading)
            let newLevel = MapZoomLevel(region: Self.flatRegion(of: map))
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
                // Zmena u zobrazenych pinu MapKit shodi (overeno 2026-12-07), proto odebrat a pridat.
                let all = Array(annotations.values)
                map.removeAnnotations(all)
                map.addAnnotations(all)
            } else {
                reconfigure(annotations.keys, on: map, animated: true)
            }
        }

        /// Body obrazovky na bod mapy (cim vic, tim je mapa priblizenejsi).
        private static func scale(of map: MKMapView) -> Double {
            if map.camera.pitch > 0.5 || map.camera.heading != 0 {
                // Sklopena nebo otocena mapa: meritko uprostred obrazovky (`visibleMapRect` saha az k obzoru).
                guard let perPoint = centerMapPointsPerScreenPoint(of: map) else { return 0 }
                return 1 / perPoint
            }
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
        private func reconfigure(_ ids: some Sequence<UUID>, on map: MKMapView, animated: Bool, force: Bool = false) {
            let animate = animated && !UIAccessibility.isReduceMotionEnabled
            for id in ids {
                guard let annotation = annotations[id],
                      let view = map.view(for: annotation) as? SpotAnnotationView else { continue }
                let icon = showsIcon(annotation)
                guard force || icon != view.showsIcon || view.level != level else { continue }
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
            MapPerf.measure("viewFor") { makeView(map, for: annotation) }
        }

        private func makeView(_ map: MKMapView, for annotation: MKAnnotation) -> MKAnnotationView? {
            if let cluster = annotation as? MKClusterAnnotation {
                // Velikost shluku hned: podle ni MapKit pocita rozestupy. Bez ni (jen v `prepareForDisplay`)
                // skladal shluky porad dokola i v klidu (overeno 2026-12-07).
                let view = map.dequeueReusableAnnotationView(withIdentifier: SpotClusterView.reuseID, for: cluster)
                (view as? SpotClusterView)?.configure()
                return view
            }
            guard annotation is SpotAnnotation else { return nil }
            let view = map.dequeueReusableAnnotationView(withIdentifier: SpotAnnotationView.reuseID, for: annotation)
            if let spot = annotation as? SpotAnnotation, let view = view as? SpotAnnotationView {
                view.setPicked(spot.id == pickedID, animated: false)
                view.configure(level: level, showsIcon: showsIcon(spot))
            }
            return view
        }

        /// Novy vybrany spot: stary pin zpet, novy zvetsit. Jen dva piny, nic se neprepocitava.
        func pick(_ id: UUID?) {
            guard id != pickedID else { return }
            let old = pickedID
            pickedID = id
            guard let map else { return }
            for (spotID, picked) in [(old, false), (id, true)] {
                guard let spotID, let annotation = annotations[spotID],
                      let view = map.view(for: annotation) as? SpotAnnotationView else { continue }
                view.setPicked(picked, animated: true)
            }
        }

        /// Posune mapu (bez zmeny zoomu), at je bod doprostred volne mapy mezi listou nahore a kartou.
        /// `top` a `cardTop` jsou v souradnicich okna.
        func center(on coordinate: CLLocationCoordinate2D, top: CGFloat, cardTop: CGFloat) {
            guard let map, hasSize else { return }
            // Otevrena karta: mapa ukazuje spot, ne mne (sledovani polohy by ji tahalo zpatky).
            stopTracking()
            let top = map.convert(CGPoint(x: 0, y: top), from: nil).y
            let cardTop = map.convert(CGPoint(x: 0, y: cardTop), from: nil).y
            guard let target = MapCentering.target(top: top, cardTop: min(cardTop, map.bounds.maxY), width: map.bounds.width),
                  let shift = MapCentering.shift(pin: map.convert(coordinate, toPointTo: map), target: target) else { return }
            let center = map.convert(CGPoint(x: map.bounds.midX + shift.dx, y: map.bounds.midY + shift.dy), toCoordinateFrom: map)
            guard CLLocationCoordinate2DIsValid(center) else { return }
            map.setCenter(center, animated: !UIAccessibility.isReduceMotionEnabled)
        }

        // MARK: Moje poloha (od verze 1.2)

        /// Zapne nebo prepne sledovani polohy (tlacitko Moje poloha). Modra tecka pak zustane videt.
        func track(_ mode: LocationTracking) {
            guard let map else { return }
            if mode != .off { map.showsUserLocation = true }
            map.setUserTrackingMode(mode.mapKit, animated: !UIAccessibility.isReduceMotionEnabled)
        }

        /// Mapa ma ukazat neco jineho nez mne: sledovani vypnout (tecka zustane).
        func stopTracking() {
            guard let map, map.userTrackingMode != .none else { return }
            map.setUserTrackingMode(.none, animated: false)
        }

        /// Sledovani se zmenilo (i posunem prstem, ten ho vypne): tlacitko se prepne.
        func mapView(_ map: MKMapView, didChange mode: MKUserTrackingMode, animated: Bool) {
            MyLocation.shared.trackingChanged(LocationTracking(mode))
        }

        /// Pin pri objeveni "doskoci" na mapu.
        func mapView(_ map: MKMapView, didAdd views: [MKAnnotationView]) {
            // Modra tecka: bez bubliny "Moje poloha" po tuknuti a bez doskoku. Nad piny spotu (ty maji 0 az asi 710),
            // jen vybrany pin (otevrena karta, `.max`) je jeste vys.
            for view in views where view.annotation is MKUserLocation {
                view.canShowCallout = false
                view.zPriority = MKAnnotationViewZPriority(rawValue: 900)
            }
            let views = views.filter { !($0.annotation is MKUserLocation) }
            // Velka davka (start, prepnuti shluku, stazene dlazdice): bez animace, stovky animaci zasekavaly mapu.
            guard !UIAccessibility.isReduceMotionEnabled, views.count <= Self.maxAnimatedViews else { return }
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

        /// Nejvic pinu, ktere pri objeveni jeste doskoci.
        static let maxAnimatedViews = 40

        // MARK: Tuknuti

        func mapView(_ map: MKMapView, didSelect annotation: MKAnnotation) {
            // Modra tecka neni spot: tuk na ni nic neotevre.
            if annotation is MKUserLocation {
                map.deselectAnnotation(annotation, animated: false)
                return
            }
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

/// Ktery spot ma otevrenou kartu. Hlavni obrazovka ho sem jen zapise a mapa zvetsi jeho pin.
/// Schvalne ne SwiftUI stav: zmena nesmi prekreslit `SpotMapLayer` ani prepocitat piny (vykon s tisici spotu).
@MainActor
final class MapSelection {
    static let shared = MapSelection()
    var onChange: ((UUID?) -> Void)?
    var spotID: UUID? {
        didSet { if spotID != oldValue { onChange?(spotID) } }
    }

    // MARK: Vycentrovani nad kartou (od verze 1.2)

    /// Mapa posune bod na `MapCentering.target` (pin doprostred volne mapy nad kartou).
    var onCenter: ((CLLocationCoordinate2D, _ top: CGFloat, _ cardTop: CGFloat) -> Void)?
    /// Spodni okraj listy nahore v souradnicich okna (meri `ContentView.topBar`).
    var topBarBottom: CGFloat = 0
    /// Horni okraj otevrene karty v souradnicich okna, bez karty `nil` (meri karta).
    var cardTop: CGFloat? {
        didSet {
            guard cardTop != oldValue, pending != nil, cardTop != nil else { return }
            // Karta se jeste posouva (vyjizdi, meni vysku): pockat, az se zastavi.
            schedule(after: 0.08)
        }
    }
    private var pending: CLLocationCoordinate2D?
    private var work: DispatchWorkItem?

    /// Otevrena karta spotu na `coordinate`: az bude znat vyska karty, mapa se posune.
    func center(on coordinate: CLLocationCoordinate2D, after delay: TimeInterval = 0.05) {
        pending = coordinate
        if cardTop != nil { schedule(after: delay) }
    }

    /// Karta se zavrela: nic neposouvat.
    func cancelCentering() {
        pending = nil
        work?.cancel()
    }

    private func schedule(after delay: TimeInterval) {
        work?.cancel()
        let item = DispatchWorkItem { [weak self] in
            guard let self, let coordinate = self.pending, let cardTop = self.cardTop else { return }
            self.pending = nil
            self.onCenter?(coordinate, self.topBarBottom, cardTop)
        }
        work = item
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
    }
}

/// `MKMapView`, ktery jednou rekne, ze uz ma skutecnou velikost (po prvnim rozvrzeni).
final class SizedMapView: MKMapView {
    var onFirstLayout: (() -> Void)?

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, bounds.height > 0, let action = onFirstLayout else { return }
        onFirstLayout = nil
        // Az po dokonceni rozvrzeni (nastaveni vyrezu uvnitr layoutSubviews MapKit nema rad).
        DispatchQueue.main.async(execute: action)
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
