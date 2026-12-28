import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum Bonus: String { case l2 = "2L", l3 = "3L", w2 = "2W", w3 = "3W"
    public var words: (String, String) { switch self { case .l2: ("DOUBLE", "LETTER"); case .l3: ("TRIPLE", "LETTER"); case .w2: ("DOUBLE", "WORD"); case .w3: ("TRIPLE", "WORD") } }
    public var does: String { switch self { case .l2: "the letter you put here scores twice"; case .l3: "the letter you put here scores three times"; case .w2: "your whole word scores twice"; case .w3: "your whole word scores three times" } }
}
public struct TangleRules {
    public var size = 13, mid = 6, rack = 8, sweep = 40, hints = 2, tiles: [String: Int] = [:], bonus: [Int: Bonus] = [:], faces: [String] = []
    init(_ j: JSON) {
        size = j["size"].int ?? 13; mid = j["mid"].int ?? 6; rack = j["rack"].int ?? 8; sweep = j["sweep"].int ?? 40; hints = j["hints"].int ?? 2
        for (k, v) in j["tiles"].obj ?? [:] { tiles[k] = v[0].int ?? 0 }
        for (k, v) in j["bonus"].obj ?? [:] { if let i = spot(k), let b = v.str.flatMap(Bonus.init) { bonus[i] = b } }
        faces = (j["reactions"].arr ?? []).compactMap(\.str)
    }
    func spot(_ k: String) -> Int? { let p = k.split(separator: ",").compactMap { Int($0) }; return p.count == 2 && (0..<size).contains(p[0]) && (0..<size).contains(p[1]) ? p[0] * size + p[1] : nil }
    public func points(_ l: String) -> Int { tiles[l] ?? 0 }
}
public struct TangleListing: Identifiable { public var id: String, status: String, updated: Int, winners: [String], names: [String], mine: Bool, turn: String? }
public struct TangleLeader: Identifiable { public var id: String { name }; public var name: String, games: Int, wins: Int, high: Int, word: String?, points: Int }
public struct Meaning { public struct Sense { public var part: String, text: String }; public var word: String, senses: [Sense], base: String?, baseSenses: [Sense] }

/// The Tanglewords front page: your games, starting one, the leaderboard.
public final class TangleHome: Live {
    public private(set) var games: [TangleListing] = [], pin = false, canStart = true, loaded = false, trouble: String?, busy = false
    public func load() {
        Web.ask("/tanglewords/api/home") { [weak self] r in
            guard let self else { return }
            switch r {
            case .success(let j):
                self.pin = j["pin"].bool ?? false; self.canStart = j["canStart"].bool ?? false; self.loaded = true; self.trouble = nil
                self.games = (j["games"].arr ?? []).compactMap { g in g["code"].str.map { TangleListing(id: $0, status: g["status"].str ?? "", updated: g["updated"].int ?? 0, winners: (g["winners"].arr ?? []).compactMap(\.str), names: (g["names"].arr ?? []).compactMap(\.str), mine: g["mine"].bool ?? false, turn: g["turn"].str) } }
            case .failure(let e): self.trouble = e.text
            }
            self.poke()
        }
    }
    private func go(_ path: String, _ body: [String: JSON], _ done: @escaping (String) -> Void) {
        guard !busy else { return }; busy = true; poke()
        Web.ask("/tanglewords/api/\(path)", body) { [weak self] r in
            self?.busy = false; self?.poke()
            switch r { case .success(let j): if let c = j["code"].str { done(c) }; case .failure(let e): Host.toast(e.text) }
        }
    }
    public func create(_ name: String, pin: String, _ done: @escaping (String) -> Void) { go("create", ["name": .str(name), "pin": .str(pin)], done) }
    /// The four digits shown on a TV.
    public func find(_ digits: String, _ done: @escaping (String) -> Void) { go("find", ["join": .str(digits)], done) }
    public static func leaders(_ done: @escaping (Result<[TangleLeader], Trouble>) -> Void) {
        Web.ask("/tanglewords/api/stats") { r in
            done(r.map { ($0["players"].arr ?? []).map { TangleLeader(name: $0["name"].str ?? "", games: $0["games"].int ?? 0, wins: $0["wins"].int ?? 0, high: $0["high"].int ?? 0, word: $0["word"]["w"].str, points: $0["word"]["s"].int ?? 0) } })
        }
    }
    public static func meaning(_ w: String, _ done: @escaping (Result<Meaning, Trouble>) -> Void) {
        func senses(_ j: JSON) -> [Meaning.Sense] { (j.arr ?? []).map { .init(part: $0["part"].str ?? "", text: $0["text"].str ?? "") } }
        Web.ask("/tanglewords/api/word/\(w)") { r in done(r.map { Meaning(word: w, senses: senses($0["senses"]), base: $0["base"]["word"].str, baseSenses: senses($0["base"]["senses"])) }) }
    }
    /// Takes a link or a game code apart. The seat key moves your place from another phone or browser.
    public static func parse(_ s: String) -> (code: String, seat: String?)? {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        var code = t, seat: String?
        if let r = t.range(of: "/g/") { code = String(t[r.upperBound...].prefix { $0.isLetter || $0.isNumber }) }
        if let r = t.range(of: "seat=") { seat = String(t[r.upperBound...].prefix { $0.isHexDigit }) }
        code = code.lowercased()
        return code.count == 10 && code.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) } ? (code, seat?.count == 32 ? seat : nil) : nil
    }
}

