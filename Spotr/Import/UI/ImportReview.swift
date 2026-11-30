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
            case .merge: "Sloučit"
            case .skip: "Přeskočit"
            case .add: "Přidat zvlášť"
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
    @State private var groupTypes: [String: SpotType] = [:]
    /// Skupiny, ktere se nemaji importovat (treba skateparky, Spotr je jen street).
    @State private var skippedGroups: Set<String> = []
    /// Skupiny, ktere appka sama nastavila na "Neimportovat", protoze jsou skoro cele ze skateparku.
    @State private var autoSkippedGroups: Set<String> = []
    /// Spoty, ktere vypadaji jako skatepark nebo hala.
    @State private var skateparkIDs: Set<UUID> = []
    @State private var skipSkateparks = true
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
                if !skateparkPlaces.isEmpty || !autoSkippedGroups.isEmpty { skateparksSection }
                if !duplicatePlaces.isEmpty { duplicatesSection }
                if !sampleIDs.isEmpty { samplesSection }
                if remotePhotoCount > 0 { photosSection }
            }
        }
        .safeAreaInset(edge: .bottom) { importButton }
        .navigationTitle("Kontrola importu")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(isSaving)
        .interactiveDismissDisabled(isSaving)
        .task { prepare() }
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
                        Text("Experimentální")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(Color.orange.opacity(0.15), in: Capsule())
                    }
                }
                Text(batch.title).font(.title3.weight(.heavy))
                Text(summaryLine).foregroundStyle(.secondary)
                if isPrepared { CategoryBar(counts: categoryCounts) }
            }
            .padding(.vertical, 4)
        } footer: {
            if batch.skipped > 0 {
                Text("Přeskočeno bez polohy: \(batch.skipped) (čáry, trasy, řádky bez souřadnic).")
            }
        }
    }

    private var summaryLine: String {
        var parts = ["\(batch.places.count) \(Self.spotWord(batch.places.count))"]
        let photos = remotePhotoCount + embeddedPhotoCount
        if photos > 0 { parts.append("\(photos) \(Self.photoWord(photos))") }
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
                        Text(group.layer.isEmpty ? "Bez vrstvy" : group.layer).lineLimit(2)
                            .strikethrough(skippedGroups.contains(group.id))
                        Text("\(ColorName.czech(group.colorHex)) · \(group.count) \(Self.spotWord(group.count))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    TypeMenu(selection: typeBinding(group.id), isSkipped: skipBinding(group.id))
                }
            }
            Toggle(isOn: $guessFromNames) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Poznat typ z názvu")
                    Text("Třeba rail, schody, ledge, gap. Pozná se u \(guessedCount) \(Self.spotWord(guessedCount)).")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        } header: {
            Text("Vrstvy a barvy na typy")
        } footer: {
            Text("Každé skupině z původní mapy můžeš dát typ spotu, třeba \"červená = rail\", nebo ji vůbec neimportovat (třeba skateparky). Skupina s typem Random jib dostane typ podle názvu spotu, a když ho nepozná, zůstane Random jib. Typ jde později změnit u každého spotu.")
        }
    }

    private var skateparksSection: some View {
        Section {
            if !skateparkPlaces.isEmpty {
                Toggle("Skateparky neimportovat (\(skateparkPlaces.count))", isOn: $skipSkateparks)
                if skipSkateparks {
                    DisclosureGroup("Ukázat \(skateparkPlaces.count) \(Self.spotWord(skateparkPlaces.count))") {
                        ForEach(skateparkPlaces) { place in
                            Button {
                                if keptSkateparks.contains(place.id) { keptSkateparks.remove(place.id) } else { keptSkateparks.insert(place.id) }
                            } label: {
                                HStack {
                                    Text(place.name.isEmpty ? "Bez názvu" : place.name).lineLimit(1).foregroundStyle(.primary)
                                    Spacer()
                                    Text(keptSkateparks.contains(place.id) ? "Importovat" : "Neimportovat")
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
            Text("Skateparky")
        } footer: {
            Text(skateparksFooter)
        }
    }

    private var skateparksFooter: String {
        var text = "Spotr je jen street. Skatepark a halu appka pozná podle názvu, popisu nebo vrstvy (skatepark, hala, indoor, DIY park)."
        let still = groups.filter { autoSkippedGroups.contains($0.id) && skippedGroups.contains($0.id) }
        if !still.isEmpty {
            let names = still.map { "„" + ($0.layer.isEmpty ? ColorName.czech($0.colorHex) : "\($0.layer), \(ColorName.czech($0.colorHex))") + "“" }
            text += still.count == 1
                ? " Skupina \(names[0]) je skoro celá ze skateparků, proto je nastavená na Neimportovat. Jde to změnit nahoře."
                : " Skupiny \(names.joined(separator: ", ")) jsou skoro celé ze skateparků, proto jsou nastavené na Neimportovat. Jde to změnit nahoře."
        }
        return text
    }

    private var duplicatesSection: some View {
        Section {
            Picker("Spoty, které už máš", selection: $defaultDuplicateAction) {
                Text("Sloučit").tag(DuplicateAction.merge)
                Text("Přeskočit").tag(DuplicateAction.skip)
            }
            .pickerStyle(.segmented)
            .onChange(of: defaultDuplicateAction) { _, _ in duplicateOverrides = [:] }
            DisclosureGroup("Ukázat \(duplicatePlaces.count) \(Self.spotWord(duplicatePlaces.count))") {
                ForEach(duplicatePlaces) { place in
                    if let match = duplicates[place.id] {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(place.name.isEmpty ? "Bez názvu" : place.name).lineLimit(1)
                                Text("\(Int(match.meters.rounded())) m od „\(match.existingName)“")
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
            Text("Duplicity: \(duplicatePlaces.count) do 25 m")
        } footer: {
            Text("Spot do 25 m od spotu, který už máš. Sloučení nechá původní spot na místě a doplní do něj popis, fotky a chybějící typ.")
        }
    }

    private var samplesSection: some View {
        Section {
            Toggle("Smazat ukázkové spoty (\(sampleIDs.count))", isOn: $deleteSamples)
        } footer: {
            Text("Vymyšlené spoty z prvního spuštění, ať se nepletou s tvými.")
        }
    }

    private var photosSection: some View {
        Section {
            Toggle("Stáhnout fotky (\(remotePhotoCount))", isOn: $downloadPhotos)
        } footer: {
            Text("Stahují se na pozadí po importu, spoty jsou na mapě hned. Fotky z cizí mapy jsou jen pro tebe, bez souhlasu autora je nezveřejňuj.")
        }
    }

    private var importButton: some View {
        VStack(spacing: 8) {
            if isSaving {
                ProgressView(value: saveProgress) { Text("Ukládám spoty…") }
                    .padding(.horizontal, 4)
            }
            Button(action: save) {
                Text(isSaving ? "Ukládám…" : buttonTitle)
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
        if added == 0 && merged > 0 { return "Sloučit \(merged) \(Self.spotWord(merged))" }
        return merged > 0 ? "Importovat \(added) a sloučit \(merged)" : "Importovat \(added) \(Self.spotWord(added))"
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
        // Odhad typu z nazvu, typu v souboru a vrstvy
        var g: [UUID: [SpotType]] = [:]
        for p in batch.places {
            g[p.id] = TypeGuess.types(for: [p.name, p.typeHint, p.layer].joined(separator: " "))
        }
        guesses = g
        // Skateparky (Spotr je jen street)
        skateparkIDs = Set(batch.places.filter(SkateparkGuess.isSkatepark).map(\.id))
        autoSkippedGroups = SkateparkGuess.groupsToSkip(batch.places, skateparks: skateparkIDs)
        skippedGroups.formUnion(autoSkippedGroups)
        // Spoty v telefonu
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        existing = all.map { DuplicateFinder.Existing(id: $0.id, name: $0.name, latitude: $0.latitude, longitude: $0.longitude) }
        sampleIDs = Set(all.filter(\.isSample).map(\.id))
        findDuplicates()
        isPrepared = true
    }

    private func findDuplicates() {
        let pool = deleteSamples ? existing.filter { !sampleIDs.contains($0.id) } : existing
        duplicates = DuplicateFinder(existing: pool).matches(for: batch.places)
        duplicateOverrides = duplicateOverrides.filter { duplicates[$0.key] != nil }
    }

    private var duplicatePlaces: [ImportedPlace] {
        batch.places.filter { duplicates[$0.id] != nil && !isExcluded($0) }
    }

    private func action(for id: UUID) -> DuplicateAction {
        duplicateOverrides[id] ?? defaultDuplicateAction
    }

    private func typeBinding(_ key: String) -> Binding<SpotType> {
        Binding(get: { groupTypes[key] ?? .other }, set: { groupTypes[key] = $0 })
    }

    private func skipBinding(_ key: String) -> Binding<Bool> {
        Binding(get: { skippedGroups.contains(key) }, set: { if $0 { skippedGroups.insert(key) } else { skippedGroups.remove(key) } })
    }

    private func types(for p: ImportedPlace) -> [SpotType] {
        let group = groupTypes[p.groupKey] ?? .other
        let guessed = guessFromNames ? (guesses[p.id] ?? []) : []
        if group != .other { return [group] + guessed.filter { $0 != group } }
        return guessed.isEmpty ? [.other] : guessed
    }

    /// Skateparky mimo skupiny, ktere se neimportuji celé.
    private var skateparkPlaces: [ImportedPlace] {
        batch.places.filter { skateparkIDs.contains($0.id) && !skippedGroups.contains($0.groupKey) }
    }

    /// Spot se neimportuje: jeho skupina je vypnuta, nebo je to skatepark.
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

    private var categoryCounts: [(SpotCategory, Int)] {
        var c: [SpotCategory: Int] = [:]
        for p in batch.places where !isExcluded(p) {
            c[(types(for: p).first ?? .other).category, default: 0] += 1
        }
        return SpotCategory.allCases.compactMap { cat in c[cat].map { (cat, $0) } }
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
            isSaving = false
            onDone(summary)
        }
    }

    static func photoWord(_ n: Int) -> String {
        switch n {
        case 1: "fotka"
        case 2...4: "fotky"
        default: "fotek"
        }
    }

    static func spotWord(_ n: Int) -> String {
        switch n {
        case 1: "spot"
        case 2...4: "spoty"
        default: "spotů"
        }
    }
}

/// Barevny prouzek: kolik spotu bude v ktere kategorii.
private struct CategoryBar: View {
    let counts: [(SpotCategory, Int)]

    var body: some View {
        let total = max(counts.reduce(0) { $0 + $1.1 }, 1)
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(counts, id: \.0) { cat, n in
                        Rectangle().fill(cat.color)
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
    let counts: [(SpotCategory, Int)]
    var body: some View {
        FlowLayout(spacing: 10) {
            ForEach(counts, id: \.0) { cat, n in
                HStack(spacing: 4) {
                    Circle().fill(cat.color).frame(width: 8, height: 8)
                    Text("\(cat.name) \(n)").font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                }
            }
        }
    }
}

/// Vyber typu pro skupinu: mala ikonka a nazev, v nabidce vsechny typy.
private struct TypeMenu: View {
    @Binding var selection: SpotType
    @Binding var isSkipped: Bool

    var body: some View {
        Menu {
            ForEach(SpotType.allCases) { type in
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
            Divider()
            Button(role: .destructive) {
                isSkipped = true
            } label: {
                Label("Neimportovat", systemImage: isSkipped ? "checkmark" : "nosign")
            }
        } label: {
            if isSkipped {
                HStack(spacing: 6) {
                    Text("Neimportovat").font(.callout.weight(.semibold))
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
                Image(selection.iconName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 26)
                Text(selection.shortName)
                    .font(.callout.weight(.semibold))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .foregroundStyle(Color.accentColor)
        }
    }
}
