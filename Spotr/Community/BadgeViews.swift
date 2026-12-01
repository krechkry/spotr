import SwiftUI

/// Tvar pinu z mapy: kulaty ctverec se spickou dole (jako ikonky typu spotu).
struct PinShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Pomer z pinu 72 x 84: telo 60 x 60, spicka do 75. Jeden obrys (sjednoceni), at bily okraj
        // nevede pres spicku.
        let w = rect.width, h = rect.height
        let body = CGRect(x: rect.minX, y: rect.minY, width: w, height: h * 0.78)
        let round = Path(roundedRect: body, cornerRadius: w * 0.33, style: .continuous)
        var tip = Path()
        tip.move(to: CGPoint(x: rect.minX + w * 0.32, y: body.maxY - h * 0.08))
        tip.addLine(to: CGPoint(x: rect.minX + w * 0.5, y: rect.maxY))
        tip.addLine(to: CGPoint(x: rect.minX + w * 0.68, y: body.maxY - h * 0.08))
        tip.closeSubpath()
        return Path(round.cgPath.union(tip.cgPath))
    }
}

/// Ikonka v pinu: barevny pin s bilou siluetou (na zlute tmavou), nebo sedy, kdyz jeste neni.
struct GlyphPin: View {
    let glyph: String
    let color: Color
    var isOn = true
    var size: CGFloat = 44

    var body: some View {
        ZStack(alignment: .top) {
            PinShape()
                .fill(isOn ? color : Color(white: 0.9))
                .overlay(PinShape().stroke(.white, lineWidth: max(1.5, size * 0.055)))
                .shadow(color: .black.opacity(isOn ? 0.15 : 0.05), radius: size * 0.05, y: size * 0.025)
            Image(glyph)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(isOn ? (color == SpotrColors.drop ? SpotrColors.darkGlyph : .white) : Color(white: 0.64))
                .frame(width: size * 0.6, height: size * 0.6)
                .padding(.top, size * 0.09)
        }
        .frame(width: size, height: size * 1.17)
        .accessibilityHidden(true)
    }
}

struct BadgePin: View {
    let badge: Badge
    var earned = true
    var size: CGFloat = 44

    var body: some View {
        GlyphPin(glyph: badge.glyph, color: badge.color, isOn: earned, size: size)
    }
}

/// Level jezdce a postup k dalsimu: "LVL 7", prouzek a kolik bodu chybi.
struct LevelProgress: View {
    let points: Int
    var compact = false

    var body: some View {
        let p = RiderLevel.progress(points)
        VStack(alignment: .leading, spacing: compact ? 6 : 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "LVL \(p.level)")
                    .font(compact ? .headline.weight(.heavy) : .title2.weight(.heavy))
                    .monospacedDigit()
                Text(CountText.points(points))
                    .font(compact ? .subheadline.weight(.semibold) : .headline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                Spacer(minLength: 0)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(white: 0.92))
                    Capsule()
                        .fill(SpotrColors.box)
                        .frame(width: max(8, geo.size.width * CGFloat(p.have) / CGFloat(max(1, p.need))))
                }
            }
            .frame(height: compact ? 7 : 9)
            Text(String(localized: "\(p.need - p.have) to LVL \(p.level + 1)", comment: "Points missing to the next level"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "LVL \(p.level), \(CountText.points(points))"))
    }
}

/// Urovne odznaku jako tecky (jen u odznaku s vic urovnemi).
struct TierDots: View {
    let level: Int
    let max: Int
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<max, id: \.self) { i in
                Capsule()
                    .fill(i < level ? color : Color(white: 0.86))
                    .frame(width: 12, height: 4)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Stranka Uspechy: level a body nahore, pak pet kategorii s odznaky a jejich urovnemi.
struct AchievementsView: View {
    private var tracker: BadgeTracker { .shared }
    @State private var showRules = false

    var body: some View {
        List {
            Section {
                LevelProgress(points: tracker.points)
                    .padding(.vertical, 6)
                DisclosureGroup(isExpanded: $showRules) {
                    ForEach(RiderPoints.rules) { rule in
                        HStack(alignment: .firstTextBaseline) {
                            Text(rule.text)
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 8)
                            Text(verbatim: "+\(rule.points)")
                                .font(.subheadline.weight(.heavy))
                                .monospacedDigit()
                        }
                    }
                } label: {
                    Text("How points work")
                        .font(.subheadline.weight(.semibold))
                }
            } footer: {
                Text("Level grows with points for everything you've done. Nothing expires and nothing goes down.")
            }
            ForEach(SkillBranch.allCases) { branch in
                Section {
                    ForEach(branch.badges) { badge in
                        BadgeRow(badge: badge, stats: tracker.stats)
                    }
                } header: {
                    HStack(spacing: 8) {
                        Text(branch.name)
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(.primary)
                            .textCase(nil)
                        Spacer()
                        Text(verbatim: "\(branch.level(tracker.stats))/\(branch.maxLevel)")
                            .font(.subheadline.weight(.heavy))
                            .monospacedDigit()
                    }
                } footer: {
                    Text(branch.about)
                }
            }
            Section {
                BadgeRow(badge: .profile, stats: tracker.stats)
            } header: {
                Text("Start")
            }
        }
        .navigationTitle("Achievements")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
        .onAppear { tracker.refresh() }
    }
}

