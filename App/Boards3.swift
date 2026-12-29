import SwiftUI

private extension ArcSnap { var key: String { "\(id)/\(m)" } }
private func listed3(_ j: JSON) -> [Int] { j.arr?.compactMap(\.int) ?? [] }

// MARK: chess
struct ChessBoard: View {
    @ObservedObject var play: ArcadePlay
    @StateObject private var table: Table3
    @State private var sel = -1
    @State private var hand: (from: Int, was: Int, id: String?, moved: Bool)?
    @State private var choose: [Int] = []
    init(play: ArcadePlay) { self.play = play; _table = StateObject(wrappedValue: Table3("chess", play.code3)) }
    private var flip: Bool { play.s.v["flip"].bool ?? false }
    private var squares: [Character] { Array(play.s.v["b"].str ?? "") }
    private func moves(_ i: Int) -> [Int] { listed3(play.s.v["to"]["\(i)"]) }
    private func xy(_ i: Int) -> (Double, Double) { let q = flip ? 63 - i : i; return (Double(q % 8) - 3.5, Double(q / 8) - 3.5) }
    private func cell(_ p: (Double, Double)) -> Int { let c = Int((p.0 + 4).rounded(.down)), r = Int((p.1 + 4).rounded(.down)); guard c >= 0, r >= 0, c < 8, r < 8 else { return -1 }; let q = r * 8 + c; return flip ? 63 - q : q }
    var body: some View {
        let b = squares, to = Set(moves(sel).map { $0 & 63 })
        Table3View(table: table, shape: 1 / 0.86, down: down, up: up) { l in
            ForEach(0..<64, id: \.self) { v in let i = flip ? 63 - v : v, (x, z) = xy(i); l.label(label(i, b.indices.contains(i) && b[i] != "." ? b[i] : nil, to.contains(i)), x, z) { tap(i) } }
        }
        .overlay { if !choose.isEmpty { picker } }
        .onAppear { show(true) }
        .onChange(of: play.s.key) { _ in if moves(sel).isEmpty { sel = -1 }; choose = []; hand = nil; show(play.s.fresh) }
        .onChange(of: flip) { _ in show(true) }
        .onChange(of: play.s.mine) { m in if !m { sel = -1; choose = []; show() } }
    }
    private func show(_ fresh: Bool = false) { table.show(play.raw, ui: ["sel": .int(sel), "flat": .bool(Skin.flat)], fresh: fresh) }
    private func down(_ l: Lens, _ e: DragGesture.Value) {
        if hand == nil {
            guard choose.isEmpty else { hand = (-1, -1, nil, false); return }
            let i = cell(l.on(e.startLocation)), was = sel; var id: String?
            if i >= 0, !moves(i).isEmpty { let (x, z) = xy(i); sel = i; id = table.piece(x, z); show() }
            hand = (i, was, id, false)
        }
        guard let h = hand, let id = h.id, h.moved || hypot(e.translation.width, e.translation.height) > 9 else { return }
        if !h.moved { hand!.moved = true; Host.fx(.tick) }
        let (x, z) = l.on(e.location, lift: 0.6); table.hold(id, x, 0.55, z - 0.75)
    }
    private func up(_ l: Lens, _ e: DragGesture.Value) {
        guard let h = hand else { return }
        hand = nil
        if !choose.isEmpty { choose = []; return }
        if h.moved, let p = table.hand { let z = cell((p.x, p.z)); if !go(h.from, z) { if z != h.from { Host.fx(.bad) }; show() } else if !choose.isEmpty { show() }; return }
        sel = h.was; tap(h.from)
    }
    private var picker: some View {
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
        guard i >= 0 else { sel = -1; return show() }
        if sel >= 0, sel != i, go(sel, i) { return }
        if !moves(i).isEmpty { sel = sel == i ? -1 : i; Host.fx(.tick) } else { if sel >= 0 { Host.fx(.bad) }; sel = -1 }
        show()
    }
    private func go(_ a: Int, _ z: Int) -> Bool {
        let l = moves(a).filter { $0 & 63 == z }
        guard z >= 0, let m = l.first else { return false }
        if l.count > 1 { choose = l; return true }
        sel = -1; play.move(.int(m)); return true
    }
    private func label(_ i: Int, _ c: Character?, _ to: Bool) -> String {
        let name = c.map { "\($0.isUppercase ? "white" : "black") \(["p": "pawn", "n": "knight", "b": "bishop", "r": "rook", "q": "queen", "k": "king"][$0.lowercased()] ?? "")" } ?? "empty"
        return "\(Array("abcdefgh")[i % 8])\(8 - i / 8), \(name)\(to ? ", you can move here" : "")"
    }
}

