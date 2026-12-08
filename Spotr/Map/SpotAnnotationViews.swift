import MapKit
import UIKit

/// Jeden spot na mape: barevna tecka, nebo ikonka typu (`pin-<typ>` z asset katalogu), podle `MapZoomLevel` a `IconRoom`.
final class SpotAnnotationView: MKAnnotationView {
    static let reuseID = "spot"
    static let clusterID = "spots"

    /// Obal tecky, ikonky a stitku: zvetsuje se u vybraneho spotu (otevrena karta, od 1.0.1).
    /// Zvetseni je na obalu, ne na celem pinu: `transform` pinu pouziva doskoceni a `frame` pinu se meni.
    private let content = UIView()
    private let dot = UIView()
    private let icon = UIImageView()
    /// Stitek Novy / Top vpravo nahore u ikonky.
    private let badgeView = UIImageView()
    /// Spot je vybrany (otevrena karta): pin je o kousek vetsi a navrch.
    private(set) var isPicked = false
    /// O kolik se vybrany spot zvetsi.
    static let pickedScale: CGFloat = 1.3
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
        // Stin s pevnym tvarem: bez nej ho system u kazde tecky dopocitava pri kazdem snimku.
        dot.layer.shadowPath = UIBezierPath(ovalIn: CGRect(x: 0, y: 0, width: Self.dotSize, height: Self.dotSize)).cgPath
        addSubview(content)
        content.addSubview(dot)

        icon.contentMode = .scaleAspectFit
        content.addSubview(icon)
        badgeView.contentMode = .center
        content.addSubview(badgeView)
        isAccessibilityElement = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    /// Popis pro VoiceOver az pri cteni: preklad typu u tisicu pinu pri kazdem zobrazeni brzdil mapu.
    override var accessibilityLabel: String? {
        get {
            guard let spot = annotation as? SpotAnnotation else { return nil }
            var label = "\(spot.type.name), \(spot.name)"
            if spot.badge == .new { label += ", " + String(localized: "New") }
            if spot.badge == .top { label += ", " + String(localized: "Top") }
            if spot.badge == .draft { label += ", " + String(localized: "Work in progress") }
            return label
        }
        set {}
    }

    /// `showsIcon` spocita mapa (`MapZoomLevel.showsIcon` a misto na obrazovce `IconRoom`).
    func configure(level: MapZoomLevel, showsIcon: Bool) {
        self.level = level
        self.showsIcon = showsIcon
        guard let spot = annotation as? SpotAnnotation else { return }
        // Shluky jen z dalky. Bliz se nic neslucuje, prekryvajici se spoty jsou tecky (viz `IconRoom`).
        clusteringIdentifier = level.clusters ? Self.clusterID : nil

        alpha = spot.isGone ? 0.45 : 1
        if showsIcon {
            dot.isHidden = true
            icon.isHidden = false
            icon.image = PinImages.icon(for: spot.type)
            frame.size = Self.pinSize
            layoutContent(anchor: CGPoint(x: 0.5, y: Self.pinTipY / Self.pinSize.height))
            icon.frame = content.bounds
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
            layoutContent(anchor: CGPoint(x: 0.5, y: 0.5))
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
        zPriority = isPicked ? .max : MKAnnotationViewZPriority(rawValue: Float(base + (spot.badge.isHighlight ? 400 : 0)))
    }

    /// Obal pres cely pin. Zvetsuje se kolem hrotu ikonky (spot zustane na miste), u tecky kolem stredu.
    private func layoutContent(anchor: CGPoint) {
        let scale = content.transform
        content.transform = .identity
        content.layer.anchorPoint = anchor
        content.bounds = CGRect(origin: .zero, size: bounds.size)
        content.center = CGPoint(x: bounds.width * anchor.x, y: bounds.height * anchor.y)
        content.transform = scale
    }

    /// Vybrany spot (otevrena karta): lehce zvetsit s kratkou animaci, po zavreni karty zpet.
    func setPicked(_ picked: Bool, animated: Bool) {
        guard picked != isPicked else { return }
        isPicked = picked
        if let spot = annotation as? SpotAnnotation {
            let base = 300 - spot.coordinate.latitude
            zPriority = picked ? .max : MKAnnotationViewZPriority(rawValue: Float(base + (spot.badge.isHighlight ? 400 : 0)))
        }
        let target = picked ? CGAffineTransform(scaleX: Self.pickedScale, y: Self.pickedScale) : .identity
        guard animated, !UIAccessibility.isReduceMotionEnabled else {
            content.transform = target
            return
        }
        UIView.animate(withDuration: 0.32, delay: 0, usingSpringWithDamping: 0.62, initialSpringVelocity: 0.6,
                       options: [.allowUserInteraction, .beginFromCurrentState]) {
            self.content.transform = target
        }
    }

    override func prepareForReuse() {
        super.prepareForReuse()
        isPicked = false
        content.layer.removeAllAnimations()
        content.transform = .identity
    }
}

/// Shluk spotu z dalky: kolecko s barevnym okrajem rozdelenym podle podilu kategorii, uprostred pocet.
/// Bez kresleni obrazku pro kazdy shluk (2026-12-07, byla to nejvetsi brzda mapy s tisici spotu):
/// bile kolecko je obrazek z pameti (jen par velikosti), okraj jsou hotove vrstvy, kterym se nastavi
/// zacatek a konec oblouku, a pocet je textova vrstva.
final class SpotClusterView: MKAnnotationView {
    static let reuseID = "cluster"
    /// Sirka barevneho okraje.
    static let ringWidth: CGFloat = 5

