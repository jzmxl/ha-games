import SwiftUI

/// Moves counters square by square and rolls the dice before it.
final class Walker: ObservableObject {
    struct Spot: Equatable { var x = 0.0, y = 0.0, k = 1.0 }
    @Published var at: [Int: Spot] = [:]
    @Published var top = -1
    @Published var die = 1
    @Published var rolling = false
    private var run = 0, last = "", jumps: Ticker?
    /// `rolled`: the dice was thrown for this move. `moved`: a counter walks.
    func show(_ s: ArcSnap, rolled: Bool, moved: Bool, calm: Bool) {
        let key = "\(s.id)/\(s.m)", list = Token.list(s.v["T"]), face = max(1, min(6, s.v["die"].int ?? 1)); if face > 0, s.v["die"].int ?? 0 == 0 { if last.isEmpty { die = 1 } }
        guard key != last else { return }
        let first = last.isEmpty || s.fresh; last = key; run += 1; let n = run; jumps = nil; rolling = false
        let rest = { [weak self] (slow: Double) in guard let self, n == self.run else { return }; withAnimation(.easeInOut(duration: slow)) { for t in list { self.at[t.id] = Spot(x: t.x, y: t.y, k: t.k) } }; self.top = -1 }
        guard !first, !calm else { if s.v["die"].int ?? 0 > 0 { die = face }; rest(0); return }
        var wait = 0.0
        if rolled { wait = 0.48; rolling = true; jumps = Ticker(every: 0.07) { [weak self] in self?.die = .random(in: 1...6) }; after(wait) { [weak self] in guard let self, n == self.run else { return }; self.jumps = nil; self.rolling = false; self.die = face } } else if s.v["die"].int ?? 0 > 0 { die = face }
        guard moved, let w = Walk(s.v["path"]) else { return after(wait) { rest(0.2) } }
        for t in list where t.id != w.id && t.id != w.back { withAnimation(.easeInOut(duration: 0.2)) { at[t.id] = Spot(x: t.x, y: t.y, k: t.k) } }
        top = w.id; let step = 0.165
        for (i, p) in w.steps.enumerated() {
            let slide = w.slide && i == w.steps.count - 1
            after(wait + Double(i) * step + (slide ? 0.26 : 0)) { [weak self] in
                guard let self, n == self.run else { return }
                withAnimation(.easeInOut(duration: slide ? 0.45 : 0.15)) { self.at[w.id] = Spot(x: p.0, y: p.1, k: 1.12) }; Host.fx(slide ? .jump : .tick)
            }
        }
        after(wait + Double(w.steps.count) * step + (w.slide ? 0.74 : 0.06)) { rest(0.2) }
    }
}
struct DieFace: View {
    var n: Int
    private static let pips: [[Int]] = [[], [4], [0, 8], [0, 4, 8], [0, 2, 6, 8], [0, 2, 4, 6, 8], [0, 2, 3, 5, 6, 8]]
    var body: some View {
        Canvas { g, size in
            let s = size.width; g.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: s * 0.22), with: .color(Color(0xF1EEFF)))
            for p in DieFace.pips[max(0, min(6, n))] { let x = s * (0.26 + CGFloat(p % 3) * 0.24), y = s * (0.26 + CGFloat(p / 3) * 0.24), r = s * 0.095; g.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(Color(0x2B2160))) }
        }.aspectRatio(1, contentMode: .fit)
    }
}
struct DieButton: View {
    @ObservedObject var walker: Walker
    var ready: Bool, roll: () -> Void
    var body: some View {
        Button { if ready { roll() } else { Host.toast("Wait for your go") } } label: {
            DieFace(n: walker.die).frame(width: 62, height: 62).rotationEffect(.degrees(walker.rolling ? Double(walker.die) * 9 - 30 : 0)).offset(y: walker.rolling ? -5 : 0)
                .overlay { if ready, !walker.rolling { RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Ink.warn, lineWidth: 4).padding(-6) } }
        }.buttonStyle(Press()).frame(height: 76).accessibilityLabel(ready ? "Roll the dice" : "Dice showing \(walker.die)")
    }
}
private struct Pawn: View {
    var c: Int, u: CGFloat, lit: Bool
    @State private var glow = false
    var body: some View {
        ZStack {
            if lit { Circle().stroke(.white, lineWidth: u * 0.09).frame(width: u * 1.04, height: u * 1.04).opacity(glow ? 0.4 : 1).animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true), value: glow).onAppear { glow = true } }
            Circle().fill(Six.edge[c % 6]).frame(width: u * 0.8, height: u * 0.8).offset(y: u * 0.04)
            Circle().fill(Six.fill[c % 6]).frame(width: u * 0.74, height: u * 0.74)
            Circle().stroke(Six.edge[c % 6], lineWidth: u * 0.08).frame(width: u * 0.4, height: u * 0.4)
        }
    }
}

