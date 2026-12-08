import Foundation
import ImageIO
import Vision
import CoreImage
import UniformTypeIdentifiers

/// Rozmazani obliceju ve verejne verzi fotky (od 2026-12-02). Krystof: "když tam bude člověk,
/// šlo by aby mu appka rozmazala obličej?" Jezdec na spotu nebo clovek v pozadi fotku nezablokuje,
/// jen se mu ve verejne kopii rozmaze obliceji (i postave z boku nebo zezadu hlava).
/// Bezi jen v telefonu (Vision), moje kopie v telefonu, v mem iCloudu i v crew zustava puvodni.
enum FaceBlur {
    /// Rezerva kolem obliceje (podil sirky a vysky na kazdou stranu), at nejde poznat ani brada a vlasy.
    static let facePadding: CGFloat = 0.45
    /// Hlava postavy bez nalezeneho obliceje: horni cast postavy (podil vysky).
    static let headShare: CGFloat = 0.24
    /// Kolik ctverecku pres oblast: malo = nejde poznat.
    static let blocksAcross: CGFloat = 6

    /// Oblasti k rozmazani v obrazku (0 az 1, pocatek vlevo dole jako ve Vision i Core Image).
    static func regions(in image: CGImage) -> [CGRect] {
        regions(VNImageRequestHandler(cgImage: image, options: [:]))
    }

    /// Oblasti ve snimku videa (od verze 1.1, `VideoExporter`).
    static func regions(in image: CIImage) -> [CGRect] {
        regions(VNImageRequestHandler(ciImage: image, options: [:]))
    }

    private static func regions(_ handler: VNImageRequestHandler) -> [CGRect] {
        let faces = VNDetectFaceRectanglesRequest()
        let humans = VNDetectHumanRectanglesRequest()
        humans.upperBodyOnly = false
        #if targetEnvironment(simulator)
        for request in [faces, humans] as [VNRequest] {
            for (stage, devices) in (try? request.supportedComputeStageDevices) ?? [:] {
                if let cpu = devices.first(where: { if case .cpu = $0 { return true } else { return false } }) {
                    request.setComputeDevice(cpu, for: stage)
                }
            }
        }
        #endif
        guard (try? handler.perform([faces, humans])) != nil else { return [] }
        let faceBoxes = (faces.results ?? []).map(\.boundingBox)
        var regions = faceBoxes.map { padded($0, by: facePadding) }
        for human in humans.results ?? [] {
            let box = human.boundingBox
            // Oblicej v postave uz je; jinak (z boku, zezadu, z dalky) hlava jako horni cast postavy.
            if faceBoxes.contains(where: { box.intersects($0) }) { continue }
            let height = box.height * headShare
            let width = min(box.width, max(height * 1.1, box.width * 0.6))
            let head = CGRect(x: box.midX - width / 2, y: box.maxY - height, width: width, height: height)
            regions.append(padded(head, by: 0.15))
        }
        return regions
    }

    /// Rozmaze oblasti (ctverecky a rozostreni, velikost podle oblasti).
    static func blur(_ image: CGImage, regions: [CGRect]) -> CGImage {
        guard !regions.isEmpty else { return image }
        let result = blurred(CIImage(cgImage: image), regions: regions)
        return context.createCGImage(result, from: result.extent) ?? image
    }

    /// Rozmazani v obrazu Core Image (fotka i snimek videa). Oblasti 0 az 1 vuci obrazu.
    static func blurred(_ original: CIImage, regions: [CGRect]) -> CIImage {
        guard !regions.isEmpty else { return original }
        let extent = original.extent
        var result = original
        for region in regions {
            let rect = CGRect(x: extent.minX + region.minX * extent.width, y: extent.minY + region.minY * extent.height,
                              width: region.width * extent.width, height: region.height * extent.height).intersection(extent)
            guard !rect.isEmpty else { continue }
            let block = max(4, max(rect.width, rect.height) / blocksAcross)
            let blurred = original.clampedToExtent()
                .applyingFilter("CIPixellate", parameters: [kCIInputScaleKey: block, kCIInputCenterKey: CIVector(x: rect.minX, y: rect.minY)])
                .applyingGaussianBlur(sigma: block * 0.5)
                .cropped(to: rect)
            result = blurred.composited(over: result)
        }
        return result.cropped(to: extent)
    }

    private static let context = CIContext(options: [.cacheIntermediates: false])

    /// Najde oblicej a postavy ve `file` a rozmaze je tam i v `alsoIn` (mensi nahled stejne fotky).
    /// Soubory se prepisou jako JPEG. Vraci pocet rozmazanych oblasti.
    @discardableResult
    static func blurFile(_ file: URL, alsoIn others: [URL] = [], quality: CGFloat = 0.72, regions given: [CGRect]? = nil) -> Int {
        guard let image = load(file) else { return 0 }
        // `given`: pevne oblasti jen pro ladeni v simulatoru (Vision tam nefunguje).
        let found = given ?? regions(in: image)
        guard !found.isEmpty else { return 0 }
        write(blur(image, regions: found), to: file, quality: quality)
        for other in others {
            if let small = load(other) { write(blur(small, regions: found), to: other, quality: quality) }
        }
        return found.count
    }

    private static func load(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private static func write(_ image: CGImage, to url: URL, quality: CGFloat) {
        guard let target = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        CGImageDestinationFinalize(target)
    }

    private static func padded(_ rect: CGRect, by share: CGFloat) -> CGRect {
        rect.insetBy(dx: -rect.width * share, dy: -rect.height * share)
    }
}
