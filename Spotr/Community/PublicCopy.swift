import Foundation
import CoreGraphics

/// Verejna kopie fotky v telefonu (od 2026-12-02). Krystof: u sveho zverejneneho spotu chce videt fotky
/// stejne jako ostatni, tedy s rozmazanymi obliceji.
///
/// Pri nahrani do verejne databaze vznikne jednou rozmazana kopie (`PhotoStore.makePublicCopy`) a ulozi se
/// vedle originalu (`PhotoStore.publicURL`). Ta sama se nahraje, takze v telefonu je presne to, co vidi ostatni.
/// Original zustava: v mem iCloudu, v crew, pro otisk fotky (duplicity) i pro navrat po zruseni zverejneni.

/// Kterou verzi fotky ukazat.
enum PhotoShown: Sendable, Equatable {
    /// Original (soukromy spot, fotka, ktera neni ve verejne databazi).
    case original
    /// Verejna kopie (muj zverejneny spot). Kdyz v telefonu neni, ukaze se original a kopie se stahne.
    case publicCopy
    /// Cizi verejny spot: soubor uz je stazena verejna verze. Vedlejsi kopie je jen u mych fotek
    /// navrzenych k cizimu spotu (original zustal v telefonu), nic se nestahuje.
    case publicIfAvailable
}

enum PublicCopyRule {
    /// Co se ma u fotky ukazat.
    static func shown(isCommunity: Bool, isPublished: Bool, photoIsPublished: Bool) -> PhotoShown {
        if isCommunity { return .publicIfAvailable }
        return isPublished && photoIsPublished ? .publicCopy : .original
    }

    /// Ma se chybejici verejna kopie stahnout z verejne databaze? Jen u mych zverejnenych fotek
    /// (jiny telefon, preinstalovana appka) a az po jednorazovem prenahrani starych fotek,
    /// at se nestahne stara nerozmazana verze.
    static func shouldFetch(_ shown: PhotoShown, hasPublicCopy: Bool, reblurDone: Bool) -> Bool {
        shown == .publicCopy && !hasPublicCopy && reblurDone
    }

    /// Fotky k jednorazovemu prenahrani s rozmazanymi obliceji: zverejnene fotky mych spotu a moje fotky
    /// navrzene k cizim spotum, ktere jsou v telefonu. Bez opakovani, v poradi. Jestli zaznam ve verejne
    /// databazi patri mne (schvalene fotky od ostatnich ne), se overi az u zaznamu (`isMine`).
    static func reblurCandidates(published: [[String]], suggested: [String], exists: (String) -> Bool) -> [String] {
        var seen = Set<String>()
        return (published.flatMap { $0 } + suggested).filter { exists($0) && seen.insert($0).inserted }
    }

    /// Zaznam fotky smim prepsat jen, kdyz jsem ho vytvoril ja.
    static func isMine(creatorID: String, me: String) -> Bool {
        !me.isEmpty && creatorID == me
    }
}

extension Spot {
    /// Jak ukazat fotku tohoto spotu (karta, prohlizec, uprava).
    func photoShown(_ id: String) -> PhotoShown {
        PublicCopyRule.shown(isCommunity: isCommunity, isPublished: isPublished, photoIsPublished: publishedPhotoIDs.contains(id))
    }
}

extension PhotoStore {
    /// Vyrobi verejnou kopii fotky: zmensena 1200 px bez metadat, nahled, obliceje a hlavy postav rozmazane
    /// (`FaceBlur`, oblasti se hledaji jednou ve velke kopii a pouziji i v nahledu). Prepise starou kopii.
    /// Vola se mimo hlavni vlakno (Vision). Vraci false, kdyz original v telefonu neni.
    static func makePublicCopy(_ id: String, debugRegions: [CGRect]? = nil) -> Bool {
        let fm = FileManager.default
        let work = fm.temporaryDirectory.appending(path: "public-\(id)-\(UUID().uuidString)", directoryHint: .isDirectory)
        try? fm.createDirectory(at: work, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: work) }
        let full = work.appending(path: "full.jpg"), thumb = work.appending(path: "thumb.jpg")
        guard writeCopy(id, maxPixels: publicSize, quality: 0.72, to: full) else { return false }
        try? fm.copyItem(at: url(for: id, .thumb), to: thumb)
        FaceBlur.blurFile(full, alsoIn: [thumb], regions: debugRegions)
        for (file, variant) in [(full, Variant.full), (thumb, Variant.thumb)] where fm.fileExists(atPath: file.path) {
            let target = publicURL(for: id, variant)
            try? fm.removeItem(at: target)
            try? fm.moveItem(at: file, to: target)
        }
        return hasPublicCopy(id)
    }

    /// Verejna kopie stazena z verejne databaze (jiny telefon, nova instalace).
    static func replacePublicCopy(_ id: String, _ variant: Variant, with file: URL) {
        let target = publicURL(for: id, variant)
        try? FileManager.default.removeItem(at: target)
        try? FileManager.default.copyItem(at: file, to: target)
    }
}
