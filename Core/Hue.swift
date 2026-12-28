import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Asks the server for something. Errors come back in the server's own words.
public struct Trouble: Error, Equatable { public var text: String, status: Int; public init(_ t: String, _ s: Int = 0) { text = t; status = s } }
public enum Web {
    public static let session: URLSession = {
        let c = URLSessionConfiguration.default
        c.requestCachePolicy = .reloadIgnoringLocalCacheData; c.timeoutIntervalForRequest = 40; c.httpShouldSetCookies = true; c.httpCookieAcceptPolicy = .always
        return URLSession(configuration: c)
    }()
    @discardableResult
    public static func ask(_ path: String, _ body: [String: JSON]? = nil, _ done: @escaping (Result<JSON, Trouble>) -> Void) -> URLSessionDataTask {
        var r = URLRequest(url: Host.link(path))
        if let body { r.httpMethod = "POST"; r.setValue("application/json", forHTTPHeaderField: "Content-Type"); r.httpBody = Data(JSON.obj(body).text.utf8) }
        let t = session.dataTask(with: r) { data, res, err in
            let out: Result<JSON, Trouble>
            let status = (res as? HTTPURLResponse)?.statusCode ?? 0
            if err != nil || status == 0 { out = .failure(Trouble("Could not reach the game. Check your connection")) } else if let j = data.flatMap({ JSON(data: $0) }) {
                out = status < 300 ? .success(j) : .failure(Trouble(j["error"].str ?? "Something went wrong. Try again", status))
            } else { out = .failure(Trouble(status >= 500 ? "The game server isn't answering. Try again in a minute" : "The server sent something unexpected.", status)) }
            DispatchQueue.main.async { done(out) }
        }
        t.resume(); return t
    }
}

/// A stream of updates from the server.
public final class Feed: NSObject, URLSessionDataDelegate {
    private var session: URLSession?, buffer = Data(), shut = false
    public var onEvent: (String, String) -> Void = { _, _ in }
    public var onEnd: () -> Void = {}
    public func open(_ url: URL) {
        let c = URLSessionConfiguration.default; c.timeoutIntervalForRequest = 60; c.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: c, delegate: self, delegateQueue: .main)
        var r = URLRequest(url: url); r.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        session?.dataTask(with: r).resume()
    }
    public func close() { shut = true; session?.invalidateAndCancel(); session = nil }
    public func urlSession(_ s: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        buffer.append(data)
        while !shut, let end = buffer.range(of: Data("\n\n".utf8)) {
            let part = String(decoding: buffer[buffer.startIndex..<end.lowerBound], as: UTF8.self); buffer.removeSubrange(buffer.startIndex..<end.upperBound)
            var name = "message", text: [Substring] = []
            for l in part.split(separator: "\n") {
                if l.hasPrefix("event:") { name = l.dropFirst(6).trimmingCharacters(in: .whitespaces) } else if l.hasPrefix("data:") { text.append(l.dropFirst(5)) }
            }
            if !text.isEmpty { onEvent(name, text.joined(separator: "\n").trimmingCharacters(in: .whitespaces)) }
        }
    }
    public func urlSession(_ s: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) { if !shut { onEnd() } }
}

