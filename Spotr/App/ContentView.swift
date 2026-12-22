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
    /// Seznamy a clenstvi spotu v nich (filtr podle seznamu, faze 2).
    @Query(sort: \SpotList.createdAt) private var lists: [SpotList]
    @Query private var crews: [SpotCrew]
    @Query private var entries: [ListEntry]
    /// Stranka, na ktere se menu otevre (seznamy po prijeti pozvanky do crew).
    @State private var menuStartPage: MenuPage?
    @State private var selectedID: UUID?
    /// Spoty k listovani swipem na karte (od verze 1.2): puvodne vybrany a jeho nejblizsi sousede,
    /// pocita se jednou pri otevreni karty. `swipeIndex` = ktery z nich je otevreny.
    @State private var swipeOrder: [UUID] = []
    @State private var swipeIndex = 0
    /// Spot ke smazani. Maze se az po zavreni karty, aby na nej uz nic nesahalo.
    @State private var pendingDelete: Spot?
    /// Vyska karty. Kazdy spot se otevre na pul obrazovky, vytazenim nahoru je pres celou.
    @State private var detent: PresentationDetent = .medium

    // Pridani spotu (krok 1.3)
    @State private var addRequest: AddRequest?
    /// Pridani ceka na odpoved "Neni to tenhle spot?" (pridavaci okno se jeste neotevrelo).
    @State private var pendingDuplicate: PendingDuplicate?
    /// Pridani ceka na odpoved "Tohle nevypada jako spot" (kontrola fotky pred oknem, od 2026-12-02).
    @State private var pendingNotSpot: PendingNotSpot?
    /// Bezi kontrola fotky pred otevrenim pridani: "Kontroluju fotku...".
    @State private var isCheckingPhoto = false
    @State private var isPickingPhoto = false
    @State private var pickedItems: [PhotosPickerItem] = []
    @State private var isLoadingPhoto = false
    /// Odkaz ze "Sdilet > Spotr" se rozbaluje a hleda se misto (od 2026-12-09).
    @State private var isFindingPlace = false
    /// Odkaz ze sdileni, ze ktereho neslo zjistit misto: hlaska.
    @State private var placeLinkError: String?
    /// Otevreny odkaz na spot (od verze 1.1). Ceka, dokud je otevreny onboarding nebo rozdelane pridani spotu.
    @State private var pendingSpotLink: SpotLink.Target?
    /// Verejny spot z odkazu se stahuje.
    @State private var isOpeningSpotLink = false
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
    @State private var filterDetent: PresentationDetent = .medium
    @State private var isFilterOpen = false
    /// Burger menu vlevo nahore.
    @State private var isMenuOpen = false
    /// Vyber vic spotu do seznamu (z mapy nebo z vysledku filtru).
    @State private var bulkRequest: BulkSelectRequest?
    /// Prvni spusteni: prezdivka a na cem jezdis (jednou, i po aktualizaci).
    @State private var isOnboarding = Onboarding.shouldShow || PhotoLocationGuide.shouldShowIntro
    /// Onboarding uz probehl, chybi jen navod "Poloha u fotek" (stavajici uzivatel po aktualizaci).
    private let onlyPhotoLocation = !Onboarding.shouldShow
    #if DEBUG
    private let photoFilterTestFolder: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-photoFilterTest"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }()
    #endif
    /// Centrum upozorneni (zvonek vpravo nahore).
    @State private var isAlertsOpen = false
    /// Obrazovka moderace jako Tinder (z upozorneni moderatora).
    @State private var isReviewOpen = false
    /// Hledani na mape (lupa nahore) a kratke zvyrazneni nalezeneho mista.
    @State private var isSearchOpen = false
    @State private var searchHit: SearchHit?
    /// Nabidka "Zverejnit N hotovych spotu?" po importu a jednou u starych importu (od 2026-12-06).
    @State private var importPublishOffer: ImportPublishOffer?
    @State private var didCheckOldImports = false
    @State private var pendingImportOffer: ImportPublishOffer?

    /// Podklad mapy (obycejna, letecka, vyskova), appka si volbu pamatuje.
    @AppStorage("map.style") private var mapStyleRaw = MapStyle.restore(
        saved: nil, oldAerial: UserDefaults.standard.bool(forKey: "map.isAerial")).rawValue
    private var mapStyle: MapStyle { MapStyle(rawValue: mapStyleRaw) ?? .standard }

    /// Prave se pridava spot (formular, vic fotek najednou, fronta fotek).
    private var isAddingSpot: Bool {
        addRequest != nil || batchRequest != nil || choosingBatch != nil || pendingDuplicate != nil || !placeQueue.isEmpty
    }

    var body: some View {
        mapWithLayers
        // Fotka ze "Sdilet > Spotr" (Share Extension) ceka ve sdilene slozce.
        .onOpenURL { url in
            if url.isFileURL {
                // "Otevrit ve Spotr" ze Souboru nebo z jine appky
                startImport(file: url)
            } else if CrewInvite.isLink(url) {
                // Pozvanka do crew: ze stranky Spotru (`spotr://crew?share=<kod>`, od 2026-12-06),
                // nebo primo odkaz na stranku (Universal Links, od verze 1.1).
                if CrewInvite.isMissingCode(url) {
                    placeLinkError = String(localized: "The invite code is missing from this link. Tap the link itself in the message, not the preview below it.")
                } else {
                    CloudSync.shared.acceptInvite(code: CrewInvite.code(fromLink: url))
                }
            } else if SpotLink.isLink(url) {
                // Sdileny spot (od verze 1.1), taky z tlacitka na strance nebo primo.
                receiveSpotLink(url)
            } else if url.scheme == SharedInbox.openURL.scheme {
                takeSharedPhoto()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                takeSharedPhoto()
                CloudSync.shared.syncOnForeground()
                Community.shared.refreshOnForeground()
                photoDownloader.start(context: context)
                // Hotove spoty, ktere se jeste nezverejnily (treba bez signalu nebo bez iCloudu).
                Task { await Community.shared.publishReadySpots() }
            }
        }
        // Odkaz na spot, ktery prisel behem onboardingu nebo rozdelaneho pridani, se otevre hned potom.
        .onChange(of: canOpenSpotLink) { _, can in
            if can { openPendingSpotLink() }
        }
        .onAppear(perform: appeared)
        // Hotove spoty z importu (od 2026-12-06): nabidka a zverejneni po stazeni fotek.
        .modifier(ImportPublishHooks(offer: $importPublishOffer, isDownloading: photoDownloader.isRunning,
                                     isImportOpen: importRequest != nil, offerOldImports: offerOldImports,
                                     importClosed: showPendingImportOffer))
        // Nahlaseny spot nebo zablokovany autor: karta se zavre, spot zmizi z mapy.
        .onChange(of: Community.shared.hiddenIDs) { _, _ in closeHiddenCard() }
        .onChange(of: Community.shared.blockedUsers) { _, _ in closeHiddenCard() }
    }

    /// Mapa se vsemi okny a vrstvami. Zvlast od `body`, at je kazdy vyraz pro kompilator dost maly
    /// (Xcode 26 v CI jinak hlasi "unable to type-check this expression in reasonable time").
    private var mapWithLayers: some View {
        // Piny se pocitaji uvnitr `SpotMapLayer`, ne tady: kazda zmena hlavni obrazovky by je jinak
        // prepocitala ze vsech spotu (2026-12-07).
        SpotMapLayer(
            filter: filter,
            listMembers: listMembers,
            style: mapStyle,
            focus: mapFocus,
            onSelect: { id in
                detent = .medium
                selectedID = id
            },
            onSelectMany: { ids in stackedIDs = ids },
            onRegionChange: { [regionKeeper] region in
                regionKeeper.region = region
                Community.shared.regionChanged(region)
            }
        )
        .equatable()
        .ignoresSafeArea()
        // Vybrany spot: mapa zvetsi jeho pin sama, bez prekresleni pinu (od 1.0.1).
        .onChange(of: selectedID, initial: true) { _, id in selectionChanged(id) }
        // Karta zmenila vysku (vytazena nahoru a zpet): pin znovu doprostred volne mapy (od verze 1.2).
        .onChange(of: detent) { _, _ in
            if let spot = selectedSpot { MapSelection.shared.center(on: spot.coordinate, after: 0.35) }
        }
        // Legenda barev vlevo dole, nad logem Apple Map a odkazem Licence.
        .overlay(alignment: .bottomLeading) {
            VStack(alignment: .leading, spacing: 8) {
                if mapStyle == .elevation { ElevationLegend() }
                MapLegend()
            }
            .padding(.leading, 12)
            .padding(.bottom, 34)
        }
        .overlay(alignment: .bottomTrailing) {
            VStack(alignment: .trailing, spacing: 10) {
            if isCheckingPhoto || isFindingPlace || isOpeningSpotLink {
                Label(isOpeningSpotLink ? "Opening the spot..." : isFindingPlace ? "Finding the place..." : "Checking the photo...",
                      systemImage: isCheckingPhoto ? "eye" : "mappin.and.ellipse")
                    .font(.footnote.weight(.bold))
                    .padding(.horizontal, 12)
                    .frame(height: 34)
                    .background(.regularMaterial, in: Capsule())
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .trailing)))
            }
            MapCompassButton()
            // Moje poloha i se smerem pohledu (od verze 1.2).
            MyLocationButton()
            AddSpotButton(isLoading: isLoadingPhoto || isFindingPlace) {
                isPickingPhoto = true
            } fromMap: {
                startAdding(photo: nil)
            } importMap: {
                startImport(file: nil)
            } addToList: {
                openSheet { startBulkSelect(selectAll: false) }
            }
            }
            .animation(.snappy(duration: 0.2), value: isCheckingPhoto || isFindingPlace || isOpeningSpotLink)
            .padding(.trailing, 18)
            .padding(.bottom, 12)
        }
        .overlay {
            if let searchHit {
                SearchHighlight(hit: searchHit)
                    .id(searchHit.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: searchHit)
        .overlay(alignment: .top) { topBar }
        .modifier(CrewEvents(lists: lists, crews: crews, filter: $filter, showToast: showToast))
        .onChange(of: filter) { _, newValue in newValue.save() }
        // Oznameni odznaku a levelu pocka, az dojede pridavani spotu (at nebrzdi praci).
        .onChange(of: isAddingSpot, initial: true) { _, busy in BadgeTracker.shared.isBusy = busy }
        .sheet(isPresented: $isFilterOpen) {
            FilterSheet(filter: $filter, spots: spots)
                .presentationDetents([.medium, .large], selection: $filterDetent)
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $isOnboarding) {
            OnboardingView(onlyPhotoLocation: onlyPhotoLocation) { isOnboarding = false }
        }
        #if DEBUG
        // `-photoFilterTest <slozka>`: filtr fotek na vsech fotkach ze slozky na Macu.
        .fullScreenCover(isPresented: .constant(photoFilterTestFolder != nil)) {
            if let photoFilterTestFolder { PhotoFilterTestView(folder: photoFilterTestFolder) }
        }
        #endif
        // Po onboardingu uvod do odznaku: prvni odznak je hned ziskany, ukaze dalsi na ceste.
        .sheet(isPresented: isBadgeIntro) {
            BadgeIntroView { BadgeTracker.shared.introFinished() }
                .interactiveDismissDisabled()
        }
        .sheet(isPresented: $isAlertsOpen) {
            AlertsView { alert in openAlert(alert) }
        }
        .fullScreenCover(isPresented: $isReviewOpen) {
            ModerationDeckView()
        }
        // Oslava moderatora > Otevrit moderaci: menu rovnou na strance Moderace.
        .onChange(of: BadgeTracker.shared.openModerationRequested) { _, requested in
            guard requested else { return }
            BadgeTracker.shared.openModerationRequested = false
            openModeration()
        }
        // Tuk na push upozorneni: centrum upozorneni se otevre.
        .onChange(of: AlertCenter.shared.openRequested) { _, requested in
            guard requested else { return }
            AlertCenter.shared.openRequested = false
            if !isAlertsOpen { openSheet { isAlertsOpen = true } }
        }
        .sheet(item: $bulkRequest) { request in
            BulkSelectSheet(request: request) { message in
                if let message { showToast(message) }
            }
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
        // Duplicita jeste pred pridavacim oknem: samostatna otazka nad mapou.
        .sheet(item: $pendingDuplicate) { pending in
            DuplicateSheet(question: pending.question) { id, addPhotos in
                pendingDuplicate = nil
                Task {
                    let request = pending.request
                    await DuplicateActions.useExisting(id, photos: request.allPhotos, hashes: request.photoHashes,
                                                       pool: request.duplicatePool ?? [], addPhotos: addPhotos, in: context)
                    finishExisting(id)
                }
            } onNo: {
                pendingDuplicate = nil
                var request = pending.request
                request.duplicatesDeclined = true
                // Az sheet zmizi, vyjede pridavaci okno.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { present(request) }
            }
        }
        // Fotka nevypada jako spot: otazka jeste pred pridavacim oknem (od 2026-12-02).
        .sheet(item: $pendingNotSpot) { pending in
            NotSpotSheet(pending: pending) {
                replaceNotSpot(pending)
            } onKeepPrivate: {
                pendingNotSpot = nil
                var request = pending.request
                request.startPrivate = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { continueAdding(request, pending.duplicates) }
            } onOverrule: {
                // "Je to spot, poslat ke schvaleni" (od verze 1.2): fotky nejsou zablokovane, jdou jako sporne.
                pendingNotSpot = nil
                var request = pending.request
                let files = pending.blocked.map(\.photo.file)
                PhotoGate.overrule(newPhotos: files)
                for item in pending.blocked {
                    request.photoVerdicts[item.photo.file] = PhotoOverrule.verdict(.blocked(item.reason), overruled: true)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { continueAdding(request, pending.duplicates) }
            } onCancel: {
                pendingNotSpot = nil
                let photos = pending.request.allPhotos
                for photo in photos { photo.discard() }
                PhotoGate.forgetNew(photos.map(\.file))
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { placeNextFromQueue() }
            }
        }
        // Import: odkaz nebo soubor, pak kontrola a ulozeni.
        .sheet(item: $importRequest) { request in
            ImportSheet(initialFile: request.file, initialLink: request.link, onPlace: { place in
                // Jedno misto z odkazu: az import zmizi, otevre se pridani spotu na nem.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { startAdding(photos: [], place: place) }
            }) { summary in
                finishImport(summary)
            }
        }
        // Odkaz ze sdileni, ze ktereho neslo zjistit misto.
        .alert("Couldn't open the link", isPresented: Binding(get: { placeLinkError != nil }, set: { if !$0 { placeLinkError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(placeLinkError ?? "")
        }
        // Karta zustava otevrena a pri tuknuti na jiny spot jen vymeni obsah.
        .sheet(isPresented: isCardPresented, onDismiss: deletePending) {
            Group {
                if let spot = selectedSpot {
                    // Swipe do strany = dalsi spot v okoli (od verze 1.2).
                    SpotSwipeCard(spot: spot, previous: swipeNeighbor(-1), next: swipeNeighbor(1), onStep: swipeSpot) { spot in
                        SpotCard(spot: spot) {
                            pendingDelete = spot
                            selectedID = nil
                        }
                        .id(spot.id)
                    }
                    .reportsCardTop()
                }
            }
            .presentationDetents([.medium, .large], selection: $detent)
            .presentationBackgroundInteraction(.enabled(upThrough: .medium))
            // Plne pozadi misto pruhledneho skla, at mapa neprosvita pod textem.
            .presentationBackground(Color(uiColor: .systemBackground))
            .presentationCornerRadius(28)
            .presentationDragIndicator(.visible)
        }
        // Vyber fotek (od 1.0.1): vlastni galerie, ktera si pamatuje, kde jezdec skoncil (`GalleryPicker`).
        // Bez pristupu ke galerii systemovy vyber jako driv (`pickedItems`). Jde vybrat i vic fotek (cele album spotu).
        // Od verze 1.1 i videa (nejvys 2, delsi se orezou na 8 s), spot jde zalozit i z videa s polohou.
        .galleryPicker(isPresented: $isPickingPhoto, maxCount: 100, maxVideos: VideoRules.maxPerSpot, systemSelection: $pickedItems) { picks in
            isLoadingPhoto = true
            Task {
                var photos: [NewSpotPhoto] = []
                for pick in picks {
                    if let photo = await GalleryExport.newSpotPhoto(pick) { photos.append(photo) }
                }
                isLoadingPhoto = false
                receive(photos)
            }
        }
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
                } onExisting: { id in
                    // Duplicita: novy spot nevznikl, ukaze se ten, ktery uz na mape je.
                    withAnimation(.smooth(duration: 0.3)) { addRequest = nil }
                    finishExisting(id)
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
        .overlay { menuLayer }
    }

    private func closeHiddenCard() {
        guard let id = selectedID, let spot = spots.first(where: { $0.id == id }), Community.shared.isHidden(spot) else { return }
        selectedID = nil
    }


    private var isBadgeIntro: Binding<Bool> {
        Binding {
            BadgeTracker.shared.showIntro && !isOnboarding
        } set: { shown in
            if !shown && BadgeTracker.shared.showIntro { BadgeTracker.shared.introFinished() }
        }
    }

    /// Po spusteni: uklid docasnych fotek, stahovani fotek z importu a testovaci argumenty (jen Debug).
    private func appeared() {
        // Cas spusteni pro nabidku u starych importu (static let se jinak nastavi az pri prvnim pouziti).
        _ = ImportPublishOffers.launchedAt
        NewSpotPhoto.cleanTempFolder()
        photoDownloader.start(context: context)
        #if DEBUG
        // Jen pro testovani v simulatoru: `-openFirstSpot` rovnou otevre kartu prvniho spotu,
        // `-openFilter` otevre filtr, `-openMenu` burger menu, `-addSpot` otevre pridani spotu bez fotky, `-importSpots` import, `-importURL <odkaz>`
        // a `-importFile <cesta>` rovnou nactou odkaz nebo soubor, `-addPhotos <slozka>` vezme vsechny fotky ze slozky.
        let args = ProcessInfo.processInfo.arguments
        // `-crewWelcome <nazev>`: okno "Jsi clenem crew ..." jako po prijeti pozvanky.
        if let i = args.firstIndex(of: "-crewWelcome") {
            let name = i + 1 < args.count && !args[i + 1].hasPrefix("-") ? args[i + 1] : ""
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { CloudSync.shared.welcomeCrew = name }
        }
        // `-openURL <odkaz>`: appka si po chvili sama otevre odkaz (treba `spotr://crew?share=...`),
        // stejnou cestou jako z prohlizece, ale bez systemove otazky "Otevrit ve Spotr?" ze `simctl openurl`.
        if let i = args.firstIndex(of: "-openURL"), i + 1 < args.count, let url = URL(string: args[i + 1]) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { UIApplication.shared.open(url) }
        }
        // `-openSpotLink <text>`: odkaz, ktery by poslalo Sdilet u spotu s timhle jmenem, se sam otevre (i vypise
        // do konzole). S `-asAppLink` jako z tlacitka na strance (`spotr://spot?...`).
        if let i = args.firstIndex(of: "-openSpotLink"), i + 1 < args.count {
            let text = args[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                let all = (try? context.fetch(FetchDescriptor<Spot>(sortBy: [SortDescriptor(\.name)]))) ?? []
                guard let spot = all.first(where: { $0.name.localizedCaseInsensitiveContains(text) }) else { return }
                var link = SpotLink.pageURL(spot.linkTarget).absoluteString
                if args.contains("-asAppLink") { link = "spotr://spot?" + link.dropFirst((SpotrWeb.base + "spot?").count) }
                print("SpotLink: \(link)")
                if let url = URL(string: link) { receiveSpotLink(url) }
            }
        }
        // `-mapStandard`, `-mapSatellite`, `-mapElevation`: podklad mapy. `-map3D`: mapa se po chvili sama sklopi do 3D.
        if args.contains("-mapStandard") { mapStyleRaw = MapStyle.standard.rawValue }
        if args.contains("-mapSatellite") { mapStyleRaw = MapStyle.satellite.rawValue }
        if args.contains("-mapElevation") { mapStyleRaw = MapStyle.elevation.rawValue }
        if args.contains("-map3D") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { MapCameraState.shared.perform(.tilt) }
        }
        // `-mapPitch <stupne>`: mapa se po chvili trochu sklopi (pod 12 stupnu se ma sama dosnapovat na plochou).
        if let i = args.firstIndex(of: "-mapPitch"), i + 1 < args.count, let pitch = Double(args[i + 1]) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { MapCameraState.shared.perform(.demoPitch(pitch)) }
        }
        // `-demoMapMove`: mapa se sama posouva a zoomuje (posun, priblizeni, oddaleni), na video vyskove mapy.
        if args.contains("-demoMapMove") {
            let steps: [(Double, Double, Double)] = [(0.4, 0, 1), (0, 0.4, 1), (0, 0, 2), (-0.5, 0, 1), (0, 0, 2),
                                                     (0.3, 0.3, 1), (0, 0, 0.25), (-0.4, -0.2, 1), (0, 0, 0.5), (0.5, 0, 1)]
            for (i, step) in steps.enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 4 + Double(i) * 2.5) {
                    MapCameraState.shared.perform(.demoMove(dx: step.0, dy: step.1, zoom: step.2))
                }
            }
        }
        // `-locateMe`: po 3 s samo tukne na Moje poloha (poloha simulatoru `xcrun simctl location <UDID> set ...`),
        // `-locateMe heading` po dalsich 2 s podruhe (se smerem, simulator kompas nema, jen znovu vycentruje).
        if let i = args.firstIndex(of: "-locateMe") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { MyLocation.shared.tap() }
            if i + 1 < args.count, args[i + 1] == "heading" {
                DispatchQueue.main.asyncAfter(deadline: .now() + 5) { MyLocation.shared.tap() }
            }
        }
        // `-tapSpotNamed <text>`: po 4 s vybere pin na mape jako tuknuti (pres MapKit a `onSelect`).
        if let i = args.firstIndex(of: "-tapSpotNamed"), i + 1 < args.count {
            let name = args[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { MapCameraState.shared.perform(.demoSelect(name)) }
        }
        // `-galleryResumeDaysAgo <dny>`: vyber fotek si "pamatuje" posledni pridanou fotku z doby pred tolika dny
        // (otazka Pokracovat, kde jsi skoncil?). `-galleryOpen` rovnou otevre vyber fotek pro novy spot (od 1.0.1).
        if let i = args.firstIndex(of: "-galleryResumeDaysAgo"), i + 1 < args.count, let days = Double(args[i + 1]) {
            UserDefaults.standard.set(Date().addingTimeInterval(-days * 86_400), forKey: GalleryResume.key)
        }
        if args.contains("-galleryOpen") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { isPickingPhoto = true }
        }
        // `-pickSpotNamed <text>`: po 4 s zvetsi pin spotu jako pri otevrene karte, ale bez karty (na screenshot, od 1.0.1).
        // S `-pickToggle` se pin kazde 2 s vrati a znovu zvetsi (na video animace).
        if let i = args.firstIndex(of: "-pickSpotNamed"), i + 1 < args.count {
            let id = spots.first { $0.name.localizedCaseInsensitiveContains(args[i + 1]) }?.id
            let rounds = args.contains("-pickToggle") ? 6 : 1
            for round in 0..<rounds {
                DispatchQueue.main.asyncAfter(deadline: .now() + 4 + Double(round) * 2) {
                    MapSelection.shared.spotID = round % 2 == 0 ? id : nil
                }
            }
        }
        // `-demoZoomToggle`: mapa se sama priblizi ze shluku na tecky (4 s), oddali zpet (9 s) a znovu priblizi (14 s).
        if args.contains("-demoZoomToggle") {
            for (i, zoom) in [8.0, 0.125, 8.0].enumerated() {
                DispatchQueue.main.asyncAfter(deadline: .now() + 4 + Double(i) * 5) {
                    MapCameraState.shared.perform(.demoMove(dx: 0, dy: 0, zoom: zoom))
                }
            }
        }
        // `-demoLists`: ukazkovy seznam a crew seznam s cizim spotem a hodnocenim (jen na zkouseni UI bez iCloudu).
        if args.contains("-demoLists") { DemoLists.make(in: context) }
        // `-demoImports`: dva vymyslene importy pro Moje importy (jeden spot zverejneny, jeden v seznamu).
        if args.contains("-demoImports") { ImportDemo.make(in: context) }
        // `-importPublishOffer`: zapomene, ktere importy uz dostaly nabidku "Zverejnit N hotovych spotu?",
        // takze se pri spusteni ukaze znovu (s `-demoImports -demoCommunity` i bez iCloudu).
        if args.contains("-importPublishOffer") { ImportPublishMemory.forgetAll() }
        // `-demoKnowledge`: ukazkove ABD a video party u prvniho spotu podle jmena.
        if args.contains("-demoKnowledge"), let first = spots.sorted(by: { $0.name < $1.name }).first {
            DemoLists.knowledge(for: first, in: context)
        }
        // `-demoCommunity`: ukazkove verejne spoty od ostatnich (stav, hodnoceni, Novy, Top) a fotka ke schvaleni.
        if args.contains("-demoCommunity") { DemoCommunity.make(in: context) }
        // `-demoEditSuggestions` (s `-demoCommunity`): moje cekajici navrhy uprav a navrhy od ostatnich (od verze 1.2).
        if args.contains("-demoEditSuggestions") {
            EditSuggestionCenter.shared.makeDemo(in: context)
            // Navrhy k mému zverejnenemu spotu jako po stazeni (bez iCloudu se upozorneni neobnovuji samy).
            // `-openEditReview`: karta toho spotu a rovnou nahled prvniho navrhu.
            Task {
                _ = await EditSuggestionCenter.shared.refreshForMySpots()
                guard args.contains("-openEditReview"), let item = EditSuggestionCenter.shared.forMySpots.first else { return }
                try? await Task.sleep(for: .seconds(1))
                EditSuggestionCenter.shared.reviewRequest = item.id
                openSpotCard(item.suggestion.spotID)
            }
        }
        DemoCommunity.addPhotos(in: context)
        // `-demoVideos`: ukazkova videa u prvniho mojeho spotu, u Letne a u zverejneneho spotu (od verze 1.1).
        if args.contains("-demoVideos") { Task { await DemoVideoMaker.attachDemo(in: context) } }
        // `-demoNotifications`: ukazkova upozorneni (hodnoceni, fotka ke schvaleni, crew...), `-openNotifications` otevre seznam.
        if args.contains("-demoNotifications") {
            let allSpots = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
            let allCrews = (try? context.fetch(FetchDescriptor<SpotCrew>())) ?? []
            AlertCenter.shared.makeDemo(spots: allSpots, crews: allCrews)
        }
        if args.contains("-openNotifications") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { isAlertsOpen = true }
        }
        // `-openReview`: rovnou obrazovka moderace, nejlip s `-sampleSpots -demoCommunity`.
        if args.contains("-openReview") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { isReviewOpen = true }
        }
        // `-avatarFile <cesta>`: profilovka z fotky na Macu (bez vyberu z galerie), `-noAvatar` ji smaze.
        if let i = args.firstIndex(of: "-avatarFile"), i + 1 < args.count, let image = UIImage(contentsOfFile: args[i + 1]) {
            ProfilePhoto.shared.set(image)
        }
        if args.contains("-noAvatar") { ProfilePhoto.shared.remove() }
        // `-crewPhotoFile <cesta>`: fotka z Macu jako obrazek moji prvni crew (zkouseni obrazku crew).
        if let i = args.firstIndex(of: "-crewPhotoFile"), i + 1 < args.count, let image = UIImage(contentsOfFile: args[i + 1]),
           let crew = ((try? context.fetch(FetchDescriptor<SpotCrew>(sortBy: [SortDescriptor(\.name)]))) ?? []).first(where: { !$0.isJoined }) {
            CrewImage.set(image, for: crew, in: context)
        }
        // `-demoTravel`: moje spoty s fotkou v Praze, Brne, Barcelone a New Yorku (mesto a zeme uz vyplnene).
        if args.contains("-demoTravel") { DemoCommunity.travel(in: context) }
        // `-demoParks`: ukazkove skateparky, pumptracky a bikepark v Praze (od 2026-12-05).
        if args.contains("-demoParks") { DemoCommunity.parks(in: context) }
        // `-badgeIntro` uvod jako po onboardingu, `-celebrate <id> [uroven]` oznameni odznaku (napr. `dialed 2`),
        // `-celebrate level <n>` oznameni noveho levelu.
        if args.contains("-badgeIntro") { BadgeTracker.shared.showIntro = true }
        // `-celebrateModerator [role]` oslava moderatora (LVL 21, s `role` role Moderator i s nahlasenimi),
        // `-moderatorWelcomeReset` zapomene, ze uz se ukazala (s `-demoCommunity -demoModerator` pak prijde sama).
        if args.contains("-moderatorWelcomeReset") { ModeratorWelcomeMemory().reset() }
        if let i = args.firstIndex(of: "-celebrateModerator") {
            let role = i + 1 < args.count && args[i + 1] == "role"
            let welcome = ModeratorWelcome(level: role ? nil : ModeratorAccess.minLevel, isRole: role)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { BadgeTracker.shared.celebrateForDemo(.moderator(welcome)) }
        }
        if let i = args.firstIndex(of: "-celebrate"), i + 1 < args.count {
            let number = i + 2 < args.count ? Int(args[i + 2]) : nil
            let milestone: Milestone? = args[i + 1] == "level"
                ? .riderLevel(number ?? 5)
                : Badge(rawValue: args[i + 1]).map { .badge($0, level: number ?? 1) }
            if let milestone {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { BadgeTracker.shared.celebrateForDemo(milestone) }
            }
        }
        if let i = args.firstIndex(of: "-menuPage"), i + 1 < args.count {
            // `-menuPage about|account|lists|list|pending|leaderboard|rules|blocked|moderation` otevre menu na dane strance (list = prvni seznam).
            switch args[i + 1] {
            case "about": menuStartPage = .about
            case "account": menuStartPage = .account
            case "pending": menuStartPage = .pending
            case "leaderboard": menuStartPage = .leaderboard
            case "badges": menuStartPage = .badges
            case "notifications": menuStartPage = .notifications
            case "photolocation": menuStartPage = .photoLocation
            case "language": menuStartPage = .language
            case "rules": menuStartPage = .rules
            case "blocked": menuStartPage = .blocked
            case "moderation": menuStartPage = .moderation
            case "imports": menuStartPage = .imports
            case "import": menuStartPage = ImportLibrary.summaries(of: (try? context.fetch(FetchDescriptor<Spot>())) ?? [], myID: CloudSync.shared.myID).first.map { .importSource($0.name) }
            case "lists": menuStartPage = .lists
            case "crews": menuStartPage = .crews
            case "crew": menuStartPage = crews.first.map { .crew($0.id) }
            case "mycrew": menuStartPage = crews.first { !$0.isJoined }.map { .crew($0.id) }
            default: menuStartPage = lists.first.map { .list($0.id) }
            }
            setMenu(open: true)
        } else if let i = args.firstIndex(of: "-showList"), i + 1 < args.count {
            // `-showList <cislo>`: seznam na mape (0 = prvni).
            let index = Int(args[i + 1]) ?? 0
            if index < lists.count { showList(lists[index].id) }
        } else if let i = args.firstIndex(of: "-showCrew"), i + 1 < args.count {
            // `-showCrew <cislo>`: vsechny spoty crew na mape (0 = prvni).
            let index = Int(args[i + 1]) ?? 0
            if index < crews.count { showCrew(crews[index].id) }
        }
        // `-swipeHintReset`: napoveda swipu mezi spoty se ukaze znovu (jako poprve v zivote).
        if args.contains("-swipeHintReset") { SwipeHintRule.reset() }
        if args.contains("-openFirstSpot") {
            selectedID = spots.sorted { $0.name < $1.name }.first?.id
        } else if let i = args.firstIndex(of: "-openSpot"), i + 1 < args.count {
            // `-openSpot <cislo>`: karta n-teho spotu podle jmena (0 = prvni).
            let sorted = spots.sorted { $0.name < $1.name }
            let index = Int(args[i + 1]) ?? 0
            if index < sorted.count { selectedID = sorted[index].id }
            if args.contains("-cardLarge") { detent = .large }
            // `-oldBestTime <text>`: spot dostane starou nejlepsi dobu jako volny text (zkouseni prevodu na bublinky).
            if let j = args.firstIndex(of: "-oldBestTime"), j + 1 < args.count, index < sorted.count {
                sorted[index].bestTime = args[j + 1]
                sorted[index].bestTimeTagsRaw = []
            }
        } else if let i = args.firstIndex(of: "-focusSpotNamed"), i + 1 < args.count {
            // `-focusSpotNamed <text> [metry]`: mapa zblizka na spotu (bez karty), napr. kvuli stitkum Novy a Top.
            if let spot = spots.first(where: { $0.name.localizedCaseInsensitiveContains(args[i + 1]) }) {
                let meters = i + 2 < args.count ? Double(args[i + 2]) ?? 1200 : 1200
                mapFocus = MapFocus(region: MKCoordinateRegion(center: spot.coordinate, latitudinalMeters: meters, longitudinalMeters: meters))
                // S `-addSpot`: pridani bez fotky rovnou na tomhle spotu (zkouseni otazky pri Ulozit).
                if args.contains("-addSpot") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { startAdding(photo: nil) }
                }
            }
        } else if let i = args.firstIndex(of: "-focusAt"), i + 2 < args.count,
                  let lat = Double(args[i + 1]), let lon = Double(args[i + 2]) {
            // `-focusAt <sirka> <delka> [metry]`: mapa na souradnicich (treba misto bez spotu v telefonu).
            let meters = i + 3 < args.count ? Double(args[i + 3]) ?? 1200 : 1200
            // Az po chvili: mapa bez velikosti velky vyrez vrati na start (`mapGotSize`).
            let region = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                                            latitudinalMeters: meters, longitudinalMeters: meters)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { mapFocus = MapFocus(region: region) }
        } else if let i = args.firstIndex(of: "-openSpotNamed"), i + 1 < args.count {
            // `-openSpotNamed <text>`: karta prvniho spotu, jehoz jmeno obsahuje text (napr. komunitni spot z `-demoCommunity`).
            selectedID = spots.first { $0.name.localizedCaseInsensitiveContains(args[i + 1]) }?.id
            if args.contains("-cardLarge") { detent = .large }
        } else if args.contains("-selectSpots") {
            // `-selectSpots`: vyber vic spotu do seznamu (spoty ve vyrezu mapy).
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { startBulkSelect(selectAll: false) }
        } else if args.contains("-openFilter") {
            // S `-cardLarge` cely filtr na vysku (kvuli screenshotum spodnich sekci).
            if args.contains("-cardLarge") { filterDetent = .large }
            isFilterOpen = true
        } else if args.contains("-openSearch") {
            // `-openSearch [-searchText <text> [-searchPick]]`: hledani na mape (lupa), s textem a vyberem prvniho navrhu.
            isSearchOpen = true
        } else if args.contains("-openMenu") {
            setMenu(open: true)
        } else if args.contains("-addSpot") {
            startAdding(photo: nil)
        } else if args.contains("-importSpots") {
            startImport(file: nil)
        } else if let i = args.firstIndex(of: "-importURL"), i + 1 < args.count {
            importRequest = ImportRequest(file: nil, link: args[i + 1])
        } else if let i = args.firstIndex(of: "-placeLink"), i + 1 < args.count {
            // `-placeLink <odkaz nebo text>`: jako vlozeny odkaz v Import mapy (jedno misto otevre pridani spotu).
            importRequest = ImportRequest(file: nil, link: args[i + 1])
        } else if let i = args.firstIndex(of: "-shareText"), i + 1 < args.count {
            // `-shareText <text>`: jako text nebo odkaz ze "Sdilet > Spotr" (pres sdilenou slozku, jako extension).
            let text = args[i + 1]
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                if SharedInbox.put(text: text) { takeSharedPhoto() } else { openSharedLink(text) }
            }
        } else if let i = args.firstIndex(of: "-importFile"), i + 1 < args.count {
            importRequest = ImportRequest(file: URL(fileURLWithPath: args[i + 1]))
        } else if let i = args.firstIndex(of: "-addPhotos"), i + 1 < args.count {
            // Vsechny fotky ze slozky na Macu, jako by se vybraly najednou.
            addPhotos(fromFolder: URL(fileURLWithPath: args[i + 1]))
        } else if let i = args.firstIndex(of: "-addVideos"), i + 1 < args.count {
            // Videa ze slozky na Macu (nejvys 2, orezana na 8 s), jako by se vybrala v galerii. Od verze 1.1.
            Task {
                isLoadingPhoto = true
                let clips = await VideoClip.clips(fromFolder: URL(fileURLWithPath: args[i + 1])).prefix(VideoRules.maxPerSpot)
                let photos = clips.map { NewSpotPhoto(file: $0.file, thumbnail: PhotoLocation.thumbnail(of: $0.file), coordinate: $0.location) }
                isLoadingPhoto = false
                receive(Array(photos))
            }
        }
        #endif
    }

    /// Burger menu (vrstva nad mapou).
    @ViewBuilder
    private var menuLayer: some View {
        if isMenuOpen {
            AppMenu(
                close: { setMenu(open: false) },
                importMap: {
                    // Import se otevre, az menu odjede.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { startImport(file: nil) }
                },
                showList: { id in
                    setMenu(open: false)
                    showList(id)
                },
                showCrew: { id in
                    setMenu(open: false)
                    showCrew(id)
                },
                startPage: menuStartPage,
                filter: $filter
            )
            .transition(.move(edge: .leading))
        }
    }

    /// Lista nahore: menu, letecka mapa, filtr, vybrany seznam, souhrn filtru a hlasky.
    private var topBar: some View {
        VStack(spacing: 8) {
            topControls
                // Kde zacina volna mapa (pin otevrene karty doprostred pod listu, od verze 1.2).
                .reportsMapTopBar()
            ImportBanner(message: toast, downloader: photoDownloader)
                .allowsHitTesting(false)
            // Stahuji se spoty komunity (nebo se to nepovedlo), od 1.2.1.
            CommunityLoadStatus()
        }
        .padding(.top, 4)
        .animation(.snappy(duration: 0.2), value: filter.isActive)
        .animation(.snappy(duration: 0.2), value: filter.listID)
        .animation(.snappy(duration: 0.2), value: filter.crewID)
    }

    /// Tlacitka nahore, stitek seznamu nebo crew a souhrn filtru (bez hlasek).
    private var topControls: some View {
        VStack(spacing: 8) {
            if isSearchOpen {
                MapSearchPanel(region: { regionKeeper.region }, onPick: showSearchResult) {
                    withAnimation(.snappy(duration: 0.2)) { isSearchOpen = false }
                }
                .padding(.horizontal, 14)
                .transition(.move(edge: .top).combined(with: .opacity))
            } else {
                HStack(spacing: 10) {
                    MenuButton { openSheet { setMenu(open: true) } }
                    Spacer()
                    SearchButton { openSheet { withAnimation(.snappy(duration: 0.2)) { isSearchOpen = true } } }
                    BellButton { openSheet { isAlertsOpen = true } }
                    MapStyleMenu(style: Binding(get: { mapStyle }, set: { mapStyleRaw = $0.rawValue }))
                    FilterButton(filter: filter) { openFilter() }
                }
                .padding(.horizontal, 14)
                .transition(.opacity)
            }
            if isSearchOpen {
                // Pri hledani jen pole a navrhy, stitky filtru a seznamu se vrati po zavreni.
            } else if let list = activeList {
                ListFilterChip(name: list.name, listColor: ListColor.of(list.id)) {
                    withAnimation(.snappy(duration: 0.2)) { filter.listID = nil }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            } else if let crew = activeCrew {
                ListFilterChip(name: crew.name, listColor: nil) {
                    withAnimation(.snappy(duration: 0.2)) { filter.crewID = nil }
                }
                .transition(.move(edge: .top).combined(with: .opacity))
            }
            if filter.isActive && !isSearchOpen {
                CountedFilterSummary(filter: filter, listMembers: listMembers) {
                    withAnimation(.snappy(duration: 0.2)) { filter = SpotFilter() }
                } toList: {
                    openSheet { startBulkSelect(selectAll: true, wholeFilter: true) }
                }
                .equatable()
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    /// Spoty, ktere projdou filtrem (jen na vyzadani, mapa si je pocita sama v `SpotMapLayer`).
    private var visibleSpots: [Spot] {
        MapPins.visible(spots, filter: filter, listMembers: listMembers)
    }

    /// Seznam, podle ktereho se filtruje.
    private var activeList: SpotList? {
        guard let id = filter.listID else { return nil }
        return lists.first { $0.id == id }
    }

    /// Crew, jejiz spoty jsou na mape.
    private var activeCrew: SpotCrew? {
        guard let id = filter.crewID else { return nil }
        return crews.first { $0.id == id }
    }

    /// Spoty vybraneho seznamu nebo crew (prazdne, kdyz zmizely).
    private var listMembers: Set<UUID>? {
        if filter.listID != nil {
            guard let list = activeList else { return [] }
            return ListActions.spotIDs(in: list, spots: spots, entries: entries)
        }
        if filter.crewID != nil {
            guard let crew = activeCrew else { return [] }
            return ListActions.spotIDs(in: crew, spots: spots)
        }
        return nil
    }

    /// Seznam z menu na mape: jen jeho spoty a mapa na nich.
    private func showList(_ id: UUID) {
        filter.listID = id
        filter.crewID = nil
        focusOnMembers()
    }

    /// Crew z menu na mape: vsechny jeji spoty.
    private func showCrew(_ id: UUID) {
        filter.crewID = id
        filter.listID = nil
        focusOnMembers()
    }

    private func focusOnMembers() {
        let members = listMembers ?? []
        let coords = spots.filter { members.contains($0.id) }.map(\.coordinate)
        if !coords.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                mapFocus = MapFocus(region: Self.region(around: coords))
            }
        }
    }

    /// Kdyz je na mape vybrany seznam, novy spot do nej rovnou patri (v crew seznamu ho uvidi crew).
    private func addToActiveList(_ newSpots: [Spot]) {
        if activeList == nil, let crew = activeCrew {
            for spot in newSpots { ListActions.addToCrew(spot, crew: crew, myID: CloudSync.shared.myID, in: context) }
            return
        }
        guard let list = activeList else { return }
        for spot in newSpots {
            ListActions.add(spot, to: list, myID: CloudSync.shared.myID, in: context)
        }
    }

    /// Vyber vic spotu do seznamu: spoty, ktere projdou filtrem, nejblize stredu mapy napred.
    /// `wholeFilter` = rovnou vsechny vyfiltrovane (z "Zobrazeno X z Y"), jinak jen ve vyrezu mapy.
    private func startBulkSelect(selectAll: Bool, wholeFilter: Bool = false) {
        let region = regionKeeper.region
        let center = CLLocation(latitude: region.center.latitude, longitude: region.center.longitude)
        let candidates = visibleSpots
            .map { ($0.id, center.distance(from: CLLocation(latitude: $0.latitude, longitude: $0.longitude))) }
            .sorted { $0.1 < $1.1 }
            .map(\.0)
        let inView = Set(visibleSpots.filter { region.contains($0.coordinate) }.map(\.id))
        bulkRequest = BulkSelectRequest(candidates: candidates, inView: wholeFilter ? nil : inView, selectAll: selectAll)
    }

    private func setMenu(open: Bool) {
        withAnimation(.smooth(duration: 0.3)) { isMenuOpen = open }
        // Stranka pro otevreni (z upozorneni) plati jen jednou.
        if !open { menuStartPage = nil }
    }

    /// Tuk na upozorneni: spot na mape s kartou, fotky ke schvaleni, crew nebo moderace v menu.
    private func openAlert(_ alert: SpotrAlert) {
        isAlertsOpen = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            switch alert.kind {
            case .photoToApprove:
                openMenu(at: .pending)
            case .report, .spotToReview, .editToReview:
                isReviewOpen = true
            case .crewJoined:
                if let id = alert.crewID, crews.contains(where: { $0.id == id }) {
                    openMenu(at: .crew(id))
                } else {
                    openMenu(at: .crews)
                }
            case .editSuggested:
                // Navrh upravy mého spotu (od verze 1.2): karta spotu a na ni hned nahled navrhu (`CommunityCardSection`).
                let edits = EditSuggestionCenter.shared
                if let editID = alert.editID, edits.offered(id: editID) != nil {
                    edits.reviewRequest = editID
                } else {
                    showToast(String(localized: "This suggestion is already decided."))
                }
                openSpotCard(alert.spotID)
            case .rating, .photoApproved, .spotRemoved, .knowledge, .spotApproved, .spotRejected, .photoRejected,
                 .editApplied, .editAccepted, .editRejected:
                openSpotCard(alert.spotID)
            }
        }
    }

    /// Spot z upozorneni na mape s kartou. Kdyz neni v telefonu, jen hlaska.
    private func openSpotCard(_ spotID: UUID?) {
        if let id = spotID, let spot = spots.first(where: { $0.id == id }) {
            mapFocus = .onSpot(spot.coordinate, meters: 900)
            // Karta az po priblizeni, at ji vycentrovani nad kartou nepreskoci.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                detent = .medium
                selectedID = id
            }
        } else {
            showToast(String(localized: "This spot isn't on your map right now."))
        }
    }

    /// Vybrane misto z hledani: mapa na nem (mesto oddalene, ulice a adresa blizko) a kratke zvyrazneni.
    private func showSearchResult(_ item: MKMapItem) {
        withAnimation(.snappy(duration: 0.2)) { isSearchOpen = false }
        mapFocus = MapFocus(region: item.searchRegion)
        let hit = SearchHit(name: item.name ?? item.addressLine)
        searchHit = hit
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            if searchHit == hit { searchHit = nil }
        }
    }

    /// Menu na strance Moderace (z oslavy moderatora). Co je otevrene nad mapou, napred zavre.
    private func openModeration() {
        let covered = isFilterOpen || isAlertsOpen || isReviewOpen || isSearchOpen
        isFilterOpen = false
        isAlertsOpen = false
        isReviewOpen = false
        isSearchOpen = false
        if isMenuOpen { setMenu(open: false) }
        DispatchQueue.main.asyncAfter(deadline: .now() + (covered || isMenuOpen ? 0.45 : 0.05)) { openMenu(at: .moderation) }
    }

    private func openMenu(at page: MenuPage) {
        menuStartPage = page
        setMenu(open: true)
    }

    private func openFilter() {
        filterDetent = .medium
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

    /// Jiny vybrany spot: mapa zvetsi jeho pin a posune ho doprostred volne mapy nad kartou (od verze 1.2,
    /// po tuknuti na pin, ze seznamu spotu na jednom miste, z upozorneni, z odkazu i po ulozeni).
    private func selectionChanged(_ id: UUID?) {
        MapSelection.shared.spotID = id
        updateSwipeOrder(for: id)
        if let id, let spot = spots.first(where: { $0.id == id }) ?? context.liveSpot(id) {
            MapSelection.shared.center(on: spot.coordinate)
        } else {
            MapSelection.shared.cancelCentering()
        }
    }

    /// Novy spot otevreny jinak nez swipem (tuknuti, seznam, odkaz...): poradi znovu od nej.
    /// Jen spoty, ktere jsou podle filtru videt na mape (i seznam a crew na mape).
    private func updateSwipeOrder(for id: UUID?) {
        guard let id else {
            swipeOrder = []
            swipeIndex = 0
            return
        }
        if swipeOrder.indices.contains(swipeIndex), swipeOrder[swipeIndex] == id { return }
        guard let origin = spots.first(where: { $0.id == id }) ?? context.liveSpot(id) else {
            swipeOrder = [id]
            swipeIndex = 0
            return
        }
        swipeOrder = SpotSwipeOrder.make(origin: (origin.id, origin.coordinate),
                                         candidates: visibleSpots.lazy.map { ($0.id, $0.coordinate) })
        swipeIndex = 0
    }

    /// Soused otevreneho spotu v poradi swipu (+1 dalsi, -1 predchozi). Smazany spot se preskoci.
    private func swipeNeighbor(_ step: Int) -> Spot? {
        var index = swipeIndex
        while let next = SpotSwipeOrder.index(from: index, step: step, count: swipeOrder.count) {
            if let spot = spots.first(where: { $0.id == swipeOrder[next] }), !Community.shared.isHidden(spot) { return spot }
            index = next
        }
        return nil
    }

    /// Swipe na karte: dalsi nebo predchozi spot. Mapa se na nej posune (`selectionChanged`), zoom zustava.
    private func swipeSpot(_ step: SwipeStep) {
        guard let spot = swipeNeighbor(step.offset), let index = swipeOrder.firstIndex(of: spot.id) else { return }
        swipeIndex = index
        selectedID = spot.id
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
    /// `place` = misto z odkazu (od 2026-12-09): pin zacne na nem, bez fotky.
    /// `shared` = soukromy spot od kamarada z odkazu (od verze 1.1): misto, nazev a typ jsou vyplnene,
    /// Nesdilet verejne je zapnute (kamarad ho poslal jen mne) a fotka neni povinna.
    private func startAdding(photos: [NewSpotPhoto], place: PlaceLink.Place? = nil, shared: SpotLink.Info? = nil) {
        let place = shared.map { PlaceLink.Place(latitude: $0.latitude, longitude: $0.longitude, name: $0.name) } ?? place
        let region = regionKeeper.region
        var ordered = photos
        if let i = ordered.firstIndex(where: { $0.coordinate != nil }), i > 0 {
            ordered.insert(ordered.remove(at: i), at: 0)
        }
        let photo = ordered.first
        let placeCoordinate = place.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
        let around = photo?.coordinate ?? placeCoordinate ?? region.center
        // Spoty do zhruba 3 km kolem mista, at jsou na satelitu videt (a nevznikaji duplicity).
        let nearbyRegion = MKCoordinateRegion.around(around, meters: 6000)
        let nearby = spots.lazy
            .filter { nearbyRegion.contains($0.coordinate) }
            .prefix(400)
            .map { SpotPin($0) }
        var request = AddRequest(photo: photo, morePhotos: Array(ordered.dropFirst()), fallbackRegion: region, nearby: Array(nearby), known: KnownSpot.all(spots))
        request.place = place
        if let shared {
            request.type = shared.type
            request.startPrivate = true
            request.isSharedSpot = true
        }
        if selectedID != nil {
            // Karta je nad vsim, musi napred zmizet.
            selectedID = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { checkThenPresent(request) }
        } else {
            checkThenPresent(request)
        }
    }

    /// Napred kontrola, az pak pridavaci okno. Jedna spolecna kontrola, ktera bezi najednou:
    /// 1. fotka (`PhotoGate`, od 2026-12-02): nevypada jako spot = otazka "Tohle nevypada jako spot",
    /// 2. shoda (blizky spot nebo stejna fotka): "Neni to tenhle spot?" nad mapou, okno vyjede az po "Ne".
    /// Bez fotky se poloha zna az po posunuti pinu: tam se appka zepta pri Ulozit (primo v panelu).
    private func checkThenPresent(_ request: AddRequest) {
        let photos = request.allPhotos
        // Misto z odkazu bez fotky: poloha je znama, shoda se hleda hned (od 2026-12-09).
        guard !photos.isEmpty || request.place != nil else { return present(request) }
        isLoadingPhoto = true
        isCheckingPhoto = !photos.isEmpty
        Task {
            async let duplicates = DuplicatePrecheck.run(
                photos: photos, known: request.known,
                reference: request.photo?.coordinate ?? request.placeCoordinate ?? request.fallbackRegion.center,
                place: request.placeCoordinate
            )
            var verdicts = await PhotoGate.verdicts(newPhotos: photos)
            #if DEBUG
            // `-addNotSpot`: kazda nova fotka "nevypada jako spot" (byt zevnitr), Vision v simulatoru nefunguje.
            if ProcessInfo.processInfo.arguments.contains("-addNotSpot") {
                for photo in photos where verdicts[photo.file] != .blocked(.screenshot) {
                    verdicts[photo.file] = PhotoOverrule.verdict(.blocked(.home), overruled: PhotoGate.isOverruled(newPhoto: photo.file))
                }
            }
            #endif
            let check = await duplicates
            isLoadingPhoto = false
            isCheckingPhoto = false
            var request = request
            request.duplicatePool = check.pool
            request.photoHashes = check.hashes
            request.photoVerdicts = verdicts
            let blocked = photos.compactMap { photo in verdicts[photo.file]?.reason.map { (photo: photo, reason: $0) } }
            if !blocked.isEmpty && !request.startPrivate {
                if isMenuOpen { setMenu(open: false) }
                pendingNotSpot = PendingNotSpot(request: request, blocked: blocked, duplicates: check)
            } else {
                continueAdding(request, check)
            }
        }
    }

    /// Po kontrole fotky: otazka na shodu, nebo rovnou pridavaci okno.
    private func continueAdding(_ request: AddRequest, _ check: DuplicatePrecheck) {
        if check.candidates.isEmpty {
            present(request)
        } else {
            if isMenuOpen { setMenu(open: false) }
            pendingDuplicate = PendingDuplicate(request: request, question: check.question(known: request.known, photos: request.allPhotos))
        }
    }

    /// "Vybrat jinou fotku" (vsechny fotky spatne): pryc s nimi a znovu vyber fotek.
    /// "Odebrat fotku" (nektere): pridani pokracuje se zbytkem.
    private func replaceNotSpot(_ pending: PendingNotSpot) {
        pendingNotSpot = nil
        let bad = Set(pending.blocked.map(\.photo.file))
        let all = pending.request.allPhotos
        for photo in all where bad.contains(photo.file) { photo.discard() }
        PhotoGate.forgetNew(Array(bad))
        let rest = all.filter { !bad.contains($0.file) }
        if rest.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { isPickingPhoto = true }
        } else {
            var request = pending.request
            let first = rest.first { $0.coordinate != nil } ?? rest[0]
            request.photo = first
            request.morePhotos = rest.filter { $0.file != first.file }
            request.photoHashes = [:]
            request.duplicatePool = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { checkThenPresent(request) }
        }
    }

    /// Po "Ano, je to on": dalsi fotka z fronty, nebo mapa na existujici spot s kartou.
    private func finishExisting(_ id: UUID) {
        if placeQueue.isEmpty {
            showExistingSpot(id)
        } else {
            placeNextFromQueue()
        }
    }

    private func present(_ request: AddRequest) {
        // Fotka ze "Sdilet > Spotr" muze prijit i pri otevrenem menu.
        if isMenuOpen { setMenu(open: false) }
        withAnimation(.smooth(duration: 0.35)) { addRequest = request }
    }

    private func takeSharedPhoto() {
        guard addRequest == nil, pendingDuplicate == nil, pendingNotSpot == nil, batchRequest == nil, choosingBatch == nil,
              !isLoadingPhoto, !isFindingPlace else { return }
        let files = SharedInbox.takeNewest(into: NewSpotPhoto.tempFolder)
        guard !files.isEmpty else { return }
        // Odkaz nebo text ze sdileni (od 2026-12-09): jedno misto, nebo seznam do importu.
        if let text = SharedInbox.text(in: files) {
            for file in files { try? FileManager.default.removeItem(at: file) }
            openSharedLink(text)
            return
        }
        isLoadingPhoto = true
        Task {
            var photos: [NewSpotPhoto] = []
            for file in files { photos.append(await NewSpotPhoto.read(file: file)) }
            isLoadingPhoto = false
            receive(photos)
        }
    }

    /// Odkaz ze "Sdilet > Spotr" (od 2026-12-09): jedno misto otevre pridani spotu, My Maps nebo
    /// seznam z Google Map otevre import. Odkaz se rozbaluje az ted, po sdileni jezdcem.
    private func openSharedLink(_ text: String) {
        isFindingPlace = true
        Task {
            do {
                let target = try await LinkImporter.target(of: text)
                isFindingPlace = false
                switch target {
                case .mapList(let link):
                    startImport(file: nil, link: link)
                case .place(let place):
                    startAdding(photos: [], place: place)
                }
            } catch {
                isFindingPlace = false
                if isMenuOpen { setMenu(open: false) }
                placeLinkError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
    }

    // MARK: Sdileny spot z odkazu (od verze 1.1)

    private func receiveSpotLink(_ url: URL) {
        switch SpotLink.read(url) {
        case .target(let target): pendingSpotLink = target
        case .empty:
            placeLinkError = String(localized: "The spot is missing from this link. Tap the link itself in the message, not the preview below it.")
            return
        case .broken:
            placeLinkError = String(localized: "This spot link is broken. Ask for a new one.")
            return
        }
        if canOpenSpotLink { openPendingSpotLink() }
    }

    /// Onboarding, rozdelane pridani spotu, import nebo vyber do seznamu se kvuli odkazu nezavre, odkaz pocka.
    private var canOpenSpotLink: Bool {
        !isOnboarding && !BadgeTracker.shared.showIntro && !isAddingSpot && pendingNotSpot == nil
            && importRequest == nil && importPublishOffer == nil && bulkRequest == nil
    }

    private func openPendingSpotLink() {
        guard let target = pendingSpotLink, !isOpeningSpotLink else { return }
        pendingSpotLink = nil
        switch target {
        case .privateSpot(let info):
            closeOverMap { startAdding(photos: [], shared: info) }
        case .publicSpot(let id):
            isOpeningSpotLink = true
            Task {
                let result = await Community.shared.openLinkedSpot(id)
                isOpeningSpotLink = false
                // Behem stahovani jezdec zacal pridavat spot nebo importovat: odkaz pocka, az skonci.
                guard canOpenSpotLink else {
                    if pendingSpotLink == nil { pendingSpotLink = target }
                    return
                }
                closeOverMap {
                    switch result {
                    case .show: showLinkedSpot(id)
                    case .unavailable: placeLinkError = String(localized: "This spot isn't available. It may have been deleted or hidden, or it's still waiting for approval.")
                    case .blocked: placeLinkError = String(localized: "You blocked the rider who added this spot, so it stays hidden.")
                    case .failed: placeLinkError = String(localized: "The spot couldn't be loaded. Check your internet connection and open the link again.")
                    }
                }
                // Mezitim prisel dalsi odkaz.
                openPendingSpotLink()
            }
        }
    }

    /// Zavre, co je otevrene nad mapou (karta, menu, filtr, upozorneni, moderace, hledani), a pak pokracuje.
    private func closeOverMap(then action: @escaping () -> Void) {
        let covered = selectedID != nil || isFilterOpen || isAlertsOpen || isReviewOpen || isSearchOpen || isMenuOpen
        selectedID = nil
        isFilterOpen = false
        isAlertsOpen = false
        isReviewOpen = false
        isSearchOpen = false
        if isMenuOpen { setMenu(open: false) }
        if covered {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55, execute: action)
        } else {
            action()
        }
    }

    /// Spot z odkazu: mapa na nem a jeho karta. Cte se z databaze, prave stazeny spot v `spots` jeste byt nemusi.
    private func showLinkedSpot(_ id: UUID) {
        guard let spot = context.liveSpot(id) else { return }
        if !filter.matches(spot, listMembers: listMembers) { filter = SpotFilter() }
        mapFocus = .onSpot(spot.coordinate)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            detent = .medium
            selectedID = id
        }
    }

    // MARK: Vic fotek najednou

    /// Fotky z vyberu nebo ze sdileni: jedna rovnou na mapu, u vic se appka zepta.
    private func receive(_ photos: [NewSpotPhoto]) {
        // Kontrola fotek zacne hned (vysledky si pak vezme pridani i hromadne pridani).
        if photos.count > 1 { PhotoGate.prefetch(photos) }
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
        if isMenuOpen { setMenu(open: false) }
        withAnimation(.smooth(duration: 0.35)) {
            batchRequest = BatchRequest(photos: photos, known: KnownSpot.all(spots))
        }
    }

    private func finishBatch(_ result: BatchResult) {
        let touched = result.added + result.merged
        if !touched.isEmpty {
            addToActiveList(result.added)
            Task { await Community.shared.publishReadySpots(explain: true) }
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
        guard addRequest == nil, pendingDuplicate == nil, pendingNotSpot == nil, !placeQueue.isEmpty else { return }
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
            // `-batch`: rovnou "Vic spotu" (bez otazky jeden nebo vic).
            if ProcessInfo.processInfo.arguments.contains("-batch") && photos.count > 1 {
                startBatch(photos)
            } else {
                receive(photos)
            }
        }
    }
    #endif

    /// Spot, ktery uz na mape byl (pridani se ukazalo jako duplicita): mapa na nej a jeho karta.
    private func showExistingSpot(_ id: UUID) {
        guard let spot = spots.first(where: { $0.id == id }) else { return }
        if !filter.matches(spot) { filter = SpotFilter() }
        mapFocus = .onSpot(spot.coordinate)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            detent = .medium
            selectedID = id
        }
    }

    /// Po ulozeni: mapa se posune na novy spot a otevre se jeho karta.
    private func showNewSpot(_ spot: Spot) {
        addToActiveList([spot])
        // Novy hotovy spot se zverejni (kdyz neni "Nesdilet verejne" ani v crew).
        Task { await Community.shared.publishReadySpots(explain: true) }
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

    private func startImport(file: URL?, link: String? = nil) {
        let request = ImportRequest(file: file, link: link)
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
        if let listMessage = summary.listMessage {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4.2) { showToast(listMessage) }
        }
        photoDownloader.start(context: context)
        // Hotove spoty z importu: jednou nabidka "Zverejnit N hotovych spotu?", az se okno importu zavre.
        pendingImportOffer = ImportPublishOffers.afterImport(spotIDs: summary.spotIDs, in: context)
        if importRequest == nil { showPendingImportOffer() }
    }

    /// Nabidka po importu: alert jde ukazat az po zavreni okna importu (jinak ho SwiftUI potichu neukaze).
    private func showPendingImportOffer() {
        guard pendingImportOffer != nil else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            guard let offer = pendingImportOffer, importRequest == nil else { return }
            pendingImportOffer = nil
            importPublishOffer = offer
        }
    }

    /// Jednou (pri spusteni nebo navratu do appky) nabidka u starych importu. Jen kdyz neni nic otevrene,
    /// jinak se zkusi pri dalsim navratu do appky. Jednou nabidnuty import uz se znovu nenabizi.
    private func offerOldImports() {
        guard !didCheckOldImports else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            guard !didCheckOldImports, importPublishOffer == nil, pendingImportOffer == nil, isCalm else { return }
            didCheckOldImports = true
            if let offer = ImportPublishOffers.oldImports(in: context) { importPublishOffer = offer }
        }
    }

    /// Na mape neni nic otevrene (karta, menu, import, pridani, onboarding...).
    private var isCalm: Bool {
        selectedID == nil && importRequest == nil && addRequest == nil && batchRequest == nil && choosingBatch == nil
            && !isMenuOpen && !isFilterOpen && !isOnboarding && !isAlertsOpen && !isReviewOpen && !isSearchOpen
            && bulkRequest == nil && pendingDuplicate == nil && pendingNotSpot == nil && !BadgeTracker.shared.showIntro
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
        ListActions.cleanUp(afterDeleting: spot.id, in: context)
        context.delete(spot)
        try? context.save()
    }
}

