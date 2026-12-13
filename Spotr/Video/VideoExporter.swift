import AVFoundation
import CoreImage
import ImageIO
import UniformTypeIdentifiers

/// Export videa pro Spotr (od verze 1.1): usek do 8 s, kratsi strana 720, HEVC (kdyz telefon neumi, H.264),
/// nejvys 30 snimku za sekundu, bez zvukove stopy a bez metadat (zadna poloha v souboru).
///
/// Snimky se ctou a znovu zapisuji (`AVAssetReader` a `AVAssetWriter`), otoceni z telefonu se rovnou
/// zapece do obrazu, takze video na vysku zustane na vysku i bez priznaku otoceni. Do noveho souboru
/// jde jen obraz: zvuk ani metadata originalu (GPS, model telefonu) se vubec nectou.
/// Verejna kopie navic rozmaze obliceje v kazdem snimku (`FaceBlur`).
enum VideoExporter {
    enum ExportError: Error { case noVideoTrack, cannotRead, cannotWrite, failed }

    struct Result {
        /// Prvni snimek videa (plakat), uz otoceny a zmenseny.
        let poster: CGImage?
        let duration: Double
        let size: CGSize
    }

    /// Vyexportuje `range` (sekundy, nil = cele) z `asset` do `output` (.mp4, prepise se).
    /// - Parameters:
    ///   - blurFaces: rozmazat obliceje a hlavy postav (verejna kopie).
    ///   - debugRegions: pevne oblasti k rozmazani misto Vision (jen ukazka v simulatoru).
    static func export(asset: AVAsset, range: ClosedRange<Double>?, to output: URL, blurFaces: Bool = false,
                       debugRegions: [CGRect]? = nil) async throws -> Result {
        do {
            return try await run(asset: asset, range: range, output: output, codec: .hevc, blurFaces: blurFaces, debugRegions: debugRegions)
        } catch ExportError.cannotWrite {
            // Starsi telefon nebo simulator bez HEVC kodovani: H.264 (o neco vetsi soubor).
            return try await run(asset: asset, range: range, output: output, codec: .h264, blurFaces: blurFaces, debugRegions: debugRegions)
        }
    }

    private static func run(asset: AVAsset, range: ClosedRange<Double>?, output: URL, codec: AVVideoCodecType,
                            blurFaces: Bool, debugRegions: [CGRect]?) async throws -> Result {
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw ExportError.noVideoTrack }
        let (natural, transform) = try await track.load(.naturalSize, .preferredTransform)
        let total = try await asset.load(.duration).seconds
        let orientation = orientation(of: transform)
        let upright = orientation == .left || orientation == .right ? CGSize(width: natural.height, height: natural.width) : natural
        let size = VideoRules.outputSize(natural: upright)
        guard size.width > 0 else { throw ExportError.cannotRead }
        let window = range ?? 0...max(total, 0)
        let start = CMTime(seconds: window.lowerBound, preferredTimescale: 600)
        let length = CMTime(seconds: min(window.upperBound - window.lowerBound, VideoRules.maxDuration), preferredTimescale: 600)

        let reader: AVAssetReader
        do { reader = try AVAssetReader(asset: asset) } catch { throw ExportError.cannotRead }
        reader.timeRange = CMTimeRange(start: start, duration: length)
        let readerOutput = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ])
        readerOutput.alwaysCopiesSampleData = false
        guard reader.canAdd(readerOutput) else { throw ExportError.cannotRead }
        reader.add(readerOutput)

        try? FileManager.default.removeItem(at: output)
        let writer: AVAssetWriter
        do { writer = try AVAssetWriter(outputURL: output, fileType: .mp4) } catch { throw ExportError.cannotWrite }
        // Zadna metadata (poloha, telefon, datum) do souboru.
        writer.metadata = []
        writer.shouldOptimizeForNetworkUse = true
        let settings: [String: Any] = [
            AVVideoCodecKey: codec,
            AVVideoWidthKey: Int(size.width),
            AVVideoHeightKey: Int(size.height),
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: codec == .hevc ? VideoRules.bitRate : VideoRules.bitRate * 3 / 2,
                AVVideoExpectedSourceFrameRateKey: Int(VideoRules.maxFrameRate),
                AVVideoMaxKeyFrameIntervalKey: Int(VideoRules.maxFrameRate),
            ],
        ]
        guard writer.canApply(outputSettings: settings, forMediaType: .video) else { throw ExportError.cannotWrite }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: Int(size.width),
            kCVPixelBufferHeightKey as String: Int(size.height),
        ])
        guard writer.canAdd(input) else { throw ExportError.cannotWrite }
        writer.add(input)

        guard reader.startReading() else { throw ExportError.cannotRead }
        guard writer.startWriting() else { reader.cancelReading(); throw ExportError.cannotWrite }
        writer.startSession(atSourceTime: .zero)

        let pump = FramePump(reader: reader, output: readerOutput, input: input, adaptor: adaptor, start: start, size: size,
                             orientation: orientation, blurFaces: blurFaces, debugRegions: debugRegions)
        let queue = DispatchQueue(label: "cz.krechler.spotr.video-export")
        let ok: Bool = await withCheckedContinuation { continuation in
            input.requestMediaDataWhenReady(on: queue) {
                if pump.pump() { return }
                input.markAsFinished()
                continuation.resume(returning: !pump.failed && reader.status == .completed)
            }
        }
        guard ok, pump.written > 0 else {
            writer.cancelWriting()
            reader.cancelReading()
            try? FileManager.default.removeItem(at: output)
            // Prvni snimek se nezapsal: nejspis kodek (HEVC v simulatoru), zkusit jiny.
            throw pump.written == 0 ? ExportError.cannotWrite : ExportError.failed
        }
        await writer.finishWriting()
        guard writer.status == .completed else {
            try? FileManager.default.removeItem(at: output)
            throw ExportError.failed
        }
        return Result(poster: pump.poster, duration: pump.lastTime ?? 0, size: size)
    }

    /// Otoceni videa z telefonu (preferredTransform) jako otoceni obrazku.
    static func orientation(of t: CGAffineTransform) -> CGImagePropertyOrientation {
        switch (t.a.rounded(), t.b.rounded(), t.c.rounded(), t.d.rounded()) {
        case (0, 1, -1, 0): .right
        case (0, -1, 1, 0): .left
        case (-1, 0, 0, -1): .down
        case (-1, 0, 0, 1): .upMirrored
        case (1, 0, 0, -1): .downMirrored
        default: .up
        }
    }

    /// Plakat (prvni snimek) jako JPEG bez metadat.
    static func writePoster(_ image: CGImage, to url: URL) -> Bool {
        guard let target = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.8] as CFDictionary)
        return CGImageDestinationFinalize(target)
    }
}