struct BadgeRow: View {
    let badge: Badge
    let stats: BadgeStats

    var body: some View {
        let level = badge.level(stats)
        let next = badge.nextNeed(stats)
        let have = badge.count(stats)
        VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 12) {
            BadgePin(badge: badge, earned: level > 0, size: 36)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(badge.name)
                        .font(.body.weight(.heavy))
                        .foregroundStyle(level > 0 ? .primary : .secondary)
                    if badge.maxLevel > 1 {
                        TierDots(level: level, max: badge.maxLevel, color: badge.branch?.color ?? SpotrColors.box)
                    }
                }
                // Podminka dalsi urovne, u hotoveho odznaku ta posledni.
                Text(badge.requirement(next ?? badge.tiers.last ?? 1))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if let next, next > 1 {
                Text(verbatim: "\(min(have, next))/\(next)")
                    .font(.footnote.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            } else if next == nil {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.heavy))
                    .foregroundStyle(.secondary)
            }
        }
            // U Kontinentu je videt, kde uz spot mam (pres celou sirku, at se vejdou nazvy).
            if badge == .continents {
                ContinentGrid(visited: stats.visitedContinents, color: badge.branch?.color ?? SpotrColors.box)
                    .padding(.leading, 48)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityValue(Text(verbatim: "\(level) / \(badge.maxLevel)"))
    }
}

/// Na kterych kontinentech uz mam spot (u odznaku Kontinenty): sest kontinentu, navstivene s fajfkou.
struct ContinentGrid: View {
    let visited: Set<Continent>
    let color: Color

    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)],
                  alignment: .leading, spacing: 4) {
            ForEach(Continent.allCases) { continent in
                let done = visited.contains(continent)
                Label {
                    Text(continent.name)
                        .font(.caption.weight(done ? .heavy : .regular))
                        .foregroundStyle(done ? .primary : .secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                } icon: {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.caption)
                        .foregroundStyle(done ? color : Color.secondary.opacity(0.5))
                }
                .labelStyle(.titleAndIcon)
                .accessibilityLabel(done ? Text(continent.name) + Text(verbatim: ", ") + Text("Done") : Text(continent.name))
            }
        }
    }
}

/// Oznameni noveho odznaku nebo levelu: maly prouzek nahore, lehka haptika, po 3 s zmizi (nebo tuk).
struct BadgeToast: View {
    let milestone: Milestone
    var dismiss: () -> Void

    @State private var shown = false

