import Foundation

/// A game of checkers on screen: against the bot, two on one phone, or at a table.
public final class CheckersPlay: Live {
    public enum Kind { case bot, two, net }
    public struct Piece: Identifiable, Equatable { public let id: Int; public var at: Int, p: Int }
    public let kind: Kind
    public private(set) var set: CheckersSet, level: Checkers.Level
    public private(set) var g: Checkers, u: [Checkers] = [], sc = [0, 0], st = 0
    public private(set) var names: [String], me: Int?, watching = false
    public private(set) var sel: Int?, busy = false, end: End?, due = 0.0, pieces: [Piece] = [], sure = false
    public let room: DuelRoom<CheckersRules>?
    /// Goes back to the options, or to the table.
    public var change: () -> Void = {}
    private var run = 0, ids = 0, shown = -9, ticker: Ticker?

    public init(_ kind: Kind, _ set: CheckersSet, _ level: Checkers.Level) {
        self.kind = kind; self.set = set; self.level = level; room = nil
        names = kind == .bot ? ["You", "Bot"] : ["Purple", "Blue"]; me = kind == .bot ? 0 : nil
        g = Checkers(size: set.size, must: set.must, fly: set.fly)
        super.init(); round(); clock()
    }
    public init(room: DuelRoom<CheckersRules>) {
        kind = .net; self.room = room; set = room.settings; level = .medium; names = ["", ""]; me = 0; g = Checkers()
        super.init()
        room.onMatch = { [weak self] old, anew in self?.show(old, anew) }
        room.onToast = { Host.toast($0) }
        clock()
    }
    private func clock() { ticker = Ticker(every: 0.2) { [weak self] in self?.timeCheck() } }
    private func later(_ s: Double, _ go: @escaping () -> Void) { let r = run; after(s) { [weak self] in if let self, self.run == r { go() } } }

    public var mine: Bool { g.w == nil && end == nil && !busy && !watching && (me == nil || g.t == me) && (room == nil || room!.m?.ask == nil || room!.m?.ask?.s != me) }
    public var ask: Ask? { room?.m?.ask }
    /// Which side is at the bottom of the screen.
    public var side: Int { me == 1 ? 1 : 0 }
    public var movable: Set<Int> { mine ? Set(g.moves().map(\.a)) : [] }
    public var targets: Set<Int> { mine ? Set(g.moves().filter { $0.a == sel }.map(\.z)) : [] }
    public var mustJump: Bool { mine && g.must && (g.moves().first?.cap ?? -1) >= 0 }
    public func away(_ p: Int) -> Bool { room?.m.map { !room!.here($0.seats[p].pid) } ?? false }

