import Foundation

public struct V3: Equatable {
    public var x, y, z: Double
    public init(_ x: Double = 0, _ y: Double = 0, _ z: Double = 0) { self.x = x; self.y = y; self.z = z }
}
public struct Turn: Equatable { // a rotation, as a quaternion
    public var x, y, z, w: Double
    public init(x: Double = 0, y: Double = 0, z: Double = 0, w: Double = 1) { self.x = x; self.y = y; self.z = z; self.w = w }
    /// Tilt about x, then y, then z, in the same order as the web game.
    static func tilt(_ a: Double, _ b: Double, _ c: Double) -> Turn {
        let (s1, c1, s2, c2, s3, c3) = (sin(a / 2), cos(a / 2), sin(b / 2), cos(b / 2), sin(c / 2), cos(c / 2))
        return Turn(x: s1 * c2 * c3 + c1 * s2 * s3, y: c1 * s2 * c3 - s1 * c2 * s3, z: c1 * c2 * s3 + s1 * s2 * c3, w: c1 * c2 * c3 - s1 * s2 * s3)
    }
    func mix(_ b: Turn, _ t: Double) -> Turn {
        var b = b, d = x * b.x + y * b.y + z * b.z + w * b.w
        if d < 0 { b = Turn(x: -b.x, y: -b.y, z: -b.z, w: -b.w); d = -d }
        var p = 1 - t, q = t
        if d < 0.9995 { let a = acos(d), s = sin(a); p = sin((1 - t) * a) / s; q = sin(t * a) / s }
        let r = Turn(x: x * p + b.x * q, y: y * p + b.y * q, z: z * p + b.z * q, w: w * p + b.w * q), n = (r.x * r.x + r.y * r.y + r.z * r.z + r.w * r.w).squareRoot()
        return Turn(x: r.x / n, y: r.y / n, z: r.z / n, w: r.w / n)
    }
}

/// The shared tower at an online table.
struct Tower: Equatable {
    struct Over: Equatable { var at: Int, side: Int, x: Double, z: Double, who: Int }
    var n = 1, id = "", seats: [Seat] = [], turn = 0, moves = 0, rev = 0, by = "", built = 12, top = 0, m: Int?, over: Over?, b: [[Int]] = []
    init() {}
    init?(_ j: JSON) {
        guard let n = j["n"].int(in: 1...1_000_000_000), let rev = j["rev"].int(in: 0...1_000_000), let id = j["id"].str, let by = j["by"].str, let s = j["seats"].arr, (1...8).contains(s.count),
              let turn = j["turn"].int(in: 0...s.count - 1), let moves = j["moves"].int(in: 0...999), let built = j["built"].int(in: 12...99), let top = j["top"].int(in: 0...2), let b = j["b"].arr, b.count == TumblePlay.layers * 3 else { return nil }
        for x in s { guard let p = x["pid"].str else { return nil }; seats.append(Seat(pid: p, name: nice(x["name"].str))) }
        for x in b {
            guard let v = x.ints(-200...300), v.count == 5, (0...99).contains(v[0]), (-1...1).contains(v[1]), (20...300).contains(v[2]), (-99...99).contains(v[3]), (-200...200).contains(v[4]) else { return nil }
            self.b.append(v)
        }
        if !j["m"].isNull { guard let v = j["m"].int(in: 0...TumblePlay.layers * 3 - 1) else { return nil }; m = v }
        let o = j["over"]
        if o.obj != nil {
            guard let at = o["at"].int(in: 0...99), let side = o["side"].int(in: -1...1), let x = o["x"].double, abs(x) <= 2, let z = o["z"].double, abs(z) <= 2, let who = o["who"].int(in: 0...s.count - 1) else { return nil }
            over = Over(at: at, side: side, x: x, z: z, who: who)
        }
        (self.n, self.rev, self.id, self.by, self.turn, self.moves, self.built, self.top) = (n, rev, id, by, turn, moves, built, top)
    }
    var json: JSON {
        .obj(["n": .int(n), "id": .str(id), "seats": .arr(seats.map { .obj(["pid": .str($0.pid), "name": .str($0.name)]) }), "turn": .int(turn), "moves": .int(moves), "rev": .int(rev), "by": .str(by), "built": .int(built), "top": .int(top), "m": .maybe(m),
              "over": over.map { .obj(["at": .int($0.at), "side": .int($0.side), "x": .num($0.x), "z": .num($0.z), "who": .int($0.who)]) } ?? .null, "b": .arr(b.map { .ints($0) })])
    }
    func newer(than o: Tower) -> Bool { n != o.n ? n > o.n : id != o.id ? id > o.id : rev != o.rev ? rev > o.rev : by > o.by }
}