    var body: some View {
        VStack {
            HStack(spacing: 12) {
                icon
                    .scaleEffect(shown ? 1 : 0.6)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: header)
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.secondary)
                    Text(verbatim: title)
                        .font(.headline.weight(.heavy))
                    Text(verbatim: detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.black.opacity(0.06), lineWidth: 1))
            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
            .padding(.horizontal, 14)
            .offset(y: shown ? 0 : -160)
            .onTapGesture(perform: close)
            Spacer()
        }
        .fontDesign(.rounded)
        .sensoryFeedback(.impact(weight: .light), trigger: shown) { _, new in new }
        .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { shown = true } }
        .task {
            try? await Task.sleep(for: .seconds(3))
            close()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction { close() }
    }

    @ViewBuilder private var icon: some View {
        switch milestone {
        case .badge(let badge, _): BadgePin(badge: badge, size: 40)
        case .riderLevel(let level): LevelMark(level: level, size: 44)
        }
    }

    /// "Traveller", u levelu "New level".
    private var header: String {
        switch milestone {
        case .badge(let badge, _): badge.branch?.name ?? String(localized: "Badge")
        case .riderLevel: String(localized: "New level")
        }
    }

    private var title: String {
        switch milestone {
        case .badge(let badge, let level): badge.maxLevel > 1 ? "\(badge.name) \(level)/\(badge.maxLevel)" : badge.name
        case .riderLevel(let level): "LVL \(level)"
        }
    }

    private var detail: String {
        switch milestone {
        case .badge(let badge, let level): badge.requirement(badge.tiers[max(0, min(level, badge.tiers.count) - 1)])
        case .riderLevel(let level): String(localized: "Next: LVL \(level + 1) at \(RiderLevel.threshold(level + 1)) points.", comment: "Toast after a new level, the number of points is always 10 or more")
        }
    }

    private func close() {
        guard shown else { return }
        withAnimation(.easeIn(duration: 0.2)) { shown = false }
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            dismiss()
        }
    }
}

/// Cislo levelu v kulatem ctverci (oznameni, zebricek).
struct LevelMark: View {
    let level: Int
    var size: CGFloat = 40

    var body: some View {
        VStack(spacing: -size * 0.06) {
            Text(verbatim: "LVL")
                .font(.system(size: size * 0.22, weight: .heavy, design: .rounded))
            Text(verbatim: "\(level)")
                .font(.system(size: size * 0.42, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
        }
        .foregroundStyle(.white)
        .monospacedDigit()
        .frame(width: size, height: size)
        .background(SpotrColors.box, in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// Oznameni ve vlastnim okne nad vsim (i nad otevrenou kartou). Tuky mimo prouzek jdou dal do appky.
@MainActor
enum CelebrationWindow {
    private static var window: UIWindow?

    static func show(_ milestone: Milestone, dismiss: @escaping () -> Void) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard window == nil, let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        let host = UIHostingController(rootView: BadgeToast(milestone: milestone) {
            hide()
            dismiss()
        })
        host.view.backgroundColor = .clear
        let w = PassThroughWindow(windowScene: scene)
        w.windowLevel = .alert
        w.overrideUserInterfaceStyle = .light
        w.rootViewController = host
        w.isHidden = false
        window = w
    }

    static func hide() {
        window?.isHidden = true
        window = nil
    }
}

/// Okno, ktere pousti tuky mimo prouzek dal do appky.
private final class PassThroughWindow: UIWindow {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let view = super.hitTest(point, with: event)
        return view == rootViewController?.view ? nil : view
    }
}

/// Uvod po prvnim spusteni: level a body, pak pet kategorii uspechu a prvni krok v kazde.
struct BadgeIntroView: View {
    var finish: () -> Void

    @State private var shown = false
    private var tracker: BadgeTracker { .shared }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 14) {
                        LevelMark(level: tracker.level, size: 56)
                            .scaleEffect(shown ? 1 : 0.5)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("You're on the map")
                                .font(.title2.weight(.heavy))
                            Text("Points for everything you add and keep up to date. Nothing expires.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    LevelProgress(points: tracker.points, compact: true)
                    Text("Achievements come in five categories. First step in each:")
                        .font(.body)
                        .foregroundStyle(.secondary)
                    VStack(spacing: 0) {
                        ForEach(SkillBranch.allCases) { branch in
                            if let first = branch.badges.first {
                                HStack(spacing: 12) {
                                    BadgePin(badge: first, earned: first.isEarned(by: tracker.stats), size: 34)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(verbatim: "\(branch.name): \(first.name)")
                                            .font(.subheadline.weight(.heavy))
                                        Text(first.requirement(first.tiers[0]))
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(.vertical, 10)
                                if branch != SkillBranch.allCases.last { Divider().padding(.leading, 46) }
                            }
                        }
                    }
                    Text("All of it is in the menu under Achievements.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: finish) {
                    Text("Got it")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .padding(.horizontal, 24)
                .padding(.vertical, 10)
                .background(.bar)
            }
        }
        .fontDesign(.rounded)
        .sensoryFeedback(.impact(weight: .light), trigger: shown) { _, new in new }
        .onAppear { withAnimation(.spring(response: 0.45, dampingFraction: 0.75).delay(0.1)) { shown = true } }
    }
}
