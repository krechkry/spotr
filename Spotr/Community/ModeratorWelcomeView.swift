import SwiftUI

/// Texty oslavy moderatora (i pro nahradni prouzek v `BadgeToast`).
enum ModeratorWelcomeText {
    static var title: String { String(localized: "Congrats, you're a moderator!") }

    static func subtitle(_ welcome: ModeratorWelcome) -> String {
        if let level = welcome.level {
            return String(localized: "You've reached LVL \(level). Now you help decide what goes on the map.", comment: "Moderator welcome, the level is always 21 or more")
        }
        return String(localized: "You've got the Moderator role. Now you help decide what goes on the map.")
    }
}

/// Oslava, kdyz jezdec poprve ziska Moderaci (2026-12-06): ztmavena mapa, uprostred karta s animovanym
/// podanim rukou (ruce vyjedou ze stran, sevrou se, potrasou si a pada confetti), co ted muze
/// a tlacitko rovnou do Moderace. S Omezit pohyb jen hotove podani rukou bez confetti.
struct ModeratorWelcomeView: View {
    let welcome: ModeratorWelcome
    /// Zavreni okna. True = otevrit Moderaci.
    var close: (Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var confetti: Date?
    @State private var closing = false

    private var notificationsOn: Bool { AlertCenter.shared.settings.allows(.spotToReview) }

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.45 : 0)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .accessibilityHidden(true)

