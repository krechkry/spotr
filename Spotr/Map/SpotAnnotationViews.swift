import MapKit
import UIKit

/// Jeden spot na mape. Stredne je to barevna tecka, zblizka ikonka typu (`pin-<typ>` z asset katalogu).
final class SpotAnnotationView: MKAnnotationView {
    static let reuseID = "spot"
    static let clusterID = "spots"

    private let dot = UIView()
    private let icon = UIImageView()
    private(set) var level: MapZoomLevel = .mid

    /// Ikonka spotu: 40 bodu siroka, hrot pinu je v 75/84 vysky (viz `design/generate_icons.py`).
    static let pinSize = CGSize(width: 40, height: 40 * 84 / 72)
    static let pinTipY = pinSize.height * 75 / 84
    static let dotSize: CGFloat = 16
    /// Z dalky ma tecka vetsi neviditelny okraj, aby se spoty blizko sebe slucovaly do shluku.
    static let farCollisionSize: CGFloat = 34

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        collisionMode = .circle
        displayPriority = .required

        dot.layer.borderColor = UIColor.white.cgColor
        dot.layer.borderWidth = 3
        dot.layer.cornerRadius = Self.dotSize / 2
        dot.layer.shadowColor = UIColor.black.cgColor
        dot.layer.shadowOpacity = 0.28
        dot.layer.shadowRadius = 2.5
        dot.layer.shadowOffset = CGSize(width: 0, height: 2)
        addSubview(dot)

        icon.contentMode = .scaleAspectFit
        addSubview(icon)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    func configure(level: MapZoomLevel) {
        self.level = level
        guard let spot = annotation as? SpotAnnotation else { return }
        accessibilityLabel = "\(spot.type.name), \(spot.name)"
        // Z dalky se slucuji spoty blizko sebe, zblizka jen ikonky, ktere by se prekryvaly (husta mista jako
        // okoli Kongresoveho centra). Tecky stredne se neslucuji, jsou male a prekryv nevadi.
        clusteringIdentifier = level.clusters ? Self.clusterID : nil

        if level == .close {
            dot.isHidden = true
            icon.isHidden = false
            icon.image = PinImages.icon(for: spot.type)
            frame.size = Self.pinSize
            icon.frame = bounds
            // Hrot pinu ma byt presne na souradnici spotu.
            centerOffset = CGPoint(x: 0, y: Self.pinSize.height / 2 - Self.pinTipY)
            collisionMode = .rectangle
        } else {
            icon.isHidden = true
            dot.isHidden = false
            dot.backgroundColor = spot.type.category.uiColor
            let side = level == .far ? Self.farCollisionSize : Self.dotSize
            frame.size = CGSize(width: side, height: side)
            dot.frame = CGRect(
                x: (side - Self.dotSize) / 2, y: (side - Self.dotSize) / 2,
                width: Self.dotSize, height: Self.dotSize
            )
            centerOffset = .zero
            collisionMode = .circle
        }
        // Spoty nize na obrazovce (jizneji) prekryvaji ty vys, jako v nahledu. Rozsah zPriority je 0 az 1000.
        zPriority = MKAnnotationViewZPriority(rawValue: Float(300 - spot.coordinate.latitude))
    }
}

/// Shluk spotu z dalky: kolecko rozdelene podle podilu kategorii, uprostred pocet.
final class SpotClusterView: MKAnnotationView {
    static let reuseID = "cluster"

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        collisionMode = .circle
        displayPriority = .required
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 3)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    override func prepareForDisplay() {
        super.prepareForDisplay()
        configure()
    }

    func configure() {
        guard let cluster = annotation as? MKClusterAnnotation else { return }
        let types = cluster.memberAnnotations.compactMap { ($0 as? SpotAnnotation)?.type }
        let counts = SpotCategory.allCases.map { cat in (cat, types.filter { $0.category == cat }.count) }
        image = PinImages.cluster(counts: counts, total: types.count)
        accessibilityLabel = CountText.spots(types.count)
    }
}

/// Kresli a pamatuje si obrazky pinu, at se kazda ikonka vykresli jen jednou.
enum PinImages {
    private static var icons: [SpotType: UIImage] = [:]

    static func icon(for type: SpotType) -> UIImage? {
        if let cached = icons[type] { return cached }
        guard let source = UIImage(named: type.iconName) else { return nil }
        let image = UIGraphicsImageRenderer(size: SpotAnnotationView.pinSize).image { _ in
            source.draw(in: CGRect(origin: .zero, size: SpotAnnotationView.pinSize))
        }
        icons[type] = image
        return image
    }

    static func clusterDiameter(total: Int) -> CGFloat {
        min(64, 38 + CGFloat(total) * 2)
    }

    static func cluster(counts: [(SpotCategory, Int)], total: Int) -> UIImage {
        let d = clusterDiameter(total: total)
        let size = CGSize(width: d, height: d)
        return UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            let center = CGPoint(x: d / 2, y: d / 2)
            var start = -CGFloat.pi / 2
            for (cat, n) in counts where n > 0 {
                let end = start + CGFloat(n) / CGFloat(max(total, 1)) * 2 * .pi
                cg.move(to: center)
                cg.addArc(center: center, radius: d / 2, startAngle: start, endAngle: end, clockwise: false)
                cg.closePath()
                cg.setFillColor(cat.uiColor.cgColor)
                cg.fillPath()
                start = end
            }
            let inner = CGRect(x: 5, y: 5, width: d - 10, height: d - 10)
            cg.setFillColor(UIColor.white.cgColor)
            cg.fillEllipse(in: inner)

            let font = UIFont.systemFont(ofSize: total > 99 ? 13 : 15, weight: .heavy).rounded
            let text = "\(total)" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor(hex: 0x18212D),
            ]
            let ts = text.size(withAttributes: attrs)
            text.draw(at: CGPoint(x: (d - ts.width) / 2, y: (d - ts.height) / 2), withAttributes: attrs)
        }
    }
}

extension UIFont {
    /// Systemove pismo v zaoblene variante (SF Pro Rounded), umi cestinu.
    var rounded: UIFont {
        guard let descriptor = fontDescriptor.withDesign(.rounded) else { return self }
        return UIFont(descriptor: descriptor, size: pointSize)
    }
}
