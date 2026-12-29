import SwiftUI

extension Game {
    static let arcade: [Game] = [.chess, .four, .cards, .ludo, .snakes, .darts, .carrom, .sea]
    var isArcade: Bool { Game.arcade.contains(self) }
    var info: ArcInfo { Engine.about[rawValue] ?? ArcInfo() }
    /// More than two can play.
    var many: Bool { info.seats.1 > 2 }
}
/// The colours for up to six players: a fill and a darker edge.
enum Six {
    /// White and black, as the look makes them.
    private static func man(_ k: String) -> Color { ["midnight": k == "white" ? Color(0xF6F3FF) : Color(0x8F8AC8), "wood": k == "white" ? Color(0xEEDCB8) : Color(0x8A5A3A), "neon": k == "white" ? Color(0x38D8FF) : Color(0xFF3FAE)][Skin.name] ?? .white }
    static var fill: [Color] { Skin.now.six }
    static let edge = [Color(0x6A48D6), Color(0x2187BE), Color(0x26946A), Color(0xB9811B), Color(0xB4446F), Color(0xBC5A26)]
    static func of(_ c: Int) -> Color { c == -1 ? man("white") : c == -2 ? man("black") : fill[((c % 6) + 6) % 6] }
}

/// The front page of one of the newer games.
struct ArcadeMenu: View {
    var game: Game
    @EnvironmentObject var router: Router
    var body: some View {
        let i = game.info
        VStack(spacing: 11) {
            Button { router.go(.online(game)) } label: { MenuRow(icon: "globe", title: "Play online", note: "Send a link, no login needed", main: true) }.buttonStyle(Press())
            Button { router.go(.arcSetup(game, "bot")) } label: { MenuRow(icon: "cpu", title: i.levels.isEmpty ? "Play the computer" : "Play the bot", note: game.many ? "Up to \(i.seats.1 - 1) of them" : i.levels.map(\.1).joined(separator: ", ")) }.buttonStyle(Press())
            Button { router.go(.arcSetup(game, "two")) } label: { MenuRow(icon: "person.2.fill", title: game.many ? "Pass the phone" : "Two on this phone", note: i.hidden ? "Hides your \(game == .sea ? "ships" : "cards") between goes" : "Take turns on one screen") }.buttonStyle(Press())
            if i.solo { Button { router.go(.arcSetup(game, "solo")) } label: { MenuRow(icon: "person.fill", title: "Practise", note: "On your own, no pressure") }.buttonStyle(Press()) }
        }
    }
}
/// A game's settings, drawn from the list the shared code gives.
struct ArcadeOptions: View {
    var game: Game, o: JSON, set: (JSON) -> Void
    var body: some View {
        ForEach(game.info.opts, id: \.k) { x in
            if x.v.isEmpty { Switch(x.t, x.n, Binding(get: { o[x.k].bool ?? false }, set: { set(o.with(x.k, .bool($0))) })) } else { Choice(x.t, x.v, Binding(get: { o[x.k].int ?? 0 }, set: { set(o.with(x.k, .int($0))) })) }
        }
    }
}
struct ArcadeSetup: View {
    var game: Game, kind: String
    @EnvironmentObject var router: Router
    @State private var o: JSON
    @State private var level: String
    @State private var n: Int
    init(game: Game, kind: String) {
        self.game = game; self.kind = kind; let i = game.info, l = Store.string("arc_l_\(game.rawValue)") ?? "medium", c = Store.json("arc_n_\(game.rawValue)").int ?? 2
        _o = State(initialValue: Engine.saved(game.rawValue)); _level = State(initialValue: i.levels.contains { $0.0 == l } ? l : i.levels.first?.0 ?? ""); _n = State(initialValue: min(max(2, c), i.seats.1))
    }
    var body: some View {
        let i = game.info
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                if kind == "bot", !i.levels.isEmpty { Choice("Bot level", i.levels, $level) }
                if kind != "solo", game.many { Choice(kind == "bot" ? "Players, including you" : "Players", (2...i.seats.1).map { ($0, "\($0)") }, $n) }
                ArcadeOptions(game: game, o: o) { o = Engine.options(game.rawValue, $0) }
                Button("Play") { Engine.save(game.rawValue, o); Store.set("arc_l_\(game.rawValue)", level); Store.set("arc_n_\(game.rawValue)", JSON.int(n)); router.go(.arcPlay(game, kind)) }.pill(.go).padding(.top, 8)
            }.page().padding(.top, 12)
        }.midnight().navigationTitle(kind == "solo" ? "Practise" : kind == "bot" ? (i.levels.isEmpty ? "Play the computer" : "Play the bot") : game.many ? "Pass the phone" : "Two on this phone").navigationBarTitleDisplayMode(.inline)
    }
}