            card
                .scaleEffect(shown ? 1 : 0.86)
                .opacity(shown ? 1 : 0)
                .padding(.horizontal, 20)
        }
        .fontDesign(.rounded)
        .sensoryFeedback(.impact(weight: .light), trigger: shown) { _, new in new }
        .onAppear { withAnimation(.spring(response: 0.42, dampingFraction: 0.8)) { shown = true } }
        #if DEBUG
        // `-moderatorWelcomeOpen`: po 4 s samo tukne na Otevrit moderaci.
        .task {
            guard ProcessInfo.processInfo.arguments.contains("-moderatorWelcomeOpen") else { return }
            try? await Task.sleep(for: .seconds(4))
            finish(open: true)
        }
        #endif
    }

    private var card: some View {
        VStack(spacing: 14) {
            HandshakeIcon(size: 128, animated: !reduceMotion) { confetti = .now }
                .padding(.top, 4)
                .accessibilityHidden(true)

            Text(verbatim: welcome.level.map { "LVL \($0)" } ?? String(localized: "Moderator"))
                .font(.caption.weight(.heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(SpotrColors.box, in: Capsule())

            VStack(spacing: 6) {
                Text(verbatim: ModeratorWelcomeText.title)
                    .font(.title2.weight(.heavy))
                    .multilineTextAlignment(.center)
                Text(verbatim: ModeratorWelcomeText.subtitle(welcome))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 12) {
                row("checkmark.seal.fill", color: SpotrColors.other,
                    title: String(localized: "Approve new and questionable spots"),
                    detail: String(localized: "Look at the photos and decide: on the map or not."))
                row("bell.badge.fill", color: SpotrColors.drop,
                    title: String(localized: "Notifications for spots to review"),
                    detail: notificationsOn
                        ? String(localized: "We'll let you know when a new spot is waiting.")
                        : String(localized: "They're off. Turn them on in Menu > Notifications."))
                if welcome.isRole {
                    row("flag.fill", color: SpotrColors.rail,
                        title: String(localized: "Reported spots and photos"),
                        detail: String(localized: "You decide what stays and what goes."))
                }
            }
            .padding(.vertical, 4)

            VStack(spacing: 4) {
                Button { finish(open: true) } label: {
                    Text("Open moderation")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)

                Button { finish(open: false) } label: {
                    Text("Later")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 22)
        .padding(.bottom, 12)
        .frame(maxWidth: 420)
        .background(Color(.systemBackground), in: RoundedRectangle(cornerRadius: 32, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 24, y: 10)
        // Papirky vyleti od podani rukou a padaji pres kartu.
        .overlay(alignment: .top) {
            if let confetti {
                Confetti(start: confetti, originY: 90, count: 44)
                    .frame(height: 520)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private func row(_ symbol: String, color: Color, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(color == SpotrColors.drop ? SpotrColors.darkGlyph : .white)
                .frame(width: 32, height: 32)
                .background(color, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: title)
                    .font(.subheadline.weight(.heavy))
                Text(verbatim: detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private func finish(open: Bool) {
        guard !closing else { return }
        closing = true
        withAnimation(.easeIn(duration: 0.2)) { shown = false }
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            close(open)
        }
    }
}

/// Podani rukou (od 2026-12-07 hotova ikona Microsoft Fluent Emoji "Handshake", flat, licence MIT,
/// viz THIRD_PARTY_NOTICES.md): ikona vyskoci, trikrat se potrese, nahore bliknou tri carky (zablesk)
/// a padaji papirky. Bez kolecka. Tuk na ikonu prehraje animaci znovu.
struct HandshakeIcon: View {
    var size: CGFloat = 128
    var animated = true
    /// Ruce si prave potrasly (confetti).
    var clasped: () -> Void = {}

    @State private var shown = false
    @State private var shake = 0.0
    @State private var pop = false
    @State private var flash = 0.0
    @State private var squeezes = 0
    @State private var run = 0

    var body: some View {
        ZStack {
            HandshakeFlash(progress: flash)
                .stroke(SpotrColors.box, style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round))
                .opacity(flash > 0.02 ? 1 : 0)

            Image("mod-handshake")
                .resizable()
                .scaledToFit()
                .frame(width: size * 0.8, height: size * 0.8)
                .rotationEffect(.degrees(shake * 8), anchor: .center)
                .offset(y: size * 0.1 + shake * size * 0.03)
                .scaleEffect(shown ? (pop ? 1.12 : 1) : 0.3)
                .opacity(shown ? 1 : 0)
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .onTapGesture { if animated { run += 1 } }
        .sensoryFeedback(.impact(weight: .medium), trigger: squeezes) { _, new in new > 0 }
        .sensoryFeedback(.success, trigger: pop) { _, new in new }
        .task(id: run) {
            guard animated else {
                shown = true
                flash = 1
                return
            }
            await play()
        }
    }

    private func play() async {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            shown = false
            shake = 0
            pop = false
            flash = 0
        }
        squeezes = 0
        try? await Task.sleep(for: .milliseconds(250))
        withAnimation(.spring(response: 0.42, dampingFraction: 0.58)) { shown = true }
        try? await Task.sleep(for: .milliseconds(480))
        // Tri potrasy: nahoru a dolu, s mirnym naklonem.
        for i in 0..<3 {
            squeezes = i + 1
            withAnimation(.easeInOut(duration: 0.12)) { shake = -1 }
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(.easeInOut(duration: 0.12)) { shake = 1 }
            try? await Task.sleep(for: .milliseconds(120))
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { shake = 0 }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.45)) { pop = true }
        withAnimation(.spring(response: 0.34, dampingFraction: 0.55)) { flash = 1 }
        clasped()
        try? await Task.sleep(for: .milliseconds(260))
        withAnimation(.spring(response: 0.4, dampingFraction: 0.75)) { pop = false }
    }
}

/// Tri carky nad podanim rukou jako paprsky z jednoho bodu (prostredni svisle, krajni o 30 stupnu).
/// Pri `progress` 0 nejsou, do 1 vyrostou ven.
private struct HandshakeFlash: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.44)
        let inner = rect.height * 0.27
        let outer = inner + rect.height * 0.14 * max(0, progress)
        var path = Path()
        guard progress > 0.001 else { return path }
        for degrees in [-120.0, -90.0, -60.0] {
            let angle = degrees * .pi / 180
            let direction = CGPoint(x: cos(angle), y: sin(angle))
            path.move(to: CGPoint(x: center.x + direction.x * inner, y: center.y + direction.y * inner))
            path.addLine(to: CGPoint(x: center.x + direction.x * outer, y: center.y + direction.y * outer))
        }
        return path
    }
}