/// Prenos snimku ze cteni do zapisu (bezi na fronte exportu, jeden snimek za druhym).
private final class FramePump: @unchecked Sendable {
    let reader: AVAssetReader
    let output: AVAssetReaderTrackOutput
    let input: AVAssetWriterInput
    let adaptor: AVAssetWriterInputPixelBufferAdaptor
    let start: CMTime
    let size: CGSize
    let orientation: CGImagePropertyOrientation
    let blurFaces: Bool
    let debugRegions: [CGRect]?

    private let context = CIContext(options: [.cacheIntermediates: false])
    private(set) var poster: CGImage?
    private(set) var lastTime: Double?
    private(set) var written = 0
    private(set) var failed = false
    /// Obliceje: hledaji se jen v kazdem par-tem snimku, oblasti z posledniho hledani a z toho pred nim
    /// se rozmazou v kazdem snimku (pohyb mezi hledanim).
    private var frameIndex = 0
    private var regions: [CGRect] = []
    private var previousRegions: [CGRect] = []
    static let detectEvery = 5

    init(reader: AVAssetReader, output: AVAssetReaderTrackOutput, input: AVAssetWriterInput,
         adaptor: AVAssetWriterInputPixelBufferAdaptor, start: CMTime, size: CGSize, orientation: CGImagePropertyOrientation,
         blurFaces: Bool, debugRegions: [CGRect]?) {
        self.reader = reader
        self.output = output
        self.input = input
        self.adaptor = adaptor
        self.start = start
        self.size = size
        self.orientation = orientation
        self.blurFaces = blurFaces
        self.debugRegions = debugRegions
    }

    /// Zapise snimky, dokud zapis staci. True = pokracovat pozdeji, false = konec (hotovo nebo chyba).
    func pump() -> Bool {
        while input.isReadyForMoreMediaData {
            guard reader.status == .reading, let sample = output.copyNextSampleBuffer() else { return false }
            guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
            let time = (CMSampleBufferGetPresentationTimeStamp(sample) - start).seconds
            guard time >= -0.001, time <= VideoRules.maxDuration + 0.001 else { continue }
            guard VideoRules.keepsFrame(time: time, lastKept: lastTime) else { continue }
            var image = CIImage(cvPixelBuffer: buffer).oriented(orientation)
            image = image.transformed(by: CGAffineTransform(translationX: -image.extent.minX, y: -image.extent.minY))
            image = image.transformed(by: CGAffineTransform(scaleX: size.width / image.extent.width, y: size.height / image.extent.height))
            if blurFaces { image = blur(image) }
            guard let pool = adaptor.pixelBufferPool else { failed = true; return false }
            var target: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
            guard let target else { failed = true; return false }
            context.render(image, to: target)
            if poster == nil { poster = context.createCGImage(image, from: CGRect(origin: .zero, size: size)) }
            guard adaptor.append(target, withPresentationTime: CMTime(seconds: max(time, 0), preferredTimescale: 600)) else {
                failed = true
                return false
            }
            written += 1
            lastTime = max(time, 0)
        }
        return true
    }

    private func blur(_ image: CIImage) -> CIImage {
        if let debugRegions { return FaceBlur.blurred(image, regions: debugRegions) }
        if frameIndex % Self.detectEvery == 0 {
            previousRegions = regions
            regions = FaceBlur.regions(in: image)
        }
        frameIndex += 1
        return FaceBlur.blurred(image, regions: regions + previousRegions)
    }
}
