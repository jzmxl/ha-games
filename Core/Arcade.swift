import Foundation

/// What the shared game code says about each game, for the menus.
public struct ArcInfo {
    public struct Opt { public var k = "", t = "", n = "", v: [(Int, String)] = [], d = JSON.null }
    public var k = "", title = "", note = "", seats = (2, 2), solo = false, hidden = false, levels: [(String, String)] = [], opts: [Opt] = [], help: [(String, String)] = [], board = JSON.null
    public init() {}
    public init(_ j: JSON) {
        k = j["k"].str ?? ""; title = j["title"].str ?? ""; note = j["note"].str ?? ""; seats = (j["seats"][0].int ?? 2, j["seats"][1].int ?? 2); solo = j["solo"].bool ?? false; hidden = j["hidden"].bool ?? false
        levels = (j["levels"].arr ?? []).map { ($0[0].str ?? "", $0[1].str ?? "") }; help = (j["help"].arr ?? []).map { ($0[0].str ?? "", $0[1].str ?? "") }; board = j["board"]
        opts = (j["opts"].arr ?? []).map { o in Opt(k: o["k"].str ?? "", t: o["t"].str ?? "", n: o["n"].str ?? "", v: (o["v"].arr ?? []).map { ($0[0].int ?? 0, $0[1].str ?? $0[1].int.map { "\($0)" } ?? "") }, d: o["d"]) }
    }
}

/// Everything on screen at one moment.
public struct ArcSnap {
    public struct Seat: Equatable { public var name = "", bot = false, off = false, sc = -1 }
    public struct Folk: Equatable { public var name = "", note = "" }
    public struct Ending: Equatable { public var title = "", sub = "", main = "", can = true, won = false }
    public var k = "", title = "", kind = "", code = "", up = false, notice = "", refused = "", lobby = false, invite = ""
    public var folks: [Folk] = [], host = false, hostName = "", o = JSON.null, bots = 0, lv = "", maxBots = 0, more = false, ready = false, says = ""
    public var id = "", m = 0, fresh = false, side = 0, actor = 0, mine = false, watching = false, warn = false, t = "", said = "", end: Ending?, turn = -1, setting = false
    public var seats: [Seat] = [], ask = "", askYes = "", undo = false, draw = false, quit = false, cover = "", timer = 0, clock: [Double] = [], due = 0.0, since = 0.0, v = JSON.null
    public var playing: Bool { !id.isEmpty }
    public init() {}
    public init(_ j: JSON) {
        func s(_ k: String) -> String { j[k].str ?? "" }; func b(_ k: String) -> Bool { j[k].bool ?? false }; func i(_ k: String, _ d: Int = 0) -> Int { j[k].int ?? d }
        k = s("k"); title = s("title"); kind = s("kind"); code = s("code"); up = b("up"); notice = s("notice"); refused = s("refused"); lobby = b("lobby"); invite = s("invite")
        folks = (j["folks"].arr ?? []).map { Folk(name: $0["name"].str ?? "", note: $0["note"].str ?? "") }; host = b("host"); hostName = s("hostName"); o = j["o"]; bots = i("bots"); lv = s("lv"); maxBots = i("maxBots"); more = b("more"); ready = b("ready"); says = s("says")
        id = s("id"); m = i("m"); fresh = b("fresh"); side = i("side"); actor = i("actor"); mine = b("mine"); watching = b("watching"); warn = b("warn"); t = s("t"); said = s("said"); turn = i("turn", -1); setting = b("setting")
        let e = j["end"]; if e.obj != nil { end = Ending(title: e["title"].str ?? "", sub: e["sub"].str ?? "", main: e["main"].str ?? "", can: e["can"].bool ?? true, won: e["won"].bool ?? false) }
        seats = (j["seats"].arr ?? []).map { Seat(name: $0["name"].str ?? "", bot: $0["bot"].bool ?? false, off: $0["off"].bool ?? false, sc: $0["sc"].int ?? -1) }
        ask = s("ask"); askYes = s("askYes"); undo = b("undo"); draw = b("draw"); quit = b("quit"); cover = s("cover"); timer = i("timer"); clock = (j["clock"].arr ?? []).compactMap(\.double); due = j["due"].double ?? 0; since = j["since"].double ?? 0; v = j["v"]
    }
    /// The words beside a player's name.
    public func extra(_ i: Int) -> String {
        func n(_ v: Int, _ w: String) -> String { "\(v) \(w)\(v == 1 ? "" : "s")" }
        switch k {
        case "darts": let l = v["left"][i].int ?? 0; return v["clock"].bool == true ? (l > 20 ? "on bull" : "on \(l)") : "\(l)"
        case "cards": return n(v["left"][i].int ?? 0, "card")
        case "ludo": return "\(v["home"][i].int ?? 0) of \(v["tok"].int ?? 4) home"
        case "snakes": let p = v["T"][i]["n"].int ?? 0; return p > 0 ? "on \(p)" : "start"
        case "carrom": return v["pts"].bool == true ? "\(v["pt"][i].int ?? 0) points" : "\(v["left"][i].int ?? 0) left\(v["q"].int == i ? ", has queen" : "")"
        case "sea": return n(v["left"][i == side ? 0 : 1].int ?? 0, "ship") + " left"
        default: return ""
        }
    }
    /// Which of the six colours a player has, or -1 for white and -2 for black.
    public func colour(_ i: Int) -> Int { k == "chess" || k == "carrom" ? (i == 0 ? -1 : -2) : v["col"][i].int ?? i % 6 }
}

