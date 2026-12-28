import Foundation

public struct Seat: Equatable { public var pid: String, name: String }
public struct Ask: Equatable { public var k: String, s: Int }

/// A two-player game that can be played at a table.
public protocol DuelRules {
    associatedtype G: Equatable
    associatedtype S: Equatable
    static var path: String { get }
    static var patience: Double { get } // seconds before someone who dropped off loses
    static var extras: Bool { get } // take-backs and draws
    static func settings(_ j: JSON) -> S?
    static func json(_ s: S) -> JSON
    static func best(_ s: S) -> Int
    static func game(_ j: JSON, _ s: S) -> G?
    static func json(_ g: G) -> JSON
    static func fresh(_ s: S, _ starter: Int) -> G
    static func winner(_ g: G) -> Int?
    static func count(_ g: G) -> Int
}

public struct Match<R: DuelRules>: Equatable {
    public var n = 1, id = "", rev = 0, by = ""
    public var s: R.S, seats: [Seat], sc = [0, 0], st = 0, over: Int?, q: [String] = []
    public var g: R.G, u: [R.G] = [], ask: Ask?, fresh = false

    public var json: JSON {
        var o: [String: JSON] = ["n": .int(n), "id": .str(id), "rev": .int(rev), "by": .str(by), "s": R.json(s), "seats": .arr(seats.map { .obj(["pid": .str($0.pid), "name": .str($0.name)]) }),
                                 "sc": .ints(sc), "st": .int(st), "over": .maybe(over), "q": .arr(q.map { .str($0) }), "g": R.json(g), "fresh": .int(fresh ? 1 : 0)]
        if R.extras { o["u"] = .arr(u.map(R.json)); o["ask"] = ask.map { .obj(["k": .str($0.k), "s": .int($0.s)]) } ?? .null }
        return .obj(o)
    }
    /// Reads what another phone sent, or nil if it isn't a real match.
    public init?(_ j: JSON) {
        guard let n = j["n"].int(in: 1...1_000_000_000), let rev = j["rev"].int(in: 0...1_000_000), let id = j["id"].str, let by = j["by"].str, let s = R.settings(j["s"]),
              let seats = j["seats"].arr, seats.count == 2, let sc = j["sc"].ints(0...9), sc.count == 2, let st = j["st"].int(in: 0...1), let q = j["q"].arr, q.count < 20, let g = R.game(j["g"], s) else { return nil }
        let over = j["over"]; if !over.isNull && over.int(in: 0...2) == nil { return nil }
        self.s = s; self.g = g; self.seats = []
        for x in seats { guard let p = x["pid"].str else { return nil }; self.seats.append(Seat(pid: p, name: nice(x["name"].str))) }
        for x in q { guard let p = x.str else { return nil }; self.q.append(p) }
        if R.extras {
            guard let u = j["u"].arr, u.count < 3 else { return nil }
            for x in u { guard let v = R.game(x, s) else { return nil }; self.u.append(v) }
            if !j["ask"].isNull { guard let k = j["ask"]["k"].str, ["undo", "draw"].contains(k), let w = j["ask"]["s"].int(in: 0...1) else { return nil }; ask = Ask(k: k, s: w) }
        }
        self.n = n; self.rev = rev; self.id = id; self.by = by; self.sc = sc; self.st = st; self.over = over.int; fresh = j["fresh"].int == 1
    }
    init(s: R.S, seats: [Seat], g: R.G) { self.s = s; self.seats = seats; self.g = g }
    func newer(than b: Match) -> Bool {
        if n != b.n { return n > b.n }
        if id != b.id { return id > b.id }
        if rev != b.rev { return rev > b.rev }
        return by > b.by
    }
}

/// Everyone at a table shares a small object. The newest copy of the match wins.
public final class DuelRoom<R: DuelRules>: Live {
    public let pid = myId(R.path)
    public private(set) var table: Table
    public private(set) var m: Match<R>?
    public private(set) var folks: [Folk] = []
    public private(set) var inLobby = true
    public private(set) var notice: String? // reconnecting, or somebody dropped off
    public var opt: R.S
    /// A new match copy to show. `anew`: set the board out again.
    public var onMatch: (_ old: Match<R>?, _ anew: Bool) -> Void = { _, _ in }
    public var onRefused: (String) -> Void = { _ in }
    public var onToast: (String) -> Void = { _ in }
    private var at = now(), gone = 0, lost = 0, seen = "", ticker: Ticker?

    public init(code: String, fresh: Bool, opt: R.S) {
        self.opt = opt
        table = Table(path: R.path, code: code, fresh: fresh)
        super.init()
        table.onTick = { [weak self] in self?.sync() }
        table.onCode = { [weak self] c in guard let self else { return }; Store.remember(R.path, c); self.poke() }
        table.onRefused = { [weak self] why in guard let self else { return }; self.close(); self.onRefused(why) }
        Store.remember(R.path, code)
        table.share(["on": .bool(true), "pid": .str(pid), "name": .str(nice(Store.name)), "t": .int(seatTime(R.path, code)), "s": R.json(opt)])
        table.connect()
        ticker = Ticker(every: 1) { [weak self] in self?.second() }
    }
    public var code: String { table.code }
    public var up: Bool { table.up }
    public var url: URL { URL(string: "\(Host.base)/\(R.path)#\(code)") ?? Host.link("/\(R.path)") }
    public var host: Folk? { folks.first }
    public var isHost: Bool { host?.pid == pid }
    public var seat: Int? { m?.seats.firstIndex { $0.pid == pid } }
    public var settings: R.S { host.flatMap { R.settings($0.q["s"]) } ?? opt }
    public func here(_ id: String) -> Bool { folks.contains { $0.pid == id } }
    public func set(_ s: R.S) { opt = s; table.share(["s": R.json(s)]); folks = table.folks; poke() }