/// The block tower: how it leans, wobbles and falls. The 3D scene only draws it.
public final class TumblePlay: Live {
    public static let layers = 12, height = 0.7
    public struct Block {
        public var l: Int, s: Int, t: Double, j: Double, e: Double, p = 0.0, v = 0.0, wood = Int.random(in: 0..<4)
        public var pos = V3(), rot = Turn(), lit = false
    }
    /// How each block is thrown when the tower goes.
    public struct Fall { public var velocity: [V3], spin: [V3] }

    public private(set) var blocks: [Block] = [], built = 12, top = 0, moves = 0, turn = 0, players = 1
    public private(set) var wobble = 0.0, over = false, fall: Fall?, tower = 0 // `tower` goes up each time it's stacked again
    public private(set) var message = "", end: End?, held: Int?
    public private(set) var best = Store.json("tumble_best").int ?? 0
    public var change: () -> Void = {}
    public let online: Bool
    private var strain = 1.0, doom = false, goal = 0.0, ghost: (i: Int, p: Double, w: Double)?, clock = 0.0
    private var fly: (i: Int, from: V3, q: Turn, to: V3, r: Turn, t: Double)?

    // at a table
    public private(set) var table: Table?, folks: [Folk] = [], notice: String?
    public let pid = myId("tumble")
    private var G: Tower?, sent = 0.0, lone = 0, gone = 0, lost = 0, key = "", ticker: Ticker?, run = 0
    public var onRefused: (String) -> Void = { _ in }

    public init(players: Int) { self.players = players; online = false; super.init(); start() }
    public init(code: String, fresh: Bool) {
        online = true; super.init(); start()
        let t = Table(path: "tumble", code: code, fresh: fresh); table = t
        t.onTick = { [weak self] in self?.sync() }
        t.onCode = { [weak self] c in Store.remember("tumble", c); self?.poke() }
        t.onRefused = { [weak self] why in self?.close(); self?.onRefused(why) }
        Store.remember("tumble", code)
        t.share(["on": .bool(true), "pid": .str(pid), "name": .str(nice(Store.name)), "t": .int(now())])
        t.connect()
        ticker = Ticker(every: 1) { [weak self] in self?.second() }
    }
    private func rnd(_ a: Double, _ b: Double) -> Double { Double.random(in: a...b) }

