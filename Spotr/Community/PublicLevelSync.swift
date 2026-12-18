import Foundation
import CloudKit
import SwiftData

// Level z verejne databaze a hlasy moderatoru s LVL 21+ (od 2026-12-06).
// Cista pravidla: `PublicLevel.swift` (body, mezipamet), `ReviewQueue.swift` (hlasy, 48 h).
//
// - Level kohokoli: jeho zaznamy ve verejne databazi podle `authorID`, pocita se jen to, co opravdu
//   vytvoril on (`creatorUserRecordID`). Upravena appka si tak level nevymysli a cizi id nepodstrci.
// - Hlas: zaznam `ReviewVote` (`vote.<spot>.<hlasujici>`), vytvorit smi kazdy s iCloudem, menit jen tvurce.
//   Pocita se jen hlas, jehoz tvurce je hlasujici ze jmena a ma overeny LVL 21+.
// - Vysledek si spocita kazdy telefon sam (`ReviewRule.outcome`). Autor po schvaleni hlasy prepise
//   `review` u sveho spotu na "approved" (ostatni pak hlasy nemusi stahovat), po zamitnuti zverejneni zrusi.

/// Novy spot ke schvaleni, jak ho vidi hlasovani: kdo ho poslal a kdy (zaznam vznikl).
struct ReviewSubject: Equatable {
    let spotID: String
    let authorID: String
    let submittedAt: Date
    /// Fotky spotu ve verejne databazi (hlasuje se o kazde zvlast, od verze 1.1).
    var photoIDs: [String] = []
}

/// Stazene hlasy podle id spotu: o celem spotu a o jeho fotkach.
struct FetchedVotes {
    var spots: [String: [ReviewVote]] = [:]
    var photos: [String: [PhotoVote]] = [:]
}

/// Co rozhodly hlasy o spotech, u kterych to autor jeste nezapsal.
struct VoteOutcomes {
    var approved: Set<UUID> = []
    /// Fotky, ktere vetsina nepustila (ostatni je nesmi videt).
    var rejectedPhotos: Set<String> = []
}

/// Spocitany stav hlasovani o spotu (jen overene hlasy).
struct ReviewTally: Equatable {
    var votes: [ReviewVote]
    var result: VoteRule.Result
    /// Platne hlasy o fotkach a fotky, ktere po 48 h neprosly.
    var photoVotes: [PhotoVote] = []
    var rejectedPhotos: [String] = []

    var yes: Int { votes.filter { $0.choice == .yes }.count }
    var no: Int { votes.count - yes }
}

extension Community {
    /// Moje body a level z verejne databaze (0, dokud se nespocitaji).
    var publicPoints: Int {
        #if DEBUG
        if let demoPublicPoints { return demoPublicPoints }
        #endif
        return publicActivity?.points ?? 0
    }

    /// Mam LVL 21+: Moderace se odemkne sama a moje rozhodnuti je hlas.
    var canVote: Bool { ModeratorAccess.canVote(points: publicPoints) }

    /// Vidim Moderaci: role Moderator (7 tuknuti v O appce), nebo LVL 21+.
    var canModerate: Bool { isModerator || canVote }

    // MARK: - Level kohokoli z verejne databaze

