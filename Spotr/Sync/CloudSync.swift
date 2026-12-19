import Foundation
import CloudKit
import SwiftData
import Observation
import UIKit

/// Synchronizace s iCloudem (faze 2). SwiftData zustava mistni databaze, CloudKit je zaloha
/// a sdileni s crew. Dva `CKSyncEngine`: soukroma databaze (moje spoty a moje crew seznamy)
/// a sdilena databaze (crew seznamy, kam me nekdo pozval).
///
/// Zmeny v telefonu se nehledaji v kazdem miste kodu, ale porovnanim otisku s denickem (`SyncLedger`)
/// po kazdem ulozeni databaze. Diky tomu se synchronizuje vsechno, co se kde zmeni, i v budoucim kodu.
@MainActor
@Observable
final class CloudSync: CKSyncEngineDelegate {
    static let shared = CloudSync()
    static let containerID = "iCloud.cz.krechler.spotr"

    enum Status: Equatable {
        /// Synchronizace vypnuta (testy, nebo appka bez iCloud opravneni).
        case disabled
        case checking
        /// V telefonu neni prihlaseny iCloud (nebo je omezeny).
        case noAccount
        case syncing
        case upToDate(Date)
        case failed(String)
    }

    private(set) var status: Status = .disabled
    /// Kolik zmen ceka na odeslani.
    private(set) var pendingCount = 0
    /// Zvysi se, kdyz dorazi fotka ze serveru (nahledy se nactou znovu).
    private(set) var photoRevision = 0
    /// Moje iCloud id v ramci appky (stejne pro vsechny moje zarizeni). Prazdne = bez iCloudu.
    private(set) var myID: String = UserDefaults.standard.string(forKey: Keys.userID) ?? ""
    /// Prezdivka, pod kterou me vidi crew.
    private(set) var nickname: String = UserDefaults.standard.string(forKey: Keys.nickname) ?? ""
    /// Na cem jezdim (prvni = hlavni). Z prvniho spusteni a z menu > Ucet, synchronizuje se s profilem.
    private(set) var sports: [Sport] = Sport.list(UserDefaults.standard.stringArray(forKey: Keys.sports) ?? [])
    /// Prave se prijima pozvanka do crew.
    private(set) var isJoining = false
    /// Hlaska pro uzivatele (pripojeni do crew apod.), zobrazi ji mapa.
    var notice: String?
    /// Crew, do ktere jsem se prave pridal: mapa ukaze okno "Jsi clenem crew ..." (od 2026-12-06).
    /// Prazdny text = crew bez nazvu. Filtr crew se sam nezapina.
    var welcomeCrew: String?

    var isActive: Bool {
        switch status {
        case .syncing, .upToDate, .failed: true
        default: false
        }
    }

    @ObservationIgnored private var modelContainer: ModelContainer?
    @ObservationIgnored private var ck: CKContainer?
    @ObservationIgnored private var privateEngine: CKSyncEngine?
    @ObservationIgnored private var sharedEngine: CKSyncEngine?
    @ObservationIgnored private var ledger = SyncLedger()
    @ObservationIgnored private var scanTask: Task<Void, Never>?
    @ObservationIgnored private var activity = 0
    @ObservationIgnored private var lastError: String?
    @ObservationIgnored private var observer: NSObjectProtocol?
    @ObservationIgnored private var accountObserver: NSObjectProtocol?
    /// Sdileni, ktera dorazila driv nez jejich seznam (klic zony -> sdileni).
    @ObservationIgnored private var orphanShares: [String: CKShare] = [:]
    /// Pozvanka prijata driv, nez se appka rozjela.
    @ObservationIgnored private var waitingInvite: CKShare.Metadata?

    private enum Keys {
        static let userID = "sync.userID"
        static let nickname = "account.nickname"
        static let nicknameDate = "account.nicknameDate"
        static let sports = "account.sports"
        static let sportsDate = "account.sportsDate"
        static let mainZoneReady = "sync.mainZoneReady"
        /// Systemova data zaznamu Profile (znacka verze ze serveru), jinak by zmena prezdivky koncila konfliktem.
        static let profileRecord = CloudSync.profileRecordKey
    }

    nonisolated static let profileRecordKey = "sync.profileRecord"

    /// Kolikrat po sobe narazil zaznam na konflikt. Pojistka proti nekonecnemu posilani dokola.
    @ObservationIgnored private var conflictCounts: [CKRecord.ID: Int] = [:]
    private static let maxConflictRetries = 3

    private static let folder: URL = {
        let url = URL.applicationSupportDirectory.appending(path: "Sync", directoryHint: .isDirectory)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()
    private static let ledgerURL = folder.appending(path: "ledger.json")
    private static func stateURL(shared: Bool) -> URL { folder.appending(path: shared ? "shared.state" : "private.state") }

    private var context: ModelContext? { modelContainer?.mainContext }

    // MARK: - Start

    /// Spusti synchronizaci. V testech a s argumentem `-noSync` zustane vypnuta.
    func start(container: ModelContainer) {
        guard modelContainer == nil else { return }
        modelContainer = container
        let info = ProcessInfo.processInfo
        if info.environment["XCTestConfigurationFilePath"] != nil || info.arguments.contains("-noSync") { return }
        // Bez iCloud opravneni (build bez podpisu) by CKContainer spadl.
        guard Self.hasEntitlement else { return }
        ck = CKContainer(identifier: Self.containerID)
        ledger = SyncLedger.load(from: Self.ledgerURL)
        status = .checking
        observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated {
                // Ulozena jen mezipamet komunity (cizi spoty), do mojeho iCloudu nepatri (od 2026-12-19).
                guard !Community.shared.isSavingCache else { return }
                CloudSync.shared.scheduleScan()
            }
        }
        accountObserver = NotificationCenter.default.addObserver(forName: .CKAccountChanged, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { CloudSync.shared.refreshAccount() }
        }
        refreshAccount()
    }

    /// Appka ma iCloud v entitlements. Zapina se spolu s nimi klicem `SpotrCloudSync` v `Spotr/Info.plist`
    /// (bez zaregistrovaneho iCloud kontejneru by CKContainer spadl). V simulatoru navic jen v podepsanem buildu,
    /// CI podepisovani vypina a entitlements pak v appce nejsou.
    static var hasEntitlement: Bool {
        guard Bundle.main.object(forInfoDictionaryKey: "SpotrCloudSync") as? Bool == true else { return false }
        #if targetEnvironment(simulator)
        return FileManager.default.fileExists(atPath: Bundle.main.bundleURL.appending(path: "_CodeSignature").path)
        #else
        return true
        #endif
    }

    /// Zkontroluje iCloud ucet a podle nej zapne nebo vypne synchronizaci.
    func refreshAccount() {
        guard let ck else { return }
        Task {
            let accountStatus = (try? await ck.accountStatus()) ?? .couldNotDetermine
            guard accountStatus == .available else {
                if privateEngine == nil { status = accountStatus == .temporarilyUnavailable ? .checking : .noAccount }
                return
            }
            if myID.isEmpty || privateEngine == nil {
                if let id = try? await ck.userRecordID() {
                    setUser(id.recordName)
                }
            }
            guard !myID.isEmpty else {
                status = .failed(String(localized: "Can't reach iCloud right now."))
                return
            }
            startEngines()
        }
    }

    private func setUser(_ id: String) {
        let previous = myID
        if !previous.isEmpty, previous != id {
            // Jiny iCloud ucet: zacit znovu, cizi crew pryc, moje spoty zustanou a nahraji se do noveho uctu.
            resetForNewAccount()
        }
        myID = id
        UserDefaults.standard.set(id, forKey: Keys.userID)
    }