// MARK: ludo
struct LudoBoard: View {
    @ObservedObject var play: ArcadePlay
    @StateObject private var walker = Walker()
    @State private var before = ""
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        let s = play.s, list = Token.list(s.v["T"])
        VStack(spacing: 8) {
            GeometryReader { g in
                let side = min(g.size.width, g.size.height), u = side / 15
                ZStack(alignment: .topLeading) {
                    LudoSquares().frame(width: side, height: side)
                    ForEach(list) { t in
                        let p = walker.at[t.id] ?? .init(x: t.x, y: t.y, k: t.k)
                        Button { if t.can { play.move(.int(t.i)) } } label: { Pawn(c: t.c, u: u, lit: t.can && !walker.rolling).frame(width: u * 1.5, height: u * 1.5).contentShape(Circle()) }.buttonStyle(.plain)
                            .scaleEffect(p.k).position(x: p.x * u, y: p.y * u).zIndex(walker.top == t.id ? 9 : t.can ? 5 : 1).allowsHitTesting(t.can)
                            .accessibilityLabel("\(PlayCard.colours[t.c % 4]) counter \(t.i + 1)\(t.can ? ", you can move it" : "")")
                    }
                }.frame(width: side, height: side).frame(maxWidth: .infinity, maxHeight: .infinity)
            }.aspectRatio(1, contentMode: .fit)
            DieButton(walker: walker, ready: s.v["roll"].bool ?? false) { play.move("roll") }
        }
        .onAppear { step() }.onChange(of: "\(s.id)/\(s.m)") { _ in step() }
    }
    private func step() {
        let p = play.s.v["path"], walk = p.isNull ? "" : p.text, new = !walk.isEmpty && walk != before, thrown = (play.s.v["die"].int ?? 0) > 0 && !new
        walker.show(play.s, rolled: thrown, moved: new, calm: calm); before = walk
    }
}
private struct LudoSquares: View {
    private static let board = Engine.about["ludo"]?.board ?? .null
    var body: some View {
        Canvas { g, size in
            let u = size.width / 15, b = LudoSquares.board
            func at(_ j: JSON) -> (CGFloat, CGFloat) { (CGFloat(j[0].double ?? 0) * u, CGFloat(j[1].double ?? 0) * u) }
            func square(_ j: JSON, _ c: Color) { let (x, y) = at(j); g.fill(Path(roundedRect: CGRect(x: x + u * 0.04, y: y + u * 0.04, width: u * 0.92, height: u * 0.92), cornerRadius: u * 0.16), with: .color(c)) }
            g.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: u * 0.6), with: .color(Color(0x1A1C2D)))
            for (c, y) in (b["yards"].arr ?? []).enumerated() {
                let (x0, y0) = at(y)
                g.fill(Path(roundedRect: CGRect(x: x0 + u * 0.1, y: y0 + u * 0.1, width: u * 5.8, height: u * 5.8), cornerRadius: u * 0.9), with: .color(Six.fill[c].opacity(0.32)))
                g.fill(Path(roundedRect: CGRect(x: x0 + u, y: y0 + u, width: u * 4, height: u * 4), cornerRadius: u * 1.1), with: .color(Ink.back))
                for k in 0..<4 { let cx = x0 + u * CGFloat(2 + k % 2 * 2), cy = y0 + u * CGFloat(2 + k / 2 * 2), r = u * 0.55; g.fill(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(Six.fill[c].opacity(0.28))) }
            }
            let safe = Set((b["safe"].arr ?? []).compactMap(\.int))
            for (i, p) in (b["ring"].arr ?? []).enumerated() {
                let own = i % 13 == 0; square(p, own ? Six.fill[i / 13 % 4] : Color(0x34375A))
                if safe.contains(i) {
                    let (x, y) = at(p); var star = Path()
                    for k in 0..<10 { let a = Double(k) * .pi / 5 - .pi / 2, r = u * (k % 2 == 1 ? 0.14 : 0.33), q = CGPoint(x: x + u / 2 + CGFloat(cos(a)) * r, y: y + u / 2 + CGFloat(sin(a)) * r); if k == 0 { star.move(to: q) } else { star.addLine(to: q) } }
                    star.closeSubpath(); g.fill(star, with: .color(own ? Color(0x15122B) : Color(0x8B8FBF)))
                }
            }
            for (c, l) in (b["lanes"].arr ?? []).enumerated() { for p in l.arr ?? [] { square(p, Six.fill[c]) } }
            let corners: [[(CGFloat, CGFloat)]] = [[(6, 6), (7.5, 7.5), (6, 9)], [(6, 6), (7.5, 7.5), (9, 6)], [(9, 6), (7.5, 7.5), (9, 9)], [(6, 9), (7.5, 7.5), (9, 9)]]
            for (c, t) in corners.enumerated() { var p = Path(); p.move(to: CGPoint(x: t[0].0 * u, y: t[0].1 * u)); p.addLine(to: CGPoint(x: t[1].0 * u, y: t[1].1 * u)); p.addLine(to: CGPoint(x: t[2].0 * u, y: t[2].1 * u)); p.closeSubpath(); g.fill(p, with: .color(Six.fill[c])); g.stroke(p, with: .color(Color(0x1A1C2D)), lineWidth: u * 0.08) }
        }.accessibilityHidden(true)
    }
}

