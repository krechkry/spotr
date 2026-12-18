import SwiftUI
import CoreLocation

// Navrhnout upravu ciziho spotu: radek na karte a formular (krok 2 ze 4, od 2026-12-18).
// Zapis do verejne databaze je `EditSuggestionCenter` v `EditSuggestionSync.swift`, cista logika navrhu
// v `EditSuggestion.swift`.

// MARK: - Formular: cista logika

/// Hodnoty ve formulari navrhu. Predvyplnene dnesnimi hodnotami spotu (nejlepsi doba jako bublinky, jako v Upravit).
/// Do navrhu (`snapshot`) se propise jen pole, ktere jezdec opravdu zmenil: neznamy typ z novejsi verze
/// nebo stary text tak nikdy nevyrobi zmenu sam od sebe.
struct SuggestDraft: Equatable {
    var name: String
    var type: SpotType
    var extraTypes: [SpotType]
    var note: String
    var bust: BustLevel
    var bestTimeTags: [BestTimeTag]
    var park: ParkInfo

    init(_ s: EditSnapshot) {
        name = s.name
        let main = SpotType(rawValue: s.typeRaw) ?? .other
        type = main
        extraTypes = s.extraTypesRaw.compactMap(SpotType.init(rawValue:)).filter { $0 != main }
        note = s.note
        bust = BustLevel(rawValue: s.bustRaw) ?? .unknown
        bestTimeTags = EditApplyRule.shownTags(s).compactMap(BestTimeTag.init(rawValue:))
        park = ParkInfo(raw: s.parkInfoRaw)
    }

    /// Vybere hlavni typ. Dalsi typy zustanou jen ze stejne hlavni kategorie (jako `SpotDetails.setType`).
    mutating func setType(_ newType: SpotType) {
        type = newType
        let allowed = SpotGroup.extraChoices(for: newType)
        extraTypes.removeAll { !allowed.contains($0) }
    }

    /// Spot, jak ho jezdec navrhuje: `base` (dnesni hodnoty) se zmenenymi poli z formulare.
    /// - Parameters:
    ///   - initial: formular, jak se otevrel (porovnava se s nim, ne s ulozenymi texty).
    ///   - movedTo: posunuty pin, nil = beze zmeny.
    func snapshot(base: EditSnapshot, initial: SuggestDraft, movedTo: CLLocationCoordinate2D?) -> EditSnapshot {
        var out = base
        if name != initial.name { out.name = name }
        if type != initial.type { out.typeRaw = type.rawValue }
        if extraTypes != initial.extraTypes || type != initial.type { out.extraTypesRaw = extraTypes.map(\.rawValue) }
        if note != initial.note { out.note = note }
        if bust != initial.bust { out.bustRaw = bust.rawValue }
        // Nejlepsi doba vzdy, jak ji ukazuje formular: `EditDiff` porovnava s bublinkami prevedenymi ze stareho textu.
        out.bestTimeTags = bestTimeTags.map(\.rawValue)
        if park != initial.park { out.parkInfoRaw = park.raw }
        if let movedTo {
            out.latitude = movedTo.latitude
            out.longitude = movedTo.longitude
        }
        return out
    }

    /// Co se odesle: jen zmenena pole (`EditDiff`). Prazdne = Poslat sede.
    func changes(base: EditSnapshot, initial: SuggestDraft, movedTo: CLLocationCoordinate2D?) -> EditChanges {
        EditDiff.changes(from: base, to: snapshot(base: base, initial: initial, movedTo: movedTo))
    }
}

extension EditField {
    /// Nazev pole pro jezdce ("Menis: Nazev, Poloha").
    var title: String {
        switch self {
        case .name: String(localized: "Name")
        case .type: String(localized: "Type")
        case .extraTypes: String(localized: "More types")
        case .note: String(localized: "Description")
        case .bestTimeTags: String(localized: "Best time")
        case .bust: String(localized: "Bust")
        case .parkInfo: String(localized: "Park")
        case .location: String(localized: "Location")
        }
    }
}

// MARK: - Radek na karte ciziho spotu

/// "Navrhnout upravu" na karte ciziho spotu (nad Nahlasit). Kdyz muj navrh ceka: "Tvuj navrh ceka na autora"
/// a Stahnout. Jen s odsouhlasenymi pravidly komunity.
struct EditSuggestionRow: View {
    let spot: Spot

    @State private var isSuggesting = false
    @State private var isAskingRules = false
    @State private var isConfirmingWithdraw = false
    @State private var isWithdrawing = false

    private var center: EditSuggestionCenter { EditSuggestionCenter.shared }
    private var community: Community { Community.shared }