/// Hue Knew: the quiz runs on the server and this follows along.
public final class HuePlay: Live {
    public static let colours = ["Red", "Orange", "Yellow", "Green", "Blue", "Purple", "Pink", "Brown", "Black", "White"]
    public struct Pick { public var colours: [String], double: Bool, first: Bool
        init?(_ j: JSON) { guard let c = j["colours"].arr else { return nil }; colours = c.compactMap(\.str); double = j["double"].bool ?? false; first = j["first"].bool ?? false } }
    public struct Player: Identifiable { public var id: String, name: String, score: Int, online: Bool, locked: Bool, crown: Bool, gain: Int, pick: Pick?, right: Int, quick: Int }
    public struct Log { public var q: String, answer: [String], right: [String] }
    public struct State {
        public var code: String, teams: Bool, phase: String, rounds: Int, timer: Int, host: String, you: String, n: Int, total: Int, paused: Bool, left: Double, doubled: Bool, pick: Pick?, players: [Player], cat = "", q = "", answer: [String] = [], note = "", log: [Log] = []
        init?(_ j: JSON) {
            guard let code = j["code"].str, let phase = j["phase"].str, let you = j["you"].str, let list = j["players"].arr else { return nil }
            self.code = code; self.phase = phase; self.you = you; teams = j["mode"].str == "teams"; rounds = j["rounds"].int ?? 10; timer = j["timer"].int ?? 30; host = j["host"].str ?? ""
            n = j["n"].int ?? 0; total = j["total"].int ?? 0; paused = j["paused"].bool ?? false; left = (j["left"].double ?? 0) / 1000; doubled = j["doubled"].bool ?? false; pick = Pick(j["pick"])
            players = list.map { Player(id: $0["id"].str ?? "", name: $0["name"].str ?? "", score: $0["score"].int ?? 0, online: $0["online"].bool ?? false, locked: $0["locked"].bool ?? false, crown: $0["crown"].bool ?? false, gain: $0["gain"].int ?? 0, pick: Pick($0["pick"]), right: $0["right"].int ?? 0, quick: $0["quick"].int ?? 0) }
            cat = j["q"]["cat"].str ?? ""; q = j["q"]["q"].str ?? ""; answer = (j["q"]["answer"].arr ?? []).compactMap(\.str); note = j["q"]["note"].str ?? ""
            log = (j["log"].arr ?? []).map { Log(q: $0["q"].str ?? "", answer: ($0["answer"].arr ?? []).compactMap(\.str), right: ($0["right"].arr ?? []).compactMap(\.str)) }
        }
        public var ranked: [Player] { players.sorted { $0.score != $1.score ? $0.score > $1.score : $0.name.localizedCompare($1.name) == .orderedAscending } }
        public func name(_ id: String) -> String? { players.first { $0.id == id }?.name }
    }
    public private(set) var s: State?, busy = false, offline = false, sel: Set<String> = [], end = 0.0
    public private(set) var pin = false, rounds = [5, 10, 15, 20, 30], timers = [15, 20, 30, 45, 60]
    public var double = false { didSet { poke() } }
    private var code = "", token = "", feed: Feed?, heard = 0, sent = false, ticker: Ticker?, watch: NSObjectProtocol?, shown = ""

    /// `invite`: the code someone sent. A different game you were in is left alone.
    public init(invite: String? = nil) {
        super.init()
        let k = Store.json("hueknew")
        if let c = k["code"].str, let t = k["token"].str, invite == nil || invite == c { code = c; token = t; connect() }
        Web.ask("/hueknew/api/info") { [weak self] r in
            guard let self, case .success(let j) = r else { return }
            self.pin = j["pin"].bool ?? false; self.rounds = j["rounds"].ints(1...99) ?? self.rounds; self.timers = j["timers"].ints(1...999) ?? self.timers; self.poke()
        }
        ticker = Ticker(every: 0.2) { [weak self] in self?.tick() }
        watch = NotificationCenter.default.addObserver(forName: Host.woke, object: nil, queue: nil) { [weak self] _ in if let self, self.playing { self.connect() } }
    }
    #if DEBUG
    /// A sample game that never talks to the server.
    public init(sample: String) { super.init(); if let j = JSON(sample), let s = State(j) { take(s) }; if s?.phase == "question" { sel = ["Red", "Yellow", "Black"] } }
    #endif
    deinit { if let watch { NotificationCenter.default.removeObserver(watch) }; feed?.close() }
    public var playing: Bool { !token.isEmpty }
    public var isHost: Bool { s != nil && s!.host == s!.you }
    public var me: Player? { s?.players.first { $0.id == s?.you } }
    public var left: Double { max(0, end - uptime()) }
    public var url: URL { URL(string: "\(Host.base)/hueknew/?g=\(s?.code ?? code)") ?? Host.link("/hueknew") }
    public var locked: Bool { s?.pick != nil }
    public var chosen: Set<String> { s?.pick.map { Set($0.colours) } ?? sel }

