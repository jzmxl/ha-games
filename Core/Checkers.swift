import Foundation

/// Checkers rules and bot, the same as the web game's engine. Player 0 starts at
/// the bottom and moves up. Squares: 0 empty, 1 and 2 men, 3 and 4 kings.
public struct Checkers: Equatable {
    public struct Move: Equatable { public var a: Int, z: Int, cap: Int; public static let stop = Move(a: -1, z: -1, cap: -1); public init(a: Int, z: Int, cap: Int) { self.a = a; self.z = z; self.cap = cap } }
    public var n = 8, must = true, fly = false
    public var b: [Int] = [], t = 0, c = -1, w: Int?, why = "", l: Move?, m = 0, k = 0, r: [Int] = []

    @inline(__always) public static func own(_ p: Int) -> Int { p > 0 ? (p - 1) & 1 : -1 }
    @inline(__always) public static func king(_ p: Int) -> Bool { p > 2 }

    public init(size: Int = 8, must: Bool = true, fly: Bool = false, starter: Int = 0) {
        n = size == 6 ? 6 : 8; self.must = must; self.fly = fly; t = starter
        let rows = n / 2 - 1; b = Array(repeating: 0, count: n * n)
        for i in 0..<n * n where (i % n + i / n) % 2 == 1 { if i / n < rows { b[i] = 2 } else if i / n >= n - rows { b[i] = 1 } }
    }
    private static let dirs = [(-1, -1), (1, -1), (-1, 1), (1, 1)]
    private func from(_ i: Int, _ jumps: inout [Move], _ steps: inout [Move], _ plain: Bool) {
        let p = b[i], me = Checkers.own(p), K = Checkers.king(p), x = i % n, y = i / n
        for (dx, dy) in Checkers.dirs {
            if !K && dy != (me == 1 ? 1 : -1) { continue }
            var a = x + dx, c = y + dy
            if K && fly {
                while a >= 0, a < n, c >= 0, c < n, b[c * n + a] == 0 { if plain { steps.append(Move(a: i, z: c * n + a, cap: -1)) }; a += dx; c += dy }
            } else if a >= 0, a < n, c >= 0, c < n, b[c * n + a] == 0 { if plain { steps.append(Move(a: i, z: c * n + a, cap: -1)) }; continue }
            if a < 0 || a >= n || c < 0 || c >= n || Checkers.own(b[c * n + a]) == me { continue }
            let cap = c * n + a; a += dx; c += dy
            while a >= 0, a < n, c >= 0, c < n, b[c * n + a] == 0 { jumps.append(Move(a: i, z: c * n + a, cap: cap)); if !(K && fly) { break }; a += dx; c += dy }
        }
    }
    public func moves() -> [Move] {
        if w != nil { return [] }
        var j: [Move] = [], s: [Move] = []
        if c >= 0 { from(c, &j, &s, false); return j }
        for i in b.indices where b[i] > 0 && Checkers.own(b[i]) == t { from(i, &j, &s, true) }
        return !j.isEmpty && must ? j : j + s
    }
    public var canStop: Bool { w == nil && c >= 0 && !must }
    private var hash: Int { var h = Int32(truncatingIfNeeded: t + 7); for v in b { h = h &* 31 &+ Int32(v) }; return Int(h) }
    private mutating func pass() {
        c = -1; t = 1 - t
        r = k > 0 ? r + [hash] : [hash]
        if moves().isEmpty { w = 1 - t; why = b.contains { Checkers.own($0) == t } ? "stuck" : "all" } else if r.filter({ $0 == r.last! }).count > 2 { w = 2; why = "repeat" } else if k >= (n == 6 ? 50 : 80) { w = 2; why = "slow" }
    }
    public func find(_ a: Int, _ z: Int) -> Move? { moves().first { $0.a == a && $0.z == z } }
    public func play(_ v: Move) -> Checkers {
        var g = self; g.m += 1
        if v == .stop { g.l = nil; g.pass(); return g }
        let p = b[v.a], up = !Checkers.king(p) && v.z / n == (Checkers.own(p) == 1 ? n - 1 : 0)
        g.b[v.a] = 0; if v.cap >= 0 { g.b[v.cap] = 0 }; g.b[v.z] = up ? p + 2 : p
        g.l = v; g.k = v.cap >= 0 || !Checkers.king(p) ? 0 : k + 1
        if v.cap >= 0 && !up { var j: [Move] = [], s: [Move] = []; g.from(v.z, &j, &s, false); if !j.isEmpty { g.c = v.z; return g } }
        g.pass(); return g
    }
    public func quit(_ who: Int) -> Checkers { var g = self; g.m += 1; g.l = nil; g.c = -1; g.w = 1 - who; g.why = "quit"; return g }
    public func agree() -> Checkers { var g = self; g.m += 1; g.l = nil; g.c = -1; g.w = 2; g.why = "agree"; return g }
    public func left(_ p: Int) -> Int { b.filter { Checkers.own($0) == p }.count }
    /// A copy to go back to.
    public var bare: Checkers { var g = self; g.r = []; g.l = nil; return g }

