import MapKit
import UIKit

/// Jeden spot na mape: barevna tecka, nebo ikonka typu (`pin-<typ>` z asset katalogu), podle `MapZoomLevel` a `IconRoom`.
final class SpotAnnotationView: MKAnnotationView {
    static let reuseID = "spot"
    static let clusterID = "spots"

    private let dot = UIView()
    private let icon = UIImageView()
    /// Stitek Novy / Top vpravo nahore u ikonky.
    private let badgeView = UIImageView()
    private(set) var level: MapZoomLevel = .mid
    /// Ukazuje se ikonka (jinak tecka).
    private(set) var showsIcon = false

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
        badgeView.contentMode = .center
        addSubview(badgeView)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    /// `showsIcon` spocita mapa (`MapZoomLevel.showsIcon` a misto na obrazovce `IconRoom`).
    func configure(level: MapZoomLevel, showsIcon: Bool) {
        self.level = level
        self.showsIcon = showsIcon
        guard let spot = annotation as? SpotAnnotation else { return }
        var label = "\(spot.type.name), \(spot.name)"
        if spot.badge == .new { label += ", " + String(localized: "New") }
        if spot.badge == .top { label += ", " + String(localized: "Top") }
        if spot.badge == .draft { label += ", " + String(localized: "Work in progress") }
        accessibilityLabel = label
        // Shluky jen z dalky. Bliz se nic neslucuje, prekryvajici se spoty jsou tecky (viz `IconRoom`).
        clusteringIdentifier = level.clusters ? Self.clusterID : nil

        alpha = spot.isGone ? 0.45 : 1
        if showsIcon {
            dot.isHidden = true
            icon.isHidden = false
            icon.image = PinImages.icon(for: spot.type)
            frame.size = Self.pinSize
            icon.frame = bounds
            badgeView.image = PinImages.badge(spot.badge)
            badgeView.isHidden = badgeView.image == nil
            badgeView.frame = CGRect(x: bounds.width - 16, y: -4, width: 20, height: 20)
            // Hrot pinu ma byt presne na souradnici spotu.
            centerOffset = CGPoint(x: 0, y: Self.pinSize.height / 2 - Self.pinTipY)
            collisionMode = .rectangle
        } else {
            icon.isHidden = true
            badgeView.isHidden = true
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
        // Spoty nize na obrazovce (jizneji) prekryvaji ty vys, jako v nahledu. Nove a Top jsou navrch vsech.
        // Rozsah zPriority je 0 az 1000.
        let base = 300 - spot.coordinate.latitude
        zPriority = MKAnnotationViewZPriority(rawValue: Float(base + (spot.badge.isHighlight ? 400 : 0)))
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

    private static var badges: [PinBadge: UIImage] = [:]

    /// Kulaty stitek: modra jiskra = Novy, oranzova hvezda = Top.
    static func badge(_ badge: PinBadge) -> UIImage? {
        guard badge != .none else { return nil }
        if let cached = badges[badge] { return cached }
        let (symbol, color): (String, UIColor) = switch badge {
        case .top: ("star.fill", .systemOrange)
        case .draft: ("pencil", .systemGray)
        default: ("sparkles", .systemBlue)
        }
        let side: CGFloat = 20
        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { ctx in
            let rect = CGRect(x: 0, y: 0, width: side, height: side)
            UIColor.white.setFill()
            ctx.cgContext.fillEllipse(in: rect)
            color.setFill()
            ctx.cgContext.fillEllipse(in: rect.insetBy(dx: 2, dy: 2))
            let config = UIImage.SymbolConfiguration(pointSize: 9, weight: .heavy)
            if let glyph = UIImage(systemName: symbol, withConfiguration: config)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                glyph.draw(at: CGPoint(x: (side - glyph.size.width) / 2, y: (side - glyph.size.height) / 2))
            }
        }
        badges[badge] = image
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
