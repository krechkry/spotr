import SwiftUI
import SwiftData
import MapKit

/// Vic spotu najednou do seznamu: z mapy (spoty ve vyrezu nebo vsechny, co projdou filtrem)
/// a z detailu seznamu (Pridat spoty).
struct BulkSelectRequest: Identifiable {
    let id = UUID()
    /// Spoty, ze kterych se vybira (uz po filtru), v poradi, jak se maji ukazat.
    let candidates: [UUID]
    /// Spoty ve vyrezu mapy. Nil = vyber neni z mapy (z detailu seznamu).
    var inView: Set<UUID>? = nil
    /// Rovnou do tohoto seznamu (z detailu seznamu). Nil = seznam se vybere po vyberu spotu.
    var targetListID: UUID? = nil
    /// Na zacatku vybrane vsechny (vysledek filtru).
    var selectAll = false
}

extension ListActions {
    /// Vysledek hromadneho pridani.
    struct BulkResult: Equatable {
        var added = 0
        var alreadyThere = 0
        /// Nesly pridat: jsou v jinem crew seznamu, nebo jsou cizi z crew.
        var skipped = 0
    }

    /// Prida vic spotu do seznamu najednou (jedno ulozeni na konci).
    @discardableResult
    static func add(_ spots: [Spot], to list: SpotList, myID: String, in context: ModelContext) -> BulkResult {
        var result = BulkResult()
        let entryKeys = Set(((try? context.fetch(FetchDescriptor<ListEntry>())) ?? []).filter { $0.listID == list.id }.map(\.key))
        for spot in spots {
            if let zone = list.crewZone {
                let key = ListEntry.key(listID: list.id, spotID: spot.id)
                if spot.zone == zone && entryKeys.contains(key) { result.alreadyThere += 1; continue }
                if spot.zone != zone {
                    if !spot.zone.name.isEmpty || spot.isAddedByOther(myID: myID) { result.skipped += 1; continue }
                    move(spot, to: zone, in: context)
                }
                for entry in (try? context.fetch(FetchDescriptor<ListEntry>(predicate: #Predicate { $0.key == key }))) ?? [] {
                    context.delete(entry)
                }
                context.insert(ListEntry(listID: list.id, spotID: spot.id, zone: zone))
                result.added += 1
            } else {
                let key = ListEntry.key(listID: list.id, spotID: spot.id)
                if entryKeys.contains(key) { result.alreadyThere += 1; continue }
                context.insert(ListEntry(listID: list.id, spotID: spot.id))
                result.added += 1
            }
        }
        try? context.save()
        return result
    }

    /// Hlaska po hromadnem pridani, treba "12 spotu pridano do Praha street, 3 uz tam byly".
    static func message(_ result: BulkResult, listName: String) -> String {
        var parts = [Loc.string("\(CountText.spots(result.added)) added to \(listName)")]
        if result.alreadyThere > 0 { parts.append(Loc.string("already there: \(result.alreadyThere)")) }
        if result.skipped > 0 { parts.append(Loc.string("in another crew list: \(result.skipped)")) }
        return parts.joined(separator: ", ")
    }
}

/// Vyber spotu zaskrtavanim, pak seznam. Hledani podle jmena, Vybrat vse.
struct BulkSelectSheet: View {
    let request: BulkSelectRequest
    /// Hotovo: hlaska pro mapu (nil = nic se nepridalo).
    var onDone: (String?) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var spots: [Spot]
    @Query(sort: \SpotList.createdAt) private var lists: [SpotList]
    @State private var selected: Set<UUID> = []
    @State private var onlyInView = true
    @State private var search = ""
    @State private var isChoosingList = false
    @State private var didStart = false

    var body: some View {
        NavigationStack {
            List {
                if request.inView != nil {
                    Section {
                        Picker("Spots", selection: $onlyInView) {
                            Text("On the map (\(inViewCount))").tag(true)
                            Text("All (\(request.candidates.count))").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                    } footer: {
                        Text(onlyInView ? "Spots in the part of the map you're looking at, after the filter." : "All spots that pass the filter.")
                    }
                }
                Section {
                    if shown.isEmpty {
                        Text(search.isEmpty ? "No spots here. Move the map or switch to All." : "Nothing found.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(shown) { spot in
                        Button { toggle(spot.id) } label: { row(spot) }
                    }
                } header: {
                    if !shown.isEmpty {
                        HStack {
                            Text(CountText.spots(shown.count))
                            Spacer()
                            Button(allShownSelected ? "Deselect all" : "Select all") { toggleAll() }
                                .font(.subheadline.weight(.semibold))
                                .textCase(nil)
                        }
                    }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search spots"))
            .navigationTitle(request.targetListID == nil ? "Select spots" : "Add spots")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) { addButton }
            .navigationDestination(isPresented: $isChoosingList) {
                ListChooser(selectedCount: selected.count) { list in finish(list) }
            }
        }
        .fontDesign(.rounded)
        .onAppear(perform: start)
        .sensoryFeedback(.selection, trigger: selected.count)
    }

    private func row(_ spot: Spot) -> some View {
        let isOn = selected.contains(spot.id)
        return HStack(spacing: 12) {
            Image(spot.type.iconName)
                .resizable()
                .scaledToFit()
                .frame(width: 26, height: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(spot.name)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                Text(spot.allTypes.map(\.name).joined(separator: ", "))
                    .font(.footnote)
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .lineLimit(1)
            }
            Spacer()
            Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                .font(.title3)
                .foregroundStyle(isOn ? Color.accentColor : Color(uiColor: .tertiaryLabel))
        }
        .contentShape(Rectangle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var addButton: some View {
        Button {
            if let id = request.targetListID, let list = lists.first(where: { $0.id == id }) {
                finish(list)
            } else {
                isChoosingList = true
            }
        } label: {
            Text(selected.isEmpty ? String(localized: "Select spots") : buttonTitle)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .disabled(selected.isEmpty)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var buttonTitle: String {
        if let id = request.targetListID, let list = lists.first(where: { $0.id == id }) {
            return String(localized: "Add \(CountText.spots(selected.count)) to \(list.name)")
        }
        return String(localized: "Add \(CountText.spots(selected.count)) to a list")
    }

    // MARK: Logika

    private var byID: [UUID: Spot] {
        Dictionary(spots.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    private var inViewCount: Int { request.inView?.count ?? 0 }

    /// Spoty v seznamu podle prepinace a hledani.
    private var shown: [Spot] {
        let map = byID
        var ids = request.candidates
        if let inView = request.inView, onlyInView { ids = ids.filter { inView.contains($0) } }
        let all = ids.compactMap { map[$0] }
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return all }
        return all.filter { spot in
            spot.name.localizedStandardContains(query) || spot.allTypes.contains { $0.name.localizedStandardContains(query) }
        }
    }

    private var allShownSelected: Bool {
        let ids = shown.map(\.id)
        return !ids.isEmpty && ids.allSatisfy(selected.contains)
    }

    private func start() {
        guard !didStart else { return }
        didStart = true
        // Ve vyrezu nic neni: rovnou vsechny.
        if let inView = request.inView, inView.isEmpty { onlyInView = false }
        if request.selectAll { selected = Set(shown.map(\.id)) }
    }

    private func toggle(_ id: UUID) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func toggleAll() {
        let ids = shown.map(\.id)
        if allShownSelected { selected.subtract(ids) } else { selected.formUnion(ids) }
    }

    private func finish(_ list: SpotList) {
        let map = byID
        // Poradi jako v seznamu, at se spoty pridaji, jak je clovek videl.
        let chosen = request.candidates.compactMap { selected.contains($0) ? map[$0] : nil }
        let result = ListActions.add(chosen, to: list, myID: CloudSync.shared.myID, in: context)
        onDone(ListActions.message(result, listName: list.name))
        dismiss()
    }
}

/// Do ktereho seznamu: vsechny seznamy a Novy seznam.
struct ListChooser: View {
    let selectedCount: Int
    var choose: (SpotList) -> Void

    @Environment(\.modelContext) private var context
    @Query(sort: \SpotList.createdAt) private var lists: [SpotList]
    @State private var isCreating = false
    @State private var newName = ""

    var body: some View {
        List {
            Section {
                Button {
                    newName = ""
                    isCreating = true
                } label: {
                    Label("New list", systemImage: "plus.circle.fill")
                        .fontWeight(.semibold)
                }
            }
            if !lists.isEmpty {
                Section {
                    ForEach(lists) { list in
                        Button { choose(list) } label: {
                            HStack(spacing: 14) {
                                ListIcon(list: list)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(list.name)
                                        .foregroundStyle(Color.primary)
                                    if list.isCrew {
                                        Text("Crew, everyone in it sees the spots")
                                            .font(.footnote)
                                            .foregroundStyle(Color(uiColor: .secondaryLabel))
                                    }
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                        }
                    }
                } footer: {
                    Text("A spot can be in many lists, but only in one crew list. Spots already in another crew list stay where they are.")
                }
            }
        }
        .navigationTitle(CountText.spots(selectedCount))
        .navigationBarTitleDisplayMode(.inline)
        .alert("New list", isPresented: $isCreating) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                choose(ListActions.create(name: name, in: context))
            }
        } message: {
            Text("For example Prague street, Barcelona trip, Crew.")
        }
    }
}

/// Kulate tlacitko na mape: vybrat vic spotu a dat je do seznamu.
struct SelectSpotsButton: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "checklist")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.primary)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
                .shadow(color: .black.opacity(0.16), radius: 5, y: 2)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Select spots for a list")
    }
}
