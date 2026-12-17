import Foundation
import ImageIO
import Vision
import CoreML
import AVFoundation

/// Co appka vi o ulozene fotce navic: jestli byl original screenshot a vysledek kontroly pro komunitu.
/// Jen v telefonu (soubor vedle fotek), nesynchronizuje se a nikam se neposila. Poloha fotky tu neni.
enum PhotoFacts {
    struct Fact: Codable {
        var screenshot: Bool?
        /// Original nemel zadne udaje fotoaparatu (`PhotoOrigin.noCamera`, od 2026-12-02).
        var noCamera: Bool?
        /// Fotka pridana v appce (z galerie, fotaku, Sdilet > Spotr).
        var own: Bool?
        /// Fotka z importovane mapy (od 2026-12-05 jde do komunity jako ostatni, `PhotoOwnership` jen pro parovani).
        var imported: Bool?
        /// `PhotoVerdict.code` s verzi pravidel ("2:food", "2:ok", sporne "2:?home").
        var verdict: String?
        /// Jezdec prebil filtr: "Je to spot, poslat ke schvaleni" (od verze 1.2, `PhotoOverrule`).
        /// Plati i po zmene pravidel (`rulesVersion`), blok z filtru se pak pocita jako sporny.
        var overruled: Bool?
    }

    /// Verze pravidel: po zmene prahu se fotky zkontroluji znovu.
    /// 6 (2026-12-06): fotky z importu uz nejsou sporne jen kvuli chybejicim udajum fotoaparatu.
    static let rulesVersion = 6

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

    static func markNoCamera(_ id: String) {
        update { $0[id, default: Fact()].noCamera = true }
    }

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

    static func markOverruled(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        update { all in for id in ids { all[id, default: Fact()].overruled = true } }
    }

    static func isOverruled(_ id: String) -> Bool { fact(id)?.overruled == true }

    static func forget(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        update { all in for id in ids { all[id] = nil } }
    }
}

/// Kontrola fotky pred tim, nez pujde do komunity: screenshot z metadat a rozpoznani obrazku
/// pres Apple Vision primo v telefonu (offline, nic se nikam neposila). Rozhoduje `PhotoCheckRules`.
enum PhotoGate {
    /// Vysledek pro ulozenou fotku (podle id), z mezipameti nebo nove spocitany.
    /// Fotka, u ktere jezdec filtr prebil (`PhotoFacts.isOverruled`), je misto bloku sporna (`PhotoOverrule`).
    static func verdict(for id: String) async -> PhotoVerdict {
        PhotoOverrule.verdict(await filterVerdict(for: id), overruled: PhotoFacts.isOverruled(id))
    }

    /// Co rika samotny filtr (bez prebiti jezdcem).
    private static func filterVerdict(for id: String) async -> PhotoVerdict {
        if let cached = PhotoFacts.cachedVerdict(id) { return cached }
        // Video (od verze 1.1): par snimku z videa, vysledek podle `VideoRules.combine`.
        if VideoRules.isVideo(id) {
            guard PhotoStore.hasVideo(id), let result = await analyzeVideo(PhotoStore.videoURL(id)) else { return .ok }
            PhotoFacts.store(result, for: id)
            return result
        }
        let url = PhotoStore.url(for: id, .full)
        let screenshot = PhotoFacts.isScreenshot(id)
        let fact = PhotoFacts.fact(id)
        let noCamera = PhotoCheckRules.countsNoCamera(fact?.noCamera == true, imported: fact?.imported == true)
        let result = await Task.detached(priority: .userInitiated) { () -> PhotoVerdict? in
            if screenshot { return .blocked(.screenshot) }
            guard let analysis = analyze(url) else { return nil }
            return analysis.verdict(noCameraInfo: noCamera)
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
        /// Radky rozpoznaneho textu jako podil plochy obrazku (jen u fotek bez znaku spotu, jinak 0).
        var textArea: Double = 0

        func verdict(noCameraInfo: Bool) -> PhotoVerdict {
            PhotoCheckRules.decide(labels: labels, largestFace: largestFace, largestPerson: largestPerson, peopleArea: peopleArea,
                                   textArea: textArea, noCameraInfo: noCameraInfo)
        }
    }

    /// Stitky a nejvetsi oblicej z fotky v souboru. Nil, kdyz to nejde (chybi soubor, Vision selhal).
    static func analyze(_ url: URL) -> Analysis? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return analyze(image, orientation: orientation(of: source))
    }