    var body: some View {
        Group {
            if let waiting = center.waiting(for: spot) {
                waitingRow(waiting)
            } else if center.canSuggest(spot) {
                Button {
                    if community.rulesAccepted { isSuggesting = true } else { isAskingRules = true }
                } label: {
                    Label("Suggest an edit", systemImage: "pencil.line")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .sheet(isPresented: $isSuggesting) {
            SuggestEditSheet(spot: spot)
        }
        .sheet(isPresented: $isAskingRules) {
            CommunityRulesSheet {
                isAskingRules = false
                isSuggesting = true
            }
        }
        .confirmationDialog("Withdraw your suggestion?", isPresented: $isConfirmingWithdraw, titleVisibility: .visible) {
            Button("Withdraw", role: .destructive) { withdraw() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The author won't see it anymore. You can suggest a new edit afterwards.")
        }
        .task(id: spot.id) {
            // Jak muj navrh dopadl (rozhodnuty zmizi, upozorneni dopise krok 3).
            if center.waiting(for: spot) != nil { await center.refreshMine(spotID: spot.id) }
        }
        #if DEBUG
        // `-openSuggestEdit` (s `-openSpotNamed`): rovnou formular navrhu u otevreneho ciziho spotu.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-openSuggestEdit"), center.canSuggest(spot),
                  center.waiting(for: spot) == nil else { return }
            try? await Task.sleep(for: .seconds(1))
            isSuggesting = true
        }
        #endif
    }

    private func waitingRow(_ waiting: MyEditSuggestion) -> some View {
        let stale = EditSuggestRule.isStale(waiting, current: EditSnapshot(spot: spot))
        let withModerators = EditSuggestRule.isWithModerators(waiting)
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "hourglass")
                .foregroundStyle(.orange)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(withModerators ? "Your suggestion is waiting for moderators" : "Your suggestion is waiting for the author")
                    .font(.footnote.weight(.semibold))
                Text(stale
                     ? String(localized: "The spot changed in the meantime.")
                     : waiting.createdAt.formatted(date: .numeric, time: .omitted))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            if isWithdrawing {
                ProgressView().controlSize(.small)
            } else {
                Button("Withdraw") { isConfirmingWithdraw = true }
                    .font(.footnote.weight(.bold))
                    .buttonStyle(.plain)
                    .foregroundStyle(.red)
                    .accessibilityLabel("Withdraw suggestion")
            }
        }
    }

    private func withdraw() {
        guard let waiting = center.waiting(for: spot) else { return }
        isWithdrawing = true
        Task {
            let result = await center.withdraw(waiting)
            isWithdrawing = false
            switch result {
            case .withdrawn: community.notice = String(localized: "Suggestion withdrawn.")
            case .alreadyDecided: community.notice = String(localized: "The author already decided about your suggestion.")
            case .failed: community.notice = String(localized: "Couldn't withdraw the suggestion. Check your connection and try again.")
            }
        }
    }
}

// MARK: - Formular navrhu

/// Navrh upravy ciziho spotu: dnesni hodnoty, jezdec opravi, co nesedi, a posle. Odesle se jen to, co zmenil.
/// Posun pinu jen do 150 m (okno `pinMover` je na celem formulari, ne na sekci Formu, viz `SpotLocationSection`).
struct SuggestEditSheet: View {
    let spot: Spot

    @Environment(\.dismiss) private var dismiss
    private let base: EditSnapshot
    private let initial: SuggestDraft
    @State private var draft: SuggestDraft
    @State private var movedTo: CLLocationCoordinate2D?
    @State private var isMovingPin = false
    @State private var comment = ""
    @State private var nickname = CloudSync.shared.nickname
    @State private var isSending = false
    @State private var failure: EditSendFailure?

    private var center: EditSuggestionCenter { EditSuggestionCenter.shared }

    init(spot: Spot) {
        self.spot = spot
        let base = EditSnapshot(spot: spot)
        let draft = SuggestDraft(base)
        self.base = base
        self.initial = draft
        _draft = State(initialValue: draft)
    }