    private func startEngines() {
        guard privateEngine == nil, let ck else { return }
        var privateConfig = CKSyncEngine.Configuration(database: ck.privateCloudDatabase, stateSerialization: Self.loadState(shared: false), delegate: self)
        privateConfig.automaticallySync = true
        privateEngine = CKSyncEngine(privateConfig)
        var sharedConfig = CKSyncEngine.Configuration(database: ck.sharedCloudDatabase, stateSerialization: Self.loadState(shared: true), delegate: self)
        sharedConfig.automaticallySync = true
        sharedEngine = CKSyncEngine(sharedConfig)
        if !UserDefaults.standard.bool(forKey: Keys.mainZoneReady) {
            privateEngine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: SyncZone.main.zoneID))])
        }
        status = .syncing
        UIApplication.shared.registerForRemoteNotifications()
        scan()
        updatePending()
        if let invite = waitingInvite {
            waitingInvite = nil
            accept(invite)
        }
    }

    private static func loadState(shared: Bool) -> CKSyncEngine.State.Serialization? {
        guard let data = try? Data(contentsOf: stateURL(shared: shared)) else { return nil }
        return try? JSONDecoder().decode(CKSyncEngine.State.Serialization.self, from: data)
    }

    private func saveState(_ state: CKSyncEngine.State.Serialization, shared: Bool) {
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: Self.stateURL(shared: shared), options: .atomic)
    }

    /// Jiny iCloud ucet nebo odhlaseni: zapomenout, co je v iCloudu, a smazat cizi crew seznamy.
    private func resetForNewAccount() {
        privateEngine = nil
        sharedEngine = nil
        ledger.removeAll()
        ledger.save(to: Self.ledgerURL)
        try? FileManager.default.removeItem(at: Self.stateURL(shared: false))
        try? FileManager.default.removeItem(at: Self.stateURL(shared: true))
        UserDefaults.standard.removeObject(forKey: Keys.mainZoneReady)
        UserDefaults.standard.removeObject(forKey: Keys.profileRecord)
        guard let context else { return }
        let lists = (try? context.fetch(FetchDescriptor<SpotList>())) ?? []
        for list in lists where list.isCrew {
            removeCrewLocally(zone: SyncZone(name: list.zoneName, owner: list.zoneOwner), keepMine: true, in: context)
        }
        for spot in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] { spot.recordData = nil }
        for list in (try? context.fetch(FetchDescriptor<SpotList>())) ?? [] {
            list.recordData = nil
            list.shareURL = ""
        }
        for rating in (try? context.fetch(FetchDescriptor<SpotRating>())) ?? [] { rating.recordData = nil }
        for item in (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? [] { item.recordData = nil }
        try? context.save()
    }

    // MARK: - Prezdivka

    func setNickname(_ value: String) {
        let trimmed = TextLimits.clean(value.trimmingCharacters(in: .whitespacesAndNewlines), .nickname)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != nickname else { return }
        nickname = trimmed
        UserDefaults.standard.set(trimmed, forKey: Keys.nickname)
        UserDefaults.standard.set(Date(), forKey: Keys.nicknameDate)
        // Moje spoty a hodnoceni v crew seznamech ukazou novou prezdivku.
        if let context, !myID.isEmpty {
            for spot in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] where spot.addedByID == myID && !spot.zone.name.isEmpty {
                spot.addedByName = trimmed
            }
            for rating in (try? context.fetch(FetchDescriptor<SpotRating>())) ?? [] where rating.authorID == myID {
                rating.authorName = trimmed
            }
            try? context.save()
        }
        scheduleScan()
    }

    /// Na cem jezdim, v poradi (prvni = hlavni).
    func setSports(_ value: [Sport]) {
        guard value != sports else { return }
        sports = value
        UserDefaults.standard.set(value.map(\.rawValue), forKey: Keys.sports)
        UserDefaults.standard.set(Date(), forKey: Keys.sportsDate)
        scheduleScan()
    }

    /// Profil pro iCloud (prezdivka, sporty a profilovka).
    var profileFields: ProfileFields {
        let photo = ProfilePhoto.shared
        return ProfileFields(nickname: nickname, sports: sports.map(\.rawValue), photoHash: photo.hash, photoURL: photo.uploadURL,
                             clearPhoto: photo.hash.isEmpty && UserDefaults.standard.bool(forKey: ProfilePhoto.syncedKey))
    }

    /// Id pro hodnoceni: iCloud id, bez iCloudu "me".
    var authorID: String { myID.isEmpty ? "me" : myID }

    // MARK: - Hledani zmen v telefonu

    /// Porovnani s denickem kratce po ulozeni (vic ulozeni rychle po sobe = jedno porovnani).
    func scheduleScan() {
        guard privateEngine != nil else { return }
        scanTask?.cancel()
        scanTask = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            scan()
        }
    }

    /// Najde, co se v telefonu zmenilo proti iCloudu, a zaradi to k odeslani.
    func scan() {
        guard let context, privateEngine != nil else { return }
        // Crew seznamy z doby pred crew skupinami: napred z nich udelat crew (ulozeni spusti dalsi porovnani).
        if ListActions.migrateLegacyCrews(in: context) { return }
        // Cizi verejne spoty a hodnoceni ve verejne databazi resi `Community`, do mojeho iCloudu nepatri.
        let spots = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter { !$0.isSample && !$0.isCommunity }
        let lists = (try? context.fetch(FetchDescriptor<SpotList>())) ?? []
        let entries = (try? context.fetch(FetchDescriptor<ListEntry>())) ?? []
        let crews = (try? context.fetch(FetchDescriptor<SpotCrew>())) ?? []
        let ratings = ((try? context.fetch(FetchDescriptor<SpotRating>())) ?? []).filter { $0.zone != .community }
        let knowledge = (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []

        // Nove spoty z tohoto telefonu dostanou autora (me).
        var stamped = false
        // Street knowledge lezi vzdy ve stejne zone jako jeho spot (spot se mohl presunout do crew a zpet).
        let spotZones = Dictionary(spots.map { ($0.id, $0.zone) }, uniquingKeysWith: { a, _ in a })
        // Zapisy z verejne databaze (cizi u verejnych spotu, moje u cizich spotu) do mojeho iCloudu nepatri.
        for item in knowledge where item.zone != .community {
            if let zone = spotZones[item.spotID], item.zone != zone {
                item.zone = zone
                item.recordData = nil
                stamped = true
            }
            if !myID.isEmpty, item.authorID == "me" || item.authorID.isEmpty {
                item.authorID = myID
                item.authorName = nickname
                stamped = true
            }
        }
        if !myID.isEmpty {
            for spot in spots where spot.addedByID.isEmpty && spot.recordData == nil {
                spot.addedByID = myID
                spot.addedByName = nickname
                stamped = true
            }
            for rating in ratings where rating.authorID == "me" {
                // Hodnoceni z doby bez iCloudu: prevest na moje id.
                let replacement = SpotRating(spotID: rating.spotID, authorID: myID, authorName: nickname, stars: rating.stars, zone: rating.zone)
                context.delete(rating)
                context.insert(replacement)
                stamped = true
            }
        }
        if stamped {
            try? context.save()
            return // ulozeni spusti dalsi porovnani
        }

        var current: [String: SyncDiff.Item] = [:]
        var localSpots: [String: SyncZone] = [:]
        func add(_ zone: SyncZone, _ kind: SyncKind, _ id: String, _ fingerprint: String) {
            let ref = SyncRef(zone: zone, recordName: kind.recordName(id))
            current[ref.key] = SyncDiff.Item(ref: ref, fingerprint: fingerprint)
        }
        for spot in spots {
            let zone = spot.zone
            let id = spot.id.uuidString
            localSpots[id] = zone
            add(zone, .spot, id, spot.syncFields(isPrivate: zone == .main).fingerprint)
            for photo in spot.photoIDs {
                let ref = SyncRef(zone: zone, recordName: SyncKind.photo.recordName(photo))
                // Fotka, ktera jeste neni v telefonu (stahuje se), se nenahrava.
                if ledger[ref.key] != nil || PhotoStore.exists(photo) {
                    add(zone, .photo, photo, id)
                }
            }
        }
        for list in lists {
            add(list.zone, .list, list.id.uuidString, SyncHash.of("\(list.name)|\(list.ownerNickname)|\(list.createdAt.timeIntervalSince1970)"))
        }
        for entry in entries {
            add(entry.zone, .entry, Self.entryRecordID(entry.listID, entry.spotID), "entry")
        }
        for crew in crews {
            add(crew.zone, .crew, crew.id.uuidString, Self.crewFingerprint(crew))
        }
        for rating in ratings where rating.authorID != "me" {
            add(rating.zone, .rating, Self.ratingRecordID(rating.spotID, rating.authorID), SyncHash.of("\(rating.stars)|\(rating.authorName)"))
        }
        // Jen zapisy u spotu, ktere jsou v iCloudu (ne u cizich verejnych spotu), a s autorem.
        for item in knowledge where item.zone != .community && spotZones[item.spotID] != nil && item.authorID != "me" && !item.authorID.isEmpty {
            add(item.zone, .knowledge, item.id.uuidString, item.fields.fingerprint)
        }
        if !profileFields.isEmpty {
            add(.main, .profile, "me", profileFields.fingerprint)
        }

        let diff = SyncDiff.compute(current: current, ledger: ledger, localSpots: localSpots)
        guard !diff.save.isEmpty || !diff.delete.isEmpty else { return }
        var privateChanges: [CKSyncEngine.PendingRecordZoneChange] = []
        var sharedChanges: [CKSyncEngine.PendingRecordZoneChange] = []
        for ref in diff.save {
            ledger[ref.key] = current[ref.key]?.fingerprint
            if ref.zone.isMine { privateChanges.append(.saveRecord(ref.recordID)) } else { sharedChanges.append(.saveRecord(ref.recordID)) }
        }
        for ref in diff.delete {
            ledger[ref.key] = nil
            if ref.zone.isMine { privateChanges.append(.deleteRecord(ref.recordID)) } else { sharedChanges.append(.deleteRecord(ref.recordID)) }
        }
        ledger.save(to: Self.ledgerURL)
        if !privateChanges.isEmpty { privateEngine?.state.add(pendingRecordZoneChanges: privateChanges) }
        if !sharedChanges.isEmpty { sharedEngine?.state.add(pendingRecordZoneChanges: sharedChanges) }
        updatePending()
    }

    static func crewFingerprint(_ crew: SpotCrew) -> String {
        var text = "\(crew.name)|\(crew.ownerNickname)|\(crew.createdAt.timeIntervalSince1970)"
        // Obrazek jen kdyz ho nekdo nekdy nastavil, at se crew bez obrazku po aktualizaci neposilaji znovu.
        if let date = crew.imageDate { text += "|\(crew.imageHash)|\(date.timeIntervalSince1970)" }
        return SyncHash.of(text)
    }

    static func entryRecordID(_ listID: UUID, _ spotID: UUID) -> String { "\(listID.uuidString).\(spotID.uuidString)" }
    static func ratingRecordID(_ spotID: UUID, _ authorID: String) -> String { "\(spotID.uuidString).\(authorID)" }

    private func updatePending() {
        pendingCount = (privateEngine?.state.pendingRecordZoneChanges.count ?? 0) + (sharedEngine?.state.pendingRecordZoneChanges.count ?? 0)
    }

    /// Navrat do appky: stahnout, co se zmenilo (napr. od crew).
    func syncOnForeground() {
        guard privateEngine != nil else { return }
        Task { await syncNow() }
    }

    /// Rucni synchronizace (tazeni dolu v menu, navrat do appky).
    func syncNow() async {
        guard let privateEngine, let sharedEngine else {
            refreshAccount()
            return
        }
        scan()
        try? await privateEngine.fetchChanges()
        try? await sharedEngine.fetchChanges()
        try? await privateEngine.sendChanges()
        try? await sharedEngine.sendChanges()
    }

    // MARK: - CKSyncEngineDelegate

    func handleEvent(_ event: CKSyncEngine.Event, syncEngine: CKSyncEngine) async {
        let isShared = syncEngine === sharedEngine
        switch event {
        case .stateUpdate(let update):
            saveState(update.stateSerialization, shared: isShared)
        case .accountChange(let change):
            handleAccountChange(change)
        case .fetchedDatabaseChanges(let changes):
            for deletion in changes.deletions {
                zoneDeleted(SyncZone(deletion.zoneID), reason: deletion.reason)
            }
        case .fetchedRecordZoneChanges(let changes):
            applyFetched(changes, engine: syncEngine)
        case .sentDatabaseChanges(let sent):
            if sent.savedZones.contains(where: { $0.zoneID == SyncZone.main.zoneID }) {
                UserDefaults.standard.set(true, forKey: Keys.mainZoneReady)
            }
        case .sentRecordZoneChanges(let sent):
            handleSent(sent, engine: syncEngine)
        case .willFetchChanges, .willSendChanges:
            activity += 1
            if case .failed = status {} else { status = .syncing }
        case .didFetchChanges, .didSendChanges:
            activity = max(activity - 1, 0)
            updatePending()
            if activity == 0 {
                if let lastError {
                    status = .failed(lastError)
                    self.lastError = nil
                } else {
                    status = pendingCount > 0 ? .syncing : .upToDate(Date())
                }
            }
        default:
            break
        }
    }

    func nextRecordZoneChangeBatch(_ context: CKSyncEngine.SendChangesContext, syncEngine: CKSyncEngine) async -> CKSyncEngine.RecordZoneChangeBatch? {
        let scope = context.options.scope
        let pending = syncEngine.state.pendingRecordZoneChanges.filter { scope.contains($0) }
        guard !pending.isEmpty else { return nil }
        var builder = RecordBuilder(context: self.context)
        var saves: [CKRecord] = []
        var deletes: [CKRecord.ID] = []
        var dropped: [CKSyncEngine.PendingRecordZoneChange] = []
        var photos = 0
        for change in pending {
            switch change {
            case .saveRecord(let id):
                if let record = builder.record(for: id) {
                    saves.append(record)
                    if record.recordType == SyncKind.photo.recordType { photos += 1 }
                } else {
                    dropped.append(change)
                }
            case .deleteRecord(let id):
                deletes.append(id)
            @unknown default:
                break
            }
            // Mensi davky, at se fotky nahravaji postupne a jedna chyba nezastavi vsechno.
            if saves.count + deletes.count >= 150 || photos >= 15 { break }
        }
        if !dropped.isEmpty { syncEngine.state.remove(pendingRecordZoneChanges: dropped) }
        guard !saves.isEmpty || !deletes.isEmpty else { return nil }
        return CKSyncEngine.RecordZoneChangeBatch(recordsToSave: saves, recordIDsToDelete: deletes, atomicByZone: false)
    }

    // MARK: - Ucet

    private func handleAccountChange(_ change: CKSyncEngine.Event.AccountChange) {
        switch change.changeType {
        case .signIn(let user):
            setUser(user.recordName)
            scheduleScan()
        case .signOut:
            resetForNewAccount()
            status = .noAccount
        case .switchAccounts(_, let user):
            resetForNewAccount()
            myID = user.recordName
            UserDefaults.standard.set(myID, forKey: Keys.userID)
            startEngines()
        @unknown default:
            break
        }
    }

    // MARK: - Prijate zmeny

    private func applyFetched(_ changes: CKSyncEngine.Event.FetchedRecordZoneChanges, engine: CKSyncEngine) {
        guard let context else { return }
        var cache = LocalCache(context: context)
        // Napred seznamy a spoty, pak zbytek (fotky a hodnoceni k nim patri).
        let ordered = changes.modifications.sorted { order($0.record) < order($1.record) }
        let pendingSaves = Set(engine.state.pendingRecordZoneChanges.compactMap { change -> CKRecord.ID? in
            if case .saveRecord(let id) = change { return id }
            return nil
        })
        // Zaznamy, ktere jsem v telefonu smazal a smazani jeste ceka na odeslani (treba cely import).
        // Starsi verze ze serveru by spot vratila do telefonu a pak by po smazani na serveru zustal
        // jen tady. Smazani vyhrava.
        let pendingDeletes = Set(engine.state.pendingRecordZoneChanges.compactMap { change -> CKRecord.ID? in
            if case .deleteRecord(let id) = change { return id }
            return nil
        })
        for modification in ordered {
            let record = modification.record
            if pendingDeletes.contains(record.recordID) { continue }
            if let share = record as? CKShare {
                applyShare(share, cache: &cache)
                continue
            }
            guard let (kind, id) = SyncKind.parse(record.recordID.recordName) else { continue }
            let zone = SyncZone(record.recordID.zoneID)
            let ref = SyncRef(record.recordID)
            switch kind {
            case .spot: applySpot(record, id: id, zone: zone, ref: ref, isPending: pendingSaves.contains(record.recordID), cache: &cache)
            case .photo: applyPhoto(record, id: id, ref: ref)
            case .list: applyList(record, id: id, zone: zone, ref: ref, cache: &cache)
            case .entry: applyEntry(id: id, ref: ref, cache: &cache)
            case .crew: applyCrew(record, id: id, zone: zone, ref: ref, cache: &cache)
            case .rating: applyRating(record, zone: zone, ref: ref, cache: &cache)
            case .profile: applyProfile(record)
            case .knowledge: applyKnowledge(record, id: id, zone: zone, ref: ref, cache: &cache)
            }
        }
        for deletion in changes.deletions {
            applyDeletion(deletion.recordID, cache: &cache)
        }
        try? context.save()
        ListActions.migrateLegacyCrews(in: context)
        ledger.save(to: Self.ledgerURL)
    }

    private func order(_ record: CKRecord) -> Int {
        switch record.recordType {
        case SyncKind.crew.recordType: -1
        case SyncKind.list.recordType: 0
        case SyncKind.spot.recordType: 1
        default: 2
        }
    }

    private func applySpot(_ record: CKRecord, id: String, zone: SyncZone, ref: SyncRef, isPending: Bool, cache: inout LocalCache) {
        guard let uuid = UUID(uuidString: id) else { return }
        let fields = SpotFields(record: record)
        if let spot = cache.spots[uuid], isPending, spot.zone == zone {
            // Moje zmena jeste ceka na odeslani: nechat moje hodnoty, jen vzit novou verzi a spojit fotky.
            spot.recordData = RecordArchive.encode(record)
            let merged = SpotFields.mergedPhotos(server: fields.photoIDs, local: spot.photoIDs, deleted: DeletedPhotos.all())
            if merged != spot.photoIDs { spot.photoIDs = merged }
            return
        }
        let spot: Spot
        if let existing = cache.spots[uuid] {
            spot = existing
        } else {
            spot = Spot(name: fields.name, type: SpotType(rawValue: fields.typeRaw) ?? .other, latitude: fields.latitude, longitude: fields.longitude)
            spot.id = uuid
            cache.context.insert(spot)
            cache.spots[uuid] = spot
        }
        spot.apply(fields, keepImportURL: zone != .main)
        spot.zone = zone
        // Spot z crew, ktery byl drive jen v mezipameti komunity, je ted muj nebo crew.
        spot.isCommunity = false
        spot.recordData = RecordArchive.encode(record)
        ledger[ref.key] = spot.syncFields(isPrivate: zone == .main).fingerprint
        // Starsi verze ze serveru (moje smazani jeste neodeslo) nesmi vratit fotku smazanou v tomhle telefonu.
        // Denicek drzi otisk verze ze serveru, takze dalsi porovnani spot posle znovu bez ni.
        let deleted = DeletedPhotos.all()
        let kept = DeletedPhotos.without(deleted, in: spot.photoIDs)
        if kept != spot.photoIDs { spot.photoIDs = kept }
        // Fotky ze serveru uz v iCloudu jsou.
        for photo in fields.photoIDs where !deleted.contains(photo) {
            ledger[SyncRef(zone: zone, recordName: SyncKind.photo.recordName(photo)).key] = id
        }
    }

    private func applyPhoto(_ record: CKRecord, id: String, ref: SyncRef) {
        // Fotka smazana v tomhle telefonu: soubor znovu nestahovat (smazani zaznamu uz ceka nebo probehlo).
        guard !DeletedPhotos.all().contains(id) else { return }
        let full = (record["full"] as? CKAsset)?.fileURL
        let thumb = (record["thumb"] as? CKAsset)?.fileURL
        if let full { PhotoStore.replace(id, .full, with: full) }
        if let thumb { PhotoStore.replace(id, .thumb, with: thumb) }
        // Video (od verze 1.1) je u zaznamu fotky navic, plakat je `full` a `thumb`.
        if let video = (record["video"] as? CKAsset)?.fileURL { PhotoStore.replaceVideo(id, with: video) }
        ledger[ref.key] = record["spotID"] as? String ?? ""
        photoRevision += 1
    }

    private func applyList(_ record: CKRecord, id: String, zone: SyncZone, ref: SyncRef, cache: inout LocalCache) {
        guard let uuid = UUID(uuidString: id) else { return }
        let list: SpotList
        if let existing = cache.lists[uuid] {
            list = existing
        } else {
            list = SpotList(name: "")
            list.id = uuid
            cache.context.insert(list)
            cache.lists[uuid] = list
        }
        list.name = record["name"] as? String ?? ""
        list.createdAt = record["createdAt"] as? Date ?? list.createdAt
        list.ownerNickname = record["ownerNickname"] as? String ?? ""
        list.zoneName = zone.name
        list.zoneOwner = zone.owner
        list.recordData = RecordArchive.encode(record)
        ledger[ref.key] = SyncHash.of("\(list.name)|\(list.ownerNickname)|\(list.createdAt.timeIntervalSince1970)")
        if let share = orphanShares.removeValue(forKey: zone.key) {
            list.shareURL = share.url?.absoluteString ?? ""
            list.memberCount = share.participants.count
        }
    }

    private func applyShare(_ share: CKShare, cache: inout LocalCache) {
        let zone = SyncZone(share.recordID.zoneID)
        if let crew = cache.crew(in: zone) {
            crew.shareURL = share.url?.absoluteString ?? ""
            crew.memberCount = share.participants.count
            if crew.name.isEmpty { crew.name = share[CKShare.SystemFieldKey.title] as? String ?? "" }
            // Centrum upozorneni: kdo se nove pridal do crew.
            AlertCenter.shared.crewMembers(crewID: crew.id, zoneKey: zone.key, title: crew.name, members: Self.members(of: share))
        } else if let list = cache.lists.values.first(where: { $0.zoneName == zone.name && $0.zoneOwner == zone.owner }) {
            list.shareURL = share.url?.absoluteString ?? ""
            list.memberCount = share.participants.count
        } else {
            orphanShares[zone.key] = share
        }
    }

    /// Prijati clenove sdileni (iCloud id -> krestni jmeno, kdyz ho iCloud prozradi).
    private static func members(of share: CKShare) -> [String: String] {
        var result: [String: String] = [:]
        for participant in share.participants where participant.acceptanceStatus == .accepted {
            guard let id = participant.userIdentity.userRecordID?.recordName, id != CKCurrentUserDefaultName,
                  participant.userIdentity.userRecordID != share.currentUserParticipant?.userIdentity.userRecordID else { continue }
            let name = participant.userIdentity.nameComponents?.givenName ?? ""
            result[id] = name
        }
        return result
    }

    private func applyEntry(id: String, ref: SyncRef, cache: inout LocalCache) {
        let parts = id.split(separator: ".").map(String.init)
        guard parts.count == 2, let listID = UUID(uuidString: parts[0]), let spotID = UUID(uuidString: parts[1]) else { return }
        let key = ListEntry.key(listID: listID, spotID: spotID)
        if let entry = cache.entries[key] {
            entry.zone = ref.zone
        } else {
            let entry = ListEntry(listID: listID, spotID: spotID, zone: ref.zone)
            cache.context.insert(entry)
            cache.entries[key] = entry
        }
        ledger[ref.key] = "entry"
    }

    private func applyCrew(_ record: CKRecord, id: String, zone: SyncZone, ref: SyncRef, cache: inout LocalCache) {
        guard let uuid = UUID(uuidString: id) else { return }
        let crew: SpotCrew
        if let existing = cache.crews[uuid] ?? cache.crew(in: zone) {
            crew = existing
        } else {
            crew = SpotCrew(id: uuid, zone: zone, name: "")
            cache.context.insert(crew)
            cache.crews[uuid] = crew
        }
        crew.name = record["name"] as? String ?? crew.name
        crew.createdAt = record["createdAt"] as? Date ?? crew.createdAt
        crew.ownerNickname = record["ownerNickname"] as? String ?? ""
        CrewImage.merge(record, into: crew)
        crew.zoneName = zone.name
        crew.zoneOwner = zone.owner
        crew.recordData = RecordArchive.encode(record)
        ledger[ref.key] = Self.crewFingerprint(crew)
        if let share = orphanShares.removeValue(forKey: zone.key) {
            crew.shareURL = share.url?.absoluteString ?? ""
            crew.memberCount = share.participants.count
        }
    }

    private func applyRating(_ record: CKRecord, zone: SyncZone, ref: SyncRef, cache: inout LocalCache) {
        guard let spotText = record["spotID"] as? String, let spotID = UUID(uuidString: spotText),
              let author = record["authorID"] as? String else { return }
        let key = SpotRating.key(spotID: spotID, authorID: author)
        let rating: SpotRating
        if let existing = cache.ratings[key] {
            rating = existing
        } else {
            rating = SpotRating(spotID: spotID, authorID: author, authorName: "", stars: 0, zone: zone)
            cache.context.insert(rating)
            cache.ratings[key] = rating
        }
        rating.stars = record["stars"] as? Int ?? 0
        rating.authorName = record["authorName"] as? String ?? ""
        rating.updatedAt = record["updatedAt"] as? Date ?? Date()
        rating.zone = zone
        rating.recordData = RecordArchive.encode(record)
        ledger[ref.key] = SyncHash.of("\(rating.stars)|\(rating.authorName)")
    }

    private func applyProfile(_ record: CKRecord) {
        let remote = ProfileFields(record: record)
        let remoteDate = record.modificationDate ?? .distantPast
        let nicknameDate = UserDefaults.standard.object(forKey: Keys.nicknameDate) as? Date ?? .distantPast
        if !remote.nickname.isEmpty, nickname.isEmpty || remoteDate > nicknameDate {
            nickname = remote.nickname
            UserDefaults.standard.set(remote.nickname, forKey: Keys.nickname)
            UserDefaults.standard.set(remoteDate, forKey: Keys.nicknameDate)
        }
        let sportsDate = UserDefaults.standard.object(forKey: Keys.sportsDate) as? Date ?? .distantPast
        if !remote.sports.isEmpty, sports.isEmpty || remoteDate > sportsDate {
            sports = Sport.list(remote.sports)
            UserDefaults.standard.set(remote.sports, forKey: Keys.sports)
            UserDefaults.standard.set(remoteDate, forKey: Keys.sportsDate)
        }
        // Profilovka z jineho zarizeni (novejsi vyhrava). Bez pole avatar = smazana, ale jen kdyz uz v iCloudu byla.
        if let url = remote.photoURL, let data = try? Data(contentsOf: url) {
            ProfilePhoto.shared.applyRemote(data, date: remoteDate)
            UserDefaults.standard.set(true, forKey: ProfilePhoto.syncedKey)
        } else if UserDefaults.standard.bool(forKey: ProfilePhoto.syncedKey) {
            ProfilePhoto.shared.applyRemote(nil, date: remoteDate)
            UserDefaults.standard.set(false, forKey: ProfilePhoto.syncedKey)
        }
        UserDefaults.standard.set(RecordArchive.encode(record), forKey: Keys.profileRecord)
        ledger[SyncRef(record.recordID).key] = profileFields.fingerprint
    }

    /// Systemova data zaznamu profilu (at dalsi zmena profilu neskonci konfliktem).
    var profileRecordData: Data? { UserDefaults.standard.data(forKey: Keys.profileRecord) }

    private func applyKnowledge(_ record: CKRecord, id: String, zone: SyncZone, ref: SyncRef, cache: inout LocalCache) {
        guard let uuid = UUID(uuidString: id) else { return }
        let fields = KnowledgeFields(record: record)
        guard let spotID = UUID(uuidString: fields.spotID) else { return }
        let item: SpotKnowledge
        if let existing = cache.knowledge[uuid] {
            item = existing
        } else {
            item = SpotKnowledge(spotID: spotID, kind: .abd, sport: .bmx, zone: zone)
            item.id = uuid
            cache.context.insert(item)
            cache.knowledge[uuid] = item
        }
        item.apply(fields)
        item.zone = zone
        item.recordData = RecordArchive.encode(record)
        ledger[ref.key] = item.fields.fingerprint
    }

    private func applyDeletion(_ recordID: CKRecord.ID, cache: inout LocalCache) {
        let ref = SyncRef(recordID)
        ledger[ref.key] = nil
        guard let (kind, id) = SyncKind.parse(recordID.recordName) else { return }
        let context = cache.context
        switch kind {
        case .spot:
            guard let uuid = UUID(uuidString: id), let spot = cache.spots[uuid], spot.zone == ref.zone else { return }
            // Fotky smazaneho spotu: zapomenout i v denicku (na serveru je smazal ten, kdo spot smazal).
            for photo in spot.photoIDs {
                ledger[SyncRef(zone: ref.zone, recordName: SyncKind.photo.recordName(photo)).key] = nil
            }
            PhotoStore.delete(spot.photoIDs)
            for rating in cache.ratings.values where rating.spotID == uuid { context.delete(rating) }
            for entry in cache.entries.values where entry.spotID == uuid { context.delete(entry) }
            for item in cache.knowledge.values where item.spotID == uuid {
                ledger[SyncRef(zone: item.zone, recordName: SyncKind.knowledge.recordName(item.id.uuidString)).key] = nil
                context.delete(item)
                cache.knowledge[item.id] = nil
            }
            context.delete(spot)
            cache.spots[uuid] = nil
        case .photo:
            if !cache.spots.values.contains(where: { $0.photoIDs.contains(id) }) {
                PhotoStore.delete([id])
            }
        case .list:
            guard let uuid = UUID(uuidString: id), let list = cache.lists[uuid], list.zone == ref.zone else { return }
            for entry in cache.entries.values where entry.listID == uuid { context.delete(entry) }
            context.delete(list)
            cache.lists[uuid] = nil
        case .entry:
            let parts = id.split(separator: ".").map(String.init)
            guard parts.count == 2, let listID = UUID(uuidString: parts[0]), let spotID = UUID(uuidString: parts[1]) else { return }
            let key = ListEntry.key(listID: listID, spotID: spotID)
            if let entry = cache.entries[key] {
                context.delete(entry)
                cache.entries[key] = nil
            }
        case .rating:
            let parts = id.split(separator: ".", maxSplits: 1).map(String.init)
            guard parts.count == 2, let spotID = UUID(uuidString: parts[0]) else { return }
            let key = SpotRating.key(spotID: spotID, authorID: parts[1])
            if let rating = cache.ratings[key], rating.zone == ref.zone {
                context.delete(rating)
                cache.ratings[key] = nil
            }
        case .profile, .crew:
            // Crew zmizi jen se svou zonou (zoneDeleted).
            break
        case .knowledge:
            if let uuid = UUID(uuidString: id), let item = cache.knowledge[uuid], item.zone == ref.zone {
                context.delete(item)
                cache.knowledge[uuid] = nil
            }
        }
    }

    /// Zona zmizela ze serveru: crew seznam zrusil zakladatel, odesel jsem, nebo jsem smazal iCloud data.
    private func zoneDeleted(_ zone: SyncZone, reason: CKDatabase.DatabaseChange.Deletion.Reason) {
        guard let context else { return }
        if zone == .main {
            // Hlavni zona smazana (napr. smazana data v Nastaveni > iCloud): spoty v telefonu zustanou
            // a nahraji se znovu.
            ledger.removeZone(.main)
            ledger.save(to: Self.ledgerURL)
            UserDefaults.standard.removeObject(forKey: Keys.mainZoneReady)
            UserDefaults.standard.removeObject(forKey: Keys.profileRecord)
            privateEngine?.state.add(pendingDatabaseChanges: [.saveZone(CKRecordZone(zoneID: SyncZone.main.zoneID))])
            for spot in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] where spot.zone == .main { spot.recordData = nil }
            for item in (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? [] where item.zone == .main { item.recordData = nil }
            try? context.save()
            scheduleScan()
            return
        }
        removeCrewLocally(zone: zone, keepMine: true, in: context)
        try? context.save()
        scheduleScan()
    }

    /// Odstrani crew seznam z telefonu. Moje spoty z nej zustanou jako soukrome (presunou se do moji zony).
    private func removeCrewLocally(zone: SyncZone, keepMine: Bool, in context: ModelContext) {
        ledger.removeZone(zone)
        ledger.save(to: Self.ledgerURL)
        let me = myID
        let spots = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        for spot in spots where spot.zone == zone {
            if keepMine && !spot.isAddedByOther(myID: me) {
                spot.zone = .main
                spot.recordData = nil
            } else {
                PhotoStore.delete(spot.photoIDs)
                context.delete(spot)
            }
        }
        for rating in (try? context.fetch(FetchDescriptor<SpotRating>())) ?? [] where rating.zone == zone {
            context.delete(rating)
        }
        // Street knowledge mych spotu jde s nimi do moji zony, u ostatnich zmizi.
        let kept = Set(spots.filter { $0.zone == .main }.map(\.id))
        for item in (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? [] where item.zone == zone {
            if kept.contains(item.spotID) {
                item.zone = .main
                item.recordData = nil
            } else {
                context.delete(item)
            }
        }
        for list in (try? context.fetch(FetchDescriptor<SpotList>())) ?? [] where list.zone == zone {
            context.delete(list)
        }
        for entry in (try? context.fetch(FetchDescriptor<ListEntry>())) ?? [] where entry.zone == zone {
            context.delete(entry)
        }
        for crew in (try? context.fetch(FetchDescriptor<SpotCrew>())) ?? [] where crew.zone == zone {
            CrewImage.deleteFile(for: crew.id)
            context.delete(crew)
        }
    }

    // MARK: - Odeslane zmeny

    private func handleSent(_ sent: CKSyncEngine.Event.SentRecordZoneChanges, engine: CKSyncEngine) {
        guard let context else { return }
        var cache = LocalCache(context: context)
        for record in sent.savedRecords {
            storeSystemFields(record, cache: &cache)
            conflictCounts[record.recordID] = nil
        }
        var retry: [CKSyncEngine.PendingRecordZoneChange] = []
        var zonesToCreate: [CKRecordZone] = []
        for failure in sent.failedRecordSaves {
            let id = failure.record.recordID
            let zone = SyncZone(id.zoneID)
            switch failure.error.code {
            case .serverRecordChanged:
                guard let server = failure.error.serverRecord else { continue }
                let count = (conflictCounts[id] ?? 0) + 1
                conflictCounts[id] = count
                if count > Self.maxConflictRetries {
                    // Porad konflikt: neposilat dokola. Zmena zustane v telefonu, sync se nezasekne.
                    conflictCounts[id] = nil
                    lastError = Self.message(for: failure.error)
                } else if resolveConflict(server, cache: &cache) {
                    retry.append(.saveRecord(id))
                }
            case .zoneNotFound:
                if zone.isMine {
                    zonesToCreate.append(CKRecordZone(zoneID: id.zoneID))
                    clearSystemFields(id, cache: &cache)
                    retry.append(.saveRecord(id))
                } else {
                    // Cizi crew uz neexistuje.
                    zoneDeleted(zone, reason: .deleted)
                }
            case .unknownItem:
                clearSystemFields(id, cache: &cache)
                retry.append(.saveRecord(id))
            case .networkFailure, .networkUnavailable, .zoneBusy, .serviceUnavailable, .notAuthenticated, .operationCancelled, .requestRateLimited:
                break // engine to zkusi znovu sam
            case .quotaExceeded:
                lastError = String(localized: "Your iCloud storage is full. Spots stay on this phone.")
                retry.append(.saveRecord(id))
            case .permissionFailure:
                lastError = String(localized: "You can't change this crew list.")
            default:
                lastError = Self.message(for: failure.error)
            }
        }
        if !zonesToCreate.isEmpty {
            engine.state.add(pendingDatabaseChanges: zonesToCreate.map { .saveZone($0) })
        }
        if !retry.isEmpty { engine.state.add(pendingRecordZoneChanges: retry) }
        try? context.save()
        updatePending()
    }

    private func storeSystemFields(_ record: CKRecord, cache: inout LocalCache) {
        let zone = SyncZone(record.recordID.zoneID)
        if let share = record as? CKShare {
            if let crew = cache.crew(in: zone) {
                crew.shareURL = share.url?.absoluteString ?? crew.shareURL
                crew.memberCount = share.participants.count
            } else if let list = cache.lists.values.first(where: { $0.zone == zone }) {
                list.shareURL = share.url?.absoluteString ?? list.shareURL
                list.memberCount = share.participants.count
            }
            return
        }
        guard let (kind, id) = SyncKind.parse(record.recordID.recordName) else { return }
        switch kind {
        case .spot:
            if let uuid = UUID(uuidString: id), let spot = cache.spots[uuid], spot.zone == zone {
                spot.recordData = RecordArchive.encode(record)
            }
        case .list:
            if let uuid = UUID(uuidString: id), let list = cache.lists[uuid], list.zone == zone {
                list.recordData = RecordArchive.encode(record)
            }
        case .rating:
            if let rating = cache.ratings.values.first(where: { Self.ratingRecordID($0.spotID, $0.authorID) == id && $0.zone == zone }) {
                rating.recordData = RecordArchive.encode(record)
            }
        case .profile:
            UserDefaults.standard.set(RecordArchive.encode(record), forKey: Keys.profileRecord)
            // Ulozeny profil: je v nem ted profilovka? (kvuli pozdejsimu smazani i v iCloudu)
            if record.allKeys().contains("avatar") || ProfilePhoto.shared.hash.isEmpty {
                UserDefaults.standard.set(record["avatar"] != nil, forKey: ProfilePhoto.syncedKey)
            }
        case .knowledge:
            if let uuid = UUID(uuidString: id), let item = cache.knowledge[uuid], item.zone == zone {
                item.recordData = RecordArchive.encode(record)
            }
        case .crew:
            if let uuid = UUID(uuidString: id), let crew = cache.crews[uuid] {
                crew.recordData = RecordArchive.encode(record)
            }
        default:
            break
        }
    }

    private func clearSystemFields(_ id: CKRecord.ID, cache: inout LocalCache) {
        guard let (kind, name) = SyncKind.parse(id.recordName) else { return }
        switch kind {
        case .spot: if let uuid = UUID(uuidString: name) { cache.spots[uuid]?.recordData = nil }
        case .list: if let uuid = UUID(uuidString: name) { cache.lists[uuid]?.recordData = nil }
        case .rating: cache.ratings.values.first { Self.ratingRecordID($0.spotID, $0.authorID) == name }?.recordData = nil
        case .profile: UserDefaults.standard.removeObject(forKey: Keys.profileRecord)
        case .knowledge: if let uuid = UUID(uuidString: name) { cache.knowledge[uuid]?.recordData = nil }
        case .crew: if let uuid = UUID(uuidString: name) { cache.crews[uuid]?.recordData = nil }
        default: break
        }
    }

    /// Nekdo zaznam zmenil driv: vzit jeho verzi jako zaklad a poslat moje hodnoty znovu
    /// (u fotek spotu spojit obe verze). Vraci, jestli se ma zaznam poslat znovu.
    private func resolveConflict(_ server: CKRecord, cache: inout LocalCache) -> Bool {
        guard let (kind, id) = SyncKind.parse(server.recordID.recordName) else { return false }
        switch kind {
        case .spot:
            guard let uuid = UUID(uuidString: id), let spot = cache.spots[uuid] else { return false }
            spot.recordData = RecordArchive.encode(server)
            let serverPhotos = SpotFields(record: server).photoIDs
            spot.photoIDs = SpotFields.mergedPhotos(server: serverPhotos, local: spot.photoIDs, deleted: DeletedPhotos.all())
            return true
        case .crew:
            // Obrazek od nekoho jineho, kdyz je novejsi (jinak by ho moje odeslani prepsalo), zbytek jako u seznamu.
            if let uuid = UUID(uuidString: id), let crew = cache.crews[uuid] { CrewImage.merge(server, into: crew) }
            storeSystemFields(server, cache: &cache)
            return true
        case .list, .rating, .profile, .knowledge:
            // Vzit znacku verze ze serveru a poslat moje hodnoty znovu (u prezdivky i hodnoceni vyhrava moje zmena).
            storeSystemFields(server, cache: &cache)
            return true
        case .photo, .entry:
            // Fotka a clenstvi se nemeni: uz tam jsou, hotovo.
            return false
        }
    }

    // MARK: - Crew: pozvanka do crew

    /// Pozvanka do crew (odkaz na sdileni cele zony crew). Vytvori zonu i sdileni, kdyz jeste nejsou.
    /// Kdo odkaz otevre, vidi vsechny seznamy a spoty crew a muze je upravovat.
    func share(_ crew: SpotCrew) async throws -> URL {
        guard let ck, let context, isActive else { throw CrewError.noICloud }
        if let url = URL(string: crew.shareURL), !crew.shareURL.isEmpty { return url }
        guard !crew.isJoined else { throw CrewError.notOwner }
        let zone = crew.zone
        let database = ck.privateCloudDatabase
        _ = try await database.modifyRecordZones(saving: [CKRecordZone(zoneID: zone.zoneID)], deleting: [])
        if crew.ownerNickname.isEmpty {
            crew.ownerNickname = nickname
            try? context.save()
        }

        let share = CKShare(recordZoneID: zone.zoneID)
        share[CKShare.SystemFieldKey.title] = crew.name
        share[CKShare.SystemFieldKey.shareType] = "cz.krechler.spotr.crew"
        // Kdo ma odkaz, muze se pridat a pridavat spoty a seznamy (jako sdilene poznamky s odkazem).
        share.publicPermission = .readWrite
        let result = try await database.modifyRecords(saving: [share], deleting: [], savePolicy: .changedKeys)
        var saved: CKShare?
        for (_, outcome) in result.saveResults {
            switch outcome {
            case .success(let record): saved = record as? CKShare
            case .failure(let error):
                // Sdileni uz existuje (napr. z druheho zarizeni): nacist ho.
                if (error as? CKError)?.code == .serverRecordChanged,
                   let existing = (error as? CKError)?.serverRecord as? CKShare {
                    saved = existing
                } else {
                    throw error
                }
            }
        }
        guard let saved, let url = saved.url else { throw CrewError.noLink }
        crew.shareURL = url.absoluteString
        crew.memberCount = saved.participants.count
        try? context.save()
        return url
    }

    /// Clenove crew (iCloud jmena ze sdileni).
    func participants(of crew: SpotCrew) async -> [CKShare.Participant] {
        guard let ck else { return [] }
        let zone = crew.zone
        let database = zone.isMine ? ck.privateCloudDatabase : ck.sharedCloudDatabase
        let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zone.zoneID)
        guard let share = try? await database.record(for: shareID) as? CKShare else { return [] }
        crew.memberCount = share.participants.count
        return share.participants
    }

    /// Zakladatel zrusi pozvanku: clenove o crew prijdou, u mne zustane i se seznamy a spoty.
    func stopSharing(_ crew: SpotCrew) async throws {
        guard let ck, !crew.isJoined else { return }
        let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: crew.zone.zoneID)
        _ = try await ck.privateCloudDatabase.modifyRecords(saving: [], deleting: [shareID])
        crew.shareURL = ""
        crew.memberCount = 0
        try? context?.save()
    }

    /// Clen opusti crew. Jeho vlastni spoty mu zustanou jako soukrome.
    func leave(_ crew: SpotCrew) async throws {
        guard let ck, let context, crew.isJoined else { return }
        let zone = crew.zone
        let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zone.zoneID)
        _ = try await ck.sharedCloudDatabase.modifyRecords(saving: [], deleting: [shareID])
        // Neodeslane zmeny do teto zony uz nema smysl posilat.
        removePending(in: zone, engine: sharedEngine)
        removeCrewLocally(zone: zone, keepMine: true, in: context)
        try? context.save()
        scheduleScan()
    }

    /// Zakladatel smaze crew: zona zmizi i clenum. Seznamy a spoty mu zustanou jako soukrome.
    func deleteCrew(_ crew: SpotCrew) async throws {
        guard let ck, let context, !crew.isJoined else { return }
        let zone = crew.zone
        // Spoty napred zpet do moji zony (vsechny, i od clenu: zakladatel je mel na mape).
        for spot in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] where spot.zone == zone {
            spot.zone = .main
            spot.recordData = nil
        }
        for rating in (try? context.fetch(FetchDescriptor<SpotRating>())) ?? [] where rating.zone == zone {
            rating.zone = .main
            rating.recordData = nil
        }
        for list in (try? context.fetch(FetchDescriptor<SpotList>())) ?? [] where list.zone == zone {
            list.zoneName = ""
            list.zoneOwner = ""
            list.recordData = nil
        }
        for entry in (try? context.fetch(FetchDescriptor<ListEntry>())) ?? [] where entry.zone == zone {
            entry.zone = .main
        }
        for item in (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? [] where item.zone == zone {
            item.zone = .main
            item.recordData = nil
        }
        CrewImage.deleteFile(for: crew.id)
        context.delete(crew)
        ledger.removeZone(zone)
        removePending(in: zone, engine: privateEngine)
        try? context.save()
        scan()
        _ = try? await ck.privateCloudDatabase.modifyRecordZones(saving: [], deleting: [zone.zoneID])
    }

    private func removePending(in zone: SyncZone, engine: CKSyncEngine?) {
        guard let engine else { return }
        let stale = engine.state.pendingRecordZoneChanges.filter {
            switch $0 {
            case .saveRecord(let id), .deleteRecord(let id): id.zoneID == zone.zoneID
            @unknown default: false
            }
        }
        engine.state.remove(pendingRecordZoneChanges: stale)
    }

    // MARK: - Crew: pozvanka

    /// Nekdo otevrel pozvanku do crew (nebo stary odkaz na crew seznam).
    func accept(_ metadata: CKShare.Metadata) {
        guard let ck, sharedEngine != nil else {
            waitingInvite = metadata
            return
        }
        let title = metadata.share[CKShare.SystemFieldKey.title] as? String ?? ""
        if metadata.participantRole == .owner {
            notice = String(localized: "This is your own crew.")
            return
        }
        if metadata.participantStatus == .accepted {
            notice = title.isEmpty
                ? String(localized: "You're already in this crew.")
                : String(localized: "You're already in the crew \(title).")
            return
        }
        isJoining = true
        Task {
            defer { isJoining = false }
            do {
                _ = try await ck.accept([metadata])
                try? await sharedEngine?.fetchChanges()
                let zone = metadata.share.recordID.zoneID.zoneName
                let crews = (try? context?.fetch(FetchDescriptor<SpotCrew>())) ?? []
                welcomeCrew = crews.first { $0.zoneName == zone }?.name ?? title
            } catch {
                notice = String(localized: "Couldn't join the crew. Check your internet and iCloud.")
            }
        }
    }

    /// Pozvanka ze stranky Spotru (`spotr://crew?share=<kod>`, od 2026-12-06): z kodu slozi iCloud odkaz,
    /// nacte k nemu pozvanku a prijme ji stejne jako iCloud odkaz (`accept`).
    func acceptInvite(code: String?) {
        guard let code, let url = CrewInvite.iCloudURL(code: code) else {
            notice = String(localized: "This invite link is broken. Ask for a new one.")
            return
        }
        #if DEBUG
        // Simulator bez iCloudu: `-demoInviteJoin` predstira uspesne prijeti, at jde videt okno.
        if ProcessInfo.processInfo.arguments.contains("-demoInviteJoin") {
            welcomeCrew = "Test crew"
            return
        }
        #endif
        guard let ck, status != .noAccount else {
            notice = String(localized: "To join a crew, sign in to iCloud in Settings.")
            return
        }
        isJoining = true
        Task {
            do {
                let metadata = try await ck.shareMetadata(for: url)
                isJoining = false
                accept(metadata)
            } catch {
                isJoining = false
                notice = Self.inviteMessage(for: error)
            }
        }
    }

    /// Hlaska, kdyz se pozvanku nepodari nacist.
    nonisolated static func inviteMessage(for error: Error) -> String {
        var ck = error as? CKError
        if ck?.code == .partialFailure, let inner = ck?.partialErrorsByItemID?.values.first as? CKError { ck = inner }
        switch ck?.code {
        case .unknownItem?, .invalidArguments?:
            return String(localized: "This invite doesn't work anymore. Ask for a new one.")
        default:
            return message(for: error)
        }
    }

    /// Lidska hlaska misto surove chyby z iCloudu. Na konci kratky kod, at jde ze screenshotu poznat, co se stalo.
    nonisolated static func message(for error: Error) -> String {
        if let crew = error as? CrewError { return crew.localizedDescription }
        guard var ck = error as? CKError else { return error.localizedDescription }
        // Chyba jednoho zaznamu uvnitr davky: vzit tu prvni.
        if ck.code == .partialFailure, let inner = ck.partialErrorsByItemID?.values.first as? CKError { ck = inner }
        let text: String
        switch ck.code {
        case .networkUnavailable, .networkFailure, .serviceUnavailable, .requestRateLimited, .zoneBusy:
            text = String(localized: "iCloud can't be reached right now. Check your internet connection and try again.")
        case .notAuthenticated:
            text = String(localized: "Sign in to iCloud in Settings to share lists with your crew.")
        case .quotaExceeded:
            text = String(localized: "Your iCloud storage is full. Spots stay on this phone.")
        case .permissionFailure:
            text = String(localized: "You can't change this crew list.")
        case .serverRejectedRequest, .invalidArguments, .badContainer, .missingEntitlement:
            text = String(localized: "iCloud refused the request. This is a problem on our side, not yours. Try again later and send us a screenshot if it keeps happening.")
        default:
            text = String(localized: "Something went wrong with iCloud. Try again in a moment.")
        }
        return text + " (iCloud \(ck.code.rawValue))"
    }

    enum CrewError: LocalizedError {
        case noICloud, notOwner, noLink

        var errorDescription: String? {
            switch self {
            case .noICloud: String(localized: "Sign in to iCloud in Settings to share lists with your crew.")
            case .notOwner: String(localized: "Only the person who created the crew can make its invite link.")
            case .noLink: String(localized: "iCloud didn't return a link. Try again.")
            }
        }
    }
}

