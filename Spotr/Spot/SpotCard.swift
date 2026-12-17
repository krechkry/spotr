import SwiftUI
import SwiftData
import PhotosUI
import MapKit

/// Karta spotu, ktera vyjede zespodu po tuknuti na pin: fotky, nazev, typy, akce a podrobnosti.
struct SpotCard: View {
    let spot: Spot
    /// Spot se ma smazat (karta se zavre, smazani dodela `ContentView`).
    var onDelete: () -> Void

    @Environment(\.modelContext) private var context
    @State private var isEditing = false
    @State private var isChoosingLists = false
    @State private var isChoosingNavigation = false
    @State private var quickPick: [PhotosPickerItem] = []
    @State private var isSavingPhotos = false
    /// Fotka, na ktere karta zrovna je (posouva se do stran).
    @State private var photoIndex = 0
    /// Fotky otevrene pres celou obrazovku.
    @State private var viewer: ViewerRequest?
    /// Pridat fotky k cizimu spotu: napred pravidla komunity.
    @State private var isAskingRules = false
    /// Vyber fotek z galerie s fotkami z mista spotu nahore (od 1.0.1, `GalleryPicker`).
    @State private var isPickingPhotos = false
    /// Nova fotka nevypada jako spot: stejna otazka jako v Upravit (od 1.0.1).
    @State private var notSpot: EditorNotSpot?
    @Query private var ratings: [SpotRating]
    /// Zapisy street knowledge (kvuli prekladu, zobrazuje je `KnowledgeSection`).
    @Query private var knowledge: [SpotKnowledge]
    /// Preklad nazvu, popisu a street knowledge do jazyka ctenare (`SpotTranslation`).
    @State private var translation = SpotTranslation()
    /// iOS 17.4: systemove okno prekladu.
    @State private var isPresentingTranslation = false

