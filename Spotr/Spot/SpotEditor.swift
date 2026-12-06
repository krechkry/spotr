import SwiftUI
import CoreLocation
import SwiftData
import PhotosUI

/// Uprava spotu. Pracuje s kopii udaju, do spotu se zapise az po "Ulozit".
/// Poradi jako pri pridani (od 2026-12-02): fotky, nazev, typ, popis, vyhazovani, nejlepsi doba, street knowledge.
struct SpotEditor: View {
    let spot: Spot
    var onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var draft: Draft
    @State private var original: Draft
    /// Fotky pridane v teto uprave. Kdyz se uprava zrusi, jejich soubory se smazou.
    @State private var addedPhotoIDs: [String] = []
    /// Nova poloha spotu: posunuty pin (sekce Poloha, od 2026-12-05) nebo misto fotky odjinud (kdyz to clovek potvrdi).
    @State private var movedTo: CLLocationCoordinate2D?
    @State private var farQuestion: FarPhotoQuestion?
    /// Otevreny posun pinu (sekce Poloha).
    @State private var isMovingPin = false
    /// Pridana fotka s polohou u spotu: po ulozeni "Overeno na miste".
    @State private var becameVerified = false
    /// Spot se po ulozeni sam zverejni a pravidla jeste nebyla odsouhlasena.
    @State private var isAskingRules = false
    /// Pravidla zavrena bez souhlasu: ulozit stejne, spot zustane neverejny.
    @State private var skipRules = false
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var isSavingPhotos = false
    @State private var isConfirmingDelete = false
    @State private var didFinish = false
    /// Zelene "Zverejnit pro komunitu" dole: okno Zverejnit (anonymne, fotky) a predtim pravidla.
    @State private var isPublishing = false
    @State private var isAskingRulesToShare = false

