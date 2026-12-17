import SwiftUI
import SwiftData
import MapKit

/// Vic fotek najednou (vyber v appce nebo "Sdilet > Spotr" z alba): fotky jsou uz rozdelene
/// na spoty podle polohy (`PhotoGrouper`). Uzivatel jen zkontroluje, vybere typy a ulozi.
struct BatchRequest: Identifiable {
    let id = UUID()
    let photos: [NewSpotPhoto]
    /// Spoty v telefonu (moje i verejne od ostatnich), ke kterym se muzou fotky pridat (duplicity, `DuplicateCheck`).
    let known: [KnownSpot]
}

/// Jeden budouci spot v seznamu.
struct BatchSpot: Identifiable {
    let id = UUID()
    var photos: [NewSpotPhoto]
    /// Typ a podrobnosti (dalsi typy, popis, vyhazovani, nejlepsi doba), stejne jako u jednoho spotu.
    var details = SpotDetails()
    var name = ""
    var street: String?
    var isIncluded = true
    /// Spoty, kterymi by to mohlo byt (do 40 m nebo se stejnou fotkou), napred nejpravdepodobnejsi.
    var candidates: [DuplicateCheck.Candidate] = []
    /// Vybrany z kandidatu. Kdyz `addToExisting`, fotky se pridaji k nemu misto noveho spotu.
    var matchID: UUID?
    var addToExisting = false
    /// Jezdec sam odpovedel na "Neni to tenhle spot?" (Ano / Ne nebo Jiny spot). Druha kontrola
    /// duplicit po spocitani otisku fotek pak jeho volbu neprepise (od 2026-12-02).
    var decided = false
    /// "Pridat jen pro me" u fotky, ktera nevypada jako spot: spot se sam nezverejni.
    var keepPrivate = false

    var type: SpotType? {
        get { details.type }
        set { details.type = newValue }
    }

    /// Rozbalene podrobnosti v seznamu.
    var isExpanded = false

    var center: CLLocationCoordinate2D {
        let coords = photos.compactMap(\.coordinate)
        guard !coords.isEmpty else { return CLLocationCoordinate2D(latitude: 0, longitude: 0) }
        return CLLocationCoordinate2D(
            latitude: coords.map(\.latitude).reduce(0, +) / Double(coords.count),
            longitude: coords.map(\.longitude).reduce(0, +) / Double(coords.count)
        )
    }

    var suggestedName: String {
        let base = type?.shortName ?? String(localized: "Spot")
        guard let street, !street.isEmpty else { return base }
        return "\(base), \(street)"
    }

    var mergesIntoExisting: Bool { matchID != nil && addToExisting }

    var match: DuplicateCheck.Candidate? { candidates.first { $0.id == matchID } }

    /// Volba u skupiny je jezdcova: sam odpovedel na otazku, nebo uz vyplnil nazev ci podrobnosti
    /// (ty by se pri "pridat fotky k existujicimu" schovaly a neulozily).
    var keepsChoice: Bool { decided || !name.isEmpty || details != SpotDetails() }

    /// Kandidati podle polohy skupiny a otisku jejich fotek. Vychozi "je to on" jen u skoro jistych
    /// (stejna fotka nebo do 25 m), jinak se jen pta.
    ///
    /// Pousti se dvakrat: hned podle polohy a znovu po spocitani otisku fotek (`findDuplicates`).
    /// Kdyz uz jezdec rozhodl nebo neco vyplnil, druhe spusteni jen doplni kandidaty, volba zustane.
    mutating func findCandidates(in pool: [DuplicateCheck.Existing], hashes: [URL: UInt64]) {
        let c = center
        let previous = candidates
        candidates = DuplicateCheck.candidates(
            latitude: c.latitude, longitude: c.longitude, hashes: photos.compactMap { hashes[$0.file] }, among: pool,
            newIsPark: details.isPark
        )
        guard keepsChoice else {
            matchID = candidates.first?.id
            addToExisting = candidates.first?.isLikely ?? false
            return
        }
        // Vybrany spot zustane v nabidce, i kdyby ho nove kandidaty vytlacili.
        if let id = matchID, !candidates.contains(where: { $0.id == id }) {
            if let old = previous.first(where: { $0.id == id }) { candidates.append(old) } else { matchID = nil }
        }
        // Nova otazka (treba stejna fotka dal nez 40 m) se jen ukaze, odpoved "Ne, novy spot" zustane.
        if matchID == nil {
            matchID = candidates.first?.id
            addToExisting = false
        }
    }
}