    private var changes: EditChanges { draft.changes(base: base, initial: initial, movedTo: movedTo) }
    private var trimmedNickname: String { nickname.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Bez iCloudu poslat nejde (v Debug bez iCloudu s ukazkovou komunitou ano, jen naoko).
    private var canSend: Bool {
        guard !changes.isEmpty, !isSending, !trimmedNickname.isEmpty else { return false }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demoCommunity") || args.contains("-demoEditSuggestions") { return true }
        #endif
        return Community.shared.canContribute
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(spot.name)
                            .font(.headline)
                        Text("Something's off? Fix it here. The author of the spot decides, after 7 days the moderators.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.vertical, 4)
                }
                Section("Name") {
                    TextField("Spot name", text: $draft.name)
                        .font(.headline)
                        .submitLabel(.done)
                        .limitedText($draft.name, .spotName)
                }
                Section("Type") {
                    Picker("Main type", selection: Binding(get: { draft.type }, set: { draft.setType($0) })) {
                        ForEach(SpotGroup.allCases) { group in
                            Section(group.name) {
                                ForEach(group.types) { type in
                                    SpotTypeRow(type: type).tag(type)
                                }
                            }
                        }
                    }
                    .pickerStyle(.navigationLink)
                    if !SpotGroup.extraChoices(for: draft.type).isEmpty || !draft.extraTypes.isEmpty {
                        NavigationLink {
                            ExtraTypesPicker(mainType: draft.type, selection: $draft.extraTypes)
                        } label: {
                            LabeledContent("More types", value: extraTypesSummary)
                        }
                    }
                }
                if PinMoveRule.canSuggestMove(isCommunity: spot.isCommunity) {
                    SpotLocationSection(type: draft.type, original: spot.coordinate, movedTo: $movedTo, isMoving: $isMovingPin,
                                        isPublic: true, isSuggestion: true)
                }
                Section {
                    TextField("What's there, what to watch out for", text: $draft.note, axis: .vertical)
                        .lineLimit(3...8)
                        .limitedText($draft.note, .spotNote)
                } header: {
                    OptionalHeader(title: "Description")
                }
                if draft.type.isPark {
                    ParkEditorSection(park: $draft.park)
                } else {
                    Section("Bust") {
                        Picker("Bust", selection: $draft.bust) {
                            ForEach(BustLevel.allCases) { level in
                                Text(level.shortName).tag(level)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }
                Section {
                    BestTimePicker(tags: $draft.bestTimeTags, text: .constant(""), allowsText: false)
                        .padding(.vertical, 4)
                } header: {
                    OptionalHeader(title: "Best time")
                }
                Section {
                    TextField("e.g. I was there yesterday", text: $comment, axis: .vertical)
                        .lineLimit(2...4)
                        .limitedText($comment, .editComment)
                } header: {
                    OptionalHeader(title: "Why")
                } footer: {
                    Text(changes.isEmpty
                         ? String(localized: "Change something above to send the suggestion.")
                         : String(localized: "You're changing: \(changes.fields.map(\.title).joined(separator: ", "))"))
                }
                if CloudSync.shared.nickname.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Section {
                        TextField("Nickname", text: $nickname)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .limitedText($nickname, .nickname)
                    } header: {
                        Text("Your nickname")
                    } footer: {
                        Text("Suggestions are never anonymous. The author sees who it's from.")
                    }
                }
                if !Community.shared.canContribute && !isDemo {
                    Section {
                        Label("Sign in to iCloud in iPhone Settings to suggest edits.", systemImage: "icloud.slash")
                            .foregroundStyle(.orange)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .keyboardHideButton()
            .navigationTitle("Suggest an edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSending {
                        ProgressView()
                    } else {
                        Button("Send") { send() }
                            .fontWeight(.bold)
                            .disabled(!canSend)
                    }
                }
            }
            .alert("Not sent", isPresented: Binding(get: { failure != nil }, set: { if !$0 { failure = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(failure?.message ?? "")
            }
        }
        .fontDesign(.rounded)
        .interactiveDismissDisabled(!changes.isEmpty || isSending)
        .pinMover(isPresented: $isMovingPin, type: draft.type, original: spot.coordinate, movedTo: $movedTo,
                  maxDistance: PinMoveRule.maxSuggestionMove)
        #if DEBUG
        // `-suggestAutoSend`: po 6 s (po pripadnem `-editMovePin -movePinMeters <m> -movePinDone`) samo Poslat.
        // Kdyz se nic nezmenilo, napred prida k nazvu " 2".
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-suggestAutoSend") else { return }
            try? await Task.sleep(for: .seconds(6))
            if changes.isEmpty { draft.name += " 2" }
            if trimmedNickname.isEmpty { nickname = "Rider" }
            try? await Task.sleep(for: .seconds(1))
            send()
        }
        #endif
    }

    private var isDemo: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-demoCommunity") || args.contains("-demoEditSuggestions")
        #else
        return false
        #endif
    }

    private var extraTypesSummary: String {
        let names = draft.extraTypes.filter { $0 != draft.type }.map(\.name)
        return names.isEmpty ? String(localized: "None") : names.joined(separator: ", ")
    }

    private func send() {
        guard canSend else { return }
        if trimmedNickname != CloudSync.shared.nickname.trimmingCharacters(in: .whitespacesAndNewlines) {
            CloudSync.shared.setNickname(trimmedNickname)
        }
        isSending = true
        let changes = changes
        Task {
            let result = await center.send(spot: spot, changes: changes, comment: comment)
            isSending = false
            switch result {
            case .success:
                Community.shared.notice = String(localized: "Sent. The spot's author will check your suggestion.")
                dismiss()
            case .failure(let reason):
                failure = reason
            }
        }
    }
}