    public func create(_ name: String, teams: Bool, pin: String) { enter("new", ["name": .str(name), "mode": .str(teams ? "teams" : "solo"), "pin": .str(pin)]) }
    public func join(_ c: String, _ name: String) { enter("join", ["code": .str(c.uppercased()), "name": .str(name)]) }
    private func enter(_ path: String, _ body: [String: JSON]) {
        guard !busy else { return }
        guard !(body["name"]?.str ?? "").trimmingCharacters(in: .whitespaces).isEmpty else { return Host.toast("Type a name first") }
        busy = true; poke()
        Web.ask("/hueknew/api/\(path)", body) { [weak self] r in
            guard let self else { return }; self.busy = false
            switch r {
            case .success(let j):
                self.code = j["code"].str ?? ""; self.token = j["token"].str ?? ""
                Store.set("hueknew", .obj(["code": .str(self.code), "token": .str(self.token)])); Store.remember("hueknew", self.code); self.connect()
            case .failure(let e): Host.toast(e.text)
            }
            self.poke()
        }
    }
    private func connect() {
        feed?.close(); heard = now()
        let f = Feed(); feed = f
        f.onEvent = { [weak self, weak f] name, text in
            guard let self, f === self.feed else { return }
            self.heard = now(); if self.offline { self.offline = false; self.poke() }
            if name == "gone" { self.forget(); return Host.toast("You are no longer in that game") }
            if name == "message", let j = JSON(text), let s = State(j) { self.take(s) }
        }
        f.onEnd = { [weak self, weak f] in
            guard let self, f === self.feed else { return }
            self.offline = true; self.poke(); after(1.5) { if f === self.feed { self.connect() } }
        }
        let q = "code=\(code)&token=\(token)".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        f.open(Host.link("/hueknew/api/events?\(q)"))
    }
    private func take(_ n: State) {
        let k = "\(n.phase)\(n.n)"
        if n.phase == "question", "question\(n.n)" != shown { sel = []; double = false; sent = false }
        if k != shown, n.phase == "reveal" { let g = n.players.first { $0.id == n.you }?.gain ?? 0; Host.fx(g > 0 ? .win : .lose) }
        shown = k; s = n; end = uptime() + n.left; poke()
    }
    private func forget() { feed?.close(); feed = nil; code = ""; token = ""; s = nil; shown = ""; offline = false; Store.set("hueknew", nil as String?); Store.remember("hueknew", nil); poke() }
    private func tick() {
        if playing, now() - heard > 35000 { connect() }
        guard let s, s.phase == "question", left <= 0, s.pick == nil, !sent, !sel.isEmpty else { return }
        lock()
    }
    public func toggle(_ c: String) { guard !sent, !locked else { return }; if sel.contains(c) { sel.remove(c) } else { sel.insert(c) }; Host.fx(.tick); poke() }
    public func lock() {
        guard !sent else { return }
        guard !sel.isEmpty else { return Host.toast("Tap at least one colour first") }
        sent = true; Host.fx(.lock)
        act("lock", ["colours": .arr(sel.map { .str($0) }), "double": .bool(double)]) { [weak self] ok in if !ok { self?.sent = false } }
    }
    public func act(_ type: String, _ more: [String: JSON] = [:], _ done: @escaping (Bool) -> Void = { _ in }) {
        var b = more; b["code"] = .str(code); b["token"] = .str(token); b["type"] = .str(type)
        Web.ask("/hueknew/api/act", b) { r in if case .failure(let e) = r { Host.toast(e.text); done(false) } else { done(true) } }
    }
    public func leave() { act("leave"); forget() }
    public func close() { feed?.close(); feed = nil; ticker = nil }
}