    public var line: (text: String, warn: Bool) {
        if let n = room?.notice { return (n, true) }
        let name = names[g.t]
        if let w = g.w { return (end != nil ? "" : "\(w == 2 ? "A draw" : w == me ? "You win that one" : "\(names[w]) wins that one"). \(why)", false) }
        if end != nil { return ("", false) }
        if let a = ask, a.s == me { return ("Waiting for an answer", false) }
        if !mine { return (watching ? "Watching. \(name)'s go" : kind == .net ? "\(name)'s go" : "The bot is thinking", false) }
        if g.c >= 0 { return (g.canStop ? "Jump again, or stop here" : "Jump again", true) }
        let you = me == nil ? "\(name) to play" : "Your go"
        return mustJump ? ("\(you). You have to jump", true) : (you, false)
    }
    private var why: String {
        let lose = g.w.map { $0 < 2 ? names[1 - $0] : "" } ?? "", has = lose == "You" ? "You have" : lose + " has"
        switch g.why {
        case "all": return "\(has) no pieces left"
        case "stuck": return "\(has) no moves left"
        case "quit": return "\(lose) gave up"
        case "repeat": return "The same position came up three times"
        case "slow": return "Nothing was taken for too long"
        case "agree": return "You both agreed"
        default: return ""
        }
    }
    private var tally: String { "\(sc.max()!) to \(sc.min()!)" }
    private func joined(_ a: [String?]) -> String { a.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: ". ") }

    private func round() {
        run += 1; busy = false; g = Checkers(size: set.size, must: set.must, fly: set.fly, starter: st); u = []; end = nil; sel = nil; shown = -9
        lay(); turn()
    }
    private func turn() {
        if g.c < 0 { due = uptime() + Double(set.timer) }
        poke()
        guard kind == .bot, g.w == nil, g.t != me else { return }
        busy = true; poke()
        let r = run, g = g, level = level, start = uptime(), wait = g.c >= 0 ? 0.38 : 0.6
        DispatchQueue.global(qos: .userInitiated).async {
            let m = g.bot(level)
            after(max(0, wait - (uptime() - start))) { [weak self] in guard let self, self.run == r else { return }; self.busy = false; self.did(m) }
        }
    }
    private func did(_ m: Checkers.Move) {
        let was = g, next = g.play(m); sel = nil
        sounds(was, next)
        if let room {
            let u0 = room.m?.u ?? []
            return room.move(next, was.c < 0 ? Array((u0 + [was.bare]).suffix(2)) : u0)
        }
        if was.c < 0 { u.append(was.bare) }
        g = next; lay()
        if let w = g.w { return finish(w) }
        turn()
    }
    private func sounds(_ a: Checkers, _ z: Checkers) {
        guard let l = z.l else { return }
        Host.fx(l.cap >= 0 ? .jump : .place)
        if a.b[l.a] < 3, z.b[l.z] > 2 { after(0.12) { Host.fx(.crown) } }
    }
    /// Keeps each piece's identity so it slides instead of jumping.
    private func lay() {
        if let l = g.l, g.m == shown + 1, let i = pieces.firstIndex(where: { $0.at == l.a }) {
            pieces[i].at = l.z; pieces[i].p = g.b[l.z]
            if l.cap >= 0 { pieces.removeAll { $0.at == l.cap } }
        }
        shown = g.m
        pieces.removeAll { $0.at >= g.b.count || g.b[$0.at] == 0 }
        for i in g.b.indices where g.b[i] > 0 {
            if let k = pieces.firstIndex(where: { $0.at == i }) { if pieces[k].p != g.b[i] { pieces[k].p = g.b[i] } } else { ids += 1; pieces.append(Piece(id: ids, at: i, p: g.b[i])) }
        }
    }
    private func finish(_ w: Int) {
        run += 1; busy = false
        if w < 2 { sc[w] += 1 }
        Host.fx(me == nil || w == me ? .win : w < 2 ? .lose : .card)
        let won = sc.firstIndex { $0 >= (set.best + 1) / 2 }
        if won != nil || set.best == 1 {
            end = End(title: won.map { me == nil ? "\(names[$0]) wins" : $0 == me ? "You win" : "The bot wins" } ?? "A draw", sub: joined([why, set.best > 1 ? tally : nil]),
                      main: .init(title: "Play again") { [weak self] in guard let self else { return }; self.sc = [0, 0]; self.st = 1 - self.st; self.round() },
                      other: .init(title: "Change game") { [weak self] in self?.change() })
            return poke()
        }
        poke(); later(2.6) { [weak self] in guard let self else { return }; self.st = 1 - self.st; self.round() }
    }

    // MARK: at a table
    private func show(_ old: Match<CheckersRules>?, _ anew: Bool) {
        guard let room, let m = room.m else { return }
        let seat = room.seat, before = "\(g.t)/\(g.m)", was = g
        if let old, old.id == m.id, m.by != room.pid, m.g.m == old.g.m + 1 { sounds(was, m.g) }
        if let w = m.g.w, old?.g.w == nil { Host.fx(w == seat ? .win : w < 2 && seat != nil ? .lose : .card) }
        set = m.s; g = m.g; u = m.u; sc = m.sc; me = seat ?? 9; watching = seat == nil; end = nil; sure = false
        names = m.seats.indices.map { $0 == seat ? "You" : m.seats[$0].name }
        if let w = m.over {
            let can = room.folks.count > 1, more = room.folks.count > 2
            end = End(title: w == 2 ? "A draw" : w == seat ? "You win" : "\(names[w]) wins", sub: joined([m.g.w == nil ? "The other player dropped off" : why, m.s.best > 1 && m.g.w != nil ? tally : nil]),
                      main: can ? .init(title: more ? "Next player" : "Play again") { [weak room] in room?.startMatch() } : .init(title: "Back to the table") { [weak room] in room?.backToTable() },
                      other: .init(title: "Change game") { [weak room] in room?.toLobby() })
        }
        if anew || before != "\(g.t)/\(g.m)" { sel = nil; due = uptime() + Double(set.timer) }
        if anew { pieces = []; shown = -9 }
        lay()
        if g.c >= 0, mine { sel = g.c }
        poke()
    }
    /// Someone came or went after the match ended.
    public func refreshEnd() { if end != nil, let room, room.m?.over != nil { show(room.m, false) } }

    // MARK: touch
    public func tap(_ i: Int) {
        guard mine else { return }
        if g.c >= 0 { sel = g.c }
        if let s = sel, let m = g.find(s, i) { return did(m) }
        let l = g.moves()
        if l.contains(where: { $0.a == i }) { sel = sel == i && g.c < 0 ? nil : i; Host.fx(.tick); return poke() }
        if Checkers.own(g.b[i]) == g.t { Host.fx(.bad); Host.toast(g.c >= 0 ? "Carry on with the piece that jumped" : mustJump ? "You have to jump. Use a ringed piece" : "That piece can't move") }
    }
    public func lift(_ i: Int) -> Bool { guard mine, g.moves().contains(where: { $0.a == i }) else { return false }; if sel != i { sel = i; poke() }; return true }
    public func drop(_ i: Int, on z: Int?) {
        guard mine, let z, z != i else { return }
        if let m = g.find(i, z) { did(m) } else { Host.fx(.bad); Host.toast("It can't go there") }
    }
    public func stop() { if mine, g.canStop { did(.stop) } }
    public func takeBack() {
        if let room {
            guard let m = room.m, m.u.contains(where: { $0.t == room.seat }) else { return Host.toast("There's nothing to take back") }
            room.ask("undo"); return Host.toast("Asked if you can take that back")
        }
        guard let i = me == nil ? u.indices.last : u.lastIndex(where: { $0.t == me }) else { return Host.toast("There's nothing to take back") }
        run += 1; busy = false; g = u[i]; u = Array(u[..<i]); sel = nil; lay(); turn()
    }
    public func offerDraw() { room?.ask("draw"); Host.toast("Draw offered") }
    public func answer(_ yes: Bool) {
        guard let room, let m = room.m, let a = m.ask else { return }
        if !yes { return room.ask(nil) }
        if a.k == "draw" { return room.move(m.g.agree()) }
        if let i = m.u.lastIndex(where: { $0.t == a.s }) { room.rewind(to: i) } else { room.ask(nil) }
    }
    public func giveUp() {
        let z = g.quit(me ?? g.t)
        if let room { return room.move(z) }
        run += 1; busy = false; g = z; poke(); finish(z.w!)
    }
    private func timeCheck() {
        guard set.timer > 0, g.w == nil, end == nil, room.map({ $0.m != nil && !$0.inLobby }) ?? true else { return }
        let left = due - uptime()
        guard left <= 0, mine || kind == .net && !watching && left < -5 else { return }
        guard let m = g.moves().randomElement() else { return }
        if mine { Host.toast("Out of time, so a move was played for you") }
        due = uptime() + Double(set.timer); did(m)
    }
    public func close() { run += 1; ticker = nil }
}