    init(spot: Spot, onDelete: @escaping () -> Void) {
        self.spot = spot
        self.onDelete = onDelete
        let draft = Draft(spot)
        _draft = State(initialValue: draft)
        _original = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            Form {
                if !spot.isSample {
                    Section {
                        CompletenessMeter(state: SpotCompleteness(
                            hasType: true,
                            name: draft.name,
                            hasPhoto: hasPhotoInDraft,
                            note: draft.note,
                            hasBestTime: !draft.bestTimeTags.isEmpty || !draft.bestTime.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        ), compact: true)
                    }
                }
                Section {
                    PhotoStrip(photoIDs: $draft.photoIDs, selection: $pickerItems, isSaving: isSavingPhotos, shown: spot.photoShown)
                } header: {
                    Text("Photos")
                } footer: {
                    Text("The first photo is the cover. Photos stay on your phone and their location is never saved.")
                }
                Section("Name") {
                    TextField("Spot name", text: $draft.name)
                        .font(.headline)
                        .submitLabel(.done)
                        .limitedText($draft.name, .spotName)
                }
                Section("Type") {
                    // Po hlavnich kategoriich (od 2026-12-05): Skateparky, Pumptracky, Street spoty.
                    Picker("Main type", selection: $draft.type) {
                        ForEach(SpotGroup.allCases) { group in
                            Section(group.name) {
                                ForEach(group.types) { type in
                                    TypeRow(type: type).tag(type)
                                }
                            }
                        }
                    }
                    .pickerStyle(.navigationLink)
                    if !SpotGroup.extraChoices(for: draft.type).isEmpty {
                        NavigationLink {
                            ExtraTypesPicker(mainType: draft.type, selection: $draft.extraTypes)
                        } label: {
                            LabeledContent("More types", value: extraTypesSummary)
                        }
                    }
                }
                .onChange(of: draft.type) { _, type in
                    // Dalsi typy jen ze stejne hlavni kategorie.
                    let allowed = SpotGroup.extraChoices(for: type)
                    draft.extraTypes.removeAll { !allowed.contains($0) }
                }
                if PinMoveRule.canMove(isCommunity: spot.isCommunity) {
                    SpotLocationSection(type: draft.type, original: spot.coordinate, movedTo: $movedTo, isMoving: $isMovingPin, isPublic: spot.isPublic)
                }
                Section {
                    TextField("What's there, what to watch out for", text: $draft.note, axis: .vertical)
                        .lineLimit(3...8)
                        .limitedText($draft.note, .spotNote)
                } header: {
                    OptionalHeader(title: "Description")
                }
                if draft.type.isPark {
                    // Skatepark a pumptrack: misto vyhazovani udaje o parku.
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
                    BestTimePicker(tags: $draft.bestTimeTags, text: $draft.bestTime)
                        .padding(.vertical, 4)
                } header: {
                    OptionalHeader(title: "Best time")
                }
                if !draft.type.isPark {
                    Section {
                        KnowledgeEditorRows(spot: spot)
                    } header: {
                        OptionalHeader(title: "Street knowledge")
                    } footer: {
                        Text("Tricks already done here (ABD) and video parts filmed at this spot, sorted by sport. Saved right away.")
                    }
                }
                if canShare {
                    shareSection
                }
                Section {
                    Button("Delete spot", role: .destructive) {
                        isConfirmingDelete = true
                    }
                    .frame(maxWidth: .infinity)
                }
                .id("bottom")
            }
            #if DEBUG
            // `-editShare`: uprava odscrollovana uplne dolu (Zverejnit pro komunitu a Smazat) (jen zkouseni v simulatoru).
            .task {
                guard ProcessInfo.processInfo.arguments.contains("-editShare") else { return }
                try? await Task.sleep(for: .milliseconds(700))
                proxy.scrollTo("bottom", anchor: .bottom)
                // `-editShareTap`: samo tukne na zelene Zverejnit (kdyz je spot hotovy).
                if ProcessInfo.processInfo.arguments.contains("-editShareTap"), canShare, draftCompleteness.isReady {
                    try? await Task.sleep(for: .milliseconds(800))
                    share()
                }
            }
            #endif
            }
            .scrollDismissesKeyboard(.interactively)
            .keyboardHideButton()
            .navigationTitle("Edit spot")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.bold)
                        .disabled(trimmedName.isEmpty || isSavingPhotos)
                }
            }
            .alert("Delete the spot \(spot.name)?", isPresented: $isConfirmingDelete) {
                Button("Delete", role: .destructive) { delete() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The spot and its photos will be removed from your phone. This can't be undone.")
            }
        }
        .fontDesign(.rounded)
        .interactiveDismissDisabled(draft != original || movedTo != nil)
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            pickerItems = []
            isSavingPhotos = true
            Task {
                let saved = await PhotoImport.saveWithLocation(items)
                let ids = saved.map(\.id)
                addedPhotoIDs.append(contentsOf: ids)
                draft.photoIDs.append(contentsOf: ids)
                isSavingPhotos = false
                // Fotka s polohou: u spotu = Overeno na miste, daleko = zeptat se, jestli sedi pin.
                let pin = movedTo ?? spot.coordinate
                let located = saved.map(\.coordinate)
                if OnSiteCheck.isVerified(photos: located, pin: pin) {
                    becameVerified = true
                } else if let far = OnSiteCheck.farPhoto(photos: located, pin: pin) {
                    farQuestion = FarPhotoQuestion(coordinate: far)
                }
            }
        }
        .sheet(isPresented: $isAskingRules, onDismiss: {
            guard !Community.shared.rulesAccepted, !didFinish else { return }
            skipRules = true
            save()
        }) {
            CommunityRulesSheet {
                isAskingRules = false
                save()
            }
        }
        .sheet(isPresented: $isAskingRulesToShare, onDismiss: {
            // Pravidla odsouhlasena: rovnou okno Zverejnit. Zavrena bez souhlasu: uprava je ulozena, nic se nezverejni.
            if Community.shared.rulesAccepted { isPublishing = true }
        }) {
            CommunityRulesSheet {
                isAskingRulesToShare = false
            }
        }
        .sheet(isPresented: $isPublishing, onDismiss: {
            // Zverejneno: uprava je hotova. Zruseno: uprava zustane otevrena (zmeny uz jsou ulozene).
            if spot.publishedAt != nil {
                didFinish = true
                dismiss()
            }
        }) {
            PublishSheet(spot: spot)
                .presentationDetents([.large])
        }
        .pinMover(isPresented: $isMovingPin, type: draft.type, original: spot.coordinate, movedTo: $movedTo)
        .farPhotoAlert($farQuestion, moveTitle: "Move the spot to the photo") { coordinate in
            movedTo = coordinate
            becameVerified = true
        }
        #if DEBUG
        // `-editAutoSave` (s `-editMovePin -movePinMeters <m> -movePinDone`): po posunu pinu samo Ulozit.
        .onChange(of: movedTo == nil) { _, isNil in
            guard !isNil, ProcessInfo.processInfo.arguments.contains("-editAutoSave") else { return }
            Task { try? await Task.sleep(for: .seconds(1.5)); save() }
        }
        #endif
        .onDisappear {
            // Zruseno: pridane fotky nikdo nepouzije, smazat jejich soubory.
            if !didFinish { PhotoStore.delete(addedPhotoIDs) }
        }
    }

    private var trimmedName: String { draft.name.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var extraTypesSummary: String {
        let names = draft.extraTypes.filter { $0 != draft.type }.map(\.name)
        return names.isEmpty ? String(localized: "None") : names.joined(separator: ", ")
    }

    private func save() {
        // Ulozit bez zmeny (od 2026-12-06): jen zavrit. Nic se nezverejni a nic se nepta,
        // zverejneni je tlacitko Zverejnit dole, nabidka po importu nebo samo u noveho vlastniho spotu.
        if draft == original && movedTo == nil && !becameVerified {
            didFinish = true
            dismiss()
            return
        }
        // Spot, ktery se po doplneni sam zverejni: pravidla komunity jednou predem.
        if !skipRules && spot.sharesWhenReady && spot.publishedAt == nil && !Community.shared.rulesAccepted
            && SpotCompleteness(hasType: true, name: draft.name, hasPhoto: hasPhotoInDraft, note: draft.note, hasBestTime: true).isReady {
            isAskingRules = true
            return
        }
        commit()
        didFinish = true
        // Rozpracovany spot je doplneny: zverejni se sam (kdyz u nej neni "Nesdilet verejne" a neni v crew).
        Task { await Community.shared.publishReadySpots(explain: true) }
        dismiss()
    }

    /// Zapise upravu do spotu (uprava zustane otevrena). Pak uz se nic neztrati, i kdyz se uprava zavre.
    private func commit() {
        // Odznaky: doplneni udaju u spotu, ktery uz v mape byl, a nova fotka ke staremu spotu.
        let filledBefore = SpotCompleteness(spot: spot).filled
        let hadNewPhoto = draft.photoIDs.contains { !spot.photoIDs.contains($0) }
        spot.name = TextLimits.clean(trimmedName, .spotName)
        spot.type = draft.type
        spot.extraTypes = draft.extraTypes
        spot.note = TextLimits.clean(draft.note.trimmingCharacters(in: .whitespacesAndNewlines), .spotNote)
        spot.bust = draft.type.isPark ? .unknown : draft.bust
        spot.park = draft.type.isPark ? draft.park : ParkInfo()
        spot.bestTime = TextLimits.clean(draft.bestTime.trimmingCharacters(in: .whitespacesAndNewlines), .bestTime)
        spot.bestTimeTags = draft.bestTimeTags
        let removed = spot.photoIDs.filter { !draft.photoIDs.contains($0) }
        spot.photoIDs = draft.photoIDs
        if let movedTo {
            // Velky posun rusi "Overeno na miste" (fotka uz nemusi byt od noveho mista), nova fotka u spotu ho vrati.
            spot.verifiedOnSite = PinMoveRule.keepsVerified(wasVerified: spot.verifiedOnSite, from: spot.coordinate, to: movedTo)
            spot.latitude = movedTo.latitude
            spot.longitude = movedTo.longitude
        }
        if becameVerified { spot.verifiedOnSite = true }
        try? context.save()
        if AchievementLog.wasAlreadyThere(spot) && SpotCompleteness(spot: spot).filled > filledBefore {
            AchievementLog.record(.filledIn, spot.id.uuidString)
        }
        if hadNewPhoto && AchievementLog.isOld(spot) { AchievementLog.record(.freshShot, spot.id.uuidString) }
        PhotoStore.delete(removed + addedPhotoIDs.filter { !draft.photoIDs.contains($0) })
        // Pridane fotky uz patri spotu, pri zavreni upravy se nesmi smazat.
        addedPhotoIDs = []
        movedTo = nil
        draft = Draft(spot)
        original = draft
    }

    // MARK: Zverejnit pro komunitu (od 2026-12-03, driv na karte spotu)

    /// Muj spot, ktery jeste neni verejny, v mojí zone (crew spoty ne, stejne jako driv na karte).
    /// I spot s "Nesdilet verejne": zverejnit ho jde dal, jen ne samo.
    private var canShare: Bool {
        !spot.isCommunity && spot.publishedAt == nil && spot.zone.isMine && !Community.shared.isRemoved(spot)
    }

    private var draftCompleteness: SpotCompleteness {
        SpotCompleteness(hasType: true, name: draft.name, hasPhoto: hasPhotoInDraft, note: draft.note, hasBestTime: true)
    }

    /// Velke tlacitko dole: sede, dokud chybi neco povinneho (pod nim co chybi), pak zelene.
    private var shareSection: some View {
        let state = draftCompleteness
        let ready = state.isReady && !isSavingPhotos
        return Section {
            Button(action: share) {
                Label("Share with the community", systemImage: "globe.europe.africa.fill")
                    .font(.body.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .foregroundStyle(ready ? Color.white : Color.secondary)
                    .background(ready ? Color.green : Color(uiColor: .tertiarySystemFill),
                                in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .animation(.easeInOut(duration: 0.25), value: ready)
            }
            .buttonStyle(.plain)
            .disabled(!ready)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        } footer: {
            Group {
                if !state.isReady {
                    Text("Missing: \(state.missingRequired.joined(separator: ", "))")
                } else if spot.sharesWhenReady {
                    Text("Save shares it too.")
                } else {
                    Text("Save keeps it only for you.")
                }
            }
            .padding(.top, 4)
        }
    }

    /// Ulozi upravu a otevre okno Zverejnit (pod prezdivkou nebo anonymne), poprve s pravidly komunity.
    private func share() {
        commit()
        if Community.shared.rulesAccepted {
            isPublishing = true
        } else {
            isAskingRulesToShare = true
        }
    }

    /// Fotka v rozpracovane uprave. Od 2026-12-05 se pocita i fotka z importovane mapy.
    private var hasPhotoInDraft: Bool { !draft.photoIDs.isEmpty }

    private func delete() {
        PhotoStore.delete(addedPhotoIDs)
        didFinish = true
        onDelete()
    }

    /// Kopie udaju spotu pro upravu.
    struct Draft: Equatable {
        var name: String
        var type: SpotType
        var extraTypes: [SpotType]
        var note: String
        var bust: BustLevel
        var bestTime: String
        var bestTimeTags: [BestTimeTag]
        var photoIDs: [String]
        /// Udaje o skateparku a pumptracku (od 2026-12-05).
        var park: ParkInfo

        init(_ spot: Spot) {
            name = spot.name
            type = spot.type
            extraTypes = spot.extraTypes
            note = spot.note
            bust = spot.bust
            if spot.bestTimeTagsRaw.isEmpty {
                // Stary volny text: co se shoduje s bublinkou, bude bublinka, zbytek zustane jako text.
                let converted = BestTime.convert(spot.bestTime)
                bestTimeTags = converted.tags
                bestTime = converted.rest
            } else {
                bestTimeTags = spot.bestTimeTags
                bestTime = spot.bestTime
            }
            photoIDs = spot.photoIDs
            park = spot.park
        }
    }
}

// MARK: - Casti upravy

private struct TypeRow: View {
    let type: SpotType

    var body: some View {
        HStack(spacing: 12) {
            Image(type.iconName)
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 28)
            Text(type.name)
        }
    }
}

/// Vyber dalsich typu. Hlavni typ v nabidce neni.
private struct ExtraTypesPicker: View {
    let mainType: SpotType
    @Binding var selection: [SpotType]

    var body: some View {
        List {
            Section {
                ForEach(SpotGroup.extraChoices(for: mainType)) { type in
                    Button {
                        toggle(type)
                    } label: {
                        HStack {
                            TypeRow(type: type)
                            Spacer()
                            if selection.contains(type) {
                                Image(systemName: "checkmark")
                                    .fontWeight(.bold)
                                    .foregroundStyle(Color.accentColor)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } footer: {
                Text("The map shows the main type. More types show up on the spot card.")
            }
        }
        .navigationTitle("More types")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
    }

    private func toggle(_ type: SpotType) {
        if let index = selection.firstIndex(of: type) {
            selection.remove(at: index)
        } else {
            // Drzet poradi podle seznamu typu, at je to na karte pokazde stejne.
            selection = SpotType.allCases.filter { selection.contains($0) || $0 == type }
        }
    }
}

/// Radek nahledu fotek s mazanim a tlacitkem na pridani.
private struct PhotoStrip: View {
    @Binding var photoIDs: [String]
    @Binding var selection: [PhotosPickerItem]
    let isSaving: Bool
    /// Zverejnene fotky se ukazuji rozmazane jako u ostatnich (`PublicCopy`).
    var shown: (String) -> PhotoShown = { _ in .original }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(photoIDs, id: \.self) { id in
                    StoredPhoto(id: id, variant: .thumb, shown: shown(id))
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(alignment: .topTrailing) {
                            Button {
                                withAnimation { photoIDs.removeAll { $0 == id } }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.system(size: 22))
                                    .symbolRenderingMode(.palette)
                                    .foregroundStyle(.white, .black.opacity(0.55))
                            }
                            .buttonStyle(.plain)
                            .padding(4)
                            .accessibilityLabel("Remove photo")
                        }
                }
                PhotosPicker(selection: $selection, maxSelectionCount: 10, matching: .images) {
                    VStack(spacing: 6) {
                        if isSaving {
                            ProgressView()
                        } else {
                            Image(systemName: "plus")
                                .font(.system(size: 22, weight: .bold))
                        }
                        Text("Add")
                            .font(.footnote.weight(.bold))
                    }
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 84, height: 84)
                    .background(Color(uiColor: .secondarySystemFill), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isSaving)
            }
            .padding(.vertical, 4)
        }
    }
}

/// Nadpis sekce ve formulari s sedym "nepovinne" za nazvem.
struct OptionalHeader: View {
    let title: LocalizedStringKey

    var body: some View {
        HStack(spacing: 6) {
            Text(title)
            Text("optional")
                .textCase(nil)
                .foregroundStyle(.tertiary)
        }
    }
}
