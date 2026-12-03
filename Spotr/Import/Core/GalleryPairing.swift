import Foundation

// Parovani spotu z importu s fotkami z galerie podle polohy (od 2026-12-03).
// Cista logika bez PhotoKitu a Vision, kvuli testum: vzdalenost, ktera fotka patri ke kteremu spotu,
// vyber kandidatu na kontrolu filtrem a poradi navrhu. Poloha fotek se porovnava jen v telefonu
// a nikam se neuklada (spot dostane jen zmensenou kopii fotky bez metadat, `PhotoStore`).

enum GalleryPairing {
    /// Do tolika metru od pinu se fotka nabidne ke spotu. GPS ve fotce byva mimo 10 az 30 m,
    /// vic uz chyta fotky ze sousedni ulice.
    static let radius: Double = 40
    /// Poloha fotky s horsi presnosti nez tolik metru se nepouzije (kdyz ji fotka vubec uvadi).
    static let maxAccuracy: Double = 100
    /// Kolik nejblizsich fotek u jednoho spotu se nejvys zkontroluje filtrem (Vision je pomaly).
    static let maxChecksPerSpot = 8
    /// Kolik fotek se u spotu nejvys nabidne. Po tolika dobrych fotkach se kontrola u spotu zastavi.
    static let maxOffersPerSpot = 3
    /// Fotky vyfocene do tolika sekund po sobe jsou skoro stejne (davka, video), nabidne se jen jedna.
    static let burstGap: TimeInterval = 20

    struct SpotPoint: Equatable {
        let id: UUID
        let latitude: Double
        let longitude: Double
    }

    struct PhotoPoint: Equatable {
        let id: String
        let latitude: Double
        let longitude: Double
        var date: Date?
        /// Presnost polohy v metrech (0 nebo zaporne = fotka ji neuvadi).
        var accuracy: Double = 0
    }

    struct Candidate: Equatable {
        let photoID: String
        let distance: Double
        let date: Date?
    }

    /// Vysledek kontroly kandidata filtrem fotek.
    enum Check: Equatable {
        case ok
        /// Sporne (filtr si neni jisty, nebo se rozpoznani nepovedlo): az na konec, nevybrane.
        case unsure
        case blocked
    }

    struct Offer: Equatable {
        let photoID: String
        let distance: Double
        let isUnsure: Bool
        /// Predvybrana (jen nejlepsi dobra fotka u spotu). Pridava se az po potvrzeni.
        let preselected: Bool
    }

    // MARK: Vzdalenost

    /// Vzdalenost dvou bodu v metrech (haversine, na par desitek metru staci).
    static func distance(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let r = 6_371_000.0
        let dLat = (lat2 - lat1) * .pi / 180
        let dLon = (lon2 - lon1) * .pi / 180
        let a = sin(dLat / 2) * sin(dLat / 2)
            + cos(lat1 * .pi / 180) * cos(lat2 * .pi / 180) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * atan2(sqrt(a), sqrt(1 - a))
    }

    /// Poloha fotky je pouzitelna (ne 0,0, v rozsahu, rozumna presnost).
    static func isUsable(_ photo: PhotoPoint) -> Bool {
        guard abs(photo.latitude) <= 90, abs(photo.longitude) <= 180 else { return false }
        if photo.latitude == 0 && photo.longitude == 0 { return false }
        return photo.accuracy <= 0 || photo.accuracy <= maxAccuracy
    }

    // MARK: Hledani nejblizsiho spotu

    /// Rychle hledani nejblizsiho spotu k fotce: spoty rozdelene do pasu podle zemepisne sirky,
    /// at se u desitek tisic fotek nepocita vzdalenost ke kazdemu spotu.
    struct Matcher {
        let radius: Double
        private let bandSize: Double
        private var bands: [Int: [SpotPoint]] = [:]

        init(spots: [SpotPoint], radius: Double = GalleryPairing.radius) {
            self.radius = radius
            // Stupen sirky je vsude asi 111 km.
            bandSize = max(radius, 1) / 111_000
            for spot in spots { bands[band(spot.latitude), default: []].append(spot) }
        }

        private func band(_ latitude: Double) -> Int { Int((latitude / bandSize).rounded(.down)) }

        var isEmpty: Bool { bands.isEmpty }

        /// Nejblizsi spot do `radius` a vzdalenost k nemu, nebo nil.
        func nearest(_ photo: PhotoPoint) -> (spot: SpotPoint, distance: Double)? {
            guard isUsable(photo) else { return nil }
            let b = band(photo.latitude)
            var best: (SpotPoint, Double)?
            for i in (b - 1)...(b + 1) {
                for spot in bands[i] ?? [] {
                    let d = distance(photo.latitude, photo.longitude, spot.latitude, spot.longitude)
                    if d <= radius, best == nil || d < best!.1 { best = (spot, d) }
                }
            }
            return best.map { (spot: $0.0, distance: $0.1) }
        }
    }