// MARK: - Pomocnici

/// Vsechno z databaze najednou (prijimani stovek zaznamu bez hledani po jednom).
@MainActor
private struct LocalCache {
    let context: ModelContext
    var spots: [UUID: Spot] = [:]
    var lists: [UUID: SpotList] = [:]
    var entries: [String: ListEntry] = [:]
    var ratings: [String: SpotRating] = [:]
    var knowledge: [UUID: SpotKnowledge] = [:]
    var crews: [UUID: SpotCrew] = [:]

    init(context: ModelContext) {
        self.context = context
        for spot in (try? context.fetch(FetchDescriptor<Spot>())) ?? [] { spots[spot.id] = spot }
        for list in (try? context.fetch(FetchDescriptor<SpotList>())) ?? [] { lists[list.id] = list }
        for entry in (try? context.fetch(FetchDescriptor<ListEntry>())) ?? [] { entries[entry.key] = entry }
        for rating in (try? context.fetch(FetchDescriptor<SpotRating>())) ?? [] { ratings[rating.key] = rating }
        for item in (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? [] { knowledge[item.id] = item }
        for crew in (try? context.fetch(FetchDescriptor<SpotCrew>())) ?? [] { crews[crew.id] = crew }
    }

    func crew(in zone: SyncZone) -> SpotCrew? { crews.values.first { $0.zone == zone } }
}

/// Sestavi zaznamy k odeslani z toho, co je ted v telefonu.
@MainActor
private struct RecordBuilder {
    let context: ModelContext?
    private var cache: LocalCache?
    private var photoOwners: [String: Spot]?

