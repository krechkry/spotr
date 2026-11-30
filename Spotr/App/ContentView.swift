import SwiftUI
import SwiftData
import PhotosUI
import MapKit

/// Hlavni obrazovka: mapa pres celou obrazovku, po tuknuti na spot karta zespodu,
/// nahore menu, letecka mapa a filtr, vpravo dole tlacitko na pridani spotu (z fotky nebo rovnou pin na mape).
struct ContentView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query private var spots: [Spot]
    @State private var selectedID: UUID?
    /// Spot ke smazani. Maze se az po zavreni karty, aby na nej uz nic nesahalo.
    @State private var pendingDelete: Spot?
    /// Vyska karty. Kazdy spot se otevre na pul obrazovky, vytazenim nahoru je pres celou.
    @State private var detent: PresentationDetent = .medium

    // Pridani spotu (krok 1.3)
    @State private var addRequest: AddRequest?
    @State private var isPickingPhoto = false
    @State private var pickedItems: [PhotosPickerItem] = []
    @State private var isLoadingPhoto = false
    /// Vybrano vic fotek: ceka se na odpoved "Jeden spot, nebo vic spotu?".
    @State private var choosingBatch: [NewSpotPhoto]?
    /// Vic spotu z vic fotek, kontrola pred ulozenim.
    @State private var batchRequest: BatchRequest?
    /// Fotky bez polohy z vic fotek: davaji se na mapu rucne, jedna po druhe.
    @State private var placeQueue: [NewSpotPhoto] = []
    @State private var mapFocus: MapFocus?
    /// Posledni vyrez mapy. Obycejna trida, aby posouvani mapy neprekreslovalo celou obrazovku.
    @State private var regionKeeper = RegionKeeper()

    // Import (krok 1.4)
    @State private var importRequest: ImportRequest?
    @State private var photoDownloader = ImportPhotoDownloader()
    @State private var toast: String?
    /// Spoty na jednom miste, ze kterych se vybira (tuknuti na shluk zblizka).
    @State private var stackedIDs: [UUID] = []

    // Filtr (krok 1.5)
    /// Filtr si appka pamatuje i po zavreni.
    @State private var filter = SpotFilter.load()
    @State private var isFilterOpen = false
    /// Burger menu vlevo nahore.
    @State private var isMenuOpen = false

    /// Letecka mapa, appka si volbu pamatuje.
    @AppStorage("map.isAerial") private var isAerial = false

    var body: some View {
        SpotMapView(
            spots: visibleSpots.map(SpotPin.init),
            isAerial: isAerial,
            focus: mapFocus,
            onSelect: { id in
                detent = .medium
                selectedID = id
            },
            onSelectMany: { ids in stackedIDs = ids },
            onRegionChange: { regionKeeper.region = $0 }
        )
        .ignoresSafeArea()
        .overlay(alignment: .bottomTrailing) {
            AddSpotButton(isLoading: isLoadingPhoto) {
                isPickingPhoto = true
            } fromMap: {
                startAdding(photo: nil)
            } importMap: {
                startImport(file: nil)
            }
            .padding(.trailing, 18)
            .padding(.bottom, 12)
        }
        .overlay(alignment: .top) {
            VStack(spacing: 8) {
                HStack(spacing: 10) {
                    MenuButton { openSheet { setMenu(open: true) } }
                    Spacer()
                    MapStyleButton(isAerial: $isAerial)
                    FilterButton(filter: filter) { openFilter() }
                }
                .padding(.horizontal, 14)
                if filter.isActive {
                    FilterSummary(shown: visibleSpots.count, total: spots.count) {
                        withAnimation(.snappy(duration: 0.2)) { filter = SpotFilter() }
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                }
                ImportBanner(message: toast, downloader: photoDownloader)
                    .allowsHitTesting(false)
            }
            .padding(.top, 4)
            .animation(.snappy(duration: 0.2), value: filter.isActive)
        }
        .onChange(of: filter) { _, newValue in newValue.save() }
        .sheet(isPresented: $isFilterOpen) {
            FilterSheet(filter: $filter, spots: spots)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .confirmationDialog("Spots in one place", isPresented: isChoosingStacked, titleVisibility: .visible) {
            ForEach(stackedSpots) { spot in
                Button("\(spot.name) (\(spot.type.name))") {
                    detent = .medium
                    selectedID = spot.id
                }
            }
            Button("Cancel", role: .cancel) {}
        }
        // Import: odkaz nebo soubor, pak kontrola a ulozeni.
        .sheet(item: $importRequest) { request in
            ImportSheet(initialFile: request.file, initialLink: request.link) { summary in
                finishImport(summary)
            }
        }
        // Karta zustava otevrena a pri tuknuti na jiny spot jen vymeni obsah.
        .sheet(isPresented: isCardPresented, onDismiss: deletePending) {
            Group {
                if let spot = selectedSpot {
                    SpotCard(spot: spot) {
                        pendingDelete = spot
                        selectedID = nil
                    }
                    .id(spot.id)
                }
            }
            .presentationDetents([.medium, .large], selection: $detent)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
            // Plne pozadi misto pruhledneho skla, at mapa neprosvita pod textem.
            .presentationBackground(Color(uiColor: .systemBackground))
            .presentationCornerRadius(28)
            .presentationDragIndicator(.visible)
        }
        // Systemovy vyber fotek: appka nepotrebuje pristup ke galerii. `.current` = original bez prevodu,
        // aby zustala poloha v EXIF. Jde vybrat i vic fotek (cele album spotu).
        .photosPicker(
            isPresented: $isPickingPhoto,
            selection: $pickedItems,
            maxSelectionCount: 100,
            selectionBehavior: .ordered,
            matching: .images,
            preferredItemEncoding: .current
        )
        .onChange(of: pickedItems) { _, items in
            guard !items.isEmpty else { return }
            pickedItems = []
            isLoadingPhoto = true
            Task {
                var photos: [NewSpotPhoto] = []
                for item in items {
                    if let photo = await NewSpotPhoto.load(item) { photos.append(photo) }
                }
                isLoadingPhoto = false
                receive(photos)
            }
        }
        // Vic fotek: jeden spot, nebo vic spotu?
        .confirmationDialog(
            batchQuestion,
            isPresented: isChoosingBatch,
            titleVisibility: .visible,
            presenting: choosingBatch
        ) { photos in
            let groups = Self.spotCount(photos)
            Button(groups > 1 ? String(localized: "Several spots (\(CountText.spots(groups)) by location)") : String(localized: "Several spots")) {
                startBatch(photos)
            }
            Button("One spot with all the photos") {
                startAdding(photos: photos)
            }
            Button("Cancel", role: .cancel) {
                for photo in photos { photo.discard() }
            }
        } message: { photos in
            Text(batchMessage(photos))
        }
        // Dolazovani pinu je vrstva nad mapou, ne samostatne okno: otevira se hned po zavreni
        // vyberu fotek a modalni okno by v te chvili dostalo spatne okraje displeje.
        .overlay {
            if let request = addRequest {
                PinPlacer(request: request) {
                    withAnimation(.smooth(duration: 0.3)) { addRequest = nil }
                    placeNextFromQueue()
                } onSave: { spot in
                    withAnimation(.smooth(duration: 0.3)) { addRequest = nil }
                    if placeQueue.isEmpty {
                        showNewSpot(spot)
                    } else {
                        placeNextFromQueue()
                    }
                }
                .id(request.id)
                .transition(.move(edge: .bottom))
            }
        }
        .overlay {
            if let request = batchRequest {
                BatchAddView(request: request) {
                    withAnimation(.smooth(duration: 0.3)) { batchRequest = nil }
                } onSave: { result in
                    withAnimation(.smooth(duration: 0.3)) { batchRequest = nil }
                    finishBatch(result)
                }
                .id(request.id)
                .transition(.move(edge: .bottom))
            }
        }
        // Burger menu: vyjede zleva pres celou obrazovku, nad vsim ostatnim na mape.
        .overlay {
            if isMenuOpen {
                AppMenu {
                    setMenu(open: false)
                } importMap: {
                    // Import se otevre, az menu odjede.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { startImport(file: nil) }
                }
                .transition(.move(edge: .leading))
            }
        }
        // Fotka ze "Sdilet > Spotr" (Share Extension) ceka ve sdilene slozce.
        .onOpenURL { url in
            if url.isFileURL {
                // "Otevrit ve Spotr" ze Souboru nebo z jine appky
                startImport(file: url)
            } else if url.scheme == SharedInbox.openURL.scheme {
                takeSharedPhoto()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                takeSharedPhoto()
                photoDownloader.start(context: context)
            }
        }
        .onAppear {
            NewSpotPhoto.cleanTempFolder()
            photoDownloader.start(context: context)
            #if DEBUG
            // Jen pro testovani v simulatoru: `-openFirstSpot` rovnou otevre kartu prvniho spotu,
            // `-openFilter` otevre filtr, `-openMenu` burger menu, `-addSpot` otevre pridani spotu bez fotky, `-importSpots` import, `-importURL <odkaz>`
            // a `-importFile <cesta>` rovnou nactou odkaz nebo soubor, `-addPhotos <slozka>` vezme vsechny fotky ze slozky.
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-openFirstSpot") {
                selectedID = spots.sorted { $0.name < $1.name }.first?.id
            } else if args.contains("-openFilter") {
                isFilterOpen = true
            } else if args.contains("-openMenu") {
                setMenu(open: true)
            } else if args.contains("-addSpot") {
                startAdding(photo: nil)
            } else if args.contains("-importSpots") {
                startImport(file: nil)
            } else if let i = args.firstIndex(of: "-importURL"), i + 1 < args.count {
                importRequest = ImportRequest(file: nil, link: args[i + 1])
            } else if let i = args.firstIndex(of: "-importFile"), i + 1 < args.count {
                importRequest = ImportRequest(file: URL(fileURLWithPath: args[i + 1]))
            } else if let i = args.firstIndex(of: "-addPhotos"), i + 1 < args.count {
                // Vsechny fotky ze slozky na Macu, jako by se vybraly najednou.
                addPhotos(fromFolder: URL(fileURLWithPath: args[i + 1]))
            }
            #endif
        }
    }

    /// Spoty, ktere projdou filtrem.
    private var visibleSpots: [Spot] {
        filter.isActive ? spots.filter(filter.matches) : spots
    }

    private func setMenu(open: Bool) {
        withAnimation(.smooth(duration: 0.3)) { isMenuOpen = open }
    }

    private func openFilter() {
        openSheet { isFilterOpen = true }
    }

    /// Otevre okno (filtr, menu). Karta spotu je taky okno, musi napred zmizet.
    private func openSheet(_ open: @escaping () -> Void) {
        if selectedID != nil {
            selectedID = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { open() }
        } else {
            open()
        }
    }

    private var selectedSpot: Spot? {
        guard let selectedID else { return nil }
        return spots.first { $0.id == selectedID }
    }

    private var stackedSpots: [Spot] {
        stackedIDs.compactMap { id in spots.first { $0.id == id } }.sorted { $0.name < $1.name }
    }

    private var isChoosingStacked: Binding<Bool> {
        Binding(get: { !stackedIDs.isEmpty }, set: { if !$0 { stackedIDs = [] } })
    }

    private var isCardPresented: Binding<Bool> {
        Binding(
            get: { selectedSpot != nil },
            set: { if !$0 { selectedID = nil } }
        )
    }

    // MARK: Pridani spotu

    private func startAdding(photo: NewSpotPhoto?) {
        startAdding(photos: photo.map { [$0] } ?? [])
    }

    /// Jeden spot z jedne nebo vic fotek. Titulni je prvni fotka s polohou (podle ni se otevre mapa).
    private func startAdding(photos: [NewSpotPhoto]) {
        let region = regionKeeper.region
        var ordered = photos
        if let i = ordered.firstIndex(where: { $0.coordinate != nil }), i > 0 {
            ordered.insert(ordered.remove(at: i), at: 0)
        }
        let photo = ordered.first
        let around = photo?.coordinate ?? region.center
        // Spoty do zhruba 3 km kolem mista, at jsou na satelitu videt (a nevznikaji duplicity).
        let nearbyRegion = MKCoordinateRegion.around(around, meters: 6000)
        let nearby = spots.lazy
            .filter { nearbyRegion.contains($0.coordinate) }
            .prefix(400)
            .map(SpotPin.init)
        let request = AddRequest(photo: photo, morePhotos: Array(ordered.dropFirst()), fallbackRegion: region, nearby: Array(nearby))
        if selectedID != nil {
            // Karta je nad vsim, musi napred zmizet.
            selectedID = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { present(request) }
        } else {
            present(request)
        }
    }

    private func present(_ request: AddRequest) {
        // Fotka ze "Sdilet > Spotr" muze prijit i pri otevrenem menu.
        if isMenuOpen { setMenu(open: false) }
        withAnimation(.smooth(duration: 0.35)) { addRequest = request }
    }

    private func takeSharedPhoto() {
        guard addRequest == nil, batchRequest == nil, choosingBatch == nil, !isLoadingPhoto else { return }
        let files = SharedInbox.takeNewest(into: NewSpotPhoto.tempFolder)
        guard !files.isEmpty else { return }
        isLoadingPhoto = true
        Task {
            var photos: [NewSpotPhoto] = []
            for file in files { photos.append(await NewSpotPhoto.read(file: file)) }
            isLoadingPhoto = false
            receive(photos)
        }
    }

    // MARK: Vic fotek najednou

    /// Fotky z vyberu nebo ze sdileni: jedna rovnou na mapu, u vic se appka zepta.
    private func receive(_ photos: [NewSpotPhoto]) {
        switch photos.count {
        case 0: return
        case 1: startAdding(photo: photos[0])
        default:
            if selectedID != nil {
                selectedID = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { choosingBatch = photos }
            } else {
                choosingBatch = photos
            }
        }
    }

    private var isChoosingBatch: Binding<Bool> {
        Binding(get: { choosingBatch != nil }, set: { if !$0 { choosingBatch = nil } })
    }

    private var batchQuestion: String {
        String(localized: "\(CountText.photos(choosingBatch?.count ?? 0)). One spot or several?")
    }

    private func batchMessage(_ photos: [NewSpotPhoto]) -> String {
        let groups = Self.spotCount(photos)
        let missing = photos.filter { $0.coordinate == nil }.count
        var text = groups > 1
            ? String(localized: "Going by the photo locations, that looks like \(CountText.spots(groups)). Photos within 30 m of each other count as one spot, you can check them before saving.")
            : String(localized: "Going by the photo locations, that looks like one spot.")
        if missing > 0 { text += " " + String(localized: "No location: \(CountText.photos(missing)).") }
        return text
    }

    /// Kolik spotu z fotek podle polohy vyjde (fotka bez polohy = vlastni spot).
    private static func spotCount(_ photos: [NewSpotPhoto]) -> Int {
        let result = PhotoGrouper.group(photos.map {
            PhotoGrouper.Item(latitude: $0.coordinate?.latitude, longitude: $0.coordinate?.longitude, date: $0.date)
        })
        return result.groups.count + result.withoutLocation.count
    }

    private func startBatch(_ photos: [NewSpotPhoto]) {
        // Jen fotky bez polohy: neni co seskupovat, rovnou na mapu jedna po druhe.
        if photos.allSatisfy({ $0.coordinate == nil }) {
            placeQueue = photos
            placeNextFromQueue()
            return
        }
        let existing = spots.map {
            DuplicateFinder.Existing(id: $0.id, name: $0.name, latitude: $0.latitude, longitude: $0.longitude)
        }
        if isMenuOpen { setMenu(open: false) }
        withAnimation(.smooth(duration: 0.35)) {
            batchRequest = BatchRequest(photos: photos, existing: existing)
        }
    }

    private func finishBatch(_ result: BatchResult) {
        let touched = result.added + result.merged
        if !touched.isEmpty {
            if result.added.contains(where: { !filter.matches($0) }) { filter = SpotFilter() }
            mapFocus = MapFocus(region: Self.region(around: touched.map(\.coordinate)))
        }
        var parts: [String] = []
        if !result.added.isEmpty { parts.append(String(localized: "New spots: \(result.added.count)")) }
        if !result.merged.isEmpty { parts.append(String(localized: "photos added to \(CountText.spots(result.merged.count))")) }
        if !parts.isEmpty {
            let text = parts.joined(separator: ", ")
            showToast(text.prefix(1).uppercased() + text.dropFirst())
        }
        placeQueue = result.toPlace
        if !placeQueue.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { placeNextFromQueue() }
        }
    }

    /// Dalsi fotka bez polohy na rucni umisteni.
    private func placeNextFromQueue() {
        guard addRequest == nil, !placeQueue.isEmpty else { return }
        let next = placeQueue.removeFirst()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { startAdding(photo: next) }
    }

    private static func region(around coords: [CLLocationCoordinate2D]) -> MKCoordinateRegion {
        let lats = coords.map(\.latitude), lons = coords.map(\.longitude)
        let center = CLLocationCoordinate2D(
            latitude: (lats.min()! + lats.max()!) / 2,
            longitude: (lons.min()! + lons.max()!) / 2
        )
        let span = MKCoordinateSpan(
            latitudeDelta: max((lats.max()! - lats.min()!) * 1.4, 0.006),
            longitudeDelta: max((lons.max()! - lons.min()!) * 1.4, 0.006)
        )
        return MKCoordinateRegion(center: center, span: span)
    }

    #if DEBUG
    private func addPhotos(fromFolder folder: URL) {
        let files = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { ["jpg", "jpeg", "heic", "png"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let copies = files.compactMap { file -> URL? in
            let target = NewSpotPhoto.tempFolder.appendingPathComponent("\(UUID().uuidString).\(file.pathExtension)")
            return (try? FileManager.default.copyItem(at: file, to: target)) != nil ? target : nil
        }
        Task {
            var photos: [NewSpotPhoto] = []
            for file in copies { photos.append(await NewSpotPhoto.read(file: file)) }
            receive(photos)
        }
    }
    #endif

    /// Po ulozeni: mapa se posune na novy spot a otevre se jeho karta.
    private func showNewSpot(_ spot: Spot) {
        // Novy spot musi byt videt, i kdyz ho filtr schovava.
        if !filter.matches(spot) { filter = SpotFilter() }
        mapFocus = .onSpot(spot.coordinate)
        let id = spot.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            detent = .medium
            selectedID = id
        }
    }

    // MARK: Import

    private func startImport(file: URL?) {
        let request = ImportRequest(file: file)
        addRequest = nil
        if isMenuOpen { setMenu(open: false) }
        if selectedID != nil || importRequest != nil {
            selectedID = nil
            importRequest = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { importRequest = request }
        } else {
            importRequest = request
        }
    }

    private func finishImport(_ summary: ImportCommitter.Summary) {
        // Naimportovane spoty maji byt videt.
        filter = SpotFilter()
        if let region = summary.region { mapFocus = MapFocus(region: region) }
        var parts: [String] = []
        if summary.added > 0 { parts.append(String(localized: "Added \(summary.added)")) }
        if summary.merged > 0 { parts.append(String(localized: "merged \(summary.merged)")) }
        if summary.skipped > 0 { parts.append(String(localized: "skipped \(summary.skipped)")) }
        let text = parts.joined(separator: ", ")
        showToast(text.isEmpty ? String(localized: "Nothing new") : text.prefix(1).uppercased() + text.dropFirst())
        photoDownloader.start(context: context)
    }

    private func showToast(_ text: String) {
        withAnimation(.smooth) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            if toast == text { withAnimation(.smooth) { toast = nil } }
        }
    }

    private func deletePending() {
        guard let spot = pendingDelete else { return }
        pendingDelete = nil
        PhotoStore.delete(spot.photoIDs)
        context.delete(spot)
        try? context.save()
    }
}

