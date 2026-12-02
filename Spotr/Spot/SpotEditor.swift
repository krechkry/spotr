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
    /// Fotka odjinud: spot se po ulozeni posune na jeji misto (jen kdyz to clovek potvrdi).
    @State private var movedTo: CLLocationCoordinate2D?
    @State private var farQuestion: FarPhotoQuestion?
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

    init(spot: Spot, onDelete: @escaping () -> Void) {
        self.spot = spot
        self.onDelete = onDelete
        let draft = Draft(spot)
        _draft = State(initialValue: draft)
        _original = State(initialValue: draft)
    }

    var body: some View {
        NavigationStack {
            Form {
                if !spot.isSample {
                    Section {
                        CompletenessMeter(state: SpotCompleteness(
                            hasType: true,
                            name: draft.name,
                            hasPhoto: hasOwnPhotoInDraft,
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
                    Picker("Main type", selection: $draft.type) {
                        ForEach(SpotType.allCases) { type in
                            TypeRow(type: type).tag(type)
                        }
                    }
                    .pickerStyle(.navigationLink)
                    NavigationLink {
                        ExtraTypesPicker(mainType: draft.type, selection: $draft.extraTypes)
                    } label: {
                        LabeledContent("More types", value: extraTypesSummary)
                    }
                }
                Section {
                    TextField("What's there, what to watch out for", text: $draft.note, axis: .vertical)
                        .lineLimit(3...8)
                        .limitedText($draft.note, .spotNote)
                } header: {
                    OptionalHeader(title: "Description")
                }
                Section("Bust") {
                    Picker("Bust", selection: $draft.bust) {
                        ForEach(BustLevel.allCases) { level in
                            Text(level.shortName).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                Section {
                    BestTimePicker(tags: $draft.bestTimeTags, text: $draft.bestTime)
                        .padding(.vertical, 4)
                } header: {
                    OptionalHeader(title: "Best time")
                }
                Section {
                    KnowledgeEditorRows(spot: spot)
                } header: {
                    OptionalHeader(title: "Street knowledge")
                } footer: {
                    Text("Tricks already done here (ABD) and video parts filmed at this spot, sorted by sport. Saved right away.")
                }
                Section {
                    Button("Delete spot", role: .destructive) {
                        isConfirmingDelete = true
                    }
                    .frame(maxWidth: .infinity)
                }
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
        .interactiveDismissDisabled(draft != original)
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
        .farPhotoAlert($farQuestion, moveTitle: "Move the spot to the photo") { coordinate in
            movedTo = coordinate
            becameVerified = true
        }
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
        // Spot, ktery se po doplneni sam zverejni: pravidla komunity jednou predem.
        if !skipRules && spot.autoPublish && spot.publishedAt == nil && spot.zoneName.isEmpty && !Community.shared.rulesAccepted
            && SpotCompleteness(hasType: true, name: draft.name, hasPhoto: hasOwnPhotoInDraft, note: draft.note, hasBestTime: true).isReady {
            isAskingRules = true
            return
        }
        // Odznaky: doplneni udaju u spotu, ktery uz v mape byl, a nova fotka ke staremu spotu.
        let filledBefore = SpotCompleteness(spot: spot).filled
        let hadNewPhoto = draft.photoIDs.contains { !spot.photoIDs.contains($0) }
        spot.name = TextLimits.clean(trimmedName, .spotName)
        spot.type = draft.type
        spot.extraTypes = draft.extraTypes
        spot.note = TextLimits.clean(draft.note.trimmingCharacters(in: .whitespacesAndNewlines), .spotNote)
        spot.bust = draft.bust
        spot.bestTime = TextLimits.clean(draft.bestTime.trimmingCharacters(in: .whitespacesAndNewlines), .bestTime)
        spot.bestTimeTags = draft.bestTimeTags
        let removed = spot.photoIDs.filter { !draft.photoIDs.contains($0) }
        spot.photoIDs = draft.photoIDs
        if let movedTo {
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
        didFinish = true
        // Rozpracovany spot je doplneny: zverejni se sam (kdyz u nej neni "Nesdilet verejne" a neni v crew).
        Task { await Community.shared.publishReadySpots(explain: true) }
        dismiss()
    }

    /// Vlastni fotka v rozpracovane uprave (u spotu z importu se fotky z mapy nepocitaji).
    private var hasOwnPhotoInDraft: Bool {
        let isImport = !spot.importSource.isEmpty
        return draft.photoIDs.contains {
            let fact = PhotoFacts.fact($0)
            return PhotoOwnership.isOwn(imported: fact?.imported == true, markedOwn: fact?.own == true, spotIsImport: isImport)
        }
    }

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
                ForEach(SpotType.allCases.filter { $0 != mainType }) { type in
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