    /// Verejne zaznamy jezdce, ktere opravdu vytvoril. Plus pocty pro zebricek (`Contributions`).
    /// `ridersDecide`: u navrhu uprav pocitat i ty, ktere schvalilo hlasovani jezdcu s LVL 21+ (viz `acceptedEdits`).
    func riderRecords(of userID: String, ridersDecide: Bool = true) async throws -> (records: PublicRiderRecords, contributions: Contributions) {
        guard let database, !userID.isEmpty else { return (PublicRiderRecords(), Contributions()) }
        let me = myID
        let byRider = NSPredicate(format: "authorID == %@", userID)
        let mine: (CKRecord) -> Bool = { Self.creatorID($0, me: me) == userID }
        if moderation.isEmpty { await refreshModeration() }

        let spotRecords = try await query(PublicRecord.spot, byRider, desiredKeys: ["type", "photoIDs", "note", "bestTime", "bestTimeTags", "verifiedOnSite", "review"]).filter(mine)
        let photoRecords = try await query(PublicRecord.photo, byRider, desiredKeys: ["spotID"]).filter(mine)
        let knowledgeRecords = try await query(PublicRecord.knowledge, byRider, desiredKeys: ["kind"]).filter(mine)
        let updateRecords = try await query(PublicRecord.update, byRider, desiredKeys: ["spotID"]).filter(mine)
        // Hodnoceni podle autora potrebuje index (`PublicRating.authorID`, od 2026-12-06). Pred nasazenim
        // schematu se hodnoceni nepocitaji, zbytek ano.
        let ratingRecords = ((try? await query(PublicRecord.rating, byRider, desiredKeys: ["spotID", "spotOwnerID"])) ?? []).filter(mine)
        let onMySpots = (try? await query(PublicRecord.rating, NSPredicate(format: "spotOwnerID == %@", userID), desiredKeys: ["spotID", "stars"])) ?? []

        var r = PublicRiderRecords()
        for record in spotRecords {
            guard let id = PublicRecord.spotID(fromName: record.recordID.recordName)?.uuidString else { continue }
            let decision = moderation[id]
            let review = (record["review"] as? String).flatMap(ReviewState.init(rawValue:))
            r.spots.append(PublicRiderRecords.SpotRow(
                id: id, typeRaw: record["type"] as? String ?? "", photoIDs: record["photoIDs"] as? [String] ?? [],
                note: record["note"] as? String ?? "", bestTime: record["bestTime"] as? String ?? "",
                bestTimeTags: record["bestTimeTags"] as? [String] ?? [], verified: (record["verifiedOnSite"] as? Int64 ?? 0) != 0,
                isHidden: decision?.action.removes == true || ReviewRule.isWaiting(review: review, decision: decision)))
        }
        r.photos = photoRecords.compactMap { record in
            guard let spotID = record["spotID"] as? String else { return nil }
            return PublicRiderRecords.PhotoRow(id: String(record.recordID.recordName.dropFirst("photo.".count)), spotID: spotID)
        }
        // Fotky u cizich spotu: schvalena = je v seznamu fotek spotu.
        let mySpotIDs = Set(r.spots.map(\.id))
        let foreign = Set(r.photos.map(\.spotID)).subtracting(mySpotIDs).compactMap(UUID.init(uuidString:))
        let ids = foreign.map { CKRecord.ID(recordName: PublicRecord.spotName($0)) }
        for chunk in stride(from: 0, to: ids.count, by: 100).map({ Array(ids[$0..<min($0 + 100, ids.count)]) }) {
            let results = try await database.records(for: chunk, desiredKeys: ["photoIDs"])
            for (id, result) in results {
                if let record = try? result.get(), let spotID = PublicRecord.spotID(fromName: id.recordName) {
                    r.foreignSpotPhotos[spotID.uuidString] = Set(record["photoIDs"] as? [String] ?? [])
                }
            }
        }
        r.knowledge = knowledgeRecords.filter { record in
            let id = PublicRecord.knowledgeID(fromName: record.recordID.recordName)?.uuidString ?? ""
            return moderation[id]?.action.hides != true
        }.count
        r.statusSpots = Set(updateRecords.compactMap { $0["spotID"] as? String })
        r.ratedSpots = Set(ratingRecords.compactMap { record in
            (record["spotOwnerID"] as? String) == userID ? nil : record["spotID"] as? String
        })
        for record in onMySpots where Self.creatorID(record, me: me) != userID {
            guard let spotID = record["spotID"] as? String else { continue }
            r.ratingsOnMySpots[spotID, default: []].append(Int(record["stars"] as? Int64 ?? 0))
        }
        // Prijate navrhy uprav ciziho spotu (od verze 1.2, 2 body, strop 100).
        r.acceptedEdits = await acceptedEdits(of: userID, ridersDecide: ridersDecide)

        // Pocty pro zebricek a odznaky (jako drive): spoty bez parku, popisy, schvalene fotky, updaty.
        var counts = Contributions()
        let visibleStreet = r.spots.filter { !$0.isHidden && !(SpotType(rawValue: $0.typeRaw)?.isPark ?? false) }
        counts.spots = visibleStreet.count
        counts.notes = visibleStreet.filter { Contributions.countsAsNote($0.note) }.count
        let spotPhotos = Dictionary(uniqueKeysWithValues: r.spots.map { ($0.id, Set($0.photoIDs)) }).merging(r.foreignSpotPhotos) { a, _ in a }
        counts.photos = r.photos.filter { spotPhotos[$0.spotID]?.contains($0.id) ?? false }.count
        counts.updates = updateRecords.count
        return (r, counts)
    }