    private func put(_ next: Match<R>) {
        let old = m; m = next; at = now(); inLobby = false
        table.share(["g": next.json])
        onMatch(old, old?.id != next.id || next.fresh && old?.rev != next.rev); poke()
    }
    /// My move, or something else that changes the game.
    public func move(_ g: R.G, _ u: [R.G]? = nil) {
        guard var x = m else { return }
        x.over = nil
        if let w = R.winner(g) {
            if w < 2 { x.sc[w] += 1 }
            let need = (R.best(x.s) + 1) / 2
            if let won = x.sc.firstIndex(where: { $0 >= need }) { x.over = won } else if R.best(x.s) == 1 { x.over = 2 }
        }
        x.g = g; x.u = u ?? x.u; x.ask = nil; x.rev += 1; x.by = pid; x.fresh = false
        put(x)
    }
    public func ask(_ k: String?) {
        guard var x = m, let s = seat else { return }
        x.ask = k.map { Ask(k: $0, s: s) }; x.rev += 1; x.by = pid; x.fresh = false
        put(x)
    }
    /// Go back to an earlier position, which the other player agreed to.
    public func rewind(to i: Int) {
        guard var x = m, x.u.indices.contains(i) else { return }
        x.g = x.u[i]; x.u = Array(x.u[..<i]); x.ask = nil; x.rev += 1; x.by = pid; x.fresh = false
        put(x)
    }
    public func startMatch() {
        let f = folks; guard f.count > 1 else { return }
        let s = settings; var ids: [String], q: [String], st = 0
        if let m, let over = m.over { // winner stays on
            let w = over == 2 ? 0 : over, stay = m.seats[w].pid, lose = m.seats[1 - w].pid
            var wait: [String] = []
            for id in m.q.filter(here) + f.map(\.pid) where id != stay && id != lose && !wait.contains(id) { wait.append(id) }
            ids = here(stay) ? [stay] : []
            var line = wait + (here(lose) ? [lose] : [])
            while ids.count < 2, !line.isEmpty { ids.append(line.removeFirst()) }
            guard ids.count == 2 else { return }
            if w == 1 { ids.swapAt(0, 1) }
            q = line; st = 1 - m.st
        } else { ids = [f[0].pid, f[1].pid]; q = f.dropFirst(2).map(\.pid) }
        var x = Match<R>(s: s, seats: ids.map { id in Seat(pid: id, name: f.first { $0.pid == id }?.name ?? "Player") }, g: R.fresh(s, st))
        x.n = max(m?.n ?? 0, f.map { $0.q["g"]["n"].int ?? 0 }.max() ?? 0) + 1
        x.id = uid(); x.by = pid; x.st = st; x.q = q; x.fresh = true
        put(x); sync()
    }
    public func toLobby() { inLobby = true; poke() }
    public func backToTable() { m = nil; table.share(["g": .null]); inLobby = true; seen = ""; sync(); poke() }

    private func sync() {
        folks = table.folks
        var g = m
        for p in folks where p.pid != pid { if let x = Match<R>(p.q["g"]), g == nil || x.newer(than: g!) { g = x } }
        let sv = table.saved; table.saved = .null
        if g == nil, let x = Match<R>(sv), x.over == nil { g = x }
        if let g, g != m {
            let old = m; m = g; at = now(); table.share(["g": g.json])
            let same = old?.id == g.id
            if !same { inLobby = false }
            if let old, let a = old.ask, g.ask == nil, a.s == seat, same, R.count(g.g) <= R.count(old.g), R.winner(g.g) == nil { onToast(R.count(g.g) < R.count(old.g) ? "Move taken back" : "They said no") }
            onMatch(old, !same || g.fresh && old.map { R.winner($0.g) != nil } == true)
            return poke()
        }
        let k = folks.map { $0.pid + $0.name + $0.q["s"].text }.joined() + "\(up)"
        if k != seen { seen = k; poke() }
    }
    /// Keeps things moving when phones drop off.
    private func second() {
        let t = now()
        guard up else {
            if lost == 0 { lost = t }
            if t - lost > 2500, notice != "Reconnecting…" { notice = "Reconnecting…"; poke() }
            return
        }
        if lost > 0 { lost = 0; notice = nil; seen = ""; sync() }
        guard var x = m, !inLobby else { return }
        if x.over == nil, R.winner(x.g) != nil, let me = seat, t - at > (me == 0 ? 2200 : 5000) {
            x.st = 1 - x.st; x.g = R.fresh(x.s, x.st); x.u = []; x.ask = nil; x.rev += 1; x.by = pid; x.fresh = true
            return put(x)
        }
        let away = x.over == nil ? x.seats.indices.first { $0 != seat && !here(x.seats[$0].pid) } : nil
        guard let away else { if gone > 0 { gone = 0; notice = nil; poke() }; return }
        if gone == 0 { gone = t }
        let left = Int((R.patience - Double(t - gone) / 1000).rounded(.up))
        if left > 0 { notice = "\(x.seats[away].name) dropped off. Waiting \(left)s"; return poke() }
        if seat != nil || !here(x.seats[1 - away].pid) && isHost {
            gone = 0; notice = nil; x.over = 1 - away; x.rev += 1; x.by = pid
            put(x)
        }
    }
    public func close() { ticker = nil; table.close() }
    /// Leaving on purpose gives up your place.
    public func leave() { close(); Store.remember(R.path, nil); Store.set("seat_" + R.path, nil as String?) }
}
