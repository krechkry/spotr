import SwiftUI
import SwiftData
import MapKit
import PhotosUI

/// Co se ma pridat: fotka (nebo nic) a kde zacit, kdyz fotka nema polohu.
struct AddRequest: Identifiable {
    let id = UUID()
    var photo: NewSpotPhoto?
    /// Dalsi fotky stejneho spotu (vybrano vic fotek a "Jeden spot").
    var morePhotos: [NewSpotPhoto] = []
    /// Vyrez hlavni mapy, kdyz fotka polohu nema nebo se pridava bez fotky.
    var fallbackRegion: MKCoordinateRegion
    /// Spoty kolem, at je na satelitu videt, co uz na mape je.
    var nearby: [SpotPin]
    /// Vsechny spoty v telefonu (moje i verejne od ostatnich), at jde poznat duplicita (`DuplicateCheck`).
    var known: [KnownSpot] = []
    /// Kontrola shody probehla uz pred otevrenim (ContentView): spoty s otisky a otisky mych fotek.
    var duplicatePool: [DuplicateCheck.Existing]?
    var photoHashes: [URL: UInt64] = [:]
    /// Uzivatel uz rekl "Ne, je to jiny spot": u tohohle pridani se neptat.
    var duplicatesDeclined = false
    /// Kontrola fotek probehla uz pred otevrenim (`PhotoGate`), vysledek podle souboru.
    var photoVerdicts: [URL: PhotoVerdict] = [:]
    /// "Pridat jen pro me" u fotky, ktera nevypada jako spot: zacina se s Nesdilet verejne.
    var startPrivate = false
    /// Misto z odkazu (Import mapy nebo Sdilet > Spotr, od 2026-12-09): pin zacne na nem, nazev je jmeno mista.
    var place: PlaceLink.Place?
    /// Typ ze sdileneho odkazu na soukromy spot (`SpotLink`, od verze 1.1), rovnou vybrany.
    var type: SpotType?
    /// Spot od kamarada z odkazu: jen pro me nebo crew jde ulozit i bez fotky (jezdec tam jeste nebyl).
    /// Zustane rozpracovany s tuzkou, stejne jako spot z importu bez fotky. Pro verejny spot je fotka dal povinna.
    var isSharedSpot = false

    /// Poloha mista z odkazu.
    var placeCoordinate: CLLocationCoordinate2D? {
        place.map { CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude) }
    }

    /// Vsechny fotky spotu, titulni prvni.
    var allPhotos: [NewSpotPhoto] { (photo.map { [$0] } ?? []) + morePhotos }
}

/// Dolazovani pinu: satelitni mapa, pin pevne uprostred, pod nim se posouva mapa.
/// Dole cely formular spotu (fotky, nazev, typ, dalsi typy, popis, vyhazovani, nejlepsi doba,
/// street knowledge, Nesdilet verejne; poradi od 2026-12-02) a Ulozit.
/// Ulozit jde kdykoli, formular ale ukazuje, kolik je vyplneno, at jsou spoty dobre popsane.
struct PinPlacer: View {
    let request: AddRequest
    /// Zavrit bez ulozeni.
    var onClose: () -> Void
    /// Spot je ulozeny (a obrazovka se ma zavrit).
    var onSave: (Spot) -> Void
    /// Byla to duplicita: novy spot nevznikl, ma se otevrit tenhle existujici.
    var onExisting: (UUID) -> Void

    @Environment(\.modelContext) private var context

    @State private var camera: MapCameraPosition
    @State private var center: CLLocationCoordinate2D
    @State private var visibleRegion: MKCoordinateRegion
    @State private var isMoving = false
    @State private var drops = 0

    @State private var name = ""
    /// Typ a dalsi podrobnosti (stejne jako v uprave spotu).
    @State private var details = SpotDetails()
    /// Street knowledge k novemu spotu: vlozi se az po ulozeni spotu.
    @State private var knowledge: [KnowledgeDraft] = []
    @State private var isSaving = false
    /// Fotky spotu, titulni prvni. Daji se pridat i tady.
    @State private var photos: [NewSpotPhoto]
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isLoadingPhotos = false
    /// Kontrola fotek hned pri pridani (od 2026-12-02, `PhotoGate`): vysledek podle souboru.
    /// OK fotky nic nezdrzuji, u ne-spotu se v panelu ukaze "Tohle nevypada jako spot".
    @State private var photoVerdicts: [URL: PhotoVerdict] = [:]
    /// Vyber fotek otevreny z "Vybrat jinou fotku".
    @State private var isPickingPhotos = false
    /// Ulozit s fotkou, ktera nevypada jako spot: formular se posune nahoru k otazce.
    @State private var showNotSpot = 0
    /// Pise se do popisu nebo nejlepsi doby.
    @State private var isTypingDetails = false

    /// Vetsi nahledy fotek do panelu (male z `NewSpotPhoto` by byly rozmazane).
    /// Nahledy podle souboru (poradi fotek jde menit).
    @State private var previews: [URL: UIImage] = [:]
    /// Fotka otevrena pres celou obrazovku.
    @State private var viewer: ViewerRequest?

    /// Panel dole zmenseny na jeden radek, at je videt mapa. Zmensi ho tuk nebo posun mapy, zvetsi tuk na panel.
    @State private var isCollapsed: Bool
    /// Misto se naslo hledanim: napoveda uz rika jen "doladit pin".
    @State private var didFindPlace = false

