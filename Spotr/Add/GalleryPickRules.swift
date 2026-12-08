import Foundation

// Vlastni vyber fotek z galerie (od 1.0.1). Krystof ma v galerii 5000+ fotek a pri pridavani spotu
// z fotek pokazde scrolloval a hledal, kde skoncil. Systemovy vyber (PHPicker) pozici nastavit neumi,
// proto vlastni mrizka pres PhotoKit (`GalleryPicker`): pamatuje si datum posledni pridane fotky
// a u karty spotu ukaze nahore fotky vyfocene kousek od spotu. Tady je cista logika kvuli testum.
// Datum se pamatuje jen v telefonu (UserDefaults), nic do iCloudu. Poloha fotek se porovnava jen v telefonu.

enum GalleryResume {
    /// Datum posledni pridane fotky (jen v telefonu).
    static let key = "gallery.lastAddedPhotoDate"
    /// Otazka "Pokracovat, kde jsi skoncil?" jen kdyz je to dal nez prvni obrazovka fotek.
    static let minIndex = 24

    /// Ktere datum si zapamatovat: posledni vybrana fotka, ktera datum ma (vyber je v poradi tukani).
    static func dateToRemember(selected dates: [Date?]) -> Date? {
        dates.last { $0 != nil } ?? nil
    }

    /// Pozice v galerii serazene od nejnovejsi fotky: prvni fotka stejne stara nebo starsi nez `date`.
    /// Pulenim, takze u desitek tisic fotek staci par dotazu na datum. Fotka bez data se bere jako nejstarsi.
    static func index(of date: Date, count: Int, dateAt: (Int) -> Date?) -> Int {
        var low = 0, high = count
        while low < high {
            let mid = (low + high) / 2
            if let d = dateAt(mid), d > date {
                low = mid + 1
            } else {
                high = mid
            }
        }
        return min(low, max(count - 1, 0))
    }

    /// Nabidnout pokracovani? Jen kdyz je zapamatovane misto dal nez prvni obrazovka.
    static func shouldOffer(index: Int?) -> Bool {
        guard let index else { return false }
        return index >= minIndex
    }
}

enum GalleryNearby {
    /// Do tolika metru od spotu se fotka ukaze nahore jako "Z tohohle mista". Vic nez u parovani
    /// (`GalleryPairing.radius`), protoze tady fotku vybira jezdec sam a GPS ve fotce byva mimo.
    static let radius: Double = 75
    /// Nejvys tolik fotek nahore (nejblizsi napred).
    static let maxCount = 40

    struct Photo: Equatable {
        let id: String
        let latitude: Double
        let longitude: Double
        var accuracy: Double = 0
    }

    /// Fotky kousek od spotu, nejblizsi napred. Nepouzitelna poloha (0,0, spatna presnost) se preskoci.
    static func photos(_ photos: [Photo], latitude: Double, longitude: Double) -> [String] {
        photos.compactMap { photo -> (String, Double)? in
            let point = GalleryPairing.PhotoPoint(id: photo.id, latitude: photo.latitude, longitude: photo.longitude, accuracy: photo.accuracy)
            guard GalleryPairing.isUsable(point) else { return nil }
            let distance = GalleryPairing.distance(latitude, longitude, photo.latitude, photo.longitude)
            return distance <= radius ? (photo.id, distance) : nil
        }
        .sorted { $0.1 < $1.1 }
        .prefix(maxCount)
        .map(\.0)
    }
}

/// Co ukazat, kdyz jezdec chce vybrat fotky, podle pristupu ke galerii.
enum GalleryAccessRule {
    enum Step: Equatable {
        /// Vlastni vyber (pristup je, i omezeny na vybrane fotky).
        case gallery
        /// Napred vysvetlit, proc Spotr chce galerii (system se jeste neptal).
        case explain
        /// Pristup odmitnuty nebo zakazany: systemovy vyber jako driv.
        case systemPicker
    }

    static func step(authorized: Bool, limited: Bool, notDetermined: Bool) -> Step {
        if authorized || limited { return .gallery }
        return notDetermined ? .explain : .systemPicker
    }
}
