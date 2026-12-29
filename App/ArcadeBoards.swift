import SwiftUI

/// A drawing on a 100 by 100 square, stretched to fit.
struct Drawing {
    private static var kept: [String: Path] = [:]
    static func path(_ s: String) -> Path {
        if let p = kept[s] { return p }
        var p = Path()
        for x in Pen.read(s) {
            switch x {
            case .move(let a, let b): p.move(to: CGPoint(x: a, y: b))
            case .line(let a, let b): p.addLine(to: CGPoint(x: a, y: b))
            case .curve(let a, let b, let c, let d, let e, let f): p.addCurve(to: CGPoint(x: e, y: f), control1: CGPoint(x: a, y: b), control2: CGPoint(x: c, y: d))
            case .close: p.closeSubpath()
            }
        }
        kept[s] = p; return p
    }
    static func mark(_ c: Int) -> Path { path(Engine.art["mark"][c].str ?? "") }
}
struct Symbol: Shape {
    var c: Int
    func path(in r: CGRect) -> Path { Drawing.mark(c).applying(CGAffineTransform(translationX: r.minX, y: r.minY).scaledBy(x: r.width / 100, y: r.height / 100)) }
}
struct ChessMan: View {
    var c: Character
    var body: some View {
        Canvas { g, size in
            let a = Engine.art["chess"][String(c).lowercased()], white = c.isUppercase, style = StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
            g.scaleBy(x: size.width / 100, y: size.height / 100)
            let shape = Drawing.path(a[0].str ?? "")
            g.fill(shape, with: .color(white ? Color(0xF6F3FF) : Color(0x17182A))); g.stroke(shape, with: .color(white ? Color(0x3B2E7A) : Color(0xC9C6F5)), style: style)
            g.stroke(Drawing.path(a[1].str ?? ""), with: .color(white ? Color(0x6A55B8) : Color(0x8F8AC8)), style: style)
        }.accessibilityHidden(true)
    }
}

