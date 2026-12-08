import SwiftUI
import SwiftData

/// Street knowledge na karte spotu: ABD a video party rozdelene podle sportu, muj sport napred.
/// Tuk na video ho otevre na spravnem case. U verejneho spotu (i ciziho) je vidi a pridava kazdy,
/// upravit a smazat jde jen svoje, autor spotu cizi zapis odstrani, ostatni ho nahlasi.
struct KnowledgeSection: View {
    let spot: Spot
    @Environment(\.modelContext) private var context
    @Query private var allItems: [SpotKnowledge]
    @State private var editing: KnowledgeEditRequest?
    @State private var reporting: SpotKnowledge?
    @State private var confirmRemove: SpotKnowledge?
    @State private var showRules = false

    private var community: Community { Community.shared }
    /// Bez skrytych (nahlasenych, odstranenych, od zablokovanych).
    private var items: [SpotKnowledge] { allItems.filter { !community.isHidden($0) } }

    init(spot: Spot) {
        self.spot = spot
        let id = spot.id
        _allItems = Query(filter: #Predicate<SpotKnowledge> { $0.spotID == id })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: "flame.fill")
                    .foregroundStyle(.orange)
                    .frame(width: 22)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Street knowledge")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    if items.isEmpty {
                        Text("Tricks already done here (ABD) and video parts filmed at this spot.")
                            .font(.body.weight(.medium))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            ForEach(KnowledgeOrder.groups(items, mySports: CloudSync.shared.sports), id: \.0) { sport, list in
                VStack(alignment: .leading, spacing: 8) {
                    SportHeader(sport: sport)
                    ForEach(list) { item in
                        HStack(alignment: .top, spacing: 6) {
                            KnowledgeRow(item: item)
                            // Muj zapis jde upravit a smazat i bez podrzeni prstu (od 1.0.1).
                            if KnowledgeActions.canModify(item, spot: spot) {
                                Button {
                                    editing = KnowledgeEditRequest(item: item)
                                } label: {
                                    Image(systemName: "pencil.circle.fill")
                                        .font(.system(size: 22))
                                        .symbolRenderingMode(.hierarchical)
                                        .foregroundStyle(Color.accentColor)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text("Edit"))
                            }
                        }
                        .contextMenu { menu(for: item) }
                    }
                }
                .padding(.leading, 34)
            }
            Button {
                add()
            } label: {
                Label("Add ABD or video part", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .frame(height: 42)
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Color.accentColor)
            if spot.isPublic {
                Text(spot.isCommunity
                     ? "Everyone sees street knowledge at community spots. You can edit and delete only yours, hold someone else's to report it."
                     : "This spot is shared, so everyone sees its street knowledge and riders can add theirs. Hold someone else's to remove it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .sheet(item: $editing) { request in
            KnowledgeEditor(spot: spot, item: request.item)
        }
        .sheet(item: $reporting) { item in
            ReportSheet(spot: spot, knowledge: item)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showRules) {
            CommunityRulesSheet {
                showRules = false
                editing = KnowledgeEditRequest(item: nil)
            }
        }
        .confirmationDialog("Remove from your spot?", isPresented: Binding(get: { confirmRemove != nil }, set: { if !$0 { confirmRemove = nil } }), titleVisibility: .visible, presenting: confirmRemove) { item in
            Button("Remove", role: .destructive) { community.removeKnowledge(item, at: spot) }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("Nobody will see it at your spot anymore.")
        }
        .task(id: spot.id) {
            if spot.isPublic { await community.loadKnowledge(for: spot) }
        }
    }

    /// Pridat zapis. U ciziho verejneho spotu je to prispevek do komunity: iCloud a pravidla napred.
    private func add() {
        if spot.isCommunity {
            guard community.canContribute else {
                community.notice = String(localized: "Sign in to iCloud to add street knowledge to community spots.")
                return
            }
            if !community.rulesAccepted { showRules = true; return }
        }
        editing = KnowledgeEditRequest(item: nil)
    }

    @ViewBuilder
    private func menu(for item: SpotKnowledge) -> some View {
        if let url = item.videoURL {
            Link(destination: url) { Label("Open the video", systemImage: "play.fill") }
        }
        if KnowledgeActions.canModify(item, spot: spot) {
            Button { editing = KnowledgeEditRequest(item: item) } label: { Label("Edit", systemImage: "pencil") }
            Button(role: .destructive) { KnowledgeActions.delete(item, spot: spot, in: context) } label: { Label("Delete", systemImage: "trash") }
        } else if spot.isPublic && item.zone == .community {
            if community.canRemoveAsOwner(item, at: spot) {
                Button(role: .destructive) { confirmRemove = item } label: { Label("Remove from my spot", systemImage: "eye.slash") }
            }
            Button { reporting = item } label: { Label("Report", systemImage: "flag") }
            if community.isModerator {
                Button(role: .destructive) {
                    Task { _ = await community.moderate(targetID: item.id.uuidString, kind: "knowledge", spotID: spot.id.uuidString, targetUserID: item.authorID, action: .remove) }
                } label: { Label("Take down (moderator)", systemImage: "shield.slash") }
            }
        }
    }
}

struct KnowledgeEditRequest: Identifiable {
    let id = UUID()
    let item: SpotKnowledge?
}

/// Nadpis sportu ve street knowledge.
private struct SportHeader: View {
    let sport: Sport

    var body: some View {
        HStack(spacing: 6) {
            SportIcon(sport: sport, size: 20)
            Text(sport.name)
                .font(.subheadline.weight(.heavy))
            if CloudSync.shared.sports.first == sport {
                Text("your sport")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Jeden zapis: ABD (trik, kdo, kdy) nebo video part (nazev, web, cas). Video jde otevrit tukem.
struct KnowledgeRow: View {
    let item: SpotKnowledge
    @Environment(\.openURL) private var openURL
    /// Preklad z karty spotu (jen na karte, jinde nil).
    @Environment(SpotTranslation.self) private var translation: SpotTranslation?

    var body: some View {
        if let url = item.videoURL {
            Button { openURL(url) } label: { content }
                .buttonStyle(.plain)
                .accessibilityHint(Text("Opens the video"))
        } else {
            content
        }
    }

    private var content: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: item.kind == .abd ? "checkmark.seal.fill" : "play.rectangle.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(item.kind == .abd ? Color.orange : Color.red)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    if item.kind == .abd {
                        Text("ABD")
                            .font(.caption2.weight(.heavy))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .foregroundStyle(.white)
                            .background(Color.orange, in: Capsule())
                    }
                    Text(translation?.text(item.title) ?? item.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .multilineTextAlignment(.leading)
                }
                let detail = KnowledgeActions.detail(item)
                if !detail.isEmpty {
                    Text(detail)
                        .font(.footnote)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            if item.videoURL != nil {
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
    }
}

/// Street knowledge v uprave spotu: seznam zapisu (tuk = upravit) a pridani.
/// Okno upravy zapisu otevira cela uprava spotu (`SpotEditor`), ne radky formulare: `.sheet` na radcich
/// uvnitr `Form` se rozdal kazdemu radku zvlast a okno se neotevrelo nebo zavrelo celou upravu (Krystof 2026-12-08).
struct KnowledgeEditorRows: View {
    let spot: Spot
    @Binding var editing: KnowledgeEditRequest?
    @Environment(\.modelContext) private var context
    @Query private var items: [SpotKnowledge]

    init(spot: Spot, editing: Binding<KnowledgeEditRequest?>) {
        self.spot = spot
        _editing = editing
        let id = spot.id
        _items = Query(filter: #Predicate<SpotKnowledge> { $0.spotID == id })
    }

    var body: some View {
        ForEach(KnowledgeOrder.groups(items.filter { !Community.shared.isHidden($0) }, mySports: CloudSync.shared.sports).flatMap(\.1)) { item in
            let canModify = KnowledgeActions.canModify(item, spot: spot)
            Button {
                if canModify { editing = KnowledgeEditRequest(item: item) }
            } label: {
                HStack(spacing: 8) {
                    SportIcon(sport: item.sport, size: 22)
                        .foregroundStyle(.secondary)
                        .frame(width: 26)
                    KnowledgeRowLabel(item: item)
                    Spacer(minLength: 0)
                    if canModify {
                        Image(systemName: "pencil")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .swipeActions {
                if canModify {
                    Button("Delete", role: .destructive) { KnowledgeActions.delete(item, spot: spot, in: context) }
                }
            }
        }
        Button {
            editing = KnowledgeEditRequest(item: nil)
        } label: {
            Label("Add ABD or video part", systemImage: "plus.circle.fill")
        }
    }
}

private struct KnowledgeRowLabel: View {
    let item: SpotKnowledge

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text((item.kind == .abd ? "ABD: " : "") + item.title)
                .foregroundStyle(Color.primary)
                .lineLimit(1)
            let detail = KnowledgeActions.detail(item)
            if !detail.isEmpty {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Color(uiColor: .secondaryLabel))
                    .lineLimit(1)
            }
        }
    }
}

@MainActor
enum KnowledgeActions {
    /// Upravit a smazat muze autor zapisu. U mych soukromych a crew spotu i majitel spotu, ve verejne
    /// databazi ale jen autor (cizi zapis autor spotu jen odstrani, `Community.removeKnowledge`).
    static func canModify(_ item: SpotKnowledge, spot: Spot) -> Bool {
        let me = CloudSync.shared.authorID
        if item.authorID.isEmpty || item.authorID == "me" || item.authorID == me { return true }
        if item.zone == .community { return false }
        return !spot.isCommunity && !spot.isAddedByOther(myID: CloudSync.shared.myID)
    }

    /// Muj zapis (neprekladat).
    static func isMine(_ item: SpotKnowledge) -> Bool {
        let me = CloudSync.shared.authorID
        return item.authorID.isEmpty || item.authorID == "me" || item.authorID == me
    }

    /// Smaze zapis. Muj zapis ve verejne databazi se smaze i tam (u verejneho spotu hned, ne az pri dalsim
    /// kole zverejnovani, at se pri dalsim stazeni karty nevrati).
    static func delete(_ item: SpotKnowledge, spot: Spot?, in context: ModelContext) {
        let id = item.id
        let wasPublic = (spot?.isPublic ?? false) || item.zone == .community
        let mine = isMine(item) || item.authorID == Community.shared.myID
        context.delete(item)
        try? context.save()
        if wasPublic && mine { Community.shared.deletePublicKnowledge(id) }
    }

    /// Druhy radek: "Honza, 2019" u ABD, "YouTube, od 1:23, Honza" u videa, plus kdo zapis pridal (crew).
    static func detail(_ item: SpotKnowledge) -> String {
        var parts: [String] = []
        switch item.kind {
        case .abd:
            if !item.rider.isEmpty { parts.append(item.rider) }
            if !item.when.isEmpty { parts.append(item.when) }
        case .video:
            if let link = VideoLink.parse(item.url) { parts.append(link.siteName) }
            if item.seconds > 0 { parts.append(String(localized: "from \(VideoTime.format(item.seconds))")) }
            if !item.rider.isEmpty { parts.append(item.rider) }
            if !item.when.isEmpty { parts.append(item.when) }
        }
        let me = CloudSync.shared.authorID
        if !item.authorID.isEmpty, item.authorID != "me", item.authorID != me, !item.authorName.isEmpty {
            parts.append(String(localized: "added by \(item.authorName)"))
        }
        return parts.joined(separator: ", ")
    }
}

/// Zapis street knowledge k spotu, ktery se teprve pridava (spot jeste neexistuje).
/// Drzi se ve formulari pridani a do databaze se vlozi az po ulozeni spotu (`insert`).
struct KnowledgeDraft: Identifiable, Equatable {
    var id = UUID()
    var kind: KnowledgeKind
    var sport: Sport
    var title: String
    var rider: String
    var when: String
    var url: String
    var seconds: Int

    /// Popisek do seznamu ve formulari ("ABD: trik" / nazev videa).
    var label: String { (kind == .abd ? "ABD: " : "") + title }

    /// Vlozi zapis k ulozenemu spotu (do jeho zony, takze po volbe crew uz do zony crew).
    @MainActor
    func insert(for spot: Spot, in context: ModelContext) {
        let item = SpotKnowledge(spotID: spot.id, kind: kind, sport: sport, zone: spot.zone)
        item.authorID = CloudSync.shared.authorID
        item.authorName = CloudSync.shared.nickname
        item.title = title
        item.rider = rider
        item.when = when
        item.url = url
        item.seconds = seconds
        context.insert(item)
    }
}

/// Novy zapis nebo uprava: ABD (trik, jezdec, kdy) nebo video part (nazev, odkaz, cas), vzdy se sportem.
/// Bez spotu (`spot == nil`) je to zapis k pridavanemu spotu: vrati se jako `KnowledgeDraft` pres `onDraft`.
struct KnowledgeEditor: View {
    let spot: Spot?
    let item: SpotKnowledge?
    /// Pridavani noveho spotu: hotovy zapis se vrati sem, do databaze se zatim nic nezapisuje.
    var onDraft: ((KnowledgeDraft) -> Void)? = nil
    /// Zapis k novemu spotu, ktery se upravuje.
    private let editingDraft: KnowledgeDraft?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var kind: KnowledgeKind
    @State private var sport: Sport
    @State private var title: String
    @State private var rider: String
    @State private var when: String
    @State private var url: String
    @State private var time: String
    @State private var anonymous: Bool
    @State private var isConfirmingDelete = false

    init(spot: Spot, item: SpotKnowledge?) {
        self.spot = spot
        self.item = item
        self.editingDraft = nil
        _kind = State(initialValue: item?.kind ?? .abd)
        _sport = State(initialValue: item?.sport ?? CloudSync.shared.sports.first ?? .bmx)
        _title = State(initialValue: item?.title ?? "")
        _rider = State(initialValue: item?.rider ?? "")
        _when = State(initialValue: item?.when ?? "")
        _url = State(initialValue: item?.url ?? "")
        _time = State(initialValue: (item?.seconds ?? 0) > 0 ? VideoTime.format(item?.seconds ?? 0) : "")
        _anonymous = State(initialValue: item?.isAnonymous ?? false)
    }

    /// Zapis k spotu, ktery se teprve pridava (novy, nebo uprava uz pridaneho `draft`).
    init(draft: KnowledgeDraft?, onDraft: @escaping (KnowledgeDraft) -> Void) {
        self.spot = nil
        self.item = nil
        self.onDraft = onDraft
        self.editingDraft = draft
        _kind = State(initialValue: draft?.kind ?? .abd)
        _sport = State(initialValue: draft?.sport ?? CloudSync.shared.sports.first ?? .bmx)
        _title = State(initialValue: draft?.title ?? "")
        _rider = State(initialValue: draft?.rider ?? "")
        _when = State(initialValue: draft?.when ?? "")
        _url = State(initialValue: draft?.url ?? "")
        _time = State(initialValue: (draft?.seconds ?? 0) > 0 ? VideoTime.format(draft?.seconds ?? 0) : "")
        _anonymous = State(initialValue: false)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Kind", selection: $kind) {
                        Text("ABD").tag(KnowledgeKind.abd)
                        Text("Video part").tag(KnowledgeKind.video)
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                } footer: {
                    Text(kind == .abd
                         ? "ABD = already been done. A trick someone has already done on this spot. Riders don't repeat each other's tricks, so this list is gold."
                         : "A video part or edit with this spot in it. Only YouTube and Vimeo, the video opens at the right moment.")
                }
                Section("Sport") {
                    SportSingleChoice(selection: $sport)
                        .padding(.vertical, 4)
                }
                if kind == .abd {
                    Section {
                        TextField("Trick, e.g. 360 tailwhip down the stairs", text: $title, axis: .vertical)
                            .limitedText($title, .knowledgeTitle)
                        TextField("Rider", text: $rider)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .limitedText($rider, .rider)
                        TextField("When: year or date, e.g. 2019", text: $when)
                            .submitLabel(.done)
                            .limitedText($when, .when)
                    } header: {
                        Text("ABD")
                    }
                } else {
                    Section {
                        TextField("Name of the part or video", text: $title, axis: .vertical)
                            .limitedText($title, .knowledgeTitle)
                        TextField("YouTube or Vimeo link", text: $url)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .submitLabel(.done)
                            .limitedText($url, .videoURL)
                        TextField("Time in the video, e.g. 1:23", text: $time)
                            .keyboardType(.numbersAndPunctuation)
                            .submitLabel(.done)
                            .limitedText($time, .videoTime)
                        TextField("Rider", text: $rider)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .limitedText($rider, .rider)
                        TextField("Year", text: $when)
                            .keyboardType(.numbersAndPunctuation)
                            .submitLabel(.done)
                            .limitedText($when, .when)
                    } header: {
                        Text("Video part")
                    } footer: {
                        if let problem = linkProblem {
                            Text(problem).foregroundStyle(.red)
                        } else if let timeProblem {
                            Text(timeProblem).foregroundStyle(.red)
                        } else if let link = VideoLink.parse(url) {
                            Text("\(link.siteName) video, opens at \(VideoTime.format(seconds ?? 0)).")
                        }
                    }
                    if let preview = VideoLink.parse(url)?.url(at: seconds ?? 0), linkProblem == nil, timeProblem == nil {
                        Section {
                            Link(destination: preview) {
                                Label("Try the link", systemImage: "play.rectangle.fill")
                            }
                        }
                    }
                }
                if let spot, spot.isCommunity {
                    Section {
                        Toggle("Add anonymously", isOn: $anonymous)
                    } footer: {
                        Text(anonymous
                             ? "Everyone sees it without your nickname."
                             : "Everyone sees it with your nickname \(CloudSync.shared.nickname).")
                    }
                } else if let spot, spot.isPublished {
                    Section {
                    } footer: {
                        Text(spot.publishedAnonymously
                             ? "This spot is shared anonymously, so is your street knowledge."
                             : "This spot is shared, everyone will see it with your nickname.")
                    }
                }
                // Smazat muj zapis (od 1.0.1, Krystof nemohl smazat spatne ABD). U verejneho spotu i z komunity.
                if let item, let spot, KnowledgeActions.canModify(item, spot: spot) {
                    Section {
                        Button(role: .destructive) {
                            isConfirmingDelete = true
                        } label: {
                            Text(item.kind == .abd ? "Delete ABD" : "Delete video part")
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .keyboardHideButton()
            .navigationTitle(item == nil && editingDraft == nil ? "Street knowledge" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.bold)
                        .disabled(!canSave)
                }
            }
            .confirmationDialog(item?.kind == .video ? "Delete this video part?" : "Delete this ABD?",
                                isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let item { KnowledgeActions.delete(item, spot: spot, in: context) }
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                if spot?.isPublic == true {
                    Text("It disappears for everyone.")
                }
            }
            .onChange(of: url) { _, value in
                // Cas z odkazu (t=1m23s) se doplni sam, kdyz jeste neni vyplneny.
                if time.isEmpty, let seconds = VideoLink.parse(value)?.seconds, seconds > 0 {
                    time = VideoTime.format(seconds)
                }
            }
        }
        .fontDesign(.rounded)
    }

    private var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }

    private var seconds: Int? {
        let raw = time.trimmingCharacters(in: .whitespaces)
        return raw.isEmpty ? 0 : VideoTime.parse(raw)
    }

    /// Hlaska k odkazu (prazdne pole se nehlasi, jen nejde ulozit).
    private var linkProblem: String? {
        guard !url.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        if case .failure(let problem) = VideoLink.check(url) { return problem.message }
        return nil
    }

    private var timeProblem: String? {
        seconds == nil ? String(localized: "Write the time as minutes:seconds, e.g. 1:23.") : nil
    }

    private var canSave: Bool {
        guard !trimmedTitle.isEmpty else { return false }
        if kind == .video { return VideoLink.parse(url) != nil && seconds != nil }
        return true
    }

    private func save() {
        let isVideo = kind == .video
        let link = isVideo ? VideoLink.parse(url) : nil
        var value = KnowledgeDraft(
            kind: kind,
            sport: sport,
            title: TextLimits.clean(trimmedTitle, .knowledgeTitle),
            rider: TextLimits.clean(rider.trimmingCharacters(in: .whitespacesAndNewlines), .rider),
            when: TextLimits.clean(when.trimmingCharacters(in: .whitespacesAndNewlines), .when),
            // Ulozit cisty odkaz bez casu, cas je zvlast.
            url: link.map { TextLimits.clean($0.url(at: 0)?.absoluteString ?? url, .videoURL) } ?? "",
            seconds: link != nil ? (seconds ?? 0) : 0
        )
        guard let spot else {
            // Novy spot: zapis zustane ve formulari pridani (uprava si necha stejne id).
            if let editingDraft { value.id = editingDraft.id }
            onDraft?(value)
            dismiss()
            return
        }
        let target: SpotKnowledge
        if let item {
            target = item
        } else {
            target = SpotKnowledge(spotID: spot.id, kind: kind, sport: sport, zone: spot.zone)
            target.authorID = CloudSync.shared.authorID
            target.authorName = CloudSync.shared.nickname
            context.insert(target)
        }
        target.kind = value.kind
        target.sport = value.sport
        target.isAnonymous = spot.isCommunity && anonymous
        target.title = value.title
        target.rider = value.rider
        target.when = value.when
        target.url = value.url
        target.seconds = value.seconds
        try? context.save()
        dismiss()
    }
}

/// Jeden sport na tuk (u zapisu street knowledge).
private struct SportSingleChoice: View {
    @Binding var selection: Sport

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(Sport.ordered(mine: CloudSync.shared.sports)) { sport in
                let isOn = selection == sport
                Button { selection = sport } label: {
                    HStack(spacing: 6) {
                        SportIcon(sport: sport, size: 22)
                        Text(sport.name)
                            .font(.subheadline.weight(.bold))
                    }
                    .fixedSize()
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .foregroundStyle(isOn ? Color.primary : Color.secondary)
                    .background(
                        isOn ? AnyShapeStyle(Color.accentColor.opacity(0.18)) : AnyShapeStyle(Color(uiColor: .secondarySystemFill).opacity(0.6)),
                        in: Capsule()
                    )
                    .overlay(Capsule().strokeBorder(isOn ? Color.accentColor : .clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
    }
}
