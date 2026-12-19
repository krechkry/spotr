import SwiftUI
import PhotosUI

/// Ucet v burger menu: zadna registrace, ucet = iCloud v telefonu. Profilovka, prezdivka pro crew
/// a stav zalohy do iCloudu.
struct AccountView: View {
    private var sync: CloudSync { .shared }
    /// Nove spoty se zverejnuji anonymne (vychozi: pod prezdivkou).
    @State private var anonymous = Community.shared.publishAnonymouslyByDefault

    var body: some View {
        List {
            ProfilePhotoSection()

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
                Toggle("Share new spots anonymously", isOn: $anonymous)
                    .onChange(of: anonymous) { _, value in Community.shared.publishAnonymouslyByDefault = value }
                if Community.shared.uploadBacklog > 0 {
                    // Nahravani mych zverejnenych spotu (od 2026-12-06, Viden).
                    Label("Uploading to the community: \(Community.shared.uploadBacklog) spots left. Keep Spotr open.", systemImage: "icloud.and.arrow.up")
                        .font(.subheadline)
                }
                if let fetch = Community.shared.lastFetch {
                    // Diagnostika stahovani komunitnich spotu (od 2026-12-06, Viden): screenshot pomuze najit chybu.
                    CommunityFetchRow(stats: fetch)
                }
            } header: {
                Text("Community")
            } footer: {
                Text(anonymous
                     ? "New spots go public without your nickname. Anonymous spots don't earn points."
                     : "New spots go public under your nickname once they're filled in. You can switch off sharing for each spot when you add it.")
            }

            StorageSection()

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

            Section {
                MyCloudIDRow()
            } footer: {
                Text("Your anonymous ID in Spotr, no name or email. Send it to the Spotr team if you're going to be a moderator.")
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
                    .limitedText($nickname, .nickname)
                    .onSubmit { CloudSync.shared.setNickname(nickname) }
            } footer: {
                Text("Your crew sees it next to the spots, photos and ratings you add. No registration.")
            }
        }
        .keyboardHideButton()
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

/// Profilovka nahore v Uctu: postava na hlavnim sportu, nebo vlastni fotka z galerie.
private struct ProfilePhotoSection: View {
    @State private var item: PhotosPickerItem?
    @State private var picked: PickedImage?
    private var photo: ProfilePhoto { .shared }

    var body: some View {
        Section {
            HStack(spacing: 16) {
                RiderAvatar(size: 76)
                VStack(alignment: .leading, spacing: 10) {
                    PhotosPicker(selection: $item, matching: .images, photoLibrary: .shared()) {
                        Text(photo.image == nil ? "Choose a photo" : "Change photo")
                            .font(.subheadline.weight(.semibold))
                    }
                    if photo.image != nil {
                        Button("Use rider icon", role: .destructive) { photo.remove() }
                            .font(.subheadline)
                    }
                }
                .buttonStyle(.borderless)
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
        } footer: {
            Text("Without a photo you get a rider on your main sport. Your photo stays on your devices (your iCloud). Other riders see the rider icon.")
        }
        .onChange(of: item) { _, new in
            guard let new else { return }
            Task {
                if let data = try? await new.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    picked = PickedImage(image: AvatarCropper.standard(image))
                }
                item = nil
            }
        }
        .fullScreenCover(item: $picked) { picked in
            AvatarCropper(image: picked.image) { cropped in
                if let cropped { ProfilePhoto.shared.set(cropped) }
                self.picked = nil
            }
        }
    }
}

struct PickedImage: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Oriznuti fotky do kruhu: posunout prstem, priblizit dvema prsty.
struct AvatarCropper: View {
    let image: UIImage
    /// Hotovo (oriznuta ctvercova fotka) nebo zruseno (nil).
    var finish: (UIImage?) -> Void

    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    private let side: CGFloat = 300

    /// Meritko, pri kterem fotka prave vyplni ctverec.
    private var fill: CGFloat { max(side / max(1, image.size.width), side / max(1, image.size.height)) }

