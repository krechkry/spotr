import SwiftUI

/// Na cem kdo jezdi. Ulozene jako text (`rawValue`), at pridani dalsiho sportu nerozbije stara data,
/// v iCloudu u profilu (`Profile.sports`) a u street knowledge (ABD, video party).
enum Sport: String, CaseIterable, Identifiable, Codable {
    case bmx, skate, scoot, inline, mtb

    var id: String { rawValue }

    var name: String {
        switch self {
        case .bmx: "BMX"
        case .skate: "Skate"
        case .scoot: "Scoot"
        case .inline: String(localized: "Inline")
        case .mtb: "MTB"
        }
    }

    /// Vlastni silueta (`design/generate_icons.py`, asset `sport-<id>`), kresli se jako sablona v barve textu.
    var imageName: String { "sport-\(rawValue)" }

    /// Sporty z textu (neznama id se zahodi, duplicity taky), poradi zustava.
    static func list(_ raw: [String]) -> [Sport] {
        var seen = Set<Sport>()
        return raw.compactMap(Sport.init(rawValue:)).filter { seen.insert($0).inserted }
    }

    /// Poradi sportu pro zobrazeni: moje sporty napred (hlavni prvni), pak ostatni v obvyklem poradi.
    static func ordered(mine: [Sport]) -> [Sport] {
        mine + allCases.filter { !mine.contains($0) }
    }
}

/// Ikonka sportu v dane velikosti (v bodech), barvu bere z `foregroundStyle`.
struct SportIcon: View {
    let sport: Sport
    var size: CGFloat = 20

    var body: some View {
        Image(sport.imageName)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// Vyber sportu na tuk: poradi podle tuknuti, prvni je hlavni. Tuk na vybrany sport ho odebere.
struct SportPicker: View {
    @Binding var selection: [Sport]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            FlowLayout(spacing: 8) {
                ForEach(Sport.allCases) { sport in
                    chip(sport)
                }
            }
            Text(hint)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    private var hint: String {
        selection.isEmpty
            ? String(localized: "Tap what you ride. The first one is your main one, you can add more.")
            : String(localized: "First tap is your main one. Tap again to remove.")
    }

    private func chip(_ sport: Sport) -> some View {
        let index = selection.firstIndex(of: sport)
        let isOn = index != nil
        return Button {
            if let index { selection.remove(at: index) } else { selection.append(sport) }
        } label: {
            HStack(spacing: 6) {
                SportIcon(sport: sport, size: 26)
                Text(sport.name)
                    .font(.subheadline.weight(.bold))
                if let index {
                    Text(index == 0 ? String(localized: "main") : "\(index + 1)")
                        .font(.caption2.weight(.heavy))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .foregroundStyle(.white)
                        .background(Color.accentColor, in: Capsule())
                }
            }
            .fixedSize()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .foregroundStyle(isOn ? Color.primary : Color.secondary)
            .background(
                isOn ? AnyShapeStyle(Color.accentColor.opacity(0.18)) : AnyShapeStyle(Color(uiColor: .secondarySystemFill).opacity(0.6)),
                in: Capsule()
            )
            .overlay(Capsule().strokeBorder(isOn ? Color.accentColor : .clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(sport.name)
        .accessibilityValue(index == 0 ? Text("main") : Text(""))
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
