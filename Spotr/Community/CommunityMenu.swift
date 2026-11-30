import SwiftUI
import SwiftData

// Stranky komunity v burger menu: fotky ke schvaleni, zebricek a odznaky, zablokovani jezdci, moderace.

// MARK: - Fotky ke schvaleni

/// Fotky od ostatnich k mym verejnym spotum. Schvalena fotka se prida ke spotu, odmitnuta zmizi.
struct PendingPhotosView: View {
    @Query private var spots: [Spot]
    @State private var viewer: PendingPhoto?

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
                                community.reject(photo)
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
                .swipeActions {
                    if !photo.authorID.isEmpty {
                        Button(role: .destructive) {
                            community.block(userID: photo.authorID, name: photo.authorName)
                        } label: {
                            Label("Block", systemImage: "hand.raised.slash.fill")
                        }
                    }
                }
            }
        }
        .refreshable { await community.refreshPending() }
        .navigationTitle("Photos to approve")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(item: $viewer) { photo in
            PhotoViewer(count: 1, startIndex: 0, load: { _ in
                PhotoStore.load(photo.id, .full) ?? PhotoStore.load(photo.id, .thumb)
            }) {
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

struct LeaderboardView: View {
    @State private var entries: [LeaderEntry] = []
    @State private var isLoading = true
    @State private var failed = false

    private var community: Community { Community.shared }

    var body: some View {
        List {
            Section {
                MyPointsCard(contributions: community.contributions ?? Contributions(), canContribute: community.canContribute)
            }
            Section {
                ForEach(Badge.allCases) { badge in
                    let earned = badge.isEarned(by: community.contributions ?? Contributions())
                    HStack(spacing: 12) {
                        Image(systemName: badge.systemImage)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(earned ? badge.color : Color(uiColor: .systemGray3), in: Circle())
                        VStack(alignment: .leading, spacing: 2) {
                            Text(badge.name)
                                .font(.body.weight(.semibold))
                            Text(badge.requirement)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if earned {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(badge.color)
                        }
                    }
                    .opacity(earned ? 1 : 0.6)
                }
            } header: {
                Text("Badges")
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
                            Text(CountText.spots(entry.contributions.spots) + ", " + CountText.photos(entry.contributions.photos))
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(entry.contributions.points)")
                            .font(.body.weight(.heavy))
                            .monospacedDigit()
                        HStack(spacing: 2) {
                            ForEach(Badge.earned(by: entry.contributions).suffix(3)) { badge in
                                Image(systemName: badge.systemImage)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(badge.color)
                            }
                        }
                    }
                    .listRowBackground(entry.isMe ? Color.accentColor.opacity(0.12) : nil)
                }
            } header: {
                Text("Top riders")
            } footer: {
                Text("Points: spot \(Contributions.spotPoints), photo \(Contributions.photoPoints), description \(Contributions.notePoints), status update \(Contributions.updatePoints). Just for fun, no rewards.")
            }
        }
        .navigationTitle("Leaderboard")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
    }

    private func load() async {
        await community.refreshContributions()
        do {
            entries = try await community.leaderboard()
            failed = false
        } catch {
            failed = community.isAvailable
        }
        isLoading = false
    }
}

private struct MyPointsCard: View {
    let contributions: Contributions
    let canContribute: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(contributions.points)")
                    .font(.system(size: 40, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                Text("points")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Spacer()
            }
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
                ContentUnavailableView("Nobody blocked", systemImage: "hand.raised", description: Text("Block a rider from a community spot card. You won't see their spots, photos and ratings."))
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

/// Moderatorsky pohled (Krystof): nahlasene spoty a fotky, skryt / vratit / smazat.
/// Zapisovat jde jen s roli Moderator v CloudKit Console, appka to jen zkusi.
struct ModerationView: View {
    @State private var groups: [ReportGroup] = []
    @State private var names: [String: String] = [:]
    @State private var isLoading = true
    @State private var error: String?

    private var community: Community { Community.shared }

    var body: some View {
        List {
            Section {
                LabeledContent("Your iCloud ID") {
                    Text(CloudSync.shared.myID.isEmpty ? "-" : CloudSync.shared.myID)
                        .font(.caption.monospaced())
                        .textSelection(.enabled)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            } footer: {
                Text("Hiding and deleting needs the Moderator role for this ID in CloudKit Console (Public Database > Users). Content with 3 reports is hidden automatically until you decide.")
            }
            if isLoading {
                ProgressView().frame(maxWidth: .infinity)
            } else if let error {
                Text(error).foregroundStyle(.secondary)
            } else if groups.isEmpty {
                ContentUnavailableView("No reports", systemImage: "checkmark.shield")
            }
            ForEach(groups) { group in
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Image(systemName: group.kind == "photo" ? "photo" : "mappin")
                        Text(names[group.spotID] ?? String(localized: "Spot"))
                            .font(.headline)
                            .lineLimit(2)
                        Spacer()
                        Text(group.isHidden ? "Hidden" : "Visible")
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
                    Text(reasonsText(group))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Button(group.isHidden ? "Restore" : "Hide") {
                            Task {
                                if await community.moderate(targetID: group.targetID, kind: group.kind, action: group.isHidden ? .restore : .hide) {
                                    await load()
                                }
                            }
                        }
                        .buttonStyle(.bordered)
                        if group.kind == "spot" {
                            Button("Delete spot", role: .destructive) {
                                Task {
                                    if await community.deletePublicSpot(group.spotID) { await load() }
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .navigationTitle("Moderation")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
    }

    private func reasonsText(_ group: ReportGroup) -> String {
        let reasons = group.reasons.sorted { $0.value > $1.value }.map { "\($0.key.name) \($0.value)×" }.joined(separator: ", ")
        return CountText.reports(group.reporters.count) + (reasons.isEmpty ? "" : ": " + reasons) + ", " + group.lastDate.formatted(date: .numeric, time: .shortened)
    }

    private func load() async {
        do {
            groups = try await community.fetchReports()
            error = nil
            for group in groups where names[group.spotID] == nil {
                if let fields = await community.fetchSpotSummary(group.spotID) { names[group.spotID] = fields.name }
            }
        } catch {
            self.error = String(localized: "Can't load reports right now.")
        }
        isLoading = false
    }
}

// MARK: - Napoveda na mape

/// Mala kapsle vlevo dole: mapa je moc oddalena na komunitni spoty, nebo se zrovna stahuji.
struct CommunityHint: View {
    private var community: Community { Community.shared }

    var body: some View {
        Group {
            if community.isLoading {
                Label {
                    Text("Loading community spots")
                } icon: {
                    ProgressView().controlSize(.mini)
                }
            } else if community.isAvailable && community.isZoomedOutTooFar {
                Label("Zoom in to see community spots", systemImage: "plus.magnifyingglass")
            }
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .opacity(community.isLoading || (community.isAvailable && community.isZoomedOutTooFar) ? 1 : 0)
        .animation(.easeInOut(duration: 0.2), value: community.isLoading)
        .allowsHitTesting(false)
    }
}