// MARK: chess
struct ChessBoard: View {
    @ObservedObject var play: ArcadePlay
    @State private var men = Pieces()
    @State private var sel = -1
    @State private var from: Int?
    @State private var drag: (id: Int, at: CGPoint)?
    @State private var choose: [Int] = []
    private var flip: Bool { play.s.v["flip"].bool ?? false }
    private var squares: [Character] { Array(play.s.v["b"].str ?? "") }
    private func moves(_ i: Int) -> [Int] { play.s.v["to"]["\(i)"].arr?.compactMap(\.int) ?? [] }
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height), u = side / 8, b = squares, last = play.s.v["l"].arr?.compactMap(\.int) ?? [], check = play.s.v["check"].int ?? -1, to = Set(moves(sel).map { $0 & 63 })
            ZStack(alignment: .topLeading) {
                ForEach(0..<64, id: \.self) { v in
                    let i = spot(v), full = b.indices.contains(i) && b[i] != "."
                    ZStack {
                        Rectangle().fill((v % 8 + v / 8) % 2 == 1 ? Color(0x34375A) : Color(0x6E719F))
                        if last.contains(i) { Rectangle().fill(Ink.purple.opacity(0.38)) }
                        if check == i { Rectangle().fill(Color(0xFF6B81).opacity(0.55)) }
                        if sel == i { Rectangle().fill(Ink.warn.opacity(0.45)) }
                    }.frame(width: u, height: u).offset(x: CGFloat(v % 8) * u, y: CGFloat(v / 8) * u)
                    .accessibilityElement().accessibilityLabel(label(i, full ? b[i] : nil, to.contains(i))).accessibilityAddTraits(.isButton).accessibilityAction { tap(i) }
                }
                ForEach(men.all) { p in
                    let held = drag?.id == p.id
                    ChessMan(c: p.c).frame(width: u, height: u).scaleEffect(held ? 1.35 : 1).shadow(color: .black.opacity(held ? 0.5 : 0), radius: 8, y: 6)
                        .position(held ? drag!.at : middle(p.at, u)).animation(held ? nil : .spring(response: 0.28, dampingFraction: 0.86), value: p.at).zIndex(held ? 9 : last.count > 1 && last[1] == p.at ? 5 : 1)
                        .transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeIn(duration: 0.18)))).allowsHitTesting(false)
                }
                ForEach(Array(to), id: \.self) { t in
                    Group { if b.indices.contains(t), b[t] != "." { Circle().strokeBorder(Ink.warn, lineWidth: u * 0.07).padding(u * 0.04) } else { Circle().fill(Ink.warn).padding(u * 0.35) } }.frame(width: u, height: u).position(middle(t, u)).zIndex(8).allowsHitTesting(false).accessibilityHidden(true)
                }
            }
            .frame(width: side, height: side, alignment: .topLeading).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous).inset(by: drag == nil ? 0 : -60)).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { e in
                if from == nil { from = cell(e.startLocation, u) ?? -1 }
                guard let i = from, i >= 0, drag != nil || hypot(e.translation.width, e.translation.height) > 8 else { return }
                if drag == nil { guard !moves(i).isEmpty, let p = men.all.first(where: { $0.at == i }) else { from = -1; return }; sel = i; drag = (p.id, e.location); Host.fx(.tick) }
                drag?.at = CGPoint(x: e.location.x, y: e.location.y - u * 0.5)
            }.onEnded { e in
                let i = from ?? -1; from = nil
                if drag != nil {
                    drag = nil; let z = cell(CGPoint(x: e.location.x, y: e.location.y - u * 0.5), u) ?? -1
                    if !go(i, z), z != i { Host.fx(.bad) }
                } else if i >= 0 { tap(i) }
            })
            .overlay { if !choose.isEmpty { picker(u) } }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .onAppear { men.set(squares, last: []) }
        .onChange(of: play.s.v["b"]) { _ in withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) { men.set(squares, last: play.s.v["l"].arr?.compactMap(\.int) ?? []) }; if moves(sel).isEmpty { sel = -1 }; choose = [] }
        .onChange(of: play.s.mine) { m in if !m { sel = -1; choose = [] } }
    }
    private func picker(_ u: CGFloat) -> some View {
        VStack(spacing: 10) {
            Text("Turn your pawn into").font(.system(.headline, design: .rounded))
            HStack(spacing: 8) {
                ForEach(choose, id: \.self) { m in
                    let c = Array("  nbrq")[max(0, min(5, m >> 12))]
                    Button { choose = []; sel = -1; play.move(.int(m)) } label: { ChessMan(c: squares.indices.contains(m >> 6 & 63) && squares[m >> 6 & 63].isUppercase ? Character(String(c).uppercased()) : c).padding(5).frame(width: 62, height: 62).background(Color(0x6E719F), in: RoundedRectangle(cornerRadius: 13)) }.buttonStyle(Press())
                        .accessibilityLabel(["n": "Knight", "b": "Bishop", "r": "Rook", "q": "Queen"][c] ?? "")
                }
            }
        }.padding(15).background(Ink.raise, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).shadow(color: .black.opacity(0.5), radius: 20)
    }
    private func tap(_ i: Int) {
        if !choose.isEmpty { choose = []; return }
        if sel >= 0, sel != i, go(sel, i) { return }
        if !moves(i).isEmpty { sel = sel == i ? -1 : i; Host.fx(.tick) } else { if sel >= 0 { Host.fx(.bad) }; sel = -1 }
    }
    private func go(_ a: Int, _ z: Int) -> Bool {
        let l = moves(a).filter { $0 & 63 == z }
        guard let m = l.first else { return false }
        if l.count > 1 { choose = l; return true }
        sel = -1; play.move(.int(m)); return true
    }
    private func spot(_ v: Int) -> Int { flip ? 63 - v : v }
    private func middle(_ i: Int, _ u: CGFloat) -> CGPoint { let v = spot(i); return CGPoint(x: (CGFloat(v % 8) + 0.5) * u, y: (CGFloat(v / 8) + 0.5) * u) }
    private func cell(_ p: CGPoint, _ u: CGFloat) -> Int? { let x = Int((p.x / u).rounded(.down)), y = Int((p.y / u).rounded(.down)); return x >= 0 && y >= 0 && x < 8 && y < 8 ? spot(y * 8 + x) : nil }
    private func label(_ i: Int, _ c: Character?, _ to: Bool) -> String {
        let name = c.map { "\($0.isUppercase ? "white" : "black") \(["p": "pawn", "n": "knight", "b": "bishop", "r": "rook", "q": "queen", "k": "king"][$0.lowercased()] ?? "")" } ?? "empty"
        return "\(Array("abcdefgh")[i % 8])\(8 - i / 8), \(name)\(to ? ", you can move here" : "")"
    }
}

