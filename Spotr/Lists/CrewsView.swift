import SwiftUI
import SwiftData
import CloudKit

/// Ikonka crew: tri lidi na oranzove.
struct CrewIcon: View {
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: "person.3.fill")
            .font(.system(size: size * 0.36, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color.orange, in: RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Moje crews (z burger menu): prehled a nova crew. Do crew se pozve jednou, jeji seznamy pak vidi vsichni.
struct CrewsView: View {
    /// Ukaze crew na mape (menu se zavre).
    var showOnMap: (UUID) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Query(sort: \SpotCrew.name) private var crews: [SpotCrew]
    @Query private var lists: [SpotList]
    @Query private var spots: [Spot]
    @State private var isCreating = false
    @State private var newName = ""
    @State private var openCrew: UUID?

    private var sync: CloudSync { .shared }

    var body: some View {
        List {
            if crews.isEmpty {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("No crew yet")
                            .font(.headline)
                        Text("A crew is your riding group. Invite your friends once and everyone in the crew sees its lists and spots on the map and can add their own. Spots outside the crew stay private.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }
            } else {
                Section {
                    ForEach(crews) { crew in
                        NavigationLink(value: MenuPage.crew(crew.id)) {
                            HStack(spacing: 14) {
                                CrewAvatar(crew: crew)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(crew.name)
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(1)
                                    Text(subtitle(crew))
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
                    Label("New crew", systemImage: "plus.circle.fill")
                        .fontWeight(.semibold)
                }
                .disabled(!sync.isActive)
            } footer: {
                Text(sync.isActive
                     ? String(localized: "To join someone else's crew, open the invite link they send you.")
                     : String(localized: "Crews need iCloud. Sign in to iCloud in iPhone Settings."))
            }
        }
        .navigationTitle("Crews")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $openCrew) { id in
            CrewDetailView(crewID: id, showOnMap: showOnMap)
        }
        .alert("New crew", isPresented: $isCreating) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                let crew = ListActions.createCrew(name: name, nickname: sync.nickname, in: context)
                openCrew = crew.id
            }
        } message: {
            Text("For example Prague BMX, Thursday crew.")
        }
    }

    private func subtitle(_ crew: SpotCrew) -> String {
        let zone = crew.zone
        var parts = [CountText.lists(lists.filter { $0.zone == zone }.count), CountText.spots(spots.filter { $0.zone == zone }.count)]
        if crew.isJoined, !crew.ownerNickname.isEmpty {
            parts.append(String(localized: "from \(crew.ownerNickname)"))
        }
        return parts.joined(separator: ", ")
    }
}

/// Jedna crew: na mape, pozvanka, clenove, seznamy, opusteni nebo smazani.
struct CrewDetailView: View {
    let crewID: UUID
    var showOnMap: (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var crews: [SpotCrew]
    @Query(sort: \SpotList.createdAt) private var lists: [SpotList]
    @Query private var spots: [Spot]
    @Query private var entries: [ListEntry]
    @State private var members: [CKShare.Participant] = []
    @State private var isWorking = false
    @State private var errorText: String?
    @State private var isCreatingList = false
    @State private var isRenaming = false
    @State private var newName = ""
    @State private var isConfirmingDelete = false
    @State private var isConfirmingStop = false
    @State private var moveCandidate: SpotList?

    private var sync: CloudSync { .shared }

    var body: some View {
        Group {
            if let crew = crews.first(where: { $0.id == crewID }) {
                content(crew)
            } else {
                ContentUnavailableView("The crew is gone", systemImage: "person.3")
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func content(_ crew: SpotCrew) -> some View {
        let zone = crew.zone
        let crewLists = lists.filter { $0.zone == zone }
        let privateLists = lists.filter { !$0.isCrew }
        let count = ListActions.spotIDs(in: crew, spots: spots).count
        List {
            CrewImageSection(crew: crew)

            Section {
                Button {
                    showOnMap(crew.id)
                } label: {
                    Label("Show the crew on the map", systemImage: "map.fill")
                        .fontWeight(.semibold)
                }
                .disabled(count == 0)
            } footer: {
                Text(CountText.spots(count))
            }

            inviteSection(crew)

            Section {
                ForEach(crewLists) { list in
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
                            }
                        }
                    }
                }
                Button {
                    newName = ""
                    isCreatingList = true
                } label: {
                    Label("New list in the crew", systemImage: "plus.circle.fill")
                }
                if !privateLists.isEmpty {
                    Menu {
                        ForEach(privateLists) { list in
                            Button(list.name) { moveCandidate = list }
                        }
                    } label: {
                        Label("Move one of my lists here", systemImage: "arrow.right.circle.fill")
                    }
                }
            } header: {
                Text("Lists")
            } footer: {
                Text("Everyone in the crew sees these lists and can add and remove spots. New lists show up for everyone automatically.")
            }

            Section {
                if !crew.isJoined {
                    Button("Rename") {
                        newName = crew.name
                        isRenaming = true
                    }
                }
                Button(crew.isJoined ? "Leave the crew" : "Delete the crew", role: .destructive) { isConfirmingDelete = true }
            }
        }
        .navigationTitle(crew.name)
        .disabled(isWorking)
        .overlay { if isWorking { ProgressView().controlSize(.large) } }
        .task(id: crew.shareURL) {
            if crew.isShared { members = await sync.participants(of: crew) }
        }
        .alert("New list in the crew", isPresented: $isCreatingList) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Create") {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                _ = ListActions.createList(name: name, in: crew, nickname: sync.nickname, in: context)
            }
        } message: {
            Text("Everyone in the crew sees it right away.")
        }
        .alert("Rename the crew", isPresented: $isRenaming) {
            TextField("Name", text: $newName)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                let name = ListActions.cleanName(newName)
                guard !name.isEmpty else { return }
                crew.name = name
                try? context.save()
            }
        }
        .confirmationDialog(deleteTitle(crew), isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button(crew.isJoined ? "Leave" : "Delete", role: .destructive) { delete(crew) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(crew.isJoined
                 ? String(localized: "The crew's lists and spots disappear from your map. Spots you added stay with you.")
                 : String(localized: "The crew disappears for everyone in it. You keep its lists and spots as your own."))
        }
        .confirmationDialog("Stop sharing?", isPresented: $isConfirmingStop, titleVisibility: .visible) {
            Button("Stop sharing", role: .destructive) { stopSharing(crew) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Everyone loses access to the crew, its lists and spots. You keep everything.")
        }
        .confirmationDialog(String(localized: "Move \(moveCandidate?.name ?? "") to \(crew.name)?"), isPresented: Binding(get: { moveCandidate != nil }, set: { if !$0 { moveCandidate = nil } }), titleVisibility: .visible) {
            Button("Move to the crew") {
                if let list = moveCandidate { ListActions.moveToCrew(list, crew: crew, myID: sync.myID, in: context) }
                moveCandidate = nil
            }
            Button("Cancel", role: .cancel) { moveCandidate = nil }
        } message: {
            Text("Everyone in the crew will see the list and its spots and can change them. Spots that are already in another crew stay out.")
        }
        .alert("Something went wrong", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorText ?? "")
        }
    }

    // MARK: Pozvanka

    @ViewBuilder
    private func inviteSection(_ crew: SpotCrew) -> some View {
        if crew.isJoined {
            Section {
                Label {
                    Text(crew.ownerNickname.isEmpty ? String(localized: "You're a member") : String(localized: "Created by \(crew.ownerNickname)"))
                } icon: {
                    Image(systemName: "person.3.fill").foregroundStyle(.orange)
                }
                memberRow(crew)
            } header: {
                Text("Crew")
            } footer: {
                Text("You see the crew's lists and spots on your map and can add spots, photos and lists. Your crew sees your nickname next to what you add.")
            }
        } else if let url = URL(string: crew.shareURL), !crew.shareURL.isEmpty {
            Section {
                // Obycejne tlacitko misto ShareLink: ShareLink s gestem pro odznak v radku seznamu nereagoval (build 10 az 12).
                Button {
                    AchievementLog.record(.share, crew.id.uuidString)
                    // Jedina polozka: odkaz (obrazek crew jen jako nahled). Vic polozek appky jako Instagram
                    // rozdelily a poslaly jen obrazek nebo jen text bez odkazu (build 13).
                    // Odkaz na stranku Spotru s tlacitkem Otevrit ve Spotru (od 2026-12-06), iCloud odkaz
                    // se z Messengeru a Instagramu do appky neotevre. Kod za # na server nejde.
                    let link = CrewInvite.pageURL(forShareURL: url)
                    let invite = LinkShareItem(url: link, text: String(localized: "Crew invite on Spotr"),
                                               title: crew.name, image: CrewImage.image(for: crew))
                    SystemShare.present([invite], copyLink: link)
                } label: {
                    Label("Invite to the crew", systemImage: "square.and.arrow.up")
                        .fontWeight(.semibold)
                }
                memberRow(crew)
                Button("Stop sharing", role: .destructive) { isConfirmingStop = true }
            } header: {
                Text("Invite")
            } footer: {
                Text("Send the same link to everyone. Whoever opens it joins the crew and sees all its lists, now and later.")
            }
        } else {
            Section {
                Button {
                    share(crew)
                } label: {
                    Label("Create an invite link", systemImage: "person.badge.plus")
                        .fontWeight(.semibold)
                }
                .disabled(!sync.isActive)
            } header: {
                Text("Invite")
            } footer: {
                Text(sync.isActive
                     ? String(localized: "You get one link for the whole crew. Whoever opens it joins and sees all the crew's lists and spots. Your other spots and lists stay private.")
                     : String(localized: "Sharing needs iCloud. Sign in to iCloud in iPhone Settings."))
            }
        }
    }

    @ViewBuilder
    private func memberRow(_ crew: SpotCrew) -> some View {
        let count = max(crew.memberCount, members.count)
        if count > 0 {
            DisclosureGroup {
                ForEach(members, id: \.self) { member in
                    HStack {
                        Text(memberName(member))
                        Spacer()
                        if member.role == .owner {
                            Text("created the crew").font(.footnote).foregroundStyle(.secondary)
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

    private func deleteTitle(_ crew: SpotCrew) -> String {
        crew.isJoined ? String(localized: "Leave \(crew.name)?") : String(localized: "Delete \(crew.name)?")
    }

    // MARK: Akce

    private func share(_ crew: SpotCrew) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                _ = try await sync.share(crew)
                members = await sync.participants(of: crew)
            } catch {
                errorText = CloudSync.message(for: error)
            }
        }
    }

    private func stopSharing(_ crew: SpotCrew) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                try await sync.stopSharing(crew)
                members = []
            } catch {
                errorText = CloudSync.message(for: error)
            }
        }
    }

    private func delete(_ crew: SpotCrew) {
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                if crew.isJoined {
                    try await sync.leave(crew)
                } else {
                    try await sync.deleteCrew(crew)
                }
                dismiss()
            } catch {
                errorText = CloudSync.message(for: error)
            }
        }
    }
}
