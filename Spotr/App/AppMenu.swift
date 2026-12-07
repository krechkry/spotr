import SwiftUI
import SwiftData

/// Burger menu vlevo nahore. Vyjede zleva pres celou obrazovku, zavira se krizkem vlevo nahore
/// nebo tahem doleva. Od 2026-12-01 hrave ve stylu mapy: nahore karta mojeho profilu (profilovka,
/// prezdivka, level a body), pod ni barevne radky v pinech (seznamy, crew, fotky ke schvaleni,
/// uspechy, zebricek) a nastaveni nenapadne dole (ucet, upozorneni, jazyk, import mapy...).
struct AppMenu: View {
    /// Zavre menu (s animaci doleva).
    var close: () -> Void
    /// Otevre import mapy (menu se napred zavre).
    var importMap: () -> Void
    /// Ukaze seznam na mape (menu se zavre).
    var showList: (UUID) -> Void = { _ in }
    /// Ukaze vsechny spoty crew na mape (menu se zavre).
    var showCrew: (UUID) -> Void = { _ in }
    /// Otevrit rovnou stranku (napr. Seznamy po prijeti pozvanky do crew).
    var startPage: MenuPage? = nil
    /// Filtr mapy (Moje importy > Schovat z mapy).
    var filter: Binding<SpotFilter> = .constant(SpotFilter())

    @Query private var lists: [SpotList]
    @Query private var crews: [SpotCrew]
    @Query private var spots: [Spot]