    /// Zmensena kopie v beznem rozsahu barev (HDR fotka z iPhonu by jinak svitila i pres ztmaveni
    /// pri orezu) a se spravnym natocenim.
    static func standard(_ image: UIImage, max side: CGFloat = 2000) -> UIImage {
        let k = min(1, side / max(image.size.width, image.size.height))
        let size = CGSize(width: (image.size.width * k).rounded(), height: (image.size.height * k).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()
                // Cela fotka ztlumena, v kruhu ostra (to je vysledna profilovka).
                ZStack {
                    photo.opacity(0.4)
                    photo.mask(Circle().frame(width: side, height: side))
                }
                .frame(width: side, height: side)
                .clipped()
                .overlay(Circle().strokeBorder(.white.opacity(0.8), lineWidth: 1.5).allowsHitTesting(false))
                .contentShape(Rectangle())
                .gesture(drag.simultaneously(with: magnify))
                Text("Move and zoom with your fingers.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
            }
            .frame(maxWidth: .infinity)
            .background(Color.black.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { finish(nil) }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use") { finish(render()) }
                        .fontWeight(.semibold)
                }
            }
            .toolbarBackground(.black, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
        }
        .fontDesign(.rounded)
    }

    private var photo: some View {
        Image(uiImage: image)
            .resizable()
            .allowedDynamicRange(.standard)
            .frame(width: image.size.width * fill * scale, height: image.size.height * fill * scale)
            .offset(offset)
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { value in
                offset = clamped(CGSize(width: lastOffset.width + value.translation.width, height: lastOffset.height + value.translation.height), scale: scale)
            }
            .onEnded { _ in lastOffset = offset }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                scale = min(6, max(1, lastScale * value.magnification))
                offset = clamped(offset, scale: scale)
            }
            .onEnded { _ in
                lastScale = scale
                lastOffset = offset
            }
    }

    /// Fotka musi porad zakryvat cely ctverec.
    private func clamped(_ o: CGSize, scale: CGFloat) -> CGSize {
        let maxX = max(0, (image.size.width * fill * scale - side) / 2)
        let maxY = max(0, (image.size.height * fill * scale - side) / 2)
        return CGSize(width: min(maxX, max(-maxX, o.width)), height: min(maxY, max(-maxY, o.height)))
    }

    /// Vyrez ve ctverci jako nova fotka (ctverec, kruh dela az zobrazeni).
    private func render() -> UIImage {
        let out = ProfilePhoto.side
        let k = out / side
        let w = image.size.width * fill * scale * k
        let h = image.size.height * fill * scale * k
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: CGSize(width: out, height: out), format: format).image { _ in
            image.draw(in: CGRect(x: (out - w) / 2 + offset.width * k, y: (out - h) / 2 + offset.height * k, width: w, height: h))
        }
    }
}

/// Posledni stazeni komunitnich spotu na mape (menu > Ucet): kolik prislo a proc se nektere neukazaly.
/// Kolik mista Spotr v telefonu zabira a vycisteni mezipameti komunity (od 2026-12-19, tester s 1 GB dat).
private struct StorageSection: View {
    @State private var usage: StorageUsage?
    @State private var cleaned: Int?

    var body: some View {
        Section {
            if let usage {
                row("Your photos and videos", usage.myPhotos)
                LabeledContent("Community cache") {
                    Text("\(size(usage.communityPhotos)), \(CountText.spots(usage.communitySpots))")
                }
                row("Spot database", usage.database)
                row("System cache", usage.caches)
                row("Other", usage.other)
                row("Total", usage.total)
                    .bold()
            } else {
                HStack {
                    Text("Measuring…")
                    Spacer()
                    ProgressView()
                }
            }
            Button("Clear community cache") {
                cleaned = Community.shared.cleanCache(all: true)
                Task { await measure() }
            }
            if let cleaned {
                Text(cleaned == 0 ? String(localized: "Nothing to clear.") : String(localized: "Cleared \(CountText.spots(cleaned)). They download again when you look at them on the map."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        } header: {
            Text("Storage on this iPhone")
        } footer: {
            Text("The community cache holds other riders' spots and photos you've looked at. Spotr clears areas you haven't seen for 30 days by itself and downloads them again when you need them. Your own spots and photos, lists, crews and ratings stay.")
        }
        .task { await measure() }
    }

    private func measure() async {
        usage = await Community.shared.measureStorage()
    }

    private func row(_ title: LocalizedStringKey, _ bytes: Int64) -> some View {
        LabeledContent(title) { Text(size(bytes)) }
    }

    private func size(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

private struct CommunityFetchRow: View {
    let stats: FetchStats

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Last map download \(stats.date.formatted(date: .omitted, time: .shortened))")
                .font(.subheadline)
            if stats.error.isEmpty {
                Text("Areas \(stats.tiles), spots \(stats.received), shown \(stats.shown), waiting for approval \(stats.waiting), blocked \(stats.blocked), already yours \(stats.mine). Community spots on this iPhone: \(stats.cached).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else {
                Text("Download failed: \(stats.error)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .textSelection(.enabled)
    }
}