// MARK: drop four
struct FourBoard: View {
    @ObservedObject var play: ArcadePlay
    @StateObject private var table: Table3
    @State private var col = -1
    init(play: ArcadePlay) { self.play = play; _table = StateObject(wrappedValue: Table3("four", play.code3)) }
    var body: some View {
        let v = play.s.v, c = max(1, v["c"].int ?? 7), r = max(1, v["r"].int ?? 6), can = listed3(v["can"])
        Table3View(table: table, shape: CGFloat(c + 1) / (CGFloat(r) + 1.1), down: { l, e in let x = at(l, e.location, c); if x != col { col = x; if x >= 0, !can.isEmpty { Host.fx(.tick) }; show() } }, up: { l, e in let x = at(l, e.location, c); col = -1; if x >= 0 { drop(x, can) }; show() }) { l in
            ForEach(0..<c, id: \.self) { x in
                let a = l.spot(Double(x) - Double(c) / 2, Double(r) + 1.2, 0.2), z = l.spot(Double(x + 1) - Double(c) / 2, 0.2, 0.2)
                Color.clear.frame(width: max(8, z.x - a.x), height: max(8, z.y - a.y)).position(x: (a.x + z.x) / 2, y: (a.y + z.y) / 2).accessibilityElement().accessibilityLabel("Column \(x + 1)\(can.contains(x) ? ", you can drop here" : "")").accessibilityAddTraits(.isButton).accessibilityAction { drop(x, can) }
            }
        }
        .onAppear { show(true) }.onChange(of: play.s.key) { _ in show(play.s.fresh) }.onChange(of: c) { _ in show(true) }
    }
    private func show(_ fresh: Bool = false) { table.show(play.raw, ui: ["col": .int(col)], fresh: fresh) }
    private func at(_ l: Lens, _ p: CGPoint, _ c: Int) -> Int { let x = Int((l.touch(Double(p.x), Double(p.y), upright: true, lift: 0.2).0 + Double(c) / 2).rounded(.down)); return x >= 0 && x < c ? x : -1 }
    private func drop(_ x: Int, _ can: [Int]) { if can.contains(x) { play.move(.int(x)) } else if !can.isEmpty { Host.fx(.bad); Host.toast("That column is full") } }
}

// MARK: ludo, and snakes and ladders
struct DiceBoard: View {
    @ObservedObject var play: ArcadePlay
    @StateObject private var table: Table3
    private var ludo: Bool { play.game == .ludo }
    init(play: ArcadePlay) { self.play = play; _table = StateObject(wrappedValue: Table3(play.k, play.code3)) }
    var body: some View {
        let s = play.s, list = Token.list(s.v["T"]), half = ludo ? 7.5 : 5.0, ready = s.v["roll"].bool ?? false
        Table3View(table: table, shape: ludo ? 1 / 0.98 : 1 / 1.02, flat: 1 / 1.12, up: { l, e in guard hypot(e.translation.width, e.translation.height) < 24 else { return }; tap(l.on(e.location, lift: 0.3), list, half) }) { l in
            ForEach(list) { t in
                let who = ludo ? "\(PlayCard.colours[t.c % 4]) counter \(t.i + 1)\(t.can ? ", you can move it" : "")" : "\(s.seats.indices.contains(t.id) ? s.seats[t.id].name : ""), \(s.extra(t.id))"
                l.label(who, t.x - half, t.y - half, tap: t.can ? { play.move(.int(t.i)) } : nil)
            }
            l.label(ready ? "Roll the dice" : "Dice showing \(max(1, s.v["die"].int ?? 1))", 0, ludo ? 10 : 6.75, w: 2.4, d: 1.4) { roll() }
        }
        .onAppear { show(true) }.onChange(of: s.key) { _ in show(play.s.fresh) }
    }
    private func show(_ fresh: Bool) { table.show(play.raw, fresh: fresh) }
    private func roll() { if play.s.v["roll"].bool == true { play.move("roll") } else { Host.toast("Wait for your go") } }
    private func tap(_ p: (Double, Double), _ list: [Token], _ half: Double) {
        if p.1 > (ludo ? 8.7 : 5.7) { return roll() }
        let near = list.filter(\.can).map { t in (t, hypot(t.x - half - p.0, t.y - half - p.1 - 0.25)) }.min { $0.1 < $1.1 }
        if let (t, d) = near, d < 0.95 { play.move(.int(t.i)) } else if play.s.v["roll"].bool == true { roll() }
    }
}

