import SwiftUI
import SwiftData

/// Kontrola pred ulozenim: prevod vrstev a barev na typy, duplicity, ukazkove spoty, fotky.
struct ImportReview: View {
    let batch: ImportBatch
    var onDone: (ImportCommitter.Summary) -> Void

    @Environment(\.modelContext) private var context

    enum DuplicateAction: String, CaseIterable, Identifiable {
        case merge, skip, add
        var id: String { rawValue }
        var label: String {
            switch self {
            case .merge: String(localized: "Merge")
            case .skip: String(localized: "Skip")
            case .add: String(localized: "Add separately")
            }
        }
    }

    struct Group: Identifiable {
        let id: String
        let layer: String
        let colorHex: String?
        let count: Int
    }

    @State private var groups: [Group] = []
    /// Typ vrstvy (skupiny). Chybi = "Podle jmena": kazdy spot dostane typ podle sveho jmena (od 1.0.1).
    @State private var groupTypes: [String: SpotType] = [:]
    /// Skupiny, ktere se nemaji importovat.
    @State private var skippedGroups: Set<String> = []
    /// Spoty, ktere vypadaji jako skatepark, hala, pumptrack nebo bikepark: importuji se jako park
    /// (od 2026-12-05 maji vlastni typy, do te doby se ve vychozim stavu neimportovaly).
    @State private var skateparkIDs: Set<UUID> = []
    @State private var parkTypes: [UUID: SpotType] = [:]
    @State private var skipSkateparks = false
    /// Skateparky, ktere chce uzivatel presto importovat.
    @State private var keptSkateparks: Set<UUID> = []
    @State private var guesses: [UUID: [SpotType]] = [:]
    @State private var guessFromNames = true
    @State private var existing: [DuplicateFinder.Existing] = []
    @State private var sampleIDs: Set<UUID> = []
    @State private var deleteSamples = true
    @State private var duplicates: [UUID: DuplicateFinder.Match] = [:]
    @State private var defaultDuplicateAction: DuplicateAction = .merge
    @State private var duplicateOverrides: [UUID: DuplicateAction] = [:]
    @State private var downloadPhotos = true
    /// Seznam z importu: spoty z mapy nebo seznamu Google pohromade pod stejnym jmenem.
    @State private var makeList = false
    @State private var listName = ""
    @State private var isPrepared = false
    @State private var isSaving = false
    @State private var saveProgress = 0.0

    private var remotePhotoCount: Int { batch.places.reduce(0) { $0 + $1.photoURLs.count } }
    private var embeddedPhotoCount: Int { batch.places.reduce(0) { $0 + $1.embeddedPhotos.count } }
    private var guessedCount: Int { guesses.values.filter { !$0.isEmpty }.count }

