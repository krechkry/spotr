import Foundation

/// Tlacitko Moje poloha na hlavni mape (od verze 1.2): cista logika, at jde otestovat (`MyLocationTests`).
/// Jako v Apple Mapach: prvni tuk = mapa jede za mnou (modra tecka), druhy = i se smerem pohledu
/// (mapa se otaci, u tecky kuzel), dalsi tuk zpet severem nahoru. Posun mapy prstem sledovani vypne.
/// Poloha se jen ukazuje na mape, nikam se neuklada ani neposila.

/// Sledovani polohy na mape (zrcadli `MKUserTrackingMode`, at logika nepotrebuje MapKit).
enum LocationTracking: Equatable {
    /// Mapa za mnou nejede (tecka muze byt videt, kdyz uz jsem polohu jednou ukazal).
    case off
    /// Mapa jede za mnou, sever nahoru.
    case follow
    /// Mapa jede za mnou a otaci se podle toho, kam se divam (kuzel u tecky).
    case followWithHeading
}

/// Povoleni polohy pro Spotr (zjednodusene z `CLAuthorizationStatus`).
enum LocationPermission: Equatable {
    /// Jezdec jeste nebyl pozadan.
    case notAsked
    /// Povoleno (pri pouzivani appky, presne nebo priblizne).
    case allowed
    /// Zakazano v Nastaveni (nebo vypnute Polohove sluzby).
    case denied
    /// Omezeno (rodicovska kontrola, sprava zarizeni): jezdec to sam nezmeni.
    case restricted
}

/// Co ma tuk na tlacitko udelat.
enum LocationButtonAction: Equatable {
    /// Zeptat se systemu na povoleni, po povoleni rovnou `.follow`.
    case ask
    /// Ukazat vysvetleni s odkazem do Nastaveni.
    case explainDenied
    /// Vysvetleni bez odkazu (omezeno, nejde zmenit).
    case explainRestricted
    /// Prepnout sledovani.
    case track(LocationTracking)
}

enum LocationButtonRule {
    /// Tuk na tlacitko podle povoleni a soucasneho sledovani. `headingAvailable`: telefon ma kompas
    /// (simulator ne): bez nej druhy tuk jen znovu vycentruje.
    static func action(permission: LocationPermission, tracking: LocationTracking,
                       headingAvailable: Bool) -> LocationButtonAction {
        switch permission {
        case .notAsked: return .ask
        case .denied: return .explainDenied
        case .restricted: return .explainRestricted
        case .allowed:
            switch tracking {
            case .off: return .track(.follow)
            case .follow: return .track(headingAvailable ? .followWithHeading : .follow)
            case .followWithHeading: return .track(.follow)
            }
        }
    }

    /// Po odpovedi na systemovou otazku (jen kdyz se appka sama ptala): povoleno = rovnou za mnou,
    /// zakazano = nic (jezdec prave sam rekl ne, vysvetleni az pri dalsim tuknuti).
    static func afterAnswer(_ permission: LocationPermission) -> LocationTracking? {
        permission == .allowed ? .follow : nil
    }

    /// Ikonka tlacitka (SF Symbol): prazdna sipka, plna sipka, sipka se smerem, preskrtnuta bez povoleni.
    static func symbol(permission: LocationPermission, tracking: LocationTracking) -> String {
        switch permission {
        case .denied, .restricted: return "location.slash"
        case .notAsked, .allowed:
            switch tracking {
            case .off: return "location"
            case .follow: return "location.fill"
            case .followWithHeading: return "location.north.line.fill"
            }
        }
    }

    /// Je tlacitko modre (sledovani zapnute)?
    static func isActive(_ tracking: LocationTracking) -> Bool { tracking != .off }

    /// Muze se mapa sama dosklopit na plochou (`MapCameraState.snapsToFlat`)? Ne pri sledovani:
    /// novy vyrez by sledovani vypnul a pri chuzi by se mapa porad prenastavovala.
    static func allowsSnapToFlat(_ tracking: LocationTracking) -> Bool { tracking == .off }

    /// Tuk na kompas (mapa zpet severem nahoru): se smerem pohledu a plochou mapou jen zpet na `.follow`
    /// (jako Apple Mapy, sever nahoru otoci MapKit sam). Jinak se kamera srovna a sledovani konci.
    static func trackingAfterCompassTap(_ tracking: LocationTracking, isTilted: Bool) -> LocationTracking {
        tracking == .followWithHeading && !isTilted ? .follow : .off
    }
}
