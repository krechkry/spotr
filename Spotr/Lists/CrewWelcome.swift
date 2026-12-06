import SwiftUI
import UIKit

/// Okno po prijeti pozvanky do crew (od 2026-12-06): "Jsi clenem crew NAZEV, juchu!" a kde co najdes.
/// Filtr crew na mape se sam nezapina, jezdec si ho zapne, az bude chtit.
struct CrewWelcomeCard: View {
    let crewName: String
    var close: () -> Void

    @State private var shown = false
    private let orange = Color(red: 0.96, green: 0.55, blue: 0.15)

    private var title: String {
        crewName.isEmpty
            ? String(localized: "You're in the crew, woohoo!")
            : String(localized: "You're in the crew \(crewName), woohoo!")
    }

    var body: some View {
        ZStack {
            Color.black.opacity(shown ? 0.35 : 0)
                .ignoresSafeArea()
                .onTapGesture(perform: hide)
            if shown {
                card
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
            }
        }
        .onAppear {
            withAnimation(.spring(duration: 0.4, bounce: 0.35)) { shown = true }
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private var card: some View {
        VStack(spacing: 18) {
            Image(systemName: "person.3.fill")
                .font(.system(size: 30, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 72, height: 72)
                .background(orange, in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(.title2.weight(.heavy))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 14) {
                hint(icon: Image(systemName: "line.3.horizontal").font(.body.weight(.semibold)),
                     text: Text("The crew's lists are in the menu > Crews."))
                hint(icon: Image(systemName: "map.fill").font(.body.weight(.semibold)),
                     text: Text("Crew spots on the map: open the crew and tap Show the crew on the map. The filter (funnel at the top) turns it off again."))
            }
            Button(action: hide) {
                Text("Let's ride")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(orange)
        }
        .padding(24)
        .frame(maxWidth: 360)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 20, y: 8)
        .padding(28)
    }

    private func hint(icon: some View, text: Text) -> some View {
        HStack(alignment: .top, spacing: 12) {
            icon
                .foregroundStyle(orange)
                .frame(width: 26)
                .accessibilityHidden(true)
            text
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    private func hide() {
        guard shown else { return }
        withAnimation(.easeIn(duration: 0.2)) { shown = false }
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            close()
        }
    }
}

/// Okno s uvitanim ve vlastnim okne nad vsim (i nad otevrenym menu nebo kartou spotu),
/// pozvanka totiz muze prijit kdykoli z jine appky.
@MainActor
enum CrewWelcomeWindow {
    private static var window: UIWindow?

    static func show(crewName: String) {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return }
        hide()
        let host = UIHostingController(rootView: CrewWelcomeCard(crewName: crewName) { hide() })
        host.view.backgroundColor = .clear
        let w = UIWindow(windowScene: scene)
        w.windowLevel = .alert
        w.rootViewController = host
        w.isHidden = false
        window = w
    }

    static func hide() {
        window?.isHidden = true
        window = nil
    }
}