/// Chess pieces that keep their identity from move to move, so they can glide.
public struct Pieces {
    public struct One: Identifiable, Equatable { public let id: Int; public var c: Character, at: Int }
    public private(set) var all: [One] = []
    private var next = 0
    public init() {}
    public mutating func set(_ b: [Character], last: [Int]) {
        var free = all, out: [One] = [], todo: [Int] = []
        for i in b.indices where b[i] != "." { if let k = free.firstIndex(where: { $0.at == i && $0.c == b[i] }) { out.append(free.remove(at: k)) } else { todo.append(i) } }
        for i in todo {
            var k: Int? = last.count > 1 && last[1] == i ? free.firstIndex { $0.at == last[0] } : nil
            if k == nil { k = free.firstIndex { $0.c == b[i] } }
            if let k { var p = free.remove(at: k); p.at = i; p.c = b[i]; out.append(p) } else { next += 1; out.append(One(id: next, c: b[i], at: i)) }
        }
        all = out.sorted { $0.id < $1.id }
    }
}

/// A counter on the ludo or snakes board.
public struct Token: Identifiable, Equatable {
    public var id = 0, c = 0, i = 0, x = 0.0, y = 0.0, k = 1.0, can = false
    public static func list(_ j: JSON) -> [Token] { (j.arr ?? []).map { Token(id: $0["id"].int ?? 0, c: $0["c"].int ?? 0, i: $0["i"].int ?? 0, x: $0["x"].double ?? 0, y: $0["y"].double ?? 0, k: $0["k"].double ?? 1, can: $0["can"].bool ?? false) } }
}
/// The squares a counter passes through on its way.
public struct Walk {
    public var id = 0, steps: [(Double, Double)] = [], slide = false, back = -1
    public init?(_ j: JSON) { guard let id = j["id"].int, let p = j["p"].arr, !p.isEmpty else { return nil }; self.id = id; steps = p.map { ($0[0].double ?? 0, $0[1].double ?? 0) }; slide = j["slide"].bool ?? false; back = j["back"].int ?? -1 }
}

public struct PlayCard: Identifiable, Equatable {
    public var id = 0, c = 0, f = 0, i = 0, ok = false
    public init(_ j: JSON) { c = j["c"].int ?? -1; f = j["f"].int ?? 0; i = j["i"].int ?? 0; id = i; ok = j["ok"].bool ?? false }
    public static let colours = ["Purple", "Blue", "Green", "Yellow"]
    public var name: String { f == 52 ? "Wild" : f == 53 ? "Wild take four" : "\(c >= 0 && c < 4 ? PlayCard.colours[c] : "") \([10: "skip", 11: "turn round", 12: "take two"][f] ?? "\(f)")" }
}
public struct Ship: Equatable {
    public var p = 0, d = false, n = 1, dead = false
    public static func list(_ j: JSON) -> [Ship] { (j.arr ?? []).map { Ship(p: $0["p"].int ?? 0, d: $0["d"].int == 1, n: $0["n"].int ?? 1, dead: $0["dead"].bool ?? false) } }
}
/// A carrom shot, ready to play back at sixty pictures a second.
public struct Film {
    public var frames: [[Double]] = [], ev: [(Int, Int, Double)] = []
    public init?(_ j: JSON) {
        guard let f = j["frames"].arr, !f.isEmpty else { return nil }
        frames = f.map { ($0.arr ?? []).map { $0.double ?? 9999 } }; ev = (j["ev"].arr ?? []).map { ($0[0].int ?? 0, $0[1].int ?? 0, $0[2].double ?? 0) }
        guard frames.allSatisfy({ $0.count == 40 }) else { return nil }
    }
    public func at(_ seconds: Double) -> Int { max(0, min(frames.count - 1, Int(max(0, min(60, seconds)) * 60))) }
    public func spot(_ frame: Int, _ i: Int) -> (Double, Double)? { let r = frames[frame]; return r[i * 2] == 9999 ? nil : (r[i * 2] / 10, r[i * 2 + 1] / 10) }
}
/// Reads the drawings, which only use M, L, C and Z.
public enum Pen { case move(Double, Double), line(Double, Double), curve(Double, Double, Double, Double, Double, Double), close
    public static func read(_ s: String) -> [Pen] {
        var out: [Pen] = [], cmd: Character = " ", nums: [Double] = []
        func flush() {
            switch cmd {
            case "M": if nums.count >= 2 { out.append(.move(nums[0], nums[1])) }
            case "L": if nums.count >= 2 { out.append(.line(nums[0], nums[1])) }
            case "C": if nums.count >= 6 { out.append(.curve(nums[0], nums[1], nums[2], nums[3], nums[4], nums[5])) }
            case "Z": out.append(.close)
            default: break
            }
            nums = []
        }
        var word = ""
        for ch in s + " " {
            if ch.isLetter { if let v = Double(word) { nums.append(v) }; word = ""; flush(); cmd = ch } else if ch == " " { if let v = Double(word) { nums.append(v) }; word = "" } else { word.append(ch) }
        }
        flush(); return out
    }
}
extension JSON: ExpressibleByIntegerLiteral, ExpressibleByArrayLiteral {
    public init(integerLiteral v: Int) { self = .int(v) }
    public init(arrayLiteral a: JSON...) { self = .arr(a) }
}
extension JSON: ExpressibleByStringLiteral { public init(stringLiteral s: String) { self = .str(s) } }
extension JSON: ExpressibleByDictionaryLiteral { public init(dictionaryLiteral a: (String, JSON)...) { self = .obj(Dictionary(a, uniquingKeysWith: { _, b in b })) } }
