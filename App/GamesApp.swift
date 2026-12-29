import SwiftUI

enum Game: String, CaseIterable, Identifiable, Hashable {
    case tumble, tanglewords, hueknew, noughts, checkers, chess, four, cards, ludo, snakes, darts, carrom, sea
    var id: String { rawValue }
    var title: String { switch self { case .tumble: "Tumble Tower"; case .tanglewords: "Tanglewords"; case .hueknew: "Hue Knew"; case .noughts: "Noughts and Crosses"; case .checkers: "Checkers"; case .chess: "Chess"; case .four: "Drop Four"; case .cards: "Last Card"; case .ludo: "Ludo"; case .snakes: "Snakes and Ladders"; case .darts: "Darts"; case .carrom: "Carrom"; case .sea: "Sea Battle" } }
    var note: String { switch self { case .tumble: "Pull a block, don't drop the tower"; case .tanglewords: "Build crossing words"; case .hueknew: "The colour quiz"; case .noughts: "Six modes and power cards"; case .checkers: "Jump, crown, win"; default: info.note } }
}
enum Route: Hashable {
    case menu(Game), online(Game), table(Game, String, Bool)
    case setup(Game, Bool), local(Game, Bool), ladder, level(Int), daily
    case tumble(Int), hue(String?), words, word(String, String?)
    case arcSetup(Game, String), arcPlay(Game, String)
}
final class Router: ObservableObject {
    @Published var path: [Route] = []
    @Published var tab = 0
    func go(_ r: Route) { path.append(r) }
    func back() { if !path.isEmpty { path.removeLast() } }
    func swap(_ r: Route) { var p = path; if !p.isEmpty { p.removeLast() }; p.append(r); path = p }
    func open(_ r: Route) { tab = 0; path = [r] }
    /// Works out where a link, a table code or a TV code goes. `game` is used when it's only a code.
    static func read(_ text: String, _ game: Game? = nil) -> Route? {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        for g in [Game.tumble, .noughts, .checkers] { if let r = t.range(of: "/\(g.rawValue)#"), let c = Code.clean(String(t[r.upperBound...].prefix(4))) { return .table(g, c, false) } }
        for g in Game.arcade { if let r = t.range(of: "/play/\(g.rawValue)#"), let c = Code.clean(String(t[r.upperBound...].prefix(4))) { return .table(g, c, false) } }
        if t.contains("/hueknew"), let r = t.range(of: "g="), let c = Code.clean(String(t[r.upperBound...].prefix(4))) { return .hue(c) }
        if let w = TangleHome.parse(t) { return .word(w.code, w.seat) }
        if !t.contains("/"), let c = Code.clean(t), t.count == 4, let game { return game == .hueknew ? .hue(c) : game == .tanglewords ? nil : .table(game, c, false) }
        return nil
    }
}