    /// Overene body jezdce z verejne databaze (z mezipameti, kdyz jsou cerstve). Nil = nejde zjistit (bez site).
    /// `full` = false: bez navrhu uprav schvalenych hlasovanim jezdcu (overovani hlasujicich uvnitr `riderRecords`,
    /// at se nezacykli), takovy vysledek se do mezipameti neuklada (muze byt o par bodu nizsi).
    func verifiedPoints(of userID: String, full: Bool = true) async -> Int? {
        #if DEBUG
        if let demo = demoVoterPoints[userID] { return demo }
        #endif
        if userID == myID, let publicActivity { return publicActivity.points }
        if let cached = levelCache.points(of: userID) { return cached }
        do {
            let points = PublicActivity.make(try await riderRecords(of: userID, ridersDecide: full).records).points
            guard full else { return points }
            levelCache.store(points, for: userID)
            saveLevelCache()
            return points
        } catch {
            print("Level check failed for \(userID): \(error)")
            return nil
        }
    }

    /// Kdo z hlasujicich ma overeny LVL 21+ (`full` viz `verifiedPoints`).
    func verifiedVoters(_ ids: Set<String>, full: Bool = true) async -> Set<String> {
        var allowed = Set<String>()
        for id in ids.sorted() {
            if let points = await verifiedPoints(of: id, full: full), ModeratorAccess.canVote(points: points) { allowed.insert(id) }
        }
        return allowed
    }

    // MARK: - Hlasy

    /// Vsechny hlasy u spotu i u jeho fotek (jen ty, ktere opravdu vytvoril hlasujici ze jmena zaznamu).
    func fetchVotes(spotIDs: [String]) async -> FetchedVotes {
        #if DEBUG
        if demoReviewCards != nil {
            return FetchedVotes(spots: demoVotes.filter { spotIDs.contains($0.key) }, photos: demoPhotoVotes.filter { spotIDs.contains($0.key) })
        }
        #endif
        guard database != nil, !spotIDs.isEmpty else { return FetchedVotes() }
        let me = myID
        var result = FetchedVotes()
        for start in stride(from: 0, to: spotIDs.count, by: 50) {
            let chunk = Array(spotIDs[start..<min(start + 50, spotIDs.count)])
            do {
                let records = try await query(PublicRecord.vote, NSPredicate(format: "spotID IN %@", chunk), desiredKeys: ["spotID", "choice", "reason"])
                for record in records {
                    guard let choice = VoteChoice(rawValue: record["choice"] as? String ?? "") else { continue }
                    let recordName = record.recordID.recordName, creator = Self.creatorID(record, me: me)
                    let date = record.modificationDate ?? record.creationDate ?? Date()
                    let spotID = record["spotID"] as? String ?? ""
                    if let photo = PhotoVote.parse(recordName: recordName, spotID: spotID) {
                        // Hlas o jedne fotce (od verze 1.1).
                        guard creator == photo.voterID else { continue }
                        result.photos[spotID, default: []].append(PhotoVote(photoID: photo.photoID, voterID: photo.voterID, choice: choice, date: date))
                    } else if let name = ReviewVote.parse(recordName: recordName), creator == name.voterID {
                        result.spots[name.spotID, default: []].append(
                            ReviewVote(voterID: name.voterID, choice: choice, reason: ReportReason(rawValue: record["reason"] as? String ?? ""), date: date))
                    }
                }
            } catch {
                // Pred nasazenim schematu (typ ReviewVote) nebo bez site: zadne hlasy.
                print("Votes fetch failed: \(error)")
            }
        }
        return result
    }

    /// Stav hlasovani o spotech: jen hlasy od poslani ke schvaleni a od jezdcu s overenym LVL 21+.
    func tallies(_ subjects: [ReviewSubject], now: Date = Date()) async -> [String: ReviewTally] {
        let fetched = await fetchVotes(spotIDs: subjects.map(\.spotID))
        let voters = Set(fetched.spots.values.flatMap { $0.map(\.voterID) })
        let allowed = await verifiedVoters(voters)
        var result: [String: ReviewTally] = [:]
        for subject in subjects {
            let valid = VoteRule.valid(fetched.spots[subject.spotID] ?? [], submittedAt: subject.submittedAt, authorID: subject.authorID, allowed: allowed)
            let photoVotes = PhotoVoteRule.valid(fetched.photos[subject.spotID] ?? [], votes: valid, submittedAt: subject.submittedAt)
            // Fotky, ktere uz zamitl moderator, se do hlasovani nepocitaji.
            let photos = subject.photoIDs.filter { moderation[$0]?.action.hides != true }
            let outcome = PhotoVoteRule.outcome(VoteRule.result(valid, submittedAt: subject.submittedAt, now: now),
                                                photoIDs: photos, votes: valid, photoVotes: photoVotes)
            result[subject.spotID] = ReviewTally(votes: valid, result: outcome.result, photoVotes: photoVotes, rejectedPhotos: outcome.rejected)
        }
        return result
    }