    private let arcs: [CAShapeLayer] = SpotCategory.allCases.map { _ in CAShapeLayer() }
    private let countLayer = CATextLayer()
    private var memberCount = 0
    private var diameter: CGFloat = 0
    private static let fonts = (small: UIFont.systemFont(ofSize: 13, weight: .heavy).rounded,
                                large: UIFont.systemFont(ofSize: 15, weight: .heavy).rounded)

    override init(annotation: MKAnnotation?, reuseIdentifier: String?) {
        super.init(annotation: annotation, reuseIdentifier: reuseIdentifier)
        collisionMode = .circle
        displayPriority = .required
        layer.shadowColor = UIColor.black.cgColor
        layer.shadowOpacity = 0.25
        layer.shadowRadius = 4
        layer.shadowOffset = CGSize(width: 0, height: 3)
        isAccessibilityElement = true
        let still: [String: CAAction] = ["strokeStart": NSNull(), "strokeEnd": NSNull(), "hidden": NSNull(),
                                         "path": NSNull(), "bounds": NSNull(), "position": NSNull(), "contents": NSNull()]
        for (arc, category) in zip(arcs, SpotCategory.allCases) {
            arc.fillColor = nil
            arc.strokeColor = category.uiColor.cgColor
            arc.lineWidth = Self.ringWidth
            arc.actions = still
            layer.addSublayer(arc)
        }
        countLayer.foregroundColor = UIColor(hex: 0x18212D).cgColor
        countLayer.alignmentMode = .center
        countLayer.contentsScale = UIScreen.main.scale
        countLayer.actions = still
        layer.addSublayer(countLayer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not used") }

    override func prepareForDisplay() {
        super.prepareForDisplay()
        configure()
    }

    /// Vola se hned pri vytvoreni (`viewFor`): podle velikosti MapKit pocita rozestupy shluku.
    func configure() {
        guard let cluster = annotation as? MKClusterAnnotation else { return }
        var perCategory: [SpotCategory: Int] = [:]
        var total = 0
        for case let spot as SpotAnnotation in cluster.memberAnnotations {
            perCategory[spot.type.category, default: 0] += 1
            total += 1
        }
        memberCount = total
        resize(to: PinImages.clusterDiameter(total: total))
        let parts = ClusterPie.parts(SpotCategory.allCases.map { perCategory[$0] ?? 0 })
        for (arc, part) in zip(arcs, parts) {
            arc.isHidden = part.end <= part.start
            arc.strokeStart = part.start
            arc.strokeEnd = part.end
        }
        let font = total > 99 ? Self.fonts.small : Self.fonts.large
        let text = "\(total)"
        if countLayer.string as? String != text || countLayer.fontSize != font.pointSize {
            countLayer.font = font
            countLayer.fontSize = font.pointSize
            countLayer.string = text
            countLayer.frame = CGRect(x: 0, y: (diameter - font.lineHeight) / 2, width: diameter, height: font.lineHeight)
        }
    }

    /// Velikost se meni jen u malych shluku (do 13 spotu), cesty se pocitaji jen pri zmene.
    private func resize(to d: CGFloat) {
        guard d != diameter else { return }
        diameter = d
        image = PinImages.clusterDisc(diameter: d)
        let rect = CGRect(x: 0, y: 0, width: d, height: d)
        // Oblouk po stredu okraje, od 12 hodin po smeru hodinovych rucicek.
        let ring = UIBezierPath(arcCenter: CGPoint(x: d / 2, y: d / 2), radius: (d - Self.ringWidth) / 2,
                                startAngle: -.pi / 2, endAngle: 1.5 * .pi, clockwise: true).cgPath
        for arc in arcs {
            arc.frame = rect
            arc.path = ring
        }
        // Stin s pevnym tvarem (kolecko), at se nepocita z pruhlednosti obrazku.
        layer.shadowPath = UIBezierPath(ovalIn: rect).cgPath
        countLayer.string = nil
    }

    override var accessibilityLabel: String? {
        get { CountText.spots(memberCount) }
        set {}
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

    private static var discs: [CGFloat: UIImage] = [:]

    /// Bile kolecko shluku dane velikosti (barevny okraj a pocet jsou vrstvy nad nim, `SpotClusterView`).
    static func clusterDisc(diameter d: CGFloat) -> UIImage {
        if let cached = discs[d] { return cached }
        let image = UIGraphicsImageRenderer(size: CGSize(width: d, height: d)).image { ctx in
            UIColor.white.setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 0, y: 0, width: d, height: d))
        }
        discs[d] = image
        return image
    }
}

/// Podily barev na okraji shluku: pro kazdou kategorii zacatek a konec oblouku (0 az 1, od 12 hodin).
enum ClusterPie {
    static func parts(_ counts: [Int]) -> [(start: Double, end: Double)] {
        let total = counts.reduce(0, +)
        guard total > 0 else { return counts.map { _ in (0, 0) } }
        var done = 0
        return counts.map { n in
            let start = Double(done) / Double(total)
            done += n
            return (start, Double(done) / Double(total))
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
