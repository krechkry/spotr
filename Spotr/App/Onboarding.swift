import SwiftUI

/// Prvni spusteni: prezdivka a "Na cem jezdis?" (hlavni sport a dalsi). Neda se preskocit
/// (od 2026-12-01): bez prezdivky a hlavniho sportu nejde dal. Zmenit se da v menu > Ucet. Stavajici uzivatele ho uvidi jednou po aktualizaci (priznak jeste nemaji).
enum Onboarding {
    static let doneKey = "onboarding.done"

    /// Ma se ukazat? V Debug buildu ne, kdyz appka bezi s testovacimi argumenty (screenshoty,
    /// zkouseni v simulatoru), ledaze je mezi nimi `-onboarding`.
    static var shouldShow: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-onboarding") { return true }
        #endif
        if isTestRun { return false }
        return !UserDefaults.standard.bool(forKey: doneKey)
    }

    /// Testy, nebo v Debug buildu zkouseni s argumenty: onboarding ani navody neukazovat.
    static var isTestRun: Bool {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return true }
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        let testArgs = args.dropFirst().filter { $0.hasPrefix("-") && !$0.hasPrefix("-NS") && !$0.hasPrefix("-Apple") && !$0.hasPrefix("-com.apple") }
        if !testArgs.isEmpty && !args.contains("-onboarding") { return true }
        #endif
        return false
    }

    static func markDone() {
        UserDefaults.standard.set(true, forKey: doneKey)
    }
}

struct OnboardingView: View {
    /// Rovnou druhy krok (navod "Poloha u fotek"): stavajici uzivatel po aktualizaci.
    var onlyPhotoLocation = false
    var finish: () -> Void

    /// Druhy krok: navod, jak zapnout polohu u fotek.
    @State private var isOnPhotoLocation = false
    @State private var nickname = CloudSync.shared.nickname
    @State private var sports = CloudSync.shared.sports
    @FocusState private var isTyping: Bool

    var body: some View {
        if isOnPhotoLocation || onlyPhotoLocation {
            PhotoLocationGuideView {
                PhotoLocationGuide.markIntroSeen()
                finish()
            }
            .transition(.move(edge: .trailing))
        } else {
            profile
        }
    }

    private var profile: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 10) {
                    Image(systemName: "mappin.and.ellipse")
                        .font(.system(size: 34, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 64, height: 64)
                        .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .accessibilityHidden(true)
                    Text("Welcome to Spotr")
                        .font(.largeTitle.weight(.heavy))
                    Text("Street spots for everyone who rides. Two quick questions, then the map.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Your nickname")
                        .font(.title3.weight(.heavy))
                    TextField("Nickname", text: $nickname)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .submitLabel(.done)
                        .focused($isTyping)
                        .limitedText($nickname, .nickname)
                        .modifier(FieldBox())
                    Text("Your crew sees it next to the spots, photos and ratings you add. No registration.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("What do you ride?")
                        .font(.title3.weight(.heavy))
                    SportPicker(selection: $sports)
                    Text("Spotr shows things for your sport first, like tricks already done on a spot and video parts.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 40)
            .padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .keyboardHideButton()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 6) {
                Button(action: save) {
                    Text("Let's ride")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .disabled(!isReady)
                Text(isReady ? String(localized: "You can change this anytime in menu > Account.") : missingHint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(.bar)
        }
        .fontDesign(.rounded)
        .background(Color(uiColor: .systemBackground))
    }

    private var trimmedNickname: String { nickname.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// Prezdivka a aspon jeden sport (prvni = hlavni). Nic dalsiho neni potreba.
    private var isReady: Bool { !trimmedNickname.isEmpty && !sports.isEmpty }

    private var missingHint: String {
        if trimmedNickname.isEmpty && sports.isEmpty { return String(localized: "Pick a nickname and tap what you ride.") }
        if trimmedNickname.isEmpty { return String(localized: "Pick a nickname, any will do.") }
        return String(localized: "Tap what you ride.")
    }

    private func save() {
        guard isReady else { return }
        CloudSync.shared.setNickname(trimmedNickname)
        CloudSync.shared.setSports(sports)
        Onboarding.markDone()
        BadgeTracker.shared.onboardingFinished()
        // Dal navod na polohu u fotek (jen jednou, kdo ho uz videl, jde rovnou na mapu).
        if PhotoLocationGuide.shouldShowIntro {
            withAnimation { isOnPhotoLocation = true }
        } else {
            finish()
        }
    }
}
