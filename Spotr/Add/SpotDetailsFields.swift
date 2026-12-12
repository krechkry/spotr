import SwiftUI

/// Podrobnosti noveho spotu, ktere se vyplnuji rovnou pri pridavani (jako v uprave spotu):
/// dalsi typy, popis, vyhazovani a nejlepsi doba. Nic z toho neni povinne, ale formular k tomu vede.
/// Vychozi hodnoty jen pro nove spoty z appky: vyhazovani "Nevim", nejlepsi doba "Pres den"
/// (`BestTimeTag.newSpotDefault`). Stare spoty a import je nedostanou.
struct SpotDetails: Equatable {
    var type: SpotType?
    var extraTypes: [SpotType] = []
    var note = ""
    var bust: BustLevel = .unknown
    var bestTime = ""
    var bestTimeTags: [BestTimeTag] = BestTimeTag.newSpotDefault

    /// Udaje o skateparku a pumptracku (od 2026-12-05), jen u parku.
    var park = ParkInfo()

    /// Vybere hlavni typ. Dalsi typy zustanou jen ze stejne hlavni kategorie (skatepark s railem ne).
    mutating func setType(_ newType: SpotType) {
        type = newType
        let allowed = SpotGroup.extraChoices(for: newType)
        extraTypes.removeAll { !allowed.contains($0) }
    }

    var isPark: Bool { type?.isPark ?? false }

    /// Zapise podrobnosti do noveho spotu (hlavni typ a nazev uz spot ma).
    func apply(to spot: Spot) {
        spot.extraTypes = extraTypes.filter { $0 != spot.type }
        // U parku se vyhazovani nepise a udaje o parku ano, u street spotu naopak.
        spot.park = spot.type.isPark ? park : ParkInfo()
        spot.note = TextLimits.clean(note.trimmingCharacters(in: .whitespacesAndNewlines), .spotNote)
        spot.bust = spot.type.isPark ? .unknown : bust
        spot.bestTime = TextLimits.clean(bestTime.trimmingCharacters(in: .whitespacesAndNewlines), .bestTime)
        spot.bestTimeTags = bestTimeTags
    }

    /// Kolik je vyplneno (nazev se doplni sam, kdyz ho nikdo nenapise).
    func completeness(hasPhoto: Bool) -> SpotCompleteness {
        SpotCompleteness(hasType: type != nil, name: "-", hasPhoto: hasPhoto, note: note,
                         hasBestTime: !bestTimeTags.isEmpty || !bestTime.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
}

/// Dalsi typy, popis, vyhazovani a nejlepsi doba pod sebou (poradi od 2026-12-02: fotka, nazev, typ,
/// dalsi typy, popis, vyhazovani, nejlepsi doba, street knowledge). Pouziva se pri pridani jednoho spotu
/// (`PinPlacer`) i u kazdeho spotu pri pridani vic fotek (`BatchAddView`).
struct SpotDetailsFields: View {
    @Binding var details: SpotDetails
    /// Pise se do nektereho pole (kvuli zmenseni fotky a posunu formulare).
    @Binding var isTyping: Bool

    @FocusState private var focus: Field?
    enum Field: Hashable { case note, bestTime, hours, website, address }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if !SpotGroup.extraChoices(for: details.type).isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    FieldTitle(title: "More types", systemImage: "square.grid.2x2.fill")
                    ExtraTypesChips(mainType: details.type, selection: $details.extraTypes)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Description", systemImage: "text.alignleft", isOptional: true)
                TextField("What's there, what to watch out for", text: $details.note, axis: .vertical)
                    .lineLimit(2...6)
                    .focused($focus, equals: .note)
                    .limitedText($details.note, .spotNote)
                    .modifier(FieldBox())
                    .id(Field.note)
            }
            if details.isPark {
                // Skatepark a pumptrack: misto vyhazovani udaje o parku (vse nepovinne).
                ParkFields(park: $details.park, focus: $focus, hoursField: .hours, websiteField: .website, addressField: .address)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    FieldTitle(title: "Bust", systemImage: "exclamationmark.shield.fill")
                    Picker("Bust", selection: $details.bust) {
                        ForEach(BustLevel.allCases) { level in
                            Text(level.shortName).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Best time", systemImage: "clock.fill", isOptional: true)
                BestTimePicker(tags: $details.bestTimeTags, text: $details.bestTime, boxed: true)
                    .focused($focus, equals: .bestTime)
                    .id(Field.bestTime)
            }
        }
        .onChange(of: focus) { _, value in isTyping = value != nil }
    }
}

/// Maly sedy nadpis skupiny typu ve vyberu typu (Skatepark a pumptrack).
struct TypeGroupCaption: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.caption.weight(.heavy))
            .foregroundStyle(.secondary)
            .padding(.top, 4)
    }
}

/// Cast vyberu typu: nadpis (nebo zadny) a typy pod nim.
struct TypePickerSection: Identifiable {
    let id: Int
    let title: String?
    let types: [SpotType]
    /// Kolik dlazdic vedle sebe. Parky jsou jen tri a "Skate/bikepark" se do uzke dlazdice nevejde.
    var columns = 7
}

extension SpotGroup {
    /// Vyber typu pri pridani: napred street spoty (bez nadpisu), pod nimi parky s nadpisem.
    static var pickerSections: [TypePickerSection] {
        [TypePickerSection(id: 0, title: nil, types: SpotGroup.street.types),
         TypePickerSection(id: 1, title: String(localized: "Skate/bikepark and pumptrack"),
                           types: SpotGroup.skatepark.types + SpotGroup.pumptrack.types, columns: 3)]
    }
}