// MARK: drop four
struct FourDisc: View {
    var p: Int
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height), i = p == 1 ? 0 : 1
            ZStack {
                Circle().fill(Six.fill[i])
                Circle().stroke(Six.edge[i], style: StrokeStyle(lineWidth: s * 0.055, lineCap: .round, dash: p == 1 ? [] : [s * 0.03, s * 0.1])).padding(s * 0.17)
            }
        }.accessibilityHidden(true)
    }
}
/// Falls from above the board, then one small bounce. It's a single movement, so it always ends in the slot.
private struct Fall: GeometryEffect {
    var t: CGFloat, drop: CGFloat, hop: CGFloat
    var animatableData: CGFloat { get { t } set { t = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let f = t / 0.7, h = (t - 0.7) / 0.3, y = t >= 1 ? 0 : t < 0.7 ? -drop * (1 - f * f) : -hop * 4 * h * (1 - h)
        return ProjectionTransform(CGAffineTransform(translationX: 0, y: y))
    }
}
/// A disc that falls into its slot when it's new.
private struct FallingDisc: View {
    var p: Int, row: Int, u: CGFloat, falls: Bool
    @State private var t: CGFloat
    @Environment(\.accessibilityReduceMotion) private var calm
    init(p: Int, row: Int, u: CGFloat, falls: Bool) { self.p = p; self.row = row; self.u = u; self.falls = falls; _t = State(initialValue: falls ? 0 : 1) }
    var body: some View {
        FourDisc(p: p).padding(u * 0.07).frame(width: u, height: u).modifier(Fall(t: calm ? 1 : t, drop: CGFloat(row + 1) * u, hop: u * 0.2))
            .onAppear { if t < 1 { withAnimation(.linear(duration: 0.26 + 0.08 * Double(row))) { t = 1 } } }
    }
}
private struct Holes: Shape {
    var c: Int, r: Int
    func path(in q: CGRect) -> Path {
        var p = Path(roundedRect: q, cornerRadius: 16, style: .continuous); let u = q.width / CGFloat(c)
        for i in 0..<c * r { p.addEllipse(in: CGRect(x: CGFloat(i % c) * u, y: CGFloat(i / c) * u, width: u, height: u).insetBy(dx: u * 0.1, dy: u * 0.1)) }
        return p
    }
}
struct FourBoard: View {
    @ObservedObject var play: ArcadePlay
    @State private var col: Int?
    var body: some View {
        let v = play.s.v, c = max(1, v["c"].int ?? 7), r = max(1, v["r"].int ?? 6), b = v["b"].arr?.compactMap(\.int) ?? [], can = v["can"].arr?.compactMap(\.int) ?? [], last = v["l"].int ?? -1, line = v["line"].arr?.compactMap(\.int) ?? []
        GeometryReader { g in
            let u = min(g.size.width / CGFloat(c), g.size.height / CGFloat(r + 1))
            ZStack(alignment: .topLeading) {
                if let col, can.contains(col) { FourDisc(p: play.s.turn + 1).padding(u * 0.07).frame(width: u, height: u).offset(x: CGFloat(col) * u) }
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color(0x0C0D16))
                    ForEach(b.indices, id: \.self) { i in if b[i] > 0 { FallingDisc(p: b[i], row: i / c, u: u, falls: i == last).offset(x: CGFloat(i % c) * u, y: CGFloat(i / c) * u) } }
                    Holes(c: c, r: r).fill(Color(0x2F3358), style: FillStyle(eoFill: true))
                    ForEach(line, id: \.self) { i in Circle().strokeBorder(Ink.warn, lineWidth: u * 0.09).padding(u * 0.06).frame(width: u, height: u).offset(x: CGFloat(i % c) * u, y: CGFloat(i / c) * u) }
                }.frame(width: u * CGFloat(c), height: u * CGFloat(r)).id(play.s.id).offset(y: u)
                HStack(spacing: 0) { ForEach(0..<c, id: \.self) { x in Color.clear.frame(width: u, height: u * CGFloat(r + 1)).accessibilityElement().accessibilityLabel("Column \(x + 1)\(can.contains(x) ? ", you can drop here" : "")").accessibilityAddTraits(.isButton).accessibilityAction { drop(x, can) } } }
            }
            .frame(width: u * CGFloat(c), height: u * CGFloat(r + 1), alignment: .topLeading).contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { e in let x = at(e.location, u, c); if x != col { col = x; if x != nil, !can.isEmpty { Host.fx(.tick) } } }.onEnded { e in col = nil; if let x = at(e.location, u, c) { drop(x, can) } })
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }.aspectRatio(CGFloat(c) / CGFloat(r + 1), contentMode: .fit)
    }
    private func at(_ p: CGPoint, _ u: CGFloat, _ c: Int) -> Int? { let x = Int((p.x / u).rounded(.down)); return x >= 0 && x < c ? x : nil }
    private func drop(_ x: Int, _ can: [Int]) { if can.contains(x) { play.move(.int(x)) } else if !can.isEmpty { Host.fx(.bad); Host.toast("That column is full") } }
}

