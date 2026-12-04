import SwiftUI

/// Jazyk appky vybrany primo ve Spotru (od 2026-12-04, build 23). Driv radek Jazyk v menu jen
/// otevrel Nastaveni iPhonu, jenze iOS od verze 18 odkaz na stranku appky casto ignoruje a ukaze
/// posledni otevrenou stranku Nastaveni (Krystofa tak "hodil" do polohy u fotek). Volba se uklada
/// do stejneho klice `AppleLanguages`, ktery pouziva i Nastaveni > Aplikace > Spotr > Jazyk, takze
/// obe cesty vedou ke stejnemu vysledku. Projevi se po novem spusteni appky.
enum AppLanguage: String, CaseIterable, Identifiable {
    /// Podle jazyka telefonu (zadny vlastni jazyk appky).
    case system
    case czech = "cs"
    case english = "en"

    var id: String { rawValue }

    /// Kod jazyka, ktery se zapise do `AppleLanguages` (nic u Podle telefonu).
    var code: String? { self == .system ? nil : rawValue }

    /// Jazyky, ve kterych Spotr umi (anglictina je vychozi).
    static let available = ["cs", "en"]

    /// Co je vybrane podle ulozeneho vlastniho jazyka appky (`["cs-CZ"]` = cestina, nic = podle telefonu).
    static func choice(fromOverride languages: [String]?) -> AppLanguage {
        guard let first = languages?.first else { return .system }
        switch baseCode(first) {
        case "cs": return .czech
        case "en": return .english
        default: return .system
        }
    }

    /// Jazyk, ve kterem Spotr pobezi: vlastni volba, jinak prvni jazyk telefonu, ktery Spotr umi,
    /// jinak anglictina (stejne jako to dela iOS).
    static func resolved(_ choice: AppLanguage, phoneLanguages: [String]) -> String {
        if let code = choice.code { return code }
        return phoneLanguages.lazy.map(baseCode).first { available.contains($0) } ?? "en"
    }

    /// "cs-CZ" > "cs", "zh-Hans-CN" > "zh".
    static func baseCode(_ language: String) -> String {
        String(language.prefix { $0 != "-" && $0 != "_" }).lowercased()
    }
}

/// Ulozeni volby v nastaveni appky.
enum LanguageSetting {
    static let key = "AppleLanguages"

    /// Jazyk, ve kterem appka prave bezi (zmena se projevi az po novem spusteni).
    static let running = AppLanguage.baseCode(Bundle.main.preferredLocalizations.first ?? "en")

    /// Vlastni jazyk appky (jen z nastaveni appky, ne jazyky telefonu).
    static var override: [String]? {
        guard let id = Bundle.main.bundleIdentifier else { return nil }
        return UserDefaults.standard.persistentDomain(forName: id)?[key] as? [String]
    }

    /// Jazyky telefonu (bez vlastniho jazyka appky).
    static var phoneLanguages: [String] {
        UserDefaults.standard.persistentDomain(forName: UserDefaults.globalDomain)?[key] as? [String]
            ?? Locale.preferredLanguages
    }

    static var current: AppLanguage { AppLanguage.choice(fromOverride: override) }

    static func set(_ choice: AppLanguage) {
        if let code = choice.code {
            UserDefaults.standard.set([code], forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }

    /// Pobezi Spotr po novem spusteni v jinem jazyce nez ted?
    static func needsRestart(after choice: AppLanguage) -> Bool {
        AppLanguage.resolved(choice, phoneLanguages: phoneLanguages) != running
    }
}

/// Stranka Jazyk v menu: Podle telefonu / Cestina / English. Dole zalozni cesta pres Nastaveni iPhonu.
struct LanguagePage: View {
    @State private var choice = LanguageSetting.current

    var body: some View {
        List {
            Section {
                ForEach(AppLanguage.allCases) { language in
                    Button {
                        choice = language
                        LanguageSetting.set(language)
                    } label: {
                        HStack {
                            title(of: language)
                                .foregroundStyle(Color.primary)
                            Spacer()
                            if choice == language {
                                Image(systemName: "checkmark")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.tint)
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .accessibilityAddTraits(choice == language ? .isSelected : [])
                }
            } footer: {
                Text("Same as iPhone uses the first language of your iPhone that Spotr speaks, otherwise English.")
            }

            if LanguageSetting.needsRestart(after: choice) {
                Section {
                    Label {
                        Text("To switch the language, close Spotr and open it again: swipe up from the bottom edge, then swipe Spotr up and away.")
                    } icon: {
                        Image(systemName: "arrow.clockwise")
                            .foregroundStyle(.orange)
                    }
                    .font(.subheadline)
                }
            }

            Section {
                Button("Open iPhone Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
            } header: {
                Text("Or in iPhone Settings")
            } footer: {
                Text("In iPhone Settings go to Apps > Spotr > Language. If Settings opens on a different page, tap back until you reach the main Settings page, then go to Apps > Spotr.")
            }
        }
        .navigationTitle("Language")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
    }

    /// Cestina a English vzdy ve svem jazyce (at je jazyk najde i ten, kdo nerozumi tomu druhemu).
    @ViewBuilder private func title(of language: AppLanguage) -> some View {
        switch language {
        case .system: Text("Same as iPhone")
        case .czech: Text(verbatim: "Čeština")
        case .english: Text(verbatim: "English")
        }
    }
}