    // MARK: sharing
    public var json: JSON {
        .obj(["n": .int(n), "must": .bool(must), "fly": .bool(fly), "b": .ints(b), "t": .int(t), "c": .int(c), "w": .maybe(w), "why": .str(why), "l": l.map { .ints([$0.a, $0.z, $0.cap]) } ?? .null, "m": .int(m), "k": .int(k), "r": .ints(r)])
    }
    public init?(_ j: JSON) {
        guard let n = j["n"].int, n == 6 || n == 8, let b = j["b"].ints(0...4), b.count == n * n, b.indices.allSatisfy({ b[$0] == 0 || ($0 % n + $0 / n) % 2 == 1 }), let must = j["must"].bool, let fly = j["fly"].bool,
              let t = j["t"].int(in: 0...1), let c = j["c"].int(in: -1...n * n - 1), c < 0 || Checkers.own(b[c]) == t, let why = j["why"].str, why.count < 9,
              let m = j["m"].int(in: 0...5000), let k = j["k"].int(in: 0...200), let r = j["r"].ints(Int(Int32.min)...Int(Int32.max)), r.count < 120 else { return nil }
        if !j["w"].isNull && j["w"].int(in: 0...2) == nil { return nil }
        if !j["l"].isNull {
            guard let l = j["l"].ints(-1...n * n - 1), l.count == 3, l[0] >= 0, l[1] >= 0 else { return nil }
            self.l = Move(a: l[0], z: l[1], cap: l[2])
        }
        (self.n, self.must, self.fly, self.b, self.t, self.c, w, self.why, self.m, self.k, self.r) = (n, must, fly, b, t, c, j["w"].int, why, m, k, r)
    }

