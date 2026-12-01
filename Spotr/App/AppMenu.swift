import SwiftUI
import SwiftData

/// Burger menu vlevo nahore. Vyjede zleva pres celou obrazovku, zavira se krizkem vlevo nahore
/// nebo tahem doleva. Od 2026-12-01 hrave ve stylu mapy: nahore karta mojeho profilu se skilltree
/// (pet vetvi odznaku), pod ni barevne dlazdice v pinech (seznamy, crew, fotky ke schvaleni,
/// odznaky, import) a nastaveni nenapadne dole (i body a zebricek z faze 3).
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

    @Query private var lists: [SpotList]
    @Query private var crews: [SpotCrew]

    @State private var path = NavigationPath()
    /// Jak daleko je menu prstem odtazene doleva.
    @State private var dragOffset: CGFloat = 0

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(spacing: 18) {
                    NavigationLink(value: MenuPage.badges) {
                        ProfileCard()
                    }
                    .buttonStyle(PressableStyle())

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        NavigationLink(value: MenuPage.lists) {
                            MenuTile(title: "Lists", subtitle: listsSubtitle, systemImage: "bookmark.fill", color: SpotrColors.trans)
                        }
                        NavigationLink(value: MenuPage.crews) {
                            MenuTile(title: "Crews", subtitle: crewsSubtitle, systemImage: "person.3.fill", color: Color(red: 0.96, green: 0.55, blue: 0.15))
                        }
                        NavigationLink(value: MenuPage.pending) {
                            MenuTile(title: "Photos to approve", subtitle: pendingSubtitle, systemImage: "photo.badge.checkmark.fill", color: Color(red: 0.91, green: 0.33, blue: 0.55), badge: community.pending.count)
                        }
                        NavigationLink(value: MenuPage.badges) {
                            MenuTile(title: "Badges", subtitle: badgesSubtitle, systemImage: "", glyph: "badge-topSpot", color: SpotrColors.drop)
                        }
                    }
                    .buttonStyle(PressableStyle())

                    Button {
                        close()
                        importMap()
                    } label: {
                        MenuWideTile(title: "Import a map", subtitle: "Google My Maps, KML, KMZ, GPX, GeoJSON, CSV", systemImage: "square.and.arrow.down.on.square", color: SpotrColors.box)
                    }
                    .buttonStyle(PressableStyle())

                    if community.isModerator {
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
                        // iOS umi prepnout jazyk jen pro jednu appku: Nastaveni > Spotr > Jazyk.
                        // Appka sama jazyk neprepina, jen tam otevre nastaveni.
                        Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
                            SettingsRow(title: "Language", value: AppInfo.languageName, systemImage: "globe", isExternal: true)
                        }
                        Divider().padding(.leading, 44)
                        NavigationLink(value: MenuPage.leaderboard) {
                            SettingsRow(title: "Points", value: pointsValue, systemImage: "list.number")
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
                    Text("To change the language, Spotr opens iPhone Settings: Apps > Spotr > Language.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 6)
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

    private var badgesSubtitle: String {
        String(localized: "\(BadgeTracker.shared.earned.count) of \(Badge.allCases.count)")
    }

    private var pointsValue: String? {
        guard let points = community.contributions?.points, points > 0 else { return nil }
        return "\(points)"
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

/// Velka karta mojeho profilu nahore v menu: prezdivka, sporty a skilltree (pet vetvi, kazda
/// s vlastnim levelem). Zadny celkovy level ani poradi, vetve se mezi sebou neporovnavaji.
private struct ProfileCard: View {
    private var sync: CloudSync { .shared }
    private var tracker: BadgeTracker { .shared }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 12) {
                BadgePin(badge: .profile, earned: tracker.stats.profileDone, size: 46)
                VStack(alignment: .leading, spacing: 4) {
                    Text(sync.nickname.isEmpty ? String(localized: "Rider") : sync.nickname)
                        .font(.title.weight(.heavy))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    HStack(spacing: 8) {
                        ForEach(sync.sports.prefix(3)) { sport in
                            SportIcon(sport: sport, size: 24)
                        }
                    }
                    .foregroundStyle(.primary.opacity(0.75))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.heavy))
                    .foregroundStyle(.tertiary)
            }
            VStack(spacing: 10) {
                ForEach(SkillBranch.allCases) { branch in
                    SkillBranchRow(branch: branch, stats: tracker.stats)
                }
            }
        }
        .padding(18)
        .foregroundStyle(.primary)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color(uiColor: .systemBackground))
                .overlay(alignment: .topTrailing) { CardConfetti().clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous)) }
                .shadow(color: .black.opacity(0.08), radius: 12, y: 4)
        }
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

/// Barevne tecky a kolecka v rohu karty (barvy typu spotu), jako shluk na mape.
private struct CardConfetti: View {
    var body: some View {
        ZStack {
            Circle().fill(SpotrColors.drop.opacity(0.35)).frame(width: 90).offset(x: 40, y: -40)
            Circle().fill(SpotrColors.trans.opacity(0.25)).frame(width: 34).offset(x: -18, y: 18)
            Circle().fill(SpotrColors.rail.opacity(0.3)).frame(width: 16).offset(x: 6, y: 52)
        }
        .frame(width: 120, height: 100, alignment: .topTrailing)
        .allowsHitTesting(false)
    }
}

/// Barevna dlazdice: ikonka v pinu, nazev a kratky popis.
private struct MenuTile: View {
    let title: LocalizedStringKey
    let subtitle: String
    let systemImage: String
    /// Vlastni silueta misto systemoveho symbolu (odznaky).
    var glyph: String? = nil
    let color: Color
    var badge = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                if let glyph {
                    GlyphPin(glyph: glyph, color: color, size: 40)
                } else {
                    MenuPinIcon(systemImage: systemImage, color: color, size: 40)
                }
                Spacer()
                if badge > 0 {
                    Text("\(badge)")
                        .font(.footnote.weight(.heavy))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(SpotrColors.rail, in: Capsule())
                }
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.heavy))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 132, alignment: .topLeading)
        .background(color.opacity(0.13), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(color.opacity(0.25), lineWidth: 1.5))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// Siroka dlazdice (Import, Moderace).
private struct MenuWideTile: View {
    let title: LocalizedStringKey
    let subtitle: String?
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 14) {
            MenuPinIcon(systemImage: systemImage, color: color, size: 40)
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
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.heavy))
                .foregroundStyle(color)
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
