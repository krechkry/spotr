import SwiftUI

/// Jemne confetti pri novem levelu: par desitek papirku v barvach z mapy vyleti kousek nahoru,
/// spadne a do dvou a pul sekundy zmizi. Bez knihoven, kresli se v `Canvas`.
/// Kdo ma zapnute Omezit pohyb, confetti nevidi (hlida volajici).
struct Confetti: View {
    let start: Date
    /// Odkud papirky vyleti (shora, v bodech).
    var originY: Double = 0
    var count = 34
    static let duration = 2.4

    private let pieces: [Piece]

    init(start: Date, originY: Double = 0, count: Int = 34) {
        self.start = start
        self.originY = originY
        self.count = count
        var random = ConfettiRandom(seed: 7)
        let colors = [SpotrColors.rail, SpotrColors.box, SpotrColors.drop, SpotrColors.trans]
        pieces = (0..<count).map { i in
            Piece(x: random.next(in: 0.08...0.92),
                  vx: random.next(in: -90...90),
                  vy: random.next(in: -180 ... -50),
                  fall: random.next(in: 110...190),
                  spin: random.next(in: 4...10) * (i.isMultiple(of: 2) ? 1 : -1),
                  turn: random.next(in: 0...(2 * .pi)),
                  sway: random.next(in: 6...16),
                  size: random.next(in: 5...8),
                  isDot: i % 5 == 0,
                  color: colors[i % colors.count],
                  delay: random.next(in: 0...0.3))
        }
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                guard t >= 0, t < Self.duration else { return }
                for piece in pieces { draw(piece, at: t - piece.delay, in: &context, size: size) }
            }
        }
    }

    private func draw(_ piece: Piece, at t: Double, in context: inout GraphicsContext, size: CGSize) {
        guard t > 0 else { return }
        // Vzduch papirky brzdi: po vystrelu uz padaji pomalu (110 az 190 bodu za sekundu)
        // a houpou se do stran.
        let drag = 1 - exp(-2.2 * t)
        let settle = 560 / piece.fall
        let fall = piece.fall * (t - (1 - exp(-settle * t)) / settle)
        let x = piece.x * size.width + piece.vx * drag / 2.2 + sin(t * 3 + piece.turn) * piece.sway
        let y = originY + piece.vy * drag / 2.2 + fall
        let fade = min(1, max(0, (Self.duration - piece.delay - t) / 0.7))
        let appear = min(1, t / 0.12)
        var c = context
        c.opacity = fade * appear
        c.translateBy(x: x, y: y)
        c.rotate(by: .radians(piece.turn + piece.spin * t * 0.4))
        if piece.isDot {
            let d = piece.size * 0.8
            c.fill(Path(ellipseIn: CGRect(x: -d / 2, y: -d / 2, width: d, height: d)), with: .color(piece.color))
        } else {
            // Papirek se toci: zuzuje se a rozsiruje, jako by se otacel ve vzduchu.
            let w = piece.size * max(0.15, abs(cos(piece.spin * t)))
            let h = piece.size * 1.6
            c.fill(Path(roundedRect: CGRect(x: -w / 2, y: -h / 2, width: w, height: h), cornerRadius: 1), with: .color(piece.color))
        }
    }

    private struct Piece {
        let x, vx, vy, fall, spin, turn, sway, size: Double
        let isDot: Bool
        let color: Color
        let delay: Double
    }
}

/// Stejna nahoda pokazde (confetti vypada vzdycky stejne uhledne, zadne nahodne shluky).
private struct ConfettiRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 6364136223846793005 &+ 1442695040888963407 }

    mutating func next(in range: ClosedRange<Double>) -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        let unit = Double(state >> 11) / Double(1 << 53)
        return range.lowerBound + unit * (range.upperBound - range.lowerBound)
    }
}
