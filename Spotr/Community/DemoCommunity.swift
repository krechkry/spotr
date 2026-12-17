#if DEBUG
import UIKit
import SwiftData

/// Jen pro zkouseni v simulatoru (`-demoCommunity`): verejne spoty od "ostatnich" (stav, hodnoceni,
/// Novy a Top), jeden muj zverejneny spot a fotka ke schvaleni. Nic se nenahrava, je to jen mezipamet.
@MainActor
enum DemoCommunity {
    static func make(in context: ModelContext) {
        let existing = (try? context.fetchCount(FetchDescriptor<Spot>(predicate: #Predicate { $0.isCommunity }))) ?? 0
        let now = Date()
        let day: TimeInterval = 86_400
        guard existing == 0 else {
            // Data uz jsou z minula, jen znovu body a level (nejsou v databazi).
            addKnowledge(in: context, now: now)
            foreignTexts(in: context)
            setDemoStats(pending: [], now: now, context: context)
            return
        }
        let demo: [(String, SpotType, Double, Double, String, String, TimeInterval, SpotStatus?, [Int])] = [
            ("Letná handrail", .railDown, 50.0985, 14.4230, "Kuba", "Long kinked rail by the stairs, smooth run up. Security comes at night.", 3, .standing, [5, 5, 4]),
            ("Stalin ledges", .boxFlat, 50.0960, 14.4170, "Ema", "Marble ledges under the monument, waxed most days.", 40, .standing, [5, 4, 5, 5]),
            ("Karlín bank", .bank, 50.0925, 14.4500, "", "Smooth bank to wall.", 5, nil, [4]),
            ("Old gap Holešovice", .gap, 50.1010, 14.4300, "Petr", "", 90, .demolished, []),
            ("Vinohrady hubba", .boxDown, 50.0765, 14.4390, "Kuba", "Hubba next to the school, only weekends.", 60, .skatestopped, [3, 4]),
            ("Smíchov wallride", .wallride, 50.0705, 14.4050, "Ema", "Brick wall, quick spot.", 20, nil, []),
        ]
        for (index, item) in demo.enumerated() {
            let spot = Spot(name: item.0, type: item.1, note: item.5, latitude: item.2, longitude: item.3)
            spot.isCommunity = true
            spot.zone = .community
            spot.addedByID = "_demoRider\(index % 3)"
            spot.addedByName = item.4
            spot.publishedAnonymously = item.4.isEmpty
            spot.publishedAt = now.addingTimeInterval(-item.6 * day)
            spot.createdAt = spot.publishedAt ?? now
            spot.geohash = Geohash.encode(latitude: item.2, longitude: item.3)
            if let status = item.7 {
                spot.status = status
                spot.statusAt = now.addingTimeInterval(-2 * day)
                spot.statusBy = "Petr"
            }
            if index < 2, let photo = makePhoto(hue: CGFloat(index) * 0.3) { spot.photoIDs = [photo] }
            context.insert(spot)
            for (n, stars) in item.8.enumerated() {
                context.insert(SpotRating(spotID: spot.id, authorID: "_demoRater\(n)", authorName: ["Kuba", "Ema", "Petr", "Lucka"][n % 4], stars: stars, zone: .community))
            }
        }

        // Muj spot zverejneny a fotka od nekoho jineho ke schvaleni.
        let mine = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter { !$0.isCommunity && !$0.isSample }
        var pending: [PendingPhoto] = []
        if let spot = mine.first ?? ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).first(where: { !$0.isCommunity }) {
            spot.isSample = false
            spot.publishedAt = now.addingTimeInterval(-day)
            // `-demoPublicCopy`: fotky spotu jako ve verejne databazi. Vision v simulatoru nefunguje,
            // rozmaze se pevny ctverec uprostred (na kartem musi byt videt, original zustava).
            if ProcessInfo.processInfo.arguments.contains("-demoPublicCopy") {
                if spot.photoIDs.isEmpty, let photo = makePhoto(hue: 0.08) { spot.photoIDs = [photo] }
                spot.publishedPhotoIDs = spot.photoIDs
                for id in spot.photoIDs {
                    _ = PhotoStore.makePublicCopy(id, debugRegions: [CGRect(x: 0.3, y: 0.3, width: 0.4, height: 0.4)])
                }
            }
            if let photo = makePhoto(hue: 0.55) {
                pending.append(PendingPhoto(id: photo, spotID: spot.id, authorID: "_demoRider1", authorName: "Ema", date: now))
            }
        }
        try? context.save()
        addKnowledge(in: context, now: now)
        foreignTexts(in: context)
        setDemoStats(pending: pending, now: now, context: context)
    }

    /// `-demoForeign`: cizi spoty a zapis v jinych jazycich, at jde zkouset preklad (`SpotTranslation`).
    /// Letna cesky, Stalin ledges spanelsky (i jeden zapis), Vinohrady nemecky.
    private static func foreignTexts(in context: ModelContext) {
        guard ProcessInfo.processInfo.arguments.contains("-demoForeign") else { return }
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        let notes = [
            "Letná handrail": "Dlouhé zalomené zábradlí u schodů, hladký rozjezd. Večer chodí ochranka.",
            "Stalin ledges": "Bordillos de mármol bajo el monumento, casi siempre encerados por la tarde.",
            "Vinohrady hubba": "Hubba neben der Schule, nur am Wochenende. Der Hausmeister ist ziemlich streng.",
        ]
        for spot in all where spot.isCommunity {
            if let note = notes[spot.name] { spot.note = note }
        }
        let knowledge = (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []
        if let ledges = all.first(where: { $0.name == "Stalin ledges" }),
           let item = knowledge.first(where: { $0.spotID == ledges.id && $0.zone == .community }) {
            item.title = "Bri flip a crooks por todo el bordillo largo"
        }
        try? context.save()
    }

    /// Verejne ABD a video party od ostatnich (u ciziho spotu a u mojeho zverejneneho), at jde zkusit
    /// Nahlasit, Odstranit z mojeho spotu a pridat vlastni zapis k cizimu spotu.
    private static func addKnowledge(in context: ModelContext, now: Date) {
        let all = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        let knowledge = (try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []
        guard !knowledge.contains(where: { $0.zone == .community }) else { return }
        func add(_ spot: Spot?, _ kind: KnowledgeKind, _ sport: Sport, _ title: String, rider: String = "", when: String = "", url: String = "", seconds: Int = 0, by author: String, _ name: String, daysAgo: Double) {
            guard let spot else { return }
            let item = SpotKnowledge(spotID: spot.id, kind: kind, sport: sport, zone: .community)
            item.title = title
            item.rider = rider
            item.when = when
            item.url = url
            item.seconds = seconds
            item.authorID = author
            item.authorName = name
            item.isAnonymous = name.isEmpty
            item.createdAt = now.addingTimeInterval(-daysAgo * 86_400)
            context.insert(item)
        }
        let rail = all.first { $0.name == "Letná handrail" }
        add(rail, .abd, .bmx, "Double peg to 180 out", rider: "Tomáš", when: "2021", by: "_demoRider0", "Kuba", daysAgo: 12)
        add(rail, .abd, .skate, "Boardslide down", rider: "Lucka", when: "2019", by: "_demoRider1", "Ema", daysAgo: 30)
        add(rail, .video, .bmx, "Prague street edit", url: "https://www.youtube.com/watch?v=dQw4w9WgXcQ", seconds: 83, by: "_demoRider2", "", daysAgo: 4)
        add(all.first { $0.name == "Stalin ledges" }, .abd, .scoot, "Bri flip to crooks", rider: "Honza", when: "2023", by: "_demoRider1", "Ema", daysAgo: 8)
        if let mine = all.first(where: { $0.isPublished }) {
            add(mine, .abd, .bmx, "Ice to barspin", rider: "Petr", when: "2024", by: "_demoRider2", "Petr", daysAgo: 1)
        }
        try? context.save()
    }

    /// Ukazkove body (pocty pro odznaky Na mape a Hlaseni) a nahlaseni s duvody pro Moderaci.
    private static func setDemoStats(pending: [PendingPhoto], now: Date, context: ModelContext) {
        let community = ((try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.isCommunity }))) ?? [])
        func spot(_ name: String) -> Spot? { community.first { $0.name == name } }
        var groups: [ReportGroup] = []
        var reports: [String: [String: Date]] = [:]
        func add(_ spot: Spot?, kind: String = "spot", target: String? = nil, _ entries: [(ReportReason, String)]) {
            guard let spot else { return }
            let id = target ?? spot.id.uuidString
            let list = entries.enumerated().map { n, entry in
                ReportGroup.Entry(reporterID: "_demoReporter\(n)", reason: entry.0, note: entry.1, date: now.addingTimeInterval(-Double(n + 1) * 3600))
            }
            groups.append(ReportGroup(targetID: id, kind: kind, spotID: spot.id.uuidString, targetUserID: spot.addedByID, reports: list))
            reports[id] = Dictionary(list.map { ($0.reporterID, $0.date) }, uniquingKeysWith: { a, _ in a })
        }
        // 3 nahlaseni = skryto vsem a ceka na moderatora.
        add(spot("Smíchov wallride"), [(.notASpot, ""), (.duplicate, ""), (.other, "It's a parking garage wall, security kicks you out")])
        // Jen jedno nahlaseni: vidi ho dal vsichni.
        add(spot("Vinohrady hubba"), [(.privateProperty, "")])
        // Nahlaseny zapis street knowledge.
        if let wall = spot("Letná handrail") {
            let item = ((try? context.fetch(FetchDescriptor<SpotKnowledge>())) ?? []).first { $0.spotID == wall.id && $0.zone == .community }
            if let item { add(wall, kind: "knowledge", target: item.id.uuidString, [(.spam, ""), (.other, "Wrong rider, that was someone else")]) }
        }
        // Body jen z verejne databaze (od 2026-12-06): 273 bodu = LVL 7.
        let activity = PublicActivity(spots: 12, parks: 1, completeSpots: 5, verifiedSpots: 3, topSpots: 1, guestPhotos: 4,
                                      knowledge: 6, ratings: 9, statusSpots: 4)
        Community.shared.setDemo(pending: pending, reports: reports, contributions: Contributions(spots: 12, photos: 23, notes: 7, updates: 4),
                                 activity: activity, groups: groups)
        let args = ProcessInfo.processInfo.arguments
        Community.shared.demoReviewCards = reviewCards(now: now, votes: args.contains("-demoVotes"))
        // S `-demoVideos` ma prvni novy spot jako druhou polozku video (od druheho spusteni, video Letne uz je vyrobene).
        if args.contains("-demoVideos"), let video = spot("Letná handrail")?.photoIDs.first(where: VideoRules.isVideo) {
            Community.shared.demoReviewCards?[0].photoIDs.insert(video, at: 1)
        }
        // `-demoModerator`: mam LVL 21 z verejnych bodu, Moderace se odemkne sama (hlasovani). `-roleModerator`: role Moderator.
        if args.contains("-demoModerator") { Community.shared.demoPublicPoints = ModeratorAccess.minPoints + 40 }
        if args.contains("-roleModerator") { Community.shared.isModerator = true }
        if args.contains("-noRoleModerator") { Community.shared.isModerator = false }
        if args.contains("-demoVotes") { demoVotes(now: now) }
        // `-demoPhotoCheck` (od verze 1.2): fotka, u ktere jezdec prebil filtr, ve fronte moderatora (s `-roleModerator`).
        if args.contains("-demoPhotoCheck"), let wall = spot("Letná handrail"), let photo = demoCheckPhoto() {
            Community.shared.demoPhotoChecks = [
                ModCard(id: photo, source: .photoCheck, spotID: wall.id.uuidString, targetUserID: "_demoRider7",
                        name: wall.name, typeRaw: wall.typeRaw, note: wall.note, authorName: wall.addedByName,
                        photoIDs: [photo], date: now.addingTimeInterval(-15 * 60), filterReason: .home),
            ]
        }
        // `-demoUpload [pocet]`: predstirane hromadne nahravani, body a zebricek pribyvaji samy.
        if let index = args.firstIndex(of: "-demoUpload") {
            let count = args.indices.contains(index + 1) ? Int(args[index + 1]) ?? 30 : 30
            Community.shared.startDemoUpload(count: count)
        }
        let mine = ((try? context.fetch(FetchDescriptor<Spot>())) ?? []).filter { !$0.isCommunity }.sorted { $0.name < $1.name }
        // `-demoWaiting`: muj zverejneny spot ceka na schvaleni (stitek na karte).
        if args.contains("-demoWaiting"), let spot = mine.first(where: \.isPublished) {
            spot.reviewRaw = ReviewState.pending.rawValue
            try? context.save()
        }
        // `-demoRejectedPhoto`: u mojeho zverejneneho spotu neprosla jedna fotka (stitek na karte, upozorneni).
        if args.contains("-demoRejectedPhoto"), let spot = mine.first(where: \.isPublished) {
            while spot.photoIDs.count < 2, let photo = makePhoto(hue: 0.3 + 0.3 * CGFloat(spot.photoIDs.count)) { spot.photoIDs.append(photo) }
            let photo = spot.photoIDs[0] // titulni, at je stitek na karte hned videt
            Community.shared.remember(ModerationDecision(action: .reject, date: now), for: photo)
            Community.shared.applyMyReviews()
            try? context.save()
        }
        // `-demoRejected`: muj soukromy spot moderator neschvalil (duvod na karte).
        if args.contains("-demoRejected"), let spot = mine.first(where: { !$0.isPublished }) {
            Community.shared.remember(ModerationDecision(action: .reject, date: now, reason: .notASpot), for: spot.id.uuidString)
        }
        BadgeTracker.shared.scheduleRefresh()
    }

    /// `-demoVotes`: hlasy jezdcu u ukazkovych spotu. Zizkov ma ano od jezdce s LVL 22 (pocita se),
    /// Florenc ne od jezdce s LVL 3 (nepocita se) a je starsi nez 48 h bez platneho hlasu (pripominka).
    private static func demoVotes(now: Date) {
        let community = Community.shared
        community.demoVoterPoints = ["_demoVoterHigh": RiderLevel.threshold(22) + 10, "_demoVoterLow": RiderLevel.threshold(3)]
        // O druhe fotce Zizkova hlasoval ne, o zbytku ano (na fotce jsou videt hlasy).
        if let photos = community.demoReviewCards?.first?.photoIDs, photos.count > 1 {
            community.demoPhotoVotes = ["11111111-0000-0000-0000-00000000000A": photos.enumerated().map { index, id in
                PhotoVote(photoID: id, voterID: "_demoVoterHigh", choice: index == 1 ? .no : .yes, date: now.addingTimeInterval(-20 * 60))
            }]
        }
        community.demoVotes = [
            "11111111-0000-0000-0000-00000000000A": [ReviewVote(voterID: "_demoVoterHigh", choice: .yes, date: now.addingTimeInterval(-20 * 60))],
            "11111111-0000-0000-0000-00000000000C": [ReviewVote(voterID: "_demoVoterLow", choice: .no, reason: .notASpot, date: now.addingTimeInterval(-3600))],
        ]
    }

    /// Nove spoty od ostatnich, ktere cekaji na schvaleni (obrazovka moderace). Fotky se vyrobi jednou.
    /// S `votes` je Florenc ledges poslany pred 50 h (48 h vyprselo, nikdo platne nehlasoval).
    private static func reviewCards(now: Date, votes: Bool = false) -> [ModCard] {
        let key = "demo.reviewPhotos"
        var photos = UserDefaults.standard.stringArray(forKey: key) ?? []
        if photos.count != 5 || !photos.allSatisfy(PhotoStore.exists) {
            photos = [0.02, 0.62, 0.7, 0.8, 0.12].compactMap { makePhoto(hue: $0) }
            UserDefaults.standard.set(photos, forKey: key)
        }
        guard photos.count == 5 else { return [] }
        return [
            ModCard(id: "11111111-0000-0000-0000-00000000000A", source: .newSpot, spotID: "11111111-0000-0000-0000-00000000000A", targetUserID: "_demoRider4",
                    name: "Žižkov double set", typeRaw: SpotType.railDown.rawValue,
                    note: "Two flights with a kinked rail in the middle. Smooth ground, cops sometimes after 8 pm.",
                    authorName: "Lucka", photoIDs: [photos[0], photos[1], photos[2]], date: now.addingTimeInterval(-40 * 60), verified: true),
            ModCard(id: "11111111-0000-0000-0000-00000000000B", source: .newSpot, spotID: "11111111-0000-0000-0000-00000000000B", targetUserID: "_demoRider5",
                    name: "My room", typeRaw: SpotType.other.rawValue, note: "",
                    authorName: "", photoIDs: [photos[3]], date: now.addingTimeInterval(-25 * 60)),
            ModCard(id: "11111111-0000-0000-0000-00000000000C", source: .newSpot, spotID: "11111111-0000-0000-0000-00000000000C", targetUserID: "_demoRider6",
                    name: "Florenc ledges", typeRaw: SpotType.boxFlat.rawValue, note: "Long granite ledges by the bus station.",
                    authorName: "Honza", photoIDs: [photos[4]], date: now.addingTimeInterval(votes ? -50 * 3600 : -10 * 60)),
        ]
    }

    /// Moje spoty s vlastni fotkou v ruznych mestech a zemich (Cestovatel), misto uz dohledane.
    static func travel(in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        guard !existing.contains(where: { $0.name == "Demo trip Barcelona" }) else { return }
        let trips: [(String, Double, Double, String, String)] = [
            ("Demo trip Prague", 50.0870, 14.4210, "Prague", "CZ"),
            ("Demo trip Brno", 49.1950, 16.6080, "Brno", "CZ"),
            ("Demo trip Barcelona", 41.3870, 2.1700, "Barcelona", "ES"),
            ("Demo trip New York", 40.7130, -74.0060, "New York", "US"),
        ]
        for (index, trip) in trips.enumerated() {
            let spot = Spot(name: trip.0, type: .railFlat, latitude: trip.1, longitude: trip.2)
            spot.createdAt = Date().addingTimeInterval(Double(index - 10) * 86_400)
            if let photo = makePhoto(hue: 0.1 + CGFloat(index) * 0.2) { spot.photoIDs = [photo] }
            spot.placeCity = trip.3
            spot.placeCountry = trip.4
            spot.placeKey = spot.placeLookupKey
            context.insert(spot)
        }
        try? context.save()
    }

    /// Ukazkove skateparky a pumptracky v Praze (`-demoParks`, od 2026-12-05). Vymyslena jmena a udaje.
    static func parks(in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        guard !existing.contains(where: { $0.name == "Demo skatepark Štvanice" }) else { return }
        let parks: [(String, SpotType, Double, Double, ParkInfo)] = [
            ("Demo skatepark Štvanice", .skatepark, 50.0967, 14.4368,
             ParkInfo(cover: .outdoor, fee: .free, hours: "Mo-Su 08:00-22:00", website: "skatepark.example", address: "Štvanice, Praha 7", source: .osm)),
            ("Demo skatehala", .skatepark, 50.1035, 14.4480, ParkInfo(cover: .indoor, fee: .paid, hours: "Po-Pá 14:00-21:00")),
            ("Demo pumptrack Hostivař", .pumptrackAsphalt, 50.0590, 14.5330, ParkInfo(cover: .outdoor, fee: .free)),
            ("Demo dirt pumptrack", .pumptrackDirt, 50.0330, 14.4110, ParkInfo()),
            ("Demo bikepark", .skatepark, 50.0750, 14.3600, ParkInfo(fee: .paid)),
        ]
        for (index, park) in parks.enumerated() {
            let spot = Spot(name: park.0, type: park.1, latitude: park.2, longitude: park.3)
            // Ulozeny jako ve verzi 1.0: ma se sam ukazat jako Skate/bikepark.
            if park.0 == "Demo bikepark" { spot.typeRaw = SpotType.legacyBikepark }
            spot.park = park.4
            spot.note = index == 0 ? "Bowl, street sekce a ledge. Večer svítí světla." : ""
            if index < 3, let photo = makePhoto(hue: 0.05 + CGFloat(index) * 0.15) { spot.photoIDs = [photo] }
            context.insert(spot)
        }
        try? context.save()
    }

    /// `-demoPhotos <text> [pocet]`: spot, jehoz jmeno obsahuje text, ma aspon tolik vymyslenych fotek (vychozi 3).
    /// Na zkouseni swipu po fotkach a mezi spoty (od verze 1.2).
    static func addPhotos(in context: ModelContext) {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-demoPhotos"), i + 1 < args.count,
              let spot = ((try? context.fetch(FetchDescriptor<Spot>())) ?? [])
                .first(where: { $0.name.localizedCaseInsensitiveContains(args[i + 1]) }) else { return }
        let count = i + 2 < args.count ? Int(args[i + 2]) ?? 3 : 3
        while spot.photoIDs.count < count, let photo = makePhoto(hue: 0.12 + 0.27 * CGFloat(spot.photoIDs.count)) {
            spot.photoIDs.append(photo)
        }
        try? context.save()
    }

    /// Barevna vymyslena fotka (prechod a silueta railu), at je v simulatoru co ukazat.
    /// Vymyslena fotka pro `-demoPhotoCheck`, vyrobi se jednou.
    private static func demoCheckPhoto() -> String? {
        let key = "demo.photoCheck"
        if let id = UserDefaults.standard.string(forKey: key), PhotoStore.exists(id) { return id }
        let id = makePhoto(hue: 0.33)
        UserDefaults.standard.set(id, forKey: key)
        return id
    }

    private static func makePhoto(hue: CGFloat) -> String? {
        let size = CGSize(width: 1200, height: 900)
        let image = UIGraphicsImageRenderer(size: size).image { ctx in
            let colors = [UIColor(hue: hue, saturation: 0.5, brightness: 0.85, alpha: 1).cgColor,
                          UIColor(hue: hue + 0.1, saturation: 0.6, brightness: 0.45, alpha: 1).cgColor]
            let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])!
            ctx.cgContext.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
            UIColor.white.withAlphaComponent(0.85).setStroke()
            let rail = UIBezierPath()
            rail.move(to: CGPoint(x: 150, y: 380))
            rail.addLine(to: CGPoint(x: 1050, y: 640))
            rail.lineWidth = 22
            rail.stroke()
            for x in stride(from: 250.0, through: 950.0, by: 350.0) {
                let post = UIBezierPath()
                let y = 380 + (x - 150) * 260 / 900
                post.move(to: CGPoint(x: x, y: y))
                post.addLine(to: CGPoint(x: x, y: 860))
                post.lineWidth = 16
                post.stroke()
            }
        }
        guard let data = image.jpegData(compressionQuality: 0.8) else { return nil }
        return PhotoStore.save(imageData: data)
    }
}
#endif
