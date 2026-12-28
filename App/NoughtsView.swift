import SwiftUI

struct ModeIcon: View {
    var m: Noughts.Mode
    var body: some View {
        ZStack {
            switch m {
            case .classic: Image(systemName: "number").foregroundStyle(Ink.dim); Mark(p: 0, weight: 0.2).frame(width: 11, height: 11)
            case .vanish: Circle().stroke(Ink.blue, style: StrokeStyle(lineWidth: 2.5, dash: [3, 4])).frame(width: 13, height: 13).offset(x: -6, y: -6).opacity(0.6); Circle().stroke(Ink.blue, lineWidth: 3).frame(width: 14, height: 14).offset(x: 6, y: 6)
            case .big: Circle().stroke(Ink.blue, lineWidth: 3).frame(width: 27, height: 27); Mark(p: 0, weight: 0.2).frame(width: 13, height: 13)
            case .nine: Image(systemName: "square.grid.3x3").foregroundStyle(Ink.dim); RoundedRectangle(cornerRadius: 2).stroke(Ink.purple, lineWidth: 2.5).frame(width: 10, height: 10)
            case .four: ForEach(0..<4, id: \.self) { i in Mark(p: 0, weight: 0.24).frame(width: 9, height: 9).offset(x: CGFloat(i) * 8 - 12, y: CGFloat(i) * 8 - 12) }
            case .back: Image(systemName: "arrow.uturn.backward").foregroundStyle(Ink.warn)
            }
        }.font(.system(size: 25, weight: .semibold)).frame(width: 34, height: 34).accessibilityHidden(true)
    }
}
struct NoughtsOptions: View {
    @Binding var o: NoughtsSet
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 9), GridItem(.flexible(), spacing: 9)], spacing: 9) {
                ForEach(Noughts.Mode.allCases, id: \.self) { m in
                    Button { o.m = m; Host.fx(.tick) } label: {
                        HStack(spacing: 9) { ModeIcon(m: m); Text(m.title).font(.soft(15, .semibold)).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading); Spacer(minLength: 0) }
                            .padding(10).frame(minHeight: 56).background(Ink.raise, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(o.m == m ? Ink.purple : .clear, lineWidth: 2.5)).contentShape(Rectangle())
                    }.buttonStyle(Press()).accessibilityAddTraits(o.m == m ? .isSelected : [])
                }
            }
            Text(o.m.says).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).fixedSize(horizontal: false, vertical: true)
        }
        Choice("Match length", [(1, "One game"), (3, "Best of 3"), (5, "Best of 5")], $o.best)
        Switch("Power cards", "Swap, block and double go, once each", $o.cards)
        Switch("Blitz", "Five seconds a move", $o.blitz)
    }
}
struct NoughtsSetup: View {
    var bot: Bool
    static var saved: NoughtsSet { get { NoughtsRules.settings(Store.json("nx_opt")) ?? NoughtsSet() } set { Store.set("nx_opt", NoughtsRules.json(newValue)) } }
    static var level: Noughts.Level { get { Store.string("nx_level").flatMap(Noughts.Level.init) ?? .medium } set { Store.set("nx_level", newValue.rawValue) } }
    @State private var o = NoughtsSetup.saved
    @State private var lv = NoughtsSetup.level
    @EnvironmentObject var router: Router
    var body: some View {
        let plain = !o.cards && (o.m == .classic || o.m == .back)
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                NoughtsOptions(o: $o)
                if bot { Choice("Bot level", Noughts.Level.allCases.map { ($0, $0 == .expert && plain ? "Unbeatable" : $0.rawValue.capitalized) }, $lv) }
                Button("Play") { NoughtsSetup.saved = o; NoughtsSetup.level = lv; router.go(.local(.noughts, bot)) }.pill(.go).padding(.top, 6)
            }.page().padding(.top, 12)
        }.midnight().navigationTitle(bot ? "Play the bot" : "Two on this phone").navigationBarTitleDisplayMode(.inline)
    }
}
struct LadderView: View {
    @EnvironmentObject var router: Router
    @State private var look = 0
    var body: some View {
        let next = Progress.next
        ScrollView {
            VStack(spacing: 16) {
                Text("\(Progress.total) of \(Rung.all.count * 3) stars. Get it first try for all three.").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 9), count: 5), spacing: 9) {
                    ForEach(Rung.all.indices, id: \.self) { i in
                        let open = i < next + 2 || Progress.stars(i) > 0
                        Button { router.go(.level(i)) } label: {
                            VStack(spacing: 6) { if open { Text("\(i + 1)").font(.soft(21, .bold)) } else { Image(systemName: "lock.fill").font(.system(size: 16)).frame(height: 25) }; Stars(n: Progress.stars(i), size: 9) }
                                .frame(maxWidth: .infinity, minHeight: 68).foregroundStyle(open ? Ink.text : Ink.dim).background(Ink.cell, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(i == next ? Ink.purple : .clear, lineWidth: 2.5)).contentShape(Rectangle())
                        }.buttonStyle(Press()).disabled(!open).opacity(open ? 1 : 0.6).accessibilityLabel("Challenge \(i + 1), \(open ? "\(Progress.stars(i)) stars" : "locked")")
                    }
                }.id(look)
            }.page().padding(.top, 8)
        }.midnight().navigationTitle("Challenges").navigationBarTitleDisplayMode(.inline).onAppear { look += 1 }
    }
}

