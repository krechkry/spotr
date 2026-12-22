import SwiftUI
import SwiftData

// Stranky komunity v burger menu: fotky ke schvaleni, zebricek a odznaky, zablokovani jezdci, moderace.

// MARK: - Fotky ke schvaleni

/// Fotky od ostatnich k mym verejnym spotum. Schvalena fotka se prida ke spotu, odmitnuta zmizi.
struct PendingPhotosView: View {
    @Query private var spots: [Spot]
    @State private var viewer: PendingPhoto?
    /// Zamitnuti s volbou zablokovat autora (samostatne tlacitko Zablokovat neni, Krystof 2026-12-01).
    @State private var rejecting: PendingPhoto?

    private var community: Community { Community.shared }

    var body: some View {
        List {
            if community.pending.isEmpty {
                ContentUnavailableView("Nothing to approve", systemImage: "checkmark.circle", description: Text("When a rider adds a photo to one of your shared spots, it shows up here."))
            }
            ForEach(community.pending) { photo in
                HStack(spacing: 14) {
                    StoredPhoto(id: photo.id, variant: .thumb)
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .onTapGesture { viewer = photo }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(spotName(photo.spotID))
                            .font(.headline)
                            .lineLimit(2)
                        Text(photo.authorName.isEmpty ? String(localized: "A rider") : photo.authorName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            Button {
                                Task { await community.approve(photo) }
                            } label: {
                                Label("Approve", systemImage: "checkmark")
                                    .font(.subheadline.weight(.bold))
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                            Button(role: .destructive) {
                                if photo.authorID.isEmpty { community.reject(photo) } else { rejecting = photo }
                            } label: {
                                Label("Reject", systemImage: "xmark")
                                    .font(.subheadline.weight(.bold))
                            }
                            .buttonStyle(.bordered)
                        }
                        .labelStyle(.titleAndIcon)
                        .padding(.top, 2)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .confirmationDialog("Reject this photo?", isPresented: Binding(get: { rejecting != nil }, set: { if !$0 { rejecting = nil } }), titleVisibility: .visible, presenting: rejecting) { photo in
            Button("Reject", role: .destructive) { community.reject(photo) }
            Button("Reject and block this rider", role: .destructive) {
                community.reject(photo)
                community.block(userID: photo.authorID, name: photo.authorName)
            }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Blocking hides their spots, photos and street knowledge for you. The leaderboard stays the same.")
        }
        .refreshable { await community.refreshPending() }
        .navigationTitle("Photos to approve")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $viewer) { photo in
            PhotoViewer(count: 1, startIndex: 0, load: { _ in
                PhotoStore.load(photo.id, .full) ?? PhotoStore.load(photo.id, .thumb)
            }, video: { _ in .of(photo.id, shown: .original) }) {
                viewer = nil
            }
        }
        .task { await community.refreshPending() }
    }

    private func spotName(_ id: UUID) -> String {
        spots.first { $0.id == id }?.name ?? String(localized: "Your spot")
    }
}

// MARK: - Zebricek a odznaky

/// Zebricek: kdo ma nejvic bodu za celou dobu. Od buildu 13 velky radek v menu a proklik z levelu
/// na karte profilu (Krystof 2026-12-01). Porad bez tlaku na pravidelnost: body nikdy neklesaji.
struct LeaderboardView: View {
    @State private var entries: [LeaderEntry] = []
    @State private var isLoading = true
    @State private var failed = false
    /// Verze prepoctu mych bodu, ze ktere je seznam (`Community.contributionsVersion`).
    @State private var shownVersion = 0

    private var community: Community { Community.shared }

    var body: some View {
        List {
            Section {
                MyPointsCard(points: BadgeTracker.shared.points, contributions: community.contributions ?? Contributions(), canContribute: community.canContribute)
                if LeaderboardRefresh.showsUploading(backlog: community.uploadBacklog) {
                    // Hromadne nahravani (od 2026-12-07): body pribyvaji samy, bez stazeni dolu.
                    Label(String(localized: "Uploading, \(CountText.spots(community.uploadBacklog)) left. Your points will keep coming."), systemImage: "icloud.and.arrow.up")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
            }
            Section {
                if isLoading {
                    ProgressView().frame(maxWidth: .infinity)
                } else if failed {
                    Text("Can't load the leaderboard right now.")
                        .foregroundStyle(.secondary)
                } else if entries.isEmpty {
                    Text("Nobody here yet. Share a spot and be the first.")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                    HStack(spacing: 12) {
                        Text("\(index + 1).")
                            .font(.body.weight(.heavy))
                            .monospacedDigit()
                            .frame(width: 34, alignment: .trailing)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.nickname.isEmpty ? String(localized: "A rider") : entry.nickname)
                                .font(.body.weight(entry.isMe ? .heavy : .semibold))
                            Text(verbatim: "LVL \(entry.level)")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(entry.points)")
                            .font(.body.weight(.heavy))
                            .monospacedDigit()
                    }
                    .listRowBackground(entry.isMe ? SpotrColors.box.opacity(0.12) : nil)
                }
            } header: {
                Text("Top riders")
            } footer: {
                Text("Points only for what's public in the community, how you get them is under Achievements. No rewards, from LVL 21 you can help moderate new spots.")
            }
        }
        .navigationTitle("Leaderboard")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
        .refreshable { await load() }
        .task { await load() }
        // Body se prepocitaly samy (nahravani do komunity): seznam znovu, bez nacitani a skakani.
        .onChange(of: community.contributionsVersion) { _, version in
            guard !isLoading, LeaderboardRefresh.shouldReload(shown: shownVersion, current: version) else { return }
            Task { await reloadEntries() }
        }
    }

    private func load() async {
        await community.refreshContributions()
        await reloadEntries()
        isLoading = false
    }

    /// Jen seznam (body uz jsou prepocitane). Stejne radky podle id zustanou, posune se jen poradi.
    private func reloadEntries() async {
        let version = community.contributionsVersion
        do {
            let loaded = try await community.leaderboard()
            shownVersion = max(shownVersion, version)
            if loaded != entries { withAnimation(.snappy) { entries = loaded } }
            failed = false
        } catch {
            // Pri automaticke obnove zustava posledni seznam, chyba jen kdyz neni co ukazat.
            if entries.isEmpty { failed = community.isAvailable }
        }
    }
}

private struct MyPointsCard: View {
    let points: Int
    let contributions: Contributions
    let canContribute: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            LevelProgress(points: points, compact: true, animatesGain: true)
            if let rank = Community.shared.myRank {
                Label(String(localized: "#\(rank) in the leaderboard", comment: "My place in the leaderboard, on the profile card"), systemImage: "trophy.fill")
                    .font(.subheadline.weight(.heavy))
                    .monospacedDigit()
            }
            Text("In the community")
                .font(.caption.weight(.heavy))
                .foregroundStyle(.secondary)
            HStack(spacing: 16) {
                stat(contributions.spots, "Spots")
                stat(contributions.photos, "Photos")
                stat(contributions.notes, "Descriptions")
                stat(contributions.updates, "Updates")
            }
            if !canContribute {
                Text("Sign in to iCloud to share spots and earn points.")
                    .font(.footnote)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 6)
    }

    private func stat(_ value: Int, _ title: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("\(value)")
                .font(.headline.weight(.heavy))
                .monospacedDigit()
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}

// MARK: - Zablokovani jezdci

struct BlockedUsersView: View {
    private var community: Community { Community.shared }

    var body: some View {
        List {
            if community.blockedUsers.isEmpty {
                ContentUnavailableView("Nobody blocked", systemImage: "hand.raised", description: Text("You can block a rider when you report their spot, photo or street knowledge. You won't see their content, the leaderboard stays the same."))
            }
            ForEach(community.blockedUsers.sorted { $0.value < $1.value }, id: \.key) { id, name in
                HStack {
                    Text(name.isEmpty ? String(localized: "A rider") : name)
                    Spacer()
                    Button("Unblock") { community.unblock(id) }
                        .buttonStyle(.bordered)
                }
            }
        }
        .navigationTitle("Blocked riders")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Moderace

/// Moderatorsky pohled: nahlasene spoty, fotky a zapisy street knowledge s duvody a pocty.
/// Moderator rozhodne Nechat (vrati vsem, nahlaseni se vynuluji) nebo Odstranit (skryto natrvalo pro vsechny,
/// autorovi zustane soukromy spot). Nic se nemaze. Zapisovat jde jen s roli Moderator v CloudKit Console.
struct ModerationView: View {
    @State private var groups: [ReportGroup] = []
    @State private var names: [String: String] = [:]
    @State private var isLoading = true
    @State private var error: String?
    @State private var confirmRemove: ReportGroup?
    @State private var newSpots = 0
    /// Navrhy uprav po 7 dnech bez autora (od verze 1.2).
    @State private var edits = 0
    @State private var isDeckOpen = false
    @State private var mode = Community.shared.reviewMode

    private var community: Community { Community.shared }

    var body: some View {
        List {
            Section {
                Button {
                    isDeckOpen = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "rectangle.stack.fill")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 48, height: 48)
                            .background(SpotrColors.rail.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Open the queue")
                                .font(.headline.weight(.heavy))
                            Text(isLoading ? String(localized: "Loading…")
                                 : community.isModerator ? String(localized: "New spots \(newSpots) · Reports \(waiting.count)")
                                 : String(localized: "New spots \(newSpots)", comment: "Moderation, rider with LVL 21+: spots waiting for my vote"))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if !isLoading, edits > 0 {
                                Text("Suggested edits \(edits)", comment: "Moderation: suggested edits waiting, the spot's author didn't answer in 7 days")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                if community.isModerator {
                    Text("First you decide about every photo of a new spot, then about the whole spot. A rejected photo never goes public, the spot can go without it. Swipe just flips through the photos, you decide with the buttons at the bottom.")
                } else {
                    Text("You have LVL \(ModeratorAccess.minLevel) or more, so your decision is a vote: first about every photo, then about the whole spot. Swipe just flips through the photos, you vote with the buttons at the bottom. After 48 hours: at least one yes and zero no votes make the spot public. If someone votes no, the majority decides and a tie waits for a moderator. The same goes for every photo, and a spot with no approved photo stays hidden. If nobody votes, the spot stays hidden and comes back to all moderators.")
                }
                Text("Suggested edits come here when the spot's author doesn't answer in 7 days. You decide the same way, a moderator can also write edits approved by votes to the spot.")
                }
            }
            if community.isModerator {
                moderatorSections
            }
        }
        .navigationTitle("Moderation")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
        .fullScreenCover(isPresented: $isDeckOpen, onDismiss: { Task { await load() } }) {
            ModerationDeckView()
        }
        .confirmationDialog("Take down for everyone?", isPresented: Binding(get: { confirmRemove != nil }, set: { if !$0 { confirmRemove = nil } }), titleVisibility: .visible, presenting: confirmRemove) { group in
            Button("Take down", role: .destructive) { decide(group, .remove) }
            Button("Cancel", role: .cancel) {}
        } message: { group in
            Text(group.kind == "spot"
                 ? "Nobody will see it in the community anymore. The author keeps it on their own map and gets a notification. You can bring it back later."
                 : "Nobody will see it anymore. You can bring it back later.")
        }
    }

    /// Jen role Moderator: rezim fronty, moje iCloud id a nahlaseni.
    @ViewBuilder private var moderatorSections: some View {
            Section {
                Picker("Waiting for approval", selection: $mode) {
                    ForEach(ReviewMode.allCases) { Text($0.name).tag($0) }
                }
                .onChange(of: mode) { old, new in
                    guard new != community.reviewMode else { return }
                    Task { if !(await community.setReviewMode(new)) { mode = old } }
                }
            } header: {
                Text("New public spots")
            } footer: {
                Text("Only unsure ones: a moderator checks spots whose photos the filter isn't sure about, the rest goes public right away. All new spots: every new public spot waits for a moderator. Applies to everyone, changing it needs the Moderator role.")
            }
            Section {
                MyCloudIDRow()
            } footer: {
                Text("Deciding needs the Moderator role for this ID in CloudKit Console. With 3 reports from different riders, content is hidden for everyone and moderators get a notification.")
            }
            if isLoading {
                ProgressView().frame(maxWidth: .infinity)
            } else if let error {
                Text(error).foregroundStyle(.secondary)
            } else if waiting.isEmpty && fewer.isEmpty && removed.isEmpty {
                ContentUnavailableView("No reports", systemImage: "checkmark.shield")
            }
            if !waiting.isEmpty {
                Section("Waiting for a decision") {
                    ForEach(waiting) { row($0) }
                }
            }
            if !fewer.isEmpty {
                Section {
                    ForEach(fewer) { row($0) }
                } header: {
                    Text("Fewer than 3 reports")
                } footer: {
                    Text("Still visible to everyone except the riders who reported it.")
                }
            }
            if !removed.isEmpty {
                Section("Removed") {
                    ForEach(removed) { row($0) }
                }
            }
    }

    private var waiting: [ReportGroup] { groups.filter(\.needsDecision) }
    private var fewer: [ReportGroup] { groups.filter { !$0.needsDecision && !$0.isRemoved && !$0.openReports.isEmpty } }
    private var removed: [ReportGroup] { groups.filter(\.isRemoved) }

    private func row(_ group: ReportGroup) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Image(systemName: Self.symbol(group.kind, targetID: group.targetID))
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 1) {
                    Text(names[group.targetID] ?? names[group.spotID] ?? String(localized: "Spot"))
                        .font(.headline)
                        .lineLimit(2)
                    Text(Self.kindName(group.kind, targetID: group.targetID))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(group.isRemoved ? "Removed" : group.isHidden ? "Hidden" : "Visible")
                    .font(.caption.weight(.heavy))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background((group.isHidden ? Color.red : Color.green).opacity(0.18), in: Capsule())
            }
            if group.kind == "photo" {
                StoredPhoto(id: group.targetID, variant: .thumb)
                    .frame(width: 120, height: 90)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .onAppear { community.allowPhoto(group.targetID) }
            }
            if !group.openReports.isEmpty {
                Text(CountText.reports(group.openReports.count) + ", " + group.lastDate.formatted(date: .numeric, time: .shortened))
                    .font(.footnote.weight(.semibold))
                ForEach(group.reasonCounts, id: \.0) { reason, count in
                    Text(verbatim: "\(reason.name) \(count)×")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                ForEach(Array(group.notes.enumerated()), id: \.offset) { _, note in
                    Text(verbatim: "\u{201C}\(note)\u{201D}")
                        .font(.footnote.italic())
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Button {
                    decide(group, .restore)
                } label: {
                    Label(group.isRemoved ? "Bring back" : "Keep", systemImage: "checkmark")
                }
                .buttonStyle(.bordered)
                .tint(.green)
                if !group.isRemoved {
                    Button(role: .destructive) {
                        confirmRemove = group
                    } label: {
                        Label("Take down", systemImage: "eye.slash")
                    }
                    .buttonStyle(.bordered)
                }
            }
            .font(.subheadline.weight(.bold))
            .labelStyle(.titleAndIcon)
        }
        .padding(.vertical, 4)
    }

    private func decide(_ group: ReportGroup, _ action: ModerationAction) {
        Task {
            if await community.moderate(targetID: group.targetID, kind: group.kind, spotID: group.spotID, targetUserID: group.targetUserID, action: action) {
                await load()
            }
        }
    }

    /// Nahlasene video je pro moderaci fotka (stejny zaznam), jen se jinak jmenuje (od verze 1.1).
    static func symbol(_ kind: String, targetID: String = "") -> String {
        switch kind {
        case "photo": VideoRules.isVideo(targetID) ? "video" : "photo"
        case "knowledge": "flame.fill"
        default: "mappin"
        }
    }

    static func kindName(_ kind: String, targetID: String = "") -> String {
        switch kind {
        case "photo": VideoRules.isVideo(targetID) ? String(localized: "Video") : String(localized: "Photo")
        case "knowledge": String(localized: "ABD or video part")
        default: String(localized: "Spot")
        }
    }

    private func load() async {
        newSpots = (try? await community.fetchReviewCards().count) ?? 0
        edits = await community.fetchEditCards().count
        mode = community.reviewMode
        guard community.isModerator else { isLoading = false; return }
        do {
            groups = try await community.fetchReports()
            error = nil
            for group in groups where names[group.spotID] == nil {
                if let fields = await community.fetchSpotSummary(group.spotID) {
                    names[group.spotID] = fields.name
                } else if let name = community.localName(group.spotID) {
                    names[group.spotID] = name
                }
            }
            for group in groups where group.kind == "knowledge" && names[group.targetID] == nil {
                if let title = await community.fetchKnowledgeTitle(group.targetID) ?? community.localName(group.targetID) { names[group.targetID] = title }
            }
        } catch {
            self.error = String(localized: "Can't load reports right now.")
        }
        isLoading = false
    }
}

/// Moje iCloud id v ramci appky: podle nej Krystof prida moderatorovi roli v CloudKit Console.
struct MyCloudIDRow: View {
    @State private var copied = false

    var body: some View {
        let id = CloudSync.shared.myID
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Your iCloud ID")
                Text(id.isEmpty ? String(localized: "Sign in to iCloud") : id)
                    .font(id.isEmpty ? .caption : .caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            if !id.isEmpty {
                Button {
                    UIPasteboard.general.string = id
                    copied = true
                } label: {
                    Label(copied ? "Copied" : "Copy", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.subheadline.weight(.bold))
                }
                .buttonStyle(.bordered)
            }
        }
    }
}

// MARK: - Napoveda na mape

/// Maly stitek nahore pod listou (od 1.2.1): stahuji se komunitni spoty, nebo se stazeni nepovedlo
/// (s Zkusit znovu). Drive kapsle vlevo dole a hlaska "Pribliz mapu", spoty se ale z dalky vubec nestahovaly.
struct CommunityLoadStatus: View {
    private var community: Community { Community.shared }

    private var state: CommunityLoadState {
        community.isAvailable ? CommunityLoadState.make(loading: community.isLoading, failed: community.loadFailed) : .idle
    }

    var body: some View {
        ZStack {
            if state != .idle {
                label
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.regularMaterial, in: Capsule())
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .top)))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: state)
    }

    @ViewBuilder private var label: some View {
        switch state {
        case .loading:
            Label {
                Text("Loading community spots…")
            } icon: {
                ProgressView().controlSize(.mini)
            }
            .allowsHitTesting(false)
        case .failed:
            Button {
                Task { await community.reloadVisible() }
            } label: {
                Label("Couldn't load community spots. Try again", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.plain)
        case .idle:
            EmptyView()
        }
    }
}
