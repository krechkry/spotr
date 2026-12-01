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
                .fill(isOn ? AnyShapeStyle(color.gradient) : AnyShapeStyle(Color(white: 0.88)))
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

/// Jedna vetev v kostce: ikonka, nazev, uzly cesty a level (pocet ziskanych z poctu v ceste).
/// V profilu v menu pod sebou vsech pet vetvi.
struct SkillBranchRow: View {
    let branch: SkillBranch
    let stats: BadgeStats

    var body: some View {
        let badges = branch.badges
        let level = branch.level(stats)
        HStack(spacing: 10) {
            GlyphPin(glyph: branch.glyph, color: branch.color, isOn: level > 0, size: 28)
            Text(branch.name)
                .font(.subheadline.weight(.heavy))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .leading)
            // Uzly: ziskane plne v barve vetve, ostatni prazdne krouzky, spojene carou.
            HStack(spacing: 0) {
                ForEach(Array(badges.enumerated()), id: \.element) { index, badge in
                    if index > 0 {
                        Rectangle()
                            .fill(badge.isEarned(by: stats) ? branch.color : Color(white: 0.85))
                            .frame(width: 8, height: 2.5)
                    }
                    Circle()
                        .fill(badge.isEarned(by: stats) ? branch.color : Color.clear)
                        .overlay(Circle().strokeBorder(badge.isEarned(by: stats) ? branch.color : Color(white: 0.8), lineWidth: 2.5))
                        .frame(width: 13, height: 13)
                }
            }
            Text(verbatim: "\(level)/\(badges.count)")
                .font(.caption.weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(level > 0 ? (branch.color == SpotrColors.drop ? SpotrColors.darkGlyph : branch.color) : .secondary)
                .frame(width: 28, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(branch.name), \(level) / \(badges.count)"))
    }
}

/// Stranka Odznaky: vsech pet vetvi, u kazde jeji cesta s podminkami.
struct AchievementsView: View {
    private var tracker: BadgeTracker { .shared }

    var body: some View {
        List {
            Section {
                Text("Badges in five branches. Nothing expires and nothing gets taken away, only what you've done counts. Imports don't count towards trips.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
            }
            ForEach(SkillBranch.allCases) { branch in
                Section {
                    ForEach(branch.badges) { badge in
                        BadgeRow(badge: badge, stats: tracker.stats)
                    }
                } header: {
                    HStack(spacing: 8) {
                        GlyphPin(glyph: branch.glyph, color: branch.color, isOn: true, size: 24)
                        Text(branch.name)
                            .font(.headline.weight(.heavy))
                            .foregroundStyle(.primary)
                            .textCase(nil)
                        Spacer()
                        Text(verbatim: "\(branch.level(tracker.stats))/\(branch.badges.count)")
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
        .navigationTitle("Badges")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
        .onAppear { tracker.refresh() }
    }
}

struct BadgeRow: View {
    let badge: Badge
    let stats: BadgeStats

    var body: some View {
        let earned = badge.isEarned(by: stats)
        let p = badge.progress(stats)
        HStack(spacing: 12) {
            BadgePin(badge: badge, earned: earned, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(badge.name)
                    .font(.body.weight(.heavy))
                    .foregroundStyle(earned ? .primary : .secondary)
                Text(badge.requirement)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if !earned && p.need > 1 {
                Text(verbatim: "\(min(p.have, p.need))/\(p.need)")
                    .font(.footnote.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }
}

/// Oznameni noveho odznaku: maly prouzek nahore, lehka haptika, po 3 s zmizi (nebo tuk).
struct BadgeToast: View {
    let badge: Badge
    var dismiss: () -> Void

    @State private var shown = false

    var body: some View {
        VStack {
            HStack(spacing: 12) {
                BadgePin(badge: badge, size: 40)
                    .scaleEffect(shown ? 1 : 0.6)
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: header)
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(.secondary)
                    Text(badge.name)
                        .font(.headline.weight(.heavy))
                    Text(badge.requirement)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(badge.color.opacity(0.5), lineWidth: 1.5))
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

    /// "Trips 2/4", u profilu jen "Badge".
    private var header: String {
        guard let branch = badge.branch else { return String(localized: "Badge") }
        return "\(branch.name) \(branch.level(BadgeTracker.shared.stats))/\(branch.badges.count)"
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

/// Oznameni ve vlastnim okne nad vsim (i nad otevrenou kartou). Tuky mimo prouzek jdou dal do appky.
@MainActor
enum CelebrationWindow {
    private static var window: UIWindow?

    static func show(_ badge: Badge, dismiss: @escaping () -> Void) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard window == nil, let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        let host = UIHostingController(rootView: BadgeToast(badge: badge) {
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

/// Uvod po prvnim spusteni: profil je hotovy, tady je pet vetvi a prvni krok v kazde.
struct BadgeIntroView: View {
    var finish: () -> Void

    @State private var shown = false
    private var tracker: BadgeTracker { .shared }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 14) {
                        BadgePin(badge: .profile, size: 56)
                            .scaleEffect(shown ? 1 : 0.5)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Profile done")
                                .font(.title2.weight(.heavy))
                            Text("First badge is yours.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("Badges come in five branches. Nothing expires, only what you do counts. First step in each:")
                        .font(.body)
                        .foregroundStyle(.secondary)
                    VStack(spacing: 10) {
                        ForEach(SkillBranch.allCases) { branch in
                            if let first = branch.badges.first {
                                HStack(spacing: 12) {
                                    BadgePin(badge: first, earned: first.isEarned(by: tracker.stats), size: 34)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(verbatim: "\(branch.name): \(first.name)")
                                            .font(.subheadline.weight(.heavy))
                                        Text(first.requirement)
                                            .font(.footnote)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                }
                                .padding(10)
                                .background(branch.color.opacity(0.1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            }
                        }
                    }
                    Text("All of it is in the menu under Badges.")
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
