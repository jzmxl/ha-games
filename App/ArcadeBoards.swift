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
// MARK: last card
struct CardFace: View {
    var c: PlayCard
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, wild = c.c < 0, look = Skin.name, wood = look == "wood", neon = look == "neon", dark = Color(0x15122B), ivory = Color(0xFFFBF0), black = Color(0x0A0D1E)
            let col = wild ? (wood ? Color(0x241712) : neon ? Color(0xEDFBFF) : Color(0x1B1C2E)) : Six.fill[c.c], ink = neon ? col : wood ? ivory : wild ? Ink.text : dark
            let box = RoundedRectangle(cornerRadius: w * 0.13, style: .continuous), inner = RoundedRectangle(cornerRadius: w * 0.08, style: .continuous)
            ZStack {
                if wood { box.fill(ivory); box.strokeBorder(Color(0xC9B48D), lineWidth: 1); inner.fill(col).padding(w * 0.06) } else if neon { box.fill(black); inner.fill(col.opacity(wild ? 0.06 : 0.17)).padding(w * 0.085); inner.strokeBorder(col.opacity(0.55), lineWidth: 1).padding(w * 0.085); box.strokeBorder(col, lineWidth: max(1.5, w * 0.034)) } else { box.fill(LinearGradient(colors: [col, col.opacity(0.86)], startPoint: .topLeading, endPoint: .bottomTrailing)).background(box.fill(dark)); if wild { box.strokeBorder(Color(0x5B5F8C), lineWidth: 1.5) } }
                if wild {
                    VStack(spacing: h * 0.05) {
                        VStack(spacing: w * 0.04) { ForEach(0..<2, id: \.self) { y in HStack(spacing: w * 0.04) { ForEach(0..<2, id: \.self) { x in let k = y * 2 + x; RoundedRectangle(cornerRadius: w * 0.06).fill(neon ? black : Six.fill[k]).overlay { if neon { RoundedRectangle(cornerRadius: w * 0.06).strokeBorder(Six.fill[k], lineWidth: 1.5) }; Symbol(c: k).fill(neon ? Six.fill[k] : wood ? ivory : dark).frame(width: w * 0.14, height: w * 0.14) }.frame(width: w * 0.27, height: h * 0.2) } } } }.rotationEffect(.degrees(-10))
                        Text(c.f == 53 ? "+4" : "Wild").font(.soft(w * (c.f == 53 ? 0.3 : 0.23), .bold)).foregroundStyle(ink)
                    }
                } else {
                    let big = wood ? col : ink
                    Group { if neon { Ellipse().stroke(col.opacity(0.8), lineWidth: w * 0.02) } else { Ellipse().fill(.white.opacity(wood ? 1 : 0.32)) } }.frame(width: w * 0.68, height: h * 0.7).rotationEffect(.degrees(24))
                    Group {
                        if c.f == 10 { Image(systemName: "nosign").font(.system(size: w * 0.45, weight: .bold)) } else if c.f == 11 { Image(systemName: "arrow.left.arrow.right").font(.system(size: w * 0.4, weight: .bold)) } else { Text(c.f == 12 ? "+2" : "\(c.f)").font(.soft(w * (c.f == 12 ? 0.44 : 0.56), .bold)) }
                    }.foregroundStyle(big)
                    Symbol(c: c.c).fill(ink).frame(width: w * 0.17, height: w * 0.17).position(x: w * 0.2, y: h * 0.14)
                    Symbol(c: c.c).fill(ink).frame(width: w * 0.17, height: w * 0.17).position(x: w * 0.8, y: h * 0.86)
                }
                // A little shine across the corner.
                Path { p in p.move(to: CGPoint(x: 0, y: 0)); p.addLine(to: CGPoint(x: w, y: 0)); p.addLine(to: CGPoint(x: w, y: h * 0.2)); p.addQuadCurve(to: CGPoint(x: 0, y: h * 0.58), control: CGPoint(x: w * 0.3, y: h * 0.26)); p.closeSubpath() }.fill(.white.opacity(neon ? 0.05 : 0.12)).clipShape(box).allowsHitTesting(false)
            }.shadow(color: neon ? col.opacity(0.4) : .black.opacity(0.4), radius: neon ? w * 0.07 : w * 0.05, y: neon ? 0 : w * 0.03)
        }.aspectRatio(2 / 3, contentMode: .fit)
    }
}
struct CardBack: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, look = Skin.name, wood = look == "wood", neon = look == "neon", back = wood ? Color(0x7A1F22) : neon ? Color(0x0A0D1E) : Color(0x3B3566), edge = wood ? Color(0xFFFBF0) : neon ? Color(0x7F5CFF) : Color(0xF4F1FF), line = wood ? Color(0xE3AC52) : neon ? Color(0x38D8FF) : Color(0x8E82DA)
            ZStack {
                RoundedRectangle(cornerRadius: w * 0.13, style: .continuous).fill(edge); RoundedRectangle(cornerRadius: w * 0.1, style: .continuous).fill(back).padding(w * (neon ? 0.035 : 0.06))
                Path { p in for y in 0..<9 { for x in 0..<5 { let a = w * (0.2 + CGFloat(x) * 0.15), b = w * (0.21 + CGFloat(y) * 0.135), r = w * 0.05; p.move(to: CGPoint(x: a - r, y: b)); p.addLine(to: CGPoint(x: a, y: b - r)); p.addLine(to: CGPoint(x: a + r, y: b)); p.addLine(to: CGPoint(x: a, y: b + r)); p.closeSubpath() } } }.fill(line.opacity(0.4))
                RoundedRectangle(cornerRadius: w * 0.07, style: .continuous).strokeBorder(line, lineWidth: w * 0.02).padding(w * 0.13)
                Circle().fill(back).overlay(Circle().strokeBorder(line, lineWidth: w * 0.02)).frame(width: w * 0.46, height: w * 0.46)
                VStack(spacing: w * 0.04) { ForEach(0..<2, id: \.self) { y in HStack(spacing: w * 0.04) { ForEach(0..<2, id: \.self) { x in Symbol(c: y * 2 + x).fill(Six.fill[y * 2 + x]).frame(width: w * 0.12, height: w * 0.12) } } } }
            }.shadow(color: neon ? line.opacity(0.4) : .black.opacity(0.4), radius: w * 0.05, y: neon ? 0 : w * 0.03)
        }.aspectRatio(2 / 3, contentMode: .fit)
    }
}
/// The cloth the cards lie on.
struct Baize: View {
    var body: some View {
        let felt = Skin.detail["ink"]["felt"].str.flatMap(Skin.number).map { Color($0) } ?? Ink.cell, box = RoundedRectangle(cornerRadius: 24, style: .continuous), edge = Skin.name == "wood" ? Color(0x5A2C16) : Skin.name == "neon" ? Color(0x7F5CFF) : Color(0x30266B)
        box.fill(RadialGradient(colors: [felt, felt.opacity(0.7)], center: .center, startRadius: 20, endRadius: 260)).overlay(box.strokeBorder(edge, lineWidth: Skin.name == "neon" ? 2 : 6)).shadow(color: .black.opacity(0.35), radius: 10, y: 5)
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
                CardFace(c: top).frame(width: 84).id("\(s.id)/\(top.c)/\(top.f)/\(v["deck"].int ?? 0)").transition(.asymmetric(insertion: .offset(y: 190).combined(with: .scale(scale: 0.75)), removal: .identity)).accessibilityElement().accessibilityLabel("Top card: \(top.name)")
                RoundedRectangle(cornerRadius: 13, style: .continuous).fill(Six.fill[now]).frame(width: 44, height: 44).overlay { Symbol(c: now).fill(Color(0x15122B)).padding(11) }.padding(.top, 40).accessibilityElement().accessibilityLabel("Colour in play: \(PlayCard.colours[now])")
            }.animation(.spring(response: 0.32, dampingFraction: 0.72), value: s.m).padding(.vertical, 14).padding(.horizontal, 12).frame(maxWidth: .infinity).background(Baize())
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

