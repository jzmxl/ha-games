import Foundation

/// The challenge ladder, the same thirty as the web game.
public struct Rung {
    public var m: Noughts.Mode, level = Noughts.Level.easy, moves = 0, seed = 0, ban: [Int] = [], max = 0, first = 0, draw = false, cards = false, blitz = false, diag = false, say = "", tip = ""
    public var goal: String { moves > 0 ? "Win in \(moves) moves" : say }
    public static let all: [Rung] = [
        Rung(m: .classic, say: "Win a game"),
        Rung(m: .classic, moves: 2, seed: 1),
        Rung(m: .classic, ban: [4], say: "Win without using the centre"),
        Rung(m: .classic, moves: 2, seed: 2),
        Rung(m: .vanish, say: "Win at Vanishing"),
        Rung(m: .vanish, moves: 2, seed: 3),
        Rung(m: .back, say: "Make the bot get three in a row"),
        Rung(m: .classic, level: .medium, max: 4, say: "Win within four moves"),
        Rung(m: .big, say: "Win at Big eats small"),
        Rung(m: .big, moves: 2, seed: 4),
        Rung(m: .four, say: "Get four in a row"),
        Rung(m: .four, moves: 2, seed: 5),
        Rung(m: .classic, level: .expert, first: 1, draw: true, say: "Don't lose to the unbeatable bot"),
        Rung(m: .vanish, level: .medium, say: "Win at Vanishing against a better bot"),
        Rung(m: .vanish, moves: 3, seed: 6),
        Rung(m: .classic, level: .medium, cards: true, say: "Win with power cards in play"),
        Rung(m: .nine, say: "Win at Nine boards"),
        Rung(m: .classic, diag: true, say: "Win with a diagonal line"),
        Rung(m: .four, moves: 2, seed: 7),
        Rung(m: .big, level: .medium, ban: [4], say: "Win without using the centre"),
        Rung(m: .back, level: .medium, first: 1, say: "Win when the bot goes first"),
        Rung(m: .vanish, moves: 3, seed: 8),
        Rung(m: .vanish, level: .medium, blitz: true, say: "Win with five seconds a move"),
        Rung(m: .nine, level: .medium, say: "Win at Nine boards against a better bot"),
        Rung(m: .four, level: .medium, first: 1, say: "Win when the bot goes first"),
        Rung(m: .big, moves: 2, seed: 9),
        Rung(m: .back, level: .expert, draw: true, say: "Don't lose to the unbeatable bot", tip: "Start in the centre, then copy the bot on the opposite side."),
        Rung(m: .vanish, level: .hard, say: "Beat the hard bot at Vanishing"),
        Rung(m: .big, level: .hard, cards: true, say: "Beat the hard bot with power cards"),
        Rung(m: .nine, level: .hard, say: "Beat the hard bot at Nine boards"),
    ]
}
/// Stars, tries and the daily run, kept on this phone.
public enum Progress {
    public static func stars(_ i: Int) -> Int { Store.json("nx_stars")["\(i)"].int ?? 0 }
    static func tries(_ i: Int) -> Int { Store.json("nx_tries")["\(i)"].int ?? 0 }
    static func add(_ key: String, _ i: Int, _ v: Int) { var o = Store.json(key).obj ?? [:]; o["\(i)"] = .int(v); Store.set(key, .obj(o)) }
    public static var done: Int { Rung.all.indices.filter { stars($0) > 0 }.count }
    public static var total: Int { Rung.all.indices.reduce(0) { $0 + stars($1) } }
    public static var next: Int { Rung.all.indices.first { stars($0) == 0 } ?? Rung.all.count }
    /// Days since 1970 by the phone's calendar, so everyone gets the same puzzle on the same date.
    public static func day(_ d: Date = Date()) -> Int {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: d)
        var u = Calendar(identifier: .gregorian); u.timeZone = TimeZone(secondsFromGMT: 0)!
        return Int((u.date(from: c)!.timeIntervalSince1970 / 86400).rounded())
    }
    public static var streak: Int { let s = Store.json("nx_daily"); guard let l = s["last"].int, day() - l <= 1 else { return 0 }; return s["run"].int ?? 0 }
    public static var solvedToday: Bool { Store.json("nx_daily")["last"].int == day() }
    static func solved() {
        let s = Store.json("nx_daily"), t = day(); if s["last"].int == t { return }
        Store.set("nx_daily", .obj(["last": .int(t), "run": .int(s["last"].int == t - 1 ? (s["run"].int ?? 0) + 1 : 1)]))
    }
}