/// Vysledek ulozeni: co pribylo a ktere fotky bez polohy se maji jeste umistit rucne.
struct BatchResult {
    var added: [Spot] = []
    var merged: [Spot] = []
    var toPlace: [NewSpotPhoto] = []
}

struct BatchAddView: View {
    let request: BatchRequest
    var onClose: () -> Void
    var onSave: (BatchResult) -> Void

    @Environment(\.modelContext) private var context
    @State private var spots: [BatchSpot]
    @State private var withoutLocation: [NewSpotPhoto]
    @State private var placeWithoutLocation = true
    @State private var isSaving = false
    /// Komu nove spoty patri (vychozi verejne, jak budou hotove).
    @State private var shareChoice: ShareChoice = .everyone
    @State private var isAskingRules = false
    /// Fotky otevrene pres celou obrazovku.
    @State private var viewer: StripViewer?
    /// Duplicity: spoty s otisky fotek a otisky mych fotek podle souboru.
    @State private var pool: [DuplicateCheck.Existing] = []
    @State private var hashes: [URL: UInt64] = [:]
    /// Kontrola fotek hned pri pridani (od 2026-12-02, `PhotoGate`): vysledek podle souboru.
    @State private var verdicts: [URL: PhotoVerdict] = [:]
    /// Fotky vyhozene z "Odebrat fotku" (docasne kopie se smazou pri ulozeni nebo zruseni).
    @State private var removed: [NewSpotPhoto] = []
    /// Ulozit s nezodpovezenou otazkou: posun na ten spot.
    @State private var scrollTarget: UUID?