/// One game of Tanglewords, kept in step with the server.
public final class TanglePlay: Live {
    public struct Cell: Equatable { public var l: String, wild: Bool }
    public struct Player { public var name: String, score: Int, tiles: Int, out: Bool, bot: String?, here: Bool }
    public struct Said { public var t: String, n: String, w: [String], s: Int, c: Int, sweep: Bool
        public var text: String {
            switch t {
            case "start": return "\(n) goes first"
            case "play": return "\(n) played \(w.first ?? "") for \(s)\(sweep ? ", all eight tiles!" : "")"
            case "swap": return "\(n) swapped \(c) tile\(c > 1 ? "s" : "")"
            case "pass": return "\(n) passed"
            case "time": return "\(n) ran out of time"
            case "leave": return "\(n) left the game"
            case "end": return "\(n) won with \(s)"
            default: return ""
            }
        }
    }
    public struct State {
        public var code: String, v: Int, status: String, board: [Int: Cell] = [:], bag: Int, turn: Int, last: Set<Int> = [], log: [Said], winners: [String], next: String?, players: [Player], me: Int, host: Bool, rack: [String], key: String?, max: Int
        public var timer: Int, quick: Bool, left: Double, paused: Bool, hints: Int, tv: Bool, join: String?, l: Int, cheer: (n: Int, who: String, face: String, age: Int)?
        init?(_ j: JSON, _ r: TangleRules) {
            guard let code = j["code"].str, let v = j["v"].int, let status = j["status"].str, let list = j["players"].arr else { return nil }
            self.code = code; self.v = v; self.status = status
            for (k, c) in j["board"].obj ?? [:] { if let i = r.spot(k), let l = c["l"].str { board[i] = Cell(l: l, wild: c["w"].bool ?? false) } }
            bag = j["bag"].int ?? 0; turn = j["turn"].int ?? -1; last = Set((j["last"].arr ?? []).compactMap { $0.str.flatMap(r.spot) })
            log = (j["log"].arr ?? []).map { Said(t: $0["t"].str ?? "", n: $0["n"].str ?? "", w: ($0["w"].arr ?? []).compactMap(\.str), s: $0["s"].int ?? 0, c: $0["c"].int ?? 0, sweep: $0["sweep"].bool ?? false) }
            winners = (j["winners"].arr ?? []).compactMap(\.str); next = j["next"].str
            players = list.map { Player(name: $0["name"].str ?? "", score: $0["score"].int ?? 0, tiles: $0["tiles"].int ?? 0, out: $0["out"].bool ?? false, bot: $0["bot"].str, here: $0["here"].bool ?? false) }
            me = j["me"].int ?? -1; host = j["host"].bool ?? false; rack = (j["rack"].arr ?? []).compactMap(\.str); key = j["key"].str; max = j["max"].int ?? 4
            timer = j["settings"]["timer"].int ?? 0; quick = j["settings"]["quick"].bool ?? false; left = (j["left"].double ?? 0) / 1000; paused = !j["paused"].isNull; hints = j["hints"].int ?? 0
            tv = j["tv"].bool ?? false; join = j["join"].str; l = j["l"].int ?? 0
            let c = j["cheer"]; if let n = c["n"].int { cheer = (n, c["who"].str ?? "", c["e"].str ?? "", c["age"].int ?? 99999) }
        }
        public var playing: Bool { status == "playing" }
        public func leads(_ p: Player) -> Bool {
            if status == "over" { return winners.contains(p.name) }
            let best = players.filter { !$0.out }.map(\.score).max() ?? 0
            return !p.out && best > 0 && p.score == best
        }
    }
    public struct Tile: Identifiable, Equatable { public let id: Int; public var l: String }
    public struct Down: Identifiable, Equatable { public let id: Int; public var l: String, wild: Bool, at: Int }
    public struct Preview { public var words: [(w: String, s: Int)] = [], score = 0, bad: [String] = [], sweep = false, trouble: String?; public var good: Bool { trouble == nil && bad.isEmpty } }