    /// Stitky a obliceje z obrazku v pameti (napr. zmensena fotka z galerie pri parovani, `GalleryPairing`).
    static func analyze(_ image: CGImage, orientation: CGImagePropertyOrientation) -> Analysis? {
        let classify = VNClassifyImageRequest()
        let faces = VNDetectFaceRectanglesRequest()
        let humans = VNDetectHumanRectanglesRequest()
        humans.upperBodyOnly = false
        // Text (od 2026-12-02): presny rezim, rychly cte "1111" a "llll" v kazdem zabradli.
        let text = VNRecognizeTextRequest()
        text.recognitionLevel = .accurate
        text.usesLanguageCorrection = true
        #if targetEnvironment(simulator)
        // Simulator nema Neural Engine ani GPU pro Vision ("Failed to create espresso context"): jen procesor.
        for request in [classify, faces, humans, text] as [VNRequest] {
            for (stage, devices) in (try? request.supportedComputeStageDevices) ?? [:] {
                if let cpu = devices.first(where: { if case .cpu = $0 { return true } else { return false } }) {
                    request.setComputeDevice(cpu, for: stage)
                }
            }
        }
        #endif
        // Original z fotaku je ulozeny nalezato s priznakem otoceni: Vision ho musi videt tak, jak byl vyfocen.
        let handler = VNImageRequestHandler(cgImage: image, orientation: orientation, options: [:])
        do {
            try handler.perform([classify, faces, humans])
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
        var analysis = Analysis(labels: labels, largestFace: largestFace, largestPerson: people.max() ?? 0, peopleArea: people.reduce(0, +))
        // Text jen u fotek bez znaku spotu (u nich se pravidlo textu nepouziva): setri cas u bezne fotky spotu.
        if !PhotoCheckRules.spotLabels.contains(where: { (labels[$0] ?? 0) >= PhotoCheckRules.rescueThreshold }),
           (try? handler.perform([text])) != nil {
            analysis.textArea = textArea(text.results ?? [])
        }
        return analysis
    }

    /// Video: `VideoRules.checkFrames` snimku rovnomerne z videa, kazdy jako fotka, dohromady `VideoRules.combine`.
    /// Nil, kdyz video nejde precist nebo se zadny snimek nepovede (pak projde, jako u fotek).
    static func analyzeVideo(_ url: URL) async -> PhotoVerdict? {
        let asset = AVURLAsset(url: url)
        guard let duration = try? await asset.load(.duration).seconds, duration > 0 else { return nil }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 1024, height: 1024)
        var verdicts: [PhotoVerdict] = []
        for time in VideoRules.sampleTimes(duration: duration) {
            guard let frame = try? await generator.image(at: CMTime(seconds: time, preferredTimescale: 600)).image,
                  let analysis = analyze(frame, orientation: .up) else { continue }
            verdicts.append(analysis.verdict(noCameraInfo: false))
        }
        return verdicts.isEmpty ? nil : VideoRules.combine(verdicts)
    }

    /// Plocha radku textu (podil obrazku). Jen radky s aspon dvema pismeny nebo cislicemi a rozumnou jistotou.
    static func textArea(_ lines: [VNRecognizedTextObservation]) -> Double {
        let area = lines.reduce(0.0) { sum, line in
            guard let best = line.topCandidates(1).first, best.confidence >= 0.3,
                  best.string.filter({ $0.isLetter || $0.isNumber }).count >= 2 else { return sum }
            return sum + Double(line.boundingBox.width * line.boundingBox.height)
        }
        return min(area, 1)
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
    /// Nove fotky (docasne originaly), u kterych jezdec filtr prebil. `PhotoStore.save(imageAt:)` to pak
    /// zapise k ulozene fotce (`PhotoFacts.overruled`), at se nemusi prenaset kazdym ukladanim zvlast.
    private static var overruledNew: Set<URL> = []

    /// "Je to spot, poslat ke schvaleni" u nove fotky, ktera jeste neni ulozena.
    static func overrule(newPhotos files: [URL]) {
        newLock.withLock { overruledNew.formUnion(files) }
    }

    static func isOverruled(newPhoto file: URL) -> Bool {
        newLock.withLock { overruledNew.contains(file) }
    }

    /// Kontrola nove fotky pri pridani (docasny original, jeste neni v `PhotoStore`).
    /// Screenshot se pozna z metadat, zbytek Vision. Kdyz rozpoznani selze, fotka projde.
    /// Prebita fotka (`overrule(newPhotos:)`) je misto bloku sporna.
    static func verdict(newPhoto file: URL, origin: PhotoOrigin) async -> PhotoVerdict {
        PhotoOverrule.verdict(await filterVerdict(newPhoto: file, origin: origin), overruled: isOverruled(newPhoto: file))
    }

    private static func filterVerdict(newPhoto file: URL, origin: PhotoOrigin) async -> PhotoVerdict {
        if origin == .screenshot { return .blocked(.screenshot) }
        let task: Task<PhotoVerdict, Never> = newLock.withLock {
            if let running = newChecks[file] { return running }
            let task = Task.detached(priority: .userInitiated) { () -> PhotoVerdict in
                if VideoRules.isVideoFile(file) { return await analyzeVideo(file) ?? .ok }
                guard let analysis = analyze(file) else { return .ok }
                return analysis.verdict(noCameraInfo: origin == .noCamera)
            }
            newChecks[file] = task
            return task
        }
        return await task.value
    }

    /// Vysledky pro vic novych fotek (po jedne, at Vision nebezi stokrat najednou).
    static func verdicts(newPhotos photos: [NewSpotPhoto]) async -> [URL: PhotoVerdict] {
        var result: [URL: PhotoVerdict] = [:]
        for photo in photos { result[photo.file] = await verdict(newPhoto: photo.file, origin: photo.origin) }
        return result
    }

    /// Zacne kontrolovat fotky hned po vyberu, nez se uzivatel rozhodne, co s nimi.
    static func prefetch(_ photos: [NewSpotPhoto]) {
        Task.detached(priority: .utility) { _ = await verdicts(newPhotos: photos) }
    }

    /// Zapomene kontroly smazanych docasnych fotek.
    static func forgetNew(_ files: [URL]) {
        newLock.withLock {
            for file in files {
                newChecks[file] = nil
                overruledNew.remove(file)
            }
        }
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
