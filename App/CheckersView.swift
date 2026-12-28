import SwiftUI

struct CheckersOptions: View {
    @Binding var o: CheckersSet
    var body: some View {
        Choice("Board", [(8, "Full, 8 by 8"), (6, "Quick, 6 by 6")], $o.size)
        Choice("Match length", [(1, "One game"), (3, "Best of 3"), (5, "Best of 5")], $o.best)
        Choice("Time for each move", [(0, "No limit"), (30, "30 sec"), (60, "60 sec")], $o.timer)
        Switch("Must jump", "You have to jump when you can", $o.must)
        Switch("Flying kings", "Kings move any distance in a line", $o.fly)
    }
}
struct CheckersSetup: View {
    var bot: Bool
    static var saved: CheckersSet { get { CheckersRules.settings(Store.json("ck_opt")) ?? CheckersSet() } set { Store.set("ck_opt", CheckersRules.json(newValue)) } }
    static var level: Checkers.Level { get { Store.string("ck_level").flatMap(Checkers.Level.init) ?? .medium } set { Store.set("ck_level", newValue.rawValue) } }
    @State private var o = CheckersSetup.saved
    @State private var lv = CheckersSetup.level
    @EnvironmentObject var router: Router
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 17) {
                if bot { Choice("Bot level", Checkers.Level.allCases.map { ($0, $0.title) }, $lv) }
                CheckersOptions(o: $o)
                Button("Play") { CheckersSetup.saved = o; CheckersSetup.level = lv; router.go(.local(.checkers, bot)) }.pill(.go).padding(.top, 8)
            }.page().padding(.top, 12)
        }.midnight().navigationTitle(bot ? "Play the bot" : "Two on this phone").navigationBarTitleDisplayMode(.inline)
    }
}
struct CheckersLocal: View {
    @StateObject private var play: CheckersPlay
    @EnvironmentObject var router: Router
    init(bot: Bool) { _play = StateObject(wrappedValue: CheckersPlay(bot ? .bot : .two, CheckersSetup.saved, CheckersSetup.level)) }
    var body: some View { CheckersBoard(play: play).gameBar("Checkers", .checkers) { play.close(); router.back() }.onAppear { play.change = { [weak router] in router?.back() } }.onDisappear { play.close() } }
}

/// A room and the game being played in it, made together.
final class CheckersTable: ObservableObject {
    let room: DuelRoom<CheckersRules>, play: CheckersPlay
    init(_ code: String, _ fresh: Bool) { room = DuelRoom(code: code, fresh: fresh, opt: CheckersSetup.saved); play = CheckersPlay(room: room); robot() }
    private var auto: Ticker?
    /// Lets the build check a real match by itself. Not in the app you install.
    private func robot() {
        #if DEBUG
        guard UserDefaults.standard.bool(forKey: "auto") else { return }
        auto = Ticker(every: 0.8) { [weak self] in
            guard let p = self?.play, p.mine, let m = p.g.moves().randomElement() else { return }
            if p.sel != m.a { p.tap(m.a) }; p.tap(m.z)
        }
        #endif
    }
    func close() { auto = nil; play.close(); room.close() }
}
struct CheckersTableView: View {
    @StateObject private var t: CheckersTable
    init(code: String, fresh: Bool) { _t = StateObject(wrappedValue: CheckersTable(code, fresh)) }
    var body: some View { CheckersAtTable(t: t, room: t.room) }
}
private struct CheckersAtTable: View {
    let t: CheckersTable
    @ObservedObject var room: DuelRoom<CheckersRules>
    @EnvironmentObject var router: Router
    var body: some View {
        Group {
            if room.inLobby || room.m == nil {
                LobbyView(room: room, share: "Play me at checkers.", says: room.settings.says) { CheckersOptions(o: Binding(get: { room.settings }, set: { CheckersSetup.saved = $0; room.set($0) })) }
            } else { CheckersBoard(play: t.play) }
        }
        .gameBar(room.inLobby || room.m == nil ? "Table \(room.code)" : "Checkers", .checkers, ask: room.m != nil && room.m?.over == nil && room.seat != nil ? "The other player waits a minute, then wins." : nil) { room.leave(); t.play.close(); router.back() }
        .onAppear { room.onRefused = { why in Host.toast(why); router.back() } }
        .onChange(of: room.folks.count) { _ in t.play.refreshEnd() }
        .onDisappear { t.close() }
    }
}