    public let code: String
    public private(set) var r: TangleRules?, s: State?, rack: [Tile] = [], placed: [Down] = [], preview: Preview?, offline = false, gone: String?, busy = false, end = 0.0
    public private(set) var cheer: (n: Int, who: String, face: String)?
    public var sel: Int? { didSet { if sel != oldValue { poke() } } }
    /// A wild tile waiting for its letter: tile, square.
    public var wild: (id: Int, at: Int)? { didSet { poke() } }
    public var onNext: (String) -> Void = { _ in }
    private var ids = 0, checkNo = 0, stamp = 0, poll: URLSessionDataTask?, shut = false, nudged = false, watch: NSObjectProtocol?, seat: String?

    public init(code: String, seat: String? = nil) {
        self.code = code; self.seat = seat
        super.init()
        watch = NotificationCenter.default.addObserver(forName: Host.woke, object: nil, queue: nil) { [weak self] _ in guard let self, let p = self.poll else { return }; self.nudged = true; p.cancel() }
        boot()
    }
    #if DEBUG
    /// A sample game that never talks to the server.
    public init(sample rules: String, _ game: String) {
        code = "sample"; super.init(); shut = true
        guard let a = JSON(rules), let b = JSON(game) else { return }
        r = TangleRules(a); take(b)
        if let i = s?.board.keys.sorted().first, i + 13 * 9 < 169, rack.count > 1 { placed = [Down(id: rack[0].id, l: rack[0].l == "?" ? "A" : rack[0].l, wild: rack[0].l == "?", at: 13 * 11 + 5)]; preview = Preview(words: [("SAMPLE", 14)], score: 14) }
    }
    #endif
    deinit { if let watch { NotificationCenter.default.removeObserver(watch) }; poll?.cancel() }
    private func boot() {
        Web.ask("/tanglewords/api/rules") { [weak self] x in
            guard let self, !self.shut else { return }
            switch x {
            case .success(let j): self.r = TangleRules(j); self.claim()
            case .failure(let e): self.offline = true; self.gone = nil; self.poke(); if e.status == 404 { self.gone = e.text; self.poke() } else { after(2) { [weak self] in self?.boot() } }
            }
        }
    }
    private func claim() {
        guard let k = seat else { return follow() }
        seat = nil
        Web.ask("/tanglewords/api/g/\(code)/claim", ["key": .str(k)]) { [weak self] x in if case .failure(let e) = x { Host.toast(e.text) }; self?.follow() }
    }
    /// Long polling: the server answers as soon as something changes.
    private func follow() {
        guard !shut else { return }
        poll = Web.ask("/tanglewords/api/g/\(code)?v=\(offline ? 0 : s?.v ?? 0)&l=\(s?.l ?? 0)") { [weak self] x in
            guard let self, !self.shut else { return }
            switch x {
            case .success(let j):
                if self.offline { self.offline = false; self.poke() }
                if j["same"].bool != true { self.take(j) }
                self.follow()
            case .failure(let e):
                if self.nudged { self.nudged = false; return self.follow() } // back from the background: ask again now
                if e.status == 404 { self.gone = e.text; return self.poke() }
                if !self.offline { self.offline = true; self.poke() }
                after(1.5) { [weak self] in self?.follow() }
            }
        }
    }
    private func take(_ j: JSON) {
        guard let r, let n = State(j, r) else { return }
        if let s, n.v < s.v { return }
        let old = s; s = n; end = uptime() + n.left
        if let c = n.cheer, c.n != cheer?.n { if c.age < 5000 { cheer = (c.n, c.who, c.face); Host.fx(.card) } else { cheer = (c.n, "", "") } }
        // Keep my own tile order, drop used tiles, add new ones at the end.
        var pool = n.rack, keep = Set<Int>(); let down = Set(placed.map(\.id))
        for t in rack.filter({ !down.contains($0.id) }) + rack.filter({ down.contains($0.id) }) { if let i = pool.firstIndex(of: t.l) { pool.remove(at: i); keep.insert(t.id) } }
        rack = rack.filter { keep.contains($0.id) } + pool.map { ids += 1; return Tile(id: ids, l: $0) }
        let before = placed.count
        if n.status == "over" { placed = []; preview = nil; sel = nil; checkNo += 1 }
        placed = placed.filter { p in keep.contains(p.id) && n.board[p.at] == nil }
        if let x = sel, !rack.contains(where: { $0.id == x }) { sel = nil }
        if let old {
            if old.playing, n.playing, mine, old.turn != n.turn { Host.toast("Your turn"); Host.fx(.lock) } else if n.board.count > old.board.count { Host.fx(.place) }
            if old.playing, n.status == "over" { Host.fx(n.me >= 0 && n.winners.contains(n.players[n.me].name) ? .win : .lose) }
        }
        if n.status != "over", placed.count != before || !placed.isEmpty && old?.v != n.v { changed() } else { poke() }
    }

