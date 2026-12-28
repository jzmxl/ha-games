import Foundation

/// Noughts and crosses rules, bot and puzzle maker, the same as the web game's
/// engine. Players are 0 (crosses) and 1 (noughts).
public struct Noughts: Equatable {
    public enum Mode: String, CaseIterable { case classic, vanish, big, nine, four, back }
    public enum Move: Equatable { case put(Int, Int), swap(Int, Int), block(Int), double }
    public var m: Mode
    public var b: [Int] = []          // marks: 0, 1 crosses, 2 noughts
    public var stack: [[Int]] = []    // Big eats small: player * 3 + size, bottom first
    public var t = 0, w: Int?, line: [Int]?, n = 0, c: [[Int]]?, blocked: Int?, blocker = 0, d = 0
    public var q: [[Int]] = [], h: [[Int]] = [], W: [Int] = [], f = -1

    static let L3 = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]]
    static let L4: [[Int]] = {
        var out: [[Int]] = []
        for y in 0..<5 { for x in 0..<5 { for (dx, dy) in [(1, 0), (0, 1), (1, 1), (-1, 1)] {
            let ex = x + dx * 3, ey = y + dy * 3
            if ex >= 0, ex < 5, ey < 5 { out.append((0..<4).map { (y + dy * $0) * 5 + x + dx * $0 }) }
        } } }
        return out
    }()
    public static func cells(_ m: Mode) -> Int { m == .nine ? 81 : m == .four ? 25 : 9 }
    public var count: Int { Noughts.cells(m) }
    var lines: [[Int]] { m == .four ? Noughts.L4 : Noughts.L3 }

    public init(_ m: Mode, starter: Int = 0, cards: Bool = false) {
        self.m = m; t = starter; c = cards ? [[1, 1, 1], [1, 1, 1]] : nil
        if m == .big { stack = Array(repeating: [], count: 9); h = [[2, 2, 2], [2, 2, 2]] } else { b = Array(repeating: 0, count: Noughts.cells(m)) }
        if m == .vanish { q = [[], []] }
        if m == .nine { W = Array(repeating: -1, count: 9) }
    }
    /// Who shows on a square: 0 nobody, 1 crosses, 2 noughts.
    @inline(__always) public func own(_ i: Int) -> Int { m == .big ? (stack[i].last.map { $0 > 2 ? 2 : 1 } ?? 0) : b[i] }
    @inline(__always) public func size(_ i: Int) -> Int { stack[i].last.map { $0 % 3 } ?? -1 }
    func lineFor(_ p: Int, _ k: Int = -1) -> [Int]? {
        let o = k < 0 ? 0 : k * 9, v = p + 1
        for l in lines where l.allSatisfy({ own(o + $0) == v }) { return o > 0 ? l.map { $0 + o } : l }
        return nil
    }
    func fits(_ i: Int, _ s: Int) -> Bool {
        if blocked == i { return false }
        if m == .big { return h[t][s] > 0 && size(i) < s }
        if b[i] != 0 { return false }
        if m == .nine { let k = i / 9; return W[k] < 0 && (f < 0 || f == k) }
        return true
    }
    mutating func drop(_ i: Int, _ s: Int) {
        let p = t
        if m == .big { stack[i].append(p * 3 + s); h[p][s] -= 1; return }
        if m == .vanish { if q[p].count == 3 { b[q[p].removeFirst()] = 0 }; q[p].append(i) }
        b[i] = p + 1
    }
    func makesLine(_ i: Int, _ s: Int) -> Bool { var c = self; c.drop(i, s); return c.lineFor(t, m == .nine ? i / 9 : -1) != nil }
    public func puts() -> [Move] {
        if w != nil { return [] }
        var out: [Move] = []
        for i in 0..<count {
            if m == .big { for s in 0..<3 where fits(i, s) && !(d > 0 && makesLine(i, s)) { out.append(.put(i, s)) } } else if fits(i, 0) && !(d > 0 && makesLine(i, 0)) { out.append(.put(i, 0)) }
        }
        return out
    }
    func live(_ i: Int) -> Bool { m != .nine || W[i / 9] < 0 }
    public func cardMoves() -> [Move] {
        guard w == nil, let c, d == 0 else { return [] }
        var out: [Move] = []; let me = t + 1
        if c[t][0] > 0 { for a in 0..<count where own(a) == me && live(a) { for z in 0..<count where own(z) == 3 - me && live(z) { out.append(.swap(a, z)) } } }
        if c[t][1] > 0, blocked == nil { for i in 0..<count where canBlock(i) { out.append(.block(i)) } }
        if c[t][2] > 0, canDouble { out.append(.double) }
        return out
    }
    /// You can block an empty square, unless it would win you a line next go.
    public func canBlock(_ i: Int) -> Bool {
        if own(i) != 0 || !live(i) || blocked != nil { return false }
        var c = self; c.f = -1
        if m == .big { for s in 0..<3 where h[t][s] > 0 && c.makesLine(i, s) { return false } } else if m != .back && c.makesLine(i, 0) { return false }
        c.blocked = i; c.blocker = t; c.f = f
        return !c.puts().isEmpty
    }
    public var canDouble: Bool { var c = self; c.d = 2; return c.puts().count > 1 }
    public func legal(_ v: Move) -> Bool {
        if w != nil { return false }
        if case .put(let i, let s) = v { return i >= 0 && i < count && (0..<3).contains(s) && fits(i, s) && !(d > 0 && makesLine(i, s)) }
        guard let c, d == 0 else { return false }
        switch v {
        case .swap(let a, let z): return c[t][0] > 0 && (0..<count).contains(a) && (0..<count).contains(z) && own(a) == t + 1 && own(z) == 2 - t && live(a) && live(z)
        case .block(let i): return c[t][1] > 0 && i >= 0 && i < count && canBlock(i)
        case .double: return c[t][2] > 0 && canDouble
        default: return false
        }
    }
    private mutating func settle(_ mover: Int) {
        if m == .nine {
            for p in [mover, 1 - mover] { if let l = Noughts.L3.first(where: { $0.allSatisfy { W[$0] == p } }) { w = p; line = l; return } }
            if W.allSatisfy({ $0 >= 0 }) { let a = W.filter { $0 == 0 }.count, z = W.filter { $0 == 1 }.count; w = a > z ? 0 : z > a ? 1 : 2 }
            return
        }
        for p in [mover, 1 - mover] { if let l = lineFor(p) { w = m == .back ? 1 - p : p; line = l; return } }
    }
    private mutating func small(_ k: Int, _ mover: Int) {
        if W[k] >= 0 { return }
        for p in [mover, 1 - mover] where lineFor(p, k) != nil { W[k] = p; return }
        if b[k * 9..<k * 9 + 9].allSatisfy({ $0 > 0 }) { W[k] = 2 }
    }
    private mutating func flip() { // hand over, skipping anyone who can't move
        t = 1 - t
        if w != nil { return }
        d = 0
        if blocked != nil, blocker == t { blocked = nil }
        if m == .vanish && n >= 80 { w = 2; return }
        if !puts().isEmpty { return }
        if blocked != nil { blocked = nil; if !puts().isEmpty { return } }
        if m == .big { t = 1 - t; if !puts().isEmpty { return }; t = 1 - t }
        w = 2
    }
    public func play(_ v: Move) -> Noughts {
        var g = self; let p = t
        switch v {
        case .block(let i): g.c![p][1] = 0; g.blocked = i; g.blocker = p; return g
        case .double: g.c![p][2] = 0; g.d = 2; return g
        case .swap(let a, let z):
            g.n += 1; g.c![p][0] = 0
            if m == .big { g.stack.swapAt(a, z) } else { g.b.swapAt(a, z) }
            if m == .vanish { if let i = g.q[p].firstIndex(of: a) { g.q[p][i] = z }; if let i = g.q[1 - p].firstIndex(of: z) { g.q[1 - p][i] = a } }
            if m == .nine { g.small(a / 9, p); g.small(z / 9, p); g.f = -1 }
            g.settle(p); g.flip(); return g
        case .put(let i, let s):
            g.n += 1; g.drop(i, s)
            if m == .nine { g.small(i / 9, p); g.f = g.W[i % 9] < 0 ? i % 9 : -1 }
            g.settle(p)
            if g.w == nil && g.d == 2 { g.d = 1; if !g.puts().isEmpty { return g } }
            g.flip(); return g
        }
    }

    // MARK: bot
    public enum Level: String, CaseIterable { case easy, medium, hard, expert }
    private static let WT = [0.0, 1, 6, 30, 60]
    private func lineScore(_ lines: [[Int]], _ me: Int, _ at: (Int) -> Int) -> Double {
        var v = 0.0
        for l in lines {
            var a = 0, z = 0
            for i in l { let o = at(i); if o == me { a += 1 } else if o != 0 { z += 1 } }
            if a > 0 && z == 0 { v += Noughts.WT[a] } else if z > 0 && a == 0 { v -= Noughts.WT[z] }
        }
        return v
    }
    private func judge() -> Double {
        let me = t + 1
        if m == .nine {
            var v = 12 * lineScore(Noughts.L3, me) { W[$0] < 0 ? 0 : W[$0] == 2 ? 9 : W[$0] + 1 }
            for k in 0..<9 where W[k] < 0 { v += (k == 4 ? 1.5 : k % 2 == 1 ? 0.8 : 1.1) * lineScore(Noughts.L3, me) { b[k * 9 + $0] } }
            return v + (f < 0 ? 6 : 0)
        }
        let v = lineScore(lines, me) { own($0) }
        if m == .big { return v + 2 * Double(h[t][2] - h[1 - t][2]) + Double(h[t][1] - h[1 - t][1]) }
        return m == .back ? -v : v
    }
    private final class Clock { let stop: Double; var nodes = 0, late = false; init(_ s: Double) { stop = ProcessInfo.processInfo.systemUptime + s }; func tick() { nodes += 1; if nodes & 255 == 0, ProcessInfo.processInfo.systemUptime > stop { late = true } } }
    private func look(_ depth: Int, _ lo: Double, _ hi: Double, _ cards: Int, _ ply: Int, _ clock: Clock) -> Double {
        if let w { return w == 2 ? 0 : w == t ? 10000 - Double(ply) : Double(ply) - 10000 }
        if depth <= 0 { return judge() }
        clock.tick(); if clock.late { return 0 }
        var a = lo, best = -Double.infinity
        for m in cards > 0 ? puts() + cardMoves() : puts() {
            let c = play(m), same = c.w == nil && c.t == t; var put = false; if case .put = m { put = true }
            let v = same ? c.look(put ? depth - 1 : depth, a, hi, cards - 1, ply + 1, clock) : -c.look(depth - 1, -hi, -a, cards - 1, ply + 1, clock)
            if clock.late { return 0 }
            if v > best { best = v }
            if v > a { a = v }
            if a >= hi { break }
        }
        return best
    }
    func rank(_ depth: Int, _ secs: Double, _ only: (Move) -> Bool) -> [(m: Move, v: Double)] {
        let clock = Clock(secs); var done = (puts() + cardMoves()).filter(only).shuffled().map { (m: $0, v: 0.0) }
        if done.isEmpty { return done }
        for d in 1...depth {
            var out: [(m: Move, v: Double)] = [], a = -Double.infinity
            for x in done {
                let c = play(x.m), same = c.w == nil && c.t == t, lo = a == -.infinity ? a : a - 1; var put = false; if case .put = x.m { put = true }
                let v = same ? c.look(put ? d - 1 : d, lo, .infinity, 1, 1, clock) : -c.look(d - 1, -.infinity, -lo, 1, 1, clock)
                if clock.late { break }
                out.append((m: x.m, v: v)); if v > a { a = v }
            }
            if clock.late { break }
            done = out.sorted { $0.v > $1.v }
            if done[0].v > 9000 || ProcessInfo.processInfo.systemUptime > clock.stop { break }
        }
        return done
    }
    public func bot(_ level: Level, ban: [Int] = []) -> Move {
        let only: (Move) -> Bool = { if case .put(let i, _) = $0 { return !ban.contains(i) }; return true }
        let all = puts().filter(only), luck = Double.random(in: 0..<1)
        switch level {
        case .easy: if luck < 0.55, let m = all.randomElement() { return m }; return rank(1, 0.1, only)[0].m
        case .medium: if luck < 0.16, let m = all.randomElement() { return m }; return rank(2, 0.2, only)[0].m
        case .hard: if luck < 0.05, let m = all.randomElement() { return m }; return rank(4, 0.35, only)[0].m
        case .expert: let r = rank(30, 0.7, only); return r.filter { $0.v >= r[0].v - 1e-9 }.randomElement()!.m
        }
    }

    // MARK: puzzles: you can force a win in n moves, and only one first move does it
    func wins(_ n: Int) -> Bool { puts().contains { forces($0, n, t) } }
    public func forces(_ m: Move, _ n: Int, _ me: Int? = nil) -> Bool {
        let me = me ?? t, c = play(m)
        if let w = c.w { return w == me }
        if n < 2 { return false }
        for r in c.puts() { let d = c.play(r); if d.w != nil || !d.wins(n - 1) { return false } }
        return true
    }
    struct Seeded { // the same numbers the web game gets from a seed
        var s: Int32
        init(_ v: Int) { s = Int32(truncatingIfNeeded: v) }
        mutating func next() -> Double {
            func ur(_ x: Int32, _ k: UInt32) -> Int32 { Int32(bitPattern: UInt32(bitPattern: x) >> k) }
            s = s &+ 0x6D2B79F5
            var t = (s ^ ur(s, 15)) &* (1 | s)
            t = (t &+ (t ^ ur(t, 7)) &* (61 | t)) ^ t
            return Double(UInt32(bitPattern: t ^ ur(t, 14))) / 4294967296
        }
    }
    private static let plies: [Mode: (Int, Int)] = [.classic: (2, 5), .vanish: (6, 14), .four: (5, 12), .big: (3, 7), .back: (3, 6)]
    public static func puzzle(_ m: Mode, _ n: Int, _ seed: Int) -> Noughts? {
        guard let (lo, hi) = plies[m] else { return nil }
        var r = Seeded(seed)
        for _ in 0..<20000 {
            var g = Noughts(m); let stop = lo + Int(r.next() * Double(hi - lo + 1))
            if stop % 2 == 1 { g.t = 1 }
            var i = 0
            while i < stop, g.w == nil { let l = g.puts(); g = g.play(l[Int(r.next() * Double(l.count))]); i += 1 }
            if g.w != nil || g.t != 0 || g.wins(n - 1) { continue }
            if g.puts().filter({ g.forces($0, n) }).count == 1 { return g }
        }
        return nil
    }
    /// The reply that leaves the fewest ways to win.
    public func defend(_ n: Int) -> Move {
        let l = puts().map { m -> (Move, Int) in let c = play(m); return (m, c.w != nil ? -1 : c.puts().filter { c.forces($0, n) }.count) }
        let low = l.map(\.1).min() ?? 0
        return l.filter { $0.1 == low }.randomElement()!.0
    }

    // MARK: sharing
    public var json: JSON {
        var o: [String: JSON] = ["m": .str(m.rawValue), "b": m == .big ? .arr(stack.map { .ints($0) }) : .ints(b), "t": .int(t), "w": .maybe(w), "line": line.map { .ints($0) } ?? .null, "n": .int(n),
                                 "c": c.map { .arr($0.map { .ints($0) }) } ?? .null, "bl": blocked.map { .ints([$0, blocker]) } ?? .null, "d": .int(d)]
        if m == .vanish { o["q"] = .arr(q.map { .ints($0) }) }
        if m == .big { o["h"] = .arr(h.map { .ints($0) }) }
        if m == .nine { o["W"] = .ints(W); o["f"] = .int(f) }
        return .obj(o)
    }
    public init?(_ j: JSON) {
        func pair(_ x: JSON, _ r: ClosedRange<Int>, _ ok: (Int) -> Bool) -> [[Int]]? {
            guard let a = x.arr, a.count == 2, let p = a[0].ints(r), let q = a[1].ints(r), ok(p.count), ok(q.count) else { return nil }
            return [p, q]
        }
        guard let m = j["m"].str.flatMap(Mode.init), let cells = j["b"].arr, cells.count == Noughts.cells(m), let t = j["t"].int(in: 0...1), let n = j["n"].int(in: 0...999), let d = j["d"].int(in: 0...2) else { return nil }
        self.m = m; self.t = t; self.n = n; self.d = d
        if !j["w"].isNull { guard let v = j["w"].int(in: 0...2) else { return nil }; w = v }
        if !j["line"].isNull { guard let v = j["line"].ints(0...80), v.count < 5 else { return nil }; line = v }
        if !j["bl"].isNull { guard let v = j["bl"].ints(0...80), v.count == 2, v[0] < Noughts.cells(m) else { return nil }; blocked = v[0]; blocker = v[1] }
        if !j["c"].isNull { guard let v = pair(j["c"], 0...1, { $0 == 3 }) else { return nil }; c = v }
        if m == .big {
            for x in cells { guard let s = x.ints(0...5), s.count < 7 else { return nil }; stack.append(s) }
            guard let v = pair(j["h"], 0...2, { $0 == 3 }) else { return nil }; h = v
            return
        }
        guard let v = j["b"].ints(0...2) else { return nil }; b = v
        if m == .vanish { guard let v = pair(j["q"], 0...8, { $0 < 4 }) else { return nil }; q = v }
        if m == .nine { guard let v = j["W"].ints(-1...2), v.count == 9, let k = j["f"].int(in: -1...8) else { return nil }; W = v; f = k }
    }
}

