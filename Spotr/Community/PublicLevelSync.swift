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
}

/// Spocitany stav hlasovani o spotu (jen overene hlasy).
struct ReviewTally: Equatable {
    var votes: [ReviewVote]
    var result: VoteRule.Result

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

    /// Mam LVL 21+: Moderace se odemkne sama a muj swipe je hlas.
    var canVote: Bool { ModeratorAccess.canVote(points: publicPoints) }

    /// Vidim Moderaci: role Moderator (7 tuknuti v O appce), nebo LVL 21+.
    var canModerate: Bool { isModerator || canVote }

    // MARK: - Level kohokoli z verejne databaze

    /// Verejne zaznamy jezdce, ktere opravdu vytvoril. Plus pocty pro zebricek (`Contributions`).
    func riderRecords(of userID: String) async throws -> (records: PublicRiderRecords, contributions: Contributions) {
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
    func verifiedPoints(of userID: String) async -> Int? {
        #if DEBUG
        if let demo = demoVoterPoints[userID] { return demo }
        #endif
        if userID == myID, let publicActivity { return publicActivity.points }
        if let cached = levelCache.points(of: userID) { return cached }
        do {
            let points = PublicActivity.make(try await riderRecords(of: userID).records).points
            levelCache.store(points, for: userID)
            saveLevelCache()
            return points
        } catch {
            print("Level check failed for \(userID): \(error)")
            return nil
        }
    }

    /// Kdo z hlasujicich ma overeny LVL 21+.
    func verifiedVoters(_ ids: Set<String>) async -> Set<String> {
        var allowed = Set<String>()
        for id in ids.sorted() {
            if let points = await verifiedPoints(of: id), ModeratorAccess.canVote(points: points) { allowed.insert(id) }
        }
        return allowed
    }

    // MARK: - Hlasy

    /// Vsechny hlasy u spotu (jen ty, ktere opravdu vytvoril hlasujici ze jmena zaznamu).
    func fetchVotes(spotIDs: [String]) async -> [String: [ReviewVote]] {
        #if DEBUG
        if demoReviewCards != nil { return demoVotes.filter { spotIDs.contains($0.key) } }
        #endif
        guard database != nil, !spotIDs.isEmpty else { return [:] }
        let me = myID
        var result: [String: [ReviewVote]] = [:]
        for start in stride(from: 0, to: spotIDs.count, by: 50) {
            let chunk = Array(spotIDs[start..<min(start + 50, spotIDs.count)])
            do {
                let records = try await query(PublicRecord.vote, NSPredicate(format: "spotID IN %@", chunk), desiredKeys: ["spotID", "choice", "reason"])
                for record in records {
                    guard let name = ReviewVote.parse(recordName: record.recordID.recordName),
                          Self.creatorID(record, me: me) == name.voterID,
                          let choice = VoteChoice(rawValue: record["choice"] as? String ?? "") else { continue }
                    let vote = ReviewVote(voterID: name.voterID, choice: choice, reason: ReportReason(rawValue: record["reason"] as? String ?? ""),
                                          date: record.modificationDate ?? record.creationDate ?? Date())
                    result[name.spotID, default: []].append(vote)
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
        let votes = await fetchVotes(spotIDs: subjects.map(\.spotID))
        let voters = Set(votes.values.flatMap { $0.map(\.voterID) })
        let allowed = await verifiedVoters(voters)
        var result: [String: ReviewTally] = [:]
        for subject in subjects {
            let valid = VoteRule.valid(votes[subject.spotID] ?? [], submittedAt: subject.submittedAt, authorID: subject.authorID, allowed: allowed)
            result[subject.spotID] = ReviewTally(votes: valid, result: VoteRule.result(valid, submittedAt: subject.submittedAt, now: now))
        }
        return result
    }

    /// Muj hlas (swipe jezdce s LVL 21+). Jeden na spot, dalsi swipe ho prepise.
    func vote(_ card: ModCard, _ verdict: ModVerdict) async -> Bool {
        let choice: VoteChoice
        var reason: ReportReason?
        switch verdict {
        case .approve: choice = .yes
        case .reject(let why): choice = .no; reason = why
        }
        #if DEBUG
        if demoReviewCards != nil {
            demoVotes[card.spotID, default: []].append(ReviewVote(voterID: myID.isEmpty ? "_demoMe" : myID, choice: choice, reason: reason, date: Date()))
            return true
        }
        #endif
        guard database != nil, !myID.isEmpty, canVote else { return false }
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
            subjects.append(ReviewSubject(spotID: spot.id.uuidString, authorID: me, submittedAt: spot.publishedAt ?? Date()))
            names[spot.id.uuidString] = spot.name
        }
        if let database {
            let ids = waiting.map { CKRecord.ID(recordName: PublicRecord.spotName($0.id)) }
            if let results = try? await database.records(for: ids, desiredKeys: ["review"]) {
                subjects = subjects.map { subject in
                    let id = CKRecord.ID(recordName: "spot.\(subject.spotID)")
                    guard let created = (try? results[id]?.get())?.creationDate else { return subject }
                    return ReviewSubject(spotID: subject.spotID, authorID: subject.authorID, submittedAt: created)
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
                alerts.append(.spotApproved(spotID: uuid, title: names[subject.spotID] ?? "", date: decidedAt, byVotes: true))
            case .rejected(let reason):
                rememberVoteRejection(ModerationDecision(action: .reject, date: decidedAt, reason: reason), for: subject.spotID)
                alerts.append(.spotRejected(spotID: uuid, title: names[subject.spotID] ?? "", reason: reason, date: decidedAt, byVotes: true))
                unpublish(spot)
            case .open, .tie, .nobody:
                continue
            }
        }
        try? context.save()
        if !alerts.isEmpty { AlertCenter.shared.addLocal(alerts) }
    }

    /// Spoty z dlazdic, ktere cekaji na schvaleni a hlasy je uz schvalily (autor jeste neprepsal `review`).
    /// Jen spoty starsi nez 48 h, mladsi hlasy rozhodnout nemuzou.
    func approvedByVotes(_ records: [CKRecord], now: Date = Date()) async -> Set<UUID> {
        let me = myID
        let subjects: [ReviewSubject] = records.compactMap { record in
            guard let id = PublicRecord.spotID(fromName: record.recordID.recordName),
                  (record["review"] as? String) == ReviewState.pending.rawValue,
                  let created = record.creationDate, now.timeIntervalSince(created) >= VoteRule.window,
                  ReviewRule.isWaiting(review: .pending, decision: moderation[id.uuidString]) else { return nil }
            return ReviewSubject(spotID: id.uuidString, authorID: Self.creatorID(record, me: me), submittedAt: created)
        }
        guard !subjects.isEmpty else { return [] }
        let tallies = await tallies(subjects, now: now)
        return Set(subjects.compactMap { tallies[$0.spotID]?.result == .approved ? UUID(uuidString: $0.spotID) : nil })
    }
}
