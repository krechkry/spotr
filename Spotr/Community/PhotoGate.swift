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
        /// "ok" nebo `PhotoBlockReason.rawValue`, s verzi pravidel ("2:food").
        var verdict: String?
    }

    /// Verze pravidel: po zmene prahu se fotky zkontroluji znovu.
    static let rulesVersion = 1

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
        if parts[1] == "ok" { return .ok }
        return PhotoBlockReason(rawValue: parts[1]).map { .blocked($0) }
    }

    static func store(_ verdict: PhotoVerdict, for id: String) {
        update { $0[id, default: Fact()].verdict = "\(rulesVersion):\(verdict.reason?.rawValue ?? "ok")" }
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
            return PhotoCheckRules.decide(labels: analysis.labels, largestFace: analysis.largestFace)
        }.value
        // Kdyz se rozpoznani nepovede (fotka jeste neni stazena, chyba Vision), fotka projde a nic se nezapamatuje.
        guard let result else { return .ok }
        PhotoFacts.store(result, for: id)
        return result
    }

    /// Rozdeli fotky na ty, co muzou do komunity, a ty, co ne.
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
    }

    /// Stitky a nejvetsi oblicej z fotky v souboru. Nil, kdyz to nejde (chybi soubor, Vision selhal).
    static func analyze(_ url: URL) -> Analysis? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let classify = VNClassifyImageRequest()
        let faces = VNDetectFaceRectanglesRequest()
        #if targetEnvironment(simulator)
        // Simulator nema Neural Engine ani GPU pro Vision ("Failed to create espresso context"): jen procesor.
        for request in [classify, faces] as [VNRequest] {
            for (stage, devices) in (try? request.supportedComputeStageDevices) ?? [:] {
                if let cpu = devices.first(where: { if case .cpu = $0 { return true } else { return false } }) {
                    request.setComputeDevice(cpu, for: stage)
                }
            }
        }
        #endif
        do {
            try VNImageRequestHandler(cgImage: image, options: [:]).perform([classify, faces])
        } catch {
            print("Photo check failed: \(error)")
            return nil
        }
        var labels: [String: Float] = [:]
        for observation in classify.results ?? [] where observation.confidence >= 0.02 {
            labels[observation.identifier] = observation.confidence
        }
        let largestFace = (faces.results ?? []).map { Double($0.boundingBox.width * $0.boundingBox.height) }.max() ?? 0
        return Analysis(labels: labels, largestFace: largestFace)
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
