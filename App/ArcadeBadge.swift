import SwiftUI

/// The little pictures for the newer games.
struct ArcadeBadge: View {
    var game: Game, size: CGFloat
    var body: some View {
        if game == .chess { ChessMan(c: "N").frame(width: size * 0.78, height: size * 0.78) } else {
            Canvas { g, s in g.scaleBy(x: s.width / 100, y: s.height / 100); draw(&g) }.frame(width: size, height: size)
        }
    }
    private func draw(_ g: inout GraphicsContext) {
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path { Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r) }
        func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
        func fill(_ p: Path, _ c: Color) { g.fill(p, with: .color(c)) }
        let round = { (w: CGFloat) in StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round) }
        switch game {
        case .four:
            for (x, y, c) in [(0, 2, 0), (1, 1, 0), (2, 0, 0), (0, 0, 1), (1, 2, 1), (2, 2, 1), (2, 1, 1), (0, 1, 2), (1, 0, 2)] { fill(dot(27 + CGFloat(x) * 23, 27 + CGFloat(y) * 23, 9.5), c < 2 ? Six.fill[c] : Ink.back) }
        case .cards:
            for (turn, c) in [(-16.0, 1), (0, 3), (16, 0)] {
                var h = g; h.translateBy(x: 50, y: 92); h.rotate(by: .degrees(turn)); h.translateBy(x: -50, y: -92)
                h.fill(box(34, 20, 34, 52, 7), with: .color(Six.fill[c])); h.stroke(box(34, 20, 34, 52, 7), with: .color(Ink.raise), lineWidth: 3)
                if c == 0 { h.fill(Symbol(c: 0).path(in: CGRect(x: 40, y: 35, width: 22, height: 22)), with: .color(Color(0x15122B))) }
            }
        case .ludo:
            for (i, p) in [(22.0, 22.0), (54, 22), (54, 54), (22, 54)].enumerated() { fill(box(p.0, p.1, 24, 24, 7), Six.fill[i]); fill(dot(p.0 + 12, p.1 + 12, 5), Ink.raise) }
        case .snakes:
            g.stroke(Drawing.path("M30 82 L48 20 M46 86 L64 24 M34 68 L50 72 M39 51 L55 55 M44 34 L60 38"), with: .color(Six.fill[2]), style: round(5))
            g.stroke(Drawing.path("M74 24 C94 36 58 48 72 60 C84 70 66 78 72 86"), with: .color(Six.fill[4]), style: round(8)); fill(dot(73, 23, 7), Six.fill[4])
        case .darts:
            for (r, c) in [(34.0, Six.fill[0]), (27, Ink.back), (20, Six.fill[1]), (13, Ink.back), (6, Six.fill[3])] { fill(dot(50, 50, r), c) }
            g.stroke(Drawing.path("M52 48 L78 22"), with: .color(.white), style: round(5))
        case .carrom:
            fill(box(18, 18, 64, 64, 8), Color(0xE9DDFB)); for (x, y) in [(24.0, 24.0), (76, 24), (24, 76), (76, 76)] { fill(dot(x, y, 6), Color(0x17142B)) }
            for (x, y, c) in [(50.0, 44.0, UInt32(0xFF6B81)), (39, 50, 0x26253D), (61, 50, 0xFFFFFF), (50, 56, 0x26253D), (50, 69, 0x5CC8FF)] { fill(dot(x, y, 6.5), Color(c)); g.stroke(dot(x, y, 6.5), with: .color(Color(0x7A5FC4)), lineWidth: 1) }
        default:
            fill(box(18, 18, 64, 64, 10), Color(0x1B2F4D)); g.stroke(Drawing.path("M39 18 L39 82 M61 18 L61 82 M18 39 L82 39 M18 61 L82 61"), with: .color(Color(0x35557F)), lineWidth: 2)
            fill(box(22, 43, 56, 14, 7), Color(0xB9B4FF)); fill(dot(50, 50, 9), Six.fill[5])
        }
    }
}
