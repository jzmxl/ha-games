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
