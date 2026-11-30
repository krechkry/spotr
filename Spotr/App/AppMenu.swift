import SwiftUI

/// Burger menu vlevo nahore: nastaveni a dalsi nabidky, ktere nepatri primo na mapu.
/// Vyjede zleva pres celou obrazovku, zavira se krizkem vlevo nahore nebo tahem doleva.
/// Faze 2 sem prida Ucet (iCloud) a Crew: patri jako prvni sekce nad "Spoty".
/// Do te doby tu nejsou, ani jako "Brzy" (prazdne polozky bez funkce by jen mátly).
struct AppMenu: View {
    /// Zavre menu (s animaci doleva).
    var close: () -> Void
    /// Otevre import mapy (menu se napred zavre).
    var importMap: () -> Void

    @State private var path = NavigationPath()
    /// Jak daleko je menu prstem odtazene doleva.
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section("Spots") {
                    Button {
                        close()
                        importMap()
                    } label: {
                        MenuRow(title: "Import a map", subtitle: "Google My Maps, KML, KMZ, GPX, GeoJSON, CSV", systemImage: "square.and.arrow.down.on.square", tint: .accentColor)
                    }
                }
                Section {
                    // iOS umi prepnout jazyk jen pro jednu appku: Nastaveni > Spotr > Jazyk.
                    // Appka sama jazyk neprepina, jen tam otevre nastaveni.
                    Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                        MenuRow(title: "Language", subtitle: AppInfo.languageName, systemImage: "globe", tint: .green, isExternal: true)
                    }
                } header: {
                    Text("Settings")
                } footer: {
                    Text("Opens iPhone Settings. Pick Language under Apps > Spotr. If it isn't there, add a second language in General > Language & Region.")
                }
                Section("Spotr") {
                    NavigationLink(value: MenuPage.about) {
                        MenuRow(title: "About Spotr", subtitle: AppInfo.versionText, systemImage: "info.circle.fill", tint: .gray)
                    }
                    Link(destination: AppInfo.privacyURL) {
                        MenuRow(title: "Privacy policy", subtitle: nil, systemImage: "hand.raised.fill", tint: .blue, isExternal: true)
                    }
                }
            }
            .navigationTitle("Menu")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: MenuPage.self) { page in
                switch page {
                case .about: AboutView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: close) {
                        Image(systemName: "xmark")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("Close")
                }
            }
        }
        .fontDesign(.rounded)
        .offset(x: dragOffset)
        // Tah doleva menu zavre (jen na hlavni strance, v O appce tah doprava vraci zpet).
        .simultaneousGesture(
            DragGesture(minimumDistance: 20)
                .onChanged { value in
                    guard path.isEmpty, abs(value.translation.width) > abs(value.translation.height) else { return }
                    dragOffset = min(0, value.translation.width)
                }
                .onEnded { value in
                    guard path.isEmpty, dragOffset < 0 else { return }
                    if value.translation.width < -90 || value.predictedEndTranslation.width < -220 {
                        close()
                    } else {
                        withAnimation(.snappy(duration: 0.25)) { dragOffset = 0 }
                    }
                }
        )
        .accessibilityAddTraits(.isModal)
    }
}

private enum MenuPage: Hashable {
    case about
}

private struct MenuRow: View {
    let title: LocalizedStringKey
    let subtitle: String?
    let systemImage: String
    let tint: Color
    var isExternal = false

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .foregroundStyle(Color.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(Color(uiColor: .secondaryLabel))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if isExternal {
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.tertiary)
            }
        }
        .contentShape(Rectangle())
    }
}

/// O appce: co to je, verze, licence a odkazy.
private struct AboutView: View {
    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Image(uiImage: AppInfo.icon)
                        .resizable()
                        .frame(width: 84, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                        .accessibilityHidden(true)
                    Text(verbatim: "Spotr")
                        .font(.title.weight(.heavy))
                    Text(AppInfo.versionText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("A free community map of street spots for BMX, skate, scoot and inline. No ads, no subscriptions, nothing locked. Spot data belongs to the community.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            Section {
                Link(destination: AppInfo.sourceURL) {
                    LabeledContent("Source code") {
                        Image(systemName: "arrow.up.right").font(.footnote.weight(.bold))
                    }
                }
                Link(destination: AppInfo.feedbackURL) {
                    LabeledContent("Ideas and bugs") {
                        Image(systemName: "arrow.up.right").font(.footnote.weight(.bold))
                    }
                }
                Link(destination: AppInfo.privacyURL) {
                    LabeledContent("Privacy policy") {
                        Image(systemName: "arrow.up.right").font(.footnote.weight(.bold))
                    }
                }
            } footer: {
                Text("The code is open source under GPLv3. The name, icon and art are reserved.")
            }
        }
        .navigationTitle("About Spotr")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
    }
}

enum AppInfo {
    static let sourceURL = URL(string: "https://github.com/krechkry/spotr")!
    static let feedbackURL = URL(string: "https://github.com/krechkry/spotr/issues")!
    static let privacyURL = URL(string: "https://github.com/krechkry/spotr/blob/main/docs/privacy.md")!

    /// "Version 0.1 (3)"
    static var versionText: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        return String(localized: "Version \(version) (\(build))")
    }

    /// Jazyk, ve kterem appka prave bezi ("Čeština", "English").
    static var languageName: String {
        let code = Bundle.main.preferredLocalizations.first ?? "en"
        let name = Locale(identifier: code).localizedString(forLanguageCode: code) ?? code
        return name.prefix(1).uppercased() + name.dropFirst()
    }

    /// Ikona appky (z asset katalogu se neda nacist jmenem, bere se z Info.plist).
    static var icon: UIImage {
        let icons = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any]
        let primary = icons?["CFBundlePrimaryIcon"] as? [String: Any]
        let name = (primary?["CFBundleIconFiles"] as? [String])?.last ?? "AppIcon"
        return UIImage(named: name) ?? UIImage(named: "AppIcon") ?? UIImage()
    }
}
