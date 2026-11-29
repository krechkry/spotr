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

    var body: some View {
        SpotMapView(
            spots: spots.map(SpotPin.init),
            focus: mapFocus,
            onSelect: { id in
                detent = .medium
                selectedID = id
            },
            onRegionChange: { regionKeeper.region = $0 }
        )
        .ignoresSafeArea()
        .overlay(alignment: .bottomTrailing) {
            AddSpotButton(isLoading: isLoadingPhoto) {
                isPickingPhoto = true
            } fromMap: {
                startAdding(photo: nil)
            }
            .padding(.trailing, 18)
            .padding(.bottom, 12)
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
            if url.scheme == SharedInbox.openURL.scheme { takeSharedPhoto() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { takeSharedPhoto() }
        }
        .onAppear {
            NewSpotPhoto.cleanTempFolder()
            #if DEBUG
            // Jen pro testovani v simulatoru: `-openFirstSpot` rovnou otevre kartu prvniho spotu,
            // `-addSpot` otevre pridani spotu bez fotky.
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-openFirstSpot") {
                selectedID = spots.sorted { $0.name < $1.name }.first?.id
            } else if args.contains("-addSpot") {
                startAdding(photo: nil)
            }
            #endif
        }
    }

    private var selectedSpot: Spot? {
        guard let selectedID else { return nil }
        return spots.first { $0.id == selectedID }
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
        mapFocus = .onSpot(spot.coordinate)
        let id = spot.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            detent = .medium
            selectedID = id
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

/// Kulate tlacitko "+" vpravo dole. Nabidne pridani z fotky nebo rovnou pin na mape.
private struct AddSpotButton: View {
    let isLoading: Bool
    var fromPhoto: () -> Void
    var fromMap: () -> Void

    var body: some View {
        Menu {
            Button(action: fromMap) {
                Label("Pin na mapě", systemImage: "mappin.and.ellipse")
            }
            Button(action: fromPhoto) {
                Label("Z fotky", systemImage: "photo.on.rectangle.angled")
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