    // MARK: bot
    public enum Level: String, CaseIterable { case easy, medium, hard, expert; public var title: String { rawValue.capitalized } }
    private final class Clock { let stop: Double; var nodes = 0, late = false; init(_ s: Double) { stop = ProcessInfo.processInfo.systemUptime + s }; func tick() { nodes += 1; if nodes & 255 == 0, ProcessInfo.processInfo.systemUptime > stop { late = true } } }
    private func judge() -> Double {
        let K = fly ? 320.0 : 165.0; var v = 0.0, men = [0, 0], all = 0
        for i in b.indices {
            let p = b[i]; if p == 0 { continue }
            let o = Checkers.own(p), x = i % n, y = i / n, up = o == 1 ? y : n - 1 - y
            let s = Checkers.king(p) ? K + 4 * Double(min(x, n - 1 - x, y, n - 1 - y)) : Double(100 + up * 3 + (up == 0 ? 9 : 0) + (x > 1 && x < n - 2 ? 3 : 0))
            all += 1; men[o] += 1; v += o == t ? s : -s
        }
        return v + Double(men[t] - men[1 - t]) * Double(24 - all) * 1.5
    }
    private func look(_ depth: Int, _ lo: Double, _ hi: Double, _ ply: Int, _ clock: Clock) -> Double {
        if let w { return w == 2 ? 0 : w == t ? 20000 - Double(ply) : Double(ply) - 20000 }
        clock.tick(); if clock.late { return 0 }
        var a = lo; var l = moves(); let hot = l.first.map { $0.cap >= 0 } ?? false
        if depth <= 0 && (!hot || ply > 40) { return judge() }
        var best = -Double.infinity
        if depth <= 0 && !must { best = judge(); if best >= hi { return best }; if best > a { a = best } }
        if canStop { l.append(.stop) }
        for m in l {
            if depth <= 0 && m.cap < 0 { continue }
            let c = play(m), v = c.w == nil && c.t == t ? c.look(depth, a, hi, ply + 1, clock) : -c.look(depth - 1, -hi, -a, ply + 1, clock)
            if clock.late { return 0 }
            if v > best { best = v }
            if v > a { a = v }
            if a >= hi { break }
        }
        return best
    }
    func rank(_ depth: Int, _ secs: Double) -> [(m: Move, v: Double)] {
        let clock = Clock(secs); var list = moves(); if canStop { list.append(.stop) }
        var done = list.shuffled().map { (m: $0, v: 0.0) }
        if done.count < 2 { return done }
        for d in 1...depth {
            var out: [(m: Move, v: Double)] = [], a = -Double.infinity
            for x in done {
                let c = play(x.m), lo = a == -.infinity ? a : a - 1, v = c.w == nil && c.t == t ? c.look(d, lo, .infinity, 1, clock) : -c.look(d - 1, -.infinity, -lo, 1, clock)
                if clock.late { break }
                out.append((m: x.m, v: v)); if v > a { a = v }
            }
            if clock.late { break }
            done = out.sorted { $0.v > $1.v }
            if done[0].v > 19000 || ProcessInfo.processInfo.systemUptime > clock.stop { break }
        }
        return done
    }
    public func bot(_ level: Level) -> Move {
        switch level {
        case .easy: return Double.random(in: 0..<1) < 0.4 ? moves().randomElement()! : rank(1, 0.1)[0].m
        case .medium: return Double.random(in: 0..<1) < 0.1 ? moves().randomElement()! : rank(3, 0.25)[0].m
        case .hard: return rank(5, 0.5)[0].m
        case .expert: return rank(40, 1)[0].m
        }
    }
}

public struct CheckersSet: Equatable {
    public var must = true, fly = false, size = 8, timer = 0, best = 1
    public init() {}
    public var says: String { [size == 6 ? "quick 6 by 6 board" : "full board", best > 1 ? "best of \(best)" : "one game", must ? "jumps are a must" : "jumps are optional", fly ? "flying kings" : nil, timer > 0 ? "\(timer) seconds a move" : nil].compactMap { $0 }.joined(separator: ", ") }
}
public enum CheckersRules: DuelRules {
    public static let path = "checkers", patience = 60.0, extras = true
    public static func settings(_ j: JSON) -> CheckersSet? {
        guard let size = j["size"].int, [6, 8].contains(size), let timer = j["timer"].int, [0, 30, 60].contains(timer), let best = j["best"].int, [1, 3, 5].contains(best) else { return nil }
        var s = CheckersSet(); s.size = size; s.timer = timer; s.best = best; s.must = j["must"] != .bool(false); s.fly = j["fly"] == .bool(true); return s
    }
    public static func json(_ s: CheckersSet) -> JSON { .obj(["must": .bool(s.must), "fly": .bool(s.fly), "size": .int(s.size), "timer": .int(s.timer), "best": .int(s.best)]) }
    public static func best(_ s: CheckersSet) -> Int { s.best }
    public static func game(_ j: JSON, _ s: CheckersSet) -> Checkers? { Checkers(j).flatMap { $0.n == s.size ? $0 : nil } }
    public static func json(_ g: Checkers) -> JSON { g.json }
    public static func fresh(_ s: CheckersSet, _ st: Int) -> Checkers { Checkers(size: s.size, must: s.must, fly: s.fly, starter: st) }
    public static func winner(_ g: Checkers) -> Int? { g.w }
    public static func count(_ g: Checkers) -> Int { g.m }
}
