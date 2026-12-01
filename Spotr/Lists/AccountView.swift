import SwiftUI

/// Ucet v burger menu: zadna registrace, ucet = iCloud v telefonu. Jen prezdivka pro crew
/// a stav zalohy do iCloudu.
struct AccountView: View {
    private var sync: CloudSync { .shared }

    var body: some View {
        List {
            // Prezdivka a sporty se nastavi pri prvnim spusteni, tady jen radek, ktery se otevre k uprave.
            Section {
                NavigationLink {
                    NicknameEditor()
                } label: {
                    LabeledContent("Nickname", value: sync.nickname.isEmpty ? String(localized: "Not set") : sync.nickname)
                }
                NavigationLink {
                    SportsEditor()
                } label: {
                    LabeledContent("I ride") {
                        if sync.sports.isEmpty {
                            Text("Not set")
                        } else {
                            HStack(spacing: 6) {
                                ForEach(sync.sports) { SportIcon(sport: $0, size: 22) }
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(sync.sports.map(\.name).joined(separator: ", "))
                        }
                    }
                }
            } footer: {
                Text("Your crew sees your nickname next to the spots, photos and ratings you add. No registration: your account is the iCloud on this iPhone.")
            }

            Section {
                SyncStatusRow()
                if sync.isActive {
                    Button("Sync now") {
                        Task { await sync.syncNow() }
                    }
                }
            } header: {
                Text("iCloud backup")
            } footer: {
                Text(footer)
            }
        }
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await sync.syncNow() }
    }

    private var footer: String {
        switch sync.status {
        case .noAccount:
            String(localized: "Sign in to iCloud in iPhone Settings and your spots and photos get backed up and appear on your other devices. Until then they stay only on this iPhone.")
        case .disabled:
            String(localized: "iCloud isn't available in this version of the app.")
        default:
            String(localized: "Spots, photos, lists and ratings are saved in your private iCloud and appear on your other devices. Deleting the app doesn't delete them. Only the crew lists you share are visible to others.")
        }
    }
}

/// Uprava prezdivky (z menu > Ucet).
private struct NicknameEditor: View {
    @State private var nickname = CloudSync.shared.nickname
    @FocusState private var isFocused: Bool

    var body: some View {
        Form {
            Section {
                TextField("Nickname", text: $nickname)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .focused($isFocused)
                    .onSubmit { CloudSync.shared.setNickname(nickname) }
            } footer: {
                Text("Your crew sees it next to the spots, photos and ratings you add. No registration.")
            }
        }
        .navigationTitle("Nickname")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { isFocused = true }
        .onDisappear { CloudSync.shared.setNickname(nickname) }
    }
}

/// Na cem jezdim (z menu > Ucet).
private struct SportsEditor: View {
    @State private var sports = CloudSync.shared.sports

    var body: some View {
        Form {
            Section {
                SportPicker(selection: $sports)
                    .padding(.vertical, 6)
            } footer: {
                Text("Spotr shows things for your sport first, like tricks already done on a spot and video parts.")
            }
        }
        .navigationTitle("What do you ride?")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: sports) { _, value in CloudSync.shared.setSports(value) }
    }
}

/// Stav synchronizace jednim radkem (v menu i v uctu).
struct SyncStatusRow: View {
    var compact = false
    private var sync: CloudSync { .shared }

    var body: some View {
        HStack(spacing: 12) {
            icon
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(compact ? 1 : 3)
                }
            }
        }
    }

    @ViewBuilder
    private var icon: some View {
        switch sync.status {
        case .syncing:
            ProgressView()
        case .upToDate:
            Image(systemName: "checkmark.icloud.fill").foregroundStyle(.green)
        case .failed:
            Image(systemName: "exclamationmark.icloud.fill").foregroundStyle(.orange)
        case .noAccount, .disabled:
            Image(systemName: "icloud.slash").foregroundStyle(.secondary)
        case .checking:
            Image(systemName: "icloud").foregroundStyle(.secondary)
        }
    }

    private var title: String {
        switch sync.status {
        case .syncing: String(localized: "Syncing with iCloud")
        case .upToDate: String(localized: "Backed up in iCloud")
        case .failed: String(localized: "iCloud sync paused")
        case .noAccount: String(localized: "Not signed in to iCloud")
        case .disabled: String(localized: "iCloud is off")
        case .checking: String(localized: "Checking iCloud")
        }
    }

    private var detail: String? {
        switch sync.status {
        case .syncing:
            sync.pendingCount > 0 ? String(localized: "\(CountText.changes(sync.pendingCount)) left to upload") : nil
        case .upToDate(let date):
            String(localized: "Last sync \(date.formatted(date: .omitted, time: .shortened))")
        case .failed(let message):
            message
        case .noAccount:
            String(localized: "Spots are only on this iPhone")
        default:
            nil
        }
    }
}
