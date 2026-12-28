import Core
import Foundation

/// A stand-in for the phone's connection, through Node.
final class NodeWire: Wire {
    var onText: ((String) -> Void)?, onClose: ((Int) -> Void)?
    private var p: Process?, inn = Pipe(), buf = Data()
    func open(_ url: URL) {
        let q = Process(), out = Pipe(); p = q
        q.executableURL = URL(fileURLWithPath: "/opt/node22/bin/node"); q.arguments = [FileManager.default.currentDirectoryPath + "/Checks/js/wire.js", url.absoluteString]
        q.standardInput = inn; q.standardOutput = out
        out.fileHandleForReading.readabilityHandler = { h in
            let d = h.availableData; if d.isEmpty { h.readabilityHandler = nil; return }
            DispatchQueue.main.async {
                self.buf.append(d)
                while let i = self.buf.firstIndex(of: 10) {
                    let l = String(decoding: self.buf[self.buf.startIndex..<i], as: UTF8.self); self.buf.removeSubrange(self.buf.startIndex...i)
                    if l.first == "T" { self.onText?(String(l.dropFirst())) } else if l.first == "C" { self.onClose?(Int(l.dropFirst()) ?? 0) }
                }
            }
        }
        try! q.run()
    }
    func send(_ t: String) { inn.fileHandleForWriting.write(Data(("S" + t + "\n").utf8)) }
    func close() { if p?.isRunning == true { inn.fileHandleForWriting.write(Data("X\n".utf8)) } }
}
var kept: [Any] = []
func out(_ s: String) { print(s); fflush(stdout) }

/// Sits at a table and plays by tapping, like a person would. Prints what's on screen when it changes.
func seat(_ game: String, _ code: String, _ fresh: Bool, _ quick: Double) {
    Host.wire = { NodeWire() }; Host.toast = { out("TOAST \($0)") }
    Store.name = "Swift"; Store.set("pid_" + game, uid()); Store.set("seat_" + game, nil as String?)
    var last = ""; func show(_ s: String) { if s != last { last = s; out(s) } }
    switch game {
    case "checkers":
        var o = CheckersSet(); o.best = 1; let r = DuelRoom<CheckersRules>(code: code, fresh: fresh, opt: o), p = CheckersPlay(room: r)
        r.onRefused = { out("REFUSED \($0)") }
        let t = Ticker(every: quick) {
            show(r.inLobby ? "LOBBY \(r.code) \(r.folks.map(\.name)) host \(r.isHost)" : "G \(p.g.json.text)")
            if r.inLobby, r.isHost, r.folks.count > 1 { r.startMatch() }
            if let e = p.end { show("END \(e.title) | \(e.sub)") }
            if let a = p.ask, a.s != p.me, p.end == nil, !p.watching { out("ASK \(a.k)"); p.answer(true) }
            guard p.mine else { return }
            let m = p.g.bot(.medium)
            if m == .stop { p.stop() } else { if p.sel != m.a { p.tap(m.a) }; p.tap(m.z) }
        }
        kept = [r, p, t]
    case "noughts":
        let r = DuelRoom<NoughtsRules>(code: code, fresh: fresh, opt: NoughtsSet()), p = NoughtsPlay(room: r)
        let t = Ticker(every: quick) {
            show(r.inLobby ? "LOBBY \(r.code) \(r.folks.map(\.name)) host \(r.isHost)" : "G \(p.g.json.text)")
            if r.inLobby, r.isHost, r.folks.count > 1 { r.startMatch() }
            if let e = p.end { show("END \(e.title) | \(e.sub)") }
            guard p.mine else { return }
            switch p.g.bot(.medium) {
            case .put(let i, let s): if p.g.m == .big { p.big = s }; p.tap(i)
            case .swap(let a, let b): p.use(.swap); p.tap(a); p.tap(b)
            case .block(let i): p.use(.block); p.tap(i)
            case .double: p.use(.double)
            }
        }
        kept = [r, p, t]
    case "tumble":
        let p = TumblePlay(code: code, fresh: fresh); var at = uptime(), aim = 0.0
        let t = Ticker(every: 1 / 60) {
            let n = uptime(); p.step(n - at); at = n
            if p.held == nil { show("T \(p.title) moves \(p.moves) built \(p.built) top \(p.top) lobby \(p.inLobby) \(p.folks.map(\.name)) fall \(p.fall != nil) sum \(p.blocks.reduce(0) { $0 + $1.l * 100 + $1.s })") }
            if let e = p.end { show("END \(e.title) | \(e.sub)") }
            if p.held == nil, p.mine, p.fall == nil {
                aim = 0
                let safe = p.blocks.indices.filter { p.blocks[$0].l < p.built - 2 && p.spare($0) > 0.2 }
                if let i = safe.randomElement() ?? p.blocks.indices.filter({ p.blocks[$0].l < p.built - 2 }).randomElement() { _ = p.grab(i) }
            } else if p.held != nil { aim += 0.02; p.pull(to: aim) }
        }
        kept = [p, t]
    case "hue":
        Store.set("hueknew", nil as String?)
        let p = HuePlay(); if fresh { p.create("Swift", teams: false, pin: "") } else { p.join(code, "Swift") }
        var did = ""
        let t = Ticker(every: quick) {
            guard let s = p.s else { return }
            show("H \(s.code) \(s.phase) \(s.n)/\(s.total) \(s.players.map { "\($0.name) \($0.score)\($0.locked ? "*" : "")" }) \(s.q) \(s.answer)")
            if s.phase == "question", did != "\(s.n)" { did = "\(s.n)"; for c in HuePlay.colours.shuffled().prefix(2) { p.toggle(c) }; p.lock() }
            if p.isHost, s.phase == "lobby", s.players.count > 1 { p.act("settings", ["rounds": .int(5)]) { _ in p.act("start") }; did = "" }
            if p.isHost, s.phase == "reveal" { p.act("next") }
        }
        kept = [p, t]
    default:
        let h = TangleHome(); var p: TanglePlay?, thinking = false, tries = 0
        func sit(_ c: String) { p = TanglePlay(code: c); out("CODE \(c)") }
        if fresh { h.create("Swift", pin: "", sit) } else { sit(TangleHome.parse(code)!.code) }
        let t = Ticker(every: quick) {
            guard let p, let s = p.s else { return }
            show("W v\(s.v) \(s.status) turn \(s.turn) me \(s.me) \(s.players.map { "\($0.name) \($0.score)" }) tiles \(s.board.count) rack \(p.rack.map(\.l).joined()) line \(p.line.text)")
            if s.status == "lobby", s.me < 0 { p.join("Swift") }
            if s.status == "lobby", s.host, s.players.count > 1 { p.act("start") }
            guard p.mine, !thinking, !p.busy else { return }
            if !p.placed.isEmpty { if p.preview?.good == true { p.play() }; return }
            thinking = true; tries += 1
            if s.hints > 0 { p.hint { x in thinking = false; out("HINT \(x.word) \(x.score)"); p.lay(x) } } else { thinking = false; tries % 2 == 0 ? p.act("pass") : p.swap(Set(p.rack.prefix(2).map(\.id))) }
        }
        kept = [h, t]
    }
    dispatchMain()
}