public final class NoughtsPlay: Live {
    public enum Kind: Equatable { case bot, two, net, level(Int), daily }
    public enum Card: Int, CaseIterable { case swap, block, double; public var title: String { ["Swap", "Block", "Double go"][rawValue] } }
    public let kind: Kind
    public private(set) var set: NoughtsSet, level: Noughts.Level
    public private(set) var g: Noughts, sc = [0, 0], st = 0, names = ["You", "Bot"], me: Int? = 0, watching = false
    public private(set) var end: End?, busy = false, note = "", left = 0, arm: Card?, from: Int?, due = 0.0
    public var big = 0 { didSet { poke() } }
    public let room: DuelRoom<NoughtsRules>?
    public private(set) var rung: Rung?, puzzle: Noughts?, goes = 0
    public var change: () -> Void = {}
    public var open: (Kind) -> Void = { _ in }
    private var run = 0, moves = 0, tries = 0, ticker: Ticker?

    public init(_ kind: Kind, _ set: NoughtsSet = NoughtsSet(), _ level: Noughts.Level = .medium) {
        self.kind = kind; self.set = set; self.level = level; room = nil; g = Noughts(set.m)
        super.init()
        switch kind {
        case .two: names = ["Crosses", "Noughts"]; me = nil
        case .level(let i):
            let r = Rung.all[i]; rung = r; self.set.m = r.m; self.set.cards = r.cards; self.set.blitz = r.blitz; self.set.best = 1; self.level = r.level; st = r.first; goes = r.moves
            if r.moves > 0 { puzzle = Noughts.puzzle(r.m, r.moves, r.seed) }
        case .daily:
            let d = Progress.day(), (m, n): (Noughts.Mode, Int) = [(.vanish, 2), (.classic, 2), (.four, 2), (.big, 2), (.vanish, 3), (.four, 2), (.big, 3)][d % 7]
            self.set.m = m; self.set.best = 1; self.set.cards = false; self.set.blitz = false; goes = n; rung = Rung(m: m, moves: n); puzzle = Noughts.puzzle(m, n, d * 7919)
        default: break
        }
        if puzzle != nil { restart() } else { round() }
        clock()
    }
    public init(room: DuelRoom<NoughtsRules>) {
        kind = .net; self.room = room; set = room.settings; level = .medium; g = Noughts(.classic)
        super.init()
        room.onMatch = { [weak self] old, anew in self?.show(old, anew) }
        room.onToast = { Host.toast($0) }
        clock()
    }
    private func clock() { ticker = Ticker(every: 0.1) { [weak self] in self?.timeCheck() } }
    private func later(_ s: Double, _ go: @escaping () -> Void) { let r = run; after(s) { [weak self] in if let self, self.run == r { go() } } }

    public var title: String { switch kind { case .level(let i): return "Challenge \(i + 1)"; case .daily: return "Daily puzzle"; default: return g.m.title } }
    public var mine: Bool { g.w == nil && end == nil && !busy && !watching && (me == nil || g.t == me) }
    public var ban: [Int] { rung?.ban ?? [] }
    /// Whose tray and cards to show.
    public var hand: Int { me == nil ? g.t : min(me!, 1) }
    /// In Vanishing, the mark that goes next.
    public var fading: Int? { g.m == .vanish && g.w == nil && g.q[g.t].count == 3 ? g.q[g.t][0] : nil }
    public func away(_ p: Int) -> Bool { room?.m.map { !room!.here($0.seats[p].pid) } ?? false }
    public func canUse(_ i: Int) -> Bool { // lit up while a card is armed
        guard mine, let arm else { return false }
        if arm == .block { return g.canBlock(i) }
        let o = g.own(i); return from == nil ? o == g.t + 1 : o == 2 - g.t
    }
    public var line: (text: String, warn: Bool) {
        if let n = room?.notice { return (n, true) }
        if !note.isEmpty { return (note, true) }
        let name = names[g.t]
        if end != nil && g.w == nil { return (kind == .net ? "The other player dropped off" : "", false) }
        if let w = g.w { return (w == 2 ? "A draw" : g.m == .back ? "\(names[1 - w]) made three in a row" : names[w] == "You" ? "You win that one" : "\(names[w]) \(me == nil ? "win" : "wins") that one", false) }
        if !mine { return (watching ? "Watching. \(name)'s go" : me == nil ? "" : kind == .net ? "\(name)'s go" : "The bot is thinking", false) }
        if arm == .swap { return (from == nil ? "Tap one of your marks" : "Now tap one of theirs", true) }
        if arm == .block { return ("Tap an empty square to block", true) }
        if g.d > 0 { return (g.d == 2 ? "Double go: place two marks" : "One more mark", true) }
        let you = me == nil ? "\(name) to play" : "Your go"
        if puzzle != nil { return (left < goes ? (left > 1 ? "Good. \(left) moves left" : "Good. Now finish it") : "Your go. Only one move works", false) }
        return (g.m == .nine ? "\(you). \(g.f < 0 ? "Any board" : "Use the lit board")" : you, false)
    }