/// Posledni vyrez hlavni mapy (pro pridani spotu bez polohy).
final class RegionKeeper {
    var region = SpotMapView.startRegion
}

/// Pozadavek na import (s otevrenym souborem, nebo prazdny = vlozit odkaz / vybrat soubor).
struct ImportRequest: Identifiable {
    let id = UUID()
    let file: URL?
    var link: String? = nil
}

/// Hlaska nahore na mape: vysledek importu a stahovani fotek.
private struct ImportBanner: View {
    let message: String?
    let downloader: ImportPhotoDownloader

    var body: some View {
        VStack(spacing: 6) {
            if let message {
                Label(message, systemImage: "checkmark.circle.fill")
                    .modifier(BannerStyle())
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if downloader.isRunning, downloader.total > 0 {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Downloading photos \(downloader.done) / \(downloader.total)")
                }
                .modifier(BannerStyle())
                .transition(.opacity)
            }
        }
        .animation(.smooth, value: downloader.isRunning)
    }
}

private struct BannerStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .font(.subheadline.weight(.semibold))
            .fontDesign(.rounded)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 6, y: 2)
    }
}

/// Burger menu vlevo nahore (import, o appce, pozdeji ucet a crew).
private struct MenuButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color.primary)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Menu")
    }
}

/// Kulate tlacitko vpravo nahore vedle filtru: prepina obycejnou a leteckou mapu.
/// Slozena mapa ve stejne barve jako trychtyr, bez modre. Zapnuta letecka mapa = plna (vyplnena) ikonka.
private struct MapStyleButton: View {
    @Binding var isAerial: Bool

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { isAerial.toggle() }
        } label: {
            Image(systemName: isAerial ? "map.fill" : "map")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color.primary)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Satellite map")
        .accessibilityAddTraits(isAerial ? .isSelected : [])
    }
}

/// Kulate tlacitko "+" vpravo dole. Nabidne pridani z fotky, rovnou pin na mape, nebo import mapy.
private struct AddSpotButton: View {
    let isLoading: Bool
    var fromPhoto: () -> Void
    var fromMap: () -> Void
    var importMap: () -> Void

    var body: some View {
        Menu {
            Button(action: fromMap) {
                Label("Pin on the map", systemImage: "mappin.and.ellipse")
            }
            Button(action: fromPhoto) {
                Label("From photos", systemImage: "photo.on.rectangle.angled")
            }
            Section {
                Button(action: importMap) {
                    Label("Import a map", systemImage: "square.and.arrow.down.on.square")
                }
            }
        } label: {
            ZStack {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "plus")
                        .font(.system(size: 26, weight: .heavy))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 60, height: 60)
            .background(Color.accentColor, in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 3))
            .shadow(color: .black.opacity(0.28), radius: 6, y: 3)
            .contentShape(Circle())
        }
        .disabled(isLoading)
        .accessibilityLabel("Add a spot")
    }
}