struct NoughtsLocal: View {
    var kind: NoughtsPlay.Kind
    @StateObject private var box: Held
    @EnvironmentObject var router: Router
    final class Held: ObservableObject { let play: NoughtsPlay; init(_ k: NoughtsPlay.Kind) { play = NoughtsPlay(k, NoughtsSetup.saved, NoughtsSetup.level) } }
    init(kind: NoughtsPlay.Kind) { self.kind = kind; _box = StateObject(wrappedValue: Held(kind)) }
    var body: some View {
        NoughtsBoard(play: box.play).gameBar(box.play.title, .noughts) { box.play.close(); router.back() }
            .onAppear {
                box.play.change = { [weak router] in router?.back() }
                box.play.open = { [weak router] k in if case .level(let i) = k { router?.again(.level(i)) } }
            }.onDisappear { box.play.close() }
    }
}
extension Router {
    /// Opens the same kind of screen afresh.
    func again(_ r: Route) { back(); DispatchQueue.main.async { var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { self.go(r) } } }
}
final class NoughtsTable: ObservableObject {
    let room: DuelRoom<NoughtsRules>, play: NoughtsPlay
    init(_ code: String, _ fresh: Bool) { room = DuelRoom(code: code, fresh: fresh, opt: NoughtsSetup.saved); play = NoughtsPlay(room: room) }
    func close() { play.close(); room.close() }
}
struct NoughtsTableView: View {
    @StateObject private var t: NoughtsTable
    init(code: String, fresh: Bool) { _t = StateObject(wrappedValue: NoughtsTable(code, fresh)) }
    var body: some View { NoughtsAtTable(t: t, room: t.room) }
}
private struct NoughtsAtTable: View {
    let t: NoughtsTable
    @ObservedObject var room: DuelRoom<NoughtsRules>
    @EnvironmentObject var router: Router
    var body: some View {
        Group {
            if room.inLobby || room.m == nil {
                LobbyView(room: room, share: "Play me at noughts and crosses.", says: room.settings.says) { NoughtsOptions(o: Binding(get: { room.settings }, set: { NoughtsSetup.saved = $0; room.set($0) })) }
            } else { NoughtsBoard(play: t.play) }
        }
        .gameBar(room.inLobby || room.m == nil ? "Table \(room.code)" : room.m!.s.m.title, .noughts, ask: room.m != nil && room.m?.over == nil && room.seat != nil ? "The other player waits 25 seconds, then wins." : nil) { room.leave(); t.play.close(); router.back() }
        .onAppear { room.onRefused = { why in Host.toast(why); router.back() } }
        .onChange(of: room.folks.count) { _ in t.play.refreshEnd() }
        .onDisappear { t.close() }
    }
}

