import SwiftUI
import SwiftData
import MapKit

/// Vic spotu najednou do seznamu (z menu + na mape a z "Do seznamu" u filtru). Napred se vybere
/// seznam, pak spoty: od prvniho kroku je jasne, kam se pridava (Krystof 2026-12-01).
struct BulkSelectRequest: Identifiable {
    let id = UUID()
    /// Spoty, ze kterych se vybira (uz po filtru), v poradi, jak se maji ukazat.
    let candidates: [UUID]
    /// Spoty ve vyrezu mapy. Nil = jen vsechny vyfiltrovane (z "Do seznamu" u filtru).
    var inView: Set<UUID>? = nil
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

/// Pridani do seznamu: napred seznam (nebo novy), pak spoty zaskrtavanim.
struct BulkSelectSheet: View {
    let request: BulkSelectRequest
    /// Hotovo: hlaska pro mapu.
    var onDone: (String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var chosenListID: UUID?

    var body: some View {
        NavigationStack {
            ListChooser { list in chosenListID = list.id }
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                }
                .navigationDestination(item: $chosenListID) { id in
                    SpotSelection(request: request, listID: id) { message in
                        onDone(message)
                        dismiss()
                    }
                }
        }
        .fontDesign(.rounded)
    }
}

/// Spoty do vybraneho seznamu: zaskrtavani, hledani, Vybrat vse. Spoty, ktere uz v seznamu jsou, tu nejsou.
private struct SpotSelection: View {
    let request: BulkSelectRequest
    let listID: UUID
    var finish: (String) -> Void

    @Environment(\.modelContext) private var context
    @Query private var spots: [Spot]
    @Query private var lists: [SpotList]
    @Query private var entries: [ListEntry]
    @State private var selected: Set<UUID> = []
    @State private var onlyInView = true
    @State private var search = ""
    @State private var didStart = false

    private var list: SpotList? { lists.first { $0.id == listID } }

    var body: some View {
        List {
            if request.inView != nil {
                Section {
                    Picker("Spots", selection: $onlyInView) {
                        Text("On the map (\(inViewIDs.count))").tag(true)
                        Text("All (\(candidateIDs.count))").tag(false)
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
                    Text(search.isEmpty ? emptyText : String(localized: "Nothing found."))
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
            } footer: {
                if alreadyInList > 0 {
                    Text("Spots already in the list aren't shown: \(alreadyInList).")
                }
            }
        }
        .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search spots"))
        .navigationTitle(String(localized: "Add to \(list?.name ?? "")"))
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) { addButton }
        .onAppear(perform: start)
        .sensoryFeedback(.selection, trigger: selected.count)
    }

    private var emptyText: String {
        request.inView != nil && onlyInView
            ? String(localized: "No spots here. Move the map or switch to All.")
            : String(localized: "No more spots to add.")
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
        Button(action: add) {
            Text(selected.isEmpty
                 ? String(localized: "Tap the spots to add")
                 : String(localized: "Add \(CountText.spots(selected.count)) to \(list?.name ?? "")"))
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .disabled(selected.isEmpty || list == nil)
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }

    // MARK: Logika

    private var byID: [UUID: Spot] {
        Dictionary(spots.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    /// Spoty, ktere uz v seznamu jsou.
    private var members: Set<UUID> {
        guard let list else { return [] }
        return ListActions.spotIDs(in: list, spots: spots, entries: entries)
    }

    private var candidateIDs: [UUID] {
        let inList = members
        return request.candidates.filter { !inList.contains($0) }
    }

    private var inViewIDs: [UUID] {
        guard let inView = request.inView else { return [] }
        return candidateIDs.filter { inView.contains($0) }
    }

    private var alreadyInList: Int { request.candidates.count - candidateIDs.count }

    /// Spoty podle prepinace a hledani.
    private var shown: [Spot] {
        let map = byID
        let ids = request.inView != nil && onlyInView ? inViewIDs : candidateIDs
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
        if request.inView != nil, inViewIDs.isEmpty { onlyInView = false }
        if request.selectAll { selected = Set(shown.map(\.id)) }
    }

    private func toggle(_ id: UUID) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func toggleAll() {
        let ids = shown.map(\.id)
        if allShownSelected { selected.subtract(ids) } else { selected.formUnion(ids) }
    }

    private func add() {
        guard let list else { return }
        let map = byID
        // Poradi jako v seznamu, at se spoty pridaji, jak je clovek videl.
        let chosen = request.candidates.compactMap { selected.contains($0) ? map[$0] : nil }
        let result = ListActions.add(chosen, to: list, myID: CloudSync.shared.myID, in: context)
        finish(ListActions.message(result, listName: list.name))
    }
}

/// Prvni krok pridani do seznamu: do ktereho seznamu (nebo novy).
struct ListChooser: View {
    /// Po vyberu seznamu se vybiraji spoty (false = pridaji se rovnou, treba cely import).
    var picksSpotsAfter = true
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
            } header: {
                Text("Which list do you want to add spots to?")
                    .textCase(nil)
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
                    if picksSpotsAfter {
                        Text("Then you pick the spots. A spot can be in many lists, but only in one crew list.")
                    } else {
                        Text("A spot can be in many lists, but only in one crew list.")
                    }
                }
            }
        }
        .navigationTitle("Add to a list")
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