// MARK: last card
struct CardFace: View {
    var c: PlayCard
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, wild = c.c < 0, ink = wild ? Ink.text : Color(0x15122B), box = RoundedRectangle(cornerRadius: w * 0.15, style: .continuous)
            ZStack {
                box.fill(wild ? Color(0x1B1C2E) : Six.fill[c.c]); if wild { box.strokeBorder(Color(0x5B5F8C), lineWidth: 1.5) }
                if wild {
                    VStack(spacing: h * 0.05) {
                        VStack(spacing: w * 0.04) { ForEach(0..<2, id: \.self) { y in HStack(spacing: w * 0.04) { ForEach(0..<2, id: \.self) { x in RoundedRectangle(cornerRadius: w * 0.06).fill(Six.fill[y * 2 + x]).frame(width: w * 0.27, height: h * 0.2).overlay { Symbol(c: y * 2 + x).fill(Color(0x15122B)).frame(width: w * 0.14, height: w * 0.14) } } } } }
                        Text(c.f == 53 ? "+4" : "Wild").font(.soft(w * (c.f == 53 ? 0.3 : 0.23), .bold)).foregroundStyle(ink)
                    }
                } else {
                    Ellipse().fill(.white.opacity(0.28)).frame(width: w * 0.74, height: h * 0.7).rotationEffect(.degrees(22))
                    Group {
                        if c.f == 10 { Image(systemName: "nosign").font(.system(size: w * 0.45, weight: .bold)) } else if c.f == 11 { Image(systemName: "arrow.left.arrow.right").font(.system(size: w * 0.4, weight: .bold)) } else { Text(c.f == 12 ? "+2" : "\(c.f)").font(.soft(w * (c.f == 12 ? 0.44 : 0.56), .bold)) }
                    }.foregroundStyle(ink)
                    Symbol(c: c.c).fill(ink).frame(width: w * 0.18, height: w * 0.18).position(x: w * 0.19, y: h * 0.13)
                    Symbol(c: c.c).fill(ink).frame(width: w * 0.18, height: w * 0.18).position(x: w * 0.81, y: h * 0.87)
                }
            }
        }.aspectRatio(2 / 3, contentMode: .fit)
    }
}
struct CardBack: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack {
                RoundedRectangle(cornerRadius: w * 0.15, style: .continuous).fill(Color(0x3B3566)); RoundedRectangle(cornerRadius: w * 0.15, style: .continuous).strokeBorder(Color(0x6A5FB0), lineWidth: 2); RoundedRectangle(cornerRadius: w * 0.09, style: .continuous).strokeBorder(Color(0x8E82DA), lineWidth: 1.5).padding(w * 0.13)
                VStack(spacing: w * 0.09) { ForEach(0..<2, id: \.self) { y in HStack(spacing: w * 0.09) { ForEach(0..<2, id: \.self) { x in Symbol(c: y * 2 + x).fill(Six.fill[y * 2 + x]).frame(width: w * 0.18, height: w * 0.18) } } } }
            }
        }.aspectRatio(2 / 3, contentMode: .fit)
    }
}
struct CardTable: View {
    @ObservedObject var play: ArcadePlay
    @State private var call = false
    @State private var wild: PlayCard?
    var body: some View {
        let s = play.s, v = s.v, hand = (v["hand"].arr ?? []).map { PlayCard($0) }, top = PlayCard(v["top"]), pen = v["pen"].int ?? 0, take = v["take"].bool ?? false, keep = v["keep"].bool ?? false, now = max(0, min(3, v["c"].int ?? 0)), wide: CGFloat = hand.count > 14 ? 42 : hand.count > 10 ? 48 : 60
        VStack(spacing: 12) {
            HStack(alignment: .top, spacing: 16) {
                Button { if take { play.move([1]) } else { Host.toast(s.mine ? "You can play the card you took, or keep it" : "Wait for your go") } } label: {
                    VStack(spacing: 5) { CardBack().frame(width: 84).overlay { if take { RoundedRectangle(cornerRadius: 15, style: .continuous).strokeBorder(Ink.warn, lineWidth: 3).padding(-4) } }; Text(pen > 0 ? "Take \(pen)" : "Take a card").font(.system(.footnote, design: .rounded)).foregroundStyle(Ink.dim) }
                }.buttonStyle(Press())
                CardFace(c: top).frame(width: 84).id("\(s.id)/\(top.c)/\(top.f)/\(v["deck"].int ?? 0)").transition(.asymmetric(insertion: .scale(scale: 0.8).combined(with: .offset(y: 40)).combined(with: .opacity), removal: .identity)).accessibilityElement().accessibilityLabel("Top card: \(top.name)")
                RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Six.fill[now]).frame(width: 44, height: 44).overlay { Symbol(c: now).fill(Color(0x15122B)).padding(11) }.padding(.top, 40).accessibilityElement().accessibilityLabel("Colour in play: \(PlayCard.colours[now])")
            }.animation(.easeOut(duration: 0.2), value: s.m)
            HStack(spacing: 9) {
                if v["call"].bool == true { Button(call ? "Called: last card!" : "Call \u{201C}Last card!\u{201D}") { call.toggle(); Host.fx(.lock) }.pill(call ? .go : .plain, height: 44) }
                if keep { Button("Keep it") { play.move([2]) }.pill(height: 44).frame(maxWidth: 140) }
            }.frame(height: 44)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: wide, maximum: wide), spacing: 7)], spacing: 9) {
                ForEach(hand) { c in
                    Button { tap(c, keep) } label: { CardFace(c: c).overlay { if c.ok { RoundedRectangle(cornerRadius: wide * 0.17, style: .continuous).strokeBorder(.white, lineWidth: 2.5).padding(-2) } }.opacity(s.mine && !c.ok ? 0.5 : 1).offset(y: c.ok ? -4 : 0) }.buttonStyle(Press()).accessibilityLabel(c.name + (c.ok ? "" : ", can't be played"))
                }
            }.frame(minHeight: 100, alignment: .top)
        }
        .overlay { if let w = wild { picker(w) } }
        .onChange(of: s.m) { _ in call = false; wild = nil }
    }
    private func tap(_ c: PlayCard, _ keep: Bool) {
        guard play.s.mine else { return Host.toast("Wait for your go") }
        guard c.ok else { Host.fx(.bad); return Host.toast(keep ? "Play the card you took, or keep it" : "That doesn't match") }
        if c.c < 0 { wild = c } else { play.move([0, .int(c.i), 0, .int(call ? 1 : 0)]) }
    }
    private func picker(_ c: PlayCard) -> some View {
        VStack(spacing: 10) {
            Text("Choose a colour").font(.system(.headline, design: .rounded))
            HStack(spacing: 8) { ForEach(0..<4, id: \.self) { i in Button { wild = nil; play.move([0, .int(c.i), .int(i), .int(call ? 1 : 0)]) } label: { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Six.fill[i]).frame(width: 60, height: 60).overlay { Symbol(c: i).fill(Color(0x15122B)).padding(15) } }.buttonStyle(Press()).accessibilityLabel(PlayCard.colours[i]) } }
            Button("Cancel") { wild = nil }.font(.system(.body, design: .rounded)).foregroundStyle(Ink.dim).padding(.top, 2)
        }.padding(16).background(Ink.raise, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).shadow(color: .black.opacity(0.5), radius: 20)
    }
}

