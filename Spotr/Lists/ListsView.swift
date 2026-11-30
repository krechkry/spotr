import SwiftUI
import SwiftData
import CloudKit

/// Ikonka seznamu: soukromy seznam = zalozka, crew seznam = lidi.
struct ListIcon: View {
    let list: SpotList
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: list.isCrew ? "person.2.fill" : "bookmark.fill")
            .font(.system(size: size * 0.45, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(list.isCrew ? Color.orange : Color.accentColor, in: RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Vsechny seznamy (z burger menu). Novy seznam, prejmenovani, crew.
struct ListsView: View {
    /// Ukaze seznam na mape (menu se zavre).
    var showOnMap: (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Query(sort: \SpotList.createdAt) private var lists: [SpotList]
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
                        Text("Put spots into lists like \"Prague street\" or \"Barcelona trip\". Share a list with a link and your crew can see its spots and add their own.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            }
            ForEach(sections, id: \.isCrew) { section in
                Section(section.title) {
                    ForEach(section.lists) { list in
                        NavigationLink(value: MenuPage.list(list.id)) {
                            HStack(spacing: 14) {
                                ListIcon(list: list)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(list.name)
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(1)
                                    Text(subtitle(list))
                                        .font(.footnote)
                                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                                        .lineLimit(1)
                                }
                            }
                        }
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
            Text("For example Prague street, Barcelona trip, Crew.")
        }
    }

    private struct ListSection {
        let isCrew: Bool
        let lists: [SpotList]
        var title: LocalizedStringKey { isCrew ? "Crew lists" : "My lists" }
    }

    private var sections: [ListSection] {
        let crew = lists.filter(\.isCrew)
        let mine = lists.filter { !$0.isCrew }
        var result: [ListSection] = []
        if !crew.isEmpty { result.append(ListSection(isCrew: true, lists: crew)) }
        if !mine.isEmpty { result.append(ListSection(isCrew: false, lists: mine)) }
        return result
    }

    private func subtitle(_ list: SpotList) -> String {
        let count = ListActions.spotIDs(in: list, spots: spots, entries: entries).count
        var parts = [CountText.spots(count)]
        if list.isJoined {
            parts.append(list.ownerNickname.isEmpty ? String(localized: "shared with you") : String(localized: "from \(list.ownerNickname)"))
        } else if list.isShared {
            parts.append(String(localized: "shared"))
        }
        return parts.joined(separator: ", ")
    }
}

/// Stranky v burger menu.
enum MenuPage: Hashable {
    case about
    case account
    case lists
    case list(UUID)
    // Komunita (faze 3)
    case pending
    case leaderboard
    case rules
    case blocked
    case moderation
}

/// Jeden seznam: spoty, prejmenovani, sdileni s crew, smazani.
struct ListDetailView: View {
    let listID: UUID
    var showOnMap: (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var lists: [SpotList]
    @Query(sort: \Spot.name) private var spots: [Spot]
    @Query private var entries: [ListEntry]
    @State private var isRenaming = false
    @State private var newName = ""
    @State private var isConfirmingDelete = false
    @State private var isConfirmingStop = false
    @State private var isWorking = false
    @State private var errorText: String?
    @State private var members: [CKShare.Participant] = []
    @State private var bulkRequest: BulkSelectRequest?
    @State private var bulkMessage: String?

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
        let listSpots = spots.filter { ListActions.spotIDs(in: list, spots: [$0], entries: entries).contains($0.id) }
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
                Text(listFooter(list, count: listSpots.count))
            }

            crewSection(list)

            Section {
                Button {
                    let inList = Set(listSpots.map(\.id))
                    bulkRequest = BulkSelectRequest(candidates: spots.filter { !inList.contains($0.id) }.map(\.id), targetListID: list.id)
                } label: {
                    Label("Add spots", systemImage: "plus.circle.fill")
                        .fontWeight(.semibold)
                }
                if let bulkMessage {
                    Text(bulkMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if listSpots.isEmpty {
                    Text("Pick spots here, or add them from the spot card: tap a pin on the map, then Lists.")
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
                            Text(spot.name)
                                .lineLimit(1)
                            Text(addedByText(spot))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .swipeActions {
                        if ListActions.canRemove(spot, from: list, myID: sync.myID) {
                            Button("Remove", role: .destructive) {
                                ListActions.remove(spot, from: list, myID: sync.myID, in: context)
                            }
                        }
                    }
                }
            } header: {
                Text("Spots")
            }

            Section {
                if !list.isJoined {
                    Button("Rename") {
                        newName = list.name
                        isRenaming = true
                    }
                }
                if list.isJoined {
                    Button("Leave the crew list", role: .destructive) { isConfirmingDelete = true }
                } else {
                    Button("Delete the list", role: .destructive) { isConfirmingDelete = true }
                }
            }
        }
        .navigationTitle(list.name)
        .disabled(isWorking)
        .overlay { if isWorking { ProgressView().controlSize(.large) } }
        .task(id: list.shareURL) {
            if list.isShared { members = await sync.participants(of: list) }
        }
        .sheet(item: $bulkRequest) { request in
            BulkSelectSheet(request: request) { bulkMessage = $0 }
        }
        .alert("Rename the list", isPresented: $isRenaming) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                list.name = name
                try? context.save()
            }
        }
        .confirmationDialog(deleteTitle(list), isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button(list.isJoined ? "Leave" : "Delete", role: .destructive) { delete(list) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(deleteMessage(list))
        }
        .confirmationDialog("Stop sharing?", isPresented: $isConfirmingStop, titleVisibility: .visible) {
            Button("Stop sharing", role: .destructive) { stopSharing(list) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your crew loses access to the list and its spots. You keep everything.")
        }
        .alert("Something went wrong", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
    }

    // MARK: Crew

    @ViewBuilder
    private func crewSection(_ list: SpotList) -> some View {
        if list.isJoined {
            Section {
                Label {
                    Text(list.ownerNickname.isEmpty ? String(localized: "Shared with you") : String(localized: "Shared with you by \(list.ownerNickname)"))
                } icon: {
                    Image(systemName: "person.2.fill").foregroundStyle(.orange)
                }
                memberRow(list)
            } header: {
                Text("Crew")
            } footer: {
                Text("You see the spots of this list on your map and can add spots and photos. Your crew sees your nickname next to what you add.")
            }
        } else if let url = URL(string: list.shareURL), !list.shareURL.isEmpty {
            Section {
                ShareLink(item: url, subject: Text(list.name), message: Text("Join my Spotr crew list \(list.name)")) {
                    Label("Send the link to your crew", systemImage: "square.and.arrow.up")
                        .fontWeight(.semibold)
                }
                memberRow(list)
                Button("Stop sharing", role: .destructive) { isConfirmingStop = true }
            } header: {
                Text("Crew")
            } footer: {
                Text("Anyone with the link can see the spots of this list and add spots and photos. Spots you put in this list move to the crew list in iCloud.")
            }
        } else {
            Section {
                Button {
                    share(list)
                } label: {
                    Label("Share with your crew", systemImage: "person.2.badge.plus")
                        .fontWeight(.semibold)
                }
                .disabled(!sync.isActive)
            } header: {
                Text("Crew")
            } footer: {
                Text(sync.isActive
                     ? String(localized: "You get a link to send to your friends. Whoever opens it sees the spots of this list on their map and can add spots and photos. Other spots and lists stay private.")
                     : String(localized: "Sharing needs iCloud. Sign in to iCloud in iPhone Settings."))
            }
        }
    }

    @ViewBuilder
    private func memberRow(_ list: SpotList) -> some View {
        let count = max(list.memberCount, members.count)
        if count > 0 {
            DisclosureGroup {
                ForEach(members, id: \.self) { member in
                    HStack {
                        Text(memberName(member))
                        Spacer()
                        if member.role == .owner {
                            Text("created the list").font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            } label: {
                Text(CountText.people(count))
            }
        }
    }

    private func memberName(_ member: CKShare.Participant) -> String {
        if let components = member.userIdentity.nameComponents {
            let name = PersonNameComponentsFormatter.localizedString(from: components, style: .default)
            if !name.isEmpty { return name }
        }
        return member.role == .owner ? String(localized: "Creator") : String(localized: "Crew member")
    }

    // MARK: Texty

    private func listFooter(_ list: SpotList, count: Int) -> String {
        CountText.spots(count)
    }

    private func addedByText(_ spot: Spot) -> String {
        if spot.isAddedByOther(myID: sync.myID) {
            return spot.addedByName.isEmpty ? String(localized: "Added by someone from the crew") : String(localized: "Added by \(spot.addedByName)")
        }
        return spot.type.name
    }

    private func deleteTitle(_ list: SpotList) -> String {
        list.isJoined ? String(localized: "Leave \(list.name)?") : String(localized: "Delete \(list.name)?")
    }

    private func deleteMessage(_ list: SpotList) -> String {
        if list.isJoined {
            return String(localized: "Spots from the crew disappear from your map. Spots you added stay with you.")
        }
        if list.isShared {
            return String(localized: "The list disappears for the whole crew. You keep all its spots on your map.")
        }
        return String(localized: "The spots stay on your map, only the list goes away.")
    }

    // MARK: Akce

    private func share(_ list: SpotList) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                _ = try await sync.share(list)
                members = await sync.participants(of: list)
            } catch {
                errorText = CloudSync.message(for: error)
            }
        }
    }

    private func stopSharing(_ list: SpotList) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await sync.stopSharing(list)
                members = []
            } catch {
                errorText = CloudSync.message(for: error)
            }
        }
    }

    private func delete(_ list: SpotList) {
        if !list.isCrew {
            ListActions.deletePrivate(list, in: context)
            dismiss()
            return
        }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                if list.isJoined {
                    try await sync.leave(list)
                } else {
                    try await sync.deleteCrew(list)
                }
                dismiss()
            } catch {
                errorText = CloudSync.message(for: error)
            }
        }
    }
}

/// Spot do seznamu (z karty spotu): zaskrtavani seznamu, novy seznam.
struct AddToListSheet: View {
    let spot: Spot

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SpotList.createdAt) private var lists: [SpotList]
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
                                    Text(list.isShared ? "Crew, everyone in it sees the spot" : "Crew list, not shared yet")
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
                    .disabled(isIn && !ListActions.canRemove(spot, from: list, myID: myID))
                }
                Section {
                    Button {
                        newName = ""
                        isCreating = true
                    } label: {
                        Label("New list", systemImage: "plus.circle.fill")
                    }
                } footer: {
                    Text("A spot can be in many lists, but only in one crew list.")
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

    private func toggle(_ list: SpotList, isIn: Bool) {
        if isIn {
            ListActions.remove(spot, from: list, myID: myID, in: context)
            return
        }
        switch ListActions.add(spot, to: list, myID: myID, in: context) {
        case .inOtherCrew(let name):
            message = name.isEmpty
                ? String(localized: "The spot is already in another crew list. A spot can be in only one crew list.")
                : String(localized: "The spot is already in the crew list \(name). A spot can be in only one crew list.")
        case .notMine:
            message = String(localized: "This spot belongs to someone from your crew, so it can't move to another crew list.")
        default:
            break
        }
    }
}
