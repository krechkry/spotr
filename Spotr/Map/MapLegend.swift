import SwiftUI

/// Tri podoby legendy, tuk je prepina dokola: zakladni > vsechny typy > male tlacitko > zakladni.
enum LegendMode: String, CaseIterable {
    /// Barvy nadkategorii (rail, bedna, schody a gapy, transition, random jib, skatepark, pumptrack) a stitky Nove a Top.
    case basic
    /// Vsechny jednotlive typy s ikonkou, ve dvou sloupcich.
    case detail
    /// Jen male tlacitko s barevnymi teckami.
    case mini

    var next: LegendMode {
        switch self {
        case .basic: .detail
        case .detail: .mini
        case .mini: .basic
        }
    }

    /// Ulozena podoba. Stara legenda (do 2026-12-02) si pamatovala jen otevreno / sbaleno (`map.legendOpen`),
    /// sbalena se prevede na male tlacitko.
    static func restore(saved: String?, oldOpen: Bool?) -> LegendMode {
        if let saved, let mode = LegendMode(rawValue: saved) { return mode }
        return oldOpen == false ? .mini : .basic
    }

    /// Rozdeleni typu do dvou sloupcu po celych kategoriich, at barvy zustanou u sebe.
    /// Druhy sloupec ma navic `extraRight` radku (Nove a Top), sloupce maji byt co nejvic stejne vysoke.
    static func columns(extraRight: Int) -> (left: [SpotType], right: [SpotType]) {
        let groups = SpotCategory.allCases.map { cat in SpotType.allCases.filter { $0.category == cat } }
        let total = SpotType.allCases.count + extraRight
        var best = (left: [SpotType](), right: SpotType.allCases, diff: Int.max)
        for split in 0...groups.count {
            let left = groups.prefix(split).flatMap { $0 }
            let right = groups.dropFirst(split).flatMap { $0 }
            let diff = abs(left.count - (total - left.count))
            if diff < best.diff { best = (left, right, diff) }
        }
        return (best.left, best.right)
    }
}

/// Legenda barev vlevo dole na mape. Tuk prepina zakladni > vsechny typy > male tlacitko, appka si to pamatuje.
struct MapLegend: View {
    @AppStorage("map.legendMode") private var savedMode: String = ""
    @State private var mode: LegendMode = .basic
    @State private var isRestored = false

    var body: some View {
        Button {
            withAnimation(.snappy(duration: 0.32)) { mode = mode.next }
            savedMode = mode.rawValue
        } label: {
            ZStack(alignment: .bottomLeading) {
                switch mode {
                case .basic: basic.transition(appear)
                case .detail: detail.transition(appear)
                case .mini: mini.transition(appear)
                }
            }
            .padding(.horizontal, mode == .mini ? 7 : 9)
            .padding(.vertical, mode == .mini ? 6 : 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: mode == .mini ? 10 : 12, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
        }
        .buttonStyle(.plain)
        .fontDesign(.rounded)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .onAppear(perform: restore)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Colors on the map"))
        .accessibilityValue(accessibilityValue)
        .accessibilityHint(hint)
    }

    // MARK: - Tri podoby

    /// Zakladni: barvy nadkategorii a pod nimi stitky Nove a Top. Skatepark a pumptrack (od 2026-12-05)
    /// s malou mezerou za street barvami.
    private var basic: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(SpotCategory.allCases) { category in
                HStack(spacing: 6) {
                    dot(category.color, size: 11)
                    label(Text(category.name))
                }
                .padding(.top, category == .skatepark ? 3 : 0)
            }
            badgeRow(.new, Text("New")).padding(.top, 3)
            badgeRow(.top, Text("Top"))
        }
    }

    /// Vsechny typy s ikonkou ve dvou sloupcich, Nove a Top dole v pravem. Pismo legendy ma strop
    /// (`dynamicTypeSize` dole), takze se vejde i na maly telefon a posouvat neni potreba.
    private var detail: some View {
        let columns = LegendMode.columns(extraRight: 2)
        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(columns.left) { typeRow($0) }
            }
            VStack(alignment: .leading, spacing: 2) {
                ForEach(columns.right) { typeRow($0) }
                badgeRow(.new, Text("New")).padding(.top, 4)
                badgeRow(.top, Text("Top"))
            }
        }
    }

    /// Male tlacitko: tecky barev v rade.
    private var mini: some View {
        HStack(spacing: 3) {
            ForEach(SpotCategory.allCases) { dot($0.color, size: 9) }
        }
    }

    // MARK: - Kousky

    private var appear: AnyTransition {
        .opacity.combined(with: .scale(scale: 0.92, anchor: .bottomLeading))
    }

    private func dot(_ color: Color, size: CGFloat) -> some View {
        Circle()
            .fill(color)
            .overlay(Circle().stroke(.white, lineWidth: 1.5))
            .frame(width: size, height: size)
    }

    private func label(_ text: Text) -> some View {
        text
            .font(.caption2.weight(.bold))
            .foregroundStyle(.primary.opacity(0.8))
            .lineLimit(1)
            .fixedSize()
    }

    private func typeRow(_ type: SpotType) -> some View {
        HStack(spacing: 4) {
            Image(type.iconName)
                .resizable()
                .scaledToFit()
                .frame(width: 15, height: 15 * 84 / 72)
            label(Text(type.legendName))
        }
    }

    /// Stitky zvyraznenych spotu (ikonka i v teckach), stejne obrazky jako na mape.
    private func badgeRow(_ badge: PinBadge, _ title: Text) -> some View {
        HStack(spacing: 5) {
            if let image = PinImages.badge(badge) {
                Image(uiImage: image)
                    .resizable()
                    .frame(width: 13, height: 13)
                    .padding(-1)
            }
            label(title)
        }
    }

    // MARK: - Stav a pristupnost

    private func restore() {
        guard !isRestored else { return }
        isRestored = true
        let old = UserDefaults.standard.object(forKey: "map.legendOpen") as? Bool
        mode = LegendMode.restore(saved: savedMode.isEmpty ? nil : savedMode, oldOpen: old)
    }

    private var accessibilityValue: String {
        let badges = [String(localized: "New"), String(localized: "Top")]
        switch mode {
        case .detail: return (SpotType.allCases.map(\.name) + badges).joined(separator: ", ")
        default: return (SpotCategory.allCases.map(\.name) + badges).joined(separator: ", ")
        }
    }

    private var hint: Text {
        switch mode {
        case .basic: Text("Tap to show all spot types")
        case .detail: Text("Tap to collapse")
        case .mini: Text("Tap to expand")
        }
    }
}