    var body: some View {
        Form {
            summarySection
            if isPrepared {
                typesSection
                if !skateparkPlaces.isEmpty { skateparksSection }
                if !duplicatePlaces.isEmpty { duplicatesSection }
                if !sampleIDs.isEmpty { samplesSection }
                if remotePhotoCount > 0 { photosSection }
                listSection
            }
        }
        .safeAreaInset(edge: .bottom) { importButton }
        .navigationTitle("Review import")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isSaving)
        .interactiveDismissDisabled(isSaving)
        .task { prepare() }
        #if DEBUG
        // `-importAutoSave`: import se sam ulozi (zkouseni dalsiho kroku v simulatoru, napr. parovani s galerii).
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-importAutoSave") else { return }
            try? await Task.sleep(for: .milliseconds(1500))
            if !isSaving { save() }
        }
        #endif
        .onChange(of: deleteSamples) { _, _ in findDuplicates() }
    }

    // MARK: Sekce

    private var summarySection: some View {
        Section {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(batch.format.label)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.15), in: Capsule())
                    if batch.isExperimental {
                        Text("Experimental")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color.orange.opacity(0.15), in: Capsule())
                    }
                }
                Text(batch.title).font(.title3.weight(.heavy))
                Text(summaryLine).foregroundStyle(.secondary)
                if isPrepared { TypeCountBar(counts: typeCounts) }
            }
            .padding(.vertical, 4)
        } footer: {
            if batch.skipped > 0 {
                Text("Skipped, no location: \(batch.skipped) (lines, routes, rows without coordinates).")
            }
        }
    }

    private var summaryLine: String {
        var parts = [CountText.spots(batch.places.count)]
        let photos = remotePhotoCount + embeddedPhotoCount
        if photos > 0 { parts.append(CountText.photos(photos)) }
        return parts.joined(separator: " · ")
    }

    private var typesSection: some View {
        Section {
            ForEach(groups) { group in
                HStack(spacing: 12) {
                    Circle()
                        .fill(group.colorHex.map { Color(uiColor: UIColor(hex: UInt32($0, radix: 16) ?? 0x7D8794)) } ?? .gray.opacity(0.4))
                        .frame(width: 22, height: 22)
                        .overlay(Circle().stroke(.black.opacity(0.1)))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.layer.isEmpty ? String(localized: "No layer") : group.layer).lineLimit(2)
                            .strikethrough(skippedGroups.contains(group.id))
                        Text(verbatim: "\(ColorName.name(group.colorHex)) · \(CountText.spots(group.count))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    TypeMenu(selection: typeBinding(group.id), isSkipped: skipBinding(group.id))
                }
            }
            Toggle(isOn: $guessFromNames) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Guess the type from the name")
                    Text("Like rail, stairs, ledge, gap. \(recognizedText)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Layers and colors to types")
        } footer: {
            Text("Each layer gets a type from its name, like Rails = rail. You can change it, like \"red = rail\", or not import a layer at all. By name means every spot gets its type from its own name, and Random jib if that doesn't work. You can change the type of any spot later.")
        }
    }

    /// "Pozna se u 3 spotu" (plural varianty v String Catalogu).
    private var recognizedText: String {
        String(localized: "Recognized for \(guessedCount) spots.")
    }

    private var skateparksSection: some View {
        Section {
            if !skateparkPlaces.isEmpty {
                Toggle("Don't import skate/bikeparks and pumptracks (\(skateparkPlaces.count))", isOn: $skipSkateparks)
                if skipSkateparks {
                    DisclosureGroup("Show \(CountText.spots(skateparkPlaces.count))") {
                        ForEach(skateparkPlaces) { place in
                            Button {
                                if keptSkateparks.contains(place.id) { keptSkateparks.remove(place.id) } else { keptSkateparks.insert(place.id) }
                            } label: {
                                HStack {
                                    Text(place.name.isEmpty ? String(localized: "No name") : place.name).lineLimit(1).foregroundStyle(.primary)
                                    Spacer()
                                    Text(keptSkateparks.contains(place.id) ? "Import" : "Don't import")
                                        .font(.callout.weight(.semibold))
                                        .foregroundStyle(keptSkateparks.contains(place.id) ? Color.accentColor : .red)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        } header: {
            Text("Skate/bikeparks and pumptracks")
        } footer: {
            Text("The app spots skateparks, indoor parks, pumptracks and bikeparks by name, description or layer. They come in as their own type, in the filter under Skate/bikeparks and Pumptracks.")
        }
    }

    private var duplicatesSection: some View {
        Section {
            Picker("Spots you already have", selection: $defaultDuplicateAction) {
                Text("Merge").tag(DuplicateAction.merge)
                Text("Skip").tag(DuplicateAction.skip)
            }
            .pickerStyle(.segmented)
            .onChange(of: defaultDuplicateAction) { _, _ in duplicateOverrides = [:] }
            DisclosureGroup("Show \(CountText.spots(duplicatePlaces.count))") {
                ForEach(duplicatePlaces) { place in
                    if let match = duplicates[place.id] {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(place.name.isEmpty ? String(localized: "No name") : place.name).lineLimit(1)
                                Text("\(Int(match.meters.rounded())) m from “\(match.existingName)”")
                                    .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                            }
                            Spacer()
                            Menu(action(for: place.id).label) {
                                ForEach(DuplicateAction.allCases) { a in
                                    Button(a.label) { duplicateOverrides[place.id] = a }
                                }
                            }
                            .font(.callout.weight(.semibold))
                        }
                    }
                }
            }
        } header: {
            Text("Duplicates: \(duplicatePlaces.count) within 25 m")
        } footer: {
            Text("A spot within 25 m of one you already have. Merging keeps the original spot where it is and adds the description, photos and any missing type.")
        }
    }

    private var samplesSection: some View {
        Section {
            Toggle("Delete the sample spots (\(sampleIDs.count))", isOn: $deleteSamples)
        } footer: {
            Text("Made-up spots from the first launch, so they don't get mixed up with yours.")
        }
    }

    private var listSection: some View {
        Section {
            Toggle("Make a list from it", isOn: $makeList)
            if makeList {
                TextField("List name", text: $listName)
                    .submitLabel(.done)
                    .limitedText($listName, .listName)
            }
        } footer: {
            Text("The imported spots stay together in a list with this name (menu > Lists), on the map with one tap. If you import the same map again, the spots go into the same list.")
        }
    }

    private var photosSection: some View {
        Section {
            Toggle("Download photos (\(remotePhotoCount))", isOn: $downloadPhotos)
        } footer: {
            Text("They download in the background after the import, the spots are on the map right away. Photos from someone else's map are just for you, don't publish them without the author's permission.")
        }
    }

    private var importButton: some View {
        VStack(spacing: 8) {
            if isSaving {
                ProgressView(value: saveProgress) { Text("Saving spots…") }
                    .padding(.horizontal, 4)
            }
            Button(action: save) {
                Text(isSaving ? String(localized: "Saving…") : buttonTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(!isPrepared || isSaving || planned.items.isEmpty)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var buttonTitle: String {
        let plan = planned
        let added = plan.items.filter { $0.mergeInto == nil }.count
        let merged = plan.items.count - added
        if added == 0 && merged > 0 { return String(localized: "Merge \(CountText.spots(merged))") }
        return merged > 0
            ? String(localized: "Import \(added) and merge \(merged)")
            : String(localized: "Import \(CountText.spots(added))")
    }

    // MARK: Logika

    private func prepare() {
        guard !isPrepared else { return }
        // Skupiny podle vrstvy a barvy
        var counts: [String: (Int, ImportedPlace)] = [:]
        var order: [String] = []
        for p in batch.places {
            if counts[p.groupKey] == nil { order.append(p.groupKey) }
            counts[p.groupKey, default: (0, p)].0 += 1
        }
        groups = order.map { key in
            let (n, sample) = counts[key]!
            return Group(id: key, layer: sample.layer, colorHex: sample.colorHex, count: n)
        }.sorted { $0.count > $1.count }
        // Typ vrstvy podle jejiho jmena (Rails = rail), jinak Podle jmena (od 1.0.1).
        for group in groups {
            if let type = LayerType.guess(layer: group.layer) { groupTypes[group.id] = type }
        }
        // Odhad typu z nazvu, typu v souboru a vrstvy
        var g: [UUID: [SpotType]] = [:]
        for p in batch.places {
            g[p.id] = TypeGuess.types(for: [p.name, p.typeHint, p.layer].joined(separator: " "))
        }
        guesses = g
        // Skateparky, pumptracky a bikeparky: importuji se jako park (od 2026-12-05).
        for p in batch.places {
            if let park = SkateparkGuess.parkType(p) { parkTypes[p.id] = park }
        }
        skateparkIDs = Set(parkTypes.keys)
        // Spoty v telefonu
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        existing = all.map {
            DuplicateFinder.Existing(id: $0.id, name: $0.name, latitude: $0.latitude, longitude: $0.longitude,
                                     isCommunity: $0.isCommunity, isSample: $0.isSample)
        }
        sampleIDs = Set(all.filter(\.isSample).map(\.id))
        findDuplicates()
        // Seznam z Google Map nebo z My Maps odkazem = rovnou seznam se stejnym jmenem.
        listName = TextLimits.clean(batch.title, .listName)
        makeList = batch.format == .googleList || ((batch.format == .kml || batch.format == .kmz) && batch.sourceURL != nil)
        isPrepared = true
    }

    private func findDuplicates() {
        let pool = DuplicateFinder.mergePool(existing, deletingSamples: deleteSamples)
        duplicates = DuplicateFinder(existing: pool).matches(for: batch.places)
        duplicateOverrides = duplicateOverrides.filter { duplicates[$0.key] != nil }
    }

    private var duplicatePlaces: [ImportedPlace] {
        batch.places.filter { duplicates[$0.id] != nil && !isExcluded($0) }
    }

    private func action(for id: UUID) -> DuplicateAction {
        duplicateOverrides[id] ?? defaultDuplicateAction
    }

    private func typeBinding(_ key: String) -> Binding<SpotType?> {
        Binding(get: { groupTypes[key] }, set: { groupTypes[key] = $0 })
    }

    private func skipBinding(_ key: String) -> Binding<Bool> {
        Binding(get: { skippedGroups.contains(key) }, set: { if $0 { skippedGroups.insert(key) } else { skippedGroups.remove(key) } })
    }

    private func types(for p: ImportedPlace) -> [SpotType] {
        // Park je jen park (i ve skupine "cervena = rail"), street typy se k nemu nepridavaji.
        if let park = parkTypes[p.id] { return [park] }
        let guessed = guessFromNames ? (guesses[p.id] ?? []) : []
        return LayerType.types(layer: groupTypes[p.groupKey], guessed: guessed)
    }

    /// Skateparky mimo skupiny, ktere se neimportuji celé.
    private var skateparkPlaces: [ImportedPlace] {
        batch.places.filter { skateparkIDs.contains($0.id) && !skippedGroups.contains($0.groupKey) }
    }

    /// Spot se neimportuje: jeho skupina je vypnuta, nebo je to park a parky se neimportuji.
    private func isExcluded(_ p: ImportedPlace) -> Bool {
        if skippedGroups.contains(p.groupKey) { return true }
        return skipSkateparks && skateparkIDs.contains(p.id) && !keptSkateparks.contains(p.id)
    }

    private var planned: (items: [ImportCommitter.Item], skipped: Int) {
        var items: [ImportCommitter.Item] = []
        var skipped = 0
        for p in batch.places {
            if isExcluded(p) {
                skipped += 1
                continue
            }
            var merge: UUID?
            if let match = duplicates[p.id] {
                switch action(for: p.id) {
                case .skip:
                    skipped += 1
                    continue
                case .merge: merge = match.existingID
                case .add: merge = nil
                }
            }
            items.append(ImportCommitter.Item(place: p, types: types(for: p), mergeInto: merge))
        }
        return (items, skipped)
    }

    /// Kolik spotu bude mit ktery hlavni typ (v poradi typu).
    private var typeCounts: [(SpotType, Int)] {
        var c: [SpotType: Int] = [:]
        for p in batch.places where !isExcluded(p) {
            c[types(for: p).first ?? .other, default: 0] += 1
        }
        return SpotType.allCases.compactMap { type in c[type].map { (type, $0) } }
    }

    private func save() {
        let plan = planned
        isSaving = true
        Task {
            let summary = await ImportCommitter.commit(
                batch: batch,
                items: plan.items,
                skipped: plan.skipped,
                deleteSamples: deleteSamples && !sampleIDs.isEmpty,
                downloadPhotos: downloadPhotos,
                context: context
            ) { saveProgress = $0 }
            var result = summary
            if makeList {
                result.listMessage = ImportCommitter.makeList(named: listName, spotIDs: summary.spotIDs, context: context)
            }
            isSaving = false
            onDone(result)
        }
    }

}

/// Barevny prouzek: kolik spotu bude mit ktery typ.
private struct TypeCountBar: View {
    let counts: [(SpotType, Int)]

    var body: some View {
        let total = max(counts.reduce(0) { $0 + $1.1 }, 1)
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(counts, id: \.0) { type, n in
                        Rectangle().fill(type.color)
                            .frame(width: max(3, (geo.size.width - CGFloat(counts.count) * 2) * CGFloat(n) / CGFloat(total)))
                    }
                }
                .clipShape(Capsule())
            }
            .frame(height: 10)
            FlowRow(counts: counts)
        }
        .padding(.top, 4)
    }
}

private struct FlowRow: View {
    let counts: [(SpotType, Int)]
    var body: some View {
        FlowLayout(spacing: 10) {
            ForEach(counts, id: \.0) { type, n in
                HStack(spacing: 4) {
                    Circle().fill(type.color).frame(width: 8, height: 8)
                    Text("\(type.shortName) \(n)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}

/// Vyber typu pro skupinu: mala ikonka a nazev, v nabidce vsechny typy.
private struct TypeMenu: View {
    /// `nil` = Podle jmena (typ podle jmena kazdeho spotu).
    @Binding var selection: SpotType?
    @Binding var isSkipped: Bool

    var body: some View {
        Menu {
            Button {
                selection = nil
                isSkipped = false
            } label: {
                if selection == nil && !isSkipped {
                    Label("By name", systemImage: "checkmark")
                } else {
                    Label("By name", systemImage: "textformat")
                }
            }
            Divider()
            ForEach(SpotGroup.pickerSections) { section in
                Section(section.title ?? "") {
                    ForEach(section.types) { type in
                        Button {
                            selection = type
                            isSkipped = false
                        } label: {
                            if type == selection && !isSkipped {
                                Label(type.name, systemImage: "checkmark")
                            } else {
                                Text(type.name)
                            }
                        }
                    }
                }
            }
            Divider()
            Button(role: .destructive) {
                isSkipped = true
            } label: {
                Label("Don't import", systemImage: isSkipped ? "checkmark" : "nosign")
            }
        } label: {
            if isSkipped {
                HStack(spacing: 6) {
                    Text("Don't import").font(.callout.weight(.semibold))
                    Image(systemName: "chevron.up.chevron.down").font(.caption2.weight(.bold))
                }
                .foregroundStyle(.red)
            } else {
                typeLabel
            }
        }
    }

    private var typeLabel: some View {
        Group {
            HStack(spacing: 6) {
                if let selection {
                    Image(selection.iconName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 22, height: 26)
                    Text(selection.shortName)
                        .font(.callout.weight(.semibold))
                } else {
                    Image(systemName: "textformat")
                        .font(.callout.weight(.semibold))
                    Text("By name")
                        .font(.callout.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize()
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(Color.accentColor)
        }
    }
}