    @State private var path = NavigationPath()
    /// Jak daleko je menu prstem odtazene doleva.
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 18) {
                    ProfileCard()

                    // Polozky pod sebou pres celou sirku (Krystof: radky misto velkych dlazdic).
                    VStack(spacing: 10) {
                        NavigationLink(value: MenuPage.lists) {
                            MenuWideTile(title: "Lists", subtitle: listsSubtitle, systemImage: "bookmark.fill", color: SpotrColors.trans)
                        }
                        NavigationLink(value: MenuPage.crews) {
                            MenuWideTile(title: "Crews", subtitle: crewsSubtitle, systemImage: "person.3.fill", color: Color(red: 0.96, green: 0.55, blue: 0.15),
                                         image: crews.sorted { $0.name < $1.name }.lazy.compactMap { CrewImage.image(for: $0) }.first)
                        }
                        NavigationLink(value: MenuPage.pending) {
                            MenuWideTile(title: "Photos to approve", subtitle: pendingSubtitle, systemImage: "photo.badge.checkmark.fill", color: Color(red: 0.91, green: 0.33, blue: 0.55), badge: community.pending.count)
                        }
                        NavigationLink(value: MenuPage.badges) {
                            MenuWideTile(title: "Achievements", subtitle: badgesSubtitle, systemImage: "", glyph: "badge-topSpot", color: SpotrColors.drop)
                        }
                        NavigationLink(value: MenuPage.leaderboard) {
                            MenuWideTile(title: "Leaderboard", subtitle: leaderboardSubtitle, systemImage: "trophy.fill", color: SpotrColors.box)
                        }
                    }
                    .buttonStyle(PressableStyle())

                    // Role Moderator (7 tuknuti v O appce) nebo sama od LVL 21 (od 2026-12-06).
                    if community.canModerate {
                        NavigationLink(value: MenuPage.moderation) {
                            MenuWideTile(title: "Moderation", subtitle: nil, systemImage: "flag.fill", color: SpotrColors.rail)
                        }
                        .buttonStyle(PressableStyle())
                    }

                    // Nastaveni nenapadne dole: maly sedy seznam bez barevnych ikon.
                    VStack(spacing: 0) {
                        NavigationLink(value: MenuPage.account) {
                            SettingsRow(title: "Account", value: accountSubtitle, systemImage: "person.crop.circle")
                        }
                        Divider().padding(.leading, 44)
                        NavigationLink(value: MenuPage.notifications) {
                            SettingsRow(title: "Notifications", value: notificationsValue, systemImage: "bell")
                        }
                        Divider().padding(.leading, 44)
                        NavigationLink(value: MenuPage.photoLocation) {
                            SettingsRow(title: "Photo location", value: nil, systemImage: "location.viewfinder")
                        }
                        Divider().padding(.leading, 44)
                        // Jazyk se vybira primo ve Spotru (odkaz do Nastaveni iPhonu iOS casto otevre jinou stranku).
                        NavigationLink(value: MenuPage.language) {
                            SettingsRow(title: "Language", value: AppInfo.languageName, systemImage: "globe")
                        }
                        Divider().padding(.leading, 44)
                        // Import mapy jen jako maly radek (na mape je velke plus, ktere ho umi taky).
                        Button {
                            close()
                            importMap()
                        } label: {
                            SettingsRow(title: "Import a map", value: nil, systemImage: "square.and.arrow.down.on.square")
                        }
                        Divider().padding(.leading, 44)
                        NavigationLink(value: MenuPage.imports) {
                            SettingsRow(title: "My imports", value: importsValue, systemImage: "tray.full")
                        }
                        Divider().padding(.leading, 44)
                        NavigationLink(value: MenuPage.rules) {
                            SettingsRow(title: "Community rules", value: nil, systemImage: "checkmark.shield")
                        }
                        if !community.blockedUsers.isEmpty {
                            Divider().padding(.leading, 44)
                            NavigationLink(value: MenuPage.blocked) {
                                SettingsRow(title: "Blocked riders", value: "\(community.blockedUsers.count)", systemImage: "hand.raised.slash")
                            }
                        }
                        Divider().padding(.leading, 44)
                        Link(destination: AppInfo.privacyURL) {
                            SettingsRow(title: "Privacy policy", value: nil, systemImage: "hand.raised", isExternal: true)
                        }
                        Divider().padding(.leading, 44)
                        NavigationLink(value: MenuPage.about) {
                            SettingsRow(title: "About Spotr", value: AppInfo.versionText, systemImage: "info.circle")
                        }
                    }
                    .buttonStyle(.plain)
                    .background(Color(uiColor: .systemBackground).opacity(0.7), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .padding(.top, 14)
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 30)
            }
            .background(MenuBackground())
            .navigationTitle("Menu")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: MenuPage.self) { page in
                switch page {
                case .about: AboutView()
                case .account: AccountView()
                case .lists: ListsView(showOnMap: showList)
                case .list(let id): ListDetailView(listID: id, showOnMap: showList)
                case .crews: CrewsView(showOnMap: showCrew)
                case .crew(let id): CrewDetailView(crewID: id, showOnMap: showCrew)
                case .pending: PendingPhotosView()
                case .leaderboard: LeaderboardView()
                case .badges: AchievementsView()
                case .rules: CommunityRulesPage()
                case .blocked: BlockedUsersView()
                case .moderation: ModerationView()
                case .notifications: AlertSettingsView()
                case .photoLocation: MenuPhotoLocationPage()
                case .language: LanguagePage()
                case .imports: ImportsView(filter: filter)
                case .importSource(let name): ImportDetailView(name: name, filter: filter)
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
        .onAppear {
            if let startPage, path.isEmpty { path.append(startPage) }
            BadgeTracker.shared.refresh()
        }

    }

    private var community: Community { Community.shared }

    private var pendingSubtitle: String {
        community.pending.isEmpty
            ? String(localized: "Photos riders add to your shared spots")
            : CountText.photos(community.pending.count)
    }

    private var leaderboardSubtitle: String {
        if let rank = community.myRank {
            return String(localized: "#\(rank) in the leaderboard", comment: "My place in the leaderboard, on the profile card")
        }
        return String(localized: "Riders who share the most")
    }

    private var badgesSubtitle: String {
        String(localized: "\(Badge.earnedLevels(BadgeTracker.shared.stats)) of \(Badge.totalLevels) levels", comment: "Achievements tile in the menu")
    }

    /// Pocet importu u Moje importy (nic, kdyz zadny neni).
    private var importsValue: String? {
        let myID = CloudSync.shared.myID
        let count = Set(spots.lazy.filter { ImportLibrary.isImported($0, myID: myID) }.map(\.importSource)).count
        return count > 0 ? "\(count)" : nil
    }

    /// U Upozorneni jen "vypnuto", kdyz jsou vypnuta.
    private var notificationsValue: String? {
        AlertCenter.shared.settings.isOn ? nil : String(localized: "Off")
    }

    /// U Uctu jen stav iCloudu, kdyz neni v poradku (prezdivka je nahore v profilu).
    private var accountSubtitle: String? {
        switch CloudSync.shared.status {
        case .noAccount: String(localized: "without iCloud")
        case .failed: String(localized: "iCloud sync paused")
        default: nil
        }
    }

    private var listsSubtitle: String {
        guard !lists.isEmpty else { return String(localized: "Your lists of spots") }
        return CountText.lists(lists.count)
    }

    private var crewsSubtitle: String {
        guard !crews.isEmpty else { return String(localized: "Share spots with your crew, invite once") }
        return crews.map(\.name).sorted().joined(separator: ", ")
    }
}