    /// Muj hlas (jezdec s LVL 21+). Jeden na spot, dalsi ho prepise. U spotu s vic fotkami napred hlasy
    /// o fotkach a az po nich hlas o spotu: kdyz se nektery neulozi, hlas o spotu nevznikne a karta prijde znovu.
    func vote(_ card: ModCard, _ verdict: ModVerdict) async -> Bool {
        let choice: VoteChoice
        var reason: ReportReason?
        switch verdict {
        case .approve: choice = .yes
        case .reject(let why): choice = .no; reason = why
        }
        let photoChoices = card.photoReview.photoIDs.compactMap { id in card.photoReview.decisions[id].map { (id: id, choice: $0 ? VoteChoice.yes : .no) } }
        #if DEBUG
        if demoReviewCards != nil {
            let me = myID.isEmpty ? "_demoMe" : myID
            demoPhotoVotes[card.spotID, default: []] += photoChoices.map { PhotoVote(photoID: $0.id, voterID: me, choice: $0.choice, date: Date()) }
            demoVotes[card.spotID, default: []].append(ReviewVote(voterID: myID.isEmpty ? "_demoMe" : myID, choice: choice, reason: reason, date: Date()))
            return true
        }
        #endif
        guard let database, !myID.isEmpty, canVote else { return false }
        if !photoChoices.isEmpty {
            let records = photoChoices.map { photo in
                let record = CKRecord(recordType: PublicRecord.vote, recordID: CKRecord.ID(recordName: PhotoVote.recordName(photoID: photo.id, voterID: myID)))
                record["spotID"] = card.spotID
                record["voterID"] = myID
                record["choice"] = photo.choice.rawValue
                record["reason"] = ""
                record["votedAt"] = Date()
                return record
            }
            do {
                let (results, _) = try await database.modifyRecords(saving: records, deleting: [], savePolicy: .changedKeys)
                for (_, result) in results { _ = try result.get() }
            } catch {
                print("Photo votes failed: \(error)")
                return false
            }
        }
        let record = CKRecord(recordType: PublicRecord.vote, recordID: CKRecord.ID(recordName: ReviewVote.recordName(spotID: card.spotID, voterID: myID)))
        record["spotID"] = card.spotID
        record["voterID"] = myID
        record["choice"] = choice.rawValue
        record["reason"] = reason?.rawValue ?? ""
        record["votedAt"] = Date()
        do {
            try await save(record)
            return true
        } catch {
            print("Vote failed: \(error)")
            return false
        }
    }

    // MARK: - Moje cekajici spoty

