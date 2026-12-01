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

/// Odznak jako pin: barevny se zivou ikonkou, kdyz je ziskany, jinak sedy.
struct BadgePin: View {
    let badge: Badge
    var earned = true
    var size: CGFloat = 48

    var body: some View {
        ZStack(alignment: .top) {
            PinShape()
                .fill(earned ? AnyShapeStyle(badge.color.gradient) : AnyShapeStyle(Color(white: 0.86)))
                .overlay(PinShape().stroke(.white, lineWidth: size * 0.06))
                .shadow(color: .black.opacity(earned ? 0.18 : 0.06), radius: size * 0.06, y: size * 0.03)
            glyph
                .foregroundStyle(earned ? badge.glyphColor : Color(white: 0.62))
                .frame(width: size * 0.56, height: size * 0.56)
                .padding(.top, size * 0.11)
        }
        .frame(width: size, height: size * 1.17)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var glyph: some View {
        switch badge.glyph {
        case .asset(let name):
            Image(name).renderingMode(.template).resizable().scaledToFit()
        case .symbol(let name):
            Image(systemName: name)
                .resizable()
                .scaledToFit()
                .fontWeight(.bold)
                .padding(size * 0.05)
        }
    }
}

/// Mrizka odznaku: ziskane barevne, ostatni sede s tim, co pro ne udelat.
struct BadgeGrid: View {
    let stats: BadgeStats
    var columns = 3

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: columns), spacing: 16) {
            ForEach(Badge.allCases) { badge in
                BadgeCell(badge: badge, stats: stats)
            }
        }
    }
}

struct BadgeCell: View {
    let badge: Badge
    let stats: BadgeStats

    var body: some View {
        let earned = badge.isEarned(by: stats)
        let p = badge.progress(stats)
        VStack(spacing: 5) {
            BadgePin(badge: badge, earned: earned, size: 46)
            Text(badge.name)
                .font(.caption.weight(.heavy))
                .foregroundStyle(earned ? .primary : .secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
            Text(earned ? String(localized: "Earned") : badge.requirement)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            if !earned && p.need > 1 {
                Text(verbatim: "\(min(p.have, p.need)) / \(p.need)")
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(badge.color)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

/// Dalsi odznak na ceste: co pro nej udelat (v profilu v menu a v uvodu).
struct NextBadgeRow: View {
    let badge: Badge
    let stats: BadgeStats
    /// "Dalsi odznak: X" (v profilu), nebo jen jmeno (v uvodu, kde jsou pod sebou tri).
    var showsNextLabel = true

    var body: some View {
        let p = badge.progress(stats)
        HStack(spacing: 12) {
            BadgePin(badge: badge, earned: false, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(showsNextLabel ? String(localized: "Next badge: \(badge.name)") : badge.name)
                    .font(.subheadline.weight(.heavy))
                Text(badge.requirement)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            if p.need > 1 {
                Text(verbatim: "\(min(p.have, p.need))/\(p.need)")
                    .font(.footnote.weight(.heavy))
                    .monospacedDigit()
                    .foregroundStyle(badge.color)
            }
        }
    }
}

/// Oslava noveho odznaku: pin vyskoci s paprsky, haptika, po chvili zmizi (nebo tuk).
struct BadgeCelebration: View {
    let badge: Badge
    var dismiss: () -> Void

    @State private var shown = false
    @State private var spin = false

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.35 : 0)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                ZStack {
                    // Paprsky v barve odznaku.
                    ForEach(0..<12) { i in
                        Capsule()
                            .fill(i.isMultiple(of: 2) ? badge.color : SpotrColors.drop)
                            .frame(width: 6, height: shown ? 26 : 4)
                            .offset(y: shown ? -92 : -40)
                            .rotationEffect(.degrees(Double(i) * 30 + (spin ? 12 : 0)))
                            .opacity(shown ? 1 : 0)
                    }
                    BadgePin(badge: badge, size: 104)
                        .scaleEffect(shown ? 1 : 0.2)
                        .rotationEffect(.degrees(shown ? 0 : -25))
                }
                .frame(height: 210)
                Text("New badge!")
                    .font(.subheadline.weight(.heavy))
                    .textCase(.uppercase)
                    .foregroundStyle(badge.color == SpotrColors.drop ? SpotrColors.darkGlyph : badge.color)
                Text(badge.name)
                    .font(.largeTitle.weight(.heavy))
                Text(badge.requirement)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if let next = BadgeTracker.shared.next {
                    NextBadgeRow(badge: next, stats: BadgeTracker.shared.stats)
                        .padding(12)
                        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .padding(.top, 6)
                }
            }
            .padding(24)
            .background(.background, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
            .padding(.horizontal, 28)
            .scaleEffect(shown ? 1 : 0.85)
            .opacity(shown ? 1 : 0)
        }
        .fontDesign(.rounded)
        .contentShape(Rectangle())
        .onTapGesture(perform: close)
        .sensoryFeedback(.success, trigger: shown) { _, new in new }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55)) { shown = true }
            withAnimation(.easeInOut(duration: 2.5).repeatForever(autoreverses: true)) { spin = true }
        }
        .task {
            try? await Task.sleep(for: .seconds(4))
            close()
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction { close() }
    }

    private func close() {
        guard shown else { return }
        withAnimation(.easeOut(duration: 0.25)) { shown = false }
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            dismiss()
        }
    }
}

/// Uvod do odznaku po prvnim spusteni: prvni odznak (Profil hotovy) je hned ziskany,
/// pod nim dalsi na ceste, at clovek vi, co dal.
struct BadgeIntroView: View {
    var finish: () -> Void

    @State private var shown = false
    private var tracker: BadgeTracker { .shared }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    BadgePin(badge: .profile, size: 96)
                        .scaleEffect(shown ? 1 : 0.3)
                        .rotationEffect(.degrees(shown ? 0 : -20))
                        .padding(.top, 8)
                    VStack(spacing: 6) {
                        Text("Your first badge!")
                            .font(.title.weight(.heavy))
                        Text("Profile done. Badges show what you've done for the community. The next ones are close:")
                            .font(.body)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    VStack(spacing: 10) {
                        ForEach(upcoming) { badge in
                            NextBadgeRow(badge: badge, stats: tracker.stats, showsNextLabel: false)
                                .padding(12)
                                .background(badge.color.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                    }
                    Text("All badges, your level and the leaderboard are in the menu.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(24)
            }
            .safeAreaInset(edge: .bottom) {
                Button(action: finish) {
                    Text("Got it, let's ride")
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
        .sensoryFeedback(.success, trigger: shown) { _, new in new }
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55).delay(0.15)) { shown = true }
        }
    }

    /// Tri dalsi nezískane odznaky v poradi.
    private var upcoming: [Badge] {
        Array(Badge.allCases.filter { !$0.isEarned(by: tracker.stats) }.prefix(3))
    }
}

/// Oslava ve vlastnim okne nad vsim (i nad otevrenou kartou nebo seznamem).
@MainActor
enum CelebrationWindow {
    private static var window: UIWindow?

    static func show(_ badge: Badge, dismiss: @escaping () -> Void) {
        guard window == nil,
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first(where: { $0.activationState == .foregroundActive })
                ?? UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first
        else { return }
        let host = UIHostingController(rootView: BadgeCelebration(badge: badge) {
            hide()
            dismiss()
        })
        host.view.backgroundColor = .clear
        let w = UIWindow(windowScene: scene)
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