/// Karta mojeho profilu nahore v menu: profilovka, prezdivka, sporty a level s body. Cisto, bez
/// ozdob (Krystof: ne letak na detskou oslavu). Tuk na jmeno otevre Uspechy, tuk na level zebricek
/// (i s mym mistem, kdyz ho zname).
private struct ProfileCard: View {
    private var sync: CloudSync { .shared }
    private var tracker: BadgeTracker { .shared }
    private var rank: Int? { Community.shared.myRank }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink(value: MenuPage.badges) {
                HStack(alignment: .center, spacing: 14) {
                    RiderAvatar(size: 64)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(sync.nickname.isEmpty ? String(localized: "Rider") : sync.nickname)
                            .font(.title.weight(.heavy))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        HStack(spacing: 8) {
                            ForEach(sync.sports.prefix(3)) { sport in
                                SportIcon(sport: sport, size: 22)
                            }
                        }
                        .foregroundStyle(.primary.opacity(0.6))
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.heavy))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())

            NavigationLink(value: MenuPage.leaderboard) {
                VStack(alignment: .leading, spacing: 10) {
                    LevelProgress(points: tracker.points, compact: true, animatesGain: true)
                    HStack(spacing: 6) {
                        Image(systemName: "trophy.fill")
                            .font(.caption.weight(.bold))
                        Text(rank.map { String(localized: "#\($0) in the leaderboard", comment: "My place in the leaderboard, on the profile card") } ?? String(localized: "Leaderboard"))
                            .font(.subheadline.weight(.heavy))
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.heavy))
                    }
                    .foregroundStyle(SpotrColors.darkGlyph)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(SpotrColors.drop.opacity(0.85), in: Capsule())
                }
                .padding(.top, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
        }
        .padding(18)
        .foregroundStyle(.primary)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(uiColor: .systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        }
    }
}

/// Radek menu pres celou sirku: ikonka v pinu, nazev, kratky popis, pripadne cislo (fotky ke schvaleni).
private struct MenuWideTile: View {
    let title: LocalizedStringKey
    let subtitle: String?
    let systemImage: String
    /// Vlastni silueta misto systemoveho symbolu (uspechy).
    var glyph: String? = nil
    let color: Color
    var badge = 0
    /// Fotka misto ikonky (obrazek crew).
    var image: UIImage? = nil

    var body: some View {
        HStack(spacing: 14) {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .allowedDynamicRange(.standard)
                    .scaledToFill()
                    .frame(width: 40, height: 40)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(color, lineWidth: 2))
            } else if let glyph {
                GlyphPin(glyph: glyph, color: color, size: 40)
            } else {
                MenuPinIcon(systemImage: systemImage, color: color, size: 40)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
            if badge > 0 {
                Text("\(badge)")
                    .font(.footnote.weight(.heavy))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(SpotrColors.rail, in: Capsule())
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.heavy))
                .foregroundStyle(color == SpotrColors.drop ? SpotrColors.darkGlyph : color)
        }
        .padding(14)
        .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1.5))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// Ikonka v pinu z mapy (stejny tvar jako odznaky a typy spotu).
private struct MenuPinIcon: View {
    let systemImage: String
    let color: Color
    var size: CGFloat = 40