/// A game, from the lobby to the end.
struct ArcadeView: View {
    @StateObject private var play: ArcadePlay
    @EnvironmentObject var router: Router
    @State private var giveUp = false
    init(game: Game, kind: String) {
        let k = game.rawValue
        _play = StateObject(wrappedValue: ArcadePlay(game, .init(kind: kind, level: Store.string("arc_l_\(k)") ?? "medium", n: game.many ? Store.json("arc_n_\(k)").int ?? 2 : 2)))
    }
    init(game: Game, code: String, fresh: Bool) { _play = StateObject(wrappedValue: ArcadePlay(game, .init(kind: "net", code: code, fresh: fresh))) }
    private var s: ArcSnap { play.s }
    var body: some View {
        ZStack {
            if s.lobby || !s.playing { ArcadeLobby(play: play) } else { table }
            if !s.cover.isEmpty { cover }
        }
        .gameBar(s.lobby ? "Table \(s.code)" : play.game.title, play.game, ask: warning) { play.leave(); router.back() }
        .onAppear { play.refused = { [weak router] why in Host.toast(why); router?.back() } }
        .onDisappear { play.close() }
        .confirmationDialog("Give up this game?", isPresented: $giveUp, titleVisibility: .visible) { Button("Give up", role: .destructive) { play.act("quit") } }
    }
    private var warning: String? {
        guard s.kind == "net", s.playing, !s.lobby, s.end == nil, !s.watching else { return nil }
        return s.seats.count > 2 ? "A bot will play for you." : "The other player waits a minute, then wins."
    }
    private var cover: some View {
        VStack(spacing: 14) {
            Text("Pass the phone to \(s.cover)").font(.system(.title, design: .rounded).weight(.bold)).multilineTextAlignment(.center)
            Text("No peeking.").font(.system(.body, design: .rounded)).foregroundStyle(Ink.dim)
            Button("Ready") { play.act("uncover") }.pill(.go).frame(maxWidth: 300).padding(.top, 10)
        }.padding(30).frame(maxWidth: .infinity, maxHeight: .infinity).background(Ink.back.ignoresSafeArea())
    }
    private var table: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)
            if s.seats.count == 2 { SeatCard(s: s, i: 1 - s.side) } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 7), count: s.seats.count > 4 ? 3 : max(1, min(2, s.seats.count))), spacing: 7) { ForEach(s.seats.indices, id: \.self) { SeatCard(s: s, i: $0, small: true) } }
            }
            VStack(spacing: 0) {
                SayLine(line: (s.t, s.warn))
                Text(s.said.isEmpty ? " " : s.said).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).lineLimit(1).minimumScaleFactor(0.7)
            }
            if s.timer > 0 { TimeBar(due: play.due, total: Double(s.timer), running: s.turn >= 0 && s.cover.isEmpty) }
            Group {
                switch play.game {
                case .chess: ChessBoard(play: play)
                case .four: FourBoard(play: play)
                case .cards: CardTable(play: play)
                case .ludo, .snakes: DiceBoard(play: play)
                case .darts: DartBoard(play: play)
                case .carrom: CarromBoard(play: play)
                default: SeaBoard(play: play)
                }
            }.layoutPriority(1)
            if s.seats.count == 2 { SeatCard(s: s, i: s.side) }
            low
            Spacer(minLength: 0)
        }.frame(maxWidth: 560).frame(maxWidth: .infinity).padding(.horizontal, 14).padding(.bottom, 6).animation(.easeOut(duration: 0.2), value: s.end)
    }
    @ViewBuilder private var low: some View {
        if let e = s.end {
            EndPanel(end: End(title: e.title, sub: e.sub, main: .init(title: e.main) { if e.can { play.act("again") } else { play.act("toLobby") } }, other: .init(title: s.kind == "net" ? "Change game" : "Change options") { if s.kind == "net" { play.act("toLobby") } else { play.close(); router.back() } }))
        } else if !s.ask.isEmpty {
            VStack(spacing: 11) {
                Text(s.ask).font(.system(.headline, design: .rounded)).multilineTextAlignment(.center)
                HStack(spacing: 9) { Button("No") { play.act("answer", [.bool(false)]) }.pill(); Button(s.askYes) { play.act("answer", [.bool(true)]) }.pill(.go) }
            }.panel()
        } else if s.undo || s.draw || (s.quit && !s.setting) {
            HStack(spacing: 9) {
                if s.undo { Button("Take back") { play.act("undo") }.pill(height: 44) }
                if s.draw { Button("Offer draw") { play.act("offer") }.pill(height: 44) }
                if s.quit, !s.setting { Button("Give up") { giveUp = true }.pill(.danger, height: 44) }
            }
        }
    }
}
/// A player, with whatever their game counts.
struct SeatCard: View {
    var s: ArcSnap, i: Int, small = false
    var body: some View {
        if s.seats.indices.contains(i) {
            let p = s.seats[i], tint = Six.of(s.colour(i)), on = s.turn == i
            HStack(spacing: 9) {
                Circle().fill(tint).frame(width: 13, height: 13)
                Text(p.name).font(.system(small ? .subheadline : .body, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.75)
                Spacer(minLength: 2)
                if s.k == "chess" { lost }
                let x = s.extra(i); if !x.isEmpty { Text(x).font(.system(small ? .caption : .subheadline, design: .rounded)).foregroundStyle(Ink.dim).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7) }
                if s.clock.indices.contains(i) { clock(on) }
                if p.sc >= 0 { Text("\(p.sc)").font(.soft(small ? 16 : 20, .bold)).monospacedDigit() }
            }
            .padding(.horizontal, small ? 10 : 13).frame(minHeight: small ? 34 : 42).background(Ink.cell, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(on ? tint : .clear, lineWidth: 2)).opacity(p.off ? 0.5 : 1).animation(.easeOut(duration: 0.2), value: on).accessibilityElement(children: .combine)
        }
    }
    /// The pieces this player has taken.
    private var lost: some View {
        let l = Array(s.v["lost"][1 - i].str ?? "")
        return HStack(spacing: -4) { ForEach(l.indices, id: \.self) { ChessMan(c: l[$0]).frame(width: 15, height: 15) } }.accessibilityHidden(true)
    }
    private func clock(_ on: Bool) -> some View {
        TimelineView(.periodic(from: .now, by: on ? 0.25 : 60)) { _ in
            let ms = s.clock[i] - (on && s.m > 1 ? Double(now()) - s.since : 0), t = max(0, Int((ms / 1000).rounded(.up)))
            Text("\(t / 60):\(t % 60 < 10 ? "0" : "")\(t % 60)").font(.soft(17, .bold)).monospacedDigit().foregroundStyle(on && t < 20 ? Ink.warn : Ink.text)
        }
    }
}

