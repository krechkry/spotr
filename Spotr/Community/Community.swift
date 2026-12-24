import Foundation
import SwiftData
import CloudKit
import MapKit
import UserNotifications
import UIKit

/// Komunita (faze 3): verejna databaze CloudKitu. Cist muze kazdy i bez iCloudu, prispivat s iCloudem.
///
/// - Cizi verejne spoty se stahuji po dlazdicich mapy (`Geohash`) a ukladaji se do SwiftData jako
///   mezipamet (`Spot.isCommunity`). Do mojeho iCloudu se nesynchronizuji (`CloudSync` je preskakuje).
/// - Muj spot se zverejni jen vyslovnou akci (`publish`). Zmeny zverejneneho spotu se po kazdem ulozeni
///   nahraji samy (`syncPublished`), smazany nebo skryty spot se z verejne databaze smaze.
/// - U ciziho spotu jde jen pridat fotku: ulozi se jako `PublicPhoto` s vlastnikem spotu a ten ji schvali
///   (prida do seznamu fotek spotu) nebo odmitne. O nove fotce se autor dozvi pushem (`CKQuerySubscription`).
@MainActor
@Observable
final class Community {
    static let shared = Community()

    /// Verejna databaze je k dispozici (appka ma iCloud oprávneni). Bez iCloud uctu jde jen cist.
    private(set) var isAvailable = false
    /// Stahuji se komunitni spoty (ukazatel na mape, od 1.2.1 nahore pod listou).
    private(set) var isLoading = false
    /// Posledni stazeni komunitnich spotu se nepovedlo (ukazatel na mape se Zkusit znovu, od 1.2.1).
    private(set) var loadFailed = false
    /// Po kazde stazene fotce +1 (karta a nahledy se zkusi nacist znovu).
    private(set) var photoRevision = 0
    /// Fotky od ostatnich k mym verejnym spotum, cekaji na schvaleni.
    private(set) var pending: [PendingPhoto] = []
    /// Skryte spoty a fotky (id): nahlasene 3 lidmi, skryte moderatorem nebo nahlasene mnou.
    private(set) var hiddenIDs: Set<String> = []
    /// Zablokovani jezdci (iCloud id v ramci appky). Jejich spoty, fotky a hodnoceni nevidim.
    private(set) var blockedUsers: [String: String]
    /// Moje body a prispevky (posledni spocitane).
    private(set) var contributions: Contributions?
    /// Moje prispevky ve verejne databazi, ze kterych jsou body a level (od 2026-12-06 jen verejne).
    private(set) var publicActivity: PublicActivity?
    /// Kolikaty jsem v zebricku (nil = nevim, nebo nemam body).
    private(set) var myRank: Int?
    /// Jednorazova hlaska pro uzivatele (toast na mape).
    var notice: String?

    /// Pravidla komunity odsouhlasena (nutne pred prvnim prispevkem, App Store to chce u obsahu od lidi).
    var rulesAccepted: Bool {
        didSet { UserDefaults.standard.set(rulesAccepted, forKey: Keys.rules) }
    }
    /// Moderatorsky pohled v menu (zapina se 7 tuknutimi na verzi v O appce). Psat jde jen s roli Moderator.
    var isModerator: Bool {
        didSet { UserDefaults.standard.set(isModerator, forKey: Keys.moderator) }
    }
    /// Ktere nove verejne spoty cekaji na moderatora (zaznam `ModConfig` ve verejne databazi, posledni znamy).
    var reviewMode: ReviewMode {
        didSet { UserDefaults.standard.set(reviewMode.rawValue, forKey: Keys.reviewMode) }
    }

    @ObservationIgnored private var container: ModelContainer?
    @ObservationIgnored private(set) var database: CKDatabase?
    @ObservationIgnored private var tiles = TileTracker()
    /// Posledni stazeni komunitnich spotu (menu > Ucet, diagnostika).
    private(set) var lastFetch: FetchStats?
    /// Kolik mych zverejnenych spotu se jeste nenahralo do verejne databaze (menu > Ucet). Ostatni je
    /// nevidi, dokud se nenahraji (Viden 2026-12-06: autor mel 490 spotu "verejnych" jen v telefonu).
    private(set) var uploadBacklog = 0
    /// Zvysi se po kazdem dokoncenem prepoctu mych bodu (`refreshContributions`). Otevreny zebricek
    /// se podle toho sam nacte znovu (od 2026-12-07).
    private(set) var contributionsVersion = 0
    @ObservationIgnored private var contributionsTimer = ContributionRefreshTimer()
    @ObservationIgnored private var contributionsTask: Task<Void, Never>?
    @ObservationIgnored private var isRefreshingContributions = false
    @ObservationIgnored private var refreshContributionsAgain = false
    /// Nahlaseni podle obsahu: nahlasovatel -> kdy (po Nechat se pocitaji jen novejsi).
    @ObservationIgnored private var reporters: [String: [String: Date]] = [:]
    /// Rozhodnuti moderatoru podle obsahu.
    @ObservationIgnored private(set) var moderation: [String: ModerationDecision] = [:]
    /// Zapisy street knowledge, ktere odstranil autor spotu (skryte vsem hned).
    @ObservationIgnored var ownerRemoved: Set<String> = []
    /// Kdy se naposled stahl street knowledge ke spotu (karta).
    @ObservationIgnored var knowledgeFetched: [UUID: Date] = [:]
    @ObservationIgnored private var myReports: Set<String>
    @ObservationIgnored private var knownPhotos: Set<String> = []
    /// Fotky cizich spotu z mezipameti uz jsou v `knownPhotos` (jednou po startu, `isKnownPhoto`).
    @ObservationIgnored private var knownFromCache = false
    /// Fotky, ktere karta chtela, ale appka je jeste neznala (po stazeni dlazdic se zkusi znovu).
    @ObservationIgnored private var refusedPhotos: Set<String> = []
    @ObservationIgnored private var photoRequests: Set<String> = []
    /// Neuspesna stazeni fotek a videi: zkusi se znovu po pauze a po navratu do appky (od 1.2.1).
    @ObservationIgnored private var failedPhotos = PhotoFetchMemory()
    @ObservationIgnored private var photoRetryTask: Task<Void, Never>?
    @ObservationIgnored private var regionTask: Task<Void, Never>?
    @ObservationIgnored private var publishTask: Task<Void, Never>?
    @ObservationIgnored private var isPublishing = false
    @ObservationIgnored private var publishAgain = false
    /// Dalsi pokus o kolo zverejnovani po chybe (`PublishRetry`, od 1.2.1).
    @ObservationIgnored private var publishRetry = PublishRetry()
    @ObservationIgnored private var publishRetryTask: Task<Void, Never>?
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var lastRegion: MKCoordinateRegion?
    /// Neuspesna stazeni dlazdic za sebou a naplanovany dalsi pokus (`TileRetry`).
    @ObservationIgnored private var tileFailures = 0
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var retryAfter: TimeInterval?
    /// Fronta stahovani oblasti (napred stred vyrezu) a kolik jich prave bezi (`TilePlan`, od 1.2.1).
    @ObservationIgnored private var unitQueue: [TileUnit] = []
    @ObservationIgnored private var runningUnits = 0
    @ObservationIgnored private var loads = 0
    /// Nektera oblast v tomhle kole selhala: po dobehnuti fronty dalsi pokus (`TileRetry`).
    @ObservationIgnored private var roundFailed = false
    @ObservationIgnored private var moderationTask: Task<Void, Never>?
    @ObservationIgnored private(set) var moderationFetched: Date?
    /// Overene levely ostatnich jezdcu (hlasy moderatoru), v telefonu.
    @ObservationIgnored var levelCache = LevelCache()
    /// Moje spoty zamitnute hlasy (id spotu -> rozhodnuti), v telefonu. Jako `moderation` u role Moderator.
    @ObservationIgnored private(set) var voteRejections: [String: ModerationDecision] = [:]

    /// Moje fotky, ktere neprosly moderaci (id), v telefonu. Znovu se nikdy nezverejni (od verze 1.1).
    private(set) var rejectedPhotos: Set<String> = []

    /// Kdy se ktera dlazdice naposled stahla, pro uklid mezipameti (`CommunityCacheSync.swift`, od 2026-12-19).
    @ObservationIgnored var tileVisits = TileVisits.decode(UserDefaults.standard.object(forKey: TileVisits.key))
    /// Prave se uklada jen mezipamet komunity (`saveCache`): iCloud, zverejnovani a mesta to preskoci.
    @ObservationIgnored var isSavingCache = false

    /// Dlazdice se znovu stahuje nejdriv po teto dobe (nebo tahem v menu).
    static let tileMaxAge: TimeInterval = 5 * 60
    /// Kolik oblasti se stahuje najednou.
    static let parallelUnits = 3

    private enum Keys {
        static let rules = "community.rulesAccepted"
        static let moderator = "community.moderator"
        static let blocked = "community.blocked"
        static let reports = "community.myReports"
        static let pushed = "community.pushedSpots"
        /// Fotky, ze kterych nejde vyrobit verejna kopie, a spoty, ktere kvuli tomu nesly ven (od buildu 50).
        static let copyFailures = "community.publicCopyFailures"
        static let copyFailedSpots = "community.copyFailedSpots"
        static let suggestions = "community.suggestions"
        static let contributions = "community.contributions"
        static let rank = "community.myRank"
        static let reviewMode = "community.reviewMode"
        static let publicActivity = "community.publicActivity"
        static let levelCache = "community.levelCache"
        static let voteRejections = "community.voteRejections"
        static let rejectedPhotos = "community.rejectedPhotos"
        /// Stare verejne fotky jsou znovu nahrane s rozmazanymi obliceji (`reblurOldPublicPhotos`).
        static let reblurDone = "community.reblurDone"
    }


    private init() {
        let defaults = UserDefaults.standard
        rulesAccepted = defaults.bool(forKey: Keys.rules)
        isModerator = defaults.bool(forKey: Keys.moderator)
        reviewMode = ReviewMode.parse(defaults.string(forKey: Keys.reviewMode))
        blockedUsers = defaults.dictionary(forKey: Keys.blocked) as? [String: String] ?? [:]
        myReports = Set(defaults.stringArray(forKey: Keys.reports) ?? [])
        if let data = defaults.data(forKey: Keys.contributions) {
            contributions = try? JSONDecoder().decode(Contributions.self, from: data)
        }
        if let data = defaults.data(forKey: Keys.publicActivity) {
            publicActivity = try? JSONDecoder().decode(PublicActivity.self, from: data)
        }
        if let data = defaults.data(forKey: Keys.levelCache), let cache = try? JSONDecoder().decode(LevelCache.self, from: data) {
            levelCache = cache
        }
        if let saved = defaults.dictionary(forKey: Keys.voteRejections) as? [String: [String: Any]] {
            for (id, value) in saved {
                guard let date = value["date"] as? Date else { continue }
                voteRejections[id] = ModerationDecision(action: .reject, date: date, reason: ReportReason(rawValue: value["reason"] as? String ?? ""))
            }
        }
        rejectedPhotos = Set(defaults.stringArray(forKey: Keys.rejectedPhotos) ?? [])
        let rank = defaults.integer(forKey: Keys.rank)
        myRank = rank > 0 ? rank : nil
        recomputeHidden()
    }

    var context: ModelContext? { container?.mainContext }
    var myID: String { CloudSync.shared.myID }
    var nickname: String { TextLimits.clean(CloudSync.shared.nickname, .nickname) }
    /// Muzu prispivat (iCloud ucet je prihlaseny a znam svoje id).
    var canContribute: Bool { database != nil && !myID.isEmpty }

    // MARK: - Start

