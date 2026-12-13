import SwiftUI
import UIKit

/// Fotky pres celou obrazovku: priblizeni dvema prsty nebo dvojitym tuknutim, mezi fotkami
/// se posouva do stran, zavira se krizkem nebo tahem dolu.
///
/// Fotky se nacitaji az pri zobrazeni (`load`), at se vic velkych fotek nedrzi v pameti najednou.
struct PhotoViewer: View {
    let count: Int
    var startIndex = 0
    /// Nacte fotku s danym poradim (muze trvat, vola se mimo hlavni vlakno).
    let load: @Sendable (Int) -> UIImage?
    /// Video na dane strance (id a jak ho ukazat), nil = fotka. Od verze 1.1.
    var video: (Int) -> ViewerVideo? = { _ in nil }
    var onClose: () -> Void

    @State private var index = 0
    @State private var dragDown: CGFloat = 0
    /// Priblizena fotka: tah prstem posouva fotku, nezavira.
    @State private var isZoomed = false

    var body: some View {
        ZStack(alignment: .top) {
            Color.black
                .opacity(1 - min(dragDown / 400, 0.6))
                .ignoresSafeArea()
            TabView(selection: $index) {
                ForEach(0..<count, id: \.self) { i in
                    ViewerPage(index: i, load: load) { zoomed in
                        if i == index { isZoomed = zoomed }
                    }
                    // Video pres celou obrazovku: cele, potichu a dokola, hraje jen zobrazene.
                    .overlay {
                        switch video(i) {
                        case .stored(let id, let shown):
                            SpotVideo(id: id, shown: shown, gravity: .resizeAspect, isActive: i == index)
                                .ignoresSafeArea()
                        case .file(let url):
                            if i == index {
                                LoopingVideoPlayer(url: url, gravity: .resizeAspect)
                                    .allowsHitTesting(false)
                                    .ignoresSafeArea()
                            }
                        case nil:
                            EmptyView()
                        }
                    }
                    .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: count > 1 ? .automatic : .never))
            .ignoresSafeArea()
            .offset(y: dragDown)
            .simultaneousGesture(closeDrag, including: isZoomed ? .subviews : .all)
            HStack {
                if count > 1 {
                    Text("\(index + 1) / \(count)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.black.opacity(0.4), in: Capsule())
                }
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 17, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(.black.opacity(0.4), in: Circle())
                }
                .accessibilityLabel("Close photo")
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .opacity(dragDown > 0 ? 0 : 1)
        }
        .fontDesign(.rounded)
        .statusBarHidden()
        .onAppear { index = min(max(startIndex, 0), max(count - 1, 0)) }
    }

    /// Tah dolu zavre fotku (jen kdyz neni priblizena, to si ohlida scroll view uvnitr).
    private var closeDrag: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                guard value.translation.height > 0, abs(value.translation.height) > abs(value.translation.width) else { return }
                dragDown = value.translation.height
            }
            .onEnded { value in
                if value.translation.height > 140 || value.predictedEndTranslation.height > 400 {
                    onClose()
                } else {
                    withAnimation(.spring(duration: 0.25)) { dragDown = 0 }
                }
            }
    }
}

/// Video v prohlizeci: ulozene u spotu, nebo docasny orezany klip pri pridani.
enum ViewerVideo {
    case stored(id: String, shown: PhotoShown)
    case file(URL)

    /// Video ze seznamu fotek spotu.
    static func of(_ id: String, shown: PhotoShown) -> ViewerVideo? {
        VideoRules.isVideo(id) ? .stored(id: id, shown: shown) : nil
    }

    /// Docasny klip pri pridani spotu.
    static func of(file: URL) -> ViewerVideo? {
        VideoRules.isVideoFile(file) ? .file(file) : nil
    }
}

private struct ViewerPage: View {
    let index: Int
    let load: @Sendable (Int) -> UIImage?
    var onZoom: (Bool) -> Void
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                ZoomableImage(image: image, onZoom: onZoom)
            } else {
                ProgressView().tint(.white)
            }
        }
        .task {
            let i = index, load = load
            image = await Task.detached(priority: .userInitiated) { load(i) }.value
        }
    }
}

/// Obrazek v UIScrollView: priblizeni dvema prsty a dvojitym tuknutim.
private struct ZoomableImage: UIViewRepresentable {
    let image: UIImage
    var onZoom: (Bool) -> Void

    func makeUIView(context: Context) -> ZoomScrollView {
        let view = ZoomScrollView(image: image)
        view.onZoom = onZoom
        return view
    }

    func updateUIView(_ view: ZoomScrollView, context: Context) {
        view.onZoom = onZoom
        view.setImage(image)
    }
}

final class ZoomScrollView: UIScrollView, UIScrollViewDelegate {
    private let imageView = UIImageView()
    var onZoom: (Bool) -> Void = { _ in }
    private var lastBoundsSize: CGSize = .zero

    init(image: UIImage) {
        super.init(frame: .zero)
        delegate = self
        minimumZoomScale = 1
        maximumZoomScale = 5
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        backgroundColor = .clear
        imageView.contentMode = .scaleAspectFit
        imageView.image = image
        addSubview(imageView)
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTap)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) neni potreba") }

    func setImage(_ image: UIImage) {
        guard imageView.image !== image else { return }
        imageView.image = image
        lastBoundsSize = .zero
        setNeedsLayout()
    }

    /// Obrazek velky presne na sirku nebo vysku obrazovky (bez cernych pruhu kolem),
    /// aby se pri priblizeni neposouvalo do prazdna.
    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.size != lastBoundsSize || imageView.bounds.isEmpty {
            lastBoundsSize = bounds.size
            setZoomScale(1, animated: false)
            let size = fittedSize()
            imageView.frame = CGRect(origin: .zero, size: size)
            contentSize = size
        }
        centerImage()
    }

    private func fittedSize() -> CGSize {
        guard let image = imageView.image, image.size.width > 0, image.size.height > 0,
              bounds.width > 0, bounds.height > 0 else { return bounds.size }
        let scale = min(bounds.width / image.size.width, bounds.height / image.size.height)
        return CGSize(width: image.size.width * scale, height: image.size.height * scale)
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerImage()
        onZoom(zoomScale > 1.01)
    }

    /// Pri oddaleni drzi obrazek uprostred.
    private func centerImage() {
        let x = max((bounds.width - contentSize.width) / 2, 0)
        let y = max((bounds.height - contentSize.height) / 2, 0)
        contentInset = UIEdgeInsets(top: y, left: x, bottom: y, right: x)
    }

    @objc private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if zoomScale > 1 {
            setZoomScale(1, animated: true)
        } else {
            let point = gesture.location(in: imageView)
            let size = CGSize(width: bounds.width / 3, height: bounds.height / 3)
            zoom(to: CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height), animated: true)
        }
    }
}