// MARK: sea battle
private struct Sea: View {
    var ships: [Ship], shots: [Character], last = -1, aim: Int?, wrong: Set<Int> = [], held: Int? = nil
    private static let orange = Color(0xFF9A62)
    var body: some View {
        Canvas { g, size in
            let u = size.width / 10
            g.fill(Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: u * 0.35), with: .color(Color(0x1B2F4D)))
            var lines = Path(); for i in 1..<10 { let q = CGFloat(i) * u; lines.move(to: CGPoint(x: q, y: 0)); lines.addLine(to: CGPoint(x: q, y: size.height)); lines.move(to: CGPoint(x: 0, y: q)); lines.addLine(to: CGPoint(x: size.width, y: q)) }
            g.stroke(lines, with: .color(Color(0x35557F)), lineWidth: max(0.5, u * 0.03))
            for (i, s) in ships.enumerated() {
                let r = CGRect(x: CGFloat(s.p % 10) * u, y: CGFloat(s.p / 10) * u, width: u * CGFloat(s.d ? 1 : s.n), height: u * CGFloat(s.d ? s.n : 1)).insetBy(dx: u * 0.1, dy: u * 0.1), bad = wrong.contains(i), p = Path(roundedRect: r, cornerRadius: u * 0.4)
                g.fill(p, with: .color(s.dead ? Color(0x6B3A2A) : bad ? Color(0x7A3550) : held == i ? Color(0x9A93E6) : Color(0x7F78C9))); g.stroke(p, with: .color(s.dead ? Sea.orange : bad ? Ink.bad : Color(0xB9B4FF)), lineWidth: u * 0.05)
                for k in 0..<s.n { let x = (CGFloat(s.p % 10) + (s.d ? 0 : CGFloat(k)) + 0.5) * u, y = (CGFloat(s.p / 10) + (s.d ? CGFloat(k) : 0) + 0.5) * u; g.fill(Path(ellipseIn: CGRect(x: x - u * 0.13, y: y - u * 0.13, width: u * 0.26, height: u * 0.26)), with: .color(Ink.back.opacity(0.5))) }
            }
            for (i, c) in shots.enumerated() where c != "0" {
                let x = (CGFloat(i % 10) + 0.5) * u, y = (CGFloat(i / 10) + 0.5) * u, r = u * (c == "2" ? 0.31 : 0.11)
                g.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(c == "2" ? Sea.orange : Color(0x8FB2DB)))
                if c == "2" { let k = u * 0.13; g.stroke(Cross().path(in: CGRect(x: x - k, y: y - k, width: k * 2, height: k * 2)), with: .color(Color(0x2B1206)), style: StrokeStyle(lineWidth: u * 0.09, lineCap: .round)) }
            }
            if last >= 0 { g.stroke(Path(ellipseIn: CGRect(x: CGFloat(last % 10) * u, y: CGFloat(last / 10) * u, width: u, height: u).insetBy(dx: u * 0.06, dy: u * 0.06)), with: .color(.white), lineWidth: u * 0.06) }
            if let aim { g.stroke(Path(roundedRect: CGRect(x: CGFloat(aim % 10) * u, y: CGFloat(aim / 10) * u, width: u, height: u), cornerRadius: u * 0.14), with: .color(Ink.warn), lineWidth: u * 0.09) }
        }.aspectRatio(1, contentMode: .fit)
    }
}
struct SeaBoard: View {
    @ObservedObject var play: ArcadePlay
    @State private var fleet: [(p: Int, d: Bool)] = []
    @State private var setFor = ""
    @State private var held: (i: Int, off: Int, moved: Bool)?
    @State private var aim: Int?
    var body: some View {
        let s = play.s
        Group { if s.v["set"].bool == true { harbour } else { battle } }
            .onAppear(perform: deal).onChange(of: "\(s.id)/\(s.actor)/\(s.v["set"].bool == true)") { _ in deal() }
    }
    private var sizes: [Int] { play.s.v["S"].arr?.compactMap(\.int) ?? [] }
    private var rules: String { (play.s.o.obj == nil ? Engine.saved("sea") : play.s.o).text }
    private var fleetText: String { JSON.arr(fleet.map { [.int($0.p), .int($0.d ? 1 : 0)] }).text }
    private func deal() { let k = "\(play.s.id)/\(play.s.actor)"; if play.s.v["set"].bool == true, setFor != k || fleet.count != sizes.count { setFor = k; shuffle() } }
    private func shuffle() { fleet = (Engine.shared.json("deal", [rules]).arr ?? []).map { ($0[0].int ?? 0, $0[1].int == 1) } }