    // MARK: what to show
    public var mine: Bool { s != nil && s!.playing && s!.turn == s!.me }
    public var inGame: Bool { s != nil && s!.me >= 0 && !s!.players[s!.me].out }
    public var url: URL { URL(string: "\(Host.base)/tanglewords/g/\(code)") ?? Host.link("/tanglewords") }
    public var seatURL: URL? { s?.key.flatMap { URL(string: "\(Host.base)/tanglewords/g/\(code)#seat=\($0)") } }
    public var left: Double { s?.paused == true ? s!.left : max(0, end - uptime()) }
    public var line: (text: String, warn: Bool) {
        if offline { return ("Reconnecting…", true) }
        guard let s, let r else { return ("", false) }
        if !placed.isEmpty {
            guard let p = preview else { return ("Checking…", false) }
            if let t = p.trouble { return (t, false) }
            if !p.bad.isEmpty { return ("\(p.bad.joined(separator: ", ")) isn't in the word list", true) }
            return (p.words.map { "\($0.w) \($0.s)" }.joined(separator: " + ") + (p.sweep ? " + \(r.sweep) bonus" : ""), false)
        }
        if sel != nil { return ("Now tap a square", false) }
        if s.tv, mine { return ("Your tiles show on the TV as you place them", false) }
        return (s.log.last?.text ?? "", false)
    }
    /// Words running through a square.
    public func words(at i: Int) -> [String] {
        guard let s, let r else { return [] }
        var out: [String] = []
        for (dr, dc) in [(0, 1), (1, 0)] {
            var y = i / r.size, x = i % r.size, w = ""
            func at(_ y: Int, _ x: Int) -> String? { y >= 0 && x >= 0 && y < r.size && x < r.size ? s.board[y * r.size + x]?.l : nil }
            while at(y - dr, x - dc) != nil { y -= dr; x -= dc }
            while let l = at(y, x) { w += l; y += dr; x += dc }
            if w.count > 1 { out.append(w) }
        }
        return out
    }