    // MARK: the tower
    private func start(_ g: Tower? = nil) {
        run += 1; held = nil; fly = nil; ghost = nil; fall = nil; over = false; end = nil; wobble = 0; moves = 0; turn = 0; built = Self.layers; top = 0; tower += 1
        if let g {
            built = g.built; top = g.top; moves = g.moves; turn = g.turn; players = g.seats.count
            blocks = g.b.map { Block(l: $0[0], s: $0[1], t: Double($0[2]) / 100, j: Double($0[3]) / 1000, e: Double($0[4]) / 1000) }
        } else {
            blocks = []
            for l in 0..<Self.layers { for s in -1...1 { blocks.append(Block(l: l, s: s, t: rnd(0.5, 1.6), j: rnd(-0.012, 0.012), e: rnd(-0.03, 0.03))) } }
        }
        for i in blocks.indices { blocks[i].pos = place(blocks[i]); blocks[i].rot = rest(blocks[i]) }
        weigh(); hello(); poke()
    }
    private func place(_ b: Block) -> V3 { let a = b.p + b.e, c = Double(b.s) + b.j, y = (Double(b.l) + 0.5) * Self.height; return b.l % 2 == 1 ? V3(c, y, a) : V3(a, y, c) }
    private func rest(_ b: Block) -> Turn { .tilt(0, b.l % 2 == 1 ? -.pi / 2 : 0, 0) }
    /// How far the weight above each layer sits inside what holds it up.
    func margin(_ skip: Int? = nil) -> (min: Double, at: Int, side: Int) {
        var low = 9.0, at = 0, side = 1
        let on = blocks.indices.filter { $0 != skip }, last = on.map { blocks[$0].l }.max() ?? 0
        for k in 0..<last {
            var lo = 9.0, hi = -9.0, sum = 0.0, n = 0.0
            for i in on {
                let b = blocks[i]
                if b.l == k { lo = min(lo, Double(b.s) - 0.5); hi = max(hi, Double(b.s) + 0.5) } else if b.l > k { let q = place(b); sum += k % 2 == 1 ? q.x : q.z; n += 1 }
            }
            let c = sum / n, m = min(c - lo, hi - c)
            if m < low { low = m; at = k; side = c - lo < hi - c ? -1 : 1 }
        }
        return (low, at, side)
    }
    /// How safely the tower would stand without this block.
    public func spare(_ i: Int) -> Double { margin(i).min }
    private func weigh() {
        var w = 0.0
        for k in 0..<max(0, built - 1) { let n = blocks.filter { $0.l == k }.count; w += n == 1 ? 0.16 : n == 2 ? 0.06 : 0 }
        strain = 1 + w * 1.5 + Double(built - Self.layers) * 0.12
    }

    // MARK: words
    public var mood: String { wobble > 0.62 ? "About to go" : wobble > 0.28 ? "Wobbling" : "Steady" }
    public var sway: Double { sin(clock * 5.2) * min(1, wobble) }
    public var tall: Double { Double(built) * Self.height }
    public var seats: [(name: String, now: Bool, here: Bool)] { (G?.seats ?? []).enumerated().map { i, s in (s.pid == pid ? "You" : s.name, i == G!.turn, here(s.pid)) } }
    public var title: String {
        if online { return G == nil ? "Tumble tower" : mine ? "Your turn" : "\(seat.name)'s turn" }
        return players == 1 ? "Tumble tower" : "Player \(turn + 1)"
    }
    public var code: String { table?.code ?? "" }
    public var up: Bool { table?.up ?? false }
    public var url: URL { URL(string: "\(Host.base)/tumble#\(code)") ?? Host.link("/tumble") }
    /// The waiting room shows before a game, and when everyone else has been gone a while.
    public var inLobby: Bool { online && (G == nil || G!.over == nil && lone > 0 && now() - lone > 12000) }
    private func say(_ t: String) { if message != t { message = t; poke() } }
    private func hello() {
        if online { message = G == nil ? "" : !seated ? "You're watching. You'll be in the next game." : mine ? "Slide a block out slowly." : "Look around while you wait." } else if moves == 0 { message = players == 1 ? "Slide a block out slowly. Drag the background to look around." : "Slide a block out slowly, then pass the phone on." }
    }

    // MARK: touch
    public func grab(_ i: Int) -> Bool {
        guard held == nil, !over, fly == nil, blocks.indices.contains(i), !online || mine else { return false }
        let full = top == 0 ? built - 1 : built - 2
        if blocks[i].l >= full { Host.fx(.bad); say("Top rows are off limits. Take one from lower down."); return false }
        if blocks.indices.contains(where: { $0 != i && blocks[$0].p != 0 }) { return false }
        held = i; goal = blocks[i].p; blocks[i].lit = true; doom = margin(i).min <= 0; Host.fx(.tick)
        let t = blocks[i].t; say(t > 1.25 ? "This one is tight." : t < 0.8 ? "This one is loose." : "This one gives a little.")
        return true
    }
    /// How far out the finger wants the block, in block widths.
    public func pull(to p: Double) { goal = p }
    /// The block's resting place, and a point one step along the way it slides.
    public func track(_ i: Int) -> (V3, V3, Double) { let a = place(blocks[i]); var b = a; if blocks[i].l % 2 == 1 { b.z += 1 } else { b.x += 1 }; return (a, b, blocks[i].p) }
    public func release() { guard let i = held else { return }; blocks[i].lit = false; held = nil; if online { table?.share(["d": .null]) } }

