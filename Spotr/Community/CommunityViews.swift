import SwiftUI
import SwiftData

// MARK: - Karta spotu: stav a komunita

/// Cast karty spotu pro fazi 3: stav spotu (stoji / zmetalovany / zbourany), zverejneni mojeho spotu,
/// autor ciziho spotu a nahlaseni (zablokovat jezdce jde jen v okne nahlaseni).
struct CommunityCardSection: View {
    let spot: Spot
    /// Fotka, na ktere karta zrovna je (kvuli nahlaseni fotky).
    var currentPhotoID: String?

    @State private var isPublishing = false
    @State private var isReporting = false
    @State private var isConfirmingUnpublish = false
    @State private var rulesThen: RulesAction?
    /// Navrh upravy mého spotu v nahledu (od verze 1.2).
    @State private var reviewingEdit: EditItem?

    private var community: Community { Community.shared }
    private var edits: EditSuggestionCenter { EditSuggestionCenter.shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            statusRow
            if spot.isCommunity {
                authorRow
            } else {
                publishRow
                // Navrhy uprav od ostatnich k mému spotu (od verze 1.2): tuk otevre nahled s Prijmout / Odmitnout.
                ForEach(edits.offered(for: spot.id)) { item in
                    EditOwnerRow(item: item) { reviewingEdit = item }
                }
            }
            let waiting = community.waitingSuggestions(for: spot)
            if !waiting.isEmpty {
                Label {
                    Text("Your photos waiting for approval: \(waiting.count)")
                } icon: {
                    Image(systemName: "hourglass")
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
            }
            if spot.isCommunity {
                // Navrhnout upravu (od verze 1.2) nad Nahlasit, jen u ciziho spotu.
                EditSuggestionRow(spot: spot)
                reportMenu
            }
        }
        .sheet(isPresented: $isPublishing) {
            PublishSheet(spot: spot)
                .presentationDetents([.large])
        }
        .sheet(item: $reviewingEdit) { item in
            EditReviewSheet(item: item)
        }
        .task(id: spot.id) {
            guard !spot.isCommunity else { return }
            openRequestedEdit()
            if spot.isPublished { await edits.refreshForMySpotsIfNeeded() }
            openRequestedEdit()
        }
        // Tuk na upozorneni "Navrh upravy": karta tohohle spotu otevre jeho nahled.
        .onChange(of: edits.reviewRequest) { openRequestedEdit() }
        #if DEBUG
        // `-openPublish`: rovnou okno Zverejnit u otevreneho mojeho spotu (zkouseni filtru fotek).
        // Tlacitko je v Upravit, okno jde v Debug otevrit i z karty.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-openPublish"), !spot.isPublic else { return }
            try? await Task.sleep(for: .seconds(1))
            isPublishing = true
        }
        // `-openReport`: rovnou okno Nahlasit u otevreneho ciziho spotu (zkouseni Zaroven zablokovat jezdce).
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-openReport"), spot.isCommunity else { return }
            try? await Task.sleep(for: .seconds(1))
            isReporting = true
        }
        #endif
        .sheet(isPresented: $isReporting) {
            ReportSheet(spot: spot, photoID: currentPhotoID)
                .presentationDetents(reportDetents)
        }
        .sheet(item: $rulesThen) { action in
            CommunityRulesSheet {
                rulesThen = nil
                run(action)
            }
        }
        .confirmationDialog("Stop sharing this spot?", isPresented: $isConfirmingUnpublish, titleVisibility: .visible) {
            Button("Stop sharing", role: .destructive) { community.unpublish(spot) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The spot stays on your map. Other riders won't see it anymore.")
        }
    }

    /// Nahled navrhu, o ktery si rekl tuk na upozorneni (jen kdyz patri k tomuhle spotu a porad ceka).
    private func openRequestedEdit() {
        guard !spot.isCommunity, let id = edits.reviewRequest,
              let item = edits.offered(for: spot.id).first(where: { $0.id == id }) else { return }
        edits.reviewRequest = nil
        reviewingEdit = item
    }

    /// V Debug s `-openReport` rovnou cele okno (at je videt i prepinac Zaroven zablokovat dole).
    private var reportDetents: Set<PresentationDetent> {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-openReport") { return [.large] }
        #endif
        return [.medium, .large]
    }

    // MARK: Stav

    private var statusRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: spot.status?.systemImage ?? "questionmark.circle.fill")
                .foregroundStyle(spot.status?.color ?? Color.secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text("Status")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                if let status = spot.status {
                    Text(status.name)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(status.color)
                    Text(statusLine)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Nobody reported yet")
                        .font(.body.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 8)
            Menu {
                ForEach(SpotStatus.allCases) { status in
                    Button {
                        guarded(.status(status))
                    } label: {
                        Label(status.name, systemImage: status.systemImage)
                    }
                }
            } label: {
                Text("Update")
                    .font(.subheadline.weight(.bold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color(uiColor: .secondarySystemFill), in: Capsule())
            }
            .accessibilityLabel("Update status")
        }
    }

    /// "1. 12. 2026, Honza"
    private var statusLine: String {
        var parts: [String] = []
        if let date = spot.statusAt { parts.append(date.formatted(date: .numeric, time: .omitted)) }
        if !spot.statusBy.isEmpty { parts.append(spot.statusBy) }
        return parts.joined(separator: ", ")
    }

    // MARK: Muj spot: zverejneni

    @ViewBuilder
    private var publishRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            let waiting = community.isWaitingForReview(spot)
            Image(systemName: waiting ? "hourglass" : spot.isPublished ? "globe.europe.africa.fill" : "lock.fill")
                .foregroundStyle(waiting ? Color.orange : spot.isPublished ? Color.green : Color.secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text("Community")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                if waiting {
                    Text("Waiting for approval")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange, in: Capsule())
                    Text("A moderator checks new spots before everyone sees them. Until then only you can see it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let date = spot.publishedAt, spot.isPublished {
                    Text(spot.publishedAnonymously ? "Shared anonymously" : "Shared with the community")
                        .font(.body.weight(.medium))
                    Text(date.formatted(date: .numeric, time: .omitted))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    // Jeste neni ve verejne databazi (spatny signal): zkusi se samo (od 1.2.1).
                    if community.isWaitingForUpload(spot) {
                        Label("Waiting to upload. Others will see it once it's uploaded.", systemImage: "icloud.and.arrow.up")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else {
                    Text("Only you can see this spot")
                        .font(.body.weight(.medium))
                    if spot.isDraft && spot.sharesWhenReady {
                        Text("Goes public once it's filled in")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else if spot.zone.isMine && !community.isRemoved(spot)
                                && PublishControl.isMine(isCommunity: false, addedByID: spot.addedByID, me: community.myID) {
                        // Tlacitko Zverejnit je od 2026-12-03 dole v Upravit (`SpotEditor`).
                        Text("Share it with the community in Edit")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if let rejected = community.rejection(of: spot) {
                    Text(rejected.reason.map { String(localized: "A moderator didn't approve this spot. Reason: \($0.name). Fix it and share it again.") }
                         ?? String(localized: "A moderator didn't approve this spot. Fix it and share it again."))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // Fotka nebo video, ze ktereho nejde vyrobit verejna kopie (od buildu 50).
                if community.failedForPhotos(spot) {
                    Text("This spot didn't go public: its photos couldn't be prepared for the community. Add another photo and share it again.")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                } else if spot.isPublished {
                    let unprepared = community.unpreparedPhotos(of: spot).count
                    if unprepared > 0 {
                        Text("Couldn't be prepared for the community: \(CountText.photos(unprepared)). Only you can see it.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                let rejectedPhotos = community.rejectedPhotos(of: spot).count
                if rejectedPhotos > 0 {
                    Text("Didn't pass moderation: \(CountText.photos(rejectedPhotos)). Only you can see it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if community.isRemoved(spot) {
                    Text("A moderator removed this spot from the community. It stays on your map.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            // Zverejneni spotu kamarada z crew rusi jen on sam (od buildu 50).
            if PublishControl.canStop(isPublished: spot.isPublished, addedByID: spot.addedByID, me: community.myID) {
                Button("Stop") { isConfirmingUnpublish = true }
                    .font(.subheadline.weight(.bold))
                    .buttonStyle(.plain)
                    .foregroundStyle(.red)
                    .accessibilityLabel("Stop sharing")
            }
        }
        // Zverejnit pro komunitu je od 2026-12-03 dole v Upravit (`SpotEditor`), tady jen stav.
    }

    // MARK: Cizi spot

    private var authorRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "person.2.fill")
                .foregroundStyle(.secondary)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text("Community spot")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(spot.addedByName.isEmpty ? String(localized: "Shared anonymously") : String(localized: "Shared by \(spot.addedByName)"))
                    .font(.body.weight(.medium))
                if let date = spot.publishedAt {
                    Text(date.formatted(date: .numeric, time: .omitted))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// Jen Nahlasit. Zablokovat jezdce jde az v okne nahlaseni, at neni na ocich (Krystof 2026-12-01).
    private var reportMenu: some View {
        Button {
            isReporting = true
        } label: {
            Label("Report", systemImage: "flag")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
    }

    // MARK: Pravidla napred

    /// Prispevek do komunity jen po odsouhlaseni pravidel (jednou).
    private func guarded(_ action: RulesAction) {
        if community.rulesAccepted { run(action) } else { rulesThen = action }
    }

    private func run(_ action: RulesAction) {
        switch action {
        case .status(let status): community.setStatus(status, for: spot)
        }
    }
}

private enum RulesAction: Identifiable {
    case status(SpotStatus)

    var id: String {
        switch self {
        case .status(let s): "status-\(s.rawValue)"
        }
    }
}

/// Stitky Novy a Top na karte spotu.
struct HighlightBadges: View {
    let isNew: Bool
    let isTop: Bool
    /// Overeno na miste: fotka s polohou primo u pinu (`OnSiteCheck`). Mala nenapadna znacka.
    var isVerified = false

    var body: some View {
        HStack(spacing: 6) {
            if isNew {
                badge("New", systemImage: "sparkles", color: .blue)
            }
            if isTop {
                badge("Top", systemImage: "star.fill", color: .orange)
            }
            if isVerified {
                Label("Verified on site", systemImage: "checkmark.seal.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(Color.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.12), in: Capsule())
                    .accessibilityHint("A photo with location was taken right at the pin.")
            }
        }
    }

    private func badge(_ title: LocalizedStringKey, systemImage: String, color: Color) -> some View {
        Label(title, systemImage: systemImage)
            .font(.caption.weight(.heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(color, in: Capsule())
    }
}

// MARK: - Zverejneni

/// Zverejneni mojeho spotu: pod prezdivkou nebo anonymne, s fotkami nebo bez.
struct PublishSheet: View {
    let spot: Spot
    @Environment(\.dismiss) private var dismiss
    @State private var anonymous = false
    @State private var includePhotos = true
    @State private var nickname = CloudSync.shared.nickname
    /// Fotky, ktere filtr do komunity nepusti (screenshot, jidlo, selfie...). Zustanou jen u me.
    @State private var blocked: [PhotoBlockReason] = []
    @State private var isChecking = false
    /// Fotky spotu, ktere jdou ven. Od 2026-12-05 i fotky z importovane mapy.
    /// Bez fotek, ktere uz neprosly moderaci.
    private var photos: [String] { RejectedPhotoRule.publishable(spot.photoIDs, rejected: community.isPhotoRejected) }

    private var community: Community { Community.shared }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(spot.name)
                            .font(.headline)
                        Text("Everyone with Spotr will see this spot on the map: name, types, description, bust, best time and photos. Your exact location is never shared, only the spot.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    Toggle("Share anonymously", isOn: $anonymous)
                    if !anonymous {
                        TextField("Nickname", text: $nickname)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .limitedText($nickname, .nickname)
                    }
                } header: {
                    Text("Who shared it")
                } footer: {
                    Text(anonymous
                         ? "No nickname on the spot. Anonymous spots don't earn points."
                         : "Your nickname is shown on the spot and in the leaderboard.")
                }

                if !photos.isEmpty {
                    Section {
                        Toggle(isOn: $includePhotos) {
                            Text("Photos (\(photos.count))")
                        }
                        if includePhotos && isChecking {
                            HStack(spacing: 8) {
                                ProgressView().controlSize(.small)
                                Text("Checking photos")
                                    .foregroundStyle(.secondary)
                            }
                        } else if includePhotos, let reason = blocked.first {
                            NotASpotRow(count: blocked.count, total: photos.count, reason: reason)
                        }
                    } footer: {
                        Text("Photos are shared smaller and without location data. Faces get blurred in the public version.")
                    }
                }

                if !community.canContribute {
                    Section {
                        Label("Sign in to iCloud in iPhone Settings to share spots.", systemImage: "icloud.slash")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .keyboardHideButton()
            .navigationTitle("Share spot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Share") {
                        if !anonymous, nickname.trimmingCharacters(in: .whitespaces) != CloudSync.shared.nickname {
                            CloudSync.shared.setNickname(nickname)
                        }
                        community.publish(spot, anonymous: anonymous || nickname.trimmingCharacters(in: .whitespaces).isEmpty, includePhotos: includePhotos)
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!community.canContribute)
                }
            }
            .onAppear {
                anonymous = community.publishAnonymouslyByDefault
            }
            .task {
                // Filtr fotek predem, at je hned videt, co do komunity nepujde (stejne se rozhodne pri nahravani).
                let ids = photos.filter { !spot.privatePhotoIDs.contains($0) && PhotoStore.exists($0) }
                guard !ids.isEmpty else { return }
                isChecking = true
                blocked = await PhotoGate.split(ids).blocked.map(\.reason)
                isChecking = false
            }
        }
        .fontDesign(.rounded)
    }
}

/// Radek "Tohle nevypada jako spot": kolik fotek do komunity nepujde a proc.
struct NotASpotRow: View {
    let count: Int
    let total: Int
    let reason: PhotoBlockReason

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "eye.slash.fill")
                .foregroundStyle(.orange)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 3) {
                Text(count == 1 && total == 1
                     ? String(localized: "This doesn't look like a spot")
                     : String(localized: "\(CountText.photos(count)) don't look like a spot"))
                    .font(.subheadline.weight(.bold))
                Text(reason.why + " " + String(localized: "Stays only with you, not in the community."))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Nahlaseni

/// Nahlaseni spotu, fotky nebo zapisu street knowledge: povinny duvod (u Jine kratky text) a odeslani.
/// U me se skryje hned, vsem po 3 nahlasenich od ruznych lidi, dokud moderator nerozhodne. Nic se nemaze.
struct ReportSheet: View {
    let spot: Spot
    /// Fotka, na ktere karta byla (jde nahlasit jen ji).
    var photoID: String?
    /// Nahlaseni jednoho zapisu street knowledge (ne spotu).
    var knowledge: SpotKnowledge?
    @Environment(\.dismiss) private var dismiss
    @State private var reason: ReportReason?
    @State private var note = ""
    @State private var onlyPhoto = false
    /// Zaroven zablokovat autora (jedine misto, kde jde zablokovat jezdce).
    @State private var alsoBlock = false
    @FocusState private var isNoteFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                if let knowledge {
                    Section {
                        Text((knowledge.kind == .abd ? "ABD: " : "") + knowledge.title)
                            .font(.body.weight(.semibold))
                    }
                } else if photoID != nil {
                    Section {
                        Picker("What", selection: $onlyPhoto) {
                            Text("The spot").tag(false)
                            Text(VideoRules.isVideo(photoID ?? "") ? "This video" : "This photo").tag(true)
                        }
                        .pickerStyle(.segmented)
                    }
                }
                Section {
                    ForEach(reasons) { item in
                        Button {
                            reason = item
                            if item.needsNote { isNoteFocused = true }
                        } label: {
                            HStack {
                                Text(item.name)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                if reason == item {
                                    Image(systemName: "checkmark")
                                        .fontWeight(.bold)
                                }
                            }
                        }
                    }
                    if reason?.needsNote == true {
                        TextField("What's wrong? A few words", text: $note, axis: .vertical)
                            .focused($isNoteFocused)
                            .lineLimit(2...4)
                            .limitedText($note, .reportNote)
                    }
                } header: {
                    Text("Why")
                } footer: {
                    Text("It's hidden for you right away. After 3 reports from different riders it's hidden for everyone and a moderator decides. Nothing is deleted on its own. Reports are checked within 24 hours.")
                }
                if canBlock {
                    Section {
                        Toggle("Also block this rider", isOn: $alsoBlock)
                    } footer: {
                        Text("You won't see their spots, photos and street knowledge. The leaderboard stays the same for everyone. Unblock anytime in the menu.")
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .keyboardHideButton()
            .navigationTitle("Report")
            .navigationBarTitleDisplayMode(.inline)
            #if DEBUG
            // `-reportPhoto` (s `-openReport`): rovnou nahlaseni fotky, `-reportBlock` zapne Zaroven zablokovat.
            .onAppear {
                let args = ProcessInfo.processInfo.arguments
                if args.contains("-reportPhoto"), photoID != nil { onlyPhoto = true }
                if args.contains("-reportBlock") { alsoBlock = true }
            }
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") { send() }
                        .fontWeight(.bold)
                        .disabled(!canSend)
                }
            }
        }
        .fontDesign(.rounded)
    }

    /// Duvody podle toho, co se nahlasuje (u fotky a zapisu nedavaji smysl Spatna poloha a Duplicita).
    private var reasons: [ReportReason] {
        let spotOnly: Set<ReportReason> = [.notASpot, .wrongLocation, .duplicate, .privateProperty]
        if knowledge != nil || onlyPhoto { return ReportReason.choices.filter { !spotOnly.contains($0) } }
        return ReportReason.choices
    }

    /// Autor toho, co se nahlasuje (u fotky ho dohleda `Community.report`). Ne ja a ne anonym.
    private var blockTarget: String {
        if let knowledge { return knowledge.authorID }
        return onlyPhoto ? "" : spot.addedByID
    }

    private var canBlock: Bool {
        if onlyPhoto && knowledge == nil { return true }
        return !blockTarget.isEmpty && blockTarget != CloudSync.shared.myID
    }

    private var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var canSend: Bool {
        guard let reason, reasons.contains(reason) else { return false }
        return !reason.needsNote || !trimmedNote.isEmpty
    }

    private func send() {
        guard let reason, canSend else { return }
        let text = reason.needsNote ? TextLimits.clean(trimmedNote, .reportNote) : ""
        let block = alsoBlock && canBlock
        if let knowledge {
            Community.shared.report(kind: "knowledge", targetID: knowledge.id.uuidString, spot: spot, targetUserID: knowledge.authorID,
                                    targetUserName: knowledge.authorName, reason: reason, note: text, alsoBlock: block)
        } else if onlyPhoto, let photoID {
            Community.shared.report(kind: "photo", targetID: photoID, spot: spot, targetUserID: "", reason: reason, note: text, alsoBlock: block)
        } else {
            Community.shared.report(kind: "spot", targetID: spot.id.uuidString, spot: spot, targetUserID: spot.addedByID,
                                    targetUserName: spot.addedByName, reason: reason, note: text, alsoBlock: block)
        }
        dismiss()
    }
}

// MARK: - Pravidla komunity

/// Pravidla komunity (podminky pouziti pro obsah od lidi). App Store je chce odsouhlasit pred prvnim prispevkem.
struct CommunityRulesSheet: View {
    /// Nil = jen ke cteni (z menu).
    var onAccept: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Spotr is a free map made by riders for riders. No ads, no paywall. Keep it good for everyone:")
                        .font(.body)
                    RulesList()
                }
                .padding(20)
            }
            .navigationTitle("Community rules")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let onAccept {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("I agree") {
                            Community.shared.rulesAccepted = true
                            onAccept()
                        }
                        .fontWeight(.bold)
                    }
                }
            }
        }
        .fontDesign(.rounded)
    }
}

/// Stranka pravidel v menu (jen ke cteni).
struct CommunityRulesPage: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Spotr is a free map made by riders for riders. No ads, no paywall. Keep it good for everyone:")
                RulesList()
            }
            .padding(20)
        }
        .navigationTitle("Community rules")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct RulesList: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("1. Share real spots: street, skateparks and pumptracks. No fake spots, no spam.")
            Text("2. Only your own photos. No faces of people who didn't agree, no license plates.")
            Text("3. No hate, harassment, violence or sexual content. Zero tolerance: content is removed and the account is blocked.")
            Text("4. Respect locals and property. Don't share spots inside private homes or places that put people in danger.")
            Text("5. Spot info belongs to the community. What you share can be shown to everyone and exported as open data.")
            Text("Anyone can report a spot, photo or street knowledge and block its author while reporting. Reported content is checked within 24 hours.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
