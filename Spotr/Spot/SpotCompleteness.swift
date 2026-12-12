import SwiftUI

/// Kolik je u spotu vyplneno. Krystof (build 15): "Neuplny spot prostě nepridas."
/// Od 2026-12-02 je povinne jen fotka, nazev a typ (od 2026-12-05 se pocita i fotka z importu). Bonus: popis a nejlepsi doba.
/// Vyhazovani se nepocita: vychozi "Nevim" staci jako vyplneno (Krystof), takze nikdy nechybi.
/// Spot bez povinnych je rozpracovany: jen muj, neverejny, po doplneni se sam zverejni (`autoPublish`).
/// Body +5 za "uplne vyplneny" spot plati za vsech 5 (povinne + oba bonusy).
/// Poradi polozek je stejne jako poradi poli ve formulari: fotka, nazev, typ, popis, nejlepsi doba.
struct SpotCompleteness {
    struct Item: Identifiable {
        let id: String
        let isFilled: Bool
        /// Povinne pro hotovy spot. Ostatni jsou bonus.
        var isRequired = true

        /// Co chybi, malym pismenem do vety "Chybi: fotka, nazev". Preklad az pri cteni: mapa se tisicem
        /// spotu se pta jen na `isReady` a hledani prekladu ji brzdilo (2026-12-07).
        var label: String {
            switch id {
            case "photo": String(localized: "photo")
            case "name": String(localized: "name")
            case "type": String(localized: "type")
            case "description": String(localized: "description")
            default: String(localized: "best time")
            }
        }
    }

    let items: [Item]

    /// Fotka = jakakoli fotka u spotu, od 2026-12-05 i fotka z importovane mapy (Krystof).
    init(spot: Spot) {
        self.init(
            hasType: true,
            name: spot.name,
            hasPhoto: spot.hasSpotPhoto,
            note: spot.note,
            hasBestTime: spot.hasBestTime
        )
    }

    /// Pro spot, ktery se teprve pridava (jeste neni v databazi).
    init(hasType: Bool, name: String, hasPhoto: Bool, note: String, hasBestTime: Bool) {
        items = [
            Item(id: "photo", isFilled: hasPhoto),
            Item(id: "name", isFilled: !name.trimmingCharacters(in: .whitespaces).isEmpty),
            Item(id: "type", isFilled: hasType),
            Item(id: "description", isFilled: !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, isRequired: false),
            Item(id: "bestTime", isFilled: hasBestTime, isRequired: false),
        ]
    }

    var filled: Int { items.filter(\.isFilled).count }
    var total: Int { items.count }
    /// Vsech 5 (povinne i bonus): body za uplne vyplneny spot.
    var isComplete: Bool { filled == total }
    var missing: [String] { items.filter { !$0.isFilled }.map(\.label) }

    var required: [Item] { items.filter(\.isRequired) }
    var bonus: [Item] { items.filter { !$0.isRequired } }
    /// Hotovy spot: vsechno povinne. Jinak je rozpracovany.
    var isReady: Bool { required.allSatisfy(\.isFilled) }
    /// Jde ulozit novy spot? S `withoutPhoto` muze fotka chybet (spot ze sdileneho odkazu jen pro me, od verze 1.2).
    func canSave(withoutPhoto: Bool) -> Bool {
        required.allSatisfy { $0.isFilled || (withoutPhoto && $0.id == "photo") }
    }

    /// Hotovy spot bez sestaveni vsech polozek (pro tisice pinu na mape). Musi sedet s `isReady`.
    static func isReady(name: String, hasPhoto: Bool) -> Bool {
        hasPhoto && !name.trimmingCharacters(in: .whitespaces).isEmpty
    }
    var missingRequired: [String] { required.filter { !$0.isFilled }.map(\.label) }
    var missingBonus: [String] { bonus.filter { !$0.isFilled }.map(\.label) }
    var bonusFilled: Int { bonus.filter(\.isFilled).count }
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
                if !state.isReady {
                    // Rozpracovany spot: co doplnit a co se pak stane.
                    Label("Work in progress", systemImage: "pencil.circle.fill")
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(.secondary)
                    Text(spot.sharesWhenReady
                         ? "Only you see it. Once it's filled in, it goes public on its own."
                         : "Only you see it until it's filled in.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                CompletenessMeter(state: state)
                Button(action: addMore) {
                    Label(state.isReady ? "Add more info" : "Fill in the spot", systemImage: "square.and.pencil")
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