    // MARK: Kandidati

    /// Sbira fotky postupne (galerie se prochazi po jedne fotce): kazda fotka patri jen k nejblizsimu spotu.
    struct Collector {
        let matcher: Matcher
        private(set) var found: [UUID: [Candidate]] = [:]

        init(spots: [SpotPoint], radius: Double = GalleryPairing.radius) {
            matcher = Matcher(spots: spots, radius: radius)
        }

        mutating func add(_ photo: PhotoPoint) {
            guard let hit = matcher.nearest(photo) else { return }
            found[hit.spot.id, default: []].append(Candidate(photoID: photo.id, distance: hit.distance, date: photo.date))
        }

        /// Kandidati na kontrolu u kazdeho spotu (`candidates(from:)`).
        var candidates: [UUID: [Candidate]] { found.mapValues(GalleryPairing.candidates(from:)) }
    }

    /// Kandidati jednoho spotu na kontrolu filtrem: nejblizsi napred, z fotek vyfocenych tesne po sobe
    /// jen ta nejblizsi, nejvys `maxChecksPerSpot`.
    static func candidates(from photos: [Candidate]) -> [Candidate] {
        let sorted = photos.sorted { $0.distance != $1.distance ? $0.distance < $1.distance : $0.photoID < $1.photoID }
        var kept: [Candidate] = []
        for photo in sorted {
            if let date = photo.date,
               kept.contains(where: { other in other.date.map { abs($0.timeIntervalSince(date)) < burstGap } ?? false }) {
                continue
            }
            kept.append(photo)
            if kept.count == maxChecksPerSpot { break }
        }
        return kept
    }

    /// Spoty, ke kterym se fotky hledaji: moje spoty bez vlastni fotky (u ostatnich neni co doplnit).
    static func needsPhoto(isCommunity: Bool, isSample: Bool, hasOwnPhoto: Bool) -> Bool {
        !isCommunity && !isSample && !hasOwnPhoto
    }

    // MARK: Kontrola a navrhy

    /// Vysledek filtru fotek (`PhotoCheckRules`) pro parovani. Nil = rozpoznani se nepovedlo: sporne,
    /// at appka nenabizi fotku, o ktere nic nevi (pri zverejneni by takova fotka prosla).
    static func check(_ verdict: PhotoVerdict?) -> Check {
        switch verdict {
        case .ok: .ok
        case .blocked: .blocked
        case .unsure, nil: .unsure
        }
    }

    /// Fotka z galerie se vubec nezkouma: screenshot (pozna ho uz galerie) nebo bez polohy.
    static func skipsAsset(isScreenshot: Bool, hasLocation: Bool) -> Bool {
        isScreenshot || !hasLocation
    }

    /// U spotu uz je dost dobrych fotek, dalsi kandidati se nekontroluji.
    static func hasEnough(_ checked: [Check]) -> Bool {
        checked.filter { $0 == .ok }.count >= maxOffersPerSpot
    }

    /// Navrhy u jednoho spotu: dobre fotky podle vzdalenosti, sporne az za nimi, zablokovane nikdy.
    /// Predvybrana je jen nejblizsi dobra fotka. Sporne se nabidnou, jen kdyz nezbylo misto po dobrych.
    static func offers(_ checked: [(candidate: Candidate, check: Check)]) -> [Offer] {
        let ok = checked.filter { $0.check == .ok }.sorted { $0.candidate.distance < $1.candidate.distance }
        let unsure = checked.filter { $0.check == .unsure }.sorted { $0.candidate.distance < $1.candidate.distance }
        var result: [Offer] = []
        for (index, item) in ok.prefix(maxOffersPerSpot).enumerated() {
            result.append(Offer(photoID: item.candidate.photoID, distance: item.candidate.distance, isUnsure: false, preselected: index == 0))
        }
        for item in unsure.prefix(maxOffersPerSpot - result.count) {
            result.append(Offer(photoID: item.candidate.photoID, distance: item.candidate.distance, isUnsure: true, preselected: false))
        }
        return result
    }

    /// Poradi spotu v nabidce: spoty s dobrou fotkou napred, pak jen se spornymi, uvnitr podle nejblizsi fotky.
    static func spotOrder(_ offers: [UUID: [Offer]]) -> [UUID] {
        offers.filter { !$0.value.isEmpty }
            .map { (id: $0.key, sure: $0.value.contains { !$0.isUnsure }, nearest: $0.value.map(\.distance).min() ?? .infinity) }
            .sorted { a, b in
                if a.sure != b.sure { return a.sure }
                if a.nearest != b.nearest { return a.nearest < b.nearest }
                return a.id.uuidString < b.id.uuidString
            }
            .map(\.id)
    }
}