public extension Noughts.Mode {
    var title: String { switch self { case .classic: "Classic"; case .vanish: "Vanishing"; case .big: "Big eats small"; case .nine: "Nine boards"; case .four: "Four in a row"; case .back: "Backwards" } }
}
public extension Noughts.Mode {
    var says: String {
        switch self {
        case .classic: "Three in a row wins."
        case .vanish: "You only get three marks. Placing a fourth removes your oldest, which fades first as a warning."
        case .big: "Two small, two medium and two large pieces each. A bigger piece can cover a smaller one, even your own."
        case .nine: "The square you pick decides which small board the other player must use next. Win three small boards in a row. If nobody can, the most boards wins."
        case .four: "A five by five board. Get four in a row to win."
        case .back: "Get three in a row and you lose. Make the other player do it."
        }
    }
}
public struct NoughtsSet: Equatable {
    public var m = Noughts.Mode.classic, cards = false, blitz = false, best = 3
    public init() {}
    public var says: String { "\(m.title), \(best > 1 ? "best of \(best)" : "one game")\(cards ? ", power cards" : "")\(blitz ? ", blitz" : "")" }
}
public enum NoughtsRules: DuelRules {
    public static let path = "noughts", patience = 25.0, extras = false
    public static func settings(_ j: JSON) -> NoughtsSet? {
        guard let m = j["m"].str.flatMap(Noughts.Mode.init), let best = j["best"].int, [1, 3, 5].contains(best) else { return nil }
        var s = NoughtsSet(); s.m = m; s.best = best; s.cards = j["cards"] == .bool(true); s.blitz = j["blitz"] == .bool(true); return s
    }
    public static func json(_ s: NoughtsSet) -> JSON { .obj(["m": .str(s.m.rawValue), "cards": .bool(s.cards), "blitz": .bool(s.blitz), "best": .int(s.best)]) }
    public static func best(_ s: NoughtsSet) -> Int { s.best }
    public static func game(_ j: JSON, _ s: NoughtsSet) -> Noughts? { Noughts(j).flatMap { $0.m == s.m ? $0 : nil } }
    public static func json(_ g: Noughts) -> JSON { g.json }
    public static func fresh(_ s: NoughtsSet, _ st: Int) -> Noughts { Noughts(s.m, starter: st, cards: s.cards) }
    public static func winner(_ g: Noughts) -> Int? { g.w }
    public static func count(_ g: Noughts) -> Int { g.n }
}
