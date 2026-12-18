import Foundation
import UIKit
import UserNotifications

/// Centrum upozorneni: ulozeny seznam (`AlertFeed`), nastaveni (`AlertSettings`), cervena tecka na zvonku
/// a odbery push upozorneni z iCloudu.
///
/// - Seznam se plni z verejne databaze pri spusteni, po navratu do appky, po pushi a tahem v seznamu
///   (hodnoceni mych spotu, fotky ke schvaleni, moje schvalene fotky, nahlaseni pro moderatora).
///   Tecka tak funguje i bez povolenych push notifikaci.
/// - Crew: kdo se nove pridal, pozna `CloudSync` ze sdileni crew (`crewMembers`). Push od iCloudu je u crew
///   tichy, appka pak posle vlastni (lokalni) upozorneni.
/// - Vypnuty druh se neukazuje a jeho odber v iCloudu se smaze (zadny push).
@MainActor
@Observable
final class AlertCenter {
    static let shared = AlertCenter()

    private(set) var feed: AlertFeed
    var settings: AlertSettings {
        didSet {
            guard settings != oldValue else { return }
            if let data = try? JSONEncoder().encode(settings) { UserDefaults.standard.set(data, forKey: Keys.settings) }
            updateBadge()
            updateSubscriptions()
        }
    }
    private(set) var isLoading = false
    /// Povoleni push notifikaci v iPhonu.
    private(set) var permission: UNAuthorizationStatus = .notDetermined
    /// Tuk na push upozorneni: mapa otevre centrum upozorneni.
    var openRequested = false

    @ObservationIgnored private var subscriptionTask: Task<Void, Never>?

    private enum Keys {
        static let feed = "alerts.feed"
        static let settings = "alerts.settings"
        static let firstCheck = "alerts.firstCheckDone"
        static let crewMembers = "alerts.crewMembers"
    }

    private init() {
        let defaults = UserDefaults.standard
        feed = defaults.data(forKey: Keys.feed).flatMap { try? JSONDecoder().decode(AlertFeed.self, from: $0) } ?? AlertFeed()
        settings = defaults.data(forKey: Keys.settings).flatMap { try? JSONDecoder().decode(AlertSettings.self, from: $0) } ?? AlertSettings()
        Task { await refreshPermission() }
    }

    var unreadCount: Int { feed.unreadCount(settings) }
    var visible: [SpotrAlert] { feed.visible(settings) }

    /// Druhy, ktere jdou v nastaveni zapnout (nahlaseni jen role Moderator, nove spoty i LVL 21+).
    var kinds: [AlertKind] { AlertKind.available(isModerator: Community.shared.isModerator, canVote: Community.shared.canVote) }

    // MARK: - Nacteni

    /// Stahne nove udalosti z verejne databaze. Bez iCloudu (nebo v simulatoru bez podpisu) nic nedela.
    func refresh() async {
        let community = Community.shared
        guard community.isAvailable, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        var rest: [SpotrAlert] = []
        var complete = true
        do { rest += try await community.ratingAlerts() } catch { complete = false; print("Rating alerts failed: \(error)") }
        do { rest += try await community.approvedAlerts() } catch { complete = false; print("Approved alerts failed: \(error)") }
        do { rest += try await community.reportAlerts() } catch { complete = false; print("Report alerts failed: \(error)") }
        do { rest += try await community.removedAlerts() } catch { complete = false; print("Removed alerts failed: \(error)") }
        do { rest += try await community.knowledgeAlerts() } catch { complete = false; print("Knowledge alerts failed: \(error)") }
        do { rest += try await community.reviewAlerts() } catch { complete = false; print("Review alerts failed: \(error)") }
        // Navrhy uprav (od verze 1.2): nove navrhy k mym spotum, zapeceni schvalenych moderaci a jak dopadly moje navrhy.
        // Chyba tady `complete` nemeni: pred nasazenim typu `EditSuggestion` do Production by jinak prvni nacteni
        // zustalo potichu naporad.
        let edits = EditSuggestionCenter.shared
        let owner = await edits.refreshForMySpots()
        rest += owner?.suggested ?? []
        rest += await edits.refreshMine().compactMap { EditOwnerRule.alert(for: $0) }
        // Fotky ke schvaleni jsou vzdy nove (je potreba je schvalit). Zbytek pri uplne prvnim nacteni
        // potichu, at po aktualizaci nevyskoci stara hodnoceni jako nova.
        feed.add(community.pendingAlerts(), settings: settings)
        let quiet = !UserDefaults.standard.bool(forKey: Keys.firstCheck)
        feed.add(rest, settings: settings, quiet: quiet)
        if complete { UserDefaults.standard.set(true, forKey: Keys.firstCheck) }
        saveFeed()
        // Zapecene zmeny od moderace: vzdy nove, i lokalni upozorneni (appka byla zavrena).
        if let applied = owner?.applied, !applied.isEmpty { addLocal(applied) }
    }