    // MARK: every frame
    public func step(_ dt0: Double) {
        let dt = min(0.04, dt0); clock += dt
        guard fall == nil else { return }
        for i in blocks.indices {
            if i == held {
                let lim = 11 / blocks[i].t; blocks[i].v = min(lim, max(-lim, (goal - blocks[i].p) * 14)); blocks[i].p += blocks[i].v * dt
                let v = abs(blocks[i].v); wobble += (v * 0.04 + max(0, v - 2.5) * 0.1) * blocks[i].t * strain * dt
                if doom { wobble = max(wobble, abs(blocks[i].p) / 1.4) }
            } else if let g = ghost, g.i == i {
                blocks[i].p += (g.p - blocks[i].p) * min(1, dt * 16); wobble += (min(0.98, g.w) - wobble) * min(1, dt * 10)
            } else if blocks[i].p != 0, i != fly?.i { blocks[i].p *= exp(-dt * 7); if abs(blocks[i].p) < 0.01 { blocks[i].p = 0 } }
        }
        wobble *= exp(-dt * (held != nil ? 0.7 : 1.3))
        let sw = wobble * 0.55 + (strain - 1) * 0.012, sx = sin(clock * 5.2) * sw, sz = cos(clock * 4.3) * sw * 0.8
        for i in blocks.indices where i != fly?.i {
            var p = place(blocks[i]); let h = pow(p.y / tall, 2)
            p.x += sx * h; p.z += sz * h; blocks[i].pos = p; blocks[i].rot = .tilt(sz * h * 0.12, blocks[i].l % 2 == 1 ? -.pi / 2 : 0, -sx * h * 0.12)
        }
        if var f = fly {
            f.t = min(1, f.t + dt / 0.95); fly = f
            let t = f.t * f.t * (3 - 2 * f.t), i = 1 - t, y = tall + 2.6
            func arc(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double { i * i * i * a + 3 * i * i * t * b + 3 * i * t * t * c + t * t * t * d }
            blocks[f.i].pos = V3(arc(f.from.x, f.from.x * 1.3, f.to.x, f.to.x), arc(f.from.y, y, y, f.to.y), arc(f.from.z, f.from.z * 1.3, f.to.z, f.to.z))
            blocks[f.i].rot = f.q.mix(f.r, t)
            if f.t >= 1 { landed() }
        }
        if online, let h = held, uptime() - sent > 0.06 { sent = uptime(); table?.share(["d": .obj(["i": .int(h), "p": .num((blocks[h].p * 1000).rounded() / 1000), "w": .num((wobble * 1000).rounded() / 1000)])]) }
        if wobble >= 1, !online || mine { topple() } else if let h = held, abs(blocks[h].p) > 2.15 { pulled(h) }
    }
    private func pulled(_ i: Int) {
        held = nil; blocks[i].lit = false; let from = blocks[i].pos, q = blocks[i].rot
        if top == 0 { built += 1 }
        blocks[i].l = built - 1; blocks[i].s = [0, -1, 1][top]; blocks[i].p = 0; top = (top + 1) % 3
        blocks[i].j = rnd(-20, 20).rounded() / 1000; blocks[i].e = rnd(-80, 80).rounded() / 1000
        if online, var g = pack() { g.turn = next(); g.moves = moves + 1; g.m = i; put(g) }
        launch(i, from, q)
    }
    private func launch(_ i: Int, _ from: V3, _ q: Turn) { fly = (i, from, q, place(blocks[i]), rest(blocks[i]), 0); Host.fx(.knock(0.4)); poke() }
    private func landed() {
        fly = nil; Host.fx(.knock(0.8)); weigh(); wobble = min(0.9, wobble + 0.05 * strain)
        if online {
            guard let g = G else { return }
            moves = g.moves; turn = g.turn; hello(); poke()
            if margin().min <= 0 { topple(nil, g.seats.firstIndex { $0.pid == g.by }) }
            return
        }
        moves += 1; turn = (turn + 1) % players
        if players == 1, moves > best { best = moves; Store.set("tumble_best", .int(best)) }
        message = players > 1 ? "Your turn. Find a loose one." : strain > 2 ? "Very shaky now. Go gently." : strain > 1.5 ? "Getting wobbly." : "Nice. Next one."
        poke()
        if margin().min <= 0 { topple() }
    }
    private func topple(_ o: Tower.Over? = nil, _ by: Int? = nil) {
        if over { return }
        over = true; let who = o?.who ?? by ?? turn, f = margin(held), at = o?.at ?? f.at, side = o?.side ?? f.side
        if let h = held { blocks[h].lit = false }
        held = nil; fly = nil; ghost = nil
        var lean = V3(rnd(-0.4, 0.4), 0, rnd(-0.4, 0.4)); if at % 2 == 1 { lean.x = Double(side) } else { lean.z = Double(side) }
        if let o { lean = V3(o.x, 0, o.z) }
        if online, o == nil, var g = G, g.seats.indices.contains(who), g.seats[who].pid == pid { g.rev += 1; g.m = nil; g.over = .init(at: at, side: side, x: lean.x, z: lean.z, who: who); put(g) }
        var v: [V3] = [], s: [V3] = []
        for b in blocks {
            let h = Double(max(0, b.l - at)) / Double(built) * 7.5
            v.append(V3(lean.x * h + rnd(-0.2, 0.2), 0, lean.z * h + rnd(-0.2, 0.2))); s.append(V3(lean.z * h * 0.25, rnd(-0.3, 0.3), -lean.x * h * 0.25))
        }
        fall = Fall(velocity: v, spin: s); message = ""; Host.fx(.lose); poke()
        let r = run
        after(2.3) { [weak self] in guard let self, self.run == r else { return }; self.showEnd(who) }
    }
    private func showEnd(_ who: Int) {
        let n = "\(moves) block\(moves == 1 ? "" : "s")"
        let loser = online && G!.seats.indices.contains(who) ? (G!.seats[who].pid == pid ? "You knocked it over" : "\(G!.seats[who].name) loses") : players == 1 ? "Timber!" : "Player \(who + 1) loses"
        end = End(title: loser, sub: players == 1 && !online ? (moves > 0 && moves >= best ? "\(n) moved. That's your best yet." : "\(n) moved. Your best is \(best).") : "The tower fell after \(n).",
                  main: .init(title: "Stack it again") { [weak self] in guard let self else { return }; self.online ? self.deal() : self.start() }, other: .init(title: online ? "Leave the table" : "Change players") { [weak self] in self?.change() })
        poke()
    }
    public func again() { if !online { start() } }

    // MARK: at a table
    private var seat: Seat { G.map { $0.seats[$0.turn] } ?? Seat(pid: "", name: "Player") }
    public var mine: Bool { G != nil && G!.over == nil && seat.pid == pid }
    private var seated: Bool { G?.seats.contains { $0.pid == pid } ?? false }
    private func here(_ id: String) -> Bool { folks.contains { $0.pid == id } }
    private func next() -> Int {
        guard let g = G else { return 0 }; let n = g.seats.count
        for i in 1...n { let k = (g.turn + i) % n; if here(g.seats[k].pid) { return k } }
        return (g.turn + 1) % n
    }
    private func pack() -> Tower? {
        guard var g = G else { return nil }
        g.moves = moves; g.rev += 1; g.by = pid; g.built = built; g.top = top; g.m = nil; g.over = nil
        g.b = blocks.map { [$0.l, $0.s, Int(($0.t * 100).rounded()), Int(($0.j * 1000).rounded()), Int(($0.e * 1000).rounded())] }
        return g
    }
    private func put(_ g: Tower) { G = g; table?.share(["g": g.json, "d": .null]) }
    public func deal() {
        let t = folks
        if t.count < 2 { G = nil; table?.saved = .null; table?.share(["g": .null]); start(); sync(); return }
        var g = Tower(); g.n = max(G?.n ?? 0, t.map { $0.q["g"]["n"].int ?? 0 }.max() ?? 0) + 1; g.id = uid(); g.by = pid
        g.seats = t.map { Seat(pid: $0.pid, name: $0.name) }; g.turn = g.n % t.count
        for l in 0..<Self.layers { for s in -1...1 { g.b.append([l, s, Int.random(in: 50...160), Int.random(in: -12...12), Int.random(in: -30...30)]) } }
        put(g); start(g); sync()
    }
    private func take(_ g: Tower) {
        let old = G, step = old?.id == g.id && g.rev == old!.rev + 1
        if fly != nil, step { landed() }
        G = g; table?.share(["g": g.json, "d": .null])
        if step, let o = g.over { if fall == nil { ghost = nil; topple(o) }; return }
        if step, let i = g.m, fall == nil, held == nil {
            let n = g.b[i], from = blocks[i].pos, q = blocks[i].rot; ghost = nil; built = g.built; top = g.top
            blocks[i].lit = false; blocks[i].l = n[0]; blocks[i].s = n[1]; blocks[i].j = Double(n[3]) / 1000; blocks[i].e = Double(n[4]) / 1000; blocks[i].p = 0
            return launch(i, from, q)
        }
        start(g); if let o = g.over { topple(o) }
    }
    private func sync() {
        guard let table else { return }
        folks = table.folks
        var g = G
        for p in folks where p.pid != pid { if let x = Tower(p.q["g"]), g == nil || x.newer(than: g!) { g = x } }
        if g == nil, let x = Tower(table.saved), x.over == nil { g = x }
        table.saved = .null
        if let g, g != G { take(g) }
        if (G?.seats.filter { here($0.pid) }.count ?? 0) >= 2 { lone = 0 } else if lone == 0 { lone = now() }
        var spot: (i: Int, p: Double, w: Double)?
        if let G, G.over == nil, !mine, fly == nil, fall == nil, let d = folks.first(where: { $0.pid == seat.pid })?.q["d"], let i = d["i"].int(in: 0...blocks.count - 1), let p = d["p"].double, abs(p) <= 4, let w = d["w"].double, (0...9).contains(w) { spot = (i, p, w) }
        if let o = ghost, o.i != spot?.i { blocks[o.i].lit = false }
        if let s = spot { blocks[s.i].lit = true }
        ghost = spot
        let k = folks.map { $0.pid + $0.name }.joined() + (G.map { "\($0.id)\($0.rev)" } ?? "") + "\(up)\(inLobby)"
        if k != key { key = k; poke() }
    }
    /// A player who has dropped off for 10 seconds gets skipped.
    private func second() {
        let t = now()
        guard up else {
            if lost == 0 { lost = t }
            if t - lost > 2500, notice == nil { notice = "Reconnecting…"; poke() }
            return
        }
        if lost > 0 { lost = 0; notice = nil; poke() }
        if let g = G, g.over == nil, !here(seat.pid) {
            if gone == 0 { gone = t; notice = "Waiting for \(seat.name) to come back."; poke() }
            if t - gone > 10000, g.seats.first(where: { here($0.pid) })?.pid == pid { gone = 0; notice = nil; var x = g; x.rev += 1; x.by = pid; x.m = nil; x.turn = next(); put(x); start(x) }
        } else if gone > 0 { gone = 0; notice = nil; poke() }
        sync()
    }
    public func close() { run += 1; ticker = nil; table?.close() }
    public func leave() { close(); Store.remember("tumble", nil) }
}