    var body: some View {
        ZStack(alignment: .top) {
            PinShape()
                .fill(color.gradient)
                .overlay(PinShape().stroke(.white, lineWidth: 2.5))
                .shadow(color: color.opacity(0.35), radius: 3, y: 2)
            Image(systemName: systemImage)
                .font(.system(size: size * 0.42, weight: .bold))
                .foregroundStyle(color == SpotrColors.drop ? SpotrColors.darkGlyph : .white)
                .frame(width: size, height: size * 0.78)
        }
        .frame(width: size, height: size * 1.17)
        .accessibilityHidden(true)
    }
}

/// Nenapadny radek nastaveni dole v menu.
/// Navod "Poloha u fotek" v menu: Hotovo / Pozdeji vrati zpet do menu.
private struct MenuPhotoLocationPage: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        PhotoLocationGuideView { dismiss() }
            .navigationBarTitleDisplayMode(.inline)
    }
}

private struct SettingsRow: View {
    let title: LocalizedStringKey
    let value: String?
    let systemImage: String
    var isExternal = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 22)
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary.opacity(0.75))
            Spacer(minLength: 8)
            if let value {
                Text(value)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Image(systemName: isExternal ? "arrow.up.right" : "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

/// Pozadi menu: ztlumena barva mapy (jako Apple mapa ve Spotru).
private struct MenuBackground: View {
    var body: some View {
        LinearGradient(colors: [Color(red: 0.95, green: 0.97, blue: 0.94), Color(red: 0.93, green: 0.95, blue: 0.97)], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
    }
}

/// Mirne zmacknuti dlazdice pri tuknuti.
private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}

/// O appce: co to je, verze, licence a odkazy.
private struct AboutView: View {
    @State private var versionTaps = 0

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
                        // 7 tuknuti zapne (nebo vypne) moderatorsky pohled v menu.
                        .onTapGesture {
                            versionTaps += 1
                            if versionTaps >= 7 {
                                versionTaps = 0
                                Community.shared.isModerator.toggle()
                            }
                        }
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
            Section {
                NavigationLink {
                    ElevationSourcesView()
                } label: {
                    Text("Elevation map data")
                }
                NavigationLink {
                    OpenSourceLicensesView()
                } label: {
                    Text("Open source licences")
                }
            } footer: {
                Text("Maps and satellite: Apple Maps. Elevation map: Terrain Tiles by Mapzen on AWS Open Data (USGS, EU-DEM, Copernicus and more).")
            }
        }
        .navigationTitle("About Spotr")
        .navigationBarTitleDisplayMode(.inline)
        .fontDesign(.rounded)
    }
}

/// Licence cizich veci v appce (2026-12-07): ikonka podani rukou v oslave moderatora je Microsoft
/// Fluent Emoji pod licenci MIT, ta chce text licence u kazde kopie. Stejny text je v THIRD_PARTY_NOTICES.md.
private struct OpenSourceLicensesView: View {
    private static let fluentURL = URL(string: "https://github.com/microsoft/fluentui-emoji")!

    var body: some View {
        List {
            Section {
                Text("The handshake in the moderator welcome is the Handshake emoji from Microsoft Fluent Emoji, used unchanged under the MIT License.")
                Link(destination: Self.fluentURL) {
                    LabeledContent("Fluent Emoji on GitHub") {
                        Image(systemName: "arrow.up.right").font(.footnote.weight(.bold))
                    }
                }
            } header: {
                Text("Moderator icon")
            }
            Section {
                Text(verbatim: Self.mitLicense)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
            } header: {
                Text(verbatim: "MIT License")
            }
        }
        .navigationTitle("Open source licences")
        .navigationBarTitleDisplayMode(.inline)
    }

    private static let mitLicense = """
        Copyright (c) Microsoft Corporation.

        Permission is hereby granted, free of charge, to any person obtaining a copy \
        of this software and associated documentation files (the "Software"), to deal \
        in the Software without restriction, including without limitation the rights \
        to use, copy, modify, merge, publish, distribute, sublicense, and/or sell \
        copies of the Software, and to permit persons to whom the Software is \
        furnished to do so, subject to the following conditions:

        The above copyright notice and this permission notice shall be included in all \
        copies or substantial portions of the Software.

        THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR \
        IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, \
        FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE \
        AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER \
        LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, \
        OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE \
        SOFTWARE.
        """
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
