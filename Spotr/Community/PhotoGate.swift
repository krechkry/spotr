import Foundation
import ImageIO
import Vision
import CoreML

/// Co appka vi o ulozene fotce navic: jestli byl original screenshot a vysledek kontroly pro komunitu.
/// Jen v telefonu (soubor vedle fotek), nesynchronizuje se a nikam se neposila. Poloha fotky tu neni.
enum PhotoFacts {
    struct Fact: Codable {
        var screenshot: Bool?
        /// Fotka pridana v appce (z galerie, fotaku, Sdilet > Spotr).
        var own: Bool?
        /// Fotka z importovane mapy (cizi, do komunity nikdy).
        var imported: Bool?
        /// `PhotoVerdict.code` s verzi pravidel ("2:food", "2:ok", sporne "2:?home").
        var verdict: String?
    }

    /// Verze pravidel: po zmene prahu se fotky zkontroluji znovu.
    static let rulesVersion = 3

    private static let lock = NSLock()
    private static let file = PhotoStore.folder.appendingPathComponent("photo-facts.json")
    private static var cache: [String: Fact]?

    private static func load() -> [String: Fact] {
        if let cache { return cache }
        let loaded = (try? JSONDecoder().decode([String: Fact].self, from: Data(contentsOf: file))) ?? [:]
        cache = loaded
        return loaded
    }

    private static func update(_ change: (inout [String: Fact]) -> Void) {
        lock.lock(); defer { lock.unlock() }
        var all = load()
        change(&all)
        cache = all
        if let data = try? JSONEncoder().encode(all) { try? data.write(to: file, options: .atomic) }
    }

    static func fact(_ id: String) -> Fact? {
        lock.lock(); defer { lock.unlock() }
        return load()[id]
    }

    static func markScreenshot(_ id: String) {
        update { $0[id, default: Fact()].screenshot = true }
    }

    static func isScreenshot(_ id: String) -> Bool { fact(id)?.screenshot == true }

    static func markOrigin(_ id: String, imported: Bool) {
        update {
            if imported { $0[id, default: Fact()].imported = true } else { $0[id, default: Fact()].own = true }
        }
    }

    static func cachedVerdict(_ id: String) -> PhotoVerdict? {
        guard let text = fact(id)?.verdict else { return nil }
        let parts = text.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2, Int(parts[0]) == rulesVersion else { return nil }
        return PhotoVerdict(code: parts[1])
    }

    static func store(_ verdict: PhotoVerdict, for id: String) {
        update { $0[id, default: Fact()].verdict = "\(rulesVersion):\(verdict.code)" }
    }

    static func forget(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        update { all in for id in ids { all[id] = nil } }
    }
}

/// Kontrola fotky pred tim, nez pujde do komunity: screenshot z metadat a rozpoznani obrazku
/// pres Apple Vision primo v telefonu (offline, nic se nikam neposila). Rozhoduje `PhotoCheckRules`.
enum PhotoGate {
    /// Vysledek pro ulozenou fotku (podle id), z mezipameti nebo nove spocitany.
    static func verdict(for id: String) async -> PhotoVerdict {
        if let cached = PhotoFacts.cachedVerdict(id) { return cached }
        let url = PhotoStore.url(for: id, .full)
        let screenshot = PhotoFacts.isScreenshot(id)
        let result = await Task.detached(priority: .userInitiated) { () -> PhotoVerdict? in
            if screenshot { return .blocked(.screenshot) }
            guard let analysis = analyze(url) else { return nil }
            return analysis.verdict
        }.value
        // Kdyz se rozpoznani nepovede (fotka jeste neni stazena, chyba Vision), fotka projde a nic se nezapamatuje.
        guard let result else { return .ok }
        PhotoFacts.store(result, for: id)
        return result
    }

    /// Sporne fotky (projdou, ale moderator se na ne podiva), z mezipameti nebo nove spocitane.
    static func unsure(_ ids: [String]) async -> [String] {
        var result: [String] = []
        for id in ids where await verdict(for: id).unsureReason != nil { result.append(id) }
        return result
    }

    /// Rozdeli fotky na ty, co muzou do komunity (i sporne), a ty, co ne.
    static func split(_ ids: [String]) async -> (ok: [String], blocked: [(id: String, reason: PhotoBlockReason)]) {
        var ok: [String] = []
        var blocked: [(String, PhotoBlockReason)] = []
        for id in ids {
            if let reason = await verdict(for: id).reason {
                blocked.append((id, reason))
            } else {
                ok.append(id)
            }
        }
        return (ok, blocked)
    }

    struct Analysis {
        var labels: [String: Float]
        var largestFace: Double
        /// Nejvetsi postava a vsechny postavy dohromady (podil plochy obrazku).
        var largestPerson: Double = 0
        var peopleArea: Double = 0

        var verdict: PhotoVerdict {
            PhotoCheckRules.decide(labels: labels, largestFace: largestFace, largestPerson: largestPerson, peopleArea: peopleArea)
        }
    }

