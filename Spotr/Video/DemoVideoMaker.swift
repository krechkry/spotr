#if DEBUG
import AVFoundation
import CoreGraphics
#if canImport(SwiftData)
import SwiftData
#endif

/// Vymyslene video na ukazku a zkouseni (jen Debug, `-demoVideos`): nebe, zem se schody a zabradlim
/// a kulicka "jezdec", ktera skace pres rail. Zadna skutecna data. Stejny kod pouziva i skript na Macu
/// (testovaci video s polohou a otocenim na vysku).
enum DemoVideoMaker {
    #if canImport(SwiftData) && os(iOS)
    /// `-demoVideos`: video u prvniho mojeho spotu podle jmena (na vysku, jako titulni), u ciziho spotu Letna
    /// (na sirku) a u mojeho zverejneneho spotu (s rozmazanym ctvercem uprostred jako verejna kopie, Vision
    /// v simulatoru nefunguje). Kazdy spot jen jednou.
    @MainActor static func attachDemo(in context: ModelContext) async {
        let spots = (try? context.fetch(FetchDescriptor<Spot>())) ?? []
        let mine = spots.filter { !$0.isCommunity }.sorted { $0.name < $1.name }.first
        let letna = spots.first { $0.isCommunity && $0.name.localizedCaseInsensitiveContains("Letn") }
        let published = spots.first { !$0.isCommunity && $0.isPublished && $0.id != mine?.id }
        let plan: [(Spot?, Bool, CGFloat)] = [(mine, true, 0.58), (letna, false, 0.1), (published, true, 0.33)]
        for (spot, portrait, hue) in plan {
            guard let spot, VideoRules.count(spot.photoIDs) == 0 else { continue }
            let raw = FileManager.default.temporaryDirectory.appending(path: "demo-\(UUID().uuidString).mov")
            defer { try? FileManager.default.removeItem(at: raw) }
            guard (try? await make(to: raw, seconds: 10, size: CGSize(width: 1920, height: 1080), portrait: portrait, hue: hue)) != nil,
                  let clip = await VideoClip.make(from: AVURLAsset(url: raw), range: VideoRules.window(start: 1, duration: 10))
            else { continue }
            let id = PhotoStore.saveVideo(clipAt: clip)
            VideoClip.discard(clip)
            guard let id, !spot.isDeleted else { continue }
            spot.photoIDs.insert(id, at: spot === mine ? 0 : min(1, spot.photoIDs.count))
            if !spot.isCommunity && spot.isPublished {
                spot.publishedPhotoIDs.append(id)
                let made = await PhotoStore.makePublicVideo(id, debugRegions: [CGRect(x: 0.3, y: 0.3, width: 0.4, height: 0.4)])
                print("Demo video: public copy for \(spot.name): \(made)")
            }
        }
        try? context.save()
    }
    #endif

    /// - Parameters:
    ///   - size: rozmery ulozenych snimku (na vysku ulozene nalezato jako z iPhonu, s `portrait`).
    ///   - portrait: priznak otoceni o 90 stupnu jako u videa natoceneho na vysku.
    ///   - location: poloha v metadatech (ISO 6709), at jde zkusit, ze se do Spotru nedostane.
    static func make(to url: URL, seconds: Double, size: CGSize, portrait: Bool = false, location: String? = nil, hue: CGFloat = 0.58) async throws {
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        if let location {
            let item = AVMutableMetadataItem()
            item.identifier = .quickTimeMetadataLocationISO6709
            item.value = location as NSString
            item.dataType = kCMMetadataBaseDataType_UTF8 as String
            writer.metadata = [item]
        }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: Int(size.width),
            AVVideoHeightKey: Int(size.height),
        ])
        if portrait { input.transform = CGAffineTransform(a: 0, b: 1, c: -1, d: 0, tx: size.height, ty: 0) }
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: Int(size.width),
            kCVPixelBufferHeightKey as String: Int(size.height),
        ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)
        let fps = 30.0
        let count = Int(seconds * fps)
        for frame in 0..<count {
            while !input.isReadyForMoreMediaData { try await Task.sleep(nanoseconds: 2_000_000) }
            guard let pool = adaptor.pixelBufferPool else { break }
            var buffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer)
            guard let buffer else { break }
            draw(into: buffer, size: size, time: Double(frame) / fps, portrait: portrait, hue: hue)
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: 30))
        }
        input.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed { throw writer.error ?? CocoaError(.fileWriteUnknown) }
    }

    private static func draw(into buffer: CVPixelBuffer, size: CGSize, time: Double, portrait: Bool, hue: CGFloat) {
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let ctx = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: Int(size.width), height: Int(size.height),
                                  bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        else { return }
        // Na vysku: kreslit do otoceneho platna, at je po otoceni vsechno rovne.
        var w = size.width, h = size.height
        if portrait {
            ctx.translateBy(x: size.width, y: 0)
            ctx.rotate(by: .pi / 2)
            swap(&w, &h)
        }
        func color(_ hue: CGFloat, _ sat: CGFloat, _ bri: CGFloat) -> CGColor {
            // HSB na RGB bez UIKitu (skript na Macu).
            let i = Int(hue * 6) % 6, f = hue * 6 - CGFloat(Int(hue * 6))
            let p = bri * (1 - sat), q = bri * (1 - f * sat), t = bri * (1 - (1 - f) * sat)
            let (r, g, b): (CGFloat, CGFloat, CGFloat) = [(bri, t, p), (q, bri, p), (p, bri, t), (p, q, bri), (t, p, bri), (bri, p, q)][i]
            return CGColor(red: r, green: g, blue: b, alpha: 1)
        }
        ctx.setFillColor(color(hue, 0.35, 0.95))
        ctx.fill(CGRect(x: 0, y: h * 0.35, width: w, height: h * 0.65))
        ctx.setFillColor(color(0.08, 0.1, 0.55))
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h * 0.35))
        // Schody.
        ctx.setFillColor(color(0.08, 0.05, 0.75))
        for step in 0..<5 {
            let x = w * 0.25 + CGFloat(step) * w * 0.1
            ctx.fill(CGRect(x: x, y: 0, width: w * 0.1, height: h * 0.35 - CGFloat(step) * h * 0.04))
        }
        // Zabradli.
        ctx.setStrokeColor(CGColor(red: 0.2, green: 0.2, blue: 0.22, alpha: 1))
        ctx.setLineWidth(max(w, h) * 0.012)
        ctx.move(to: CGPoint(x: w * 0.25, y: h * 0.47))
        ctx.addLine(to: CGPoint(x: w * 0.75, y: h * 0.31))
        ctx.strokePath()
        // Jezdec skace dokola (perioda 3 s).
        let phase = time.truncatingRemainder(dividingBy: 3) / 3
        let x = w * (0.1 + 0.8 * phase)
        let y = h * 0.42 + h * 0.25 * sin(.pi * phase)
        let r = min(w, h) * 0.06
        ctx.setFillColor(CGColor(red: 0.95, green: 0.3, blue: 0.2, alpha: 1))
        ctx.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        // Ukazatel casu nahore (sloupek podle sekundy), at jde videt orez.
        let second = Int(time)
        for i in 0...second {
            ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: i == second ? 1 : 0.55))
            ctx.fill(CGRect(x: w * 0.05 + CGFloat(i) * w * 0.06, y: h * 0.9, width: w * 0.04, height: h * 0.05))
        }
    }
}
#endif