// MARK: snakes and ladders
struct SnakesBoard: View {
    @ObservedObject var play: ArcadePlay
    @StateObject private var walker = Walker()
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        let s = play.s, list = Token.list(s.v["T"])
        VStack(spacing: 8) {
            GeometryReader { g in
                // Counters wait in a strip on the left before they start.
                let side = min(g.size.width / 10.9, g.size.height / 10), u = side
                ZStack(alignment: .topLeading) {
                    SnakeSquares().frame(width: u * 10, height: u * 10).offset(x: u * 0.9)
                    ForEach(list) { t in
                        let p = walker.at[t.id] ?? .init(x: t.x, y: t.y, k: t.k)
                        Pawn(c: t.c, u: u, lit: false).frame(width: u, height: u).scaleEffect(p.k).position(x: (p.x + 0.9) * u, y: p.y * u).zIndex(walker.top == t.id ? 9 : 1)
                            .accessibilityElement().accessibilityLabel("\(s.seats.indices.contains(t.id) ? s.seats[t.id].name : ""), \(s.extra(t.id))")
                    }
                }.frame(width: u * 10.9, height: u * 10, alignment: .topLeading).frame(maxWidth: .infinity, maxHeight: .infinity)
            }.aspectRatio(1.09, contentMode: .fit)
            DieButton(walker: walker, ready: s.v["roll"].bool ?? false) { play.move("roll") }
        }
        .onAppear { walker.show(s, rolled: false, moved: false, calm: true) }.onChange(of: "\(s.id)/\(s.m)") { _ in walker.show(play.s, rolled: true, moved: true, calm: calm) }
    }
}
private struct SnakeSquares: View {
    private static let links = (Engine.about["snakes"]?.board["links"].arr ?? []).map { l in (from: l[0].int ?? 0, to: l[1].int ?? 0, a: CGPoint(x: l[2][0].double ?? 0, y: l[2][1].double ?? 0), z: CGPoint(x: l[3][0].double ?? 0, y: l[3][1].double ?? 0)) }
    var body: some View {
        Canvas { g, size in
            let u = size.width / 10, pink = Color(0xF58DB8), dark = Color(0x8E3A63), green = Ink.good
            for n in 1...100 {
                let r = (n - 1) / 10, i = (n - 1) % 10, x = r % 2 == 1 ? 9 - i : i, y = 9 - r
                g.fill(Path(roundedRect: CGRect(x: (CGFloat(x) + 0.03) * u, y: (CGFloat(y) + 0.03) * u, width: u * 0.94, height: u * 0.94), cornerRadius: u * 0.13), with: .color(n == 100 ? Ink.warn : (x + y) % 2 == 1 ? Ink.raise : Color(0x363A60)))
                g.draw(Text("\(n)").font(.soft(u * 0.25, .semibold)).foregroundColor(n == 100 ? Color(0x2B1D00) : Ink.dim), at: CGPoint(x: (CGFloat(x) + 0.1) * u, y: (CGFloat(y) + 0.07) * u), anchor: .topLeading)
            }
            g.scaleBy(x: u, y: u)
            func bar(_ a: CGPoint, _ b: CGPoint, _ w: CGFloat) { var p = Path(); p.move(to: a); p.addLine(to: b); g.stroke(p, with: .color(green), style: StrokeStyle(lineWidth: w, lineCap: .round)) }
            for l in SnakeSquares.links where l.to > l.from {
                let dx = l.z.x - l.a.x, dy = l.z.y - l.a.y, d = hypot(dx, dy), ux = dx / d, uy = dy / d, px = -uy * 0.17, py = ux * 0.17
                bar(CGPoint(x: l.a.x + px, y: l.a.y + py), CGPoint(x: l.z.x + px, y: l.z.y + py), 0.1); bar(CGPoint(x: l.a.x - px, y: l.a.y - py), CGPoint(x: l.z.x - px, y: l.z.y - py), 0.1)
                var k: CGFloat = 0.3; while k < d - 0.1 { let x = l.a.x + ux * k, y = l.a.y + uy * k; bar(CGPoint(x: x + px, y: y + py), CGPoint(x: x - px, y: y - py), 0.075); k += 0.42 }
            }
            for l in SnakeSquares.links where l.to < l.from {
                let dx = l.z.x - l.a.x, dy = l.z.y - l.a.y, d = hypot(dx, dy), w = min(0.55, d * 0.13), px = -dy / d * w, py = dx / d * w
                func q(_ t: CGFloat, _ s: CGFloat) -> CGPoint { CGPoint(x: l.a.x + dx * t + px * s, y: l.a.y + dy * t + py * s) }
                var p = Path(); p.move(to: l.a); p.addCurve(to: q(0.5, 0), control1: q(0.2, 1.6), control2: q(0.3, 1.6)); p.addCurve(to: l.z, control1: q(0.7, -1.6), control2: q(0.8, -1.6))
                g.stroke(p, with: .color(dark), style: StrokeStyle(lineWidth: 0.33, lineCap: .round)); g.stroke(p, with: .color(pink), style: StrokeStyle(lineWidth: 0.22, lineCap: .round)); g.stroke(p, with: .color(dark), style: StrokeStyle(lineWidth: 0.07, dash: [0.12, 0.24]))
                func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: l.a.x + x - r, y: l.a.y + y - r, width: r * 2, height: r * 2)) }
                g.fill(dot(0, 0, 0.27), with: .color(dark)); g.fill(dot(0, 0, 0.225), with: .color(pink)); g.fill(dot(-0.09, -0.05, 0.045), with: .color(Color(0x2B0F1C))); g.fill(dot(0.09, -0.05, 0.045), with: .color(Color(0x2B0F1C)))
            }
        }.accessibilityHidden(true)
    }
}

