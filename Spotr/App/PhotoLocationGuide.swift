import SwiftUI

/// Navod "Zapni polohu u fotek" (od 2026-12-01): v onboardingu (i jednou po aktualizaci), v menu a jako tip
/// pri pridavani spotu. Jestli ma Fotoaparat polohu zapnutou, iOS appce nerekne, proto si appka
/// pamatuje jen to, ze uz nekdy videla moji fotku s polohou (datum, ne polohu).
enum PhotoLocationGuide {
    private static let introKey = "photoLocation.introSeen"
    private static let tipKey = "photoLocation.tipDismissed"
    private static let lastLocatedKey = "photoLocation.lastLocated"

    /// Ukazat obrazovku jednou: novym v onboardingu, stavajicim po aktualizaci.
    static var shouldShowIntro: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-onboardingLocationTip") { return true }
        #endif
        guard !Onboarding.isTestRun else { return false }
        return !UserDefaults.standard.bool(forKey: introKey)
    }

    static func markIntroSeen() { UserDefaults.standard.set(true, forKey: introKey) }

    static var isTipDismissed: Bool { UserDefaults.standard.bool(forKey: tipKey) }
    static func dismissTip() { UserDefaults.standard.set(true, forKey: tipKey) }

    /// Appka uz nekdy videla moji fotku s polohou (pak se tip uz nikdy neukaze).
    /// Klic zustava z buildu 14, kde se ukladalo datum posledni takove fotky.
    static var hasSeenLocatedPhoto: Bool { UserDefaults.standard.object(forKey: lastLocatedKey) != nil }

    /// Prisla moje fotka s polohou: poloha u fotek je zapnuta.
    static func noteLocatedPhoto() {
        guard !hasSeenLocatedPhoto else { return }
        UserDefaults.standard.set(Date(), forKey: lastLocatedKey)
    }
}

/// Obsah navodu: proc a jak, kroky jako radky s ikonkami, tlacitko do Nastaveni.
struct PhotoLocationGuideView: View {
    /// Hotovo / Pozdeji.
    var finish: () -> Void

    @Environment(\.scenePhase) private var scenePhase
    @State private var openedSettings = false
    @State private var cameBack = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "location.circle.fill")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .accessibilityHidden(true)
                    Text("Turn on location for photos")
                        .font(.largeTitle.weight(.heavy))
                        .fixedSize(horizontal: false, vertical: true)
                    Text("Lots of people don't know it's off. With it, adding spots is way faster.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 12) {
                    GuideRow(systemImage: "mappin.and.ellipse", tint: .accentColor, text: "A spot from a photo puts itself on the map.")
                    GuideRow(systemImage: "checkmark.seal.fill", tint: .green, text: "A photo taken right at the spot gives it Verified on site.")
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("How to turn it on")
                        .font(.title3.weight(.heavy))
                    VStack(spacing: 0) {
                        StepRow(number: 1, systemImage: "gearshape.fill", tint: .gray, text: "Settings")
                        Divider().padding(.leading, 62)
                        StepRow(number: 2, systemImage: "hand.raised.fill", tint: .blue, text: "Privacy & Security")
                        Divider().padding(.leading, 62)
                        StepRow(number: 3, systemImage: "location.fill", tint: .blue, text: "Location Services")
                        Divider().padding(.leading, 62)
                        StepRow(number: 4, systemImage: "camera.fill", tint: .gray, text: "Camera")
                        Divider().padding(.leading, 62)
                        StepRow(number: 5, systemImage: "checkmark", tint: .green, text: "While Using the App + Precise Location on")
                    }
                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }

                Label("Spotr only uses a photo's location to place the pin. The saved photo has no location and nothing is shared.", systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.top, 32)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 8) {
                Button {
                    openedSettings = true
                    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                } label: {
                    Text("Open Settings")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                Button(cameBack ? "Done" : "Later", action: finish)
                    .font(.headline)
                    .padding(.vertical, 4)
                Text("Settings open on Spotr's page. Apple doesn't let apps jump straight to Camera, so go back to the main Settings page and follow the steps.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(.bar)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && openedSettings { cameBack = true }
        }
        .fontDesign(.rounded)
        .background(Color(uiColor: .systemBackground))
    }
}

/// Navod jako samostatne okno (z menu a z tipu u fotky bez polohy).
struct PhotoLocationGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PhotoLocationGuideView { dismiss() }
            .presentationDragIndicator(.visible)
    }
}

private struct GuideRow: View {
    let systemImage: String
    let tint: Color
    let text: LocalizedStringKey

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 30)
                .accessibilityHidden(true)
            Text(text)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Jeden krok v Nastaveni: cislo, ikonka jako v Nastaveni a nazev polozky.
private struct StepRow: View {
    let number: Int
    let systemImage: String
    let tint: Color
    let text: LocalizedStringKey

    var body: some View {
        HStack(spacing: 12) {
            Text("\(number)")
                .font(.footnote.weight(.heavy))
                .foregroundStyle(.secondary)
                .frame(width: 14)
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(tint, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .accessibilityHidden(true)
            Text(text)
                .font(.body.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if number < 5 {
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
}