struct NoughtsBoard: View {
    @ObservedObject var play: NoughtsPlay
    var body: some View {
        VStack(spacing: 11) {
            if let r = play.rung { Text("\(Text(play.g.m.title + ": ").foregroundColor(Ink.dim))\(r.goal)").font(.system(.headline, design: .rounded)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 9) { card(0); card(1) }
            SayLine(line: play.line)
            if play.set.blitz { TimeBar(due: play.due, total: 5, running: play.g.w == nil && play.end == nil) }
            Group { if play.g.m == .nine { nine } else { grid(0, play.g.m == .four ? 5 : 3, gap: play.g.m == .four ? 6 : 9) } }.aspectRatio(1, contentMode: .fit)
            low
            Spacer(minLength: 0)
        }.padding(.horizontal, 14).padding(.top, 4).frame(maxWidth: 560).frame(maxWidth: .infinity, maxHeight: .infinity).animation(.spring(response: 0.35, dampingFraction: 0.85), value: play.end != nil)
    }
    private func card(_ p: Int) -> some View {
        SideCard(name: play.names[p], note: "", score: play.set.best > 1 ? play.sc[p] : nil, on: play.g.w == nil && play.end == nil && play.g.t == p, off: play.away(p), tint: Ink.side(p)) { Mark(p: p).padding(3) }
    }
    private func grid(_ from: Int, _ n: Int, gap: CGFloat) -> some View {
        VStack(spacing: gap) { ForEach(0..<n, id: \.self) { y in HStack(spacing: gap) { ForEach(0..<n, id: \.self) { x in Square(play: play, i: from + y * n + x, n: n, nine: play.g.m == .nine) } } } }
    }
    private var nine: some View {
        VStack(spacing: 7) { ForEach(0..<3, id: \.self) { y in HStack(spacing: 7) { ForEach(0..<3, id: \.self) { x in nest(y * 3 + x) } } } }
    }
    private func nest(_ k: Int) -> some View {
        let g = play.g, won = g.W[k], lit = g.w == nil && won < 0 && (g.f < 0 || g.f == k), hit = g.line?.contains(k) ?? false
        return ZStack {
            grid(k * 9, 3, gap: 3).padding(5).opacity(won >= 0 ? 0.22 : 1)
            if won == 0 || won == 1 { Mark(p: won, weight: 0.14).padding(12).transition(.scale(scale: 0.4).combined(with: .opacity)) }
        }
        .background(hit ? Ink.warn.opacity(0.25) : Ink.cell, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(hit ? Ink.warn : lit ? Ink.go : .clear, lineWidth: 2.5)).animation(.easeOut(duration: 0.2), value: lit)
    }
    @ViewBuilder private var low: some View {
        if let e = play.end { EndPanel(end: e) } else if !play.watching {
            let g = play.g, t = play.hand
            if g.m == .big {
                let chosen = g.h[t][play.big] > 0 ? play.big : (0..<3).first { g.h[t][$0] > 0 } ?? 0
                HStack(spacing: 9) {
                    ForEach(0..<3, id: \.self) { s in
                        Button { play.big = s; Host.fx(.tick) } label: {
                            HStack(spacing: 9) { Mark(p: t, weight: [0.24, 0.19, 0.15][s]).frame(width: [16, 25, 36][s], height: [16, 25, 36][s]); Text("x\(g.h[t][s])").font(.soft(16, .semibold)).foregroundStyle(Ink.text) }
                                .frame(maxWidth: .infinity, minHeight: 58).background(Ink.cell, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(chosen == s ? Ink.side(t) : .clear, lineWidth: 2.5)).contentShape(Rectangle())
                        }.buttonStyle(Press()).disabled(g.h[t][s] == 0).opacity(g.h[t][s] == 0 ? 0.4 : 1).accessibilityLabel("\(["Small", "Medium", "Large"][s]), \(g.h[t][s]) left").accessibilityAddTraits(chosen == s ? .isSelected : [])
                    }
                }
            }
            if let c = g.c {
                HStack(spacing: 9) {
                    ForEach(NoughtsPlay.Card.allCases, id: \.self) { k in
                        Button(k.title) { play.use(k) }.pill(play.arm == k ? .go : .plain, height: 48).disabled(c[t][k.rawValue] == 0)
                    }
                }
            }
        }
    }
}
private struct Square: View {
    @ObservedObject var play: NoughtsPlay
    var i: Int, n: Int, nine: Bool
    var body: some View {
        let g = play.g, o = g.own(i), s = g.m == .big && o > 0 ? g.size(i) : 2, blocked = g.blocked == i, hit = !nine && (g.line?.contains(i) ?? false), can = play.canUse(i), banned = o == 0 && play.ban.contains(i)
        let r: CGFloat = nine ? 5 : n == 5 ? 10 : 18
        Button { withAnimation(.spring(response: 0.25, dampingFraction: 0.65)) { play.tap(i) } } label: {
            ZStack {
                RoundedRectangle(cornerRadius: r, style: .continuous).fill(hit ? Ink.warn.opacity(0.28) : nine ? Ink.raise : Ink.cell)
                if blocked { Image(systemName: "lock.fill").font(.system(size: nine ? 11 : 26, weight: .semibold)).foregroundStyle(Ink.warn) } else if banned { Image(systemName: "nosign").font(.system(size: 28)).foregroundStyle(Ink.line) } else if o > 0 {
                    GeometryReader { b in let k: CGFloat = g.m == .big ? [0.34, 0.56, 0.84][s] : 0.72; Mark(p: o - 1, weight: g.m == .big ? [0.22, 0.17, 0.13][s] : 0.16).frame(width: b.size.width * k, height: b.size.height * k).position(x: b.size.width / 2, y: b.size.height / 2) }
                        .opacity(play.fading == i ? 0.35 : 1).id("\(i)-\(o)-\(s)").transition(.scale(scale: 0.3).combined(with: .opacity))
                }
                if can || play.from == i { RoundedRectangle(cornerRadius: r, style: .continuous).strokeBorder(play.from == i ? Ink.text : Ink.warn, lineWidth: 2.5) }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).aspectRatio(1, contentMode: .fit)
        .accessibilityLabel("\(nine ? "Board \(i / 9 + 1), " : "")row \((nine ? i % 9 : i) / n + 1) column \((nine ? i % 9 : i) % n + 1), \(blocked ? "blocked" : o == 1 ? "cross" : o == 2 ? "nought" : "empty")")
    }
}
