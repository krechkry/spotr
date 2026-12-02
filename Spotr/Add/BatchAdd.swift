import SwiftUI
import SwiftData
import MapKit

/// Vic fotek najednou (vyber v appce nebo "Sdilet > Spotr" z alba): fotky jsou uz rozdelene
/// na spoty podle polohy (`PhotoGrouper`). Uzivatel jen zkontroluje, vybere typy a ulozi.
struct BatchRequest: Identifiable {
    let id = UUID()
    let photos: [NewSpotPhoto]
    /// Ulozene spoty, ke kterym se muzou fotky pridat (kdyz je spot do 25 m).
    let existing: [DuplicateFinder.Existing]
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
    /// Ulozeny spot do 25 m. Kdyz `addToExisting`, fotky se pridaji k nemu misto noveho spotu.
    var match: DuplicateFinder.Match?
    var addToExisting = true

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

    var mergesIntoExisting: Bool { match != nil && addToExisting }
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

    init(request: BatchRequest, onClose: @escaping () -> Void, onSave: @escaping (BatchResult) -> Void) {
        self.request = request
        self.onClose = onClose
        self.onSave = onSave
        let photos = request.photos
        let result = PhotoGrouper.group(photos.map {
            PhotoGrouper.Item(latitude: $0.coordinate?.latitude, longitude: $0.coordinate?.longitude, date: $0.date)
        })
        let finder = DuplicateFinder(existing: request.existing)
        _spots = State(initialValue: result.groups.map { indexes in
            var spot = BatchSpot(photos: indexes.map { photos[$0] })
            let c = spot.center
            spot.match = finder.nearest(c.latitude, c.longitude)
            return spot
        })
        _withoutLocation = State(initialValue: result.withoutLocation.map { photos[$0] })
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach($spots) { $spot in
                        BatchSpotRow(spot: $spot) { split(spot.id) } onPhoto: { i in
                            viewer = StripViewer(files: spot.photos.map(\.file), index: i)
                        }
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
        .task { await lookUpStreets() }
        .fullScreenCover(item: $viewer) { request in
            let files = request.files
            PhotoViewer(count: files.count, startIndex: request.index, load: { i in
                PhotoLocation.thumbnail(of: files[i], maxPixels: 3000)
            }) {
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
        let finder = DuplicateFinder(existing: request.existing)
        let parts = original.photos.map { photo -> BatchSpot in
            var spot = BatchSpot(photos: [photo], details: original.details, street: original.street)
            let c = spot.center
            spot.match = finder.nearest(c.latitude, c.longitude)
            return spot
        }
        withAnimation(.snappy) { spots.replaceSubrange(i...i, with: parts) }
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
        for photo in request.photos { photo.discard() }
        onClose()
    }

    private func save() {
        guard !isSaving else { return }
        hideKeyboard()
        if shareChoice.isPublic && !Community.shared.rulesAccepted {
            isAskingRules = true
            return
        }
        isSaving = true
        let chosen = spots
        let leftOut = spots.filter { !$0.isIncluded }.flatMap(\.photos)
        let toPlace = placeWithoutLocation ? withoutLocation : []
        let dropped = placeWithoutLocation ? [] : withoutLocation
        Task {
            var result = BatchResult(toPlace: toPlace)
            let existingByID = Dictionary(uniqueKeysWithValues: fetchExisting(chosen).map { ($0.id, $0) })
            for item in chosen where item.isIncluded {
                // Ulozi se nove prekreslene kopie bez metadat, originaly (s GPS) se smazou.
                let files = item.photos.map(\.file)
                let ids = await Task.detached(priority: .userInitiated) {
                    files.compactMap { PhotoStore.save(imageAt: $0) }
                }.value
                for photo in item.photos { photo.discard() }

                // Overeno na miste: fotka s polohou do 250 m od pinu (poloha fotky se nikam neuklada).
                let located = item.photos.map(\.coordinate)
                if item.mergesIntoExisting, let id = item.match?.existingID, let spot = existingByID[id] {
                    spot.photoIDs.append(contentsOf: ids)
                    if !spot.isCommunity, OnSiteCheck.isVerified(photos: located, pin: spot.coordinate) { spot.verifiedOnSite = true }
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
                    spot.photoIDs = ids
                    spot.verifiedOnSite = OnSiteCheck.isVerified(photos: located, pin: c)
                    context.insert(spot)
                    result.added.append(spot)
                }
            }
            for photo in leftOut + dropped { photo.discard() }
            try? context.save()
            shareChoice.apply(to: result.added, in: context)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onSave(result)
        }
    }

    private func fetchExisting(_ items: [BatchSpot]) -> [Spot] {
        let ids = Set(items.filter { $0.isIncluded && $0.mergesIntoExisting }.compactMap { $0.match?.existingID })
        guard !ids.isEmpty else { return [] }
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        return all.filter { ids.contains($0.id) }
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

// MARK: - Radek jednoho spotu

private struct BatchSpotRow: View {
    @Binding var spot: BatchSpot
    var onSplit: () -> Void
    var onPhoto: (Int) -> Void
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
                if let match = spot.match {
                    existingChoice(match)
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

    /// Ulozeny spot do 25 m: pridat fotky k nemu, nebo zalozit novy.
    private func existingChoice(_ match: DuplicateFinder.Match) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Your spot \(match.existingName) is close (\(Int(match.meters.rounded())) m)", systemImage: "mappin.circle.fill")
                .font(.subheadline.weight(.semibold))
            Picker("What to do with the photos", selection: $spot.addToExisting) {
                Text("Add the photos to it").tag(true)
                Text("New spot").tag(false)
            }
            .pickerStyle(.segmented)
        }
    }

    private var typeMenu: some View {
        Menu {
            ForEach(SpotType.allCases) { t in
                Button {
                    spot.type = t
                    spot.details.extraTypes.removeAll { $0 == t }
                } label: {
                    Label { Text(t.name) } icon: { Image(t.iconName) }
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
