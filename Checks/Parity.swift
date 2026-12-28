import Core
import Foundation

func parity(_ file: String) {
    let lines = try! String(contentsOfFile: file, encoding: .utf8).split(separator: "\n")
    var seen: [String: Int] = [:], bad = 0
    func fail(_ why: String, _ l: Substring) { bad += 1; if bad < 6 { print("DIFF", why, l.prefix(700)) } }
    for l in lines {
        let j = JSON(String(l))!, k = j["k"].str!; seen[k, default: 0] += 1
        if j["g"] != JSON(j["g"].text) { fail("json", l) }
        switch k {
        case "c":
            guard let g = Checkers(j["g"]) else { fail("read", l); continue }
            let m = g.moves() + (g.canStop ? [.stop] : [])
            if m.map({ [$0.a, $0.z, $0.cap] }) != j["l"].arr!.map({ $0.ints(-1...99)! }) { fail("moves", l); continue }
            if g.json != j["g"] || g.play(m[j["i"].int!]).json != j["z"] { fail("play", l) }
        case "n":
            guard let g = Noughts(j["g"]) else { fail("read", l); continue }
            let m = g.puts() + g.cardMoves()
            let t = m.map { v -> [Int] in switch v { case .put(let i, let s): return [0, i, s]; case .swap(let a, let b): return [1, a, b]; case .block(let i): return [2, i, 0]; case .double: return [3, 0, 0] } }
            if t != j["l"].arr!.map({ $0.ints(0...99)! }) { fail("moves", l); continue }
            if !m.allSatisfy(g.legal) { fail("legal", l) }
            if g.json != j["g"] || g.play(m[j["i"].int!]).json != j["z"] { fail("play", l) }
        default:
            if Noughts.puzzle(Noughts.Mode(rawValue: j["m"].str!)!, j["n"].int!, j["s"].int!)?.json != j["g"] { fail("puzzle", l) }
        }
    }
    print("parity", seen, "differences", bad)
}
func bots() {
    for (a, b) in [(Checkers.Level.medium, Checkers.Level.easy), (.hard, .medium)] {
        var s = [0, 0, 0]
        for k in 0..<12 { var g = Checkers(starter: k % 2); while g.w == nil { g = g.play(g.bot(g.t == k / 2 % 2 ? a : b)) }; s[g.w == 2 ? 2 : g.w == k / 2 % 2 ? 0 : 1] += 1 }
        print("checkers", a, "v", b, s)
    }
    for m in Noughts.Mode.allCases {
        var s = [0, 0, 0]
        for k in 0..<10 { var g = Noughts(m, starter: k % 2, cards: k > 6); while g.w == nil { g = g.play(g.bot(g.t == 0 ? .hard : .easy)) }; s[g.w!] += 1 }
        print("noughts", m, "hard v easy", s)
    }
    let t = Date(); _ = Checkers().bot(.expert); print("expert took", Date().timeIntervalSince(t))
}
