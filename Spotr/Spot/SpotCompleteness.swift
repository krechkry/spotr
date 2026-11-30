import SwiftUI

/// Kolik je u spotu vyplneno. Cil: zadne polovicate zapisy, lidi maji doplnit co nejvic.
/// Typ a nazev ma spot vzdycky, dal se pocita fotka, popis, vyhazovani a nejlepsi doba.
/// Pozdeji pribude povrch, kryty a osvetleny (roadmap).
struct SpotCompleteness {
    struct Item: Identifiable {
        let id: String
        /// Co chybi, malym pismenem do vety "Chybi: fotka, popis".
        let label: String
        let isFilled: Bool
    }

    let items: [Item]

    init(spot: Spot) {
        self.init(
            hasType: true,
            name: spot.name,
            hasPhoto: !spot.photoIDs.isEmpty || !spot.pendingPhotoURLs.isEmpty,
            note: spot.note,
            bust: spot.bust,
            bestTime: spot.bestTime
        )
    }

    /// Pro spot, ktery se teprve pridava (jeste neni v databazi).
    init(hasType: Bool, name: String, hasPhoto: Bool, note: String, bust: BustLevel, bestTime: String) {
        items = [
            Item(id: "type", label: String(localized: "type"), isFilled: hasType),
            Item(id: "name", label: String(localized: "name"), isFilled: !name.trimmingCharacters(in: .whitespaces).isEmpty),
            Item(id: "photo", label: String(localized: "photo"), isFilled: hasPhoto),
            Item(id: "description", label: String(localized: "description"), isFilled: !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty),
            Item(id: "bust", label: String(localized: "bust"), isFilled: bust != .unknown),
            Item(id: "bestTime", label: String(localized: "best time"), isFilled: !bestTime.trimmingCharacters(in: .whitespaces).isEmpty),
        ]
    }

    var filled: Int { items.filter(\.isFilled).count }
    var total: Int { items.count }
    var isComplete: Bool { filled == total }
    var missing: [String] { items.filter { !$0.isFilled }.map(\.label) }
}

/// Ukazatel vyplneni na karte spotu a tlacitko "Pridat vic informaci" (otevre upravu).
/// U ukazkovych a uplne vyplnenych spotu neni videt. Novy spot se vyplnuje uz pri pridavani,
/// tady se to hodi hlavne u importovanych spotu.
struct CompletenessPrompt: View {
    let spot: Spot
    var addMore: () -> Void

    var body: some View {
        let state = SpotCompleteness(spot: spot)
        if !spot.isSample && !state.isComplete {
            VStack(alignment: .leading, spacing: 10) {
                CompletenessMeter(state: state)
                Button(action: addMore) {
                    Label("Add more info", systemImage: "square.and.pencil")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            .accessibilityElement(children: .contain)
        }
    }
}