// MARK: darts
struct DartBoard: View {
    @ObservedObject var play: ArcadePlay
    @StateObject private var table: Table3
    @StateObject private var arm = Arm()
    init(play: ArcadePlay) { self.play = play; _table = StateObject(wrappedValue: Table3("darts", play.code3)) }
    /// The hand that aims: it drifts more the longer you hold.
    final class Arm: ObservableObject { var at: CGPoint?, began = 0.0, sway = 1.0, now = CGPoint.zero, tick: Ticker? }
    var body: some View {
        let s = play.s, v = s.v, hits = (v["darts"].arr ?? []).map { $0["s"].str ?? "" }
        VStack(spacing: 10) {
            Table3View(table: table, shape: 1, down: hold, up: { _, _ in loose() }) { _ in EmptyView() }.accessibilityElement().accessibilityLabel("Dart board. Hold to aim and let go to throw")
            HStack(spacing: 8) { ForEach(0..<3, id: \.self) { i in Text(hits.indices.contains(i) ? hits[i] : "·").font(.system(.body, design: .rounded).weight(.medium)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(hits.indices.contains(i) ? Ink.text : Ink.dim).frame(maxWidth: .infinity, minHeight: 38).background(hits.indices.contains(i) ? Ink.raise : Ink.cell, in: RoundedRectangle(cornerRadius: 11, style: .continuous)) } }
            Text(v["hint"].str.flatMap { $0.isEmpty ? nil : $0 } ?? (s.mine ? "Hold to aim, let go to throw" : " ")).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
        }
        .onAppear { show(true) }.onChange(of: s.key) { _ in show(play.s.fresh) }.onChange(of: s.mine) { m in if !m, arm.at != nil { arm.at = nil; arm.tick = nil }; show() }.onDisappear { arm.tick = nil }
    }
    private func show(_ fresh: Bool = false) {
        var ui: [String: JSON] = [:]; if arm.at != nil { ui["sight"] = [.num(Double(arm.now.x) / 1000), .num(-Double(arm.now.y) / 1000), .num(0.25)] }
        table.show(play.raw, ui: ui, fresh: fresh)
    }
    private func hold(_ l: Lens, _ e: DragGesture.Value) {
        guard play.s.mine else { return }
        let (x, y) = l.touch(Double(e.location.x), Double(e.location.y), upright: true, lift: 0.1), new = arm.at == nil, q = { (z: Double) in max(-3600, min(3600, z)) }
        arm.at = CGPoint(x: q(x * 1000), y: q(-y * 1000 - 620))
        guard new else { return }
        arm.began = uptime(); arm.sway = play.s.v["sway"].double ?? 1; Host.fx(.tick); drift(); show()
        arm.tick = Ticker(every: 1.0 / 60) { [weak arm, weak table] in guard let arm, arm.at != nil else { return }; DartBoard.drift(arm); table?.hold("sight", Double(arm.now.x) / 1000, -Double(arm.now.y) / 1000, 0.25) }
    }
    private func drift() { DartBoard.drift(arm) }
    private static func drift(_ a: Arm) {
        guard let p = a.at else { return }
        let t = uptime() - a.began, k = 150 * a.sway * min(1.7, 0.75 + t * 0.12)
        a.now = CGPoint(x: Double(p.x) + (sin(t * 2.3) + sin(t * 3.7 + 1) * 0.5) * k, y: Double(p.y) + (cos(t * 1.9) + sin(t * 4.3) * 0.45) * k)
    }
    private func loose() {
        guard arm.at != nil else { return }
        drift(); let p = arm.now, j = { (Double.random(in: 0...1) + Double.random(in: 0...1) - 1) * 45 }; arm.at = nil; arm.tick = nil; show()
        if play.s.mine { play.move([.int(Int((Double(p.x) + j()).rounded())), .int(Int((Double(p.y) + j()).rounded()))]) }
    }
}

// MARK: carrom
struct CarromBoard: View {
    @ObservedObject var play: ArcadePlay
    @StateObject private var table: Table3
    @State private var x = 0.0
    @State private var pull: (x: Double, y: Double, w: Double)?
    @State private var from: (Double, Double)?
    @State private var ignore = false
    @State private var rolling = false
    @State private var last = ""
    private static let b = Engine.about["carrom"]?.board ?? .null
    private static func size(_ k: String, _ d: Double) -> Double { b[k].double ?? d }
    private let pr = CarromBoard.size("pr", 15.9), sr = CarromBoard.size("sr", 20.6), base = CarromBoard.size("base", 253), reach = CarromBoard.size("reach", 205)
    init(play: ArcadePlay) { self.play = play; _table = StateObject(wrappedValue: Table3("carrom", play.code3)) }
    private var ready: Bool { play.s.mine && !rolling }
    private var clear: Bool { (play.s.v["p"].arr ?? []).allSatisfy { hypot(($0[2].double ?? 0) - x, ($0[3].double ?? 0) - base) > pr + sr } }
    var body: some View {
        VStack(spacing: 8) {
            Table3View(table: table, shape: 1 / 0.9, down: down, up: { _, _ in shoot() }) { _ in EmptyView() }.accessibilityElement().accessibilityLabel("Carrom board. Pull back from the striker and let go to shoot")
            Slider(value: Binding(get: { x }, set: { x = $0.rounded(); show() }), in: -reach...reach) { Text("Slide the striker") }.labelsHidden().tint(Ink.line).padding(.horizontal, 26).opacity(ready ? 1 : 0).disabled(!ready)
        }
        .onAppear { step() }.onChange(of: play.s.key) { _ in step() }.onChange(of: play.s.mine) { _ in if !rolling { show() } }
    }
    private func show(_ fresh: Bool = false) {
        var ui: [String: JSON] = ["striker": ready ? .num(x) : .null]; if let p = pull { ui["pull"] = [.num(p.x), .num(p.y), .num(p.w)] }
        table.show(play.raw, ui: ui, fresh: fresh)
    }
    private func step() {
        let s = play.s, first = last.isEmpty; guard s.key != last else { return }
        last = s.key; x = (s.v["x"].double ?? 0).rounded(); pull = nil; rolling = false
        if !first, !s.fresh { table.show(play.raw, ui: [:]); if let d = table.film() { rolling = true; let k = last; after(d + 0.05) { if k == last, rolling { rolling = false; show(true) } }; return } }
        show(first || s.fresh)
    }
    private func down(_ l: Lens, _ e: DragGesture.Value) {
        guard ready, !ignore else { return }
        if from == nil {
            let (a, b) = l.on(e.startLocation, lift: 0)
            guard hypot(a * 100 - x, b * 100 - base) < 85 else { ignore = true; return }
            guard clear else { ignore = true; Host.toast("Slide the striker to a clear spot first"); return }
            from = (a * 100, b * 100); Host.fx(.tick)
        }
        let (a, b) = l.on(e.location, lift: 0), dx = from!.0 - a * 100, dy = from!.1 - b * 100, d = hypot(dx, dy)
        pull = d < 14 ? nil : (dx / d, dy / d, min(1, d / 210)); show()
    }
    private func shoot() {
        let p = pull; pull = nil; from = nil; ignore = false
        guard ready else { return }
        show(); guard let p else { return }
        let sign = play.s.v["flip"].bool == true ? -1.0 : 1, v = 500 + p.w * p.w * 1200 + p.w * 3400
        play.move([.int(Int((x * sign).rounded())), .int(Int((p.x * v).rounded()) * Int(sign)), .int(Int((p.y * v).rounded()) * Int(sign))])
    }
}

// MARK: sea battle
struct SeaBoard: View {
    @ObservedObject var play: ArcadePlay
    @StateObject private var his: Table3
    @StateObject private var mine: Table3
    @State private var fleet: [(p: Int, d: Bool)] = []
    @State private var setFor = ""
    @State private var held: (i: Int, off: Int, moved: Bool)?
    @State private var aim = -1
    init(play: ArcadePlay) { self.play = play; _his = StateObject(wrappedValue: Table3("sea", play.code3)); _mine = StateObject(wrappedValue: Table3("sea", play.code3)) }
    private var setting: Bool { play.s.v["set"].bool == true }
    private var sizes: [Int] { listed3(play.s.v["S"]) }
    private var rules: String { (play.s.o.obj == nil ? Engine.saved("sea") : play.s.o).text }
    private var fleetText: String { JSON.arr(fleet.map { [.int($0.p), .int($0.d ? 1 : 0)] }).text }
    private var bad: [Bool] { fleet.count == sizes.count ? (Engine.shared.json("bad", [fleetText, rules]).arr ?? []).map { $0.bool == true } : [] }
    var body: some View {
        Group { if setting { harbour } else { battle } }
            .onAppear { deal(); show(true) }
            .onChange(of: "\(play.s.id)/\(play.s.actor)/\(setting)") { _ in deal(); show(true) }.onChange(of: play.s.key) { _ in if !setting { show(play.s.fresh) } }
    }
    private func deal() { let k = "\(play.s.id)/\(play.s.actor)"; if setting, setFor != k || fleet.count != sizes.count { setFor = k; shuffle() } }
    private func shuffle() { fleet = (Engine.shared.json("deal", [rules]).arr ?? []).map { ($0[0].int ?? 0, $0[1].int == 1) } }
    private func show(_ fresh: Bool = false) {
        if setting { guard fleet.count == sizes.count else { return }; mine.show(play.raw, ui: ["fleet": JSON(fleetText) ?? .null, "bad": .arr(bad.map { .bool($0) })], fresh: fresh) } else {
            his.show(play.raw, ui: ["side": "his", "aim": .int(aim)], fresh: fresh); mine.show(ui: ["side": "mine"], fresh: fresh)
        }
    }
    private func cell(_ p: (Double, Double)) -> (Int, Int) { (Int((p.0 + 5).rounded(.down)), Int((p.1 + 5).rounded(.down))) }

