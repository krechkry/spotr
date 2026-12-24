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
    /// Vyber fotek a videi (od verze 1.1 vlastni galerie jako na karte, bez pristupu systemovy vyber).
    @State private var isPickingPhotos = false
    @State private var isSavingPhotos = false
    @State private var isConfirmingDelete = false
    @State private var didFinish = false
    /// Zelene "Zverejnit pro komunitu" dole: okno Zverejnit (anonymne, fotky) a predtim pravidla.
    @State private var isPublishing = false
    @State private var isAskingRulesToShare = false
    /// Nova fotka nevypada jako spot (od 2026-12-06): otazka Odebrat fotku / Pridat jen pro me.
    @State private var notSpot: EditorNotSpot?
    /// Fotky "jen pro me" z teto upravy: pri Ulozit k `Spot.privatePhotoIDs`.
    @State private var keptPrivateIDs: [String] = []
    /// Otevreny zapis street knowledge (novy nebo uprava). Okno je na cele uprave, ne na radku formulare.
    @State private var knowledgeEditing: KnowledgeEditRequest?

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
                    PhotoStrip(photoIDs: $draft.photoIDs, onAdd: { isPickingPhotos = true }, isSaving: isSavingPhotos, shown: spot.photoShown,
                               isPrivate: { keptPrivateIDs.contains($0) || spot.privatePhotoIDs.contains($0) })
                } header: {
                    Text("Photos")
                } footer: {
                    Text(draft.photoIDs.count > 1
                         ? "The first photo is the cover. Hold a photo and drag it to change the order. Photos stay on your phone and their location is never saved. Up to \(VideoRules.maxPerSpot) videos, \(Int(VideoRules.maxDuration)) seconds each, without sound."
                         : "The first photo is the cover. Photos stay on your phone and their location is never saved. Up to \(VideoRules.maxPerSpot) videos, \(Int(VideoRules.maxDuration)) seconds each, without sound.")
                }
                Section("Name") {
                    TextField("Spot name", text: $draft.name)
                        .font(.headline)
                        .submitLabel(.done)
                        .limitedText($draft.name, .spotName)
                }
                Section("Type") {
                    // Po hlavnich kategoriich (od 2026-12-05): Skate/bikeparky, Pumptracky, Street spoty.
                    Picker("Main type", selection: $draft.type) {
                        ForEach(SpotGroup.allCases) { group in
                            Section(group.name) {
                                ForEach(group.types) { type in
                                    SpotTypeRow(type: type).tag(type)
                                }
                            }
                        }
                    }
                    .pickerStyle(.navigationLink)
                    // I kdyz skupina dalsi typy nema, starsi spot je mit muze (bikepark s pumptrackem): jdou odebrat.
                    if !SpotGroup.extraChoices(for: draft.type).isEmpty || !draft.extraTypes.isEmpty {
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
                        KnowledgeEditorRows(spot: spot, editing: $knowledgeEditing)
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
        // Okno vyberu je na cele uprave, ne na radku formulare (`.sheet` na radku zaviral upravu).
        .galleryPicker(isPresented: $isPickingPhotos, near: movedTo ?? spot.coordinate, maxCount: 10,
                       maxVideos: VideoRules.remaining(existing: draft.photoIDs), systemSelection: $pickerItems) { picks in
            isSavingPhotos = true
            Task { await checkAdded(await GalleryExport.save(picks)) }
        }
        .onChange(of: pickerItems) { _, items in
            guard !items.isEmpty else { return }
            pickerItems = []
            isSavingPhotos = true
            Task { await checkAdded(await PhotoImport.saveWithLocation(items)) }
        }
        .sheet(item: $knowledgeEditing) { request in
            KnowledgeEditor(spot: spot, item: request.item)
        }
        #if DEBUG
        // `-editKnowledge [add|<cislo>]`: v uprave samo otevre novy zapis street knowledge, nebo n-ty muj zapis.
        .task {
            let args = ProcessInfo.processInfo.arguments
            guard let i = args.firstIndex(of: "-editKnowledge") else { return }
            try? await Task.sleep(for: .seconds(1.5))
            let which = i + 1 < args.count ? Int(args[i + 1]) : nil
            if let which {
                let id = spot.id
                let mine = ((try? context.fetch(FetchDescriptor<SpotKnowledge>(predicate: #Predicate { $0.spotID == id })))) ?? []
                let list = mine.filter { KnowledgeActions.canModify($0, spot: spot) }.sorted { $0.title < $1.title }
                if which < list.count { knowledgeEditing = KnowledgeEditRequest(item: list[which]) }
            } else {
                knowledgeEditing = KnowledgeEditRequest(item: nil)
            }
        }
        #endif
        // Nova fotka nevypada jako spot: stejna otazka jako pri pridani spotu (od 2026-12-06).
        .sheet(item: $notSpot) { question in
            NotSpotSheet(content: question.content) {
                answerNotSpot(question, .remove)
            } onKeepPrivate: {
                answerNotSpot(question, .keepPrivate)
            } onOverrule: {
                answerNotSpot(question, .overrule)
            }
        }
        #if DEBUG
        // `-editAddPhotos <slozka>`: fotky ze slozky na Macu jako by se vybraly (s `-editNotSpot` vsechny "nevypada jako spot").
        .task {
            let args = ProcessInfo.processInfo.arguments
            guard let i = args.firstIndex(of: "-editAddPhotos"), i + 1 < args.count else { return }
            try? await Task.sleep(for: .seconds(1))
            isSavingPhotos = true
            await checkAdded(await PhotoImport.save(folder: args[i + 1]))
        }
        #endif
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

    // MARK: Nove fotky: filtr a poloha (od 2026-12-06)

    /// Nove ulozene fotky projdou filtrem fotek. Co nevypada jako spot, ceka na odpoved, zbytek jde rovnou do upravy.
    private func checkAdded(_ saved: [PhotoImport.Saved]) async {
        addedPhotoIDs.append(contentsOf: saved.map(\.id))
        var blocked: [(id: String, reason: PhotoBlockReason)] = []
        if EditorPhotoRule.shouldAsk(isCommunity: spot.isCommunity, inCrew: !spot.zoneName.isEmpty) {
            for photo in saved {
                if let reason = await PhotoGate.verdict(for: photo.id).reason { blocked.append((photo.id, reason)) }
            }
            #if DEBUG
            // `-editNotSpot`: kazda nova fotka "nevypada jako spot" (Vision v simulatoru nefunguje).
            if ProcessInfo.processInfo.arguments.contains("-editNotSpot") { blocked = saved.map { ($0.id, .drawing) } }
            #endif
        }
        isSavingPhotos = false
        if blocked.isEmpty {
            draft.photoIDs.append(contentsOf: saved.map(\.id))
            checkLocation(saved)
        } else {
            notSpot = EditorNotSpot(saved: saved, blocked: blocked)
        }
    }

    /// Odpoved na "Tohle nevypada jako spot": Odebrat fotku (soubory pryc), Pridat jen pro me,
    /// nebo Je to spot (fotka si prebiti pamatuje, do komunity pujde jako sporna, od verze 1.2).
    private func answerNotSpot(_ question: EditorNotSpot, _ answer: EditorPhotoRule.Answer) {
        notSpot = nil
        let outcome = EditorPhotoRule.resolve(saved: question.saved.map(\.id), blocked: Set(question.blocked.map(\.id)), answer: answer)
        PhotoFacts.markOverruled(outcome.overruled)
        PhotoStore.delete(outcome.discarded)
        addedPhotoIDs.removeAll { outcome.discarded.contains($0) }
        keptPrivateIDs.append(contentsOf: outcome.keptPrivate)
        withAnimation { draft.photoIDs.append(contentsOf: outcome.added) }
        // Overeno na miste jen podle fotek, ktere filtrem prosly (jako pri pridani spotu).
        let passing = question.saved.filter { photo in !question.blocked.contains { $0.id == photo.id } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { checkLocation(passing) }
    }

    /// Fotka s polohou: u spotu = Overeno na miste, daleko = zeptat se, jestli sedi pin.
    private func checkLocation(_ saved: [PhotoImport.Saved]) {
        let pin = movedTo ?? spot.coordinate
        let located = saved.map(\.coordinate)
        if OnSiteCheck.isVerified(photos: located, pin: pin) {
            becameVerified = true
        } else if let far = OnSiteCheck.farPhoto(photos: located, pin: pin) {
            farQuestion = FarPhotoQuestion(coordinate: far)
        }
    }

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
        // Odebrane jen proti fotkam pri otevreni upravy, fotky, ktere mezitim pribyly, zustanou (od 2026-12-23).
        let photos = EditorPhotoRule.savedPhotos(current: spot.photoIDs, original: original.photoIDs, draft: draft.photoIDs)
        let removed = photos.removed
        // Smazana fotka se uz nesmi vratit ze starsi verze spotu v iCloudu (`DeletedPhotos`, od 2026-12-17).
        DeletedPhotos.remember(removed)
        if photos.photoIDs != spot.photoIDs { spot.photoIDs = photos.photoIDs }
        // Fotky "jen pro me" (nevypadaji jako spot): do komunity nepujdou ani u zverejneneho spotu.
        let privatePhotos = EditorPhotoRule.privatePhotos(existing: spot.privatePhotoIDs, keptPrivate: keptPrivateIDs, photoIDs: draft.photoIDs)
        if privatePhotos != spot.privatePhotoIDs { spot.privatePhotoIDs = privatePhotos }
        keptPrivateIDs = []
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
    /// I spot s "Nesdilet verejne": zverejnit ho jde dal, jen ne samo. Spot kamarada v moji crew ne (od buildu 50).
    private var canShare: Bool {
        PublishControl.canShare(isCommunity: spot.isCommunity, isPublished: spot.publishedAt != nil, zoneIsMine: spot.zone.isMine,
                                isRemoved: Community.shared.isRemoved(spot), addedByID: spot.addedByID, me: CloudSync.shared.myID)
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

/// Radek typu s ikonkou (vyber hlavniho typu v uprave a v navrhu upravy).
struct SpotTypeRow: View {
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

/// Vyber dalsich typu. Hlavni typ v nabidce neni (uprava i navrh upravy).
struct ExtraTypesPicker: View {
    let mainType: SpotType
    @Binding var selection: [SpotType]
    /// Uz vybrany typ z jine skupiny (starsi spot): v nabidce zustane, dokud je stranka otevrena.
    @State private var foreign: [SpotType]

    init(mainType: SpotType, selection: Binding<[SpotType]>) {
        self.mainType = mainType
        _selection = selection
        let allowed = SpotGroup.extraChoices(for: mainType)
        _foreign = State(initialValue: selection.wrappedValue.filter { !allowed.contains($0) && $0 != mainType })
    }

    private var choices: [SpotType] { SpotGroup.extraChoices(for: mainType) + foreign }

    var body: some View {
        List {
            Section {
                ForEach(choices) { type in
                    Button {
                        toggle(type)
                    } label: {
                        HStack {
                            SpotTypeRow(type: type)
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

/// Radek nahledu fotek s mazanim a tlacitkem na pridani. Poradi podrzenim a posunutim (od 2026-12-06),
/// prvni fotka je titulni.
private struct PhotoStrip: View {
    @Binding var photoIDs: [String]
    var onAdd: () -> Void
    let isSaving: Bool
    /// Zverejnene fotky se ukazuji rozmazane jako u ostatnich (`PublicCopy`).
    var shown: (String) -> PhotoShown = { _ in .original }
    /// Fotka jen pro me (do komunity nejde): zamecek.
    var isPrivate: (String) -> Bool = { _ in false }

    var body: some View {
        ReorderableRow(ids: photoIDs, tileWidth: 84, onMove: { from, to in
            photoIDs = PhotoOrder.move(photoIDs, from: from, to: to)
        }, onRemove: { index in
            guard photoIDs.indices.contains(index) else { return }
            let id = photoIDs[index]
            withAnimation { photoIDs.removeAll { $0 == id } }
        }) { id, index in
            StoredPhoto(id: id, variant: .thumb, shown: shown(id))
                .frame(width: 84, height: 84)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(alignment: .bottomLeading) {
                    if isPrivate(id) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(.black.opacity(0.55), in: Circle())
                            .padding(5)
                            .accessibilityLabel("Just for you")
                    }
                }
                .overlay(alignment: .bottom) {
                    if index == 0 && photoIDs.count > 1 {
                        Text("Cover")
                            .font(.caption2.weight(.heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(.black.opacity(0.55), in: Capsule())
                            .padding(.bottom, 5)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        } trailing: {
            Button(action: onAdd) {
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