    init(spot: Spot, onDelete: @escaping () -> Void) {
        self.spot = spot
        self.onDelete = onDelete
        let id = spot.id
        _ratings = Query(filter: #Predicate<SpotRating> { $0.spotID == id })
        _knowledge = Query(filter: #Predicate<SpotKnowledge> { $0.spotID == id })
    }

    /// Muj vlastni spot (ne cizi verejny, ne od nekoho z crew): jeho texty se neprekladaji.
    private var isMine: Bool { !spot.isCommunity && !spot.isAddedByOther(myID: CloudSync.shared.myID) }
    private var visibleKnowledge: [SpotKnowledge] { knowledge.filter { !Community.shared.isHidden($0) } }
    /// Zmena textu = znovu rozpoznat jazyk.
    private var translationSignature: String {
        ([spot.name, spot.note, spot.bestTime] + visibleKnowledge.map(\.title)).joined(separator: "\u{1}")
    }
    /// iOS 17.4: text pro systemove okno prekladu.
    private var translationSource: String {
        [spot.name, spot.note, spot.bestTime].filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

    /// Fotky bez nahlasenych (u verejnych spotu).
    private var photos: [String] { Community.shared.visiblePhotos(of: spot) }
    private var isNew: Bool { spot.isPublic && Highlight.isNew(publishedAt: spot.publishedAt) }
    private var isTop: Bool { spot.isPublic && Highlight.isTop(RatingSummary.make(ratings.map(\.stars))) }

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                VStack(alignment: .leading, spacing: 10) {
                    if isNew || isTop || spot.verifiedOnSite {
                        HighlightBadges(isNew: isNew, isTop: isTop, isVerified: spot.verifiedOnSite)
                    }
                    Text(translation.text(spot.name))
                        .font(.title2.weight(.heavy))
                        .lineLimit(3)
                    TranslationBar(translation: translation) { isPresentingTranslation = true }
                    FlowLayout(spacing: 6) {
                        // Hlavni kategorie (od 2026-12-05), u skateparku by se opakovala, tam ne.
                        if spot.type.group.types.count > 1 {
                            GroupChip(group: spot.type.group)
                        }
                        ForEach(Array(spot.allTypes.enumerated()), id: \.element) { index, type in
                            TypeChip(type: type, isMain: index == 0)
                        }
                    }
                }
                actions
                // Rozpracovany spot: co doplnit hned pod tlacitky, ne az dole.
                if spot.canEdit && spot.isDraft {
                    CompletenessPrompt(spot: spot) { isEditing = true }
                }
                // Popis, vyhazovani, nejlepsi doba a street knowledge ve stejnem poradi jako ve formulari.
                details
                // Skatepark a pumptrack: ABD a video party tam nedavaji smysl (od 2026-12-05).
                if !spot.type.isPark {
                    KnowledgeSection(spot: spot)
                        .environment(translation)
                        .id("knowledge")
                }
                RatingSection(spot: spot)
                CommunityCardSection(spot: spot, currentPhotoID: photos.indices.contains(photoIndex) ? photos[photoIndex] : nil)
                StreetLookSection(latitude: spot.latitude, longitude: spot.longitude)
                if spot.canEdit && !spot.isDraft {
                    CompletenessPrompt(spot: spot) { isEditing = true }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 30)
        }
        #if DEBUG
        // `-cardKnowledge`: karta odscrollovana na street knowledge (jen zkouseni v simulatoru).
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-cardKnowledge") else { return }
            try? await Task.sleep(for: .milliseconds(600))
            proxy.scrollTo("knowledge", anchor: .top)
        }
        #endif
        }
        .scrollBounceBehavior(.basedOnSize)
        .fontDesign(.rounded)
        .translationHost(translation, presentText: translationSource, isPresenting: $isPresentingTranslation)
        .task(id: translationSignature) {
            await translation.prepare(
                spotTexts: [spot.name, spot.note, spot.bestTime],
                spotIsMine: isMine,
                knowledge: visibleKnowledge.map { (text: $0.title, isMine: KnowledgeActions.isMine($0)) }
            )
        }
        .confirmationDialog("Directions to the spot", isPresented: $isChoosingNavigation, titleVisibility: .visible) {
            Button("Apple Maps") { Navigation.openAppleMaps(spot) }
            Button("Google Maps") { Navigation.openGoogleMaps(spot) }
            Button("Cancel", role: .cancel) {}
        }
        .sheet(isPresented: $isEditing) {
            SpotEditor(spot: spot, onDelete: onDelete)
        }
        #if DEBUG
        // `-editSpot`: rovnou uprava otevrene karty (jen zkouseni v simulatoru).
        .task {
            if ProcessInfo.processInfo.arguments.contains("-editSpot") {
                try? await Task.sleep(for: .milliseconds(800))
                isEditing = true
            }
        }
        #endif
        .sheet(isPresented: $isChoosingLists) {
            AddToListSheet(spot: spot)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(item: $viewer) { request in
            let ids = photos
            let shown = ids.map(spot.photoShown)
            PhotoViewer(count: ids.count, startIndex: request.index, load: { i in
                PhotoStore.load(ids[i], .full, shown: shown[i])
            }, video: { i in .of(ids[i], shown: shown[i]) }) {
                viewer = nil
            }
        }
        // Vyber fotek: galerie s fotkami z mista spotu nahore, bez pristupu systemovy vyber (`quickPick`).
        // Od verze 1.1 i videa, nejvys 2 na spot (u ciziho spotu se pocitaji i moje cekajici na schvaleni).
        .galleryPicker(isPresented: $isPickingPhotos, near: spot.coordinate, maxCount: 10,
                       maxVideos: VideoRules.remaining(existing: spot.photoIDs + Community.shared.waitingSuggestions(for: spot)),
                       systemSelection: $quickPick) { picks in
            isSavingPhotos = true
            Task { await addPhotos(await GalleryExport.save(picks)) }
        }
        .onChange(of: quickPick) { _, items in
            guard !items.isEmpty else { return }
            quickPick = []
            isSavingPhotos = true
            Task { await addPhotos(await PhotoImport.saveWithLocation(items)) }
        }
        .sheet(isPresented: $isAskingRules, onDismiss: {
            if Community.shared.rulesAccepted { isPickingPhotos = true }
        }) {
            CommunityRulesSheet {
                isAskingRules = false
            }
        }
        // Nova fotka nevypada jako spot: Odebrat fotku / Pridat jen pro me, jako v Upravit.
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
        // `-cardAddPhotos`: rovnou Pridat fotky u otevrene karty (s `-galleryAutoAdd <pocet>` samo prida).
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-cardAddPhotos") else { return }
            try? await Task.sleep(for: .seconds(1.5))
            pickPhotos()
        }
        // `-cardViewer [n]`: po 2 s otevre n-tou fotku nebo video pres celou obrazovku (od verze 1.1).
        .task {
            let args = ProcessInfo.processInfo.arguments
            guard let i = args.firstIndex(of: "-cardViewer") else { return }
            try? await Task.sleep(for: .seconds(2))
            let index = i + 1 < args.count ? Int(args[i + 1]) ?? 0 : 0
            if photos.indices.contains(index) { viewer = ViewerRequest(index: index) }
        }
        #endif
    }

    /// Pridat fotky: k cizimu verejnemu spotu napred pravidla komunity, pak vyber fotek.
    private func pickPhotos() {
        if spot.isCommunity && !Community.shared.rulesAccepted {
            isAskingRules = true
        } else {
            isPickingPhotos = true
        }
    }

    /// Fotky k mojemu spotu projdou stejnym filtrem jako v Upravit (`EditorPhotoRule`, od 1.0.1) a pridaji se.
    /// K cizimu verejnemu spotu jdou autorovi ke schvaleni. Od verze 1.2 se i tam appka zepta, kdyz fotka
    /// nevypada jako spot (Neposilat / Je to spot), drive se takova fotka jen neposlala (`suggestPhotos`).
    private func addPhotos(_ saved: [PhotoImport.Saved]) async {
        guard !saved.isEmpty else { isSavingPhotos = false; return }
        if spot.isCommunity {
            var blocked: [(id: String, reason: PhotoBlockReason)] = []
            for photo in saved {
                if let reason = await PhotoGate.verdict(for: photo.id).reason { blocked.append((photo.id, reason)) }
            }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-editNotSpot") { blocked = saved.map { ($0.id, .home) } }
            #endif
            // Otazka jen kdyz jde filtr prebit (screenshot ne): jinak jako drive, `suggestPhotos` ji neposle.
            if PhotoOverrule.canOverrule(blocked.map(\.reason)) {
                isSavingPhotos = false
                notSpot = EditorNotSpot(saved: saved, blocked: blocked, isForeignSpot: true)
                return
            }
            await Community.shared.suggestPhotos(saved.map(\.id), for: spot)
            isSavingPhotos = false
            return
        }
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
        if blocked.isEmpty {
            await finishAdding(EditorPhotoRule.Outcome(added: saved.map(\.id), discarded: [], keptPrivate: []), passing: saved)
        } else {
            isSavingPhotos = false
            let question = EditorNotSpot(saved: saved, blocked: blocked)
            notSpot = question
            #if DEBUG
            // `-notSpotPrivate`: sam odpovi Pridat jen pro me.
            if ProcessInfo.processInfo.arguments.contains("-notSpotPrivate") {
                try? await Task.sleep(for: .seconds(1.5))
                answerNotSpot(question, .keepPrivate)
            }
            #endif
        }
    }

    private func answerNotSpot(_ question: EditorNotSpot, _ answer: EditorPhotoRule.Answer) {
        notSpot = nil
        let outcome = EditorPhotoRule.resolve(saved: question.saved.map(\.id), blocked: Set(question.blocked.map(\.id)), answer: answer)
        // Je to spot (od verze 1.2): fotka si to pamatuje, pri zverejneni pujde jako sporna k moderatorovi.
        PhotoFacts.markOverruled(outcome.overruled)
        #if DEBUG
        // `-editNotSpot` jen predstira blok (Vision v simulatoru nefunguje): at ho nezablokuje ani zverejneni.
        if ProcessInfo.processInfo.arguments.contains("-editNotSpot") {
            for id in outcome.overruled { PhotoFacts.store(.blocked(.home), for: id) }
        }
        #endif
        if question.isForeignSpot {
            // Cizi spot: neposlane fotky pryc, zbytek autorovi ke schvaleni (prebite navic moderatorovi).
            PhotoStore.delete(outcome.discarded)
            Task {
                if !outcome.added.isEmpty { await Community.shared.suggestPhotos(outcome.added, for: spot) }
                isSavingPhotos = false
            }
            return
        }
        let passing = question.saved.filter { photo in !question.blocked.contains { $0.id == photo.id } }
        Task { await finishAdding(outcome, passing: passing) }
    }

    /// Ulozit vysledek: odebrane fotky pryc, "jen pro me" k soukromym fotkam spotu, Overeno na miste podle
    /// fotek, ktere filtrem prosly (poloha fotky se nikam neuklada).
    private func finishAdding(_ outcome: EditorPhotoRule.Outcome, passing: [PhotoImport.Saved]) async {
        PhotoStore.delete(outcome.discarded)
        guard !spot.isDeleted, spot.modelContext != nil else {
            PhotoStore.delete(outcome.added)
            isSavingPhotos = false
            return
        }
        withAnimation { spot.photoIDs.append(contentsOf: outcome.added) }
        spot.privatePhotoIDs = EditorPhotoRule.privatePhotos(existing: spot.privatePhotoIDs, keptPrivate: outcome.keptPrivate, photoIDs: spot.photoIDs)
        if OnSiteCheck.isVerified(photos: passing.map(\.coordinate), pin: spot.coordinate) { spot.verifiedOnSite = true }
        try? context.save()
        isSavingPhotos = false
        // Fotka mohla rozpracovany spot dokoncit: zverejni se sam.
        await Community.shared.publishReadySpots(explain: true)
    }

    // MARK: Fotky nahore

    @ViewBuilder
    private var header: some View {
        if photos.isEmpty {
            NoPhotoHeader(type: spot.type, isSaving: isSavingPhotos, onAdd: pickPhotos)
        } else {
            // Vic fotek se posouva do stran, tuk otevre fotku pres celou obrazovku se zoomem.
            // Jedna fotka bez posouvani: swipe po ni prepne spot (od verze 1.2, `SpotSwipeCard`).
            Group {
                if photos.count == 1 {
                    photoPage(index: 0, id: photos[0])
                } else {
                    TabView(selection: $photoIndex) {
                        ForEach(Array(photos.enumerated()), id: \.element) { index, id in
                            photoPage(index: index, id: id)
                                .tag(index)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .always))
                }
            }
            .frame(height: 210)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(alignment: .topLeading) {
                if photos.count > 1 {
                    Text("\(min(photoIndex, photos.count - 1) + 1) / \(photos.count)")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.black.opacity(0.45), in: Capsule())
                        .padding(10)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(.black.opacity(0.45), in: Circle())
                    .padding(10)
                    .allowsHitTesting(false)
            }
            .accessibilityAction(named: "Enlarge photo") { viewer = ViewerRequest(index: photoIndex) }
            // Swipe po fotce: u vic fotek dalsi fotka, jinak dalsi spot.
            .reportsSwipePhotoArea(count: photos.count)
        }
    }

    /// Jedna fotka (nebo video) nahore na karte.
    private func photoPage(index: Int, id: String) -> some View {
        StoredPhoto(id: id, shown: spot.photoShown(id))
            // Video hraje samo potichu dokola, jen na zobrazene strance (`SpotVideo`).
            .overlay {
                if VideoRules.isVideo(id) {
                    SpotVideo(id: id, shown: spot.photoShown(id), isActive: index == photoIndex)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if VideoRules.isVideo(id) { VideoBadge().padding(10) }
            }
            // Moje fotka, ktera neprosla moderaci: ostatni ji nevidi (od verze 1.1).
            .overlay(alignment: .topTrailing) {
                if !spot.isCommunity, Community.shared.isPhotoRejected(id) {
                    Label("Only you can see it", systemImage: "eye.slash.fill")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(.black.opacity(0.6), in: Capsule())
                        .padding(10)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { viewer = ViewerRequest(index: index) }
    }

    // MARK: Tlacitka

    private var actions: some View {
        HStack(spacing: 10) {
            Button {
                isChoosingNavigation = true
            } label: {
                ActionLabel(title: "Directions", systemImage: "arrow.triangle.turn.up.right.diamond.fill", isProminent: true)
            }
            ShareLink(item: Navigation.shareText(spot)) {
                ActionLabel(title: "Share", systemImage: "square.and.arrow.up")
            }
            // Odznak Poslat dal (sdileni otevrene, co se pak stane, appka nevidi).
            .simultaneousGesture(TapGesture().onEnded { AchievementLog.record(.share, spot.id.uuidString) })
            Button {
                isChoosingLists = true
            } label: {
                ActionLabel(title: "Lists", systemImage: spot.zoneName.isEmpty ? "bookmark" : "person.2.fill")
            }
            if spot.canEdit {
                Button {
                    isEditing = true
                } label: {
                    ActionLabel(title: "Edit", systemImage: "pencil")
                }
            } else {
                // Cizi verejny spot: jen pridat fotky, autor je schvali. Fotky z mista spotu nahore (od 1.0.1).
                Button(action: pickPhotos) {
                    ActionLabel(title: "Add photos", systemImage: isSavingPhotos ? "hourglass" : "camera.fill")
                }
                .disabled(isSavingPhotos)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Podrobnosti

    /// "Google My Maps: Prague street spots, 29. 11. 2026" (+ kolik fotek se jeste stahuje)
    private var importLine: String {
        var line = spot.importSource
        if let date = spot.importedAt { line += ", " + date.formatted(date: .numeric, time: .omitted) }
        if !spot.pendingPhotoURLs.isEmpty { line += "\n" + String(localized: "Photos downloading (\(spot.pendingPhotoURLs.count))") }
        return line
    }

    /// Kdo spot pridal: jen u spotu od nekoho jineho z crew (u mych spotu by to bylo zbytecne).
    private var addedBy: String? {
        guard !spot.isCommunity, spot.isAddedByOther(myID: CloudSync.shared.myID) else { return nil }
        return spot.addedByName.isEmpty ? String(localized: "Someone from your crew") : spot.addedByName
    }

    @ViewBuilder
    private var details: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !spot.note.isEmpty {
                Text(translation.text(spot.note))
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if spot.type.isPark {
                parkRows
            } else {
                InfoRow(systemImage: "hand.raised.fill", title: "Bust", tint: spot.bust.color) {
                    Text(spot.bust.name)
                        .foregroundStyle(spot.bust == .unknown ? .secondary : .primary)
                }
            }
            InfoRow(systemImage: "clock.fill", title: "Best time", tint: .secondary) {
                if spot.hasBestTime {
                    VStack(alignment: .leading, spacing: 6) {
                        if !spot.bestTimeTags.isEmpty {
                            FlowLayout(spacing: 6) {
                                ForEach(spot.bestTimeTags) { BestTimeChip(tag: $0, isOn: true) }
                            }
                        }
                        if !spot.bestTime.isEmpty {
                            Text(translation.text(spot.bestTime))
                        }
                    }
                } else {
                    Text("Unknown")
                        .foregroundStyle(.secondary)
                }
            }
            if let addedBy {
                InfoRow(systemImage: "person.fill", title: "Added by", tint: .secondary) {
                    Text(addedBy)
                }
            }
            if !spot.importSource.isEmpty {
                InfoRow(systemImage: "square.and.arrow.down.fill", title: "Imported", tint: .secondary) {
                    Text(importLine)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

// MARK: - Skatepark a pumptrack (od 2026-12-05)

extension SpotCard {
    /// Udaje o parku: kryty / venku, zdarma / placene, oteviraci doba, web, adresa. Co neni vyplnene, neni videt
    /// (krome krytu a vstupu, tam "Nevime", at je jasne, ze to jde doplnit).
    @ViewBuilder
    var parkRows: some View {
        let park = spot.park
        InfoRow(systemImage: "house.fill", title: "Indoor or outdoor", tint: .secondary) {
            Text(park.cover?.name ?? String(localized: "Unknown"))
                .foregroundStyle(park.cover == nil ? .secondary : .primary)
        }
        InfoRow(systemImage: "creditcard.fill", title: "Free or paid", tint: .secondary) {
            Text(park.fee?.name ?? String(localized: "Unknown"))
                .foregroundStyle(park.fee == nil ? .secondary : .primary)
        }
        if !park.hours.isEmpty {
            InfoRow(systemImage: "clock.badge.checkmark.fill", title: "Opening hours", tint: .secondary) {
                Text(park.hours)
            }
        }
        if let url = park.websiteURL {
            InfoRow(systemImage: "globe", title: "Website", tint: .secondary) {
                Link(park.website, destination: url)
                    .lineLimit(1)
            }
        }
        if !park.address.isEmpty {
            InfoRow(systemImage: "signpost.right.fill", title: "Address", tint: .secondary) {
                Text(park.address)
                    .textSelection(.enabled)
            }
        }
        if park.source == .osm {
            OSMCredit()
        }
    }
}

// MARK: - Casti karty

/// Hlavicka spotu bez fotky: barevny pruh s ikonkou typu a tlacitkem na pridani fotky.
private struct NoPhotoHeader: View {
    let type: SpotType
    let isSaving: Bool
    var onAdd: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Image(type.iconName)
                .resizable()
                .scaledToFit()
                .frame(width: 58, height: 68)
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            Button(action: onAdd) {
                HStack(spacing: 6) {
                    if isSaving {
                        ProgressView().controlSize(.small)
                    } else {
                        Image(systemName: "camera.fill")
                    }
                    Text("Add a photo")
                }
                .font(.subheadline.weight(.bold))
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(.background, in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
        }
        .padding(.horizontal, 20)
        .frame(height: 104)
        .frame(maxWidth: .infinity)
        .background(type.color.opacity(0.16), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

private struct ActionLabel: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isProminent = false

    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .frame(height: 24)
            Text(title)
                .font(.footnote.weight(.bold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .foregroundStyle(isProminent ? Color.white : Color.accentColor)
        .background(
            isProminent ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(Color(uiColor: .secondarySystemFill)),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .contentShape(Rectangle())
    }
}

private struct InfoRow<Value: View>: View {
    let systemImage: String
    let title: LocalizedStringKey
    let tint: Color
    @ViewBuilder var value: Value

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: systemImage)
                .foregroundStyle(tint)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                value
                    .font(.body.weight(.medium))
            }
        }
    }
}

/// Stitek hlavni kategorie (Pumptrack, Street spot) pred typem: sedy, at se neplete s barvou typu.
struct GroupChip: View {
    let group: SpotGroup

    var body: some View {
        Text(group.singularName)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
    }
}

/// Stitek typu. Hlavni typ je syty, dalsi typy jemnejsi.
struct TypeChip: View {
    let type: SpotType
    var isMain = true

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(type.color)
                .frame(width: 10, height: 10)
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
            Text(type.name)
                .font(.subheadline.weight(isMain ? .bold : .semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(type.color.opacity(isMain ? 0.2 : 0.09), in: Capsule())
    }
}

/// Jednoduche skladani stitku do radku, ktere se zalomi, kdyz se nevejdou.
struct FlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews: subviews)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(width: bounds.width, subviews: subviews) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Row] {
        var rows: [Row] = []
        var row = Row()
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let needed = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            if needed > width, !row.indices.isEmpty {
                rows.append(row)
                row = Row()
            }
            row.width = row.indices.isEmpty ? size.width : row.width + spacing + size.width
            row.height = max(row.height, size.height)
            row.indices.append(index)
        }
        if !row.indices.isEmpty { rows.append(row) }
        return rows
    }
}

// MARK: - Navigace a sdileni

enum Navigation {
    static func openAppleMaps(_ spot: Spot) {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: spot.coordinate))
        item.name = spot.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
    }

    /// Google Maps pres verejny odkaz (bez SDK): kdyz je appka Google Maps v telefonu, otevre se v ni, jinak v prohlizeci.
    static func openGoogleMaps(_ spot: Spot) {
        var parts = URLComponents(string: "https://www.google.com/maps/dir/")!
        parts.queryItems = [
            URLQueryItem(name: "api", value: "1"),
            URLQueryItem(name: "destination", value: coordinateText(spot)),
        ]
        if let url = parts.url { UIApplication.shared.open(url) }
    }

    /// Nazev, typ a odkaz do Spotru (`SpotLink`, od verze 1.1, driv odkaz do Apple Map).
    @MainActor static func shareText(_ spot: Spot) -> String {
        "\(spot.name) (\(spot.type.name))\n\(SpotLink.pageURL(spot.linkTarget).absoluteString)"
    }

    private static func coordinateText(_ spot: Spot) -> String {
        String(format: "%.6f,%.6f", spot.latitude, spot.longitude)
    }
}