    private var harbour: some View {
        let S = sizes, ok = fleet.count == S.count, wrong = bad.contains(true)
        return VStack(spacing: 10) {
            Table3View(table: mine, shape: 1 / 0.89, down: { l, e in move(cell(l.on(e.startLocation, lift: 0.15)), cell(l.on(e.location, lift: 0.15))) }, up: { _, _ in if let h = held, !h.moved { turn(h.i) }; held = nil }) { l in
                if ok { ForEach(fleet.indices, id: \.self) { i in
                    let f = fleet[i], w = Double(f.d ? 1 : S[i]), h = Double(f.d ? S[i] : 1)
                    l.label("Ship of \(S[i]), row \(f.p / 10 + 1), column \(f.p % 10 + 1)", Double(f.p % 10) - 5 + w / 2, Double(f.p / 10) - 5 + h / 2, w: w, d: h) { turn(i) }
                } }
            }
            Text("Drag to move a ship. Tap one to turn it.").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
            HStack(spacing: 9) { Button("Shuffle") { shuffle(); Host.fx(.dice); show() }.pill(); Button("Ready") { if let f = JSON(fleetText) { play.move(.obj(["fleet": f])) } }.pill(.go).disabled(!ok || wrong) }
        }
    }
    private func move(_ a: (Int, Int), _ z: (Int, Int)) {
        let S = sizes, (x, y) = z
        if held == nil {
            guard let i = fleet.indices.first(where: { i in let f = fleet[i], fx = f.p % 10, fy = f.p / 10, n = S[i]; return f.d ? a.0 == fx && a.1 >= fy && a.1 < fy + n : a.1 == fy && a.0 >= fx && a.0 < fx + n }) else { held = (-1, 0, true); return }
            held = (i, fleet[i].d ? a.1 - fleet[i].p / 10 : a.0 - fleet[i].p % 10, false); Host.fx(.tick)
        }
        guard let h = held, h.i >= 0 else { return }
        let d = fleet[h.i].d, n = S[h.i], nx = max(0, min(d ? 9 : 10 - n, x - (d ? 0 : h.off))), ny = max(0, min(d ? 10 - n : 9, y - (d ? h.off : 0))), q = ny * 10 + nx
        if q != fleet[h.i].p { fleet[h.i].p = q; held?.moved = true; Host.fx(.tick); show() }
    }
    private func turn(_ i: Int) {
        guard fleet.indices.contains(i), sizes.indices.contains(i) else { return }
        let n = sizes[i], x = fleet[i].p % 10, y = fleet[i].p / 10
        fleet[i] = fleet[i].d ? (y * 10 + min(x, 10 - n), false) : (min(y, 10 - n) * 10 + x, true); Host.fx(.hit("wood", 0.6)); show()
    }

