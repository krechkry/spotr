import SwiftUI
import AVFoundation
import UIKit

/// Video spotu na karte a pres celou obrazovku (od verze 1.1). Pod nim je vzdy plakat (`StoredPhoto`),
/// video se nacte az pri zobrazeni a hraje jen to, na ktere jezdec zrovna kouka: potichu a dokola.
struct SpotVideo: View {
    let id: String
    var shown: PhotoShown = .original
    var gravity: AVLayerVideoGravity = .resizeAspectFill
    /// Hraje jen aktivni (zobrazena stranka karty nebo prohlizece).
    var isActive = true

    @State private var file: URL?

    var body: some View {
        ZStack {
            if let file, isActive {
                LoopingVideoPlayer(url: file, gravity: gravity)
                    .transition(.opacity)
            }
        }
        .allowsHitTesting(false)
        // Video z iCloudu nebo z verejne databaze muze dorazit pozdeji.
        .task(id: "\(id)|\(isActive)|\(CloudSync.shared.photoRevision + Community.shared.photoRevision)") {
            guard isActive else { return }
            let id = id, shown = shown
            let found = await Task.detached(priority: .userInitiated) { PhotoStore.videoFile(id, shown: shown) }.value
            if found == nil {
                Community.shared.requestVideo(id, shown: shown)
            } else if shown == .publicCopy, found == PhotoStore.videoURL(id) {
                // Zatim original, rozmazana verejna kopie se stahne (zverejneno z jineho telefonu).
                Community.shared.requestVideo(id, shown: shown)
            }
            if found != file { withAnimation(.easeOut(duration: 0.2)) { file = found } }
        }
    }
}

/// Znacka videa na nahledu (karta, Upravit, moderace).
struct VideoBadge: View {
    var compact = false

    var body: some View {
        Image(systemName: "video.fill")
            .font(.system(size: compact ? 10 : 12, weight: .bold))
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 5 : 7)
            .padding(.vertical, compact ? 3 : 4)
            .background(.black.opacity(0.5), in: Capsule())
            .accessibilityLabel("Video")
    }
}

/// Prehravac bez ovladani: potichu, dokola (`AVPlayerLooper`). Zastavi se, kdyz zmizi z obrazovky.
struct LoopingVideoPlayer: UIViewRepresentable {
    let url: URL
    var gravity: AVLayerVideoGravity = .resizeAspectFill

    func makeUIView(context: Context) -> LoopingPlayerView {
        let view = LoopingPlayerView()
        view.play(url, gravity: gravity)
        return view
    }

    func updateUIView(_ view: LoopingPlayerView, context: Context) {
        view.play(url, gravity: gravity)
    }

    static func dismantleUIView(_ view: LoopingPlayerView, coordinator: ()) {
        view.stop()
    }
}

final class LoopingPlayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    private var player: AVQueuePlayer?
    private var looper: AVPlayerLooper?
    private var current: URL?

    func play(_ url: URL, gravity: AVLayerVideoGravity) {
        playerLayer.videoGravity = gravity
        guard url != current else { return }
        stop()
        current = url
        let player = AVQueuePlayer()
        player.isMuted = true
        // Video ze Spotru zvuk nema, ale at nikdy nezastavi hudbu, co jezdec zrovna posloucha.
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.audiovisualBackgroundPlaybackPolicy = .pauses
        looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        playerLayer.player = player
        self.player = player
        player.play()
    }

    func stop() {
        player?.pause()
        looper?.disableLooping()
        looper = nil
        player = nil
        playerLayer.player = nil
        current = nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil { player?.pause() } else { player?.play() }
    }
}