    private var harbour: some View {
        let S = sizes, ok = fleet.count == S.count, bad = ok ? Set((Engine.shared.json("bad", [fleetText, rules]).arr ?? []).enumerated().filter { $0.element.bool == true }.map(\.offset)) : []
        return VStack(spacing: 10) {
            GeometryReader { g in
                let side = min(g.size.width, g.size.height), u = side / 10
                Sea(ships: ok ? fleet.indices.map { Ship(p: fleet[$0].p, d: fleet[$0].d, n: S[$0]) } : [], shots: [], aim: nil, wrong: bad, held: held?.i).frame(width: side, height: side).contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { e in move(e, u) }.onEnded { _ in if let h = held, !h.moved { turn(h.i) }; held = nil })
                    .overlay { ZStack(alignment: .topLeading) { if ok { ForEach(fleet.indices, id: \.self) { i in Color.clear.frame(width: u * CGFloat(fleet[i].d ? 1 : S[i]), height: u * CGFloat(fleet[i].d ? S[i] : 1)).position(x: (CGFloat(fleet[i].p % 10) + CGFloat(fleet[i].d ? 1 : S[i]) / 2) * u, y: (CGFloat(fleet[i].p / 10) + CGFloat(fleet[i].d ? S[i] : 1) / 2) * u).accessibilityElement().accessibilityLabel("Ship of \(S[i]), row \(fleet[i].p / 10 + 1), column \(fleet[i].p % 10 + 1)").accessibilityAddTraits(.isButton).accessibilityAction { turn(i) } } } }.allowsHitTesting(false) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }.aspectRatio(1, contentMode: .fit)
            Text("Drag to move a ship. Tap one to turn it.").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
            HStack(spacing: 9) { Button("Shuffle") { shuffle(); Host.fx(.dice) }.pill(); Button("Ready") { if let f = JSON(fleetText) { play.move(.obj(["fleet": f])) } }.pill(.go).disabled(!ok || !bad.isEmpty) }
        }
    }
    private func cell(_ p: CGPoint, _ u: CGFloat) -> (Int, Int) { (Int((p.x / u).rounded(.down)), Int((p.y / u).rounded(.down))) }
    private func move(_ e: DragGesture.Value, _ u: CGFloat) {
        let S = sizes, (x, y) = cell(e.location, u)
        if held == nil {
            let (a, b) = cell(e.startLocation, u)
            guard let i = fleet.indices.first(where: { i in let f = fleet[i], fx = f.p % 10, fy = f.p / 10, n = S[i]; return f.d ? a == fx && b >= fy && b < fy + n : b == fy && a >= fx && a < fx + n }) else { held = (-1, 0, true); return }
            held = (i, fleet[i].d ? b - fleet[i].p / 10 : a - fleet[i].p % 10, false); Host.fx(.tick)
        }
        guard let h = held, h.i >= 0 else { return }
        let d = fleet[h.i].d, n = S[h.i], nx = max(0, min(d ? 9 : 10 - n, x - (d ? 0 : h.off))), ny = max(0, min(d ? 10 - n : 9, y - (d ? h.off : 0))), q = ny * 10 + nx
        if q != fleet[h.i].p { fleet[h.i].p = q; held?.moved = true; Host.fx(.tick) }
    }
    private func turn(_ i: Int) {
        guard fleet.indices.contains(i), sizes.indices.contains(i) else { return }
        let n = sizes[i], x = fleet[i].p % 10, y = fleet[i].p / 10
        fleet[i] = fleet[i].d ? (y * 10 + min(x, 10 - n), false) : (min(y, 10 - n) * 10 + x, true); Host.fx(.place)
    }