    private func round() { run += 1; busy = false; g = Noughts(set.m, starter: st, cards: set.cards); moves = 0; end = nil; note = ""; arm = nil; from = nil; turn() }
    private func restart() { run += 1; busy = false; g = puzzle!; left = goes; end = nil; note = ""; poke() }
    private func turn() {
        due = uptime() + 5; poke()
        guard kind != .net, puzzle == nil, g.w == nil, let me, g.t != me else { return }
        busy = true; poke()
        let r = run, g = g, level = level, ban = ban, start = uptime(), wait = g.d == 1 ? 0.35 : 0.62
        DispatchQueue.global(qos: .userInitiated).async {
            let m = g.bot(level, ban: ban)
            after(max(0, wait - (uptime() - start))) { [weak self] in guard let self, self.run == r else { return }; self.busy = false; self.did(m) }
        }
    }
    private func did(_ m: Noughts.Move) {
        guard g.legal(m) else { return }
        let who = g.t
        if puzzle != nil, who == me { return solve(m) }
        var put = false, swap = false
        switch m { case .put: put = true; case .swap: swap = true; default: break }
        g = g.play(m); arm = nil; from = nil
        if who == me, g.t != who || g.w != nil { moves += 1 }
        Host.fx(put ? .place : .card)
        if let room { return room.move(g) }
        if g.t == who, g.w == nil, !put {
            if me != nil, who != me { Host.toast(m == .double ? "The bot is taking a double go" : "The bot blocked a square") }
            return turn()
        }
        if g.w == nil, let r = rung, r.max > 0, moves >= r.max, g.t != me { return finish(1, "That was move \(r.max). Try to win sooner.") }
        if let w = g.w { return finish(w) }
        if swap, me != nil, who != me { Host.toast("The bot swapped two marks") }
        turn()
    }
    private func solve(_ m: Noughts.Move) {
        let good = g.forces(m, left)
        g = g.play(m); left -= 1; busy = true; Host.fx(.place); poke()
        if !good {
            tries += 1; miss()
            note = "That lets the bot off. Have another go"; Host.fx(.bad); poke()
            return later(1.5) { [weak self] in self?.restart() }
        }
        if g.w == me { busy = false; return finish(0) }
        later(0.6) { [weak self] in guard let self else { return }; self.g = self.g.play(self.g.defend(self.left)); self.busy = false; Host.fx(.place); self.poke() }
    }
    private func miss() { if case .level(let i) = kind { Progress.add("nx_tries", i, Progress.tries(i) + 1) } }
    private func finish(_ w: Int, _ why: String? = nil) {
        run += 1; busy = false
        let back = End.Choice(title: "All challenges") { [weak self] in self?.change() }
        switch kind {
        case .daily:
            Progress.solved(); Host.fx(.win); let k = Progress.streak
            end = End(title: "Solved", sub: "\(tries > 0 ? "Took \(tries + 1) goes" : "First go"). \(k > 1 ? "That's \(k) days in a row." : "Come back tomorrow for the next one.")", main: .init(title: "Done") { [weak self] in self?.change() })
        case .level(let i):
            let r = rung!, diagonal = [[0, 4, 8], [2, 4, 6]].contains((g.line ?? []).sorted())
            if w == me && !(r.diag && !diagonal) || r.draw && w == 2 {
                let t = Progress.tries(i), n = t == 0 ? 3 : t < 3 ? 2 : 1
                Progress.add("nx_stars", i, max(n, Progress.stars(i))); Host.fx(.win)
                let last = i + 1 == Rung.all.count
                end = End(title: last ? "All 30 done!" : "Challenge done", stars: n, main: last ? back : .init(title: "Next challenge") { [weak self] in self?.open(.level(i + 1)) }, other: last ? nil : back)
            } else {
                miss(); Host.fx(.lose)
                end = End(title: w == me ? "A win, but not that way" : w == 2 ? "A draw" : "Not this time", sub: why ?? (w == me ? "The line has to be a diagonal." : !r.tip.isEmpty && Progress.tries(i) > 1 ? "Tip: " + r.tip : r.goal + "."),
                          main: .init(title: "Try again") { [weak self] in self?.open(.level(i)) }, other: back)
            }
        default:
            if w < 2 { sc[w] += 1 }
            Host.fx(me == nil || w == me ? .win : w < 2 ? .lose : .card)
            let won = sc.firstIndex { $0 >= (set.best + 1) / 2 }
            if won != nil || set.best == 1 {
                end = End(title: won.map { me == nil ? "\(names[$0]) win" : $0 == me ? "You win" : "The bot wins" } ?? "A draw", sub: set.best > 1 ? "\(sc.max()!) to \(sc.min()!)" : "",
                          main: .init(title: "Play again") { [weak self] in guard let self else { return }; self.sc = [0, 0]; self.st = 1 - self.st; self.round() }, other: .init(title: "Change game") { [weak self] in self?.change() })
            } else { later(2) { [weak self] in guard let self else { return }; self.st = 1 - self.st; self.round() } }
        }
        poke()
    }
    private func show(_ old: Match<NoughtsRules>?, _ anew: Bool) {
        guard let room, let m = room.m else { return }
        let seat = room.seat, key = { (g: Noughts) in "\(g.t)/\(g.n)/\(g.d)" }, before = key(g)
        if let old, old.id == m.id, m.by != room.pid, old.g.n != m.g.n { Host.fx(.place) }
        if let w = m.g.w, old?.g.w == nil { Host.fx(w == seat ? .win : w < 2 && seat != nil ? .lose : .card) }
        set = m.s; g = m.g; sc = m.sc; me = seat ?? 9; watching = seat == nil; end = nil
        names = m.seats.indices.map { $0 == seat ? "You" : m.seats[$0].name }
        if let w = m.over {
            let can = room.folks.count > 1, more = room.folks.count > 2
            end = End(title: w == 2 ? "A draw" : w == seat ? "You win" : "\(names[w]) wins", sub: m.s.best > 1 ? "\(m.sc.max()!) to \(m.sc.min()!)" : "",
                      main: can ? .init(title: more ? "Next player" : "Play again") { [weak room] in room?.startMatch() } : .init(title: "Back to the table") { [weak room] in room?.backToTable() },
                      other: .init(title: "Change game") { [weak room] in room?.toLobby() })
        }
        if anew || before != key(g) || old.map({ key($0.g) }) != key(g) { arm = nil; from = nil; due = uptime() + 5 }
        poke()
    }
    public func refreshEnd() { if end != nil, let room, room.m?.over != nil { show(room.m, false) } }

    // MARK: touch
    public func use(_ k: Card) {
        guard mine else { return Host.toast("Wait for your go") }
        if g.d > 0 { return Host.toast("Finish your double go first") }
        if arm == k { arm = nil; from = nil; return poke() }
        switch k {
        case .double: guard g.canDouble else { return Host.toast("There's no room for a double go") }; arm = nil; return did(.double)
        case .swap: guard g.cardMoves().contains(where: { if case .swap = $0 { return true }; return false }) else { return Host.toast("You both need a mark on the board first") }
        case .block: guard (0..<g.count).contains(where: g.canBlock) else { return Host.toast(g.blocked != nil ? "A square is already blocked" : "There's nothing you can block") }
        }
        arm = k; from = nil; Host.fx(.tick); poke()
    }
    public func tap(_ i: Int) {
        guard mine else { return }
        let o = g.own(i)
        if arm == .swap {
            if o == g.t + 1 { from = i; Host.fx(.tick); return poke() }
            if let f = from, o == 2 - g.t, g.legal(.swap(f, i)) { return did(.swap(f, i)) }
            return Host.toast(from == nil ? "Tap one of your own marks first" : "Now tap one of theirs")
        }
        if arm == .block { return g.canBlock(i) ? did(.block(i)) : Host.toast(o != 0 ? "That square is taken" : "You can't block a square that would win for you") }
        if ban.contains(i) { return Host.toast("You can't use that square in this challenge") }
        if g.m == .big, g.h[g.t][big] == 0 { big = (0..<3).first { g.h[g.t][$0] > 0 } ?? 0 }
        let m = Noughts.Move.put(i, g.m == .big ? big : 0)
        if g.legal(m) { return did(m) }
        Host.fx(.bad)
        if g.blocked == i { return Host.toast("That square is blocked for now") }
        if g.m == .big, o != 0 { return Host.toast("You need a bigger piece to cover that") }
        if g.m == .nine, o == 0, g.f >= 0, i / 9 != g.f { return Host.toast("Play in the lit board") }
        if g.d > 0, o == 0 { Host.toast("A double go can't finish a line") }
    }
    private func timeCheck() {
        guard set.blitz, g.w == nil, end == nil, room.map({ $0.m != nil && !$0.inLobby }) ?? true else { return }
        let left = due - uptime()
        guard left <= 0, mine || kind == .net && !watching && left < -4 else { return }
        guard let m = g.puts().filter({ if case .put(let i, _) = $0 { return !ban.contains(i) }; return true }).randomElement() else { return }
        if mine { Host.toast("Out of time, so a move was played for you") }
        arm = nil; did(m); due = uptime() + 5
    }
    public func close() { run += 1; ticker = nil }
}