    init(context: ModelContext?) {
        self.context = context
    }

    mutating func record(for id: CKRecord.ID) -> CKRecord? {
        guard let context, let (kind, name) = SyncKind.parse(id.recordName) else { return nil }
        if cache == nil { cache = LocalCache(context: context) }
        guard let cache else { return nil }
        let zone = SyncZone(id.zoneID)
        let nickname = CloudSync.shared.nickname
        switch kind {
        case .spot:
            guard let uuid = UUID(uuidString: name), let spot = cache.spots[uuid], spot.zone == zone, !spot.isSample else { return nil }
            let record = RecordArchive.record(type: kind.recordType, id: id, data: spot.recordData)
            spot.syncFields(isPrivate: zone == .main).write(to: record, isPrivate: zone == .main)
            return record
        case .photo:
            if photoOwners == nil {
                var owners: [String: Spot] = [:]
                for spot in cache.spots.values { for photo in spot.photoIDs { owners[photo] = spot } }
                photoOwners = owners
            }
            guard let spot = photoOwners?[name], spot.zone == zone, PhotoStore.exists(name) else { return nil }
            let record = CKRecord(recordType: kind.recordType, recordID: id)
            record["full"] = CKAsset(fileURL: PhotoStore.url(for: name, .full))
            if FileManager.default.fileExists(atPath: PhotoStore.url(for: name, .thumb).path) {
                record["thumb"] = CKAsset(fileURL: PhotoStore.url(for: name, .thumb))
            }
            if VideoRules.isVideo(name) {
                // Video bez souboru (jeste se stahuje) se nenahrava, at se v iCloudu neprepise jen plakatem.
                guard PhotoStore.hasVideo(name) else { return nil }
                record["video"] = CKAsset(fileURL: PhotoStore.videoURL(name))
            }
            record["spotID"] = spot.id.uuidString
            record["addedByID"] = CloudSync.shared.myID
            return record
        case .list:
            guard let uuid = UUID(uuidString: name), let list = cache.lists[uuid], list.zone == zone else { return nil }
            let record = RecordArchive.record(type: kind.recordType, id: id, data: list.recordData)
            record["name"] = list.name
            record["createdAt"] = list.createdAt
            record["ownerNickname"] = list.ownerNickname
            return record
        case .entry:
            let parts = name.split(separator: ".").map(String.init)
            guard parts.count == 2, let listID = UUID(uuidString: parts[0]), let spotID = UUID(uuidString: parts[1]),
                  cache.entries[ListEntry.key(listID: listID, spotID: spotID)]?.zone == zone else { return nil }
            let record = CKRecord(recordType: kind.recordType, recordID: id)
            record["listID"] = listID.uuidString
            record["spotID"] = spotID.uuidString
            return record
        case .rating:
            guard let rating = cache.ratings.values.first(where: { CloudSync.ratingRecordID($0.spotID, $0.authorID) == name && $0.zone == zone }) else { return nil }
            let record = RecordArchive.record(type: kind.recordType, id: id, data: rating.recordData)
            record["spotID"] = rating.spotID.uuidString
            record["authorID"] = rating.authorID
            record["authorName"] = rating.authorName
            record["stars"] = rating.stars
            record["updatedAt"] = rating.updatedAt
            return record
        case .crew:
            guard let uuid = UUID(uuidString: name), let crew = cache.crews[uuid], crew.zone == zone else { return nil }
            let record = RecordArchive.record(type: kind.recordType, id: id, data: crew.recordData)
            record["name"] = crew.name
            record["createdAt"] = crew.createdAt
            record["ownerNickname"] = crew.ownerNickname
            CrewImage.write(crew, to: record)
            return record
        case .profile:
            let profile = CloudSync.shared.profileFields
            guard !profile.isEmpty else { return nil }
            let record = RecordArchive.record(type: kind.recordType, id: id, data: CloudSync.shared.profileRecordData)
            profile.write(to: record)
            return record
        case .knowledge:
            guard let uuid = UUID(uuidString: name), let item = cache.knowledge[uuid], item.zone == zone else { return nil }
            let record = RecordArchive.record(type: kind.recordType, id: id, data: item.recordData)
            item.fields.write(to: record)
            return record
        }
    }
}

// MARK: - Spot <-> hodnoty pro iCloud

extension Spot {
    func syncFields(isPrivate: Bool) -> SpotFields {
        var fields = SpotFields()
        fields.name = name
        fields.typeRaw = typeRaw
        fields.extraTypesRaw = extraTypesRaw
        fields.note = note
        fields.bustRaw = bustRaw
        fields.bestTime = bestTime
        fields.photoIDs = photoIDs
        fields.latitude = latitude
        fields.longitude = longitude
        fields.createdAt = createdAt
        fields.importSource = importSource
        fields.importSourceURL = isPrivate ? importSourceURL : ""
        fields.importedAt = importedAt
        fields.downloadedPhotoURLs = downloadedPhotoURLs
        fields.addedByID = addedByID
        fields.addedByName = addedByName
        fields.status = statusRaw.isEmpty ? nil : statusRaw
        fields.statusAt = statusRaw.isEmpty ? nil : statusAt
        fields.statusBy = statusRaw.isEmpty || statusBy.isEmpty ? nil : statusBy
        fields.publishedAt = publishedAt
        fields.publishedAnonymously = publishedAt != nil && publishedAnonymously ? true : nil
        fields.publishedPhotoIDs = publishedPhotoIDs.isEmpty ? nil : publishedPhotoIDs
        fields.privatePhotoIDs = privatePhotoIDs.isEmpty ? nil : privatePhotoIDs
        fields.rejectedPhotoIDs = rejectedPhotoIDs.isEmpty ? nil : rejectedPhotoIDs
        fields.bestTimeTags = bestTimeTagsRaw.isEmpty ? nil : bestTimeTagsRaw
        fields.parkInfo = parkInfoRaw.isEmpty ? nil : parkInfoRaw
        return fields
    }