/// Hotove spoty z importu (od 2026-12-06): jednou nabidka i u importu, ktere uz v telefonu jsou
/// (az jde zverejnovat), otazka Zverejnit N hotovych spotu a po stazeni fotek z importu zverejneni
/// odsouhlasenych spotu, ktere na fotku cekaly. Zvlast, at hlavni obrazovka zustane pro kompilator jednoducha.
private struct ImportPublishHooks: ViewModifier {
    @Binding var offer: ImportPublishOffer?
    let isDownloading: Bool
    let isImportOpen: Bool
    /// Jednou nabidka u starych importu (pri spusteni a navratu do appky, az jde zverejnovat).
    let offerOldImports: () -> Void
    /// Okno importu je zavrene: ted muze prijit nabidka po importu.
    let importClosed: () -> Void
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .onChange(of: Community.shared.canPublish, initial: true) { _, can in
                if can { offerOldImports() }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { offerOldImports() }
            }
            .onChange(of: isImportOpen) { _, open in
                if !open { importClosed() }
            }
            .importPublishPrompt($offer)
            .onChange(of: isDownloading) { _, running in
                if !running { Task { await Community.shared.publishReadySpots() } }
            }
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

/// Kulate tlacitko "+" vpravo dole. Nabidne pridani z fotky, rovnou pin na mape, nebo import mapy.
private struct AddSpotButton: View {
    let isLoading: Bool
    var fromPhoto: () -> Void
    var fromMap: () -> Void
    var importMap: () -> Void
    var addToList: () -> Void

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
                Button(action: addToList) {
                    Label("Add to a list", systemImage: "text.badge.plus")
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

/// Vybrany seznam (zalozka v barve seznamu) nebo cela crew (oranzovi lidi) na mape: nazev a krizek.
private struct ListFilterChip: View {
    let name: String
    /// Barva seznamu, nil = cela crew.
    let listColor: Color?
    var clear: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: listColor == nil ? "person.3.fill" : "bookmark.fill")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(listColor == SpotrColors.drop ? SpotrColors.darkGlyph : .white)
                .frame(width: 22, height: 22)
                .background(listColor ?? Color.orange, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .accessibilityHidden(true)
            Text(name)
                .lineLimit(1)
            Button(action: clear) {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 17))
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Show all spots")
        }
        .font(.subheadline.weight(.bold))
        .fontDesign(.rounded)
        .padding(.leading, 6)
        .padding(.trailing, 8)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 5, y: 2)
    }
}

