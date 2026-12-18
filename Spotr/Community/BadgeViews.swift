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
/// S `animatesGain` (moje body) se prouzek doplni od toho, co jsem videl naposled: pri novem levelu
/// do plna, pak naskoci novy level a doplni se na aktualni stav. Kazdy prirustek jen jednou.
struct LevelProgress: View {
    let points: Int
    var compact = false
    var animatesGain = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Co je prave videt behem animace (nil = skutecny stav).
    @State private var shownPoints: Int?
    @State private var shownLevel: Int?
    @State private var shownFill: Double?
    @State private var pop = false

    var body: some View {
        let p = RiderLevel.progress(points)
        let level = shownLevel ?? p.level
        let fill = shownFill ?? Double(p.have) / Double(max(1, p.need))
        let missing = max(0, RiderLevel.threshold(level + 1) - (shownPoints ?? points))
        VStack(alignment: .leading, spacing: compact ? 6 : 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(verbatim: "LVL \(level)")
                    .font(compact ? .headline.weight(.heavy) : .title2.weight(.heavy))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(level)))
                    .scaleEffect(pop ? 1.18 : 1, anchor: .leading)
                Text(CountText.points(shownPoints ?? points))
                    .font(compact ? .subheadline.weight(.semibold) : .headline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(shownPoints ?? points)))
                Spacer(minLength: 0)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color(white: 0.92))
                    Capsule()
                        .fill(SpotrColors.box)
                        .frame(width: max(8, geo.size.width * min(1, max(0, fill))))
                }
            }
            .frame(height: compact ? 7 : 9)
            Text(String(localized: "\(missing) to LVL \(level + 1)", comment: "Points missing to the next level"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(missing)))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "LVL \(p.level), \(CountText.points(points))"))
        .task(id: points) { await playGain() }
    }

    /// Doplneni od naposled videnych bodu na `points`.
    private func playGain() async {
        let tracker = BadgeTracker.shared
        guard animatesGain, tracker.isLoaded else { return }
        let from = shownPoints ?? tracker.shownPoints ?? points
        let to = points
        guard to > from, !reduceMotion else {
            reset()
            tracker.markShown(to)
            return
        }
        let start = RiderLevel.progress(from)
        let end = RiderLevel.progress(to)
        // Vychozi stav bez animace, chvilku stoji, at je doplneni videt.
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            shownPoints = from
            shownLevel = start.level
            shownFill = Double(start.have) / Double(max(1, start.need))
        }
        try? await Task.sleep(for: .milliseconds(450))
        if end.level > start.level {
            withAnimation(.easeInOut(duration: 0.6)) {
                shownFill = 1
                shownPoints = RiderLevel.threshold(end.level)
            }
            try? await Task.sleep(for: .milliseconds(650))
            withTransaction(still) { shownFill = 0 }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
                shownLevel = end.level
                pop = true
            }
            try? await Task.sleep(for: .milliseconds(260))
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { pop = false }
        }
        withAnimation(.easeOut(duration: 0.7)) {
            shownFill = Double(end.have) / Double(max(1, end.need))
            shownPoints = to
        }
        try? await Task.sleep(for: .milliseconds(720))
        withTransaction(still) { reset() }
        tracker.markShown(to)
    }

    private func reset() {
        shownPoints = nil
        shownLevel = nil
        shownFill = nil
        pop = false
    }
}

/// Kolecko s levelem v oznameni noveho levelu: kruh postupu kolem cisla.
struct LevelRing: View {
    let level: Int
    /// 0...1, kolik je hotovo z aktualniho levelu.
    let fill: Double
    var size: CGFloat = 50
    var pop = false

