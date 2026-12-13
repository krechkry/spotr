import Foundation
import CoreGraphics
import CoreLocation

/// Swipe mezi spoty na otevrene karte (od verze 1.2). Cista logika bez SwiftUI, testy `SpotSwipeTests`.
/// Prst tahne doleva = dalsi spot prijede zprava (jako listovani), doprava = zpet na predchozi.

/// Poradi spotu k listovani: puvodne vybrany spot, pak jeho nejblizsi sousede podle vzdalenosti
/// (vzdy od puvodniho spotu, ne retezem). Pocita se jednou pri otevreni karty.
enum SpotSwipeOrder {
    /// Nejvic spotu v poradi (puvodni + sousede). Dal se uz nelistuje.
    static let limit = 50

    /// `origin` je vybrany spot, `candidates` spoty, ktere jsou podle filtru videt na mape.
    /// Vysledek zacina `origin.id`, pak nejblizsi. Stejna vzdalenost: podle id, at je poradi pokazde stejne.
    static func make(origin: (id: UUID, coordinate: CLLocationCoordinate2D),
                     candidates: some Sequence<(id: UUID, coordinate: CLLocationCoordinate2D)>,
                     limit: Int = limit) -> [UUID] {
        guard limit > 1 else { return [origin.id] }
        let from = CLLocation(latitude: origin.coordinate.latitude, longitude: origin.coordinate.longitude)
        var seen: Set<UUID> = [origin.id]
        var scored: [(id: UUID, distance: CLLocationDistance)] = []
        for candidate in candidates where seen.insert(candidate.id).inserted {
            let to = CLLocation(latitude: candidate.coordinate.latitude, longitude: candidate.coordinate.longitude)
            let distance = from.distance(from: to)
            guard distance.isFinite else { continue }
            scored.append((candidate.id, distance))
        }
        scored.sort { $0.distance != $1.distance ? $0.distance < $1.distance : $0.id.uuidString < $1.id.uuidString }
        return [origin.id] + scored.prefix(limit - 1).map(\.id)
    }

    /// Kam se posunout v poradi o `step` (+1 dalsi, -1 predchozi). Za koncem nebo pred zacatkem `nil`.
    static func index(from index: Int, step: Int, count: Int) -> Int? {
        let next = index + step
        return (0..<count).contains(next) && (0..<count).contains(index) ? next : nil
    }
}

/// Smer tahu prstem po karte: vodorovny tah listuje spoty, svisly scrolluje kartu.
enum SwipeAxis: Equatable {
    case horizontal, vertical

    /// Tah kratsi nez tolik bodu se jeste nerozhoduje.
    static let decideAfter: CGFloat = 10

    /// Vodorovne jen zretelne do strany (aspon 1,2x vic do strany nez nahoru nebo dolu),
    /// at sikmy scroll karty nepreskoci na jiny spot.
    static func decide(dx: CGFloat, dy: CGFloat) -> SwipeAxis? {
        guard hypot(dx, dy) >= decideAfter else { return nil }
        return abs(dx) > abs(dy) * 1.2 ? .horizontal : .vertical
    }
}

/// Komu patri vodorovny swipe: fotce (dalsi fotka), nebo karte (dalsi spot).
/// Rozhodl Krystof 2026-12-13: swipe po fotce = dalsi fotka, jinde na karte = dalsi spot.
/// Spot s jednou fotkou (nebo bez fotky): swipe po fotce taky prepne spot.
enum SwipeOwner: Equatable {
    case photos, spots

    static func of(startedOnPhoto: Bool, photoCount: Int) -> SwipeOwner {
        startedOnPhoto && photoCount > 1 ? .photos : .spots
    }
}

/// Konec tahu: prepnout na dalsi / predchozi spot, nebo karta zpet na misto.
enum SwipeStep: Equatable {
    case next, previous

    var offset: Int { self == .next ? 1 : -1 }

    /// Prepne se po tahu pres ctvrtinu sirky karty, nebo po rychlem svihnuti (`predicted` = kam by karta dojela).
    static func decide(translation: CGFloat, predicted: CGFloat, width: CGFloat,
                       hasNext: Bool, hasPrevious: Bool) -> SwipeStep? {
        guard width > 0 else { return nil }
        let far = abs(translation) > width * 0.25
        let flick = abs(predicted) > width * 0.5 && abs(translation) > 24
        guard far || flick else { return nil }
        // Smer podle toho, kam karta opravdu jede (svihnuti zpet po dlouhem tahu = nic).
        let direction = flick ? predicted : translation
        guard direction.sign == translation.sign else { return nil }
        if translation < 0 { return hasNext ? .next : nil }
        return hasPrevious ? .previous : nil
    }

    /// Posun karty za prstem. Kdyz tim smerem neni dalsi spot, karta jde ztuha (jen naznak).
    static func follow(translation: CGFloat, hasNext: Bool, hasPrevious: Bool) -> CGFloat {
        let free = translation < 0 ? hasNext : hasPrevious
        return free ? translation : translation * 0.25
    }
}

/// Napoveda, ze karta jde posunout do strany: jednou za zivot, kdyz je kam listovat (od verze 1.2).
enum SwipeHintRule {
    static let key = "card.swipeHintShown"
    /// Za jak dlouho po otevreni karty karta naznaci pohyb.
    static let delay: TimeInterval = 1
    /// Kam karta kratce vyjede (kus dalsi karty je pritom videt).
    static let nudge: CGFloat = 72

    static func shouldShow(alreadyShown: Bool, hasNext: Bool) -> Bool {
        !alreadyShown && hasNext
    }

    static var wasShown: Bool { UserDefaults.standard.bool(forKey: key) }
    static func markShown() { UserDefaults.standard.set(true, forKey: key) }
    static func reset() { UserDefaults.standard.removeObject(forKey: key) }
}