    init(request: BatchRequest, onClose: @escaping () -> Void, onSave: @escaping (BatchResult) -> Void) {
        self.request = request
        self.onClose = onClose
        self.onSave = onSave
        let photos = request.photos
        let result = PhotoGrouper.group(photos.map {
            PhotoGrouper.Item(latitude: $0.coordinate?.latitude, longitude: $0.coordinate?.longitude, date: $0.date)
        })
        // Kandidati na duplicitu: hned podle polohy, stejna fotka az po spocitani otisku (`findDuplicates`).
        let nearPool = request.known.map { DuplicateCheck.Existing(id: $0.id, latitude: $0.latitude, longitude: $0.longitude, isPark: $0.type.isPark) }
        _spots = State(initialValue: result.groups.map { indexes in
            var spot = BatchSpot(photos: indexes.map { photos[$0] })
            spot.findCandidates(in: nearPool, hashes: [:])
            return spot
        })
        _pool = State(initialValue: nearPool)
        _withoutLocation = State(initialValue: result.withoutLocation.map { photos[$0] })
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach($spots) { $spot in
                        BatchSpotRow(spot: $spot, known: request.known, notSpot: notSpot(spot)) { split(spot.id) } onPhoto: { i in
                            viewer = StripViewer(files: spot.photos.map(\.file), index: i)
                        } onRemoveNotSpot: {
                            removeNotSpotPhotos(spot.id)
                        } onOverrule: {
                            overrule(spot.id)
                        }
                        .id(spot.id)
                    }
                    if !withoutLocation.isEmpty { noLocationSection }
                    // Nesdilet verejne: na konci seznamu, ne v pripnutem panelu s ulozenim (od 2026-12-02).
                    ShareChoiceSection(choice: $shareChoice)
                        .padding(14)
                        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
                .padding(.horizontal, 14)
                .padding(.top, 4)
                .padding(.bottom, 100)
            }
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: scrollTarget) { _, id in
                guard let id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .top) }
                scrollTarget = nil
            }
            }
        }
        .overlay(alignment: .bottom) { saveButton }
        .sheet(isPresented: $isAskingRules) {
            CommunityRulesSheet {
                isAskingRules = false
                save()
            }
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .fontDesign(.rounded)
        .task {
            await findDuplicates()
            await lookUpStreets()
        }
        .task { await checkPhotos() }
        .fullScreenCover(item: $viewer) { request in
            let files = request.files
            PhotoViewer(count: files.count, startIndex: request.index, load: { i in
                PhotoLocation.thumbnail(of: files[i], maxPixels: 3000)
            }, video: { i in .of(file: files[i]) }) {
                viewer = nil
            }
        }
        .keyboardHideButton()
    }

    // MARK: Casti

    private var header: some View {
        VStack(spacing: 6) {
            HStack {
                Button(action: cancel) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .bold))
                        .frame(width: 44, height: 44)
                        .background(.regularMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel")
                Spacer()
            }
            .overlay {
                Text(verbatim: "\(CountText.photos(request.photos.count)) = \(CountText.spots(spots.count + withoutLocation.count))")
                    .font(.headline.weight(.heavy))
            }
            Text("Photos within 30 m of each other are one spot. Pick a type for each spot and fill in the details, so everyone knows what to expect.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
        }
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private var noLocationSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("No location: \(CountText.photos(withoutLocation.count))", systemImage: "location.slash.fill")
                .font(.headline)
            PhotoStrip(photos: withoutLocation, size: 56) { i in
                viewer = StripViewer(files: withoutLocation.map(\.file), index: i)
            }
            Toggle(isOn: $placeWithoutLocation) {
                Text("After saving, I'll place them on the map by hand, one by one")
                    .font(.subheadline)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var saveButton: some View {
        let included = spots.filter(\.isIncluded)
        let merging = included.filter(\.mergesIntoExisting).count
        let adding = included.count - merging
        let placing = placeWithoutLocation ? withoutLocation.count : 0
        let enabled = included.count + placing > 0
        // Typ ma ulozeny spot vzdycky (bez vyberu Random jib), fotku taky: chybet muze jen popis.
        let unfinished = included.filter { !$0.mergesIntoExisting && $0.details.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count
        return VStack(spacing: 8) {
            if unfinished > 0 {
                // Hromadne pridani je na rychle ulozeni alba: nedoplnene spoty se ulozi jako rozpracovane.
                Label(Loc.string("\(CountText.spots(unfinished)) without a description stay in progress, only for you, until you fill them in."), systemImage: "pencil.circle")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Button(action: save) {
            HStack(spacing: 8) {
                if isSaving {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "checkmark")
                }
                Text(Self.saveTitle(adding: adding, merging: merging))
            }
            .font(.headline.weight(.heavy))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(enabled ? Color.accentColor : Color.gray, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled || isSaving)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .background(.bar)
    }

    static func saveTitle(adding: Int, merging: Int) -> String {
        switch (adding, merging) {
        case (0, 0): return Loc.string("Continue")
        case (_, 0): return Loc.string("Save \(CountText.spots(adding))")
        case (0, _): return Loc.string("Add photos to \(merging) spots")
        default: return Loc.string("Save \(CountText.spots(adding)), add photos to \(merging)")
        }
    }

    // MARK: Akce

    /// Skupinu rozdeli na samostatne spoty (kdyz to seskupeni spojilo dva ruzne spoty).
    private func split(_ id: UUID) {
        guard let i = spots.firstIndex(where: { $0.id == id }), spots[i].photos.count > 1 else { return }
        let original = spots[i]
        let parts = original.photos.map { photo -> BatchSpot in
            var spot = BatchSpot(photos: [photo], details: original.details, street: original.street)
            spot.findCandidates(in: pool, hashes: hashes)
            return spot
        }
        withAnimation(.snappy) { spots.replaceSubrange(i...i, with: parts) }
    }

    /// Otisky fotek (moje i spotu kolem) a kandidati znovu, i se stejnou fotkou. Co uz jezdec
    /// u skupiny rozhodl nebo vyplnil, se nemeni (`BatchSpot.keepsChoice`).
    private func findDuplicates() async {
        let files = request.photos.map(\.file)
        let mine = await PhotoFingerprint.hashes(of: files)
        let coords = request.photos.compactMap(\.coordinate)
        guard let first = coords.first else { return }
        let full = await PhotoFingerprint.existing(request.known, latitude: first.latitude, longitude: first.longitude)
        hashes = mine
        pool = full
        for i in spots.indices {
            let before = spots[i].candidates
            var updated = spots[i]
            updated.findCandidates(in: full, hashes: mine)
            if updated.candidates != before { spots[i] = updated }
        }
    }

    /// Ulice pro navrh nazvu, postupne (Apple omezuje pocet dotazu za minutu).
    private func lookUpStreets() async {
        let geocoder = CLGeocoder()
        for id in spots.map(\.id) {
            guard !Task.isCancelled, let spot = spots.first(where: { $0.id == id }), spot.street == nil else { continue }
            let c = spot.center
            let placemark = try? await geocoder.reverseGeocodeLocation(CLLocation(latitude: c.latitude, longitude: c.longitude)).first
            if let i = spots.firstIndex(where: { $0.id == id }) {
                spots[i].street = placemark?.thoroughfare ?? placemark?.name ?? ""
            }
        }
    }

    private func cancel() {
        for photo in request.photos + removed { photo.discard() }
        onClose()
    }

    // MARK: Kontrola fotek (od 2026-12-02)

    /// Fotky projde postupne na pozadi (Vision v telefonu, screenshot z metadat). Seznam jde vyplnovat dal.
    private func checkPhotos() async {
        // Kontrola zacala uz po vyberu fotek (`PhotoGate.prefetch`), tady se vysledky jen vezmou.
        for photo in request.photos where verdicts[photo.file] == nil {
            let verdict = await PhotoGate.verdict(newPhoto: photo.file, origin: photo.origin)
            withAnimation(.snappy(duration: 0.25)) { verdicts[photo.file] = verdict }
        }
    }

    /// Otazka "Tohle nevypada jako spot" u noveho verejneho spotu: duvod a kolik fotek ze skupiny.
    private func notSpot(_ spot: BatchSpot) -> BatchNotSpot? {
        guard shareChoice.isPublic, spot.isIncluded, !spot.keepPrivate, !spot.mergesIntoExisting else { return nil }
        let reasons = spot.photos.compactMap { verdicts[$0.file]?.reason }
        guard let first = reasons.first else { return nil }
        return BatchNotSpot(reason: first, count: reasons.count, isAll: reasons.count == spot.photos.count,
                            canOverrule: PhotoOverrule.canOverrule(reasons))
    }

    /// "Je to spot, poslat ke schvaleni": fotky skupiny, ktere nevypadaji jako spot, budou sporne
    /// (ulozene si prebiti zapamatuji v `PhotoStore.save`, od verze 1.2).
    private func overrule(_ id: UUID) {
        guard let spot = spots.first(where: { $0.id == id }) else { return }
        let files = spot.photos.map(\.file).filter { verdicts[$0]?.reason != nil }
        PhotoGate.overrule(newPhotos: files)
        withAnimation(.snappy(duration: 0.25)) {
            for file in files { verdicts[file] = verdicts[file].map { PhotoOverrule.verdict($0, overruled: true) } }
        }
    }

    /// "Odebrat fotku": pryc jen fotky, ktere nevypadaji jako spot. Kdyz jine nezbyly, spot se vynecha.
    private func removeNotSpotPhotos(_ id: UUID) {
        guard let i = spots.firstIndex(where: { $0.id == id }) else { return }
        let (bad, good) = spots[i].photos.reduce(into: ([NewSpotPhoto](), [NewSpotPhoto]())) { parts, photo in
            if verdicts[photo.file]?.reason != nil { parts.0.append(photo) } else { parts.1.append(photo) }
        }
        withAnimation(.snappy(duration: 0.25)) {
            if good.isEmpty {
                spots[i].isIncluded = false
            } else {
                spots[i].photos = good
                removed.append(contentsOf: bad)
            }
        }
    }

    private func save() {
        guard !isSaving else { return }
        hideKeyboard()
        // Pravidla komunity: pred zverejnenim i pred poslanim fotek k cizimu spotu.
        let sendsToCommunity = spots.contains { item in
            item.isIncluded && item.mergesIntoExisting && request.known.first { $0.id == item.matchID }?.isCommunity == true
        }
        // Fotka nevypada jako spot: napred odpovedet u toho spotu (odebrat, nebo jen pro me).
        if let open = spots.first(where: { notSpot($0) != nil }) {
            scrollTarget = open.id
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            return
        }
        if (shareChoice.isPublic || sendsToCommunity) && !Community.shared.rulesAccepted {
            isAskingRules = true
            return
        }
        isSaving = true
        let removed = self.removed
        let chosen = spots
        let pool = self.pool
        let hashes = self.hashes
        let verdicts = self.verdicts
        let leftOut = spots.filter { !$0.isIncluded }.flatMap(\.photos)
        let toPlace = placeWithoutLocation ? withoutLocation : []
        let dropped = placeWithoutLocation ? [] : withoutLocation
        Task {
            var result = BatchResult(toPlace: toPlace)
            var keptPrivate: [Spot] = []
            let existingByID = Dictionary(uniqueKeysWithValues: fetchExisting(chosen).map { ($0.id, $0) })
            for item in chosen where item.isIncluded {
                // K existujicimu spotu jen fotky, ktere jeste nema (stejnou fotku znovu ne).
                var photos = item.photos
                if item.mergesIntoExisting {
                    let theirs = pool.first { $0.id == item.matchID }?.hashes ?? []
                    photos = photos.filter { photo in
                        guard let h = hashes[photo.file] else { return true }
                        return !theirs.contains { DuplicateCheck.distance(h, $0) <= DuplicateCheck.samePhotoBits }
                    }
                }
                // Ulozi se nove prekreslene kopie bez metadat, originaly (s GPS) se smazou.
                let files = photos.map(\.file)
                let ids = await Task.detached(priority: .userInitiated) {
                    files.compactMap { PhotoStore.save(imageAt: $0) }
                }.value
                for photo in item.photos { photo.discard() }

                // Overeno na miste: fotka s polohou do 250 m od pinu (poloha fotky se nikam neuklada),
                // jen z fotek, ktere filtrem prosly.
                let located = photos.filter { verdicts[$0.file]?.reason == nil }.map(\.coordinate)
                if item.mergesIntoExisting, let id = item.matchID, let spot = existingByID[id] {
                    if spot.isCommunity {
                        // Cizi verejny spot: fotky jdou autorovi ke schvaleni.
                        if !ids.isEmpty { Task { await Community.shared.suggestPhotos(ids, for: spot) } }
                    } else {
                        // Nejvys 2 videa na spot (`VideoRules`).
                        let limited = VideoRules.limit(existing: spot.photoIDs, adding: ids)
                        PhotoStore.delete(limited.dropped)
                        spot.photoIDs.append(contentsOf: limited.accepted)
                        if OnSiteCheck.isVerified(photos: located, pin: spot.coordinate) { spot.verifiedOnSite = true }
                    }
                    result.merged.append(spot)
                } else {
                    let typed = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                    let c = item.center
                    let spot = Spot(
                        name: TextLimits.clean(typed.isEmpty ? item.suggestedName : typed, .spotName),
                        type: item.type ?? .other,
                        latitude: c.latitude,
                        longitude: c.longitude
                    )
                    item.details.apply(to: spot)
                    let limited = VideoRules.limit(existing: [], adding: ids)
                    PhotoStore.delete(limited.dropped)
                    spot.photoIDs = limited.accepted
                    spot.verifiedOnSite = OnSiteCheck.isVerified(photos: located, pin: c)
                    context.insert(spot)
                    result.added.append(spot)
                    if item.keepPrivate { keptPrivate.append(spot) }
                }
            }
            for photo in leftOut + dropped + removed { photo.discard() }
            try? context.save()
            shareChoice.apply(to: result.added, in: context)
            // "Pridat jen pro me": fotka nevypadala jako spot, tenhle spot se sam nezverejni.
            if !keptPrivate.isEmpty {
                for spot in keptPrivate { spot.autoPublish = false }
                try? context.save()
            }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onSave(result)
        }
    }

    private func fetchExisting(_ items: [BatchSpot]) -> [Spot] {
        let ids = Set(items.filter { $0.isIncluded && $0.mergesIntoExisting }.compactMap(\.matchID))
        guard !ids.isEmpty else { return [] }
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        return all.filter { ids.contains($0.id) }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Radek jednoho spotu

/// Spot v hromadnem pridani, jehoz fotky nevypadaji jako spot.
private struct BatchNotSpot {
    let reason: PhotoBlockReason
    /// Kolik fotek skupiny nevypada jako spot.
    let count: Int
    /// Vsechny fotky skupiny.
    let isAll: Bool
    /// Jde nabidnout "Je to spot, poslat ke schvaleni" (screenshot ne).
    var canOverrule = false
}

private struct BatchSpotRow: View {
    @Binding var spot: BatchSpot
    /// Spoty v telefonu (pro nahled kandidatu na duplicitu).
    let known: [KnownSpot]
    /// Fotka nevypada jako spot (nil = v poradku nebo uz odpovezeno).
    let notSpot: BatchNotSpot?
    var onSplit: () -> Void
    var onPhoto: (Int) -> Void
    var onRemoveNotSpot: () -> Void
    var onOverrule: () -> Void = {}
    @State private var isTyping = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                PhotoStrip(photos: spot.photos, size: 80, onTap: onPhoto)
                Spacer(minLength: 0)
                Button {
                    withAnimation(.snappy(duration: 0.2)) { spot.isIncluded.toggle() }
                } label: {
                    Image(systemName: spot.isIncluded ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(spot.isIncluded ? Color.accentColor : .secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(spot.isIncluded ? Text("Adding this spot, tap to leave it out") : Text("Left out, tap to add it"))
            }
            if spot.isIncluded {
                if let notSpot { notSpotCard(notSpot) }
                if spot.keepPrivate && !spot.mergesIntoExisting {
                    Label("Just for you, won't be public", systemImage: "lock.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                if let match = spot.match, let existing = known.first(where: { $0.id == match.id }) {
                    existingChoice(existing, match)
                }
                if !spot.mergesIntoExisting {
                    // Poradi jako pri pridani jednoho spotu: fotka (nahore), nazev, typ, pak podrobnosti.
                    HStack(spacing: 10) {
                        TextField("Name", text: $spot.name, prompt: Text(spot.suggestedName))
                            .font(.headline)
                            .submitLabel(.done)
                            .limitedText($spot.name, .spotName)
                        typeMenu
                    }
                }
                if !spot.mergesIntoExisting {
                    detailsSection
                }
                if spot.photos.count > 1 {
                    Button(action: onSplit) {
                        Label("Different spots? Split into \(CountText.spots(spot.photos.count))", systemImage: "square.split.2x1")
                            .font(.footnote.weight(.semibold))
                    }
                }
            } else {
                Text("Left out, the photos won't be saved")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .opacity(spot.isIncluded ? 1 : 0.6)
    }

    /// "Tohle nevypada jako spot": proc a dve volby (odebrat fotku nebo vynechat spot, jen pro me).
    private func notSpotCard(_ item: BatchNotSpot) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Label(item.isAll ? Loc.string("This doesn't look like a spot") : Loc.string("\(CountText.photos(item.count)) don't look like a spot"),
                      systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.orange)
                Text(PhotoGate.addingNotice(item.reason))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: 8) {
                Button(action: onRemoveNotSpot) {
                    Text(item.isAll ? "Leave it out" : item.count == 1 ? "Remove the photo" : "Remove those photos")
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 40)
                        .background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                Button { withAnimation(.snappy(duration: 0.25)) { spot.keepPrivate = true } } label: {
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
            // Je to spot (od verze 1.2): fotky skupiny nejsou zablokovane, moderator je zkontroluje.
            if item.canOverrule {
                Button(action: onOverrule) {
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
    }

    /// Podrobnosti spotu: zavrene ukazuji, kolik je vyplneno, po rozbaleni dalsi typy, popis, vyhazovani a nejlepsi doba.
    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.snappy(duration: 0.25)) { spot.isExpanded.toggle() }
            } label: {
                HStack(spacing: 10) {
                    CompletenessMeter(state: spot.details.completeness(hasPhoto: true), compact: true)
                    Image(systemName: "chevron.down")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(Color.accentColor)
                        .rotationEffect(.degrees(spot.isExpanded ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(spot.isExpanded ? Text("Hide details") : Text("Fill in the details"))
            if spot.isExpanded {
                SpotDetailsFields(details: $spot.details, isTyping: $isTyping)
                    .transition(.opacity)
            } else {
                Button {
                    withAnimation(.snappy(duration: 0.25)) { spot.isExpanded = true }
                } label: {
                    Label("Fill in the details", systemImage: "square.and.pencil")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .foregroundStyle(Color.accentColor)
                        .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// "Neni to tenhle spot?" (blizko nebo stejna fotka): pridat fotky k nemu, nebo zalozit novy.
    /// Vic kandidatu: nabidka, ktery to je.
    private func existingChoice(_ existing: KnownSpot, _ match: DuplicateCheck.Candidate) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(spot.candidates.count > 1 ? "Is it one of these spots?" : "Is it this spot?")
                .font(.subheadline.weight(.heavy))
            HStack(spacing: 10) {
                SpotThumb(spot: existing, size: 48)
                VStack(alignment: .leading, spacing: 2) {
                    Text(existing.name)
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                    Label(match.samePhoto ? (match.meters > DuplicateCheck.radius ? String(localized: "Same photo, \(DuplicateSheet.distance(match.meters)) away") : String(localized: "Same photo"))
                                          : String(localized: "\(Int(match.meters.rounded())) m away"),
                          systemImage: match.samePhoto ? "photo.on.rectangle" : "location.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(match.samePhoto ? Color.orange : Color.accentColor)
                }
                Spacer(minLength: 4)
                if spot.candidates.count > 1 {
                    Menu {
                        Picker("Which spot", selection: Binding(get: { spot.matchID }, set: { spot.matchID = $0; spot.decided = true })) {
                            ForEach(spot.candidates, id: \.id) { candidate in
                                Text(known.first { $0.id == candidate.id }?.name ?? "").tag(Optional(candidate.id))
                            }
                        }
                    } label: {
                        Text("Other spot")
                            .font(.footnote.weight(.bold))
                    }
                }
            }
            Picker("What to do with the photos", selection: Binding(get: { spot.addToExisting }, set: { spot.addToExisting = $0; spot.decided = true })) {
                Text(match.samePhoto ? "Yes, it's this one" : existing.isCommunity ? "Yes, send photos" : "Yes, add photos").tag(true)
                Text("No, new spot").tag(false)
            }
            .pickerStyle(.segmented)
            if existing.isCommunity && spot.addToExisting {
                Text("The author approves the photos before they show on the spot.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var typeMenu: some View {
        Menu {
            // Po skupinach (od 2026-12-05): street spoty, pod nimi skatepark a pumptracky.
            ForEach(SpotGroup.pickerSections) { section in
                Section(section.title ?? "") {
                    ForEach(section.types) { t in
                        Button {
                            spot.details.setType(t)
                        } label: {
                            Label { Text(t.name) } icon: { Image(t.iconName) }
                        }
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image((spot.type ?? .other).iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 30)
                Text(spot.type?.shortName ?? String(localized: "Type"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(spot.type == nil ? Color.accentColor : .primary)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background((spot.type?.color ?? Color.accentColor).opacity(0.14), in: Capsule())
        }
        .accessibilityLabel("Spot type")
    }
}

/// Nahledy fotek vedle sebe, nejvic 4, zbytek jako "+N".
private struct PhotoStrip: View {
    let photos: [NewSpotPhoto]
    let size: CGFloat
    /// Tuk na fotku (otevre ji pres celou obrazovku).
    var onTap: (Int) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(Array(photos.prefix(4).enumerated()), id: \.offset) { index, photo in
                Button { onTap(index) } label: { tile(index, photo) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Photo \(index + 1), tap to enlarge")
            }
        }
    }

    private func tile(_ index: Int, _ photo: NewSpotPhoto) -> some View {
                ZStack {
                    if let image = photo.thumbnail {
                        Image(uiImage: image).resizable().scaledToFill()
                    } else {
                        Color(uiColor: .tertiarySystemFill)
                    }
                    if index == 3, photos.count > 4 {
                        Color.black.opacity(0.45)
                        Text("+\(photos.count - 3)")
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(.white)
                    }
                }
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Fotky ze seznamu otevrene pres celou obrazovku.
private struct StripViewer: Identifiable {
    let id = UUID()
    let files: [URL]
    let index: Int
}