struct CheckersBoard: View {
    @ObservedObject var play: CheckersPlay
    @State private var sure = false
    var body: some View {
        let top = 1 - play.side
        VStack(spacing: 10) {
            card(top)
            SayLine(line: play.line)
            if play.set.timer > 0 { TimeBar(due: play.due, total: Double(play.set.timer), running: play.g.w == nil && play.end == nil) }
            CheckersGrid(play: play)
            card(play.side)
            low
            Spacer(minLength: 0)
        }.padding(.horizontal, 14).padding(.top, 4).frame(maxWidth: 560).frame(maxWidth: .infinity, maxHeight: .infinity).animation(.spring(response: 0.35, dampingFraction: 0.85), value: play.end != nil)
        .confirmationDialog("Give up this game?", isPresented: $sure, titleVisibility: .visible) { Button("Give up", role: .destructive) { play.giveUp() } }
    }
    private func card(_ p: Int) -> some View {
        SideCard(name: play.names[p], note: "\(play.g.left(p)) left", score: play.set.best > 1 ? play.sc[p] : nil, on: play.g.w == nil && play.end == nil && play.g.t == p, off: play.away(p), tint: Ink.side(p)) { Disc(p: p) }
    }
    @ViewBuilder private var low: some View {
        if let e = play.end { EndPanel(end: e) } else if play.g.w == nil, !play.watching {
            if let a = play.ask, a.s != play.me {
                VStack(spacing: 11) {
                    Text(a.k == "undo" ? "\(play.names[a.s]) wants to take back a move" : "\(play.names[a.s]) is offering a draw").font(.system(.headline, design: .rounded)).multilineTextAlignment(.center)
                    HStack(spacing: 9) { Button("No") { play.answer(false) }.pill(); Button(a.k == "undo" ? "Let them" : "Accept") { play.answer(true) }.pill(.go) }
                }.panel()
            } else {
                if play.mine, play.g.canStop { Button("Stop here") { play.stop() }.pill(.go) }
                HStack(spacing: 9) {
                    Button("Take back") { play.takeBack() }.pill(height: 46)
                    if play.kind == .net { Button("Offer draw") { play.offerDraw() }.pill(height: 46) }
                    Button("Give up") { sure = true }.pill(.danger, height: 46)
                }
            }
        }
    }
}
private struct CheckersGrid: View {
    @ObservedObject var play: CheckersPlay
    @State private var drag: (id: Int, at: CGPoint)?
    @State private var start: Int?
    var body: some View {
        GeometryReader { geo in
            let n = play.g.n, side = min(geo.size.width, geo.size.height), u = side / CGFloat(n), can = play.movable, to = play.targets, must = play.mustJump
            ZStack(alignment: .topLeading) {
                ForEach(0..<n * n, id: \.self) { v in
                    let i = spot(v), dark = (v % n + v / n) % 2 == 1
                    ZStack {
                        Rectangle().fill(dark ? Ink.raise : Ink.cell)
                        if play.g.l?.a == i || play.g.l?.z == i { Rectangle().fill(Ink.purple.opacity(0.22)) }
                        if to.contains(i) { Circle().fill(Ink.warn).frame(width: u * 0.3, height: u * 0.3) }
                    }.frame(width: u, height: u).offset(x: CGFloat(v % n) * u, y: CGFloat(v / n) * u)
                    .accessibilityElement().accessibilityLabel(label(i, v, to.contains(i))).accessibilityAddTraits(.isButton).accessibilityHidden(!dark).accessibilityAction { play.tap(i) }
                }
                ForEach(play.pieces) { p in
                    let held = drag?.id == p.id, ring = p.at == play.sel && play.mine ? Ink.text : must && can.contains(p.at) ? Ink.warn : nil
                    ZStack { Disc(p: Checkers.own(p.p), king: Checkers.king(p.p)); if let ring { Circle().stroke(ring, lineWidth: u * 0.07).padding(u * 0.05) } }
                        .frame(width: u, height: u).scaleEffect(held ? 1.18 : 1).shadow(color: .black.opacity(held ? 0.5 : 0), radius: 9, y: 6)
                        .position(held ? drag!.at : middle(p.at, u))
                        .animation(held ? nil : .spring(response: 0.28, dampingFraction: 0.8), value: p.at).zIndex(held ? 9 : p.at == play.g.l?.z ? 5 : 1)
                        .transition(.asymmetric(insertion: .identity, removal: .scale(scale: 0.2).combined(with: .opacity).animation(.easeIn(duration: 0.22)))).allowsHitTesting(false)
                }
            }
            .frame(width: side, height: side, alignment: .topLeading).clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous).inset(by: drag == nil ? 0 : -60))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { e in
                if start == nil { start = cell(e.startLocation, u) ?? -1 }
                guard let i = start, i >= 0, drag != nil || hypot(e.translation.width, e.translation.height) > 8 else { return }
                if drag == nil { guard let p = play.pieces.first(where: { $0.at == i }), play.lift(i) else { start = -1; return }; drag = (p.id, e.location) }
                drag?.at = CGPoint(x: e.location.x, y: e.location.y - u * 0.5)
            }.onEnded { e in
                let i = start; start = nil
                if drag != nil { let z = cell(CGPoint(x: e.location.x, y: e.location.y - u * 0.5), u); drag = nil; if let i { withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { play.drop(i, on: z) } } } else if let i, i >= 0 { withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) { play.tap(i) } }
            })
            .frame(maxWidth: .infinity)
        }.aspectRatio(1, contentMode: .fit)
    }
    private func spot(_ v: Int) -> Int { play.side == 1 ? play.g.b.count - 1 - v : v }
    private func middle(_ i: Int, _ u: CGFloat) -> CGPoint { let v = spot(i), n = play.g.n; return CGPoint(x: (CGFloat(v % n) + 0.5) * u, y: (CGFloat(v / n) + 0.5) * u) }
    private func cell(_ p: CGPoint, _ u: CGFloat) -> Int? { let n = play.g.n, x = Int((p.x / u).rounded(.down)), y = Int((p.y / u).rounded(.down)); return x >= 0 && y >= 0 && x < n && y < n ? spot(y * n + x) : nil }
    private func label(_ i: Int, _ v: Int, _ to: Bool) -> String {
        let p = play.g.b[i], n = play.g.n, who = p > 0 ? "\(play.names[Checkers.own(p)] == "You" ? "your" : play.names[Checkers.own(p)]) \(Checkers.king(p) ? "king" : "piece")" : "empty"
        return "Row \(v / n + 1) column \(v % n + 1), \(who)\(to ? ", you can move here" : "")"
    }
}

/// The bar across the top of every game: back, name, how to play.
struct GameBar: ViewModifier {
    var title: String, game: Game, ask: String?, back: () -> Void
    @State private var help = false
    @State private var sure = false
    func body(content: Content) -> some View {
        content.midnight().navigationTitle(title).navigationBarTitleDisplayMode(.inline).navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) { Button { if ask == nil { back() } else { sure = true } } label: { Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)) }.accessibilityLabel("Back") }
                ToolbarItem(placement: .navigationBarTrailing) { Button { help = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("How to play") }
            }
            .sheet(isPresented: $help) { Rules(title: "How to play", parts: Help.of(game)) }
            .confirmationDialog("Leave the table?", isPresented: $sure, titleVisibility: .visible) { Button("Leave", role: .destructive, action: back) } message: { Text(ask ?? "") }
    }
}
extension View { func gameBar(_ t: String, _ g: Game, ask: String? = nil, back: @escaping () -> Void) -> some View { modifier(GameBar(title: t, game: g, ask: ask, back: back)) } }