/// Udalosti z iCloudu a seznamu (vlastni modifikator, at je `body` hlavni obrazovky kratsi pro prekladac).
private struct CrewEvents: ViewModifier {
    let lists: [SpotList]
    let crews: [SpotCrew]
    @Binding var filter: SpotFilter
    var showToast: (String) -> Void

    func body(content: Content) -> some View {
        content
            // Hlasky z iCloudu (pripojeni do crew seznamu).
            .onChange(of: CloudSync.shared.notice) { _, notice in
                guard let notice else { return }
                CloudSync.shared.notice = nil
                showToast(notice)
            }
            // Hlasky komunity (odeslane fotky, nahlaseni, chybejici iCloud).
            .onChange(of: Community.shared.notice) { _, notice in
                guard let notice else { return }
                Community.shared.notice = nil
                showToast(notice)
            }
            // Prave prijata pozvanka do crew: okno "Jsi clenem crew ..." (od 2026-12-06).
            // Filtr crew na mape se schvalne nezapina, jezdec si crew na mape ukaze sam.
            .onChange(of: CloudSync.shared.welcomeCrew) { _, name in
                guard let name else { return }
                CloudSync.shared.welcomeCrew = nil
                CrewWelcomeWindow.show(crewName: name)
            }
            // Vybrany seznam zmizel (smazany, opusteny crew): filtr podle nej pryc.
            .onChange(of: lists.map(\.id)) { _, ids in
                if let id = filter.listID, !ids.contains(id) { filter.listID = nil }
            }
            .onChange(of: crews.map(\.id)) { _, ids in
                if let id = filter.crewID, !ids.contains(id) { filter.crewID = nil }
            }
    }
}

/// Pridani, ktere ceka na odpoved "Neni to tenhle spot?".
struct PendingDuplicate: Identifiable {
    let id = UUID()
    let request: AddRequest
    let question: DuplicateQuestion
}