    // MARK: placing tiles
    public func free(_ i: Int) -> Bool { s?.board[i] == nil && !placed.contains { $0.at == i } }
    public func put(_ id: Int, _ at: Int) {
        guard let t = rack.first(where: { $0.id == id }), free(at) else { return poke() }
        sel = nil
        if let i = placed.firstIndex(where: { $0.id == id }) { placed[i].at = at; Host.fx(.place); return changed() }
        if t.l == "?" { wild = (id, at); return }
        placed.append(Down(id: id, l: t.l, wild: false, at: at)); Host.fx(.place); changed()
    }
    public func choose(_ letter: String) {
        guard let w = wild else { return }
        wild = nil
        if free(w.at), !placed.contains(where: { $0.id == w.id }) { placed.append(Down(id: w.id, l: letter, wild: true, at: w.at)); Host.fx(.place) }
        changed()
    }
    public func back(_ id: Int) { placed.removeAll { $0.id == id }; Host.fx(.tick); changed() }
    public func clear() { placed = []; changed() }
    public func shuffle() { rack.shuffle(); sel = nil; Host.fx(.card); poke() }
    /// Drop a tile back on the rack, in a new place.
    public func reorder(_ id: Int, to i: Int) {
        guard let from = rack.firstIndex(where: { $0.id == id }) else { return }
        let t = rack.remove(at: from); rack.insert(t, at: min(max(0, i), rack.count))
        if placed.contains(where: { $0.id == id }) { back(id) } else { poke() }
    }
    private var outgoing: JSON { .arr(placed.map { .obj(["r": .int($0.at / (r?.size ?? 13)), "c": .int($0.at % (r?.size ?? 13)), "l": .str($0.l), "wild": .bool($0.wild)]) }) }
    private func changed() {
        preview = nil; checkNo += 1; let no = checkNo
        if !placed.isEmpty || (s?.tv == true || (s?.timer ?? 0) > 0) && mine {
            after(0.09) { [weak self] in
                guard let self, no == self.checkNo else { return }
                self.stamp = max(self.stamp + 1, now())
                Web.ask("/tanglewords/api/g/\(self.code)/preview", ["tiles": self.outgoing, "at": .int(self.stamp)]) { [weak self] x in
                    guard let self, no == self.checkNo, !self.placed.isEmpty else { return }
                    var p = Preview()
                    switch x {
                    case .success(let j):
                        p.words = (j["words"].arr ?? []).map { ($0["w"].str ?? "", $0["s"].int ?? 0) }; p.score = j["score"].int ?? 0; p.bad = (j["bad"].arr ?? []).compactMap(\.str); p.sweep = j["sweep"].bool ?? false
                    case .failure(let e): p.trouble = e.text
                    }
                    self.preview = p; self.poke()
                }
            }
        }
        poke()
    }

    // MARK: turns
    public func act(_ what: String, _ body: [String: JSON] = [:], _ done: @escaping (Bool) -> Void = { _ in }) {
        guard !busy else { return }
        busy = true; poke()
        Web.ask("/tanglewords/api/g/\(code)/\(what)", body) { [weak self] x in
            guard let self else { return }; self.busy = false
            switch x {
            case .success(let j): if j["gone"].bool == true { self.gone = "That game has been closed."; self.poke() } else { self.take(j) }; done(true)
            case .failure(let e): Host.fx(.bad); Host.toast(e.text); self.poke(); done(false)
            }
        }
    }
    public func join(_ name: String) { act("join", ["name": .str(name)]) }
    public func play() {
        guard let s else { return }
        if !mine { return Host.toast("It's \(s.players.indices.contains(s.turn) ? s.players[s.turn].name + "'s" : "not your") turn") }
        if placed.isEmpty { return Host.toast("Put some tiles on the board first") }
        if let t = preview?.trouble { return Host.toast(t) }
        if let b = preview?.bad, !b.isEmpty { return Host.toast("\(b.joined(separator: ", ")) isn't in the word list") }
        act("play", ["tiles": outgoing])
    }
    public func swap(_ ids: Set<Int>) { act("swap", ["letters": .arr(rack.filter { ids.contains($0.id) }.map { .str($0.l) })]) }
    public struct Hint { public var word: String, score: Int, left: Int; var tiles: [(l: String, wild: Bool, at: Int)] }
    public func hint(_ done: @escaping (Hint) -> Void) {
        guard mine else { return Host.toast("You can ask for a hint on your turn") }
        guard let s, let r, s.hints > 0 else { return Host.toast("You have used both your hints in this game") }
        Web.ask("/tanglewords/api/g/\(code)/hint", [:]) { [weak self] x in
            switch x {
            case .success(let j):
                self?.s?.hints = j["hints"].int ?? 0; self?.poke()
                done(Hint(word: j["word"].str ?? "", score: j["score"].int ?? 0, left: j["hints"].int ?? 0, tiles: (j["tiles"].arr ?? []).map { ($0["l"].str ?? "", $0["wild"].bool ?? false, ($0["r"].int ?? 0) * r.size + ($0["c"].int ?? 0)) }))
            case .failure(let e): Host.toast(e.text)
            }
        }
    }
    public func lay(_ h: Hint) {
        placed = []; sel = nil
        for t in h.tiles { if let from = rack.first(where: { x in x.l == (t.wild ? "?" : t.l) && !placed.contains { $0.id == x.id } }), free(t.at) { placed.append(Down(id: from.id, l: t.l, wild: t.wild, at: t.at)) } }
        changed()
    }
    public func send(face i: Int) { Web.ask("/tanglewords/api/g/\(code)/cheer", ["e": .int(i)]) { x in if case .failure(let e) = x { Host.toast(e.text) } } }
    public func close() { shut = true; poll?.cancel() }
}