    /// Zmenil se seznam fotek ke schvaleni (po stazeni, schvaleni, odmitnuti).
    func pendingChanged() {
        feed.add(Community.shared.pendingAlerts(), settings: settings)
        saveFeed()
    }

    /// Seznam zavreny: vsechno, co bylo videt, je zobrazene, tecka na zvonku a cislo na ikone zmizi.
    func markAllRead() {
        guard feed.items.contains(where: { !$0.isRead }) else { return }
        feed.markAllRead()
        saveFeed()
    }

    /// Tuk na upozorneni v seznamu: tohle je zobrazene.
    func markRead(_ alert: SpotrAlert) {
        guard !alert.isRead else { return }
        feed.markRead(alert.id)
        saveFeed()
    }

    /// Upozorneni, ktera spocital telefon sam (spot schvaleny nebo zamitnuty hlasy, od 2026-12-06).
    func addLocal(_ alerts: [SpotrAlert]) {
        let added = feed.add(alerts, settings: settings)
        saveFeed()
        postLocal(added)
    }

    /// Pripominky novych spotu ke schvaleni: lokalni upozorneni, az vyprsi 48 h bez hlasu (push od serveru
    /// po case neexistuje, server nemame). Zrusi pripominky spotu, ktere uz nikdo resit nemusi.
    func scheduleReviewReminders(_ reminders: [ReviewReminder]) {
        let notifications = UNUserNotificationCenter.current()
        let allowed = settings.allows(.spotToReview) && Self.canPush(permission)
        let wanted = allowed ? reminders.filter { $0.date > Date() } : []
        notifications.getPendingNotificationRequests { requests in
            let stale = requests.map(\.identifier).filter { $0.hasPrefix(ReviewReminder.prefix) && !wanted.map(\.identifier).contains($0) }
            notifications.removePendingNotificationRequests(withIdentifiers: stale)
        }
        for reminder in wanted {
            let content = UNMutableNotificationContent()
            content.title = String(localized: "Spot still waiting")
            content.body = reminder.title.isEmpty
                ? String(localized: "Nobody has decided in 48 hours.")
                : "\(reminder.title) · " + String(localized: "Nobody has decided in 48 hours.")
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(60, reminder.date.timeIntervalSinceNow), repeats: false)
            notifications.add(UNNotificationRequest(identifier: reminder.identifier, content: content, trigger: trigger))
        }
    }

    private func saveFeed() {
        if let data = try? JSONEncoder().encode(feed) { UserDefaults.standard.set(data, forKey: Keys.feed) }
        updateBadge()
    }

    /// Cislo na ikone appky = neprectena upozorneni.
    private func updateBadge() {
        UNUserNotificationCenter.current().setBadgeCount(unreadCount)
    }

    // MARK: - Crew

    /// Clenove crew (iCloud id -> jmeno) podle sdileni. Kdo je novy, toho oznami (crew vidim poprve = nic).
    func crewMembers(crewID: UUID, zoneKey: String, title: String, members: [String: String]) {
        var known = UserDefaults.standard.dictionary(forKey: Keys.crewMembers) as? [String: [String]] ?? [:]
        let fresh = CrewMembership.newMembers(current: Set(members.keys), known: known[zoneKey].map(Set.init), me: CloudSync.shared.myID)
        known[zoneKey] = Array(members.keys).sorted()
        UserDefaults.standard.set(known, forKey: Keys.crewMembers)
        guard !fresh.isEmpty else { return }
        let alerts = fresh.sorted().map { SpotrAlert.crewJoined(crewID: crewID, memberID: $0, actor: members[$0] ?? "", title: title, date: Date()) }
        let added = feed.add(alerts, settings: settings)
        saveFeed()
        postLocal(added)
    }

    /// Vlastni upozorneni na zamcenou obrazovku (crew nema push s textem od iCloudu). Jen kdyz appka neni otevrena.
    private func postLocal(_ alerts: [SpotrAlert]) {
        guard UIApplication.shared.applicationState != .active else { return }
        for alert in alerts where settings.allows(alert.kind) {
            let content = UNMutableNotificationContent()
            content.title = AlertText.title(alert)
            content.body = AlertText.detail(alert)
            content.sound = .default
            content.badge = NSNumber(value: unreadCount)
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: alert.id, content: content, trigger: nil))
        }
    }

    // MARK: - Push

    /// Stav povoleni v iPhonu (Nastaveni > Spotr > Oznameni).
    func refreshPermission() async {
        permission = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Zepta se na push upozorneni, kdyz jeste nebylo rozhodnuto (po prvnim zverejneni nebo tlacitkem
    /// v centru upozorneni, nikdy hned po spusteni). Pak zalozi odbery.
    func requestPermissionIfNeeded() async {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoNotifications") { return }
        #endif
        await refreshPermission()
        if permission == .notDetermined {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            await refreshPermission()
            if !granted { return }
        }
        if Self.canPush(permission) {
            UIApplication.shared.registerForRemoteNotifications()
            updateSubscriptions()
        }
    }

    private static func canPush(_ status: UNAuthorizationStatus) -> Bool {
        status == .authorized || status == .provisional || status == .ephemeral
    }

    /// Srovna odbery v iCloudu s nastavenim (chvili pocka, at prepinani vypinacu neposila dotaz po kazdem tuku).
    func updateSubscriptions() {
        let community = Community.shared
        guard community.canContribute, Self.canPush(permission) else { return }
        var wanted = Set<PushTopic>()
        for topic in PushTopic.allCases where topic.kinds.contains(where: settings.allows) { wanted.insert(topic) }
        // Nahlaseni jen role Moderator, nove spoty ke schvaleni i jezdci s LVL 21+.
        if !community.isModerator { wanted.remove(.reports) }
        if !community.canModerate { wanted.remove(.review) }
        subscriptionTask?.cancel()
        subscriptionTask = Task {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await community.syncSubscriptions(wanted: wanted)
        }
    }

    #if DEBUG
    /// Jen simulator (`-demoNotifications`): ukazkova upozorneni ke spotum a crew v telefonu.
    func makeDemo(spots: [Spot], crews: [SpotCrew]) {
        feed.removeAll()
        let now = Date()
        let mine = spots.filter { !$0.isCommunity }.sorted { $0.name < $1.name }
        let foreign = spots.filter(\.isCommunity).sorted { $0.name < $1.name }
        let spot = mine.first(where: \.isPublished) ?? mine.first
        let other = foreign.first ?? spot
        var fresh: [SpotrAlert] = []
        if let spot {
            fresh.append(.rating(spotID: spot.id, authorID: "_demoKuba", actor: "Kuba", title: spot.name, stars: 5, date: now.addingTimeInterval(-6 * 60)))
            fresh.append(.photoToApprove(photoID: "_demoPhoto", spotID: spot.id, actor: "Ema", title: spot.name, date: now.addingTimeInterval(-50 * 60)))
            fresh.append(.knowledge(itemID: UUID(), spotID: spot.id, actor: "Petr", title: spot.name, date: now.addingTimeInterval(-90 * 60)))
        }
        if let spot, ProcessInfo.processInfo.arguments.contains("-demoRejectedPhoto") {
            fresh.append(.photosRejected(spotID: spot.id, title: spot.name, count: 2, date: now.addingTimeInterval(-2 * 60)))
        }
        if let crew = crews.first {
            fresh.append(.crewJoined(crewID: crew.id, memberID: "_demoLucka", actor: "Lucka", title: crew.name, date: now.addingTimeInterval(-3 * 3600)))
        }
        var old: [SpotrAlert] = []
        if let other {
            old.append(.photoApproved(photoID: "_demoMine", spotID: other.id, title: other.name, date: now.addingTimeInterval(-26 * 3600)))
        }
        if let spot {
            old.append(.rating(spotID: spot.id, authorID: "_demoPetr", actor: "Petr", title: spot.name, stars: 4, date: now.addingTimeInterval(-3 * 86_400)))
        }
        if let removed = mine.first(where: { !$0.isPublished }) ?? spot {
            old.append(.spotRemoved(spotID: removed.id, title: removed.name, date: now.addingTimeInterval(-5 * 86_400)))
        }
        if Community.shared.isModerator, let other {
            fresh.append(.report(queueName: "queue._demoReport.0", spotID: other.id, title: other.name, count: 3, date: now.addingTimeInterval(-20 * 60)))
        }
        // Moderace od LVL 21 (`-demoModerator`): novy spot ke schvaleni a po 48 h bez hlasu pripominka nahore.
        if Community.shared.canModerate, let card = Community.shared.demoReviewCards?.last, let id = UUID(uuidString: card.spotID) {
            let sent = now.addingTimeInterval(-(VoteRule.window + 30 * 60))
            old.append(.spotToReview(spotID: id, actor: card.authorName, title: card.name, date: sent))
            fresh.append(.spotToReview(spotID: id, actor: card.authorName, title: card.name, date: sent, round: 1))
        }
        // Navrhy uprav (`-demoEditSuggestions`, od verze 1.2): navrh k mému spotu, zapecena zmena od moderace
        // a jak dopadly moje navrhy u cizich spotu.
        if ProcessInfo.processInfo.arguments.contains("-demoEditSuggestions") {
            if let item = EditSuggestionCenter.shared.demoForMySpots?.first {
                let s = item.suggestion
                let title = spots.first { $0.id == s.spotID }?.name ?? ""
                fresh.append(.editSuggested(editID: s.id, spotID: s.spotID, actor: s.authorName, title: title, date: s.createdAt))
                fresh.append(.editApplied(editID: UUID(), spotID: s.spotID, actor: "Petr", title: title, date: now.addingTimeInterval(-30 * 60), byVotes: true))
            }
            if let accepted = foreign.first(where: { $0.name.contains("Letn") }) ?? foreign.first {
                fresh.append(.editDecided(editID: UUID(), spotID: accepted.id, title: accepted.name, accepted: true, byModerators: false,
                                          date: now.addingTimeInterval(-40 * 60)))
            }
            if let rejected = foreign.first(where: { $0.name.contains("Smíchov") }) ?? foreign.last {
                old.append(.editDecided(editID: UUID(), spotID: rejected.id, title: rejected.name, accepted: false, byModerators: true,
                                        date: now.addingTimeInterval(-2 * 86_400)))
            }
        }
        feed.add(fresh, settings: settings)
        feed.add(old, settings: settings, quiet: true)
        saveFeed()
    }
    #endif
}

/// Texty upozorneni: nadpis podle druhu, pod nim spot nebo crew a kdo. Bez sloves v minulem case,
/// at cestina nemusi resit rod ("ohodnotil / ohodnotila").
enum AlertText {
    static func title(_ alert: SpotrAlert) -> String {
        switch alert.kind {
        case .rating: String(localized: "New rating")
        case .photoToApprove: String(localized: "Photo to approve")
        case .photoApproved: String(localized: "Your photo was approved")
        case .crewJoined: String(localized: "New in your crew")
        case .report: String(localized: "Waiting for a moderator")
        case .spotRemoved: String(localized: "Your spot was removed")
        case .knowledge: String(localized: "New ABD or video part")
        case .spotToReview:
            if alert.isTie == true { String(localized: "Votes tied, your call") }
            else if (alert.round ?? 0) > 0 { String(localized: "Spot still waiting") }
            else { String(localized: "New spot to approve") }
        case .spotApproved: String(localized: "Your spot is public")
        case .spotRejected: String(localized: "Your spot wasn't approved")
        case .photoRejected:
            if (alert.count ?? 1) > 1 { String(localized: "Some photos didn't pass") } else { String(localized: "A photo didn't pass") }
        case .editSuggested: String(localized: "Suggested edit")
        case .editApplied: String(localized: "The community edited your spot")
        case .editAccepted: String(localized: "Your edit was accepted")
        case .editRejected: String(localized: "Your edit wasn't accepted")
        case .editToReview: String(localized: "Suggested edit to check")
        }
    }

    static func detail(_ alert: SpotrAlert) -> String {
        let actor = alert.actor.isEmpty ? String(localized: "A rider") : alert.actor
        let spot = alert.title.isEmpty ? String(localized: "Your spot") : alert.title
        switch alert.kind {
        case .rating, .photoToApprove, .knowledge: return "\(spot) · \(actor)"
        case .photoApproved: return alert.title.isEmpty ? String(localized: "A community spot") : alert.title
        case .crewJoined: return alert.title.isEmpty ? actor : "\(actor) · \(alert.title)"
        case .report:
            // 0 = fotka, u ktere jezdec prebil filtr (`PhotoCheckRule`, od verze 1.2), ne nahlaseni.
            let reports = alert.count == 0 ? String(localized: "Photo to check") : CountText.reports(alert.count ?? Moderation.hideAfterReports)
            return alert.title.isEmpty ? reports : "\(alert.title) · \(reports)"
        case .spotRemoved:
            let text = String(localized: "Removed by a moderator, still on your map.")
            return alert.title.isEmpty ? text : "\(alert.title) · \(text)"
        case .spotToReview:
            let spot = alert.title.isEmpty ? String(localized: "New spot") : alert.title
            if alert.isTie == true { return "\(spot) · " + String(localized: "As many yes as no votes.") }
            if (alert.round ?? 0) > 0 { return "\(spot) · " + String(localized: "Nobody has decided in 48 hours.") }
            return "\(spot) · \(actor)"
        case .spotApproved:
            let text = alert.byVotes == true
                ? String(localized: "Riders with LVL 21+ approved it, everyone can see it now.")
                : String(localized: "A moderator approved it, everyone can see it now.")
            return alert.title.isEmpty ? text : "\(alert.title) · \(text)"
        case .photoRejected:
            let text = String(localized: "Didn't pass moderation: \(CountText.photos(alert.count ?? 1)). Only you can see it.", comment: "Alert: photos of my approved spot that moderators rejected")
            return alert.title.isEmpty ? text : "\(alert.title) · \(text)"
        case .spotRejected:
            let reason = alert.reason.flatMap(ReportReason.init(rawValue:)).map(\.name)
            let text = reason.map { String(localized: "Reason: \($0). Still on your map.") } ?? String(localized: "Still on your map.")
            return alert.title.isEmpty ? text : "\(alert.title) · \(text)"
        case .editSuggested: return "\(spot) · \(actor)"
        case .editApplied:
            let text = alert.byVotes == true
                ? String(localized: "Riders with LVL 21+ approved a suggested edit.")
                : String(localized: "A moderator approved a suggested edit.")
            return "\(spot) · \(text)"
        case .editAccepted, .editRejected:
            let spot = alert.title.isEmpty ? String(localized: "A community spot") : alert.title
            guard alert.byModerators == true else { return spot }
            return "\(spot) · " + String(localized: "Decided by moderators.")
        case .editToReview:
            let spot = alert.title.isEmpty ? String(localized: "A community spot") : alert.title
            return "\(spot) · \(actor) · " + String(localized: "No answer from the author in 7 days.")
        }
    }

    /// Nazev druhu v nastaveni.
    static func kindName(_ kind: AlertKind) -> String {
        switch kind {
        case .rating: String(localized: "Ratings of your spots")
        case .photoToApprove: String(localized: "Photos for your spots")
        case .photoApproved: String(localized: "Your photos approved")
        case .crewJoined: String(localized: "New crew members")
        case .report: String(localized: "Reports for moderators")
        case .spotRemoved: String(localized: "Your spot removed by a moderator")
        case .knowledge: String(localized: "ABDs and video parts at your spots")
        case .spotToReview: String(localized: "New spots for moderators")
        case .spotApproved: String(localized: "Your spot approved")
        case .spotRejected: String(localized: "Your spot not approved")
        case .photoRejected: String(localized: "Your photos not approved")
        case .editSuggested: String(localized: "Suggested edits to your spots")
        case .editApplied: String(localized: "Edits approved by moderators")
        case .editAccepted: String(localized: "Your edits accepted")
        case .editRejected: String(localized: "Your edits not accepted")
        case .editToReview: String(localized: "Suggested edits for moderators")
        }
    }
}
