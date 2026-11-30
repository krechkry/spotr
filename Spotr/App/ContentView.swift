import SwiftUI
import SwiftData
import PhotosUI
import MapKit

/// Hlavni obrazovka: mapa pres celou obrazovku, po tuknuti na spot karta zespodu,
/// vpravo dole tlacitko na pridani spotu (z fotky nebo rovnou pin na mape).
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
    @State private var pickedItem: PhotosPickerItem?
    @State private var isLoadingPhoto = false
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

    var body: some View {
        SpotMapView(
            spots: visibleSpots.map(SpotPin.init),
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
                FilterBar(filter: $filter) { openFilter() }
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
        .confirmationDialog("Spoty na jednom místě", isPresented: isChoosingStacked, titleVisibility: .visible) {
            ForEach(stackedSpots) { spot in
                Button("\(spot.name) (\(spot.type.name))") {
                    detent = .medium
                    selectedID = spot.id
                }
            }
            Button("Zrušit", role: .cancel) {}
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
        // aby zustala poloha v EXIF.
        .photosPicker(isPresented: $isPickingPhoto, selection: $pickedItem, matching: .images, preferredItemEncoding: .current)
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            pickedItem = nil
            isLoadingPhoto = true
            Task {
                let photo = await NewSpotPhoto.load(item)
                isLoadingPhoto = false
                if let photo { startAdding(photo: photo) }
            }
        }
        // Dolazovani pinu je vrstva nad mapou, ne samostatne okno: otevira se hned po zavreni
        // vyberu fotek a modalni okno by v te chvili dostalo spatne okraje displeje.
        .overlay {
            if let request = addRequest {
                PinPlacer(request: request) {
                    withAnimation(.smooth(duration: 0.3)) { addRequest = nil }
                } onSave: { spot in
                    withAnimation(.smooth(duration: 0.3)) { addRequest = nil }
                    showNewSpot(spot)
                }
                .id(request.id)
                .transition(.move(edge: .bottom))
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
            // `-openFilter` otevre filtr, `-addSpot` otevre pridani spotu bez fotky, `-importSpots` import, `-importURL <odkaz>`
            // a `-importFile <cesta>` rovnou nactou odkaz nebo soubor.
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-openFirstSpot") {
                selectedID = spots.sorted { $0.name < $1.name }.first?.id
            } else if args.contains("-openFilter") {
                isFilterOpen = true
            } else if args.contains("-addSpot") {
                startAdding(photo: nil)
            } else if args.contains("-importSpots") {
                startImport(file: nil)
            } else if let i = args.firstIndex(of: "-importURL"), i + 1 < args.count {
                importRequest = ImportRequest(file: nil, link: args[i + 1])
            } else if let i = args.firstIndex(of: "-importFile"), i + 1 < args.count {
                importRequest = ImportRequest(file: URL(fileURLWithPath: args[i + 1]))
            }
            #endif
        }
    }

    /// Spoty, ktere projdou filtrem.
    private var visibleSpots: [Spot] {
        filter.isActive ? spots.filter(filter.matches) : spots
    }

    private func openFilter() {
        // Karta spotu je taky okno, musi napred zmizet.
        if selectedID != nil {
            selectedID = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { isFilterOpen = true }
        } else {
            isFilterOpen = true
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
        let region = regionKeeper.region
        let around = photo?.coordinate ?? region.center
        // Spoty do zhruba 3 km kolem mista, at jsou na satelitu videt (a nevznikaji duplicity).
        let nearbyRegion = MKCoordinateRegion.around(around, meters: 6000)
        let nearby = spots.lazy
            .filter { nearbyRegion.contains($0.coordinate) }
            .prefix(400)
            .map(SpotPin.init)
        let request = AddRequest(photo: photo, fallbackRegion: region, nearby: Array(nearby))
        if selectedID != nil {
            // Karta je nad vsim, musi napred zmizet.
            selectedID = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { present(request) }
        } else {
            present(request)
        }
    }

    private func present(_ request: AddRequest) {
        withAnimation(.smooth(duration: 0.35)) { addRequest = request }
    }

    private func takeSharedPhoto() {
        guard addRequest == nil, !isLoadingPhoto,
              let file = SharedInbox.takeNewest(into: NewSpotPhoto.tempFolder)
        else { return }
        isLoadingPhoto = true
        Task {
            let photo = await NewSpotPhoto.read(file: file)
            isLoadingPhoto = false
            startAdding(photo: photo)
        }
    }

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
        if summary.added > 0 { parts.append("Přidáno \(summary.added)") }
        if summary.merged > 0 { parts.append("sloučeno \(summary.merged)") }
        if summary.skipped > 0 { parts.append("přeskočeno \(summary.skipped)") }
        let text = parts.joined(separator: ", ")
        showToast(text.isEmpty ? "Nic nového" : text.prefix(1).uppercased() + text.dropFirst())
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
                    Text("Stahuju fotky \(downloader.done) / \(downloader.total)")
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

/// Kulate tlacitko "+" vpravo dole. Nabidne pridani z fotky, rovnou pin na mape, nebo import mapy.
private struct AddSpotButton: View {
    let isLoading: Bool
    var fromPhoto: () -> Void
    var fromMap: () -> Void
    var importMap: () -> Void

    var body: some View {
        Menu {
            Button(action: fromMap) {
                Label("Pin na mapě", systemImage: "mappin.and.ellipse")
            }
            Button(action: fromPhoto) {
                Label("Z fotky", systemImage: "photo.on.rectangle.angled")
            }
            Section {
                Button(action: importMap) {
                    Label("Import mapy", systemImage: "square.and.arrow.down.on.square")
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
        .accessibilityLabel("Přidat spot")
    }
}
