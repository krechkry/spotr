import SwiftUI

/// Prvni spusteni: prezdivka a "Na cem jezdis?" (hlavni sport a dalsi). Jde preskocit, zmenit
/// se da v menu > Ucet. Stavajici uzivatele ho uvidi jednou po aktualizaci (priznak jeste nemaji).
enum Onboarding {
    static let doneKey = "onboarding.done"

    /// Ma se ukazat? V Debug buildu ne, kdyz appka bezi s testovacimi argumenty (screenshoty,
    /// zkouseni v simulatoru), ledaze je mezi nimi `-onboarding`.
    static var shouldShow: Bool {
        let args = ProcessInfo.processInfo.arguments
        #if DEBUG
        if args.contains("-onboarding") { return true }
        let testArgs = args.dropFirst().filter { $0.hasPrefix("-") && !$0.hasPrefix("-NS") && !$0.hasPrefix("-Apple") && !$0.hasPrefix("-com.apple") }
        if !testArgs.isEmpty { return false }
        #endif
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return false }
        return !UserDefaults.standard.bool(forKey: doneKey)
    }

    static func markDone() {
        UserDefaults.standard.set(true, forKey: doneKey)
    }
}

struct OnboardingView: View {
    var finish: () -> Void

    @State private var nickname = CloudSync.shared.nickname
    @State private var sports = CloudSync.shared.sports
    @FocusState private var isTyping: Bool

    var body: some View {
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
                Button("Skip", action: skip)
                    .font(.subheadline.weight(.semibold))
                    .padding(.vertical, 6)
                Text("You can change this anytime in menu > Account.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            .background(.bar)
        }
        .fontDesign(.rounded)
        .background(Color(uiColor: .systemBackground))
    }

    private func save() {
        CloudSync.shared.setNickname(nickname)
        CloudSync.shared.setSports(sports)
        Onboarding.markDone()
        finish()
    }

    private func skip() {
        Onboarding.markDone()
        finish()
    }
}