    var body: some View {
        let line = size * 0.1
        ZStack {
            Circle().stroke(Color(white: 0.88), lineWidth: line)
            Circle()
                .trim(from: 0, to: min(1, max(0.001, fill)))
                .stroke(SpotrColors.box, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: -size * 0.05) {
                Text(verbatim: "LVL")
                    .font(.system(size: size * 0.17, weight: .heavy, design: .rounded))
                Text(verbatim: "\(level)")
                    .font(.system(size: size * 0.32, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .contentTransition(.numericText(value: Double(level)))
            }
            .foregroundStyle(.white)
            .monospacedDigit()
            .frame(width: size - line * 3.2, height: size - line * 3.2)
            .background(SpotrColors.box, in: Circle())
        }
        .padding(line / 2)
        .scaleEffect(pop ? 1.12 : 1)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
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
    #if DEBUG
    /// Jen simulator (`-showPointRules`): Za co jsou body rovnou rozbalene.
    @State private var showRules = ProcessInfo.processInfo.arguments.contains("-showPointRules")
    #else
    @State private var showRules = false
    #endif

    var body: some View {
        List {
            Section {
                LevelProgress(points: tracker.points, animatesGain: true)
                    .padding(.vertical, 6)
                DisclosureGroup(isExpanded: $showRules) {
                    ForEach(PublicPoints.rules) { rule in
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
                Text("Points only for what's public in the community, so anyone can check your level. Private spots, crews and imports earn badges, not points. Anonymous posts don't count. From LVL 21 you can help moderate new spots.")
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
/// U noveho levelu se kolecko doplni do plna, naskoci novy level, doplni se na aktualni stav a pada
/// jemne confetti (s Omezit pohyb jen hotove kolecko, bez confetti).
struct BadgeToast: View {
    let milestone: Milestone
    var dismiss: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    /// Kolecko noveho levelu: co je prave videt.
    @State private var ringLevel = 1
    @State private var ringFill = 0.0
    @State private var ringPop = false
    @State private var confetti: Date?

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
        // Za prouzkem: papirky vyleti zpoza nej a padaji pres mapu.
        .background {
            if let confetti {
                Confetti(start: confetti, originY: 78)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .fontDesign(.rounded)
        .sensoryFeedback(.impact(weight: .light), trigger: shown) { _, new in new }
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.7), trigger: ringPop) { _, new in new }
        .onAppear { withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { shown = true } }
        .task {
            if case .riderLevel(let level) = milestone {
                await playLevelUp(level)
                try? await Task.sleep(for: .seconds(2.2))
            } else {
                try? await Task.sleep(for: .seconds(3))
            }
            close()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAction { close() }
    }

    @ViewBuilder private var icon: some View {
        switch milestone {
        case .badge(let badge, _): BadgePin(badge: badge, size: 40)
        case .riderLevel: LevelRing(level: ringLevel, fill: ringFill, size: 50, pop: ringPop)
        // Oslava moderatora ma vlastni okno (`ModeratorWelcomeView`), prouzek ji nikdy neukazuje.
        case .moderator: HandshakeIcon(size: 44, animated: false)
        }
    }

    /// Kolecko: od naposled videneho stavu do plna, novy level a doplneni na aktualni body.
    private func playLevelUp(_ level: Int) async {
        let tracker = BadgeTracker.shared
        // Skutecny level: ze skutecnych bodu. Ukazka v simulatoru (`-celebrate level`) jen vymysli postup.
        let isReal = tracker.level == level
        let end = isReal ? fraction(tracker.points) : 0.2
        let seen = tracker.shownPoints.map { RiderLevel.progress($0) }
        let start = seen.flatMap { $0.level == level - 1 ? Double($0.have) / Double(max(1, $0.need)) : nil } ?? 0.45
        defer { if isReal { tracker.markShown(tracker.points) } }
        if reduceMotion {
            ringLevel = level
            ringFill = end
            return
        }
        ringLevel = max(1, level - 1)
        ringFill = start
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.easeInOut(duration: 0.65)) { ringFill = 1 }
        try? await Task.sleep(for: .milliseconds(700))
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { ringFill = 0 }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) {
            ringLevel = level
            ringPop = true
        }
        confetti = .now
        try? await Task.sleep(for: .milliseconds(280))
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { ringPop = false }
        withAnimation(.easeOut(duration: 0.8)) { ringFill = end }
        try? await Task.sleep(for: .milliseconds(800))
    }

    private func fraction(_ points: Int) -> Double {
        let p = RiderLevel.progress(points)
        return Double(p.have) / Double(max(1, p.need))
    }

    /// "Traveller", u levelu "New level".
    private var header: String {
        switch milestone {
        case .badge(let badge, _): badge.branch?.name ?? String(localized: "Badge")
        case .riderLevel: String(localized: "New level")
        case .moderator: String(localized: "Moderator")
        }
    }

    private var title: String {
        switch milestone {
        case .badge(let badge, let level): badge.maxLevel > 1 ? "\(badge.name) \(level)/\(badge.maxLevel)" : badge.name
        case .riderLevel(let level): "LVL \(level)"
        case .moderator: ModeratorWelcomeText.title
        }
    }

    private var detail: String {
        switch milestone {
        case .badge(let badge, let level): badge.requirement(badge.tiers[max(0, min(level, badge.tiers.count) - 1)])
        case .riderLevel(let level): String(localized: "Next: LVL \(level + 1) at \(RiderLevel.threshold(level + 1)) points.", comment: "Toast after a new level, the number of points is always 10 or more")
        case .moderator(let welcome): ModeratorWelcomeText.subtitle(welcome)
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
        let host: UIViewController
        if case .moderator(let welcome) = milestone {
            // Velke okno se ztmavenim (tuky mimo nej nejdou do appky, zavira se tlacitkem).
            host = UIHostingController(rootView: ModeratorWelcomeView(welcome: welcome) { openModeration in
                hide()
                BadgeTracker.shared.moderatorWelcomeClosed(openModeration: openModeration)
                dismiss()
            })
        } else {
            host = UIHostingController(rootView: BadgeToast(milestone: milestone) {
                hide()
                dismiss()
            })
        }
        host.view.backgroundColor = .clear
        // Prouzek pousti tuky dal do mapy, oslava moderatora je chyta sama (jinak by tlacitka nesla zmacknout).
        let w = CelebrationTouches.passesThrough(milestone) ? PassThroughWindow(windowScene: scene) : UIWindow(windowScene: scene)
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

/// Okno, ktere pousti tuky mimo prouzek dal do appky. Pozor: od iOS 18 SwiftUI vraci pro kazdy tuk
/// samotny hosting view, takze okno pusti dal vsechno (i tuky na prouzek). Pro okna s tlacitky nepouzivat.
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