struct ArcadeLobby: View {
    @ObservedObject var play: ArcadePlay
    var body: some View {
        let s = play.s, i = play.game.info, link = Host.link("/play/\(play.k)#\(s.code)")
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 0) {
                    ForEach(s.folks.indices, id: \.self) { n in
                        if n > 0 { Divider().overlay(Ink.line) }
                        HStack { Text(s.folks[n].name).font(.system(.body, design: .rounded).weight(.semibold)); Spacer(); Text(s.folks[n].note).foregroundStyle(Ink.dim) }.padding(.vertical, 13)
                    }
                    if s.folks.isEmpty { HStack(spacing: 10) { ProgressView(); Text("Connecting…").foregroundStyle(Ink.dim) }.frame(maxWidth: .infinity).padding(.vertical, 13) }
                }.padding(.horizontal, 15).background(Ink.cell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                if s.folks.count < 2 || !s.up { Text(s.up ? "Send the link. They tap it, type a name and they're in." : "Connecting…").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center) }
                ShareLink(item: link, message: Text("\(s.invite) Table \(s.code)")) { Label("Share link", systemImage: "square.and.arrow.up") }.pill(s.folks.count < 2 ? .go : .plain)
                if s.host {
                    VStack(alignment: .leading, spacing: 15) {
                        ArcadeOptions(game: play.game, o: s.o) { play.set($0) }
                        if s.maxBots > 0 {
                            Choice("Computer players", (0...s.maxBots).map { ($0, $0 == 0 ? "None" : "\($0)") }, Binding(get: { s.bots }, set: { play.set(s.o, bots: $0) }))
                            if s.bots > 0, !i.levels.isEmpty { Choice("Their level", i.levels, Binding(get: { s.lv }, set: { play.set(s.o, level: $0) })) }
                        }
                    }.panel(16)
                } else { Text("\(s.hostName.isEmpty ? "The host" : s.hostName) picks the game: \(s.says.isEmpty ? "the usual rules" : s.says).").font(.system(.body, design: .rounded)).multilineTextAlignment(.center).panel() }
                if s.ready { Button(s.more ? "Next match" : "Start") { play.act("start") }.pill(.go).disabled(!s.up) }
            }.page().padding(.top, 8)
        }
    }
}
