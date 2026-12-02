import SwiftUI

/// Podrobnosti noveho spotu, ktere se vyplnuji rovnou pri pridavani (jako v uprave spotu):
/// dalsi typy, popis, vyhazovani a nejlepsi doba. Nic z toho neni povinne, ale formular k tomu vede.
struct SpotDetails: Equatable {
    var type: SpotType?
    var extraTypes: [SpotType] = []
    var note = ""
    var bust: BustLevel = .unknown
    var bestTime = ""
    var bestTimeTags: [BestTimeTag] = []

    /// Zapise podrobnosti do noveho spotu (hlavni typ a nazev uz spot ma).
    func apply(to spot: Spot) {
        spot.extraTypes = extraTypes.filter { $0 != spot.type }
        spot.note = TextLimits.clean(note.trimmingCharacters(in: .whitespacesAndNewlines), .spotNote)
        spot.bust = bust
        spot.bestTime = TextLimits.clean(bestTime.trimmingCharacters(in: .whitespacesAndNewlines), .bestTime)
        spot.bestTimeTags = bestTimeTags
    }

    /// Kolik je vyplneno (nazev se doplni sam, kdyz ho nikdo nenapise).
    func completeness(hasPhoto: Bool) -> SpotCompleteness {
        SpotCompleteness(hasType: type != nil, name: "-", hasPhoto: hasPhoto, note: note, bust: bust,
                         hasBestTime: !bestTimeTags.isEmpty || !bestTime.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
}

/// Dalsi typy, popis, vyhazovani a nejlepsi doba pod sebou. Pouziva se pri pridani jednoho spotu
/// (`PinPlacer`) i u kazdeho spotu pri pridani vic fotek (`BatchAddView`).
struct SpotDetailsFields: View {
    @Binding var details: SpotDetails
    /// Pise se do nektereho pole (kvuli zmenseni fotky a posunu formulare).
    @Binding var isTyping: Bool

    @FocusState private var focus: Field?
    private enum Field: Hashable { case note, bestTime }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "More types", systemImage: "square.grid.2x2.fill")
                ExtraTypesChips(mainType: details.type, selection: $details.extraTypes)
            }
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Description", systemImage: "text.alignleft")
                TextField("What's there, what to watch out for", text: $details.note, axis: .vertical)
                    .lineLimit(2...6)
                    .focused($focus, equals: .note)
                    .limitedText($details.note, .spotNote)
                    .modifier(FieldBox())
                    .id(Field.note)
            }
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
            VStack(alignment: .leading, spacing: 8) {
                FieldTitle(title: "Best time", systemImage: "clock.fill")
                BestTimePicker(tags: $details.bestTimeTags, text: $details.bestTime, boxed: true)
                    .focused($focus, equals: .bestTime)
                    .id(Field.bestTime)
            }
        }
        .onChange(of: focus) { _, value in isTyping = value != nil }
    }
}

/// Nadpis pole ve formulari pridani spotu.
struct FieldTitle: View {
    let title: LocalizedStringKey
    let systemImage: String

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.heavy))
            .foregroundStyle(.primary)
    }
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
            ForEach(SpotType.allCases.filter { $0 != mainType }) { type in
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
