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
        items = [
            Item(id: "type", label: String(localized: "type"), isFilled: true),
            Item(id: "name", label: String(localized: "name"), isFilled: !spot.name.trimmingCharacters(in: .whitespaces).isEmpty),
            Item(id: "photo", label: String(localized: "photo"), isFilled: !spot.photoIDs.isEmpty || !spot.pendingPhotoURLs.isEmpty),
            Item(id: "description", label: String(localized: "description"), isFilled: !spot.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty),
            Item(id: "bust", label: String(localized: "bust"), isFilled: spot.bust != .unknown),
            Item(id: "bestTime", label: String(localized: "best time"), isFilled: !spot.bestTime.trimmingCharacters(in: .whitespaces).isEmpty),
        ]
    }

    var filled: Int { items.filter(\.isFilled).count }
    var total: Int { items.count }
    var isComplete: Bool { filled == total }
    var missing: [String] { items.filter { !$0.isFilled }.map(\.label) }
}

/// Ukazatel vyplneni na karte spotu a tlacitko "Pridat vic informaci" (otevre upravu).
/// U ukazkovych a uplne vyplnenych spotu neni videt.
struct CompletenessPrompt: View {
    let spot: Spot
    var addMore: () -> Void

    var body: some View {
        let state = SpotCompleteness(spot: spot)
        if !spot.isSample && !state.isComplete {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("\(state.filled) of \(state.total) filled in")
                        .font(.subheadline.weight(.heavy))
                    Spacer()
                }
                HStack(spacing: 4) {
                    ForEach(state.items) { item in
                        Capsule()
                            .fill(item.isFilled ? Color.accentColor : Color(uiColor: .tertiarySystemFill))
                            .frame(height: 6)
                    }
                }
                .accessibilityHidden(true)
                Text("Missing: \(state.missing.joined(separator: ", "))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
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

extension Spot {
    /// Spot pridany pred chvili v appce (ne importem): karta mu nabidne doplneni hned nahore.
    var isJustAdded: Bool {
        importSource.isEmpty && !isSample && Date().timeIntervalSince(createdAt) < 15 * 60
    }
}