@main
struct GamesApp: App {
    @StateObject private var router = Router()
    @Environment(\.scenePhase) private var phase
    @State private var left: Date?
    init() {
        Host.wire = { SocketWire() }; Host.fx = { Feel.shared.play($0) }; Host.toast = { Toaster.shared.show($0) }
        Skin.shared.wear(UserDefaults.standard.string(forKey: "wear")) // the build's own pictures ask for a look by name
    }
    /// The parts of a screen that iOS draws.
    static func dress() {
        let bar = UINavigationBarAppearance(); bar.configureWithOpaqueBackground(); bar.backgroundColor = UIColor(Ink.back); bar.shadowColor = .clear
        func soft(_ s: CGFloat, _ w: UIFont.Weight) -> UIFont { let f = UIFont.systemFont(ofSize: s, weight: w); return f.fontDescriptor.withDesign(.rounded).map { UIFont(descriptor: $0, size: s) } ?? f }
        bar.titleTextAttributes = [.foregroundColor: UIColor(Ink.text), .font: soft(18, .semibold)]; bar.largeTitleTextAttributes = [.foregroundColor: UIColor(Ink.text), .font: soft(34, .bold)]
        UINavigationBar.appearance().standardAppearance = bar; UINavigationBar.appearance().scrollEdgeAppearance = bar; UINavigationBar.appearance().compactAppearance = bar
        UISegmentedControl.appearance().selectedSegmentTintColor = UIColor(Ink.purple); UISegmentedControl.appearance().backgroundColor = UIColor(Ink.raise)
        UISegmentedControl.appearance().setTitleTextAttributes([.foregroundColor: UIColor(Ink.on), .font: soft(14, .semibold)], for: .selected)
        UISegmentedControl.appearance().setTitleTextAttributes([.foregroundColor: UIColor(Ink.text), .font: soft(14, .medium)], for: .normal)
    }
    var body: some Scene {
        WindowGroup {
            Dressed().environmentObject(router).preferredColorScheme(.dark).overlay(alignment: .top) { ToastView() }
                .onOpenURL { u in if let r = Router.read(u.absoluteString.replacingOccurrences(of: "hagames://", with: "https://x/")) { router.open(r) } }
                .onAppear { if let s = UserDefaults.standard.string(forKey: "screen") { Shots.open(s, router) } }
        }
        .onChange(of: phase) { p in
            if p == .background { left = Date() } else if p == .active, let l = left { left = nil; NotificationCenter.default.post(name: Host.woke, object: Date().timeIntervalSince(l)) }
        }
    }
}
/// Builds every screen again when the look changes, so nothing keeps an old colour.
struct Dressed: View {
    @ObservedObject private var skin = Skin.shared
    var body: some View { Root().id(skin.name).tint(Ink.purple) }
}
struct Root: View {
    @EnvironmentObject var router: Router
    var body: some View {
        TabView(selection: $router.tab) {
            NavigationStack(path: $router.path) { HomeView().navigationDestination(for: Route.self) { Screen(route: $0).toolbar(.hidden, for: .tabBar) } }.tabItem { Label("Games", systemImage: "gamecontroller.fill") }.tag(0)
            NavigationStack { JoinView() }.tabItem { Label("Join", systemImage: "ticket.fill") }.tag(1)
            NavigationStack { SettingsView() }.tabItem { Label("Settings", systemImage: "gearshape.fill") }.tag(2)
        }.toolbarBackground(Ink.back, for: .tabBar)
    }
}
struct Screen: View {
    var route: Route
    var body: some View {
        switch route {
        case .menu(let g): MenuView(game: g)
        case .online(let g): OnlineView(game: g)
        case .table(.checkers, let c, let f): CheckersTableView(code: c, fresh: f)
        case .table(.noughts, let c, let f): NoughtsTableView(code: c, fresh: f)
        case .table(.tumble, let c, let f): TumbleView(code: c, fresh: f)
        case .table(let g, let c, let f): ArcadeView(game: g, code: c, fresh: f)
        case .arcSetup(let g, let k): ArcadeSetup(game: g, kind: k)
        case .arcPlay(let g, let k): ArcadeView(game: g, kind: k)
        case .setup(.checkers, let bot): CheckersSetup(bot: bot)
        case .setup(_, let bot): NoughtsSetup(bot: bot)
        case .local(.checkers, let bot): CheckersLocal(bot: bot)
        case .local(_, let bot): NoughtsLocal(kind: bot ? .bot : .two)
        case .ladder: LadderView()
        case .level(let i): NoughtsLocal(kind: .level(i))
        case .daily: NoughtsLocal(kind: .daily)
        case .tumble(let n): TumbleView(players: n)
        case .hue(let c): HueView(code: c)
        case .words: WordsHome()
        case .word(let c, let s): WordView(code: c, seat: s)
        }
    }
}
/// Opens a screen straight away, for the pictures taken by the build.
enum Shots {
    static func open(_ s: String, _ r: Router) {
        Store.name = "Jamal"
        switch s {
        case "join": r.tab = 1
        case "settings": r.tab = 2
        case "checkers": r.open(.local(.checkers, true))
        case "checkers-menu": r.open(.menu(.checkers))
        case "checkers-setup": r.open(.setup(.checkers, true))
        case "noughts-menu": r.open(.menu(.noughts))
        case "noughts-setup": r.open(.setup(.noughts, true))
        case "nine": var o = NoughtsSetup.saved; o.m = .nine; o.cards = true; NoughtsSetup.saved = o; r.open(.local(.noughts, true))
        case "big": var o = NoughtsSetup.saved; o.m = .big; NoughtsSetup.saved = o; r.open(.local(.noughts, true))
        case "ladder": r.open(.ladder)
        case "daily": r.open(.daily)
        case "tumble": r.open(.tumble(1))
        case "tumble-menu": r.open(.menu(.tumble))
        case "hue": r.open(.hue(nil))
        case "words": r.open(.words)
        case "online": r.open(.online(.checkers))
        case "word-demo": r.open(.word("demo", nil))
        case "hue-lobby": r.open(.hue("demo-lobby"))
        case "hue-question": r.open(.hue("demo-question"))
        case "hue-reveal": r.open(.hue("demo-reveal"))
        case "hue-over": r.open(.hue("demo-over"))
        case "carry-on": Store.remember("chess", "ABCD")
        default:
            if let x = Router.read(s) { return r.open(x) }
            let p = s.split(separator: "-", maxSplits: 1).map(String.init)
            guard let g = p.first.flatMap(Game.init), g.isArcade else { return }
            if p.count == 1 { Store.set("arc_n_\(s)", JSON.int(g.many ? 4 : 2)); r.open(.arcPlay(g, "bot")) } else if p[1] == "menu" { r.open(.menu(g)) } else if p[1] == "table" { r.open(.table(g, Code.fresh(), true)) } else { r.open(.arcSetup(g, p[1])) }
        }
    }
}