    /// Hlasy o mych cekajicich spotech (po 48 h): schvaleno = `review` u spotu prepisu na "approved",
    /// zamitnuto = zverejneni se zrusi a prijde upozorneni s duvodem. Role Moderator resi `applyMyReviews`.
    func refreshMyReviews() async {
        guard let context else { return }
        let waiting = ((try? context.fetch(FetchDescriptor<Spot>())) ?? [])
            .filter { $0.isPublished && $0.reviewRaw == ReviewState.pending.rawValue && !$0.isCommunity }
        guard !waiting.isEmpty else { return }
        let me = myID
        var subjects: [ReviewSubject] = []
        var names: [String: String] = [:]
        for spot in waiting {
            // Kdy zaznam ve verejne databazi vznikl (pri nahrani), jinak cas zverejneni.
            subjects.append(ReviewSubject(spotID: spot.id.uuidString, authorID: me, submittedAt: spot.publishedAt ?? Date(), photoIDs: spot.publishedPhotoIDs))
            names[spot.id.uuidString] = spot.name
        }
        if let database {
            let ids = waiting.map { CKRecord.ID(recordName: PublicRecord.spotName($0.id)) }
            if let results = try? await database.records(for: ids, desiredKeys: ["review"]) {
                subjects = subjects.map { subject in
                    let id = CKRecord.ID(recordName: "spot.\(subject.spotID)")
                    guard let created = (try? results[id]?.get())?.creationDate else { return subject }
                    return ReviewSubject(spotID: subject.spotID, authorID: subject.authorID, submittedAt: created, photoIDs: subject.photoIDs)
                }
            }
        }
        let tallies = await tallies(subjects)
        var alerts: [SpotrAlert] = []
        for subject in subjects {
            guard let uuid = UUID(uuidString: subject.spotID), let spot = context.liveSpot(uuid),
                  spot.isPublished, spot.reviewRaw == ReviewState.pending.rawValue,
                  ReviewRule.outcome(decision: moderation[subject.spotID], submittedAt: spot.publishedAt) == .waiting,
                  let tally = tallies[subject.spotID] else { continue }
            let decidedAt = VoteRule.reminderDate(submittedAt: subject.submittedAt, round: 1)
            switch tally.result {
            case .approved:
                spot.reviewRaw = ReviewState.approved.rawValue
                if !tally.rejectedPhotos.isEmpty {
                    rememberRejectedPhotos(tally.rejectedPhotos, of: spot)
                    alerts.append(.photosRejected(spotID: uuid, title: names[subject.spotID] ?? "", count: tally.rejectedPhotos.count, date: decidedAt))
                }
                alerts.append(.spotApproved(spotID: uuid, title: names[subject.spotID] ?? "", date: decidedAt, byVotes: true))
            case .rejected(let reason):
                rememberVoteRejection(ModerationDecision(action: .reject, date: decidedAt, reason: reason), for: subject.spotID)
                alerts.append(.spotRejected(spotID: uuid, title: names[subject.spotID] ?? "", reason: reason, date: decidedAt, byVotes: true))
                rememberRejectedPhotos(tally.rejectedPhotos, of: spot)
                unpublish(spot)
            case .open, .tie, .nobody:
                continue
            }
        }
        try? context.save()
        if !alerts.isEmpty { AlertCenter.shared.addLocal(alerts) }
    }

    /// Co rozhodly hlasy u spotu z dlazdic, dokud to autor nezapise:
    /// - cekajici spoty, ktere hlasy uz schvalily (autor jeste neprepsal `review`),
    /// - fotky, ktere vetsina nepustila. I u schvaleneho spotu: autor se starsi verzi appky o hlasech o fotkach
    ///   nevi a nechal by je verejne. Rozhodnuti role Moderator ma prednost, tam se hlasy nepocitaji.
    /// Jen spoty starsi nez 48 h, mladsi hlasy rozhodnout nemuzou.
    func voteOutcomes(_ records: [CKRecord], now: Date = Date()) async -> VoteOutcomes {
        let me = myID
        var waiting = Set<String>()
        let subjects: [ReviewSubject] = records.compactMap { record in
            guard let id = PublicRecord.spotID(fromName: record.recordID.recordName)?.uuidString,
                  let created = record.creationDate, now.timeIntervalSince(created) >= VoteRule.window else { return nil }
            let photos = record["photoIDs"] as? [String] ?? []
            switch (record["review"] as? String).flatMap(ReviewState.init(rawValue:)) {
            case .pending:
                guard ReviewRule.isWaiting(review: .pending, decision: moderation[id]) else { return nil }
                waiting.insert(id)
            case .approved:
                guard moderation[id] == nil, photos.count > 1, now.timeIntervalSince(created) < Self.photoVotesChecked else { return nil }
            default:
                return nil
            }
            return ReviewSubject(spotID: id, authorID: Self.creatorID(record, me: me), submittedAt: created, photoIDs: photos)
        }
        guard !subjects.isEmpty else { return VoteOutcomes() }
        let tallies = await tallies(subjects, now: now)
        var outcomes = VoteOutcomes()
        for subject in subjects {
            guard let tally = tallies[subject.spotID] else { continue }
            outcomes.rejectedPhotos.formUnion(tally.rejectedPhotos)
            if tally.result == .approved, waiting.contains(subject.spotID), let id = UUID(uuidString: subject.spotID) { outcomes.approved.insert(id) }
        }
        return outcomes
    }

    /// Jak dlouho po poslani se u spotu schvaleneho hlasy jeste kontroluji hlasy o fotkach (pojistka proti
    /// autorovi se starsi verzi appky). Dele ne, at se s kazdou dlazdici nestahuji hlasy vsech starych spotu.
    private static var photoVotesChecked: TimeInterval { 60 * 86_400 }
}