    private var battle: some View {
        let s = play.s, v = s.v, l = v["l"].arr?.compactMap(\.int) ?? [], can = v["can"].bool ?? false, his = Array(v["his"].str ?? ""), own = s.seats.indices.contains(s.side) ? s.seats[s.side].name : "", him = s.seats.indices.contains(1 - s.side) ? s.seats[1 - s.side].name : ""
        return VStack(spacing: 9) {
            GeometryReader { g in
                let side = min(g.size.width, g.size.height), u = side / 10
                Sea(ships: Ship.list(v["hisShips"]), shots: his, last: l.count > 1 && l[0] == s.side ? l[1] : -1, aim: aim).frame(width: side, height: side)
                    .overlay { if can { RoundedRectangle(cornerRadius: u * 0.35 + 3, style: .continuous).strokeBorder(Ink.warn, lineWidth: 3).padding(-4) } }.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { e in let q = can ? square(e.location, u) : nil; if q != aim { aim = q; if q != nil { Host.fx(.tick) } } }.onEnded { e in aim = nil; if can, let q = square(e.location, u) { shoot(q, his) } })
                    .overlay { VStack(spacing: 0) { ForEach(0..<10, id: \.self) { y in HStack(spacing: 0) { ForEach(0..<10, id: \.self) { x in let q = y * 10 + x; Color.clear.accessibilityElement().accessibilityLabel("Row \(y + 1) column \(x + 1), \(his.indices.contains(q) ? (his[q] == "2" ? "hit" : his[q] == "1" ? "miss" : "not tried") : "")").accessibilityAddTraits(.isButton).accessibilityAction { if can { shoot(q, his) } } } } } }.allowsHitTesting(false) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }.aspectRatio(1, contentMode: .fit)
            HStack(spacing: 14) {
                Sea(ships: Ship.list(v["ships"]), shots: Array(v["mine"].str ?? ""), last: l.count > 1 && l[0] != s.side ? l[1] : -1, aim: nil).frame(minWidth: 96, idealWidth: 140, maxWidth: 160, minHeight: 96, idealHeight: 140, maxHeight: 160)
                VStack(alignment: .leading, spacing: 4) {
                    Text(own == "You" ? "Your sea" : "\(own)'s sea").font(.system(.headline, design: .rounded))
                    Text(v["wait"].bool == true ? "Waiting for \(him) to set up" : can ? "Tap a square above to shoot" : " ").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
                }
                Spacer(minLength: 0)
            }
        }
    }
    private func square(_ p: CGPoint, _ u: CGFloat) -> Int? { let (x, y) = cell(p, u); return x >= 0 && y >= 0 && x < 10 && y < 10 ? y * 10 + x : nil }
    private func shoot(_ q: Int, _ his: [Character]) { if his.indices.contains(q), his[q] != "0" { Host.fx(.bad); Host.toast("You've already shot there") } else { play.move(.int(q)) } }
}