    private var battle: some View {
        let s = play.s, v = s.v, can = v["can"].bool ?? false, shots = Array(v["his"].str ?? ""), own = s.seats.indices.contains(s.side) ? s.seats[s.side].name : "", him = s.seats.indices.contains(1 - s.side) ? s.seats[1 - s.side].name : ""
        return VStack(spacing: 9) {
            Table3View(table: his, shape: 1 / 0.89, down: { l, e in let q = can ? square(l.on(e.location, lift: 0)) : -1; if q != aim { aim = q; if q >= 0 { Host.fx(.tick) }; show() } }, up: { l, e in aim = -1; let q = square(l.on(e.location, lift: 0)); if can, q >= 0 { shoot(q, shots) }; show() }) { l in
                ForEach(0..<100, id: \.self) { q in l.label("Row \(q / 10 + 1) column \(q % 10 + 1), \(shots.indices.contains(q) ? (shots[q] == "2" ? "hit" : shots[q] == "1" ? "miss" : "not tried") : "")", Double(q % 10) - 4.5, Double(q / 10) - 4.5) { if can { shoot(q, shots) } } }
            }
            HStack(spacing: 14) {
                Table3View(table: mine, shape: 1 / 0.89) { _ in EmptyView() }.frame(minWidth: 110, idealWidth: 160, maxWidth: 170)
                VStack(alignment: .leading, spacing: 4) {
                    Text(own == "You" ? "Your sea" : "\(own)'s sea").font(.system(.headline, design: .rounded))
                    Text(v["wait"].bool == true ? "Waiting for \(him) to set up" : can ? "Tap a square above to shoot" : " ").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
                }
                Spacer(minLength: 0)
            }
        }
    }
    private func square(_ p: (Double, Double)) -> Int { let (x, y) = cell(p); return x >= 0 && y >= 0 && x < 10 && y < 10 ? y * 10 + x : -1 }
    private func shoot(_ q: Int, _ his: [Character]) { if his.indices.contains(q), his[q] != "0" { Host.fx(.bad); Host.toast("You've already shot there") } else { play.move(.int(q)) } }
}

// MARK: checkers
struct CheckersGrid: View {
    @ObservedObject var play: CheckersPlay
    @StateObject private var table = Table3("checkers")
    @State private var hand: (from: Int, id: String?, moved: Bool)?
    private var n: Int { play.g.n }
    private func xy(_ i: Int) -> (Double, Double) { let q = play.side == 1 ? n * n - 1 - i : i, h = Double(n - 1) / 2; return (Double(q % n) - h, Double(q / n) - h) }
    private func cell(_ p: (Double, Double)) -> Int? { let c = Int((p.0 + Double(n) / 2).rounded(.down)), r = Int((p.1 + Double(n) / 2).rounded(.down)); guard c >= 0, r >= 0, c < n, r < n else { return nil }; let q = r * n + c; return play.side == 1 ? n * n - 1 - q : q }
    private var out: JSON {
        let g = play.g, l = g.l
        return ["n": .int(g.n), "flip": .bool(play.side == 1), "b": .str(String(g.b.map { p -> Character in p == 0 ? "." : Checkers.own(p) == 0 ? (Checkers.king(p) ? "A" : "a") : Checkers.king(p) ? "B" : "b" })), "l": l.map { [.int($0.a), .int($0.z), .int($0.cap)] } ?? .null, "sel": .int(play.mine ? play.sel ?? -1 : -1), "to": .arr(play.targets.sorted().map { .int($0) }), "can": .arr(play.mine ? play.movable.sorted().map { .int($0) } : [])]
    }
    var body: some View {
        let to = play.targets, v = out
        Table3View(table: table, shape: 1 / 0.86, down: { l, e in
            if hand == nil { let i = cell(l.on(e.startLocation)) ?? -1, p = i >= 0 ? xy(i) : (99, 99); hand = (i, i >= 0 ? table.piece(p.0, p.1) : nil, false) }
            guard let h = hand, let id = h.id, h.moved || hypot(e.translation.width, e.translation.height) > 9 else { return }
            if !h.moved { guard play.lift(h.from) else { hand = (h.from, nil, true); return }; hand!.moved = true }
            let (x, z) = l.on(e.location, lift: 0.5); table.hold(id, x, 0.5, z - 0.7)
        }, up: { _, _ in
            guard let h = hand else { return }
            hand = nil
            if h.moved { if h.id != nil, let p = table.hand { play.drop(h.from, on: cell((p.x, p.z))); show() } } else if h.from >= 0 { play.tap(h.from) }
        }) { l in
            ForEach(0..<n * n, id: \.self) { v in if (v % n + v / n) % 2 == 1 { let i = play.side == 1 ? n * n - 1 - v : v, (x, z) = xy(i); l.label(label(i, v, to.contains(i)), x, z) { play.tap(i) } } }
        }
        .onAppear { show(true) }.onChange(of: v) { _ in if hand?.moved != true { show() } }.onChange(of: n) { _ in show(true) }.onChange(of: play.side) { _ in show(true) }
    }
    private func show(_ fresh: Bool = false) { table.show(v: out, fresh: fresh) }
    private func label(_ i: Int, _ v: Int, _ to: Bool) -> String {
        let p = play.g.b[i], who = p > 0 ? "\(play.names[Checkers.own(p)] == "You" ? "your" : play.names[Checkers.own(p)]) \(Checkers.king(p) ? "king" : "piece")" : "empty"
        return "Row \(v / n + 1) column \(v % n + 1), \(who)\(to ? ", you can move here" : "")"
    }
}

// MARK: noughts and crosses
struct NoughtsGrid: View {
    @ObservedObject var play: NoughtsPlay
    @StateObject private var table = Table3("noughts")
    private var n: Int { play.g.m == .four ? 5 : 3 }
    private var nine: Bool { play.g.m == .nine }
    private func xy(_ i: Int) -> (Double, Double) {
        if nine { let k = i / 9, j = i % 9; return (Double(k % 3 - 1) * 3.42 + Double(j % 3 - 1), Double(k / 3 - 1) * 3.42 + Double(j / 3 - 1)) }
        let h = Double(n - 1) / 2; return (Double(i % n) - h, Double(i / n) - h)
    }
    private var total: Int { nine ? 81 : n * n }
    private var out: JSON {
        let g = play.g
        return ["n": .int(n), "nine": .bool(nine), "b": .arr((0..<total).map { i in let o = g.own(i); return o == 0 ? 0 : g.m == .big ? ["o": .int(o), "s": .int(g.size(i))] : ["o": .int(o)] }), "lock": .int(g.blocked ?? -1), "W": nine ? .arr(g.W.map { .int($0) }) : .null, "f": .int(nine && g.w == nil ? g.f : -2), "live": .bool(g.w == nil), "line": g.line.map { .arr($0.map { .int($0) }) } ?? .null,
                "old": .int(play.fading ?? -1), "ban": .arr(play.ban.sorted().map { .int($0) }), "can": .arr((0..<total).filter { play.canUse($0) }.map { .int($0) }), "pick": .int(play.from ?? -1)]
    }
    var body: some View {
        let v = out, g = play.g
        Table3View(table: table, shape: 1 / 0.86, up: { l, e in guard hypot(e.translation.width, e.translation.height) < 24 else { return }; let p = l.on(e.location, lift: 0.1); if let i = (0..<total).first(where: { let q = xy($0); return max(abs(q.0 - p.0), abs(q.1 - p.1)) < 0.52 }) { play.tap(i) } }) { l in
            ForEach(0..<total, id: \.self) { i in
                let (x, z) = xy(i), o = g.own(i), j = nine ? i % 9 : i
                l.label("\(nine ? "Board \(i / 9 + 1), " : "")row \(j / n + 1) column \(j % n + 1), \(g.blocked == i ? "blocked" : o == 1 ? "cross" : o == 2 ? "nought" : "empty")", x, z) { play.tap(i) }
            }
        }
        .onAppear { show(true) }.onChange(of: v) { _ in show() }.onChange(of: play.g.m) { _ in show(true) }
    }
    private func show(_ fresh: Bool = false) { table.show(v: out, fresh: fresh) }
}