// MARK: darts
struct DartBoard: View {
    @ObservedObject var play: ArcadePlay
    @State private var finger: CGPoint?
    @State private var began = 0.0
    private static let half: CGFloat = 2180
    var body: some View {
        let s = play.s, v = s.v, darts = (v["darts"].arr ?? []).map { (x: $0["x"].double ?? 0, y: $0["y"].double ?? 0, s: $0["s"].str ?? "") }
        VStack(spacing: 10) {
            GeometryReader { g in
                let side = min(g.size.width, g.size.height), k = side / (DartBoard.half * 2)
                ZStack {
                    DartFace().frame(width: side, height: side)
                    if s.mine, let a = v["aim"].arr, a.count > 1, let n = a[0].int, let r = a[1].int {
                        let p = Engine.shared.json("spot", [n, r])
                        Circle().stroke(Ink.warn, style: StrokeStyle(lineWidth: 2, dash: [5, 4])).frame(width: 190 * k, height: 190 * k).position(x: (CGFloat(p[0].double ?? 0) + DartBoard.half) * k, y: (CGFloat(p[1].double ?? 0) + DartBoard.half) * k)
                    }
                    ForEach(darts.indices, id: \.self) { i in
                        Dart().frame(width: 460 * k, height: 620 * k).position(x: (CGFloat(darts[i].x) + DartBoard.half + 230) * k, y: (CGFloat(darts[i].y) + DartBoard.half + 310) * k)
                            .transition(.asymmetric(insertion: .scale(scale: 2.4, anchor: .bottomTrailing).combined(with: .opacity), removal: .opacity)).id("\(v["who"].int ?? 0)/\(i)/\(Int(darts[i].x))")
                    }
                    if finger != nil { TimelineView(.animation) { _ in let p = aim(); Sight().frame(width: 420 * k, height: 420 * k).position(x: (p.x + DartBoard.half) * k, y: (p.y + DartBoard.half) * k) } }
                }
                .animation(.easeIn(duration: 0.13), value: s.m).frame(width: side, height: side).contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { e in
                    guard s.mine else { return }
                    if finger == nil { began = uptime(); Host.fx(.tick) }
                    let q = { (z: CGFloat) in max(-3600, min(3600, z)) }
                    finger = CGPoint(x: q(e.location.x / k - DartBoard.half), y: q((e.location.y - 56) / k - DartBoard.half))
                }.onEnded { _ in
                    guard finger != nil else { return }
                    let p = aim(), j = { (Double.random(in: 0...1) + Double.random(in: 0...1) - 1) * 45 }; finger = nil
                    if play.s.mine { play.move([.int(Int((Double(p.x) + j()).rounded())), .int(Int((Double(p.y) + j()).rounded()))]) }
                })
                .accessibilityElement().accessibilityLabel("Dart board. Hold to aim and let go to throw").frame(maxWidth: .infinity, maxHeight: .infinity)
            }.aspectRatio(1, contentMode: .fit)
            HStack(spacing: 8) { ForEach(0..<3, id: \.self) { i in Text(darts.indices.contains(i) ? darts[i].s : "·").font(.system(.body, design: .rounded).weight(.medium)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(darts.indices.contains(i) ? Ink.text : Ink.dim).frame(maxWidth: .infinity, minHeight: 38).background(darts.indices.contains(i) ? Ink.raise : Ink.cell, in: RoundedRectangle(cornerRadius: 11, style: .continuous)) } }
            Text(v["hint"].str.flatMap { $0.isEmpty ? nil : $0 } ?? (s.mine ? "Hold to aim, let go to throw" : " ")).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
        }
    }
    /// Where the sight is now: it drifts more the longer you hold.
    private func aim() -> CGPoint {
        guard let p = finger else { return .zero }
        let t = uptime() - began, k = 150 * (play.s.v["sway"].double ?? 1) * min(1.7, 0.75 + t * 0.12)
        return CGPoint(x: Double(p.x) + (sin(t * 2.3) + sin(t * 3.7 + 1) * 0.5) * k, y: Double(p.y) + (cos(t * 1.9) + sin(t * 4.3) * 0.45) * k)
    }
}
private struct Sight: View {
    var body: some View {
        Canvas { g, size in
            let c = size.width / 2, r = c * 0.62, ring = Path(ellipseIn: CGRect(x: c - r, y: c - r, width: r * 2, height: r * 2)); var p = Path()
            for a in stride(from: 0.0, to: 2 * .pi, by: .pi / 2) { p.move(to: CGPoint(x: c + CGFloat(cos(a)) * c * 0.33, y: c + CGFloat(sin(a)) * c * 0.33)); p.addLine(to: CGPoint(x: c + CGFloat(cos(a)) * c, y: c + CGFloat(sin(a)) * c)) }
            for (col, w) in [(Color.black.opacity(0.6), 5.0), (Color.white, 2.5)] { g.stroke(ring, with: .color(col), lineWidth: w); g.stroke(p, with: .color(col), lineWidth: w) }
        }.allowsHitTesting(false)
    }
}
private struct Dart: View {
    var body: some View {
        Canvas { g, size in
            g.scaleBy(x: size.width / 460, y: size.height / 620)
            func line(_ a: CGPoint, _ b: CGPoint, _ w: CGFloat, _ c: UInt32) { var p = Path(); p.move(to: a); p.addLine(to: b); g.stroke(p, with: .color(Color(c)), style: StrokeStyle(lineWidth: w, lineCap: .round)) }
            line(.init(x: 10, y: 10), .init(x: 70, y: 98), 20, 0xFFFFFF); line(.init(x: 75, y: 105), .init(x: 190, y: 266), 62, 0xC9C6F5); line(.init(x: 190, y: 266), .init(x: 250, y: 350), 26, 0x8F8AC8)
            var f = Path(); f.addLines([(215, 301), (330, 330), (420, 462), (372, 588), (282, 462), (200, 372)].map { CGPoint(x: $0.0, y: $0.1) }); f.closeSubpath()
            g.fill(f, with: .color(Color(0xFF9A62))); g.stroke(f, with: .color(Ink.back), lineWidth: 16); line(.init(x: 215, y: 301), .init(x: 390, y: 546), 16, 0x8A3F12)
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}
private struct DartFace: View {
    private static let board = Engine.about["darts"]?.board ?? .null
    var body: some View {
        Canvas { g, size in
            let r = (DartFace.board["rad"].arr ?? []).compactMap(\.double).map { CGFloat($0) }, num = (DartFace.board["num"].arr ?? []).compactMap(\.int), k = size.width / 4360, c = CGPoint(x: size.width / 2, y: size.height / 2)
            guard r.count > 5, num.count == 20 else { return }
            func disc(_ q: CGFloat, _ col: Color) { g.fill(Path(ellipseIn: CGRect(x: c.x - q * k, y: c.y - q * k, width: q * k * 2, height: q * k * 2)), with: .color(col)) }
            disc(2160, Color(0x0C0D16))
            for i in 0..<20 {
                let a = Angle.degrees(Double(i) * 18 - 99), b = Angle.degrees(Double(i) * 18 - 81), odd = i % 2 == 1
                func wedge(_ inner: CGFloat, _ outer: CGFloat, _ col: Color) { var p = Path(); p.addArc(center: c, radius: outer * k, startAngle: a, endAngle: b, clockwise: false); p.addArc(center: c, radius: inner * k, startAngle: b, endAngle: a, clockwise: true); p.closeSubpath(); g.fill(p, with: .color(col)) }
                let bed = odd ? Color(0x4A4F80) : Ink.cell, ring = odd ? Ink.blue : Ink.purple
                wedge(r[1], r[2], bed); wedge(r[3], r[4], bed); wedge(r[2], r[3], ring); wedge(r[4], r[5], ring)
                let t = Double(i) * 18 * .pi / 180; g.draw(Text("\(num[i])").font(.soft(230 * k, .bold)).foregroundColor(Ink.text), at: CGPoint(x: c.x + CGFloat(sin(t)) * 1920 * k, y: c.y - CGFloat(cos(t)) * 1920 * k))
            }
            disc(r[1], Ink.blue); disc(r[0], Ink.warn)
        }.accessibilityHidden(true)
    }
}

// MARK: carrom
struct CarromBoard: View {
    @ObservedObject var play: ArcadePlay
    @State private var x = 0.0
    @State private var pull: CGSize?
    @State private var ignore = false
    private static let half = 425.0
    private static let b = Engine.about["carrom"]?.board ?? .null
    private static func size(_ k: String, _ d: Double) -> Double { b[k].double ?? d }
    private let pr = CarromBoard.size("pr", 15.9), sr = CarromBoard.size("sr", 20.6), base = CarromBoard.size("base", 253), reach = CarromBoard.size("reach", 205)
    private var men: [(i: Int, kind: Int, x: Double, y: Double)] { (play.s.v["p"].arr ?? []).map { ($0[0].int ?? 0, $0[1].int ?? 0, $0[2].double ?? 0, $0[3].double ?? 0) } }
    private var ready: Bool { play.s.mine && play.film == nil }
    private var clear: Bool { men.allSatisfy { hypot($0.x - x, $0.y - base) > pr + sr } }
    var body: some View {
        let s = play.s
        VStack(spacing: 8) {
            GeometryReader { g in
                let side = min(g.size.width, g.size.height), k = side / (CarromBoard.half * 2)
                ZStack {
                    CarromWood().frame(width: side, height: side)
                    TimelineView(.animation(minimumInterval: nil, paused: play.film == nil)) { time in
                        // The frame is worked out here, not inside the drawing, so each tick is a new picture.
                        coins(still(time.date), k)
                    }.frame(width: side, height: side)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { e in
                    guard ready, !ignore else { return }
                    let q = CGPoint(x: Double(e.startLocation.x / k) - CarromBoard.half, y: Double(e.startLocation.y / k) - CarromBoard.half)
                    guard hypot(Double(q.x) - x, Double(q.y) - base) < 75 else { ignore = true; return }
                    guard clear else { ignore = true; Host.toast("Slide the striker to a clear spot first"); return }
                    if pull == nil { Host.fx(.tick) }
                    pull = CGSize(width: -e.translation.width / k, height: -e.translation.height / k)
                }.onEnded { _ in
                    let p = power(); pull = nil; ignore = false
                    guard ready, let p else { return }
                    let sign = play.s.v["flip"].bool == true ? -1.0 : 1, v = 500 + p.w * p.w * 1200 + p.w * 3400
                    play.move([.int(Int((x * sign).rounded())), .int(Int((p.x * v).rounded()) * Int(sign)), .int(Int((p.y * v).rounded()) * Int(sign))])
                })
                .accessibilityElement().accessibilityLabel("Carrom board. Pull back from the striker and let go to shoot").frame(maxWidth: .infinity, maxHeight: .infinity)
            }.aspectRatio(1, contentMode: .fit)
            Slider(value: Binding(get: { x }, set: { x = $0.rounded() }), in: -reach...reach) { Text("Slide the striker") }.labelsHidden().tint(Ink.line).padding(.horizontal, 26).opacity(ready ? 1 : 0).disabled(!ready)
        }
        .onAppear { x = (s.v["x"].double ?? 0).rounded() }.onChange(of: "\(s.id)/\(s.m)") { _ in x = (play.s.v["x"].double ?? 0).rounded(); pull = nil }
    }
    private func still(_ d: Date) -> (film: Film, n: Int)? { play.film.map { f in (film: f.film, n: f.film.at(d.timeIntervalSince(f.shown))) } }
    private func coins(_ f: (film: Film, n: Int)?, _ k: CGFloat) -> some View {
        Canvas { c, size in
            c.translateBy(x: size.width / 2, y: size.height / 2); c.scaleBy(x: k, y: k)
            if let f { for i in 0..<20 { if let p = f.film.spot(f.n, i) { man(&c, i, p.0, p.1) } } } else {
                for m in men { man(&c, m.i, m.x, m.y) }
                if ready { shot(&c); var d = c; d.opacity = clear ? 1 : 0.4; man(&d, 19, x, base) }
            }
        }
    }
    /// Which way and how hard the striker will go.
    private func power() -> (x: Double, y: Double, w: Double)? {
        guard let p = pull else { return nil }
        let d = hypot(Double(p.width), Double(p.height)); return d < 14 ? nil : (Double(p.width) / d, Double(p.height) / d, min(1, d / 210))
    }
    private func shot(_ c: inout GraphicsContext) {
        guard let p = power() else { return }
        let l = play.s.v["guide"].bool == true ? 90 + p.w * 330 : 60, a = CGPoint(x: x, y: base); var f = Path(), t = Path()
        f.move(to: a); f.addLine(to: CGPoint(x: x + p.x * l, y: base + p.y * l)); t.move(to: a); t.addLine(to: CGPoint(x: x - p.x * p.w * 105, y: base - p.y * p.w * 105))
        c.stroke(f, with: .color(Color(0xD0452F)), style: StrokeStyle(lineWidth: 5, lineCap: .round, dash: [4, 13])); c.stroke(t, with: .color(p.w > 0.8 ? Color(0xFF6B81) : Ink.warn), style: StrokeStyle(lineWidth: 15, lineCap: .round))
    }
    private func man(_ c: inout GraphicsContext, _ i: Int, _ x: Double, _ y: Double) {
        let r = i == 19 ? sr : pr, (a, e): (UInt32, UInt32) = i == 19 ? (0x5CC8FF, 0x1D6E9E) : i == 0 ? (0xFF6B81, 0xA3223C) : i < 10 ? (0xFFFDF6, 0xB9A06A) : (0x26253D, 0x8F8AC8)
        func ring(_ q: Double) -> Path { Path(ellipseIn: CGRect(x: x - q, y: y - q, width: q * 2, height: q * 2)) }
        c.fill(ring(r), with: .color(Color(e))); c.fill(ring(r - 2.4), with: .color(Color(a))); c.stroke(ring(r * 0.55), with: .color(Color(e)), lineWidth: 1.8); if i == 0 || i == 19 { c.fill(ring(r * 0.2), with: .color(Color(e))) }
    }
}
private struct CarromWood: View {
    var body: some View {
        Canvas { g, size in
            let b = Engine.about["carrom"]?.board ?? .null, k = size.width / 850, ink = GraphicsContext.Shading.color(Color(0x7A5FC4)), pink = GraphicsContext.Shading.color(Color(0xF58DB8))
            let half = b["half"].double ?? 370, poc = b["poc"].double ?? 349, hole = b["hole"].double ?? 27, base = b["base"].double ?? 253, reach = b["reach"].double ?? 205
            g.translateBy(x: size.width / 2, y: size.height / 2); g.scaleBy(x: k, y: k)
            func dot(_ x: Double, _ y: Double, _ r: Double) -> Path { Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
            g.fill(Path(roundedRect: CGRect(x: -425, y: -425, width: 850, height: 850), cornerRadius: 46), with: .color(Color(0x4B3A8C)))
            g.fill(Path(roundedRect: CGRect(x: -half, y: -half, width: half * 2, height: half * 2), cornerRadius: 8), with: .color(Color(0xE9DDFB)))
            for (x, y) in [(-1.0, -1.0), (1, -1), (1, 1), (-1, 1)] { g.fill(dot(x * poc, y * poc, hole), with: .color(Color(0x17142B))); var l = Path(); l.move(to: CGPoint(x: x * 292, y: y * 292)); l.addLine(to: CGPoint(x: x * 175, y: y * 175)); g.stroke(l, with: ink, lineWidth: 2) }
            for q in 0..<4 {
                var h = g; h.rotate(by: .degrees(Double(q) * 90)); var l = Path()
                for y in [base - 14, base + 14] { l.move(to: CGPoint(x: -reach, y: y)); l.addLine(to: CGPoint(x: reach, y: y)) }
                h.stroke(l, with: ink, lineWidth: 2.5); for x in [-reach, reach] { h.fill(dot(x, base, 14), with: pink); h.stroke(dot(x, base, 14), with: ink, lineWidth: 2.5) }
            }
            g.stroke(dot(0, 0, 82), with: ink, lineWidth: 3); g.fill(dot(0, 0, 17), with: .color(Color(0xF58DB8).opacity(0.6)))
        }.accessibilityHidden(true)
    }
}