    /// Fotka je pres 1 km od pinu: zeptat se, jestli sedi pin (jednou, pak uz ulozit).
    @State private var farQuestion: FarPhotoQuestion?
    @State private var confirmedFar = false
    /// Komu spot patri: vychozi verejne, "Nesdilet verejne" = jen ja nebo crew.
    @State private var shareChoice: ShareChoice = .everyone
    /// Pravidla komunity se odsouhlasi jednou, pri prvnim ulozeni verejneho spotu.
    @State private var isAskingRules = false
    /// Duplicity: spoty k porovnani s otisky fotek (nil = jeste se pocitaji), otisky mych fotek podle souboru.
    @State private var duplicatePool: [DuplicateCheck.Existing]?
    @State private var photoHashes: [URL: UInt64] = [:]
    @State private var duplicateQuestion: DuplicateQuestion?
    /// Po "Ne, je to jiny spot" se u tohohle pridani uz neptat.
    @State private var duplicatesDeclined = false
    /// Navod "Poloha u fotek" (tip u fotky bez polohy).
    @State private var isShowingLocationGuide = false
    @State private var isLocationTipDismissed = PhotoLocationGuide.isTipDismissed

    /// "Je to <nazev>?" (od 2026-12-05): skatepark, pumptrack nebo bikepark u pinu z Apple Map a OSM.
    @State private var parkCandidates: [ParkCandidate] = []
    /// Nabidky, na ktere jezdec rekl Ne, nebo ta, kterou prijal (uz se neukazuji).
    @State private var answeredParks: Set<String> = []

    @State private var searchText = ""
    @StateObject private var search = AddressSearch()
    @StateObject private var locator = LocateMe()
    @StateObject private var street = StreetName()
    @FocusState private var focus: Field?

    private enum Field { case search, name }

    /// Vyska vyrezu pri otevreni na poloze z fotky: GPS byva mimo i 15 m, musi byt videt okoli.
    static let photoSpanMeters: CLLocationDistance = 140

