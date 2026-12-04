// Pracovni ikona appky Spotr (krok 1.5), dokud nebude finalni art.
//
// Spusteni: swift design/generate_app_icon.swift
// Vystup: Spotr/Assets.xcassets/AppIcon.appiconset/AppIcon.png (1024 x 1024, bez pruhlednosti)
// a stejny obrazek design/app-icon.png pro nahled.
//
// Kresba: modre pozadi (barva Bedny / AccentColor), bily pin a v nem cervene kolecko
// s downrailem ze sady ikonek (design/generate_icons.py, typ rail-down).

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let here = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let repo = here.deletingLastPathComponent()

func rgb(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
)!
// Souradnice jako v SVG: nahore 0, dolu pribyva.
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: 1, y: -1)

// Pozadi: svisly prechod z modre do tmavsi modre.
let gradient = CGGradient(colorsSpace: space, colors: [rgb(0x3A8BEF), rgb(0x1A4FA8)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: CGFloat(size)), options: [])

// Pin: kruhova hlava a spicka dole.
let center = CGPoint(x: 512, y: 440)
let radius: CGFloat = 262
let tip = CGPoint(x: 512, y: 890)
let distance = tip.y - center.y
let spread = acos(radius / distance) // uhel mezi smerem ke spicce a bodem dotyku
let down = CGFloat.pi / 2             // smer ke spicce (v souradnicich s y dolu)
let pin = CGMutablePath()
pin.move(to: tip)
pin.addArc(center: center, radius: radius, startAngle: down - spread, endAngle: down + spread, clockwise: true)
pin.closeSubpath()

// Mekky stin pod pinem
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: 18), blur: 40, color: rgb(0x0A1F45, 0.45))
ctx.addPath(pin)
ctx.setFillColor(rgb(0xFFFFFF))
ctx.fillPath()
ctx.restoreGState()

// Cervene kolecko v hlave pinu
let inner: CGFloat = 196
ctx.addEllipse(in: CGRect(x: center.x - inner, y: center.y - inner, width: inner * 2, height: inner * 2))
ctx.setFillColor(rgb(0xE8413A))
ctx.fillPath()

// Downrail z ikonky rail-down (mrizka 48 x 48), zvetseny a vycentrovany do kolecka.
let scale: CGFloat = 7.4
let glyphCenter = CGPoint(x: 24, y: 23)
func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
    CGPoint(x: center.x + (x - glyphCenter.x) * scale, y: center.y + (y - glyphCenter.y) * scale)
}
ctx.setLineCap(.round)
ctx.setLineJoin(.round)

// Schody pod railem (kontext, poloprusvitne). Oproti ikonce kratsi, aby se vesly do kolecka.
let stairs: [(CGFloat, CGFloat)] = [(7, 34.5), (16.5, 34.5), (16.5, 31), (24, 31),
                                    (24, 27.5), (31.5, 27.5), (31.5, 24), (41, 24)]
ctx.beginPath()
ctx.addLines(between: stairs.map { p($0.0, $0.1) })
ctx.setStrokeColor(rgb(0xFFFFFF, 0.5))
ctx.setLineWidth(3 * scale)
ctx.strokePath()

// Rail s kulatymi konci
ctx.setStrokeColor(rgb(0xFFFFFF))
ctx.setLineWidth(4 * scale)
ctx.beginPath()
ctx.move(to: p(9, 25.4)); ctx.addLine(to: p(39, 11.1))
ctx.strokePath()

// Dve nohy s rovnym koncem. Dole stoji presne na horni hrane sveho schodu
// (cara schodu je 3 siroka, horni hrana je 1.5 nad jejim stredem):
// leva na spodnim schodu (y 34.5), prava na hornim (y 24). Nahore konci uvnitr railu.
ctx.setLineCap(.butt)
ctx.beginPath()
ctx.move(to: p(13, 23.5)); ctx.addLine(to: p(13, 34.5 - 1.5))
ctx.move(to: p(35, 13)); ctx.addLine(to: p(35, 24 - 1.5))
ctx.strokePath()

let image = ctx.makeImage()!

func write(_ url: URL) {
    let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, image, nil)
    guard CGImageDestinationFinalize(dest) else { fatalError("nejde zapsat \(url.path)") }
    print("zapsano \(url.path)")
}

let iconSet = repo.appendingPathComponent("Spotr/Assets.xcassets/AppIcon.appiconset")
write(iconSet.appendingPathComponent("AppIcon.png"))
write(here.appendingPathComponent("app-icon.png"))

let contents = """
{"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}

"""
try! contents.write(to: iconSet.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
