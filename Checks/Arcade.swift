import Core
import Foundation

/// Reads screens saved from the shared game code and checks the app understands every one.
func arcadeChecks(_ dir: String) {
    func file(_ n: String) -> String { (try? String(contentsOfFile: dir + "/" + n, encoding: .utf8)) ?? "" }
    var bad = 0, n = 0, men: [String: Pieces] = [:], kinds: [String: Int] = [:]; func check(_ ok: Bool, _ why: String) { if !ok { bad += 1; if bad < 20 { print("BAD", why) } } }
    let about = (JSON(file("about.json"))?.arr ?? []).map { ArcInfo($0) }; check(about.count == 8, "games")
    for a in about { check(!a.title.isEmpty && !a.help.isEmpty && !a.opts.isEmpty && a.opts.allSatisfy { !$0.t.isEmpty && ($0.v.isEmpty ? !$0.n.isEmpty : $0.v.allSatisfy { !$0.1.isEmpty }) }, "about \(a.k)") }
    let art = JSON(file("art.json")) ?? .null
    for (k, v) in art["chess"].obj ?? [:] { check(Pen.read(v[0].str ?? "").count > 8, "drawing \(k)") }; for m in art["mark"].arr ?? [] { check(Pen.read(m.str ?? "").count > 3, "mark") }
    for line in file("snaps.txt").split(separator: "\n") {
        guard let j = JSON(String(line)) else { check(false, "not JSON"); continue }
        let s = ArcSnap(j), v = s.v; n += 1; kinds[s.k, default: 0] += 1
        check(about.contains { $0.k == s.k } && !s.kind.isEmpty, "game"); if s.kind == "net" { check(s.code.count == 4 && (!s.folks.isEmpty || !s.up), "table") }
        guard s.playing else { check(s.lobby, "neither playing nor waiting"); continue }
        check(s.seats.count > 0 && s.seats.indices.contains(s.side) && s.turn < s.seats.count, "seats \(s.k)"); for i in s.seats.indices { _ = s.extra(i); check((-2...5).contains(s.colour(i)), "colour"); check(!s.seats[i].name.isEmpty, "name") }
        if let e = s.end { check(!e.title.isEmpty && !e.main.isEmpty && s.turn == -1, "end \(s.k)") } else { check(s.turn >= 0 || s.t.count > 0, "turn") }
        switch s.k {
        case "chess":
            let b = Array(v["b"].str ?? ""), key = s.id + "\(s.side)"; check(b.count == 64, "chess board"); var p = men[key] ?? Pieces(); p.set(b, last: v["l"].arr?.compactMap(\.int) ?? []); men[key] = p
            check(p.all.count == b.filter { $0 != "." }.count && p.all.allSatisfy { b[$0.at] == $0.c } && Set(p.all.map(\.id)).count == p.all.count && Set(p.all.map(\.at)).count == p.all.count, "chess pieces"); check(s.mine == !(v["to"].obj ?? [:]).isEmpty || s.end != nil || s.turn == -1, "chess moves")
        case "four": check((v["b"].arr?.count ?? 0) == (v["c"].int ?? 0) * (v["r"].int ?? 0) && (v["c"].int ?? 0) > 6, "four")
        case "cards": let h = (v["hand"].arr ?? []).map { PlayCard($0) }; check(h.allSatisfy { (-1...3).contains($0.c) && !$0.name.contains("nil") } && Set(h.map(\.id)).count == h.count, "hand"); check((0...3).contains(v["c"].int ?? -1), "colour in play"); check(!s.mine || !s.cover.isEmpty || v["take"].bool == true || v["keep"].bool == true, "cards stuck")
        case "ludo", "snakes": let t = Token.list(v["T"]); check(!t.isEmpty && t.allSatisfy { $0.x > -1 && $0.x < 15.2 && $0.y > -1 && $0.y < 15.2 && $0.k > 0.5 } && Set(t.map(\.id)).count == t.count, "counters"); if v["path"].obj != nil { let w = Walk(v["path"]); check(w != nil && t.contains { $0.id == w!.id }, "walk") }
        case "darts": check((v["darts"].arr ?? []).allSatisfy { $0["x"].double != nil && !($0["s"].str ?? "").isEmpty } && v["left"].arr?.count == s.seats.count, "darts")
        case "carrom": check((v["p"].arr ?? []).allSatisfy { $0[0].int != nil && $0[3].double != nil } && v["x"].double != nil, "carrom")
        case "sea": check(v["mine"].str?.count == 100 && v["his"].str?.count == 100 && (v["S"].arr?.count ?? 0) > 4 && Ship.list(v["ships"]).allSatisfy { $0.n > 0 }, "sea")
        default: check(false, "unknown \(s.k)")
        }
    }
    var films = 0; for line in file("films.txt").split(separator: "\n") { films += 1; let f = JSON(String(line)).flatMap { Film($0) }; check(f != nil && f!.ev.allSatisfy { $0.0 >= 0 && $0.0 <= f!.frames.count + 1 } && f!.spot(0, 19) != nil, "film") }
    print("arcade: \(n) screens \(kinds.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")); \(films) films; \(bad) bad")
}