    init(request: AddRequest, onClose: @escaping () -> Void, onSave: @escaping (Spot) -> Void, onExisting: @escaping (UUID) -> Void) {
        self.request = request
        self.onClose = onClose
        self.onSave = onSave
        self.onExisting = onExisting
        var region: MKCoordinateRegion
        if let gps = request.photo?.coordinate {
            region = .around(gps, meters: Self.photoSpanMeters)
            #if DEBUG
            // `-movePinKm <km>`: pin zacne o tolik km severneji nez fotka (zkouseni "Fotka je odjinud").
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-movePinKm"), i + 1 < args.count, let km = Double(args[i + 1]) {
                region.center.latitude += km / 111
            }
            #endif
        } else if let place = request.placeCoordinate {
            region = .around(place, meters: Self.photoSpanMeters)
        } else {
            region = request.fallbackRegion
        }
        _camera = State(initialValue: .region(region))
        _center = State(initialValue: region.center)
        _visibleRegion = State(initialValue: region)
        // Bez polohy je napred potreba najit misto: velka mapa a hledani, panel jen jako radek.
        _isCollapsed = State(initialValue: request.photo?.coordinate == nil && request.place == nil)
        #if DEBUG
        // `-addExpanded`: panel rozbaleny i bez polohy (screenshoty nabidky "Je to <nazev>?").
        if ProcessInfo.processInfo.arguments.contains("-addExpanded") { _isCollapsed = State(initialValue: false) }
        #endif
        _photos = State(initialValue: request.allPhotos)
        _duplicatesDeclined = State(initialValue: request.duplicatesDeclined)
        _duplicatePool = State(initialValue: request.duplicatePool)
        _photoHashes = State(initialValue: request.photoHashes)
        _photoVerdicts = State(initialValue: request.photoVerdicts)
        _shareChoice = State(initialValue: request.startPrivate ? .onlyMe : .everyone)
        // Jmeno mista z odkazu jako nazev spotu (jezdec ho muze prepsat).
        _name = State(initialValue: TextLimits.clean(request.place?.name ?? "", .spotName))
        if let type = request.type {
            var details = SpotDetails()
            details.setType(type)
            _details = State(initialValue: details)
        }
    }

    private var type: SpotType? { details.type }

    private var hasLocation: Bool { request.photo?.coordinate != nil || request.place != nil }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                mapArea
                panel(formHeight: geo.size.height * 0.43)
            }
        }
        .fontDesign(.rounded)
        .sensoryFeedback(.selection, trigger: type)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: drops)
        .farPhotoAlert($farQuestion, moveTitle: "Move the pin to the photo") { coordinate in
            withAnimation { camera = .region(.around(coordinate, meters: Self.photoSpanMeters)) }
            setCollapsed(true)
        } keep: {
            confirmedFar = true
            save()
        }
        .sheet(isPresented: $isShowingLocationGuide) {
            PhotoLocationGuideSheet()
        }
        .sheet(isPresented: $isAskingRules) {
            CommunityRulesSheet {
                isAskingRules = false
                save()
            }
        }
        .alert("Location is off", isPresented: $locator.isDenied) {
            Button("Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            Button("Close", role: .cancel) {}
        } message: {
            Text("Spotr only uses your location to move the map and never saves it. You can turn it on in Settings.")
        }
        .keyboardHideButton()
        .fullScreenCover(item: $viewer) { request in
            let files = photos.map(\.file)
            PhotoViewer(count: files.count, startIndex: request.index, load: { i in
                PhotoLocation.thumbnail(of: files[i], maxPixels: 3000)
            }, video: { i in .of(file: files[i]) }) {
                viewer = nil
            }
        }
        .task { await loadPreviews() }
        .task { await prepareDuplicateCheck() }
        .task(id: parkLookupKey) { await lookUpParks() }
        .task(id: photos.map(\.file)) { await checkPhotos() }
        .photosPicker(isPresented: $isPickingPhotos, selection: $pickerItems, maxSelectionCount: 10, matching: .images, preferredItemEncoding: .current)
        #if DEBUG
        // `-autoSave`: po chvilce samo zmackne Ulozit (zkouseni "Fotka je odjinud" v simulatoru).
        .task {
            let args = ProcessInfo.processInfo.arguments
            // `-addType <typ>`: typ uz vybrany (napr. `rail-flat`), s `-autoSave` jde spot ulozit sam.
            if let i = args.firstIndex(of: "-addType"), i + 1 < args.count, let t = SpotType(rawValue: args[i + 1]) {
                details.type = t
            }
            guard args.contains("-autoSave") else { return }
            try? await Task.sleep(for: .seconds(2.5))
            save()
        }
        #endif
        .task {
            // Fotka bez polohy: rovnou psat, kde spot je.
            guard request.photo != nil, !hasLocation else { return }
            try? await Task.sleep(for: .milliseconds(450))
            focus = .search
        }
        .onChange(of: searchText) { _, text in
            if focus == .search { search.type(text, near: visibleRegion) }
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            pickerItems = []
            isLoadingPhotos = true
            Task {
                for item in items {
                    if let photo = await NewSpotPhoto.load(item) { photos.append(photo) }
                }
                isLoadingPhotos = false
                await loadPreviews()
            }
        }
    }

    // MARK: Mapa s pinem

    private var mapArea: some View {
        // Horni lista zustava pod hodinami (v bezpecne oblasti), mapa za ni jde az nahoru.
        topBar
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background { map }
    }

    private var map: some View {
        Map(position: $camera, interactionModes: [.pan, .zoom]) {
            ForEach(request.nearby) { pin in
                Annotation(pin.name, coordinate: CLLocationCoordinate2D(latitude: pin.latitude, longitude: pin.longitude), anchor: .center) {
                    Circle()
                        .fill(Color(uiColor: pin.type.category.uiColor))
                        .frame(width: 12, height: 12)
                        .overlay(Circle().stroke(.white, lineWidth: 2))
                        .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.hybrid(elevation: .flat, pointsOfInterest: .excludingAll))
        .onMapCameraChange(frequency: .continuous) { change in
            center = change.region.center
            visibleRegion = change.region
            if !isMoving {
                withAnimation(.spring(duration: 0.18)) { isMoving = true }
            }
        }
        .onMapCameraChange(frequency: .onEnd) { change in
            center = change.region.center
            visibleRegion = change.region
            if isMoving {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.5)) { isMoving = false }
                drops += 1
            }
            if isCloseEnough(change.region) {
                street.update(for: change.region.center)
            } else {
                street.clear()
            }
        }
        // Tuk nebo posun mapy zmensi panel dole, at je videt vic mapy.
        .simultaneousGesture(DragGesture(minimumDistance: 6).onChanged { _ in mapTouched() })
        .simultaneousGesture(TapGesture().onEnded { mapTouched() })
        // Mapa jde az pod hodiny nahore, pin je presne ve stredu cele mapy.
        .ignoresSafeArea(edges: .top)
        .overlay { centerPin }
    }

    /// Pin pevne uprostred mapy. Hrot (75/84 vysky ikonky) je presne ve stredu, tam se spot ulozi.
    /// Pri posouvani mapy se pin zvedne, po zastaveni doskoci.
    private var centerPin: some View {
        let width: CGFloat = 54
        let height = width * 84 / 72
        let tipFromCenter = height * 75 / 84 - height / 2
        return ZStack {
            Ellipse()
                .fill(.black.opacity(isMoving ? 0.22 : 0.38))
                .frame(width: isMoving ? 10 : 14, height: isMoving ? 4 : 6)
            Image((type ?? .other).iconName)
                .resizable()
                .scaledToFit()
                .frame(width: width, height: height)
                .shadow(color: .black.opacity(0.35), radius: isMoving ? 6 : 2, y: isMoving ? 6 : 1)
                .offset(y: -tipFromCenter - (isMoving ? 14 : 0))
                .scaleEffect(isMoving ? 1.06 : 1, anchor: .bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var topBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                RoundButton(systemImage: "xmark", label: "Cancel") { cancel() }
                searchField
                RoundButton(systemImage: locator.isLocating ? "location.circle" : "location.fill", label: "My location") {
                    focus = nil
                    locator.locate { coordinate in
                        withAnimation { camera = .region(.around(coordinate, meters: Self.photoSpanMeters)) }
                    }
                }
            }
            if focus == .search && !search.suggestions.isEmpty {
                suggestionList
            } else if !search.results.isEmpty {
                searchResults
            } else if search.didFindNothing {
                HintChip(text: "Nothing found. Try another address.", systemImage: "magnifyingglass")
            } else if focus != .search {
                HintChip(text: hintText, systemImage: hintIcon)
            }
            if showsLocationTip && search.suggestions.isEmpty && search.results.isEmpty {
                LocationTipChip(hasPhoto: request.photo != nil) {
                    hideKeyboard()
                    isShowingLocationGuide = true
                } dismiss: {
                    withAnimation { isLocationTipDismissed = true }
                    PhotoLocationGuide.dismissTip()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            if search.isSearching {
                ProgressView().controlSize(.small)
            } else {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            }
            TextField("Place or address", text: $searchText)
                .focused($focus, equals: .search)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .limitedText($searchText, .placeSearch)
                .onSubmit { search.run(searchText, near: visibleRegion) }
            if !searchText.isEmpty {
                Button {
                    searchText = ""
                    search.clear()
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .font(.body.weight(.medium))
        .padding(.horizontal, 14)
        .frame(height: 44)
        .background(.regularMaterial, in: Capsule())
    }

    private var searchResults: some View {
        PlaceResultList(search: search) { go(to: $0) }
    }

    /// Navrhy pri psani (misto nebo adresa). Po vyberu se mapa priblizi na misto.
    private var suggestionList: some View {
        PlaceSuggestionList(search: search) { go(to: $0) }
    }

    private var hintText: LocalizedStringKey {
        if hasLocation || didFindPlace { return "Move the map so the pin sits right on the obstacle." }
        if request.photo != nil { return "The photo has no location. Find the spot on the map or search for an address." }
        return "Move the map to the spot or search for an address."
    }

    /// Tip "Zapni polohu u fotek", dokud appka nevidela moji fotku s polohou: u fotky bez polohy
    /// (ne u screenshotu) i u pridani bez fotky (pripominka na priste).
    private var showsLocationTip: Bool {
        LocationTipRule.shouldShow(
            photoHasLocation: request.photo?.coordinate != nil, isScreenshot: request.photo?.isScreenshot ?? false,
            hasSeenLocatedPhoto: PhotoLocationGuide.hasSeenLocatedPhoto, dismissed: isLocationTipDismissed
        )
    }

    private var hintIcon: String {
        if hasLocation || didFindPlace { return "hand.draw.fill" }
        if request.photo != nil { return "location.slash.fill" }
        return "mappin.and.ellipse"
    }

    // MARK: Panel dole

    private func panel(formHeight: CGFloat) -> some View {
        Group {
            if let question = duplicateQuestion {
                duplicatePanel(question, height: formHeight + 150)
            } else if isCollapsed {
                collapsedPanel
            } else {
                fullPanel(formHeight: formHeight)
            }
        }
        .background {
            UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous)
                .fill(Color(uiColor: .systemBackground))
                .shadow(color: .black.opacity(0.18), radius: 10, y: -2)
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            // Uchyt: tuk nebo tah prepne velikost panelu.
            Capsule()
                .fill(Color(uiColor: .tertiaryLabel))
                .frame(width: 38, height: 5)
                .padding(.top, 7)
                .frame(maxWidth: .infinity, minHeight: 20, alignment: .top)
                .contentShape(Rectangle())
                .onTapGesture { setCollapsed(!isCollapsed) }
                .gesture(panelDrag)
                .accessibilityLabel(isCollapsed ? Text("Show details") : Text("Show more map"))
                .accessibilityAddTraits(.isButton)
        }
        .padding(.top, -22)
    }

    /// Tah za uchyt (nebo za zmenseny panel): dolu zmensi, nahoru zvetsi.
    private var panelDrag: some Gesture {
        DragGesture(minimumDistance: 12).onEnded { value in
            if value.translation.height > 40 { setCollapsed(true) }
            if value.translation.height < -40 { setCollapsed(false) }
        }
    }

    /// Zmenseny panel: jeden radek s fotkou, nazvem a ulozenim. Tuk ho zvetsi.
    private var collapsedPanel: some View {
        HStack(spacing: 12) {
            thumbnail
                .scaleEffect(0.8)
                .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(name.isEmpty ? suggestedName : name)
                    .font(.headline)
                    .lineLimit(1)
                Text(notSpot == nil ? "Tap to fill in the spot" : "This doesn't look like a spot")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(notSpot == nil ? Color.accentColor : .orange)
            }
            Spacer(minLength: 4)
            Button(action: canSave ? save : zoomCloser) {
                Group {
                    if isSaving {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: canSave ? "checkmark" : "plus.magnifyingglass")
                    }
                }
                .font(.headline.weight(.heavy))
                .foregroundStyle(canSave ? Color.white : Color.accentColor)
                .frame(width: 52, height: 52)
                .background(
                    canSave ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(uiColor: .secondarySystemFill)),
                    in: Circle()
                )
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
            .accessibilityLabel(canSave ? Text("Save spot") : Text("Zoom in on the spot"))
        }
        .padding(.horizontal, 16)
        .padding(.top, 20)
        .padding(.bottom, 8)
        .contentShape(Rectangle())
        .onTapGesture { setCollapsed(false) }
        .gesture(panelDrag)
    }

    /// Cely formular: posouva se, Ulozit zustava dole.
    private func fullPanel(formHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    form
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 14)
                }
                .scrollDismissesKeyboard(.interactively)
                // Obsah nesmi pri posouvani lezt pres zaobleny vrsek panelu a uchyt.
                .clipShape(Rectangle())
                .padding(.top, 14)
                .onChange(of: isTyping) { _, typing in
                    // Pole, do ktereho se pise, ma byt nad klavesnici.
                    if typing && focus == .name { withAnimation { proxy.scrollTo(FormRow.name, anchor: .top) } }
                }
                .onChange(of: showNotSpot) { _, _ in
                    withAnimation { proxy.scrollTo(FormRow.photos, anchor: .top) }
                }
                #if DEBUG
                // `-addFormBottom`: formular odscrollovany na konec (Nesdilet verejne), jen zkouseni v simulatoru.
                .task {
                    guard ProcessInfo.processInfo.arguments.contains("-addFormBottom") else { return }
                    try? await Task.sleep(for: .milliseconds(600))
                    proxy.scrollTo(FormRow.share, anchor: .bottom)
                }
                // `-addFormTypes`: formular odscrollovany na typy spotu.
                .task {
                    guard ProcessInfo.processInfo.arguments.contains("-addFormTypes") else { return }
                    try? await Task.sleep(for: .milliseconds(600))
                    proxy.scrollTo(FormRow.name, anchor: .top)
                }
                #endif
            }
            .frame(height: formHeight)
            VStack(spacing: 10) {
                // Ukazatel vyplneni je porad videt, at to lidi vede k vyplneni vseho.
                // Jen ukazatel a ulozeni, "Nesdilet verejne" je az na konci formulare.
                CompletenessMeter(state: completeness, compact: true)
                saveButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 10)
            .padding(.bottom, 8)
                .background(alignment: .top) { Divider().opacity(0.6) }
        }
        .animation(.snappy(duration: 0.25), value: isTyping)
    }

    private enum FormRow: Hashable { case photos, name, knowledge, share }

    private var form: some View {
        VStack(alignment: .leading, spacing: 18) {
            // "Je to <nazev>?": park z mapovych dat u pinu, po Ano doplni nazev, typ a udaje o parku.
            // Nahore, at je hned videt (od 2026-12-05).
            if let candidate = parkSuggestion {
                ParkSuggestionRow(candidate: candidate) {
                    withAnimation(.snappy(duration: 0.25)) { acceptPark(candidate) }
                } onNo: {
                    withAnimation(.snappy(duration: 0.25)) { _ = answeredParks.insert(candidate.id) }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
            // 1. Fotka. Pri psani (klavesnice zabere pul obrazovky) se velka fotka schova, at zbyde misto.
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Photos", systemImage: "photo.on.rectangle.angled")
                if !photos.isEmpty && !isTyping { photoBanner }
                if let notSpot { notSpotCard(notSpot) }
                PhotosPicker(selection: $pickerItems, maxSelectionCount: 10, matching: .images, preferredItemEncoding: .current) {
                    HStack(spacing: 8) {
                        if isLoadingPhotos {
                            ProgressView()
                        } else {
                            Image(systemName: "plus")
                        }
                        Text(photos.isEmpty ? "Add photos" : "Add more photos")
                    }
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.accentColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isLoadingPhotos)
            }
            .id(FormRow.photos)
            // 2. Nazev.
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Name", systemImage: "character.cursor.ibeam")
                TextField("Name", text: $name, prompt: Text(suggestedName))
                    .font(.headline)
                    .focused($focus, equals: .name)
                    .submitLabel(.done)
                    .limitedText($name, .spotName)
                    .modifier(FieldBox())
            }
            .id(FormRow.name)
            // 3. Typ (a pod nim dalsi typy v `SpotDetailsFields`).
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Type", systemImage: "mappin.circle.fill")
                // Po skupinach (od 2026-12-05): napred street spoty (nejcastejsi), pod nimi skatepark a pumptracky.
                ForEach(SpotGroup.pickerSections) { section in
                    if let title = section.title {
                        TypeGroupCaption(title: title)
                    }
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 5), count: section.columns), spacing: 5) {
                        ForEach(section.types) { t in
                            TypeButton(type: t, isSelected: type == t) {
                                withAnimation(.spring(duration: 0.25)) { details.setType(t) }
                            }
                        }
                    }
                }
            }
            // 4. az 6. Dalsi typy, popis, vyhazovani, nejlepsi doba.
            SpotDetailsFields(details: $details, isTyping: $isTypingDetails)
            // 7. Street knowledge (nepovinne, ulozi se se spotem). U skateparku a pumptracku ne.
            if !details.isPark {
                NewSpotKnowledgeFields(drafts: $knowledge)
                    .id(FormRow.knowledge)
            }
            // 8. Nesdilet verejne: uplne na konci, ne v pripnutem panelu (od 2026-12-02).
            ShareChoiceSection(choice: $shareChoice)
                .id(FormRow.share)
        }
    }

    /// Fotka, nazev (sam se doplni) a typ jsou potreba. Popis a nejlepsi doba jsou bonus.
    private var completeness: SpotCompleteness { details.completeness(hasPhoto: !photos.isEmpty) }

    private var isReadyToSave: Bool {
        completeness.canSave(withoutPhoto: request.isSharedSpot && !shareChoice.isPublic)
    }

    private var saveButton: some View {
        // Neuplny spot nejde ulozit: tlacitko rika, co chybi (pole je videt i v ukazateli nad nim).
        let ready = isReadyToSave
        let active = canSave && ready
        return Button(action: canSave ? save : zoomCloser) {
            HStack(spacing: 8) {
                if isSaving {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: !canSave ? "plus.magnifyingglass" : ready ? "checkmark" : "pencil")
                }
                Text(!canSave ? "Zoom in on the spot" : ready ? (shareChoice.isPublic ? "Save and share" : "Save spot") : "Fill in the rest to save")
            }
            .font(.headline.weight(.heavy))
            .foregroundStyle(active ? Color.white : canSave ? Color.secondary : Color.accentColor)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                active ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(uiColor: .secondarySystemFill)),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .disabled(isSaving || isLoadingPhotos || (canSave && !ready))
    }

    private var isTyping: Bool { focus == .name || isTypingDetails }

    /// Mala fotka (pri psani), nebo u spotu bez fotky ikonka typu.
    @ViewBuilder
    private var thumbnail: some View {
        if let first = photos.first, let image = previews[first.file] ?? first.thumbnail {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 64, height: 64)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .accessibilityHidden(true)
        } else {
            typeIcon
        }
    }

    private var typeIcon: some View {
        Image((type ?? .other).iconName)
            .resizable()
            .scaledToFit()
            .frame(width: 34, height: 40)
            .frame(width: 64, height: 64)
            .background((type ?? .other).color.opacity(0.16), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .accessibilityHidden(true)
    }

    /// Velka fotka nahore v panelu, at je videt, co je to za prekazku. Tuk ji otevre pres celou
    /// obrazovku se zoomem. Vic fotek se posouva do stran.
    private var photoBanner: some View {
        let photos = self.photos
        let height: CGFloat = 112
        return VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                // Poradi podrzenim a posunutim (od 2026-12-06), prvni fotka je titulni.
                ReorderableRow(ids: photos.map(\.file),
                               tileWidth: photos.count == 1 ? geo.size.width : min(geo.size.width * 0.78, 300),
                               spacing: 8,
                               onMove: { from, to in self.photos = PhotoOrder.move(self.photos, from: from, to: to) },
                               onTap: onTapPhoto,
                               isScrollDisabled: photos.count == 1) { file, i in
                    bannerImage(i, photos[i])
                        .frame(height: height)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: "arrow.up.left.and.arrow.down.right")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 30, height: 30)
                                .background(.black.opacity(0.45), in: Circle())
                                .padding(8)
                        }
                        .overlay(alignment: .bottomLeading) {
                            if i == 0 && photos.count > 1 {
                                Text("Cover")
                                    .font(.caption.weight(.heavy))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(.black.opacity(0.5), in: Capsule())
                                    .padding(10)
                            }
                        }
                        .contentShape(Rectangle())
                        .accessibilityElement(children: .ignore)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel(photos.count > 1 ? Text("Photo \(i + 1) of \(photos.count), tap to enlarge") : Text("Spot photo, tap to enlarge"))
                        .accessibilityAction { onTapPhoto(i) }
                }
                .padding(.vertical, -4)
            }
            .frame(height: height)
            if photos.count > 1 {
                Text("Hold a photo and drag it to change the order. The first one is the cover.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func onTapPhoto(_ i: Int) {
        focus = nil
        viewer = ViewerRequest(index: i)
    }

    @ViewBuilder
    private func bannerImage(_ i: Int, _ photo: NewSpotPhoto) -> some View {
        if let image = previews[photo.file] ?? photo.thumbnail {
            Image(uiImage: image).resizable().scaledToFill()
                // Video (od verze 1.1): plakat se znackou, tuk prehraje video pres celou obrazovku.
                .overlay(alignment: .bottomLeading) {
                    if photo.isVideo { VideoBadge(compact: true).padding(6) }
                }
        } else {
            Color(uiColor: .tertiarySystemFill)
        }
    }

    /// Nahledy do panelu postupne mimo hlavni vlakno (jen ty, ktere jeste nejsou).
    private func loadPreviews() async {
        for photo in photos where previews[photo.file] == nil {
            let file = photo.file
            let image = await Task.detached(priority: .userInitiated) {
                PhotoLocation.thumbnail(of: file, maxPixels: 1200)
            }.value
            if let image { previews[photo.file] = image }
        }
    }

    /// Z vysky celeho mesta nejde pin presne umistit, ulozit jde az po priblizeni (vyrez do 2 km).
    private var canSave: Bool { isCloseEnough(visibleRegion) }

    private func isCloseEnough(_ region: MKCoordinateRegion) -> Bool {
        region.span.latitudeDelta < Self.maxSaveSpan
    }

    /// Nejvetsi vyska vyrezu (ve stupnich, asi 2 km), ze ktere jde spot ulozit.
    static let maxSaveSpan = 0.018

    /// Nazev, ktery se pouzije, kdyz uzivatel zadny nenapise: typ a ulice pod pinem.
    private var suggestedName: String {
        let base = type?.shortName ?? String(localized: "Spot")
        guard let street = street.street, !street.isEmpty else { return base }
        return "\(base), \(street)"
    }

    // MARK: Akce

    private func setCollapsed(_ collapsed: Bool) {
        // Otazka "Neni to tenhle spot?" v panelu: panel zustava otevreny.
        guard collapsed != isCollapsed, duplicateQuestion == nil else { return }
        if collapsed && isTyping { hideKeyboard() }
        withAnimation(.snappy(duration: 0.3)) { isCollapsed = collapsed }
    }

    /// Tuk nebo posun mapy: schovat klavesnici a zmensit panel.
    private func mapTouched() {
        if focus != nil || isTypingDetails { hideKeyboard() }
        setCollapsed(true)
    }

    /// Vybrane misto z hledani: mapa se na nej priblizi (tak blizko, ze jde rovnou ulozit).
    private func go(to item: MKMapItem) {
        focus = nil
        search.clear()
        didFindPlace = true
        withAnimation { camera = .region(.around(item.placemark.coordinate, meters: 200)) }
    }

    private func cancel() {
        hideKeyboard()
        for photo in photos { photo.discard() }
        onClose()
    }

    private func hideKeyboard() {
        focus = nil
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// Z dalky tlacitko misto ulozeni priblizi mapu o kus bliz ke stredu.
    private func zoomCloser() {
        let span = MKCoordinateSpan(
            latitudeDelta: visibleRegion.span.latitudeDelta / 4,
            longitudeDelta: visibleRegion.span.longitudeDelta / 4
        )
        withAnimation { camera = .region(MKCoordinateRegion(center: center, span: span)) }
    }

    private func save() {
        guard !isSaving else { return }
        hideKeyboard()
        // Fotka nevypada jako spot a spot ma byt verejny: napred odpovedet (jina fotka, nebo jen pro me).
        if notSpot != nil {
            withAnimation(.snappy(duration: 0.3)) { isCollapsed = false }
            showNotSpot += 1
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            return
        }
        // Neni to spot, ktery uz na mape je? (Jednou, po "Ne" uz ne.)
        if askAboutDuplicates() { return }
        // Fotka s polohou daleko od pinu: spis je spatne pin. Jen se zeptat, nezakazovat.
        if !confirmedFar, let far = OnSiteCheck.farPhoto(photos: photos.map(\.coordinate), pin: center) {
            farQuestion = FarPhotoQuestion(coordinate: far)
            return
        }
        guard isReadyToSave else { return }
        if shareChoice.isPublic && !Community.shared.rulesAccepted {
            isAskingRules = true
            return
        }
        isSaving = true
        let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let spot = Spot(
            name: TextLimits.clean(typed.isEmpty ? suggestedName : typed, .spotName),
            type: type ?? .other,
            latitude: center.latitude,
            longitude: center.longitude
        )
        details.apply(to: spot)
        let photos = self.photos
        // Overeno na miste: fotka s polohou do 250 m od pinu. Poloha fotky se nikam neuklada.
        // Jen fotky, ktere filtrem prosly (kancelar s polohou na miste spot neoveri).
        let passing = photos.filter { photoVerdicts[$0.file]?.reason == nil }
        spot.verifiedOnSite = OnSiteCheck.isVerified(photos: passing.map(\.coordinate), pin: center)
        Task {
            if !photos.isEmpty {
                // Ulozi se nove prekreslene kopie bez metadat, originaly (s GPS) se smazou.
                let files = photos.map(\.file)
                let saved = await Task.detached(priority: .userInitiated) {
                    files.compactMap { PhotoStore.save(imageAt: $0) }
                }.value
                // Nejvys 2 videa na spot (`VideoRules`).
                let limited = VideoRules.limit(existing: [], adding: saved)
                PhotoStore.delete(limited.dropped)
                spot.photoIDs = limited.accepted
                for photo in photos { photo.discard() }
            }
            context.insert(spot)
            try? context.save()
            // Verejne (zverejni se po ulozeni, viz `Community.publishReadySpots`), jen ja, nebo crew.
            shareChoice.apply(to: [spot], in: context)
            // Street knowledge az po volbe crew, at je ve stejne zone jako spot.
            if !knowledge.isEmpty && !spot.type.isPark {
                for draft in knowledge { draft.insert(for: spot, in: context) }
                try? context.save()
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onSave(spot)
        }
    }

    // MARK: Kontrola fotek (od 2026-12-02)

    /// Prvni fotka, ktera nevypada jako spot, kdyz ma byt spot verejny. "Jen pro me" otazku schova
    /// (zpet na verejne ji ukaze znovu, fotka by stejne do komunity nesla).
    private var notSpot: NotSpotPhoto? {
        guard shareChoice.isPublic else { return nil }
        for (i, photo) in photos.enumerated() {
            if let reason = photoVerdicts[photo.file]?.reason { return NotSpotPhoto(index: i, file: photo.file, reason: reason) }
        }
        return nil
    }

    /// Projde nove fotky (Vision v telefonu, screenshot z metadat). Bezi na pozadi, formular jde vyplnovat dal.
    private func checkPhotos() async {
        for photo in photos where photoVerdicts[photo.file] == nil {
            let verdict = await PhotoGate.verdict(newPhoto: photo.file, origin: photo.origin)
            withAnimation(.snappy(duration: 0.25)) { photoVerdicts[photo.file] = verdict }
        }
    }

    /// "Tohle nevypada jako spot" pod fotkou: proc a dve volby.
    private func notSpotCard(_ item: NotSpotPhoto) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                if photos.count > 1, item.index < photos.count {
                    bannerImage(item.index, photos[item.index])
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Label("This doesn't look like a spot", systemImage: "exclamationmark.triangle.fill")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.orange)
                    Text(PhotoGate.addingNotice(item.reason))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            HStack(spacing: 8) {
                Button { replacePhoto(item.file) } label: {
                    Text("Choose another photo")
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                Button { withAnimation(.snappy(duration: 0.25)) { shareChoice = .onlyMe } } label: {
                    Text("Add just for me")
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .foregroundStyle(.primary)
            }
            .font(.subheadline.weight(.bold))
            .buttonStyle(.plain)
            .multilineTextAlignment(.center)
            // Je to spot (od verze 1.2): fotka neni zablokovana, moderator ji zkontroluje pred zverejnenim.
            if PhotoOverrule.canOverrule(item.reason) {
                Button { overrule(item.file) } label: {
                    Label("It's a spot, send for review", systemImage: "checkmark.shield")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.primary)
            }
        }
        .padding(12)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .transition(.opacity)
    }

    /// "Je to spot, poslat ke schvaleni": fotka zustane, je sporna a ulozena si to zapamatuje (`PhotoStore.save`).
    private func overrule(_ file: URL) {
        PhotoGate.overrule(newPhotos: [file])
        guard let verdict = photoVerdicts[file] else { return }
        withAnimation(.snappy(duration: 0.25)) { photoVerdicts[file] = PhotoOverrule.verdict(verdict, overruled: true) }
    }

    /// "Vybrat jinou fotku": tahle fotka pryc (i docasna kopie) a hned vyber fotek.
    private func replacePhoto(_ file: URL) {
        guard let i = photos.firstIndex(where: { $0.file == file }) else { return }
        let photo = photos.remove(at: i)
        photo.discard()
        PhotoGate.forgetNew([file])
        photoVerdicts[file] = nil
        photoHashes[file] = nil
        previews[file] = nil
        Task { await loadPreviews() }
        isPickingPhotos = true
    }

    // MARK: Je to <nazev>? (od 2026-12-05)

    /// Prvni nabidka, na kterou jezdec jeste neodpovedel. Jen kdyz typ neni vybrany, nebo je to park.
    private var parkSuggestion: ParkCandidate? {
        guard type == nil || type?.isPark == true, duplicateQuestion == nil else { return nil }
        return parkCandidates.first { !answeredParks.contains($0.id) }
    }

    /// Kdy hledat znovu: posunuty pin (asi po 10 m) nebo zmena mezi street a parkem.
    private var parkLookupKey: String {
        let looks = type == nil || type?.isPark == true
        return looks ? String(format: "%.4f,%.4f,%@", center.latitude, center.longitude, type?.isPark == true ? "park" : "any") : "off"
    }

    /// Hleda park u pinu, kdyz se pin chvili nehybe. Apple Mapy vzdy, OpenStreetMap jen kdyz je vybrany
    /// park (at se poloha pinu u kazdeho street spotu neposila dalsi sluzbe).
    private func lookUpParks() async {
        guard parkLookupKey != "off" else { return }
        #if DEBUG
        // `-demoParkSuggestion`: vymyslena nabidka bez site (screenshoty v simulatoru).
        if ProcessInfo.processInfo.arguments.contains("-demoParkSuggestion") {
            parkCandidates = [ParkCandidate(
                id: "demo", name: "Skatepark Štvanice", type: .skatepark,
                latitude: center.latitude, longitude: center.longitude,
                info: ParkInfo(cover: .outdoor, fee: .free, hours: "Mo-Su 08:00-22:00", website: "stvanice.cz",
                               address: "Ostrov Štvanice, Praha", source: .osm))]
            if ProcessInfo.processInfo.arguments.contains("-parkSuggestionYes") {
                try? await Task.sleep(for: .seconds(2))
                acceptPark(parkCandidates[0])
            }
            return
        }
        #endif
        try? await Task.sleep(for: .milliseconds(900))
        guard !Task.isCancelled else { return }
        let found = type?.isPark == true
            ? await ParkLookup.candidates(near: center)
            : await ParkLookup.appleCandidates(near: center)
        guard !Task.isCancelled else { return }
        withAnimation(.snappy(duration: 0.25)) { parkCandidates = found }
    }

    /// "Ano, je to on": nazev (kdyz neni napsany), typ a prazdne udaje o parku z mapovych dat.
    private func acceptPark(_ candidate: ParkCandidate) {
        let result = ParkLookupRules.apply(candidate, name: name, type: type, park: details.park)
        name = result.name
        details.setType(result.type)
        details.park = result.park
        answeredParks.insert(candidate.id)
    }

    // MARK: Duplicity

    /// Spoty k porovnani, kdyz kontrola neprobehla uz pred otevrenim (pridani bez fotky). Bez fotky
    /// jde jen o vzdalenost, otisky se nepocitaji.
    private func prepareDuplicateCheck() async {
        guard duplicatePool == nil else { return }
        let reference = request.photo?.coordinate ?? request.placeCoordinate ?? request.fallbackRegion.center
        let byFile = await PhotoFingerprint.hashes(of: photos.map(\.file))
        let pool = await PhotoFingerprint.existing(request.known, latitude: reference.latitude, longitude: reference.longitude)
        photoHashes = byFile
        duplicatePool = pool
    }

    /// Pri Ulozit: je pin blizko jineho spotu, nebo ma nektery spot stejnou fotku? Otazka se ukaze
    /// primo v panelu misto formulare (ne jako dalsi okno pres panel). Vraci true, kdyz se pta.
    private func askAboutDuplicates() -> Bool {
        guard !duplicatesDeclined, duplicateQuestion == nil, !isSaving else { return false }
        let pool = duplicatePool ?? request.known.map {
            DuplicateCheck.Existing(id: $0.id, latitude: $0.latitude, longitude: $0.longitude, isPark: $0.type.isPark)
        }
        let found = DuplicateCheck.candidates(
            latitude: center.latitude, longitude: center.longitude,
            hashes: photos.compactMap { photoHashes[$0.file] }, among: pool, newIsPark: details.isPark
        )
        guard !found.isEmpty else { return false }
        let ids = Set(found.map(\.id))
        let photos = self.photos, hashes = photoHashes
        hideKeyboard()
        withAnimation(.snappy(duration: 0.3)) {
            isCollapsed = false
            duplicateQuestion = DuplicateQuestion(
                spots: request.known.filter { ids.contains($0.id) },
                candidates: found,
                addablePhotos: { id in DuplicateActions.addable(photos, hashes: hashes, to: id, pool: pool).count }
            )
        }
        return true
    }

    /// Otazka v panelu: Ano = existujici spot, Ne = zpet k formulari a ulozit.
    private func duplicatePanel(_ question: DuplicateQuestion, height: CGFloat) -> some View {
        DuplicateSheet(question: question) { id, addPhotos in
            useExisting(id, addPhotos: addPhotos)
        } onNo: {
            duplicatesDeclined = true
            withAnimation(.snappy(duration: 0.3)) { duplicateQuestion = nil }
            save()
        }
        .padding(.top, 4)
        .frame(height: height)
        .transition(.opacity)
    }

    /// "Ano, je to on": novy spot nevznikne (`DuplicateActions`) a otevre se karta existujiciho.
    private func useExisting(_ id: UUID, addPhotos: Bool) {
        guard !isSaving else { return }
        isSaving = true
        let photos = self.photos, hashes = photoHashes, pool = duplicatePool ?? []
        Task {
            await DuplicateActions.useExisting(id, photos: photos, hashes: hashes, pool: pool, addPhotos: addPhotos, in: context)
            onExisting(id)
        }
    }
}

/// Fotka, ktera pri pridani nevypada jako spot.
private struct NotSpotPhoto {
    let index: Int
    let file: URL
    let reason: PhotoBlockReason
}

// MARK: - Casti

private struct TypeButton: View {
    let type: SpotType
    let isSelected: Bool
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(type.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 28, height: 33)
                    .scaleEffect(isSelected ? 1.12 : 1)
                Text(type.shortName)
                    .font(.caption2.weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .background(
                isSelected ? AnyShapeStyle(type.color.opacity(0.2)) : AnyShapeStyle(Color(uiColor: .secondarySystemFill).opacity(0.6)),
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isSelected ? type.color : .clear, lineWidth: 2)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(type.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct RoundButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .bold))
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

struct HintChip: View {
    let text: LocalizedStringKey
    let systemImage: String

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: Capsule())
            .transition(.opacity)
    }
}

/// Tip pod napovedou: fotka nema polohu (nebo spot vznika bez fotky), tuk otevre navod "Poloha u fotek",
/// krizek ho schova naporad.
private struct LocationTipChip: View {
    /// Spot z fotky (bez polohy). Bez fotky jiny text: proc polohu zapnout na priste.
    var hasPhoto: Bool
    var open: () -> Void
    var dismiss: () -> Void

    private var title: LocalizedStringKey {
        hasPhoto ? "Tip: turn on location for photos" : "Tip: photos with location put the spot on the map"
    }

    var body: some View {
        HStack(spacing: 4) {
            Button(action: open) {
                Label(title, systemImage: "camera.fill")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(Color.accentColor)
            }
            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }
            .accessibilityLabel("Hide tip")
        }
        .buttonStyle(.plain)
        .padding(.leading, 12)
        .padding(.trailing, 4)
        .padding(.vertical, 4)
        .background(.regularMaterial, in: Capsule())
        .transition(.opacity)
    }
}

/// Ktera fotka se ma otevrit pres celou obrazovku.
struct ViewerRequest: Identifiable {
    let index: Int
    var id: Int { index }
}