    func start(container: ModelContainer) {
        guard self.container == nil else { return }
        self.container = container
        let info = ProcessInfo.processInfo
        if info.environment["XCTestConfigurationFilePath"] != nil || info.arguments.contains("-noSync") { return }
        guard CloudSync.hasEntitlement else { return }
        #if DEBUG
        // Ukazkova data bez verejne databaze (stazeni by je jako "smazane" uklidilo).
        if info.arguments.contains("-demoCommunity") { return }
        #endif
        database = CKContainer(identifier: CloudSync.containerID).publicCloudDatabase
        isAvailable = true
        print("Community: public database ready")
        observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                // Ulozena jen mezipamet komunity (stazene dlazdice): moje verejne spoty se nezmenily.
                guard !Community.shared.isSavingCache else { return }
                Community.shared.schedulePublishSync()
            }
        }
        Task {
            await refreshModeration()
            // Role Moderator z CloudKit Console se pozna sama (bez 7 tuknuti), plati bez ohledu na level.
            await detectModeratorRole()
            await refreshPending()
            // Hlasy o mych cekajicich spotech (po 48 h) a body z verejne databaze (odemkne Moderaci od LVL 21).
            await refreshMyReviews()
            await refreshContributions()
            await AlertCenter.shared.refresh()
            AlertCenter.shared.updateSubscriptions()
            schedulePublishSync()
            // Fotky zverejnene pred rozmazanim obliceju: jednou znovu nahrat rozmazane.
            await reblurOldPublicPhotos()
            // Moje verejne spoty, ktere ve verejne databazi chybi nebo nesedi: nahrat znovu (Viden, 2026-12-06).
            await checkPublishedSpots()
            // Moje cekajici spoty, ktere by podle dnesnich pravidel k moderatorovi nesly: pustit (Viden, 2026-12-06).
            await releaseWaitingSpots()
            // Moje zapisy street knowledge u cizich spotu (z jineho telefonu) a pocty pro odznaky.
            await restoreMyPublicKnowledge()
        }
    }

    /// Navrat do appky: obnovit fotky ke schvaleni a zmeny v aktualnim vyrezu.
    func refreshOnForeground() {
        guard database != nil else { return }
        // Fotky, ktere se nestahly (slaby signal): karta a nahledy je zkusi znovu (od 1.2.1).
        if failedPhotos.forgetAll() { photoRevision += 1 }
        // Co se nenahralo (spatny signal), zkusit hned znovu, a po chybe zase od kratke pauzy (od 1.2.1).
        publishRetry.reset()
        schedulePublishSync()
        Task {
            await refreshPending()
            await refreshMyReviews()
            await AlertCenter.shared.refresh()
            if let lastRegion { await refresh(region: lastRegion, force: false) }
        }
    }

    // MARK: - Spoty na mape po dlazdicich

    /// Mapa se posunula: po chvilce klidu stahne dlazdice, ktere jeste nema (nebo jsou stare).
    func regionChanged(_ region: MKCoordinateRegion) {
        guard TileRetry.isUsable(region) else { return }
        lastRegion = region
        // Novy vyrez od jezdce: po chybe zase zkouset od kratke pauzy.
        tileFailures = 0
        guard database != nil else { return }
        regionTask?.cancel()
        regionTask = Task {
            // Kratka pauza: pri tahani mapy se nestahuje kazdy mezikrok, ale bez cekani na klid.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            // Samotne stahovani v novem Tasku: dalsi posun mapy ho nezrusi (`TileTracker`).
            Task { await self.refresh(region: region, force: false) }
        }
    }

    /// Oblasti aktualniho vyrezu mapy (uklid mezipameti je nemaze), z dalky i hrubsi (kratsi geohash).
    var lastVisibleTiles: Set<String> {
        guard let lastRegion else { return [] }
        return Set(TilePlan.keys(for: TilePlan.Box(lastRegion)))
    }

    /// Po uklidu mezipameti: smazane dlazdice se pri navratu stahnou hned.
    func forgetFetchedTiles() {
        tiles.reset()
    }

    /// Stahne komunitni spoty v aktualnim vyrezu znovu (tah dolu, tlacitko).
    func reloadVisible() async {
        guard let lastRegion else { return }
        await refresh(region: lastRegion, force: true)
    }

    /// Naplanuje stazeni vyrezu: vsechny oblasti, ktere nejsou cerstve, napred stred obrazovky (od 1.2.1 i z dalky,
    /// drive jen do 16 dlazdic). Novy vyrez frontu nahradi: co uz neni videt a jeste nezacalo, se nestahuje.
    private func refresh(region: MKCoordinateRegion, force: Bool) async {
        let now = Date()
        let units = TilePlan.units(for: TilePlan.Box(region)) { key in
            tiles.needs(key, now: now, maxAge: Self.tileMaxAge, force: force)
        }
        unitQueue = units
        pumpUnits()
        if runningUnits == 0 { finishRoundIfDone() }
    }

    /// Spusti dalsi oblasti z fronty (nejvys `parallelUnits` najednou).
    private func pumpUnits() {
        while runningUnits < Self.parallelUnits, !unitQueue.isEmpty {
            let unit = unitQueue.removeFirst()
            // Mezitim ji mohlo stahnout neco jineho (odkaz na spot, predchozi vyrez).
            let now = Date()
            guard unit.keys.contains(where: { tiles.needs($0, now: now, maxAge: Self.tileMaxAge, force: true) }) else { continue }
            runningUnits += 1
            tiles.begin(unit.keys)
            Task {
                let success = await fetch(unit: unit)
                tiles.finish(unit.keys, success: success, now: Date())
                runningUnits -= 1
                if success {
                    tileFailures = 0
                    retryAfter = nil
                    loadFailed = false
                } else {
                    roundFailed = true
                }
                pumpUnits()
                finishRoundIfDone()
            }
        }
    }

    /// Fronta dobehla: kdyz neco selhalo, ukazat to a zkusit znovu za chvili.
    private func finishRoundIfDone() {
        guard runningUnits == 0, unitQueue.isEmpty, roundFailed else { return }
        roundFailed = false
        loadFailed = true
        scheduleRetry()
    }

    /// Stazeni selhalo: zkusit aktualni vyrez znovu za chvili, bez posunu mapy (`TileRetry`).
    private func scheduleRetry() {
        tileFailures += 1
        guard let delay = TileRetry.delay(afterFailures: tileFailures, retryAfter: retryAfter) else { return }
        retryTask?.cancel()
        retryTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled, let lastRegion else { return }
            print("Community: retry \(tileFailures) after \(delay) s")
            await refresh(region: lastRegion, force: false)
        }
    }

    /// Ukazatel stahovani na mape: zapnuty, dokud bezi aspon jedno stahovani.
    private func beginLoad() {
        loads += 1
        if !isLoading { isLoading = true }
    }

    private func endLoad() {
        loads = max(0, loads - 1)
        if loads == 0, isLoading { isLoading = false }
    }

    /// Nejvic spotu z jedne oblasti. Kdyz jich je vic, spoty, ktere neprisly, se z mezipameti nemazou.
    static let maxSpotsPerUnit = 10_000

    @discardableResult
    private func fetch(unit: TileUnit) async -> Bool {
        beginLoad()
        defer { endLoad() }
        // Zblizka "geohash je jeden z techto", z dalky "geohash zacina na" (hrubsi oblast, od 1.2.1).
        let predicate = unit.prefix.map { NSPredicate(format: "geohash BEGINSWITH %@", $0) }
            ?? NSPredicate(format: "geohash IN %@", unit.keys)
        do {
            async let spots = queryPages(PublicRecord.spot, predicate, limit: Self.maxSpotsPerUnit)
            async let ratings = query(PublicRecord.rating, predicate)
            async let updates = query(PublicRecord.update, predicate)
            async let reports = query(PublicRecord.report, predicate, desiredKeys: ["targetID", "reporterID", "createdAt", "reason", "spotID"])
            let result = try await (spots, ratings, updates, reports)
            await refreshModerationIfStale()
            print("Community: \(unit.keys.count) tiles \(unit.prefix ?? ""), \(result.0.records.count) spots, \(result.1.count) ratings, \(result.2.count) updates")
            // Cekajici spoty, ktere uz po 48 h schvalily hlasy moderatoru s LVL 21+ (autor jeste neprepsal `review`).
            let outcomes = await voteOutcomes(result.0.records)
            merge(tiles: Set(unit.keys), spots: result.0.records, complete: result.0.complete, votes: outcomes,
                  ratings: result.1, updates: result.2, reports: result.3)
            recordTileVisits(unit.keys)
            cleanCacheIfDue()
            return true
        } catch {
            // Bez internetu nebo pred nasazenim schematu: zkusi se znovu za chvili (`TileRetry`) a ukazatel na mape.
            print("Community fetch failed: \(error)")
            retryAfter = (error as? CKError)?.retryAfterSeconds
            lastFetch = FetchStats(tiles: unit.keys.count, error: (error as? CKError).map { "CKError \($0.code.rawValue)" } ?? error.localizedDescription)
            return false
        }
    }

    /// Rozhodnuti moderatoru jednou za `tileMaxAge`, i kdyz se stahuje vic oblasti najednou.
    private func refreshModerationIfStale() async {
        if let moderationTask {
            await moderationTask.value
            return
        }
        guard moderationFetched.map({ Date().timeIntervalSince($0) > Self.tileMaxAge }) ?? true else { return }
        let task = Task { await refreshModeration() }
        moderationTask = task
        await task.value
        moderationTask = nil
    }

    // MARK: - Spot z odkazu (od verze 1.1)

    enum LinkedSpot: Equatable {
        /// Spot je v telefonu a jde ukazat.
        case show
        /// Smazany, skryty nebo ceka na schvaleni.
        case unavailable
        /// Pridal ho jezdec, ktereho mam zablokovaneho.
        case blocked
        /// Bez internetu nebo iCloud neodpovida.
        case failed
    }

    /// Verejny spot z odkazu: stahne ho podle id (i s okolni dlazdici: stav, hodnoceni, nahlaseni) a rekne,
    /// jestli se smi ukazat. Plati stejna pravidla jako na mape, odkaz nesmi ukazat skryty ani neschvaleny spot.
    func openLinkedSpot(_ id: UUID) async -> LinkedSpot {
        guard let context else { return .failed }
        // Muj nebo crew spot: mam ho u sebe cely.
        if let own = context.liveSpot(id), !own.isCommunity { return .show }
        guard let database else {
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-demoCommunity") { return await demoLinkedSpot(id) }
            #endif
            return .failed
        }
        beginLoad()
        defer { endLoad() }
        let spotRecord = CKRecord.ID(recordName: PublicRecord.spotName(id))
        let decisionRecord = CKRecord.ID(recordName: PublicRecord.moderationName(id.uuidString))
        do {
            let found = try await database.records(for: [spotRecord, decisionRecord])
            let record: CKRecord
            switch found[spotRecord] {
            case .success(let value): record = value
            case .failure(let error as CKError) where error.code == .unknownItem: return .unavailable
            case .failure(let error): throw error
            case nil: return .unavailable
            }
            // Cerstve rozhodnuti moderatora o tomhle spotu. Bez nej (chyba site) se spot neukaze.
            switch found[decisionRecord] {
            case .success(let value):
                if let decision = Self.decision(from: value) { remember(decision, for: id.uuidString) }
            case .failure(let error as CKError) where error.code == .unknownItem: break
            case .failure(let error): throw error
            case nil: break
            }
            let fields = PublicSpotFields(record: record)
            tiles.begin([fields.geohash])
            let loaded = await fetch(unit: TileUnit(keys: [fields.geohash]))
            tiles.finish([fields.geohash], success: loaded, now: Date())
            guard loaded else { return .failed }
            let creator = Self.creatorID(record, me: myID)
            let outcomes = await voteOutcomes([record])
            let access = SpotLinkRule.access(
                isBlocked: blockedUsers[creator] != nil,
                isHidden: hiddenIDs.contains(id.uuidString),
                isWaiting: creator != myID && !outcomes.approved.contains(id)
                    && ReviewRule.isWaiting(review: fields.reviewState, decision: moderation[id.uuidString])
            )
            switch access {
            case .unavailable: return .unavailable
            case .blocked: return .blocked
            case .show: break
            }
            // Cerstve zverejneny spot jeste nemusi byt v dotazu podle dlazdice: pridat ho rovnou ze zaznamu.
            if context.liveSpot(id) == nil { merge(tiles: [], spots: [record], complete: true, votes: outcomes, ratings: [], updates: [], reports: []) }
            return context.liveSpot(id) == nil ? .failed : .show
        } catch {
            print("Linked spot failed: \(error)")
            return .failed
        }
    }

    #if DEBUG
    /// Jen simulator (`-demoCommunity`): spot v telefonu podle pravidel mapy, neznamy spot se s `-demoLinkedSpot`
    /// "stahne" (cizi spot v Brne), jinak jako smazany.
    private func demoLinkedSpot(_ id: UUID) async -> LinkedSpot {
        try? await Task.sleep(for: .seconds(1.2))
        guard let context else { return .failed }
        if let spot = context.liveSpot(id) {
            switch SpotLinkRule.access(isBlocked: blockedUsers[spot.addedByID] != nil, isHidden: hiddenIDs.contains(id.uuidString), isWaiting: false) {
            case .show: return .show
            case .unavailable: return .unavailable
            case .blocked: return .blocked
            }
        }
        guard ProcessInfo.processInfo.arguments.contains("-demoLinkedSpot") else { return .unavailable }
        let spot = Spot(name: "Demo linked ledge", type: .boxFlat, note: "Marble ledge, shared by a link.", latitude: 49.1951, longitude: 16.6068)
        spot.id = id
        spot.isCommunity = true
        spot.zone = .community
        spot.addedByID = "_demoRider0"
        spot.addedByName = "Kuba"
        spot.publishedAt = Date().addingTimeInterval(-3 * 86_400)
        spot.geohash = Geohash.encode(latitude: spot.latitude, longitude: spot.longitude)
        context.insert(spot)
        try? context.save()
        return .show
    }
    #endif

    /// Ulozi stazene zaznamy do mezipameti v telefonu.
    /// - Parameters:
    ///   - tiles: stazene oblasti, dlazdice se 4 znaky nebo jedna hrubsi oblast (kratsi geohash, od 1.2.1).
    ///   - complete: prisly vsechny spoty oblasti. Kdyz ne (limit), spoty, ktere neprisly, se nemazou.
    private func merge(tiles: Set<String>, spots spotRecords: [CKRecord], complete: Bool, votes: VoteOutcomes = VoteOutcomes(), ratings ratingRecords: [CKRecord], updates updateRecords: [CKRecord], reports reportRecords: [CKRecord]) {
        guard let context else { return }
        // Jen spoty ze stazenych dlazdic a se stazenymi id (od 2026-12-19): cela databaze se tisici spotu
        // se pri kazde dlazdici nacitala zbytecne. Kdyby dotaz selhal, radsi cela databaze (jinak duplicity).
        let tileList = Array(tiles)
        let ids = spotRecords.compactMap { PublicRecord.spotID(fromName: $0.recordID.recordName) }
        let all: [Spot]
        do {
            if tileList.count == 1, tileList[0].count < Geohash.precision {
                let prefix = tileList[0]
                all = try context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.geohash.starts(with: prefix) || ids.contains($0.id) }))
            } else {
                all = try context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { tileList.contains($0.geohash) || ids.contains($0.id) }))
            }
        } catch {
            all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        }
        var local: [UUID: Spot] = [:]
        for spot in all { local[spot.id] = spot }
        var seen = Set<UUID>()
        var stats = FetchStats(tiles: tiles.count, received: spotRecords.count)

        for record in spotRecords {
            guard let id = PublicRecord.spotID(fromName: record.recordID.recordName) else { continue }
            var fields = PublicSpotFields(record: record)
            // Fotky, ktere neprosly moderaci (role Moderator nebo hlasy), do telefonu ostatnich vubec neprijdou.
            fields.photoIDs.removeAll { moderation[$0]?.action.hides == true || votes.rejectedPhotos.contains($0) }
            let creator = Self.creatorID(record, me: myID)
            // Ceka na moderatora: ostatni ho nevidi (ani z mezipameti, uklidi se nize jako nevideny).
            let waiting = creator != myID && !votes.approved.contains(id)
                && ReviewRule.isWaiting(review: fields.reviewState, decision: moderation[id.uuidString])
            if waiting { stats.waiting += 1; continue }
            seen.insert(id)
            if let existing = local[id], !existing.isCommunity { stats.mine += 1; continue } // muj nebo crew spot, mam ho
            if blockedUsers[creator] != nil { stats.blocked += 1; continue }
            stats.shown += 1
            let spot: Spot
            if let existing = local[id] {
                spot = existing
            } else {
                spot = Spot(name: fields.name, type: SpotType(rawValue: fields.typeRaw) ?? .other, latitude: fields.latitude, longitude: fields.longitude)
                spot.id = id
                spot.isCommunity = true
                context.insert(spot)
                local[id] = spot
            }
            apply(fields, creator: creator, to: spot)
            knownPhotos.formUnion(fields.photoIDs)
        }
        // Karta chtela fotku drive, nez se dlazdice stahla: ted uz je znama, at se zkusi znovu (od 1.2.1).
        if PhotoFetchRule.shouldRetry(refused: refusedPhotos, nowKnown: knownPhotos) {
            refusedPhotos = refusedPhotos.filter { !knownPhotos.contains($0) }
            photoRevision += 1
        }
        // Spoty, ktere ve stazenych dlazdicich uz nejsou (autor je smazal nebo zrusil zverejneni).
        var gonePhotos: [String] = []
        for spot in all where complete && spot.isCommunity && Geohash.isCovered(spot.geohash, by: tiles) && !seen.contains(spot.id) {
            gonePhotos += spot.photoIDs
            context.delete(spot)
            local[spot.id] = nil
        }
        // Soubory mimo hlavni vlakno a naraz (kazde mazani prepisuje i `PhotoFacts`).
        if !gonePhotos.isEmpty { Task.detached(priority: .utility) { PhotoStore.delete(gonePhotos) } }

        // Hodnoceni: jeden zaznam na cloveka a spot.
        let ratings = (try? context.fetch(FetchDescriptor<SpotRating>())) ?? []
        var ratingByKey: [String: SpotRating] = [:]
        for rating in ratings { ratingByKey[rating.key] = rating }
        var seenRatings = Set<String>()
        for record in ratingRecords {
            guard let spotText = record["spotID"] as? String, let spotID = UUID(uuidString: spotText),
                  let author = record["authorID"] as? String, !author.isEmpty,
                  local[spotID] != nil, blockedUsers[author] == nil else { continue }
            let stars = Int(record["stars"] as? Int64 ?? 0)
            let key = SpotRating.key(spotID: spotID, authorID: author)
            seenRatings.insert(key)
            if let existing = ratingByKey[key] {
                // Prirazeni jen pri zmene: jinak by kazde stazeni prepsalo vsechno (ulozeni, prepocet mapy).
                let name = record.text("authorName", .nickname)
                let updated = record["updatedAt"] as? Date ?? existing.updatedAt
                if existing.stars != stars { existing.stars = stars }
                if existing.authorName != name { existing.authorName = name }
                if existing.updatedAt != updated { existing.updatedAt = updated }
                if existing.zone != .community { existing.zone = .community }
            } else {
                let rating = SpotRating(spotID: spotID, authorID: author, authorName: record.text("authorName", .nickname), stars: stars, zone: .community)
                rating.updatedAt = record["updatedAt"] as? Date ?? Date()
                context.insert(rating)
            }
        }
        let tileSpots = Set(local.values.filter { $0.isPublic && Geohash.isCovered($0.geohash, by: tiles) }.map(\.id))
        for rating in ratings where complete && rating.zone == .community && tileSpots.contains(rating.spotID) && !seenRatings.contains(rating.key) {
            context.delete(rating)
        }

        // Stav: posledni update u kazdeho spotu.
        let updates = updateRecords.compactMap { record -> StatusUpdate? in
            guard let spotID = record["spotID"] as? String, let raw = record["status"] as? String,
                  let status = SpotStatus(rawValue: raw),
                  blockedUsers[record["authorID"] as? String ?? ""] == nil else { return nil }
            return StatusUpdate(spotID: spotID, status: status, date: record["createdAt"] as? Date ?? record.creationDate ?? Date(), authorName: record.text("authorName", .nickname))
        }
        for (spotID, update) in StatusUpdate.latest(updates) {
            guard let uuid = UUID(uuidString: spotID), let spot = local[uuid] else { continue }
            if (spot.statusAt ?? .distantPast) < update.date {
                spot.status = update.status
                spot.statusAt = update.date
                spot.statusBy = update.authorName
            }
        }

        for record in reportRecords {
            guard let target = record["targetID"] as? String, let reporter = record["reporterID"] as? String else { continue }
            if (record["reason"] as? String) == ReportReason.removedBySpotOwner.rawValue {
                // Plati jen od autora spotu (podle toho, kdo zaznam opravdu vytvoril, ne podle pole).
                if let spotID = UUID(uuidString: record["spotID"] as? String ?? ""), let spot = local[spotID],
                   Self.creatorID(record, me: myID) == (spot.isCommunity ? spot.addedByID : myID) {
                    ownerRemoved.insert(target)
                }
                continue
            }
            reporters[target, default: [:]][reporter] = record["createdAt"] as? Date ?? record.creationDate ?? Date()
        }
        recomputeHidden()
        // Ulozit jen pri zmene a jako mezipamet (`saveCache`): bez zmeny se nic neprepocitava.
        if context.hasChanges {
            isSavingCache = true
            do {
                try context.save()
            } catch {
                stats.error = "save: \(error.localizedDescription)"
                print("Community merge save failed: \(error)")
            }
            isSavingCache = false
        }
        stats.cached = (try? context.fetchCount(FetchDescriptor<Spot>(predicate: #Predicate { $0.isCommunity }))) ?? 0
        lastFetch = stats
    }

    /// Zapise stazena pole do spotu v mezipameti. Jen pole, ktera se zmenila (od 2026-12-19): kazde prirazeni
    /// i stejne hodnoty spot oznaci jako zmeneny, takze kazde stazeni dlazdice ukladalo a prepocitavalo vsechno.
    private func apply(_ fields: PublicSpotFields, creator: String, to spot: Spot) {
        func set<T: Equatable>(_ key: ReferenceWritableKeyPath<Spot, T>, _ value: T) {
            if spot[keyPath: key] != value { spot[keyPath: key] = value }
        }
        set(\.name, fields.name)
        set(\.typeRaw, fields.typeRaw)
        set(\.extraTypesRaw, fields.extraTypesRaw)
        set(\.note, fields.note)
        set(\.bustRaw, fields.bustRaw)
        set(\.bestTime, fields.bestTime)
        set(\.bestTimeTagsRaw, fields.bestTimeTags ?? [])
        set(\.parkInfoRaw, fields.parkInfo ?? "")
        let removed = spot.photoIDs.filter { !fields.photoIDs.contains($0) }
        if !removed.isEmpty { PhotoStore.delete(removed) }
        set(\.photoIDs, fields.photoIDs)
        set(\.rejectedPhotoIDs, fields.rejectedPhotoIDs)
        set(\.latitude, fields.latitude)
        set(\.longitude, fields.longitude)
        set(\.createdAt, fields.createdAt)
        set(\.publishedAt, Optional(fields.publishedAt))
        set(\.publishedAnonymously, fields.isAnonymous)
        set(\.addedByID, creator)
        set(\.addedByName, fields.authorName)
        set(\.geohash, fields.geohash)
        set(\.verifiedOnSite, fields.verified == true)
        if spot.zone != .community { spot.zone = .community }
        set(\.isCommunity, true)
    }

    /// Kdo zaznam vytvoril. U mych zaznamu CloudKit vraci zastupne jmeno, nahradi se mym id.
    static func creatorID(_ record: CKRecord, me: String) -> String {
        let name = record.creatorUserRecordID?.recordName ?? ""
        return name == CKCurrentUserDefaultName ? me : name
    }

    // MARK: - Moje zverejnene spoty

    /// Zverejni muj spot i s fotkami. Od 2026-12-05 i fotky z importovane mapy (Krystof: pocitaji se
    /// jako fotka spotu). Vsechny projdou filtrem fotek a rozmazanim obliceju pri nahrani.
    func publish(_ spot: Spot, anonymous: Bool, includePhotos: Bool) {
        guard let context, !spot.isCommunity else { return }
        // Spot kamarada z crew zverejnuje jen on sam (od buildu 50).
        guard PublishControl.isMine(isCommunity: spot.isCommunity, addedByID: spot.addedByID, me: myID) else { return }
        // Spot odstraneny moderatorem uz verejny byt nemuze (zustava jen u autora).
        if isRemoved(spot) {
            notice = String(localized: "A moderator removed this spot from the community. It stays on your map.")
            return
        }
        // Fotky, ktere neprosly moderaci, uz znovu nejdou. Kdyz jina neni, neni co poslat.
        if includePhotos, RejectedPhotoRule.blocksPublishing(spot.photoIDs, rejected: isPhotoRejected) {
            notice = String(localized: "These photos didn't pass moderation. Add another photo of the spot and share it again.")
            return
        }
        spot.publishedAt = Date()
        spot.publishedAnonymously = anonymous
        copyFailedSpots.remove(spot.id.uuidString)
        spot.autoPublish = false
        spot.importPublishApproved = false
        // Jestli pujde k moderatorovi, se rozhodne pri nahrani (filtr fotek, rezim moderace).
        spot.reviewRaw = ReviewState.check.rawValue
        spot.privatePhotoIDs = RejectedPhotoRule.privatePhotos(spot.photoIDs, includePhotos: includePhotos, rejected: isPhotoRejected)
        spot.publishedPhotoIDs = []
        spot.publicFingerprint = ""
        spot.geohash = Geohash.encode(latitude: spot.latitude, longitude: spot.longitude)
        try? context.save()
        ensureSubscription()
        schedulePublishSync(delay: 0)
    }

    /// Nove spoty zverejnovat anonymne (menu > Ucet). Vychozi je pod prezdivkou.
    var publishAnonymouslyByDefault: Bool {
        get { UserDefaults.standard.bool(forKey: "community.anonymousDefault") }
        set { UserDefaults.standard.set(newValue, forKey: "community.anonymousDefault") }
    }

    /// Samo zverejneni (od buildu 15, spoty verejne jako vychozi): moje hotove spoty s `autoPublish`
    /// se zverejni. Jen v mojí hlavni zone (crew spoty nikdy), spoty z importu nikdy (`AutoPublishRule`),
    /// po souhlasu s pravidly, s iCloudem a s aspon jednou fotkou, ktera projde filtrem fotek.
    /// `explain` = rict proc ne (po akci cloveka).
    func publishReadySpots(explain: Bool = false) async {
        guard let context else { return }
        let candidates = ((try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.autoPublish || $0.importPublishApproved }))) ?? [])
            .filter { AutoPublishRule.isCandidate(autoPublish: $0.autoPublish, importApproved: $0.importPublishApproved,
                                                   isPublished: $0.publishedAt != nil, isCommunity: $0.isCommunity,
                                                   inCrew: !$0.zoneName.isEmpty, isImport: !$0.importSource.isEmpty,
                                                   isReady: SpotCompleteness(spot: $0).isReady) }
        guard !candidates.isEmpty else { return }
        guard rulesAccepted, canPublish else { return }
        let nickname = self.nickname.trimmingCharacters(in: .whitespaces)
        var published = 0
        var blocked: [PhotoBlockReason] = []
        // Jen id: filtr fotek ceka a spot se mezitim muze smazat (`ModelContext.liveSpot`).
        let ids = candidates.filter { !isRemoved($0) }.map(\.id)
        for id in ids {
            guard let before = context.liveSpot(id), before.publishedAt == nil else { continue }
            let usable = RejectedPhotoRule.publishable(before.photoIDs, rejected: isPhotoRejected).filter(PhotoStore.exists)
            let split = await PhotoGate.split(usable)
            guard !split.ok.isEmpty else {
                blocked += split.blocked.map(\.reason)
                continue
            }
            guard let spot = context.liveSpot(id), spot.publishedAt == nil else { continue }
            publish(spot, anonymous: publishAnonymouslyByDefault || nickname.isEmpty, includePhotos: true)
            published += 1
        }
        if published > 0 {
            notice = published == 1
                ? String(localized: "The spot is public now.")
                // Vic spotu se nahrava i minuty (filtr fotek, rozmazani, nahrani). Driv appka hlasila "jsou verejne"
                // hned, i kdyz se ve verejne databazi jeste nic nebylo (Viden, 2026-12-06).
                : String(localized: "\(CountText.spots(published)) are going public. Uploading takes a few minutes, keep Spotr open.")
        } else if explain, let first = blocked.first {
            notice = PhotoGate.notice([first], keptLocally: true) + " " + String(localized: "Add a real photo of the spot and it goes public.")
        }
    }

    // MARK: - Hotove spoty z importu (od 2026-12-06)

    /// Muzu zverejnovat: iCloud, nebo v Debug ukazkova komunita (`-demoCommunity`, zverejni se jen v telefonu).
    var canPublish: Bool {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoCommunity") { return true }
        #endif
        return canContribute
    }

    /// Hotove spoty z importu, ktere jde nabidnout ke zverejneni (`ImportPublishRule`).
    /// Fotka, ktera se z mapy jeste stahuje, se pocita.
    func readyImportSpots(_ spots: [Spot]) -> [Spot] {
        spots.filter {
            ImportPublishRule.isCandidate(isImport: !$0.importSource.isEmpty, isPublished: $0.publishedAt != nil,
                                          isCommunity: $0.isCommunity, inCrew: !$0.zoneName.isEmpty, isRemoved: isRemoved($0),
                                          alreadyApproved: $0.importPublishApproved,
                                          isReady: ImportPublishRule.isReady(name: $0.name, hasPhoto: $0.hasSpotPhoto,
                                                                             hasPhotoComing: !$0.pendingPhotoURLs.isEmpty))
        }
    }

    /// Jezdec rekl Ano v nabidce "Zverejnit N hotovych spotu?": spoty dostanou souhlas a zverejni se
    /// stejnou cestou jako vlastni (filtr fotek, rozmazani obliceju, anonymne podle nastaveni).
    /// Spoty, kterym se fotka jeste stahuje, se zverejni po stazeni (`ContentView`, konec stahovani).
    func approveImportPublish(_ spots: [Spot]) async {
        // Nabidka mohla byt otevrena dlouho: jen spoty, ktere porad existuji.
        guard let context else { return }
        let spots = spots.filter { !$0.isDeleted && $0.modelContext != nil }
        guard !spots.isEmpty else { return }
        for spot in spots { spot.importPublishApproved = true }
        try? context.save()
        let waiting = spots.filter { !$0.hasSpotPhoto && !$0.pendingPhotoURLs.isEmpty }.count
        await publishReadySpots(explain: true)
        if notice == nil && waiting > 0 {
            notice = String(localized: "The spots go public once their photos download.")
        }
    }

    /// Zrusi zverejneni: spot zustane jen u me, z verejne databaze se smaze pri dalsi synchronizaci.
    func unpublish(_ spot: Spot) {
        guard let context, spot.isPublished else { return }
        // Zverejneni spotu kamarada z crew rusi jen on sam (od buildu 50).
        guard PublishControl.canStop(isPublished: spot.isPublished, addedByID: spot.addedByID, me: myID) else { return }
        // Verejne kopie uz nejsou potreba, ukazuje se zase original (pri dalsim zverejneni vzniknou znovu).
        PhotoStore.deletePublicCopies(spot.publishedPhotoIDs)
        spot.publishedAt = nil
        spot.publishedPhotoIDs = []
        // Fotky zamitnute moderaci zustanou jen u me i po dalsim zverejneni.
        spot.privatePhotoIDs = RejectedPhotoRule.privatePhotos(spot.photoIDs, includePhotos: true, rejected: isPhotoRejected)
        spot.rejectedPhotoIDs = []
        spot.publicFingerprint = ""
        spot.reviewRaw = ""
        try? context.save()
        schedulePublishSync(delay: 0)
    }

    func schedulePublishSync(delay: Double = 1.5) {
        guard database != nil, !myID.isEmpty else { return }
        // Bezici kolo se neprerusuje (`PublishSchedule`), jen se po nem pusti dalsi.
        if PublishSchedule.action(isRunning: isPublishing) == .runAgainAfter {
            publishAgain = true
            return
        }
        publishTask?.cancel()
        publishTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            await syncPublished()
        }
    }

    /// Nahraje zmeny mych zverejnenych spotu a smaze ty, ktere uz verejne nejsou.
    ///
    /// Kolo trva i minuty (filtr fotek, nahravani) a spot se mezitim muze smazat nebo prestat byt verejny
    /// (karta, Moje importy, iCloud). Proto se drzi jen id a spot se po kazdem `await` nacte znovu
    /// (`ModelContext.liveSpot`). Drzeny smazany spot shodil build 28 pri otevreni zebricku.
    func syncPublished() async {
        guard let database, let context, !myID.isEmpty else { return }
        if isPublishing { publishAgain = true; return }
        isPublishing = true
        defer {
            isPublishing = false
            if publishAgain { publishAgain = false; schedulePublishSync() }
        }
        let me = myID
        var round = PublishRound(pushed: UserDefaults.standard.dictionary(forKey: Keys.pushed) as? [String: [String]] ?? [:])
        // Jedno nacteni mych verejnych spotu na cele kolo (od 2026-12-19). Drive se pro kazdy spot nacitala
        // cela databaze (pocet nenahranych), stovky verejnych spotu tak zasekly telefon na minuty.
        let published = Self.publishedSpotList(in: context, me: me)
        // Spoty, ktere jeste nikdy nebyly nahrane, napred (ostatni je bez nich vubec nevidi).
        let ids = PublishBacklog.order(published.map { PublishBacklog.Item(id: $0.id, uploaded: !$0.publicFingerprint.isEmpty) })
        var notUploaded = Set(published.filter { $0.publicFingerprint.isEmpty }.map(\.id))
        // Aktualni spoty bez prace (`PublishRound.isUpToDate`) se preskoci bez dalsiho cteni z databaze.
        // Hodnoty hned (pred prvnim `await`), otisky (JSON pro kazdy spot) mimo hlavni vlakno.
        let checkedSpots = Set(photoChecks.values.map(\.spotID))
        let name = nickname
        var snapshots: [(id: UUID, snapshot: PublishRound.Snapshot, fields: PublicSpotFields?)] = published.map { spot in
            (spot.id, PublishRound.Snapshot(
                photoIDs: spot.photoIDs, publishedPhotoIDs: spot.publishedPhotoIDs, privatePhotoIDs: spot.privatePhotoIDs,
                geohash: spot.geohash, tile: Geohash.encode(latitude: spot.latitude, longitude: spot.longitude),
                reviewRaw: spot.reviewRaw, uploadedFingerprint: spot.publicFingerprint, currentFingerprint: "",
                hasPhotoChecks: checkedSpots.contains(spot.id.uuidString)),
             spot.publicFingerprint.isEmpty ? nil : PublicSpotFields.make(from: spot, authorID: me, authorName: name))
        }
        let fields = snapshots.map(\.fields)
        let fingerprints = await Task.detached(priority: .utility) { fields.map { $0?.fingerprint ?? "" } }.value
        for i in snapshots.indices { snapshots[i].snapshot.currentFingerprint = fingerprints[i] }
        var upToDate = Set<UUID>()
        let copyFailures = publicCopyFailures
        for item in snapshots where PublishRound.isUpToDate(item.snapshot, exists: { PhotoStore.exists($0) && !copyFailures.isSkipped($0) },
                                                            isRejected: isPhotoRejected) {
            upToDate.insert(item.id)
            round.pushed[item.id.uuidString] = item.snapshot.publishedPhotoIDs
        }
        // Kdyz jezdec appku zavre, iOS ji necha chvili dokoncit nahravani (jinak se kolo zastavi hned).
        let background = UIApplication.shared.beginBackgroundTask(withName: "PublishSync")
        defer { if background != .invalid { UIApplication.shared.endBackgroundTask(background) } }
        uploadBacklog = notUploaded.count

        var uploadedAny = false
        for id in ids where !upToDate.contains(id) {
            let before = context.liveSpot(id)?.publicFingerprint
            await syncPublishedSpot(id, me: me, database: database, context: context, round: &round)
            let after = context.liveSpot(id).flatMap { $0.isPublished ? $0 : nil }
            if after == nil || after?.publicFingerprint.isEmpty == false { notUploaded.remove(id) }
            uploadBacklog = notUploaded.count
            // Spot se nahral nebo zmenil: body, level a zebricek se po chvili klidu prepocitaji samy.
            if let fingerprint = after?.publicFingerprint, !fingerprint.isEmpty, fingerprint != before {
                uploadedAny = true
                contributionsChanged()
            }
            // Hlavni vlakno na chvili pustit (mapa, karta), i kdyz spot nic nenahraval.
            await Task.yield()
        }

        // Spoty, ktere uz nejsou verejne (zruseno zverejneni nebo smazane): pryc z verejne databaze.
        // Znovu z databaze, ne ze seznamu na zacatku: behem kola mohl nejaky spot zmizet.
        let current = Set(Self.publishedSpotIDs(in: context, me: me).map(\.uuidString))
        for (key, photos) in round.pushed where !current.contains(key) {
            guard let id = UUID(uuidString: key) else { round.pushed[key] = nil; continue }
            // Verejny spot kamarada z crew: starsi build ho mohl zapsat jako muj. Ze seznamu pryc, nemazat (od 1.2.1).
            if let local = context.liveSpot(id), local.isAddedByOther(myID: me) { round.pushed[key] = nil; continue }
            let spotRecord = CKRecord.ID(recordName: PublicRecord.spotName(id))
            if let found = try? await database.records(for: [spotRecord], desiredKeys: [])[spotRecord]?.get(),
               !PublishOwner.deletes(creatorID: Self.creatorID(found, me: me), me: me) {
                round.pushed[key] = nil
                continue
            }
            var records = [spotRecord]
            records += photos.map { CKRecord.ID(recordName: PublicRecord.photoName($0)) }
            do {
                // Fotky od ostatnich smazat nejde (nejsou moje), zustanou bez spotu a nikde se neukazou.
                _ = try await database.modifyRecords(saving: [], deleting: records)
                round.pushed[key] = nil
                // Prebite fotky, ktere cekaly na moderatora (od verze 1.2): zaznamy ve fronte pryc.
                await dropPhotoChecks(spotKey: key)
            } catch {
                round.failed = true
            }
        }
        UserDefaults.standard.set(round.pushed, forKey: Keys.pushed)
        if round.changed { try? context.save() }
        // Street knowledge verejnych spotu (moje zapisy), viz PublicKnowledge.swift.
        let knowledgeFailed = await syncPublicKnowledge()
        if !round.blockedReasons.isEmpty { notice = PhotoGate.notice(round.blockedReasons, keptLocally: true) }
        if uploadedAny { contributionsChanged(roundFinished: true) }
        schedulePublishRetry(failed: round.failed || knowledgeFailed)
    }

    /// Po kole s chybou (spatny signal) dalsi pokus sam po pauze, ktera se prodluzuje (`PublishRetry`, od 1.2.1).
    /// Driv se zkusilo az po dalsi ulozene zmene nebo novem startu appky.
    private func schedulePublishRetry(failed: Bool) {
        publishRetryTask?.cancel()
        publishRetryTask = nil
        guard let delay = publishRetry.roundFinished(failed: failed) else { return }
        print("Community: some public changes failed, retry in \(Int(delay)) s")
        publishRetryTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            schedulePublishSync(delay: 0)
        }
    }

    /// Muj zverejneny spot se jeste nenahral do verejne databaze (karta: Ceka na nahrani, od 1.2.1).
    func isWaitingForUpload(_ spot: Spot) -> Bool {
        canContribute && PublishOwner.isWaitingForUpload(isPublished: spot.isPublished, addedByID: spot.addedByID, me: myID,
                                                         uploadedFingerprint: spot.publicFingerprint)
    }

    // MARK: Fotky, ze kterych nejde vyrobit verejna kopie (od buildu 50)

    /// Verejnou kopii fotky nebo videa se nepodarilo vyrobit (chybi soubor, vadny soubor, export videa).
    struct PublicCopyFailure: Error {}

    var publicCopyFailures: PublicCopyFailures {
        get {
            guard let data = UserDefaults.standard.data(forKey: Keys.copyFailures) else { return PublicCopyFailures() }
            return (try? JSONDecoder().decode(PublicCopyFailures.self, from: data)) ?? PublicCopyFailures()
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: Keys.copyFailures) }
    }

    /// Moje spoty, ktere nesly ven, protoze z zadne fotky nejde vyrobit verejna kopie (karta to rekne).
    var copyFailedSpots: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: Keys.copyFailedSpots) ?? []) }
        set { UserDefaults.standard.set(Array(newValue).sorted(), forKey: Keys.copyFailedSpots) }
    }

    /// Nahrani fotky selhalo. Vraci true, kdyz se fotka tim vynechala (kopie nejde vyrobit opakovane).
    /// Chyba site se nepocita, pokusy na pozadi appky taky ne (`PublicCopyFailures`).
    func publicCopyFailed(_ photo: String, _ error: Error) -> Bool {
        guard error is PublicCopyFailure else { return false }
        var memory = publicCopyFailures
        let skipped = memory.failed(photo, inForeground: UIApplication.shared.applicationState == .active)
        publicCopyFailures = memory
        if skipped { print("Community: public copy of a photo failed \(PublicCopyFailures.limit)x, skipping it") }
        return skipped
    }

    func publicCopySucceeded(_ photo: String) {
        var memory = publicCopyFailures
        guard memory.isSkipped(photo) || memory.counts[photo] != nil else { return }
        memory.succeeded(photo)
        publicCopyFailures = memory
    }

    /// Fotky mojeho spotu, ktere se do komunity nedostaly, protoze z nich nejde vyrobit verejna kopie.
    func unpreparedPhotos(of spot: Spot) -> [String] {
        guard !spot.isCommunity else { return [] }
        let memory = publicCopyFailures
        guard !memory.counts.isEmpty else { return [] }
        return spot.photoIDs.filter { memory.isSkipped($0) && !spot.publishedPhotoIDs.contains($0) && !spot.privatePhotoIDs.contains($0) }
    }

    /// Spot nesel ven, protoze z zadne fotky nejde vyrobit verejna kopie.
    func failedForPhotos(_ spot: Spot) -> Bool {
        !spot.isPublished && copyFailedSpots.contains(spot.id.uuidString)
    }

    /// Id mych zverejnenych spotu (hodnoty, ne zive objekty).
    static func publishedSpotIDs(in context: ModelContext, me: String) -> [UUID] {
        publishedSpotList(in: context, me: me).map(\.id)
    }

    /// Moje zverejnene spoty jako hodnoty (id a jestli uz byl nahrany), pro poradi a pocet nenahranych.
    static func publishedSpots(in context: ModelContext, me: String) -> [PublishBacklog.Item] {
        publishedSpotList(in: context, me: me).map { PublishBacklog.Item(id: $0.id, uploaded: !$0.publicFingerprint.isEmpty) }
    }

    /// Moje zverejnene spoty. Jen ty z databaze (od 2026-12-19), ne vsechny spoty vcetne tisicu cizich.
    /// Objekty jen do prvniho `await` (pak muzou byt smazane), dal pres id a `ModelContext.liveSpot`.
    /// Od 1.2.1 bez verejnych spotu kamaradu z crew: ty nahrava jen telefon autora (`PublishOwner`).
    static func publishedSpotList(in context: ModelContext, me: String) -> [Spot] {
        let descriptor = FetchDescriptor<Spot>(predicate: #Predicate { !$0.isCommunity && $0.publishedAt != nil })
        let found = (try? context.fetch(descriptor)) ?? ((try? context.fetch(FetchDescriptor<Spot>())) ?? [])
        return found.filter { PublishOwner.uploadsHere(isPublished: $0.isPublished, addedByID: $0.addedByID, me: me) }
    }

    /// Jeden spot z `syncPublished`. Po kazdem `await` se spot nacte znovu: smazany nebo uz neverejny
    /// se preskoci a co se z nej uz nahralo, smaze se z verejne databaze na konci kola (`PublishRound.forget`).
    private func syncPublishedSpot(_ id: UUID, me: String, database: CKDatabase, context: ModelContext, round: inout PublishRound) async {
        let key = id.uuidString
        var uploaded: [String] = []
        func current() -> Spot? { context.liveSpot(id).flatMap { $0.isPublished ? $0 : nil } }

        guard var spot = current() else { return }
        // Prebite fotky, ktere cekaji na moderatora a uz u spotu nejsou nebo neprosly: zaznamy pryc (od verze 1.2).
        await cleanPhotoChecks(spotKey: key, photoIDs: spot.photoIDs)
        guard let afterClean = current() else { return }
        spot = afterClean
        // Spot, o kterem telefon nevi, ze je novy, a jeste se nenahral: kdyz ve verejne databazi neni, jde pres
        // moderaci jako novy (od buildu 50). Bez odpovedi serveru zatim nenahravat, kolo se zopakuje.
        if PublishReview.needsServerCheck(reviewRaw: spot.reviewRaw, uploadedFingerprint: spot.publicFingerprint) {
            let recordID = CKRecord.ID(recordName: PublicRecord.spotName(id))
            let exists: Bool
            switch try? await database.records(for: [recordID], desiredKeys: [])[recordID] {
            case .success?:
                exists = true
            case .failure(let error)? where (error as? CKError)?.code == .unknownItem:
                exists = false
            default:
                round.failed = true
                return
            }
            guard let afterServer = current() else { return }
            spot = afterServer
            let review = PublishReview.reviewAfterServerCheck(recordExists: exists)
            if spot.reviewRaw != review {
                spot.reviewRaw = review
                round.changed = true
            }
        }
        // Nove fotky nahrat, odebrane smazat. Od 2026-12-05 i fotky z importovane mapy.
        let unsent = spot.photoIDs.filter {
            !spot.publishedPhotoIDs.contains($0) && !spot.privatePhotoIDs.contains($0) && !isPhotoRejected($0) && PhotoStore.exists($0)
        }
        // Fotky, ze kterych opakovane nejde vyrobit verejna kopie, se uz nezkousi (od buildu 50).
        let copyFailures = publicCopyFailures
        var skippedPhotos = unsent.filter(copyFailures.isSkipped).count
        let candidates = unsent.filter { !copyFailures.isSkipped($0) }
        // Filtr fotek: co nevypada jako spot (screenshot, jidlo, selfie...), zustane jen u me.
        let (toUpload, blocked) = await PhotoGate.split(candidates)
        guard let afterCheck = current() else { return }
        spot = afterCheck
        if !blocked.isEmpty {
            spot.privatePhotoIDs.append(contentsOf: blocked.map(\.id).filter { !spot.privatePhotoIDs.contains($0) })
            round.blockedReasons += blocked.map(\.reason)
            round.changed = true
        }
        let anonymous = spot.publishedAnonymously
        let geohash = spot.geohash
        // Prebite fotky u uz schvaleneho spotu jdou napred k moderatorovi, ke spotu az po schvaleni (`PhotoCheckRule`).
        let routed = await routePhotoChecks(toUpload, spotID: id, reviewRaw: spot.reviewRaw, anonymous: anonymous, geohash: geohash)
        // Prebita fotka se nenahrala pro moderatora: kolo se samo zopakuje (od buildu 50).
        if routed.failed { round.failed = true }
        guard let afterRoute = current() else { return round.forget(key, uploaded: uploaded) }
        spot = afterRoute
        for photo in routed.approved where !spot.publishedPhotoIDs.contains(photo) {
            spot.publishedPhotoIDs.append(photo)
            round.changed = true
        }
        var failedUploads = 0
        for photo in routed.upload {
            var sent = false
            do {
                try await uploadPhoto(photo, spotID: id, ownerID: "", anonymous: anonymous, geohash: geohash)
                uploaded.append(photo)
                sent = true
                publicCopySucceeded(photo)
            } catch {
                if publicCopyFailed(photo, error) {
                    // Fotka se vynechala: spot se nahraje bez ni (novy bez zadne fotky nejde ven, `.noPhoto`).
                    skippedPhotos += 1
                } else {
                    round.failed = true
                    failedUploads += 1
                }
            }
            guard let afterUpload = current() else { return round.forget(key, uploaded: uploaded) }
            spot = afterUpload
            if sent, !spot.publishedPhotoIDs.contains(photo) {
                spot.publishedPhotoIDs.append(photo)
                round.changed = true
            }
        }
        // Odebrane fotky a fotky zamitnute moderaci (zustavaji v telefonu, bez verejne kopie).
        let removed = PublishRound.photosToRemove(published: spot.publishedPhotoIDs, photoIDs: spot.photoIDs, isRejected: isPhotoRejected)
        if !removed.isEmpty {
            _ = try? await database.modifyRecords(saving: [], deleting: removed.map { CKRecord.ID(recordName: PublicRecord.photoName($0)) })
            guard let afterRemove = current() else { return round.forget(key, uploaded: uploaded) }
            spot = afterRemove
            spot.publishedPhotoIDs.removeAll { removed.contains($0) }
            PhotoStore.deletePublicCopies(removed)
            round.changed = true
        }
        // Prirazeni jen pri zmene: kazda zmena by vyvolala dalsi ulozeni a dalsi kolo synchronizace.
        let tile = Geohash.encode(latitude: spot.latitude, longitude: spot.longitude)
        if spot.geohash != tile { spot.geohash = tile; round.changed = true }
        // Fronta ke schvaleni: po zverejneni se rozhodne, jestli spot pujde k moderatorovi. Az po nahrani vsech
        // fotek (od 1.2.1): jinak by se rozhodlo bez fotky, ktera se nenahrala, a ta by pak sla ven bez kontroly.
        switch PublishReview.step(reviewRaw: spot.reviewRaw, failedUploads: failedUploads,
                                  uploadedPhotos: spot.publishedPhotoIDs.count, skippedPhotos: skippedPhotos) {
        case .noPhoto:
            // Ze zadne fotky nejde vyrobit verejna kopie: spot nejde ven, zustane jen u me a karta rekne proc.
            print("Community: no photo of a new spot could be prepared, not publishing it")
            unpublish(spot)
            copyFailedSpots.insert(key)
            round.changed = true
            return
        case .wait:
            // Spot zatim nenahravat, dalsi kolo to zkusi znovu (`PublishRetry`). Nahrane fotky si kolo pamatuje.
            round.pushed[key] = spot.publishedPhotoIDs + heldPhotoChecks(spotKey: key).filter { !spot.publishedPhotoIDs.contains($0) }
            return
        case .keep:
            break
        case .decide:
            let unsure = await ReviewPhotos.unsure(spot.publishedPhotoIDs)
            guard let afterReview = current() else { return round.forget(key, uploaded: uploaded) }
            spot = afterReview
            let rejected = moderation[key]?.action == .reject || voteRejections[key] != nil
            let needs = ReviewRule.needsReview(mode: reviewMode, unsurePhotos: unsure.count, wasRejected: rejected)
            spot.reviewRaw = needs ? ReviewState.pending.rawValue : ""
            round.changed = true
        }
        let fields = PublicSpotFields.make(from: spot, authorID: me, authorName: nickname)
        if fields.fingerprint != spot.publicFingerprint {
            let record = CKRecord(recordType: PublicRecord.spot, recordID: CKRecord.ID(recordName: PublicRecord.spotName(id)))
            fields.write(to: record)
            var savedFingerprint: String?
            var clearReview = false
            do {
                do {
                    try await save(record)
                    savedFingerprint = fields.fingerprint
                } catch where (fields.verified == true || fields.review != nil) && SchemaFallback.applies(to: error) {
                    // Pojistka, dokud pole verifiedOnSite a review nejsou v produkcnim schematu: spot bez nich.
                    // Jen pri chybe schematu (od 1.2.1), ne pri vypadku site: novy spot by sel ven bez moderatora.
                    // Otisk bez nich, at se po nasazeni schematu nahraje znovu i se znackou.
                    // Bez pole review spot na moderatora necekat nemuze (je verejny jako drive).
                    let plain = fields.withoutVerified
                    let retry = CKRecord(recordType: PublicRecord.spot, recordID: record.recordID)
                    plain.write(to: retry)
                    try await save(retry)
                    savedFingerprint = plain.fingerprint
                    clearReview = fields.review != nil
                }
            } catch {
                round.failed = true
                print("Publish failed: \(error)")
            }
            guard let afterSave = current() else { return round.forget(key, uploaded: uploaded) }
            spot = afterSave
            if let savedFingerprint {
                spot.publicFingerprint = savedFingerprint
                if clearReview { spot.reviewRaw = "" }
                round.changed = true
            }
        }
        // I fotky ve fronte moderatora: kdyz spot prestane byt verejny, smazou se z verejne databaze taky.
        round.pushed[key] = spot.publishedPhotoIDs + heldPhotoChecks(spotKey: key).filter { !spot.publishedPhotoIDs.contains($0) }
    }

    /// Nahraje fotku do verejne databaze (mensi kopie 1200 px, bez GPS, s rozmazanymi obliceji).
    /// - Parameter ownerID: vlastnik spotu, kdyz jde o cizi spot (dostane ji ke schvaleni). Prazdne = muj spot.
    func uploadPhoto(_ id: String, spotID: UUID, ownerID: String, anonymous: Bool, geohash: String) async throws {
        let record = CKRecord(recordType: PublicRecord.photo, recordID: CKRecord.ID(recordName: PublicRecord.photoName(id)))
        record["spotID"] = spotID.uuidString
        record["spotOwnerID"] = ownerID
        record["authorID"] = anonymous ? "" : myID
        record["authorName"] = anonymous ? "" : nickname
        record["createdAt"] = Date()
        try await attachPublicCopy(id, to: record)
        try await save(record)
        knownPhotos.insert(id)
    }

    /// Vyrobi verejnou kopii (obliceje a hlavy postav rozmazane, `PublicCopy`) a prida ji do zaznamu.
    /// Kopie zustane v telefonu vedle originalu a ukazuje se u zverejneneho spotu: jeden vypocet,
    /// v telefonu i ve verejne databazi presne stejny obrazek. Original zustava puvodni.
    private func attachPublicCopy(_ id: String, to record: CKRecord) async throws {
        let made = await Task.detached(priority: .utility) { PhotoStore.makePublicCopy(id) }.value
        guard made else { throw PublicCopyFailure() }
        // Video (od verze 1.1): rozmazane obliceje v kazdem snimku, plakat = prvni snimek rozmazaneho videa.
        if VideoRules.isVideo(id) {
            let video = await Task.detached(priority: .utility) { await PhotoStore.makePublicVideo(id) }.value
            guard video else { throw PublicCopyFailure() }
            record["video"] = CKAsset(fileURL: PhotoStore.publicVideoURL(id))
        }
        record["full"] = CKAsset(fileURL: PhotoStore.publicURL(for: id, .full))
        let thumb = PhotoStore.publicURL(for: id, .thumb)
        if FileManager.default.fileExists(atPath: thumb.path) { record["thumb"] = CKAsset(fileURL: thumb) }
        photoRevision += 1
    }

    // MARK: - Fotky zverejnene pred rozmazanim obliceju (pred buildem 18)

    /// Jednou po aktualizaci (a po nove instalaci): moje fotky ve verejne databazi znovu nahraje
    /// s rozmazanymi obliceji a necha si stejnou kopii v telefonu. Jen zaznamy, ktere jsem vytvoril ja
    /// (fotky mych zverejnenych spotu a moje fotky navrzene k cizim spotum, i schvalene). Schvalene
    /// fotky od ostatnich na mem spotu nejsou moje a jsou uz rozmazane od nich. Pri chybe site zkusi
    /// znovu pri dalsim spusteni.
    func reblurOldPublicPhotos() async {
        guard let database, let context, !myID.isEmpty, !UserDefaults.standard.bool(forKey: Keys.reblurDone) else { return }
        let me = myID
        let spots = Self.publishedSpotList(in: context, me: me)
        let ids = PublicCopyRule.reblurCandidates(published: spots.map(\.publishedPhotoIDs),
                                                  suggested: suggestions.values.flatMap { $0 }, exists: PhotoStore.exists)
        var failed = false
        var redone = 0
        for start in stride(from: 0, to: ids.count, by: 100) {
            let chunk = ids[start..<min(start + 100, ids.count)].map { CKRecord.ID(recordName: PublicRecord.photoName($0)) }
            let results: [CKRecord.ID: Result<CKRecord, Error>]
            do {
                results = try await database.records(for: chunk, desiredKeys: ["spotID"])
            } catch {
                failed = true
                continue
            }
            for recordID in chunk {
                switch results[recordID] {
                case .success(let found)?:
                    guard PublicCopyRule.isMine(creatorID: Community.creatorID(found, me: me), me: me) else { continue }
                    let id = String(recordID.recordName.dropFirst("photo.".count))
                    let record = CKRecord(recordType: PublicRecord.photo, recordID: recordID)
                    do {
                        try await attachPublicCopy(id, to: record)
                        try await save(record)
                        redone += 1
                    } catch {
                        failed = true
                    }
                case .failure(let error)?:
                    // Zaznam uz neni (smazany, odmitnuty): neni co prepsat.
                    if (error as? CKError)?.code != .unknownItem { failed = true }
                case nil:
                    failed = true
                }
            }
        }
        if !failed { UserDefaults.standard.set(true, forKey: Keys.reblurDone) }
        print("Community: re-blurred \(redone) public photos\(failed ? ", some will retry" : "")")
    }

    // MARK: - Kontrola mych verejnych spotu (od 2026-12-06, Viden)

    /// Pri kazdem spusteni: moje zverejnene spoty, ktere telefon povazuje za nahrane, porovna se zaznamy
    /// ve verejne databazi (`PublishCheck`). Chybejici spot nebo fotka, spatna dlazdice nebo poloha:
    /// otisk se smaze a dalsi kolo zverejnovani spot nahraje znovu. Bez site nic, zkusi se pristi spusteni.
    func checkPublishedSpots() async {
        guard let database, let context, !myID.isEmpty else { return }
        struct Local {
            let id: UUID
            let latitude: Double
            let longitude: Double
            let published: [String]
        }
        // Hodnoty, ne zive objekty: dotazy cekaji a spot se mezitim muze smazat (`ModelContext.liveSpot`).
        let locals = Self.publishedSpotList(in: context, me: myID)
            .filter { !$0.publicFingerprint.isEmpty }
            .map { Local(id: $0.id, latitude: $0.latitude, longitude: $0.longitude, published: $0.publishedPhotoIDs) }
        guard !locals.isEmpty else { return }

        var servers: [UUID: PublishCheck.Server] = [:]
        var answered = Set<UUID>()
        for chunk in PublishCheck.chunks(locals) {
            let ids = chunk.map { CKRecord.ID(recordName: PublicRecord.spotName($0.id)) }
            guard let results = try? await database.records(for: ids, desiredKeys: ["geohash", "location", "photoIDs"]) else {
                print("Community: published check skipped (offline)")
                return
            }
            for (local, recordID) in zip(chunk, ids) {
                switch results[recordID] {
                case .success(let record)?:
                    let location = record["location"] as? CLLocation
                    servers[local.id] = PublishCheck.Server(geohash: record["geohash"] as? String,
                                                            latitude: location?.coordinate.latitude, longitude: location?.coordinate.longitude,
                                                            photoIDs: record["photoIDs"] as? [String] ?? [])
                    answered.insert(local.id)
                case .failure(let error)? where (error as? CKError)?.code == .unknownItem:
                    answered.insert(local.id) // zaznam neni
                default:
                    break // nejista odpoved: nechat byt
                }
            }
        }

        // Zverejnene fotky: ktere ve verejne databazi opravdu jsou (jen id, bez stahovani obrazku).
        var existing = Set<String>()
        for chunk in PublishCheck.chunks(locals.flatMap(\.published)) {
            let ids = chunk.map { CKRecord.ID(recordName: PublicRecord.photoName($0)) }
            guard let results = try? await database.records(for: ids, desiredKeys: ["spotID"]) else { return }
            for (photo, recordID) in zip(chunk, ids) {
                if case .failure(let error)? = results[recordID], (error as? CKError)?.code == .unknownItem { continue }
                existing.insert(photo) // je tam, nebo nejista odpoved (radsi nenahravat znovu)
            }
        }

        // Navrhy uprav (od verze 1.2): role Moderator mohla polohu ve `PublicSpot` prepsat podle schvaleneho navrhu.
        // Napred zapect (stazeni navrhu k mym spotum). Kdyz se to nepovede, polohu ted neporovnavat, jinak by
        // spot nahral zpatky starou polohu (`EditBakeGuard`). Zkusi se pri dalsim spusteni.
        let edits = EditSuggestionCenter.shared
        if !EditBakeGuard.checksLocation(edits.ownerFetch), let result = await edits.refreshForMySpots(), !result.applied.isEmpty {
            AlertCenter.shared.addLocal(result.applied)
        }
        let checksLocation = EditBakeGuard.checksLocation(edits.ownerFetch)
        if !checksLocation { print("Community: published check without location (suggested edits unknown)") }

        var repaired = 0
        for local in locals where answered.contains(local.id) {
            // Po zapeceni se poloha v telefonu mohla zmenit: porovnat s dnesni.
            let now = context.liveSpot(local.id)
            let fix = PublishCheck.repair(latitude: now?.latitude ?? local.latitude, longitude: now?.longitude ?? local.longitude,
                                          published: local.published, server: servers[local.id], existingPhotos: existing,
                                          checksLocation: checksLocation)
            guard fix.isNeeded, let spot = context.liveSpot(local.id), spot.isPublished else { continue }
            spot.publicFingerprint = ""
            spot.publishedPhotoIDs.removeAll { fix.photos.contains($0) }
            repaired += 1
        }
        print("Community: checked \(locals.count) public spots, \(repaired) to upload again")
        guard repaired > 0 else { return }
        try? context.save()
        schedulePublishSync(delay: 0)
    }

    /// Moje zverejnene spoty, ktere cekaji na moderatora: znovu podle dnesnich pravidel filtru fotek
    /// (`ReviewRule.releasesWaiting`). Spoty z importu cekaly jen proto, ze fotky z map nemaji udaje
    /// fotoaparatu. Pusteny spot dostane `review` = "approved" a pri dalsim kole se prepise ve verejne databazi.
    func releaseWaitingSpots() async {
        guard let context else { return }
        let ids = Self.publishedSpotList(in: context, me: myID)
            .filter { $0.reviewRaw == ReviewState.pending.rawValue }
            .map(\.id)
        guard !ids.isEmpty else { return }
        var released = 0
        for id in ids {
            guard let before = context.liveSpot(id) else { continue }
            let unsure = await ReviewPhotos.unsure(before.publishedPhotoIDs)
            guard let spot = context.liveSpot(id), spot.isPublished, spot.reviewRaw == ReviewState.pending.rawValue else { continue }
            let key = id.uuidString
            let rejected = moderation[key]?.action == .reject || voteRejections[key] != nil
            guard ReviewRule.releasesWaiting(mode: reviewMode, unsurePhotos: unsure.count, wasRejected: rejected, decision: moderation[key]) else { continue }
            spot.reviewRaw = ReviewState.approved.rawValue
            released += 1
        }
        print("Community: \(ids.count) waiting spots, \(released) released")
        guard released > 0 else { return }
        try? context.save()
        schedulePublishSync(delay: 0)
    }

    /// Ukazana fotka mojeho zverejneneho spotu nema v telefonu verejnou kopii (zverejneno z jineho telefonu,
    /// nova instalace): stahne se z verejne databaze, at je presne stejna jako u ostatnich.
    func requestPublicCopy(_ id: String, _ variant: PhotoStore.Variant, shown: PhotoShown) {
        guard database != nil,
              PublicCopyRule.shouldFetch(shown, hasPublicCopy: PhotoStore.hasPublicCopy(id), reblurDone: UserDefaults.standard.bool(forKey: Keys.reblurDone))
        else { return }
        let key = "public|\(id)|\(variant == .full ? "f" : "t")"
        guard !photoRequests.contains(key), failedPhotos.canTry(key, now: Date()) else { return }
        photoRequests.insert(key)
        Task {
            await downloadPhoto(id, variant, asPublicCopy: true)
            photoRequests.remove(key)
        }
    }

    func save(_ record: CKRecord) async throws {
        guard let database else { throw CKError(.notAuthenticated) }
        let (results, _) = try await database.modifyRecords(saving: [record], deleting: [], savePolicy: .changedKeys)
        if case .failure(let error) = results[record.recordID] { throw error }
    }

    // MARK: - Fotky k cizim spotum (ke schvaleni autorem)

    /// Fotky, ktere jsem poslal k cizim spotum a cekaji na schvaleni (id spotu -> id fotek).
    private(set) var suggestions: [String: [String]] = UserDefaults.standard.dictionary(forKey: "community.suggestions") as? [String: [String]] ?? [:]

    /// Moje fotky k tomuto spotu, ktere autor jeste neschvalil ani neodmitl.
    func waitingSuggestions(for spot: Spot) -> [String] {
        (suggestions[spot.id.uuidString] ?? []).filter { !spot.photoIDs.contains($0) && !spot.rejectedPhotoIDs.contains($0) }
    }

    /// Posle fotky (uz ulozene v telefonu) autorovi ciziho spotu ke schvaleni.
    func suggestPhotos(_ ids: [String], for spot: Spot) async {
        // Volano z Tasku: spot uz mohl zmizet (smazany objekt nejde cist, jen `isDeleted` a `modelContext`).
        guard !spot.isDeleted, spot.modelContext != nil else { PhotoStore.delete(ids); return }
        guard spot.isCommunity, !ids.isEmpty else { return }
        // Hodnoty hned: cizi spot muze behem nahravani zmizet z mezipameti (uklid dlazdic), `ModelContext.liveSpot`.
        let spotID = spot.id, ownerID = spot.addedByID, geohash = spot.geohash
        let wasOld = AchievementLog.isOld(spot)
        guard canContribute else {
            PhotoStore.delete(ids)
            notice = String(localized: "Sign in to iCloud to add photos to community spots.")
            return
        }
        // Filtr fotek: co nevypada jako spot, se neposle vubec (a smaze se, k cizimu spotu patrila jen tahle kopie).
        // Nejvys 2 videa na spot (`VideoRules`): pocitaji se i moje videa, ktera cekaji na schvaleni.
        let waiting = (suggestions[spotID.uuidString] ?? []).filter { !spot.rejectedPhotoIDs.contains($0) }
        let limited = VideoRules.limit(existing: spot.photoIDs + waiting.filter { !spot.photoIDs.contains($0) }, adding: ids)
        if !limited.dropped.isEmpty {
            PhotoStore.delete(limited.dropped)
            notice = String(localized: "This spot already has 2 videos.")
            if limited.accepted.isEmpty { return }
        }
        let (allowed, blocked) = await PhotoGate.split(limited.accepted)
        if !blocked.isEmpty {
            PhotoStore.delete(blocked.map(\.id))
            notice = PhotoGate.notice(blocked.map(\.reason), keptLocally: false)
            if allowed.isEmpty { return }
        }
        var sent: [String] = []
        for id in allowed {
            do {
                try await uploadPhoto(id, spotID: spotID, ownerID: ownerID, anonymous: false, geohash: geohash)
                sent.append(id)
                // Prebita fotka (od verze 1.2): krome autora spotu ji zkontroluje i moderator.
                if PhotoFacts.isOverruled(id) { await queuePhotoCheck(id, spotID: spotID, geohash: geohash) }
            } catch {
                print("Suggest failed: \(error)")
            }
        }
        if !sent.isEmpty {
            suggestions[spotID.uuidString, default: []] += sent
            UserDefaults.standard.set(suggestions, forKey: Keys.suggestions)
            if wasOld { AchievementLog.record(.freshShot, spotID.uuidString) }
            let sentText = String(localized: "Sent. The spot's author will approve your photos.")
            notice = blocked.isEmpty ? sentText : PhotoGate.notice(blocked.map(\.reason), keptLocally: false) + "\n" + sentText
        } else {
            notice = String(localized: "Couldn't send the photos. Check your connection and try again.")
        }
    }

    // MARK: - Fotky ke schvaleni (moje spoty)

    func refreshPending() async {
        guard database != nil, let context, !myID.isEmpty else { return }
        do {
            let records = try await query(PublicRecord.photo, NSPredicate(format: "spotOwnerID == %@", myID), desiredKeys: ["spotID", "authorID", "authorName", "createdAt"])
            let photos = records.compactMap { record -> PendingPhoto? in
                guard let spotText = record["spotID"] as? String, let spotID = UUID(uuidString: spotText) else { return nil }
                let id = String(record.recordID.recordName.dropFirst("photo.".count))
                return PendingPhoto(id: id, spotID: spotID, authorID: record["authorID"] as? String ?? "", authorName: record.text("authorName", .nickname), date: record["createdAt"] as? Date ?? record.creationDate ?? Date())
            }
            let mine = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter(\.isPublished)
            var spots: [UUID: (photos: Set<String>, rejected: Set<String>)] = [:]
            for spot in mine { spots[spot.id] = (Set(spot.photoIDs).union(spot.publishedPhotoIDs), Set(spot.rejectedPhotoIDs)) }
            pending = PendingPhoto.filter(photos, spots: spots, blocked: Set(blockedUsers.keys))
            knownPhotos.formUnion(pending.map(\.id))
            updateBadge()
        } catch {
            print("Pending photos failed: \(error)")
        }
    }

    /// Schvali fotku: stahne ji ke mne, prida ke spotu a spot se znovu zverejni s ni.
    func approve(_ photo: PendingPhoto) async {
        guard let context, let target = spot(photo.spotID, in: context) else { return }
        // Nejvys 2 videa na spot (`VideoRules`): treti video schvalit nejde.
        if VideoRules.isVideo(photo.id), VideoRules.remaining(existing: target.photoIDs) == 0, !target.photoIDs.contains(photo.id) {
            notice = String(localized: "This spot already has 2 videos. Remove one in Edit first.")
            return
        }
        await downloadPhoto(photo.id, .full)
        await downloadPhoto(photo.id, .thumb)
        if VideoRules.isVideo(photo.id) { await downloadVideo(photo.id) }
        // Spot znovu po stahovani (mezitim ho mohl jezdec smazat).
        guard let spot = context.liveSpot(photo.spotID) else { return }
        guard PhotoStore.exists(photo.id), !VideoRules.isVideo(photo.id) || PhotoStore.hasVideo(photo.id) else {
            notice = String(localized: "Couldn't download the photo. Try again.")
            return
        }
        // Stazena fotka uz je verejna (rozmazana) verze: je zaroven verejnou kopii, nic se nestahuje znovu.
        for variant in [PhotoStore.Variant.full, .thumb] {
            PhotoStore.replacePublicCopy(photo.id, variant, with: PhotoStore.url(for: photo.id, variant))
        }
        if VideoRules.isVideo(photo.id) { PhotoStore.replaceVideo(photo.id, with: PhotoStore.videoURL(photo.id), asPublicCopy: true) }
        if !spot.photoIDs.contains(photo.id) { spot.photoIDs.append(photo.id) }
        if !spot.publishedPhotoIDs.contains(photo.id) { spot.publishedPhotoIDs.append(photo.id) }
        pending.removeAll { $0.id == photo.id }
        updateBadge()
        try? context.save()
        AchievementLog.record(.guestShot, photo.id)
    }

    func reject(_ photo: PendingPhoto) {
        guard let context, let spot = spot(photo.spotID, in: context) else { return }
        if !spot.rejectedPhotoIDs.contains(photo.id) { spot.rejectedPhotoIDs.append(photo.id) }
        pending.removeAll { $0.id == photo.id }
        updateBadge()
        try? context.save()
    }

    func spot(_ id: UUID, in context: ModelContext) -> Spot? {
        ((try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.id == id }))) ?? []).first
    }

    /// Fotky ke schvaleni jdou i do centra upozorneni (cislo na ikone appky = neprectena upozorneni).
    private func updateBadge() {
        AlertCenter.shared.pendingChanged()
    }

    /// Po prvnim zverejneni: zepta se na push upozorneni a zalozi odbery (fotky, hodnoceni).
    func ensureSubscription() {
        Task {
            await AlertCenter.shared.requestPermissionIfNeeded()
            AlertCenter.shared.updateSubscriptions()
        }
    }

    /// Push z iCloudu: kdyz je z mych odberu (fotky, hodnoceni, nahlaseni), obnovi seznam a upozorneni.
    func handlePush(_ userInfo: [AnyHashable: Any]) -> Bool {
        guard let note = CKNotification(fromRemoteNotificationDictionary: userInfo),
              let id = note.subscriptionID, PushTopic(rawValue: id) != nil else { return false }
        Task {
            await refreshPending()
            await AlertCenter.shared.refresh()
        }
        return true
    }

    // MARK: - Fotky verejnych spotu

    /// Karta chce fotku, ktera jeste neni v telefonu: kdyz je z verejne databaze, stahne se.
    func requestPhoto(_ id: String, _ variant: PhotoStore.Variant) {
        guard database != nil else { return }
        guard isKnownPhoto(id) else {
            refusedPhotos.insert(id)
            return
        }
        let key = "\(id)|\(variant == .full ? "f" : "t")"
        guard !photoRequests.contains(key), failedPhotos.canTry(key, now: Date()) else { return }
        photoRequests.insert(key)
        Task {
            await downloadPhoto(id, variant)
            photoRequests.remove(key)
        }
    }

    private func downloadPhoto(_ id: String, _ variant: PhotoStore.Variant, asPublicCopy: Bool = false) async {
        guard let database else { return }
        let key = variant == .full ? "full" : "thumb"
        let fetchKey = "\(asPublicCopy ? "public|" : "")\(id)|\(variant == .full ? "f" : "t")"
        let recordID = CKRecord.ID(recordName: PublicRecord.photoName(id))
        do {
            let results = try await database.records(for: [recordID], desiredKeys: [key, "authorID"])
            let record = try results[recordID]?.get()
            if let author = record?["authorID"] as? String, blockedUsers[author] != nil {
                hiddenIDs.insert(id)
                return
            }
            if let url = (record?[key] as? CKAsset)?.fileURL {
                if asPublicCopy {
                    PhotoStore.replacePublicCopy(id, variant, with: url)
                } else {
                    PhotoStore.replace(id, variant, with: url)
                }
                photoRevision += 1
            }
            failedPhotos.succeeded(fetchKey)
        } catch {
            photoFetchFailed(fetchKey, error)
        }
    }

    /// Video verejneho spotu (nebo ke schvaleni) se stahuje az pri prvnim zobrazeni (od verze 1.1).
    /// U mojeho zverejneneho videa bez verejne kopie v telefonu se stahne rozmazana kopie.
    func requestVideo(_ id: String, shown: PhotoShown) {
        guard database != nil else { return }
        let asPublicCopy = shown == .publicCopy && PhotoStore.hasVideo(id)
        if asPublicCopy {
            guard PublicCopyRule.shouldFetch(shown, hasPublicCopy: FileManager.default.fileExists(atPath: PhotoStore.publicVideoURL(id).path),
                                             reblurDone: UserDefaults.standard.bool(forKey: Keys.reblurDone)) else { return }
        } else {
            guard isKnownPhoto(id) else {
                refusedPhotos.insert(id)
                return
            }
        }
        let key = "\(asPublicCopy ? "public|" : "")\(id)|v"
        guard !photoRequests.contains(key), failedPhotos.canTry(key, now: Date()) else { return }
        photoRequests.insert(key)
        Task {
            await downloadVideo(id, asPublicCopy: asPublicCopy)
            photoRequests.remove(key)
        }
    }

    private func downloadVideo(_ id: String, asPublicCopy: Bool = false) async {
        guard let database else { return }
        let fetchKey = "\(asPublicCopy ? "public|" : "")\(id)|v"
        let recordID = CKRecord.ID(recordName: PublicRecord.photoName(id))
        do {
            let results = try await database.records(for: [recordID], desiredKeys: ["video", "authorID"])
            let record = try results[recordID]?.get()
            if let author = record?["authorID"] as? String, blockedUsers[author] != nil {
                hiddenIDs.insert(id)
                return
            }
            if let url = (record?["video"] as? CKAsset)?.fileURL {
                PhotoStore.replaceVideo(id, with: url, asPublicCopy: asPublicCopy)
                photoRevision += 1
            }
            failedPhotos.succeeded(fetchKey)
        } catch {
            photoFetchFailed(fetchKey, error)
        }
    }

    /// Stazeni fotky nebo videa selhalo: po pauze se karta zkusi nacist znovu. Smazana fotka (zaznam neni)
    /// se do restartu nezkousi.
    private func photoFetchFailed(_ key: String, _ error: Error) {
        let isGone = (error as? CKError)?.code == .unknownItem
        failedPhotos.failed(key, at: Date(), isGone: isGone)
        guard !isGone else { return }
        schedulePhotoRetry()
    }

    /// Dalsi pokus podle nejstarsi chyby, ktera jeste ceka. Po pokusu dalsi, dokud nejaka chyba ceka
    /// (od buildu 50, driv jen jeden pokus na vsechny).
    private func schedulePhotoRetry() {
        guard photoRetryTask == nil, let delay = failedPhotos.nextRetry(now: Date()) else { return }
        photoRetryTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            photoRetryTask = nil
            let next = failedPhotos.retryFired(now: Date())
            photoRevision += 1
            if next != nil { schedulePhotoRetry() }
        }
    }

    /// Je fotka ve verejne databazi (fotka ciziho spotu, ke schvaleni, nahlasena)? Od 1.2.1 i fotky cizich
    /// spotu z mezipameti: karta otevrena hned po startu, nez se dlazdice stahnou, jinak zustala seda.
    /// Mezipamet se projde jen jednou (jen pole `photoIDs`), dal se `knownPhotos` doplnuje pri stazeni.
    private func isKnownPhoto(_ id: String) -> Bool {
        if knownPhotos.contains(id) { return true }
        guard !knownFromCache, let context else { return false }
        knownFromCache = true
        var descriptor = FetchDescriptor<Spot>(predicate: #Predicate { $0.isCommunity })
        descriptor.propertiesToFetch = [\.photoIDs]
        let cached = Set(((try? context.fetch(descriptor)) ?? []).flatMap(\.photoIDs))
        let known = PhotoFetchRule.isKnown(id, known: knownPhotos, cachedCommunityPhotos: cached)
        knownPhotos.formUnion(cached)
        return known
    }

    /// Fotky spotu bez skrytych (nahlasenych).
    func visiblePhotos(of spot: Spot) -> [String] {
        guard spot.isPublic else { return spot.photoIDs }
        // Svoji zamitnutou fotku autor vidi dal (se stitkem), ostatni ne.
        return spot.photoIDs.filter { !hiddenIDs.contains($0) || (!spot.isCommunity && isPhotoRejected($0)) }
    }

    // MARK: - Stav a hodnoceni

    /// Novy stav spotu. U verejneho spotu se ulozi i do verejne databaze (s datem a prezdivkou).
    func setStatus(_ status: SpotStatus, for spot: Spot) {
        guard let context else { return }
        if spot.isPublic && !canContribute {
            notice = String(localized: "Sign in to iCloud to update community spots.")
            return
        }
        spot.status = status
        spot.statusAt = Date()
        spot.statusBy = nickname
        try? context.save()
        AchievementLog.record(.statusUpdate, spot.id.uuidString)
        guard spot.isPublic else { return }
        let record = CKRecord(recordType: PublicRecord.update, recordID: CKRecord.ID(recordName: "update.\(UUID().uuidString)"))
        record["spotID"] = spot.id.uuidString
        record["status"] = status.rawValue
        record["authorID"] = myID
        record["authorName"] = nickname
        record["createdAt"] = Date()
        record["geohash"] = Geohash.encode(latitude: spot.latitude, longitude: spot.longitude)
        Task {
            do { try await save(record) } catch {
                notice = String(localized: "Couldn't send the update. Check your connection and try again.")
            }
        }
    }

    /// Hodnoceni verejneho spotu (jedno na cloveka, 0 = smazat).
    func saveRating(_ spot: Spot, stars: Int) {
        guard database != nil, !myID.isEmpty else { return }
        let id = CKRecord.ID(recordName: PublicRecord.ratingName(spot.id, myID))
        // Hodnoty hned, ne spot v Tasku: ten bezi pozdeji a spot uz nemusi existovat.
        let spotID = spot.id
        let owner = spot.isCommunity ? spot.addedByID : myID
        let geohash = Geohash.encode(latitude: spot.latitude, longitude: spot.longitude)
        Task {
            do {
                if stars <= 0 {
                    _ = try await database?.modifyRecords(saving: [], deleting: [id])
                } else {
                    let make = { (withOwner: Bool) -> CKRecord in
                        let record = CKRecord(recordType: PublicRecord.rating, recordID: id)
                        record["spotID"] = spotID.uuidString
                        record["authorID"] = self.myID
                        record["authorName"] = self.nickname
                        record["stars"] = Int64(stars)
                        record["updatedAt"] = Date()
                        record["geohash"] = geohash
                        // Autor spotu (od buildu 13): podle nej mu prijde upozorneni o hodnoceni.
                        if withOwner { record["spotOwnerID"] = owner }
                        return record
                    }
                    do {
                        try await save(make(true))
                    } catch {
                        // Pojistka, dokud pole neni nasazene v produkcnim schematu: hodnoceni bez nej.
                        try await save(make(false))
                    }
                }
            } catch {
                notice = String(localized: "Couldn't send the rating. Check your connection and try again.")
            }
        }
    }

    // MARK: - Nahlaseni, blokovani, skryvani

    func isHidden(_ spot: Spot) -> Bool {
        guard spot.isCommunity else { return false }
        return hiddenIDs.contains(spot.id.uuidString) || blockedUsers[spot.addedByID] != nil
    }

    func recomputeHidden() {
        var hidden = myReports
        for target in Set(reporters.keys).union(moderation.keys) {
            if Moderation.isHidden(reports: reporters[target] ?? [:], decision: moderation[target]) { hidden.insert(target) }
        }
        hiddenIDs = hidden.union(ownerRemoved)
    }

    /// Muj spot odstranil moderator: pro ostatni je skryty natrvalo, znovu zverejnit nejde.
    func isRemoved(_ spot: Spot) -> Bool {
        moderation[spot.id.uuidString]?.action.removes == true
    }

    /// Nahlasi spot, fotku nebo zapis street knowledge. U me se skryje hned, pro ostatni po 3 nahlasenich
    /// od ruznych lidi, dokud moderator nerozhodne. Nic se nemaze.
    /// - Parameter note: kratky text (povinny u duvodu Jine).
    /// - Parameter alsoBlock: zaroven zablokovat autora (jinak blokovat nejde, Krystof 2026-12-01).
    ///   U fotky se autor dohleda ve verejne databazi.
    func report(kind: String, targetID: String, spot: Spot, targetUserID: String, targetUserName: String = "",
                reason: ReportReason, note: String = "", alsoBlock: Bool = false) {
        myReports.insert(targetID)
        UserDefaults.standard.set(Array(myReports), forKey: Keys.reports)
        recomputeHidden()
        if alsoBlock {
            if !targetUserID.isEmpty {
                block(userID: targetUserID, name: targetUserName)
            } else if kind == "photo" {
                Task { await blockPhotoAuthor(targetID) }
            }
        }
        guard canContribute else {
            notice = alsoBlock
                ? String(localized: "Hidden and blocked for you. Sign in to iCloud to report it to the community.")
                : String(localized: "Hidden for you. Sign in to iCloud to report it to the community.")
            return
        }
        let record = CKRecord(recordType: PublicRecord.report, recordID: CKRecord.ID(recordName: PublicRecord.reportName(kind: kind, targetID: targetID, reporterID: myID)))
        record["targetKind"] = kind
        record["targetID"] = targetID
        // Hodnoty hned: Task nize bezi pozdeji a spot uz nemusi existovat.
        let spotID = spot.id
        let geohash = Geohash.encode(latitude: spot.latitude, longitude: spot.longitude)
        record["spotID"] = spotID.uuidString
        record["targetUserID"] = targetUserID
        record["geohash"] = geohash
        record["reason"] = reason.rawValue
        let text = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !text.isEmpty { record["note"] = TextLimits.clean(text, .reportNote) }
        record["reporterID"] = myID
        record["createdAt"] = Date()
        let me = myID
        if reason == .removedBySpotOwner {
            ownerRemoved.insert(targetID)
            recomputeHidden()
        }
        Task {
            do {
                try await save(record)
                if reason == .removedBySpotOwner {
                    notice = String(localized: "Removed. Nobody will see it at your spot.")
                    return
                }
                notice = alsoBlock
                    ? String(localized: "Thanks. Reported, and the rider is blocked for you.")
                    : String(localized: "Thanks. Reported and hidden for you.")
                await queueIfNeeded(kind: kind, targetID: targetID, spotID: spotID, geohash: geohash, targetUserID: targetUserID, me: me)
            } catch {
                notice = String(localized: "Hidden for you. The report couldn't be sent, try again later.")
            }
        }
    }

    /// Po nahlaseni spocita nahlaseni od ruznych lidi. Pri 3 a vic zalozi zaznam "k moderaci", na ktery maji
    /// moderatori push (ne na kazde nahlaseni). Stejne jmeno zaznamu pro jedno kolo = jeden push.
    private func queueIfNeeded(kind: String, targetID: String, spotID: UUID, geohash: String, targetUserID: String, me: String) async {
        guard let records = try? await query(PublicRecord.report, NSPredicate(format: "targetID == %@", targetID), desiredKeys: ["reporterID", "createdAt", "reason"]) else { return }
        var reports: [String: Date] = [me: Date()]
        for record in records where (record["reason"] as? String) != ReportReason.removedBySpotOwner.rawValue {
            guard let reporter = record["reporterID"] as? String, !reporter.isEmpty else { continue }
            reports[reporter] = record["createdAt"] as? Date ?? record.creationDate ?? Date()
        }
        reporters[targetID] = reports
        let decision = moderation[targetID]
        recomputeHidden()
        guard Moderation.needsDecision(reports: reports, decision: decision) else { return }
        let queue = CKRecord(recordType: PublicRecord.queue, recordID: CKRecord.ID(recordName: Moderation.queueName(targetID: targetID, decision: decision)))
        queue["targetID"] = targetID
        queue["targetKind"] = kind
        queue["spotID"] = spotID.uuidString
        queue["targetUserID"] = targetUserID
        queue["geohash"] = geohash
        queue["reportCount"] = Int64(Moderation.openReporters(reports, decision: decision).count)
        queue["createdAt"] = Date()
        // Uz existuje (zalozil ho nekdo pred chvili): zapis se nepovede, push uz odesel.
        do { try await save(queue) } catch { print("Queue not saved: \(error)") }
    }

    /// Zablokuje jezdce: jeho spoty, fotky, street knowledge a hodnoceni uz neuvidim. Jde vratit v menu.
    /// Jen schovani obsahu u me: zebricek a poradi to nemeni. Nabizi se jen pri nahlaseni a zamitnuti fotky,
    /// zustava kvuli App Store (pravidlo 1.2: appka s obsahem od lidi musi umet zablokovat uzivatele).
    func block(userID: String, name: String) {
        guard !userID.isEmpty, userID != myID else { return }
        blockedUsers[userID] = name
        UserDefaults.standard.set(blockedUsers, forKey: Keys.blocked)
        if let context {
            let ratings = (try? context.fetch(FetchDescriptor<SpotRating>())) ?? []
            for rating in ratings where rating.zone == .community && rating.authorID == userID { context.delete(rating) }
            try? context.save()
        }
        pending.removeAll { $0.authorID == userID }
        notice = String(localized: "Blocked. You won't see their spots and photos.")
    }

    /// Autor nahlasene fotky z verejne databaze (u fotky na karte ho telefon nezna).
    private func blockPhotoAuthor(_ photoID: String) async {
        guard let database else { return }
        let recordID = CKRecord.ID(recordName: PublicRecord.photoName(photoID))
        do {
            let results = try await database.records(for: [recordID], desiredKeys: ["authorID", "authorName"])
            let record = try results[recordID]?.get()
            if let author = record?["authorID"] as? String, !author.isEmpty {
                block(userID: author, name: record?.text("authorName", .nickname) ?? "")
            }
        } catch {
            print("Photo author not found: \(error)")
        }
    }

    func unblock(_ userID: String) {
        blockedUsers[userID] = nil
        UserDefaults.standard.set(blockedUsers, forKey: Keys.blocked)
        tiles.reset()
    }

    // MARK: - Moderace

    /// Rozhodnuti moderatora (skryt / vratit) pro vsechny.
    func refreshModeration() async {
        guard database != nil else { return }
        do {
            let records = try await query(PublicRecord.moderation, NSPredicate(value: true), desiredKeys: ["targetID", "action", "createdAt", "reason"])
            var result: [String: ModerationDecision] = [:]
            for record in records {
                guard let target = record["targetID"] as? String, let decision = Self.decision(from: record) else { continue }
                result[target] = decision
            }
            moderation = result
            moderationFetched = Date()
            recomputeHidden()
            applyMyReviews()
        } catch {
            print("Moderation fetch failed: \(error)")
        }
        await refreshReviewConfig()
    }

    private static func decision(from record: CKRecord) -> ModerationDecision? {
        guard let action = ModerationAction(rawValue: record["action"] as? String ?? "") else { return nil }
        return ModerationDecision(action: action, date: record["createdAt"] as? Date ?? record.modificationDate ?? Date(),
                                  reason: ReportReason(rawValue: record["reason"] as? String ?? ""))
    }

    /// Zapamatuje rozhodnuti moderatora hned (obrazovka moderace, bez cekani na dalsi stazeni).
    func remember(_ decision: ModerationDecision, for targetID: String) {
        moderation[targetID] = decision
        recomputeHidden()
    }

    /// Nahlaseny obsah pro moderatora: posledni nahlaseni, seskupena podle spotu nebo fotky.
    func fetchReports() async throws -> [ReportGroup] {
        #if DEBUG
        if let demoGroups { return demoGroups.map { var g = $0; g.decision = moderation[g.targetID]; return g } }
        #endif
        let records = try await query(PublicRecord.report, NSPredicate(value: true), sort: [NSSortDescriptor(key: "createdAt", ascending: false)], limit: 400)
        await refreshModeration()
        var groups: [String: ReportGroup] = [:]
        for record in records {
            guard let target = record["targetID"] as? String else { continue }
            let reason = ReportReason(rawValue: record["reason"] as? String ?? "")
            // Autor spotu odstranil cizi zapis u sveho spotu: neni to nahlaseni pro moderatora.
            if reason == .removedBySpotOwner { continue }
            var group = groups[target] ?? ReportGroup(
                targetID: target,
                kind: record["targetKind"] as? String ?? "spot",
                spotID: record["spotID"] as? String ?? "",
                targetUserID: record["targetUserID"] as? String ?? "",
                reports: [],
                decision: moderation[target]
            )
            group.reports.append(ReportGroup.Entry(
                reporterID: record["reporterID"] as? String ?? "",
                reason: reason,
                note: record.text("note", .reportNote),
                date: record["createdAt"] as? Date ?? record.creationDate ?? .distantPast
            ))
            groups[target] = group
        }
        return groups.values.sorted { $0.lastDate > $1.lastDate }
    }

    /// Moderator rozhodne: Nechat (vrati vsem, nahlaseni se vynuluji) nebo Odstranit (skryto natrvalo pro vsechny,
    /// autorovi zustane jeho soukromy spot a prijde mu upozorneni). Nic se nemaze, rozhodnuti jde zmenit.
    /// Vyzaduje roli Moderator v CloudKit Console.
    func moderate(targetID: String, kind: String, spotID: String, targetUserID: String, action: ModerationAction, reason: ReportReason? = nil) async -> Bool {
        let now = Date()
        #if DEBUG
        if demoGroups != nil {
            moderation[targetID] = ModerationDecision(action: action, date: now, reason: reason)
            recomputeHidden()
            return true
        }
        #endif
        let record = CKRecord(recordType: PublicRecord.moderation, recordID: CKRecord.ID(recordName: PublicRecord.moderationName(targetID)))
        record["targetID"] = targetID
        record["targetKind"] = kind
        record["spotID"] = spotID
        record["targetUserID"] = targetUserID
        record["action"] = action.rawValue
        record["createdAt"] = now
        record["reason"] = reason?.rawValue
        do {
            try await save(record)
            moderation[targetID] = ModerationDecision(action: action, date: now, reason: reason)
            recomputeHidden()
            return true
        } catch {
            notice = String(localized: "Not allowed. Your iCloud account needs the Moderator role.")
            return false
        }
    }

    /// Nazev a fotky nahlaseneho spotu pro moderatora (i kdyz neni v mezipameti).
    func fetchSpotSummary(_ spotID: String) async -> PublicSpotFields? {
        guard let database, let uuid = UUID(uuidString: spotID) else { return nil }
        let id = CKRecord.ID(recordName: PublicRecord.spotName(uuid))
        guard let record = try? await database.record(for: id) else { return nil }
        let fields = PublicSpotFields(record: record)
        knownPhotos.formUnion(fields.photoIDs)
        return fields
    }

    /// Nazev nahlaseneho zapisu street knowledge pro moderatora ("ABD: trik" nebo nazev videa).
    func fetchKnowledgeTitle(_ id: String) async -> String? {
        guard let database, let uuid = UUID(uuidString: id) else { return nil }
        guard let record = try? await database.record(for: CKRecord.ID(recordName: PublicRecord.knowledgeName(uuid))) else { return nil }
        let title = record.text("title", .knowledgeTitle)
        return (record["kind"] as? String) == KnowledgeKind.abd.rawValue ? "ABD: \(title)" : title
    }

    /// Nazev spotu nebo zapisu v telefonu (kdyz verejny zaznam nejde nacist).
    func localName(_ id: String) -> String? {
        guard let context, let uuid = UUID(uuidString: id) else { return nil }
        if let spot = spot(uuid, in: context) { return spot.name }
        let item = ((try? context.fetch(FetchDescriptor<SpotKnowledge>(predicate: #Predicate { $0.id == uuid }))) ?? []).first
        return item.map { ($0.kind == .abd ? "ABD: " : "") + $0.title }
    }

    /// Fotku nahlasenou moderatorovi jde zobrazit.
    func allowPhoto(_ id: String) { knownPhotos.insert(id) }

    // MARK: - Body a zebricek

    /// Spocita moje prispevky z verejne databaze a ulozi verejny profil se zebrickem.
    /// Od 2026-12-06 jsou body a level jen z verejne databaze (`PublicActivity`), stejne jak je spocita
    /// kdokoli jiny, at jde level overit (hlasy moderatoru s LVL 21+).
    func refreshContributions() async {
        #if DEBUG
        if demoUploadEntries != nil { demoRefreshContributions(); return }
        #endif
        guard database != nil, !myID.isEmpty else { return }
        // Jeden prepocet naraz, behem nej vyzadany se pusti hned po nem.
        if isRefreshingContributions { refreshContributionsAgain = true; return }
        isRefreshingContributions = true
        await runRefreshContributions()
        while refreshContributionsAgain {
            refreshContributionsAgain = false
            await runRefreshContributions()
        }
        isRefreshingContributions = false
    }

    /// Neco moje se nahralo do verejne databaze: po chvili klidu prepocitat body (`ContributionRefreshRule`).
    func contributionsChanged(roundFinished: Bool = false) {
        let fire = contributionsTimer.changed(at: .now, roundFinished: roundFinished)
        contributionsTask?.cancel()
        contributionsTask = Task {
            try? await Task.sleep(for: .seconds(max(0, fire.timeIntervalSinceNow)))
            guard !Task.isCancelled else { return }
            let followUp = contributionsTimer.fired()
            // Samotny prepocet mimo tenhle ukol: dalsi zmena ho uz nezrusi.
            await Task { await self.refreshContributions() }.value
            if let followUp, !contributionsTimer.isWaiting {
                try? await Task.sleep(for: .seconds(followUp))
                guard !Task.isCancelled else { return }
                await Task { await self.refreshContributions() }.value
            }
        }
    }

    private func runRefreshContributions() async {
        let me = myID
        do {
            let (records, counts) = try await riderRecords(of: me)
            contributions = counts
            if let data = try? JSONEncoder().encode(counts) { UserDefaults.standard.set(data, forKey: Keys.contributions) }
            let activity = PublicActivity.make(records)
            let first = publicActivity == nil
            if activity != publicActivity {
                publicActivity = activity
                if let data = try? JSONEncoder().encode(activity) { UserDefaults.standard.set(data, forKey: Keys.publicActivity) }
            }
            // Prvni vypocet po aktualizaci: level muze byt jiny nez drive z telefonu, bez oznameni a animace.
            if first { BadgeTracker.shared.startPublicLevel(points: activity.points) }
            BadgeTracker.shared.refresh()
            let points = activity.points

            let profile = CKRecord(recordType: PublicRecord.profile, recordID: CKRecord.ID(recordName: PublicRecord.profileName(me)))
            profile["nickname"] = nickname
            profile["points"] = Int64(points)
            profile["level"] = Int64(RiderLevel.level(for: points))
            profile["spots"] = Int64(counts.spots)
            profile["photos"] = Int64(counts.photos)
            profile["notes"] = Int64(counts.notes)
            profile["updates"] = Int64(counts.updates)
            profile["updatedAt"] = Date()
            try await save(profile)
            await refreshRank(points: points)
            contributionsVersion += 1
            // Po dosazeni LVL 21 odber novych spotu ke schvaleni.
            AlertCenter.shared.updateSubscriptions()
        } catch {
            print("Contributions failed: \(error)")
        }
    }

    /// Zapamatuje moje spoty zamitnute hlasy (duvod na karte, znovu poslany jde vzdy ke schvaleni).
    func rememberVoteRejection(_ decision: ModerationDecision, for spotID: String) {
        voteRejections[spotID] = decision
        var saved: [String: [String: Any]] = [:]
        for (id, d) in voteRejections { saved[id] = ["date": d.date, "reason": d.reason?.rawValue ?? ""] }
        UserDefaults.standard.set(saved, forKey: Keys.voteRejections)
    }

    func storeRejectedPhotos(_ ids: Set<String>) {
        rejectedPhotos = ids
        UserDefaults.standard.set(Array(ids).sorted(), forKey: Keys.rejectedPhotos)
    }

    func saveLevelCache() {
        if let data = try? JSONEncoder().encode(levelCache) { UserDefaults.standard.set(data, forKey: Keys.levelCache) }
    }

    /// Nejlepsi prispevatele (jen s prezdivkou a aspon jednim bodem).
    func leaderboard() async throws -> [LeaderEntry] {
        #if DEBUG
        if let demoUploadEntries {
            let sorted = demoUploadEntries.sorted { $0.points > $1.points }
            if let index = sorted.firstIndex(where: { $0.isMe }) { setRank(index + 1) }
            return sorted
        }
        #endif
        let records = try await query(PublicRecord.profile, NSPredicate(format: "points > 0"), sort: [NSSortDescriptor(key: "points", ascending: false)], limit: 50)
        let entries: [LeaderEntry] = records.map { record -> LeaderEntry in
            // Zablokovani jezdci v zebricku zustavaji: poradi je pro vsechny stejne.
            let id = String(record.recordID.recordName.dropFirst("profile.".count))
            var counts = Contributions()
            counts.spots = Int(record["spots"] as? Int64 ?? 0)
            counts.photos = Int(record["photos"] as? Int64 ?? 0)
            counts.notes = Int(record["notes"] as? Int64 ?? 0)
            counts.updates = Int(record["updates"] as? Int64 ?? 0)
            let points = Int(record["points"] as? Int64 ?? Int64(counts.points))
            return LeaderEntry(id: id, nickname: record.text("nickname", .nickname), contributions: counts, points: points, isMe: id == myID)
        }
        .sorted { $0.points > $1.points }
        if let index = entries.firstIndex(where: { $0.isMe }) { setRank(index + 1) }
        return entries
    }

    /// Kolikaty jsem: kolik jezdcu ma vic bodu nez ja, plus jedna. Bez bodu v zebricku nejsem.
    func refreshRank(points: Int) async {
        guard database != nil else { return }
        guard points > 0 else { setRank(nil); return }
        do {
            let above = try await query(PublicRecord.profile, NSPredicate(format: "points > %d", points), desiredKeys: ["points"], limit: 3000)
            let ids = above.map { String($0.recordID.recordName.dropFirst("profile.".count)) }
            setRank(LeaderRank.rank(above: ids, me: myID))
        } catch {
            print("Rank failed: \(error)")
        }
    }

    private func setRank(_ rank: Int?) {
        myRank = rank
        UserDefaults.standard.set(rank ?? 0, forKey: Keys.rank)
    }

    // MARK: - Dotazy

    func query(_ type: String, _ predicate: NSPredicate, desiredKeys: [String]? = nil, sort: [NSSortDescriptor] = [], limit: Int = 3000) async throws -> [CKRecord] {
        try await queryPages(type, predicate, desiredKeys: desiredKeys, sort: sort, limit: limit).records
    }

    /// Jako `query`, navic jestli prisly vsechny zaznamy (false = zastaveno na limitu).
    func queryPages(_ type: String, _ predicate: NSPredicate, desiredKeys: [String]? = nil, sort: [NSSortDescriptor] = [], limit: Int = 3000) async throws -> (records: [CKRecord], complete: Bool) {
        guard let database else { return ([], true) }
        let query = CKQuery(recordType: type, predicate: predicate)
        query.sortDescriptors = sort
        var records: [CKRecord] = []
        let pageSize = min(limit, 400)
        var (results, cursor) = try await database.records(matching: query, desiredKeys: desiredKeys, resultsLimit: pageSize)
        records += results.compactMap { try? $0.1.get() }
        while let next = cursor, records.count < limit {
            (results, cursor) = try await database.records(continuingMatchFrom: next, desiredKeys: desiredKeys, resultsLimit: pageSize)
            records += results.compactMap { try? $0.1.get() }
        }
        return (records, cursor == nil)
    }

    #if DEBUG
    /// Jen simulator (`-demoCommunity`): nahlaseni pro stranku Moderace.
    @ObservationIgnored var demoGroups: [ReportGroup]?
    /// Jen simulator (`-demoCommunity`): nove spoty ke schvaleni.
    @ObservationIgnored var demoReviewCards: [ModCard]?
    /// Jen simulator (`-demoPhotoCheck`): prebite fotky ke kontrole (od verze 1.2).
    @ObservationIgnored var demoPhotoChecks: [ModCard]?
    /// Jen simulator (`-demoModerator`): moje body z verejne databaze (LVL 21+).
    @ObservationIgnored var demoPublicPoints: Int?
    /// Jen simulator: overene body hlasujicich a hlasy u ukazkovych spotu (`-demoVotes`).
    @ObservationIgnored var demoVoterPoints: [String: Int] = [:]
    @ObservationIgnored var demoVotes: [String: [ReviewVote]] = [:]
    @ObservationIgnored var demoPhotoVotes: [String: [PhotoVote]] = [:]

    /// Jen simulator (`-demoUpload`): zebricek a body behem predstiraneho hromadneho nahravani.
    @ObservationIgnored var demoUploadEntries: [LeaderEntry]?
    @ObservationIgnored private var demoUploaded = 0
    @ObservationIgnored private var demoUploadBase = 0
    @ObservationIgnored private var demoUploadSpots = 0

    /// `-demoUpload [pocet]`: predstira nahravani tolika spotu (spot za 0,7 s), body pribyvaji pres
    /// `contributionsChanged` stejne jako pri skutecnem nahravani. Ostatni jezdci jsou vymysleni.
    func startDemoUpload(count: Int) {
        demoUploadBase = publicPoints
        demoUploadSpots = contributions?.spots ?? 0
        demoUploaded = 0
        let me = LeaderEntry(id: "me", nickname: nickname.isEmpty ? "Me" : nickname, contributions: contributions ?? Contributions(), points: demoUploadBase, isMe: true)
        demoUploadEntries = [
            LeaderEntry(id: "demo-kuba", nickname: "Kuba", contributions: Contributions(), points: demoUploadBase + 260, isMe: false),
            LeaderEntry(id: "demo-ema", nickname: "Ema", contributions: Contributions(), points: demoUploadBase + 120, isMe: false),
            LeaderEntry(id: "demo-petr", nickname: "Petr", contributions: Contributions(), points: demoUploadBase + 40, isMe: false),
            me,
            LeaderEntry(id: "demo-anna", nickname: "Anna", contributions: Contributions(), points: max(1, demoUploadBase / 2), isMe: false),
        ]
        uploadBacklog = count
        Task {
            try? await Task.sleep(for: .seconds(2))
            while uploadBacklog > 0 {
                try? await Task.sleep(for: .seconds(0.7))
                uploadBacklog -= 1
                demoUploaded += 1
                contributionsChanged()
            }
            contributionsChanged(roundFinished: true)
        }
    }

    private func demoRefreshContributions() {
        let points = demoUploadBase + demoUploaded * 8
        demoPublicPoints = points
        var counts = contributions ?? Contributions()
        counts.spots = demoUploadSpots + demoUploaded
        contributions = counts
        demoUploadEntries = demoUploadEntries?.map {
            $0.isMe ? LeaderEntry(id: $0.id, nickname: $0.nickname, contributions: counts, points: points, isMe: true) : $0
        }
        let sorted = (demoUploadEntries ?? []).sorted { $0.points > $1.points }
        setRank(sorted.firstIndex(where: { $0.isMe }).map { $0 + 1 })
        contributionsVersion += 1
        print("Demo upload: refresh \(contributionsVersion), \(points) points, \(uploadBacklog) left")
    }

    /// Jen simulator (`-demoCommunity`): ukazkova data bez verejne databaze.
    func setDemo(pending: [PendingPhoto], reports: [String: [String: Date]], contributions: Contributions, activity: PublicActivity? = nil,
                 rank: Int? = 12, groups: [ReportGroup]? = nil) {
        self.pending = pending
        reporters = reports
        demoGroups = groups
        self.contributions = contributions
        if let activity { publicActivity = activity }
        myRank = rank
        recomputeHidden()
    }
    #endif
}

// MARK: - Upozorneni (centrum upozorneni na mape)

/// Odbery push upozorneni z verejne databaze. Hodnota = id odberu v iCloudu.
enum PushTopic: String, CaseIterable {
    /// Nova fotka k memu spotu (id z faze 3, zustava kvuli uz zalozenym odberum).
    case photos = "photos-for-my-spots"
    case ratings = "ratings-for-my-spots"
    /// Obsah se 3+ nahlasenimi ceka na moderatora (zaznam `ModQueue`, od buildu 14).
    case reports = "queue-for-moderators"
    /// Moderator odstranil muj spot.
    case removed = "removed-my-spots"
    /// Nekdo pridal ABD nebo video part k memu spotu.
    case knowledge = "knowledge-for-my-spots"
    /// Novy verejny spot ceka na schvaleni (jen moderator, od 2026-12-02).
    case review = "review-for-moderators"
    /// Moderator muj novy spot neschvalil.
    case rejected = "rejected-my-spots"
    /// Nekdo navrhuje upravu meho spotu (`EditSuggestion` se `spotOwnerID`, od verze 1.2).
    case edits = "edits-for-my-spots"
    /// Role Moderator rozhodla muj navrh upravy (`Moderation` s `targetKind` "edit", od verze 1.2).
    case editDecisions = "edit-decisions-for-me"

    /// Jen pro moderatory.
    var isForModerators: Bool { self == .reports || self == .review }

    /// Stary odber (do buildu 13): push moderatorovi pri kazdem nahlaseni. Pri srovnani se smaze.
    static let legacyIDs = ["reports-for-moderators"]

    var kind: AlertKind {
        switch self {
        case .photos: .photoToApprove
        case .ratings: .rating
        case .reports: .report
        case .removed: .spotRemoved
        case .knowledge: .knowledge
        case .review: .spotToReview
        case .rejected: .spotRejected
        case .edits: .editSuggested
        case .editDecisions: .editAccepted
        }
    }

    /// Druhy upozorneni, kvuli kterym odber chci (staci jeden zapnuty).
    var kinds: [AlertKind] {
        switch self {
        case .editDecisions: [.editAccepted, .editRejected]
        default: [kind]
        }
    }
}

extension Community {
    /// Nazvy spotu v telefonu (pro texty upozorneni).
    func spotNames() -> [UUID: String] {
        guard let context else { return [:] }
        var names: [UUID: String] = [:]
        for spot in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] { names[spot.id] = spot.name }
        return names
    }

    /// Fotky ke schvaleni jako upozorneni.
    func pendingAlerts() -> [SpotrAlert] {
        let names = spotNames()
        return pending.map { .photoToApprove(photoID: $0.id, spotID: $0.spotID, actor: $0.authorName, title: names[$0.spotID] ?? "", date: $0.date) }
    }

    /// Hodnoceni mych verejnych spotu od ostatnich (hodnoceni z buildu 13 a novejsich, maji `spotOwnerID`).
    func ratingAlerts() async throws -> [SpotrAlert] {
        guard database != nil, !myID.isEmpty else { return [] }
        let me = myID
        let records = try await query(PublicRecord.rating, NSPredicate(format: "spotOwnerID == %@", me), desiredKeys: ["spotID", "authorID", "authorName", "stars", "updatedAt"], limit: 400)
        let names = spotNames()
        return records.compactMap { record in
            guard let text = record["spotID"] as? String, let spotID = UUID(uuidString: text),
                  let author = record["authorID"] as? String, !author.isEmpty, author != me,
                  blockedUsers[author] == nil else { return nil }
            return .rating(spotID: spotID, authorID: author, actor: record.text("authorName", .nickname), title: names[spotID] ?? "",
                           stars: Int(record["stars"] as? Int64 ?? 0), date: record["updatedAt"] as? Date ?? record.creationDate ?? Date())
        }
    }

    /// Moje fotky u cizich spotu, ktere autor schvalil (jsou v seznamu fotek spotu).
    func approvedAlerts() async throws -> [SpotrAlert] {
        guard let database, !suggestions.isEmpty else { return [] }
        let ids = suggestions.keys.compactMap(UUID.init(uuidString:)).map { CKRecord.ID(recordName: PublicRecord.spotName($0)) }
        var alerts: [SpotrAlert] = []
        for chunk in stride(from: 0, to: ids.count, by: 100).map({ Array(ids[$0..<min($0 + 100, ids.count)]) }) {
            let results = try await database.records(for: chunk, desiredKeys: ["photoIDs", "name"])
            for (id, result) in results {
                guard let record = try? result.get(), let spotID = PublicRecord.spotID(fromName: id.recordName) else { continue }
                let photos = Set(record["photoIDs"] as? [String] ?? [])
                for photo in suggestions[spotID.uuidString] ?? [] where photos.contains(photo) {
                    alerts.append(.photoApproved(photoID: photo, spotID: spotID, title: record.text("name", .spotName), date: record.modificationDate ?? Date()))
                }
            }
        }
        return alerts
    }

    /// Obsah se 3+ nahlasenimi za posledni 2 tydny (jen moderator), jedno upozorneni na kazde kolo nahlaseni.
    func reportAlerts() async throws -> [SpotrAlert] {
        guard database != nil, isModerator else { return [] }
        let since = Date().addingTimeInterval(-14 * 86_400)
        let records = try await query(PublicRecord.queue, NSPredicate(format: "createdAt > %@", since as NSDate), desiredKeys: ["targetID", "spotID", "reportCount", "createdAt"], sort: [NSSortDescriptor(key: "createdAt", ascending: false)], limit: 200)
        let names = spotNames()
        return records.compactMap { record in
            guard let target = record["targetID"] as? String else { return nil }
            // Uz rozhodnuto (Odstranit, nebo Nechat po tomto kole): neni co resit.
            if let decision = moderation[target], decision.action.hides || decision.date > (record["createdAt"] as? Date ?? .distantPast) { return nil }
            let spotID = UUID(uuidString: record["spotID"] as? String ?? "")
            return .report(queueName: record.recordID.recordName, spotID: spotID, title: spotID.flatMap { names[$0] } ?? "",
                           count: Int(record["reportCount"] as? Int64 ?? 3), date: record["createdAt"] as? Date ?? Date())
        }
    }

    /// Moje spoty, ktere moderator odstranil, schvalil nebo neschvalil, a fotky, ktere u schvaleneho spotu neprosly
    /// (od verze 1.1, jedno upozorneni na spot). U neschvaleneho spotu staci upozorneni o spotu.
    func removedAlerts() async throws -> [SpotrAlert] {
        guard database != nil, !myID.isEmpty else { return [] }
        let records = try await query(PublicRecord.moderation, NSPredicate(format: "targetUserID == %@", myID), desiredKeys: ["targetID", "targetKind", "action", "createdAt", "reason", "spotID"], limit: 200)
        let names = spotNames()
        var photos: [UUID: [Date]] = [:]
        for record in records where (record["targetKind"] as? String) == "photo" && (record["action"] as? String) == ModerationAction.reject.rawValue {
            guard let spotID = UUID(uuidString: record["spotID"] as? String ?? ""), moderation[spotID.uuidString]?.action.hides != true else { continue }
            photos[spotID, default: []].append(record["createdAt"] as? Date ?? record.modificationDate ?? Date())
        }
        let photoAlerts = photos.map { spotID, dates in
            SpotrAlert.photosRejected(spotID: spotID, title: names[spotID] ?? "", count: dates.count, date: dates.max() ?? Date())
        }
        return photoAlerts + records.compactMap { record in
            guard (record["targetKind"] as? String) == "spot",
                  let action = ModerationAction(rawValue: record["action"] as? String ?? ""),
                  let spotID = UUID(uuidString: record["targetID"] as? String ?? "") else { return nil }
            let date = record["createdAt"] as? Date ?? record.modificationDate ?? Date()
            let title = names[spotID] ?? ""
            switch action {
            case .remove, .hide: return .spotRemoved(spotID: spotID, title: title, date: date)
            case .approve: return .spotApproved(spotID: spotID, title: title, date: date)
            case .reject: return .spotRejected(spotID: spotID, title: title, reason: ReportReason(rawValue: record["reason"] as? String ?? ""), date: date)
            case .restore: return nil
            }
        }
    }

    /// Srovna odbery v iCloudu s nastavenim: chtene zalozi, vypnute smaze.
    func syncSubscriptions(wanted: Set<PushTopic>) async {
        guard let database, !myID.isEmpty else { return }
        let me = myID
        do {
            let existing = Set(try await database.allSubscriptions().map(\.subscriptionID))
            for legacy in PushTopic.legacyIDs where existing.contains(legacy) {
                _ = try? await database.deleteSubscription(withID: legacy)
            }
            for topic in PushTopic.allCases {
                let has = existing.contains(topic.rawValue)
                do {
                    if wanted.contains(topic), !has {
                        _ = try await database.save(Self.subscription(topic, me: me))
                    } else if !wanted.contains(topic), has {
                        _ = try await database.deleteSubscription(withID: topic.rawValue)
                    }
                } catch {
                    print("Subscription \(topic.rawValue) failed: \(error)")
                }
            }
        } catch {
            // Pred nasazenim schematu (spotOwnerID u hodnoceni) nebo bez internetu: zkusi se pri dalsim spusteni.
            print("Subscriptions failed: \(error)")
        }
    }

    private static func subscription(_ topic: PushTopic, me: String) -> CKQuerySubscription {
        let (type, predicate, key): (String, NSPredicate, String) = switch topic {
        case .photos: (PublicRecord.photo, NSPredicate(format: "spotOwnerID == %@", me), "push.newPhoto")
        case .ratings: (PublicRecord.rating, NSPredicate(format: "spotOwnerID == %@", me), "push.newRating")
        case .reports: (PublicRecord.queue, NSPredicate(value: true), "push.newReport")
        case .knowledge: (PublicRecord.knowledge, NSPredicate(format: "spotOwnerID == %@", me), "push.newKnowledge")
        case .removed: (PublicRecord.moderation, NSPredicate(format: "targetUserID == %@ AND targetKind == %@ AND action == %@", me, "spot", ModerationAction.remove.rawValue), "push.spotRemoved")
        case .review: (PublicRecord.spot, NSPredicate(format: "review == %@", ReviewState.pending.rawValue), "push.newSpotToReview")
        case .rejected: (PublicRecord.moderation, NSPredicate(format: "targetUserID == %@ AND targetKind == %@ AND action == %@", me, "spot", ModerationAction.reject.rawValue), "push.spotRejected")
        // Navrh upravy (od verze 1.2): `spotOwnerID` i `targetUserID` + `targetKind` uz jsou QUERYABLE, schema beze zmeny.
        case .edits: (PublicRecord.edit, NSPredicate(format: "spotOwnerID == %@", me), "push.newEdit")
        case .editDecisions: (PublicRecord.moderation, NSPredicate(format: "targetUserID == %@ AND targetKind == %@", me, PublicRecord.editTargetKind), "push.editDecided")
        }
        // Odstraneni muze prijit i zmenou drivejsiho rozhodnuti (Nechat -> Odstranit), odmitnuti po znovu poslani.
        let options: CKQuerySubscription.Options = topic == .removed || topic == .rejected || topic == .editDecisions
            ? [.firesOnRecordCreation, .firesOnRecordUpdate] : [.firesOnRecordCreation]
        let subscription = CKQuerySubscription(recordType: type, predicate: predicate, subscriptionID: topic.rawValue, options: options)
        let info = CKSubscription.NotificationInfo()
        info.alertLocalizationKey = key
        info.soundName = "default"
        info.shouldSendContentAvailable = true
        subscription.notificationInfo = info
        return subscription
    }
}

/// Nahlaseny spot, fotka nebo zapis street knowledge pro moderatora.
struct ReportGroup: Identifiable {
    struct Entry {
        let reporterID: String
        let reason: ReportReason?
        let note: String
        let date: Date
    }

    let targetID: String
    /// "spot", "photo" nebo "knowledge".
    let kind: String
    let spotID: String
    let targetUserID: String
    var reports: [Entry]
    var decision: ModerationDecision?

    var id: String { targetID }

    /// Nahlaseni od posledniho Nechat (jeden clovek = jedno).
    var openReports: [Entry] {
        let open = Moderation.openReporters(reportDates, decision: decision)
        return reports.filter { open.contains($0.reporterID) }
    }

    private var reportDates: [String: Date] {
        var result: [String: Date] = [:]
        for entry in reports { result[entry.reporterID] = max(result[entry.reporterID] ?? .distantPast, entry.date) }
        return result
    }

    var lastDate: Date { reports.map(\.date).max() ?? .distantPast }
    var isHidden: Bool { Moderation.isHidden(reports: reportDates, decision: decision) }
    var isRemoved: Bool { decision?.action.hides == true }
    var needsDecision: Bool { Moderation.needsDecision(reports: reportDates, decision: decision) }

    /// Duvody s pocty (od posledniho Nechat), nejcastejsi napred.
    var reasonCounts: [(ReportReason, Int)] {
        var counts: [ReportReason: Int] = [:]
        for entry in openReports { if let reason = entry.reason { counts[reason, default: 0] += 1 } }
        return counts.sorted { $0.value == $1.value ? $0.key.rawValue < $1.key.rawValue : $0.value > $1.value }
    }

    /// Texty u duvodu Jine (a u starsich duvodu, kdyz je nekdo napsal).
    var notes: [String] { openReports.map(\.note).filter { !$0.isEmpty } }
}

/// Radek zebricku.
struct LeaderEntry: Identifiable, Equatable {
    let id: String
    let nickname: String
    let contributions: Contributions
    /// Body za celou dobu (z verejneho profilu), level se z nich spocita.
    let points: Int
    let isMe: Bool

    var level: Int { RiderLevel.level(for: points) }
}