/// Nadpis pole ve formulari pridani spotu. Nepovinne pole ma za nadpisem sede "nepovinne".
struct FieldTitle: View {
    let title: LocalizedStringKey
    let systemImage: String
    var isOptional = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(.primary)
            if isOptional {
                Text("optional")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
    }
}

/// Street knowledge pri pridani noveho spotu (posledni, nepovinna sekce). Spot jeste neexistuje,
/// zapisy se drzi tady a do databaze se vlozi az po ulozeni spotu (`KnowledgeDraft.insert`).
struct NewSpotKnowledgeFields: View {
    @Binding var drafts: [KnowledgeDraft]
    @State private var editing: KnowledgeDraftRequest?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldTitle(title: "Street knowledge", systemImage: "flame.fill", isOptional: true)
            if drafts.isEmpty {
                Text("Tricks already done here (ABD) and video parts filmed at this spot.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(drafts) { draft in
                HStack(spacing: 8) {
                    Button {
                        editing = KnowledgeDraftRequest(draft: draft)
                    } label: {
                        HStack(spacing: 8) {
                            SportIcon(sport: draft.sport, size: 20)
                                .foregroundStyle(.secondary)
                                .frame(width: 24)
                            Text(draft.label)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button {
                        withAnimation(.snappy(duration: 0.2)) { drafts.removeAll { $0.id == draft.id } }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Remove")
                }
                .modifier(FieldBox())
            }
            Button {
                editing = KnowledgeDraftRequest(draft: nil)
            } label: {
                Label("Add ABD or video part", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Color.accentColor)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .sheet(item: $editing) { request in
            KnowledgeEditor(draft: request.draft) { value in
                if let index = drafts.firstIndex(where: { $0.id == value.id }) {
                    drafts[index] = value
                } else {
                    drafts.append(value)
                }
            }
        }
    }
}

/// Ktery zapis k novemu spotu se upravuje (nil = novy).
private struct KnowledgeDraftRequest: Identifiable {
    let id = UUID()
    let draft: KnowledgeDraft?
}

/// Sede pozadi textoveho pole (formular neni systemovy Form).
struct FieldBox: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color(uiColor: .secondarySystemFill).opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

/// Dalsi typy jako cipy s ikonkou (hlavni typ v nabidce neni). Tuk zapne / vypne.
struct ExtraTypesChips: View {
    let mainType: SpotType?
    @Binding var selection: [SpotType]

    var body: some View {
        FlowLayout(spacing: 6) {
            ForEach(SpotGroup.extraChoices(for: mainType)) { type in
                let isOn = selection.contains(type)
                Button {
                    toggle(type)
                } label: {
                    HStack(spacing: 4) {
                        Image(type.iconName)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 18, height: 21)
                        Text(type.shortName)
                            .font(.footnote.weight(.bold))
                    }
                    .padding(.leading, 6)
                    .padding(.trailing, 10)
                    .padding(.vertical, 5)
                    .foregroundStyle(isOn ? Color.primary : Color.secondary)
                    .background(
                        isOn ? AnyShapeStyle(type.color.opacity(0.2)) : AnyShapeStyle(Color(uiColor: .secondarySystemFill).opacity(0.6)),
                        in: Capsule()
                    )
                    .overlay(Capsule().strokeBorder(isOn ? type.color : .clear, lineWidth: 2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(type.name)
                .accessibilityAddTraits(isOn ? .isSelected : [])
            }
        }
        .sensoryFeedback(.selection, trigger: selection)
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

/// "Vyplneno 3 z 6" s prouzkem a tim, co chybi. Na karte spotu, v uprave i pri pridavani.
struct CompletenessMeter: View {
    let state: SpotCompleteness
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 6 : 10) {
            HStack {
                Text(title)
                    .font(compact ? .footnote.weight(.heavy) : .subheadline.weight(.heavy))
                Spacer()
                if state.isReady {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(Color.accentColor)
                }
            }
            HStack(spacing: 4) {
                // Povinne plne, bonus za mezerou a uzsi.
                ForEach(state.required) { item in
                    Capsule()
                        .fill(item.isFilled ? Color.accentColor : Color(uiColor: .tertiarySystemFill))
                        .frame(height: compact ? 5 : 6)
                }
                Spacer().frame(width: 6)
                ForEach(state.bonus) { item in
                    Capsule()
                        .fill(item.isFilled ? Color.accentColor.opacity(0.55) : Color(uiColor: .tertiarySystemFill))
                        .frame(width: compact ? 22 : 28, height: compact ? 5 : 6)
                }
            }
            .accessibilityHidden(true)
            if !state.isReady {
                Text("Still needed: \(state.missingRequired.joined(separator: ", "))")
                    .font(compact ? .caption.weight(.semibold) : .footnote.weight(.semibold))
                    .foregroundStyle(.orange)
            } else if !state.missingBonus.isEmpty {
                Text("Bonus: \(state.missingBonus.joined(separator: ", "))")
                    .font(compact ? .caption : .footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .animation(.snappy(duration: 0.2), value: state.filled)
    }

    /// "Hotovo", "Hotovo, bonus 1 z 2", nebo "Jeste 2 veci".
    private var title: String {
        guard state.isReady else {
            return String(localized: "\(state.required.filter(\.isFilled).count) of \(state.required.count) filled in")
        }
        if state.bonusFilled == 0 { return String(localized: "Ready") }
        return String(localized: "Ready, bonus \(state.bonusFilled) of \(state.bonus.count)")
    }
}
