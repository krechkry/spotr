import SwiftUI
import AVFoundation
import Photos

/// Orez delsiho videa na usek 8 s (od verze 1.1): nahore nahled useku dokola, dole pas snimku z celeho
/// videa a ramecek 8 s, ktery jde posouvat prstem. Pravidla v `VideoRules` (`clampStart`, `window`).
struct VideoTrimView: View {
    let assetID: String
    /// Dalsi video k orezu ceka: tlacitko Dalsi misto Hotovo.
    var hasNext = false
    var onDone: (Double) -> Void

    @State private var asset: AVAsset?
    @State private var duration: Double = 0
    @State private var start: Double = 0
    @State private var dragFrom: Double?
    @State private var frames: [UIImage] = []
    @State private var loop = TrimLoop()
    @State private var failed = false

    private static let frameCount = 10

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Color.black
                if let player = loop.player {
                    TrimPlayerView(player: player)
                } else if failed {
                    Text("Couldn't load the video.")
                        .foregroundStyle(.white)
                } else {
                    ProgressView().tint(.white)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .frame(maxHeight: .infinity)

            VStack(spacing: 8) {
                let window = VideoRules.window(start: start, duration: duration)
                Text("\(VideoRules.durationText(window.lowerBound)) to \(VideoRules.durationText(window.upperBound))")
                    .font(.headline.monospacedDigit())
                filmstrip
                    .frame(height: 58)
                Text("Drag the frame to choose up to \(Int(VideoRules.maxDuration)) seconds. Videos go without sound.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(16)
        .navigationTitle("Choose \(Int(VideoRules.maxDuration)) seconds")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(hasNext ? String(localized: "Next") : String(localized: "Done")) {
                    loop.stop()
                    onDone(VideoRules.clampStart(start, duration: duration))
                }
                .fontWeight(.bold)
                .disabled(asset == nil)
            }
        }
        .task(id: assetID) {
            await load()
            #if DEBUG
            // `-trimAutoDone [s]`: po 3 s posune ramecek na tolik sekund a sam potvrdi (zkouseni v simulatoru).
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-trimAutoDone") {
                let wanted = i + 1 < args.count ? Double(args[i + 1]) ?? 0 : 0
                try? await Task.sleep(for: .seconds(1.5))
                start = VideoRules.clampStart(wanted, duration: duration)
                loop.play(window: VideoRules.window(start: start, duration: duration))
                try? await Task.sleep(for: .seconds(2.5))
                loop.stop()
                onDone(start)
            }
            #endif
        }
        .onDisappear { loop.stop() }
    }

    private var filmstrip: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let share = duration > 0 ? min(VideoRules.maxDuration / duration, 1) : 1
            let frameWidth = width * share
            let x = duration > 0 ? width * start / duration : 0
            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    ForEach(Array(frames.enumerated()), id: \.offset) { _, image in
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: width / CGFloat(Self.frameCount), height: geo.size.height)
                            .clipped()
                    }
                }
                .frame(width: width, height: geo.size.height, alignment: .leading)
                .background(Color(uiColor: .secondarySystemFill))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                // Mimo usek ztmavene.
                Rectangle().fill(.black.opacity(0.45)).frame(width: max(x, 0))
                Rectangle().fill(.black.opacity(0.45))
                    .frame(width: max(width - x - frameWidth, 0))
                    .offset(x: x + frameWidth)
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.yellow, lineWidth: 4)
                    .frame(width: frameWidth, height: geo.size.height)
                    .contentShape(Rectangle())
                    .offset(x: x)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard duration > 0, width > 0 else { return }
                        let from = dragFrom ?? start
                        if dragFrom == nil { dragFrom = start; loop.pause() }
                        start = VideoRules.clampStart(from + Double(value.translation.width / width) * duration, duration: duration)
                        loop.show(start)
                    }
                    .onEnded { _ in
                        dragFrom = nil
                        loop.play(window: VideoRules.window(start: start, duration: duration))
                    }
            )
            .accessibilityElement()
            .accessibilityLabel("Part of the video")
            .accessibilityValue(VideoRules.durationText(start))
            .accessibilityAdjustableAction { direction in
                let step = direction == .increment ? 1.0 : -1.0
                start = VideoRules.clampStart(start + step, duration: duration)
                loop.play(window: VideoRules.window(start: start, duration: duration))
            }
        }
    }

    private func load() async {
        guard let loaded = await GalleryExport.avAsset(assetID),
              let seconds = try? await loaded.load(.duration).seconds, seconds > 0 else {
            failed = true
            return
        }
        asset = loaded
        duration = seconds
        start = 0
        loop.attach(loaded)
        loop.play(window: VideoRules.window(start: 0, duration: seconds))
        let generator = AVAssetImageGenerator(asset: loaded)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 200, height: 200)
        generator.requestedTimeToleranceBefore = CMTime(seconds: 0.5, preferredTimescale: 600)
        generator.requestedTimeToleranceAfter = CMTime(seconds: 0.5, preferredTimescale: 600)
        var images: [UIImage] = []
        for i in 0..<Self.frameCount {
            let time = CMTime(seconds: (Double(i) + 0.5) / Double(Self.frameCount) * seconds, preferredTimescale: 600)
            if let frame = try? await generator.image(at: time).image { images.append(UIImage(cgImage: frame)) }
        }
        frames = images
    }
}

/// Nahled useku dokola: po konci useku skok na jeho zacatek.
@Observable
final class TrimLoop {
    private(set) var player: AVPlayer?
    @ObservationIgnored private var observer: Any?
    @ObservationIgnored private var window: ClosedRange<Double> = 0...0

    func attach(_ asset: AVAsset) {
        let player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        player.isMuted = true
        player.actionAtItemEnd = .pause
        observer = player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.1, preferredTimescale: 600), queue: .main) { [weak self] time in
            guard let self, let player = self.player, player.rate > 0 else { return }
            if time.seconds >= self.window.upperBound - 0.05 { self.seek(self.window.lowerBound, play: true) }
        }
        self.player = player
    }

    func play(window: ClosedRange<Double>) {
        self.window = window
        seek(window.lowerBound, play: true)
    }

    /// Pri posouvani ramecku ukazat snimek na zacatku useku.
    func show(_ time: Double) {
        player?.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: CMTime(seconds: 0.2, preferredTimescale: 600))
    }

    func pause() { player?.pause() }

    func stop() {
        player?.pause()
        if let observer { player?.removeTimeObserver(observer) }
        observer = nil
    }

    private func seek(_ time: Double, play: Bool) {
        player?.seek(to: CMTime(seconds: time, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            if play { self?.player?.play() }
        }
    }
}

private struct TrimPlayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerLayerView {
        let view = PlayerLayerView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        return view
    }

    func updateUIView(_ view: PlayerLayerView, context: Context) {
        view.playerLayer.player = player
    }

    final class PlayerLayerView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
