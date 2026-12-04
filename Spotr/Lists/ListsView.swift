import SwiftUI
import SwiftData

/// Ikonka seznamu: vzdy zalozka, kazdy seznam ve sve barve (at se vic seznamu rozlisi a nepletou
/// se s crew, ta ma oranzove lidi).
struct ListIcon: View {
    let list: SpotList
    var size: CGFloat = 30

    var body: some View {
        let color = ListColor.of(list.id)
        Image(systemName: "bookmark.fill")
            .font(.system(size: size * 0.45, weight: .bold))
            .foregroundStyle(color == SpotrColors.drop ? SpotrColors.darkGlyph : .white)
            .frame(width: size, height: size)
            .background(color, in: RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Barva seznamu: nahodna, ale pevna podle id (stejna na vsech zarizenich i u cele crew, nic se
/// neuklada). Bez oranzove, ta patri crew.
enum ListColor {
    static let palette: [Color] = [
        SpotrColors.trans, SpotrColors.box, SpotrColors.rail, SpotrColors.drop,
        Color(red: 0.13, green: 0.66, blue: 0.42), Color(red: 0.91, green: 0.33, blue: 0.55),
        Color(red: 0.07, green: 0.62, blue: 0.70), Color(red: 0.36, green: 0.36, blue: 0.84),
    ]

    static func index(_ id: UUID) -> Int {
        let bytes = withUnsafeBytes(of: id.uuid) { Array($0) }
        return bytes.reduce(0) { ($0 &* 31 &+ Int($1)) % 9973 } % palette.count
    }

    static func of(_ id: UUID) -> Color { palette[index(id)] }
}

/// Vsechny seznamy (z burger menu): moje soukrome a seznamy mych crew. Novy soukromy seznam.
struct ListsView: View {
    /// Ukaze seznam na mape (menu se zavre).
    var showOnMap: (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Query(sort: \SpotList.createdAt) private var lists: [SpotList]
    @Query(sort: \SpotCrew.name) private var crews: [SpotCrew]
    @Query private var spots: [Spot]
    @Query private var entries: [ListEntry]
    @State private var isCreating = false
    @State private var newName = ""

    var body: some View {
        List {
            if lists.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No lists yet")
                            .font(.headline)
                        Text("Put spots into lists like \"Prague street\" or \"Barcelona trip\". Lists in a crew are shared with everyone in it.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            }
            let mine = lists.filter { !$0.isCrew }
            if !mine.isEmpty {
                Section("My lists") {
                    ForEach(mine) { row($0) }
                }
            }
            ForEach(crews) { crew in
                let crewLists = lists.filter { $0.zone == crew.zone }
                if !crewLists.isEmpty {
                    Section {
                        ForEach(crewLists) { row($0) }
                    } header: {
                        Label(crew.name, systemImage: "person.3.fill")
                    }
                }
            }
            Section {
                Button {
                    newName = ""
                    isCreating = true
                } label: {
                    Label("New list", systemImage: "plus.circle.fill")
                        .fontWeight(.semibold)
                }
            } footer: {
                Text("A new list is private. A list for your crew: Menu > Crews.")
            }
        }
        .navigationTitle("Lists")
        .navigationBarTitleDisplayMode(.inline)
        .alert("New list", isPresented: $isCreating) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                _ = ListActions.create(name: name, in: context)
            }
        } message: {
            Text("For example Prague street, Barcelona trip.")
        }
    }

    private func row(_ list: SpotList) -> some View {
        NavigationLink(value: MenuPage.list(list.id)) {
            HStack(spacing: 14) {
                ListIcon(list: list)
                VStack(alignment: .leading, spacing: 2) {
                    Text(list.name)
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Text(CountText.spots(ListActions.spotIDs(in: list, spots: spots, entries: entries).count))
                        .font(.footnote)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                        .lineLimit(1)
                }
            }
        }
    }
}

/// Stranky v burger menu.
enum MenuPage: Hashable {
    case about
    case account
    case lists
    case list(UUID)
    case crews
    case crew(UUID)
    // Komunita (faze 3)
    case pending
    case leaderboard
    case rules
    case blocked
    case moderation
    /// Uspechy: level, body a odznaky v kategoriich.
    case badges
    /// Nastaveni upozorneni (zvonek na mape).
    case notifications
    /// Navod "Poloha u fotek" (jak ji zapnout ve Fotoaparatu).
    case photoLocation
    /// Jazyk appky (Podle telefonu / Cestina / English).
    case language
    /// Moje importy: seznam importu a jeden import podle jmena zdroje.
    case imports
    case importSource(String)
}

/// Jeden seznam: spoty, prejmenovani, presun do crew, smazani.
struct ListDetailView: View {
    let listID: UUID
    var showOnMap: (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var lists: [SpotList]
    @Query(sort: \SpotCrew.name) private var crews: [SpotCrew]
    @Query(sort: \Spot.name) private var spots: [Spot]
    @Query private var entries: [ListEntry]
    @State private var isRenaming = false
    @State private var newName = ""
    @State private var isConfirmingDelete = false
    @State private var moveTarget: SpotCrew?

    private var sync: CloudSync { .shared }

    var body: some View {
        Group {
            if let list = lists.first(where: { $0.id == listID }) {
                content(list)
            } else {
                ContentUnavailableView("The list is gone", systemImage: "bookmark.slash")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func content(_ list: SpotList) -> some View {
        let memberIDs = ListActions.spotIDs(in: list, spots: spots, entries: entries)
        let listSpots = spots.filter { memberIDs.contains($0.id) }
        List {
            Section {
                Button {
                    showOnMap(list.id)
                } label: {
                    Label("Show on the map", systemImage: "map.fill")
                        .fontWeight(.semibold)
                }
                .disabled(listSpots.isEmpty)
            } footer: {
                Text(CountText.spots(listSpots.count))
            }

            crewSection(list)

            Section {
                if listSpots.isEmpty {
                    Text("Add spots on the map: + > Add to a list, or from the spot card: tap a pin, then Lists.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ForEach(listSpots) { spot in
                    HStack(spacing: 12) {
                        Image(spot.type.iconName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 26, height: 30)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 5) {
                                Text(spot.name)
                                    .lineLimit(1)
                                if spot.isDraft {
                                    // Rozpracovany spot: tise odliseny jako na mape.
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .accessibilityLabel("Work in progress")
                                }
                            }
                            Text(addedByText(spot))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .swipeActions {
                        Button("Remove", role: .destructive) {
                            ListActions.remove(spot, from: list, myID: sync.myID, in: context)
                        }
                    }
                }
            } header: {
                Text("Spots")
            }

            Section {
                Button("Rename") {
                    newName = list.name
                    isRenaming = true
                }
                Button("Delete the list", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .navigationTitle(list.name)
        .alert("Rename the list", isPresented: $isRenaming) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let name = ListActions.cleanName(newName)
                guard !name.isEmpty else { return }
                list.name = name
                try? context.save()
            }
        }
        .confirmationDialog(String(localized: "Delete \(list.name)?"), isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                ListActions.deleteList(list, in: context)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(list.isCrew
                 ? String(localized: "The list disappears for the whole crew. Its spots stay in the crew.")
                 : String(localized: "The spots stay on your map, only the list goes away."))
        }
        .confirmationDialog(String(localized: "Move \(list.name) to \(moveTarget?.name ?? "")?"), isPresented: Binding(get: { moveTarget != nil }, set: { if !$0 { moveTarget = nil } }), titleVisibility: .visible) {
            Button("Move to the crew") {
                if let crew = moveTarget { ListActions.moveToCrew(list, crew: crew, myID: sync.myID, in: context) }
                moveTarget = nil
            }
            Button("Cancel", role: .cancel) { moveTarget = nil }
        } message: {
            Text("Everyone in the crew will see the list and its spots and can change them. Spots that are already in another crew stay out.")
        }
    }

    // MARK: Crew

    @ViewBuilder
    private func crewSection(_ list: SpotList) -> some View {
        if list.isCrew {
            Section {
                if let crew = crews.first(where: { $0.zone == list.zone }) {
                    NavigationLink(value: MenuPage.crew(crew.id)) {
                        Label(crew.name, systemImage: "person.3.fill")
                    }
                }
            } header: {
                Text("Crew")
            } footer: {
                Text("Everyone in the crew sees this list and can add and remove spots. Your crew sees your nickname next to what you add.")
            }
        } else {
            Section {
                if crews.isEmpty {
                    NavigationLink(value: MenuPage.crews) {
                        Label("Create a crew", systemImage: "person.3.fill")
                    }
                } else {
                    Menu {
                        ForEach(crews) { crew in
                            Button(crew.name) { moveTarget = crew }
                        }
                    } label: {
                        Label("Move to a crew", systemImage: "person.3.fill")
                            .fontWeight(.semibold)
                    }
                }
            } header: {
                Text("Crew")
            } footer: {
                Text("The list is private. Move it to a crew and everyone in it sees it, without sending any link.")
            }
        }
    }

    private func addedByText(_ spot: Spot) -> String {
        if spot.isAddedByOther(myID: sync.myID) {
            return spot.addedByName.isEmpty ? String(localized: "Added by someone from the crew") : String(localized: "Added by \(spot.addedByName)")
        }
        return spot.type.name
    }
}

/// Spot do seznamu (z karty spotu): zaskrtavani seznamu, novy seznam.
struct AddToListSheet: View {
    let spot: Spot

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SpotList.createdAt) private var lists: [SpotList]
    @Query private var crews: [SpotCrew]
    @Query private var entries: [ListEntry]
    @State private var isCreating = false
    @State private var newName = ""
    @State private var message: String?

    private var myID: String { CloudSync.shared.myID }

    var body: some View {
        NavigationStack {
            List {
                if lists.isEmpty {
                    Text("No lists yet. Create the first one.")
                        .foregroundStyle(.secondary)
                }
                ForEach(lists) { list in
                    let isIn = ListActions.contains(list, spot: spot, entryKeys: entryKeys)
                    Button {
                        toggle(list, isIn: isIn)
                    } label: {
                        HStack(spacing: 14) {
                            ListIcon(list: list)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(list.name)
                                    .foregroundStyle(Color.primary)
                                if list.isCrew {
                                    Text(crewText(list))
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Image(systemName: isIn ? "checkmark.circle.fill" : "circle")
                                .font(.title3)
                                .foregroundStyle(isIn ? Color.accentColor : Color(uiColor: .tertiaryLabel))
                        }
                    }
                }
                Section {
                    Button {
                        newName = ""
                        isCreating = true
                    } label: {
                        Label("New list", systemImage: "plus.circle.fill")
                    }
                } footer: {
                    Text("A spot can be in many lists, but only in the lists of one crew.")
                }
            }
            .navigationTitle("Lists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .alert("New list", isPresented: $isCreating) {
                TextField("Name", text: $newName)
                Button("Cancel", role: .cancel) {}
                Button("Create") {
                    let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    let list = ListActions.create(name: name, in: context)
                    ListActions.add(spot, to: list, myID: myID, in: context)
                }
            }
            .alert("Can't add the spot", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
        .fontDesign(.rounded)
        .sensoryFeedback(.selection, trigger: entries.count)
    }

    private var entryKeys: Set<String> { Set(entries.map(\.key)) }

    private func crewText(_ list: SpotList) -> String {
        let name = crews.first { $0.zone == list.zone }?.name ?? ""
        return String(localized: "Crew \(name), everyone in it sees the spot")
    }

    private func toggle(_ list: SpotList, isIn: Bool) {
        if isIn {
            ListActions.remove(spot, from: list, myID: myID, in: context)
            return
        }
        switch ListActions.add(spot, to: list, myID: myID, in: context) {
        case .inOtherCrew(let name):
            message = name.isEmpty
                ? String(localized: "The spot is already in another crew. A spot can be in only one crew.")
                : String(localized: "The spot is already in the crew \(name). A spot can be in only one crew.")
        case .notMine:
            message = String(localized: "This spot belongs to someone from your crew, so it can't move to another crew.")
        default:
            break
        }
    }
}