    func apply(_ fields: SpotFields, keepImportURL: Bool) {
        name = fields.name
        typeRaw = fields.typeRaw
        extraTypesRaw = fields.extraTypesRaw
        note = fields.note
        bustRaw = fields.bustRaw
        bestTime = fields.bestTime
        photoIDs = fields.photoIDs
        latitude = fields.latitude
        longitude = fields.longitude
        createdAt = fields.createdAt
        importSource = fields.importSource
        if !keepImportURL { importSourceURL = fields.importSourceURL }
        importedAt = fields.importedAt
        downloadedPhotoURLs = fields.downloadedPhotoURLs
        addedByID = fields.addedByID
        addedByName = fields.addedByName
        statusRaw = fields.status ?? ""
        statusAt = fields.statusAt
        statusBy = fields.statusBy ?? ""
        publishedAt = fields.publishedAt
        publishedAnonymously = fields.publishedAnonymously ?? false
        publishedPhotoIDs = fields.publishedPhotoIDs ?? []
        privatePhotoIDs = fields.privatePhotoIDs ?? []
        rejectedPhotoIDs = fields.rejectedPhotoIDs ?? []
        bestTimeTagsRaw = fields.bestTimeTags ?? []
        parkInfoRaw = ParkInfo(raw: fields.parkInfo ?? "").raw
    }
}
