import SwiftUI

/// Barvy z mapy (typy spotu): rail cervena, bedna modra, schody zluta, transition fialova.
/// Menu, level a odznaky je pouzivaji, at appka vypada jako jedna vec.
enum SpotrColors {
    static let rail = Color(red: 0.91, green: 0.25, blue: 0.23)
    static let box = Color(red: 0.18, green: 0.49, blue: 0.88)
    static let drop = Color(red: 0.96, green: 0.77, blue: 0.09)
    static let trans = Color(red: 0.61, green: 0.30, blue: 0.86)
    static let other = Color(red: 0.49, green: 0.53, blue: 0.58)
    /// Tmavy text na zlute (bila je necitelna), jako u ikonek schodu.
    static let darkGlyph = Color(red: 0.16, green: 0.13, blue: 0)
}

/// Kulaty odznak levelu: cislo v barevnem kolecku s prstencem postupu do dalsiho levelu.
struct LevelBadge: View {
    let level: RiderLevel
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            Circle()
                .stroke(SpotrColors.box.opacity(0.18), lineWidth: size * 0.09)
            Circle()
                .trim(from: 0, to: max(0.02, level.progress))
                .stroke(SpotrColors.box, style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Circle()
                .fill(SpotrColors.box.gradient)
                .padding(size * 0.14)
            VStack(spacing: -2) {
                Text(verbatim: "LVL")
                    .font(.system(size: size * 0.14, weight: .heavy, design: .rounded))
                    .opacity(0.8)
                Text("\(level.level)")
                    .font(.system(size: size * 0.34, weight: .heavy, design: .rounded))
                    .monospacedDigit()
            }
            .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Level \(level.level)"))
    }
}

/// Pruh postupu do dalsiho levelu s textem "Jeste 25 XP do levelu 4".
struct LevelProgressBar: View {
    let level: RiderLevel

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(SpotrColors.box.opacity(0.15))
                    Capsule().fill(SpotrColors.box.gradient)
                        .frame(width: max(10, geo.size.width * level.progress))
                }
            }
            .frame(height: 10)
            Text("\(level.xpToNext) XP to level \(level.level + 1)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
        }
    }
}

/// Jedna veta, jak level funguje (v zebricku i v profilu).
struct LevelRuleText: View {
    var body: some View {
        Text("Your level grows with points from the last 52 weeks, at most \(RiderLevel.weeklyCap) per week. Riding in regularly beats one big import.")
    }
}

/// Plamen s poctem tydnu v rade.
struct StreakPill: View {
    let weeks: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
            Text(CountText.weeksInRow(weeks))
        }
        .font(.caption.weight(.heavy))
        .foregroundStyle(weeks > 0 ? SpotrColors.rail : .secondary)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background((weeks > 0 ? SpotrColors.rail : Color.secondary).opacity(0.12), in: Capsule())
    }
}
