import Foundation
import SwiftData
import CoreLocation

// Cestovatel (2026-12-01): mesto, zeme a svetadil z polohy spotu. Apple (CLGeocoder) dostane jen
// polohu spotu, nikdy polohu jezdce. Vysledek se ulozi ke spotu, at se nevola porad.

/// Kde spot je: mesto a zeme (ISO kod, napr. "CZ").
struct SpotPlace: Equatable {
    var city: String
    var country: String
}

extension Spot {
    /// Klic polohy pro mesto a zemi (geohash 7 znaku, zhruba 150 m). Posunuty spot = jiny klic.
    var placeLookupKey: String { Geohash.encode(latitude: latitude, longitude: longitude, precision: 7) }

    /// Misto spotu, kdyz uz je dohledane pro aktualni polohu.
    var place: SpotPlace? {
        guard !placeKey.isEmpty, placeKey == placeLookupKey, !placeCountry.isEmpty else { return nil }
        return SpotPlace(city: placeCity, country: placeCountry)
    }

    /// Pocita se do Cestovatele: muj spot pridany v appce s vlastni fotkou (ne import, ne cizi).
    func countsForTravel(myID: String) -> Bool {
        !isSample && !isCommunity && !isAddedByOther(myID: myID) && importSource.isEmpty && !photoIDs.isEmpty
    }
}

/// Svetadily pro Cestovatele (obydlene, Antarktida se nepocita).
enum Continent: String, CaseIterable {
    case europe, asia, africa, northAmerica, southAmerica, oceania

    /// Svetadil podle kodu zeme (ISO 3166-1 alpha-2). Nil = neznamy kod nebo Antarktida.
    static func of(_ countryCode: String) -> Continent? { table[countryCode.uppercased()] }

    private static let table: [String: Continent] = {
        let lists: [(Continent, String)] = [
            (.europe, "AD AL AT AX BA BE BG BY CH CY CZ DE DK EE ES FI FO FR GB GG GI GR HR HU IE IM IS IT JE LI LT LU LV MC MD ME MK MT NL NO PL PT RO RS RU SE SI SJ SK SM UA VA XK"),
            (.asia, "AE AF AM AZ BD BH BN BT CC CN CX GE HK ID IL IN IO IQ IR JO JP KG KH KP KR KW KZ LA LB LK MM MN MO MV MY NP OM PH PK PS QA SA SG SY TH TJ TL TM TR TW UZ VN YE"),
            (.africa, "AO BF BI BJ BW CD CF CG CI CM CV DJ DZ EG EH ER ET GA GH GM GN GQ GW KE KM LR LS LY MA MG ML MR MU MW MZ NA NE NG RE RW SC SD SH SL SN SO SS ST SZ TD TG TN TZ UG YT ZA ZM ZW"),
            (.northAmerica, "AG AI AW BB BL BM BQ BS BZ CA CR CU CW DM DO GD GL GP GT HN HT JM KN KY LC MF MQ MS MX NI PA PM PR SV SX TC TT US VC VG VI"),
            (.southAmerica, "AR BO BR CL CO EC FK GF GS GY PE PY SR UY VE"),
            (.oceania, "AS AU CK FJ FM GU KI MH MP NC NF NR NU NZ PF PG PN PW SB TK TO TV UM VU WF WS"),
        ]
        var table: [String: Continent] = [:]
        for (continent, codes) in lists {
            for code in codes.split(separator: " ") { table[String(code)] = continent }
        }
        return table
    }()
}

/// Dohledava mesto a zemi u spotu, ktere se pocitaji do Cestovatele. Postupne, jeden dotaz za
/// druhym (Apple omezuje pocet dotazu za minutu), na pozadi po startu a po ulozeni.
@MainActor
final class PlaceResolver {
    static let shared = PlaceResolver()

    private var container: ModelContainer?
    private var task: Task<Void, Never>?
    private var observer: NSObjectProtocol?
    /// Spoty, u kterych dotaz selhal (bez internetu apod.), v tomhle spusteni se uz nezkousi.
    private var failed: Set<UUID> = []

    func start(container: ModelContainer) {
        guard self.container == nil else { return }
        self.container = container
        observer = NotificationCenter.default.addObserver(forName: ModelContext.didSave, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { PlaceResolver.shared.schedule() }
        }
        schedule()
    }

    func schedule() {
        guard task == nil, container != nil else { return }
        task = Task {
            try? await Task.sleep(for: .seconds(2))
            await run()
            task = nil
        }
    }

    private func run() async {
        guard let context = container?.mainContext else { return }
        let geocoder = CLGeocoder()
        var changed = 0
        while !Task.isCancelled {
            let myID = CloudSync.shared.myID
            let spots = (try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { !$0.isCommunity && !$0.isSample }))) ?? []
            guard let spot = spots.first(where: { $0.countsForTravel(myID: myID) && $0.place == nil && !failed.contains($0.id) }) else { break }
            let id = spot.id, key = spot.placeLookupKey
            let location = CLLocation(latitude: spot.latitude, longitude: spot.longitude)
            // Anglicke nazvy mest, at je "Praha" i "Prague" stejne mesto nezavisle na jazyku telefonu.
            let placemark = try? await geocoder.reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "en_US")).first
            guard let fresh = try? context.fetch(FetchDescriptor<Spot>(predicate: #Predicate { $0.id == id })).first else { continue }
            if let placemark, let country = placemark.isoCountryCode {
                fresh.placeCountry = country
                fresh.placeCity = placemark.locality ?? placemark.subAdministrativeArea ?? placemark.administrativeArea ?? ""
                fresh.placeKey = key
                changed += 1
                if changed % 10 == 0 { try? context.save() }
            } else {
                failed.insert(id)
            }
            try? await Task.sleep(for: .milliseconds(1500))
        }
        if changed > 0 {
            try? context.save()
            BadgeTracker.shared.scheduleRefresh()
        }
    }
}