    /// Stitky a nejvetsi oblicej z fotky v souboru. Nil, kdyz to nejde (chybi soubor, Vision selhal).
    static func analyze(_ url: URL) -> Analysis? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let classify = VNClassifyImageRequest()
        let faces = VNDetectFaceRectanglesRequest()
        let humans = VNDetectHumanRectanglesRequest()
        humans.upperBodyOnly = false
        #if targetEnvironment(simulator)
        // Simulator nema Neural Engine ani GPU pro Vision ("Failed to create espresso context"): jen procesor.
        for request in [classify, faces, humans] as [VNRequest] {
            for (stage, devices) in (try? request.supportedComputeStageDevices) ?? [:] {
                if let cpu = devices.first(where: { if case .cpu = $0 { return true } else { return false } }) {
                    request.setComputeDevice(cpu, for: stage)
                }
            }
        }
        #endif
        do {
            // Original z fotaku je ulozeny nalezato s priznakem otoceni: Vision ho musi videt tak, jak byl vyfocen.
            try VNImageRequestHandler(cgImage: image, orientation: orientation(of: source), options: [:]).perform([classify, faces, humans])
        } catch {
            print("Photo check failed: \(error)")
            return nil
        }
        var labels: [String: Float] = [:]
        for observation in classify.results ?? [] where observation.confidence >= 0.02 {
            labels[observation.identifier] = observation.confidence
        }
        let largestFace = (faces.results ?? []).map { Double($0.boundingBox.width * $0.boundingBox.height) }.max() ?? 0
        let people = (humans.results ?? []).map { Double($0.boundingBox.width * $0.boundingBox.height) }
        return Analysis(labels: labels, largestFace: largestFace, largestPerson: people.max() ?? 0, peopleArea: people.reduce(0, +))
    }

    /// Otoceni fotky z EXIF (1 = rovne). Kopie v `PhotoStore` uz jsou prekreslene rovne.
    private static func orientation(of source: CGImageSource) -> CGImagePropertyOrientation {
        let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let raw = (props?[kCGImagePropertyOrientation] as? NSNumber)?.uint32Value ?? 1
        return CGImagePropertyOrientation(rawValue: raw) ?? .up
    }

    /// Kontroly novych fotek podle souboru: kazda fotka se pocita jen jednou (zacina hned po vyberu,
    /// pridavaci okno i hromadne pridani si vysledek jen vezmou).
    private static let newLock = NSLock()
    private static var newChecks: [URL: Task<PhotoVerdict, Never>] = [:]

    /// Kontrola nove fotky pri pridani (docasny original, jeste neni v `PhotoStore`).
    /// Screenshot se pozna z metadat, zbytek Vision. Kdyz rozpoznani selze, fotka projde.
    static func verdict(newPhoto file: URL, isScreenshot: Bool) async -> PhotoVerdict {
        if isScreenshot { return .blocked(.screenshot) }
        let task: Task<PhotoVerdict, Never> = newLock.withLock {
            if let running = newChecks[file] { return running }
            let task = Task.detached(priority: .userInitiated) { () -> PhotoVerdict in
                guard let analysis = analyze(file) else { return .ok }
                return analysis.verdict
            }
            newChecks[file] = task
            return task
        }
        return await task.value
    }

    /// Vysledky pro vic novych fotek (po jedne, at Vision nebezi stokrat najednou).
    static func verdicts(newPhotos photos: [NewSpotPhoto]) async -> [URL: PhotoVerdict] {
        var result: [URL: PhotoVerdict] = [:]
        for photo in photos { result[photo.file] = await verdict(newPhoto: photo.file, isScreenshot: photo.isScreenshot) }
        return result
    }

    /// Zacne kontrolovat fotky hned po vyberu, nez se uzivatel rozhodne, co s nimi.
    static func prefetch(_ photos: [NewSpotPhoto]) {
        Task.detached(priority: .utility) { _ = await verdicts(newPhotos: photos) }
    }

    /// Zapomene kontroly smazanych docasnych fotek.
    static func forgetNew(_ files: [URL]) {
        newLock.withLock { for file in files { newChecks[file] = nil } }
    }

    /// Proc pri pridani: duvod a ze ven jdou jen fotky spotu (u screenshotu to rika uz duvod).
    static func addingNotice(_ reason: PhotoBlockReason) -> String {
        reason == .screenshot ? reason.why : "\(reason.why) \(String(localized: "Only photos of spots go public."))"
    }

    /// Hlaska po zablokovani: "Tohle nevypada jako spot" + proc + co se stane.
    static func notice(_ reasons: [PhotoBlockReason], keptLocally: Bool) -> String {
        guard let first = reasons.first else { return "" }
        let head = reasons.count == 1
            ? String(localized: "This doesn't look like a spot.")
            : String(localized: "\(CountText.photos(reasons.count)) don't look like a spot.")
        let tail = keptLocally
            ? String(localized: "Stays only with you, not in the community.")
            : String(localized: "Not sent.")
        return "\(head) \(first.why) \(tail)"
    }
}
