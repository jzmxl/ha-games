import SwiftUI

/// Each game's little picture.
struct Badge: View {
    var game: Game, size: CGFloat = 46
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous).fill(Ink.raise)
            switch game {
            case .tumble:
                VStack(spacing: size * 0.045) {
                    HStack(spacing: size * 0.04) { ForEach(0..<3, id: \.self) { _ in bar(0.15) } }
                    bar(0.53).offset(x: size * 0.12)
                    HStack(spacing: size * 0.04) { bar(0.15); bar(0.15); bar(0.15).opacity(0) }
                    bar(0.53)
                }
            case .tanglewords: Text("T").font(.soft(size * 0.5, .bold)).foregroundStyle(Word.ink).frame(width: size * 0.62, height: size * 0.62).background(Word.tile, in: RoundedRectangle(cornerRadius: size * 0.13)).rotationEffect(.degrees(-6))
            case .hueknew: ForEach(0..<6, id: \.self) { i in Circle().fill(Hue.fill(["Red", "Orange", "Yellow", "Green", "Blue", "Purple"][i])).frame(width: size * 0.2, height: size * 0.2).offset(y: -size * 0.25).rotationEffect(.degrees(Double(i) * 60)) }
            case .noughts: HStack(spacing: size * 0.04) { Mark(p: 0).frame(width: size * 0.36, height: size * 0.36); Mark(p: 1).frame(width: size * 0.36, height: size * 0.36) }
            case .checkers: Disc(p: 1).frame(width: size * 0.5, height: size * 0.5).offset(x: size * 0.13, y: -size * 0.11); Disc(p: 0, king: true).frame(width: size * 0.58, height: size * 0.58).offset(x: -size * 0.1, y: size * 0.1)
            default: ArcadeBadge(game: game, size: size)
            }
        }.frame(width: size, height: size).accessibilityHidden(true)
    }
    private func bar(_ w: CGFloat) -> some View { RoundedRectangle(cornerRadius: 1.5).fill(Skin.name == "wood" ? Color(0xE9C48A) : Skin.name == "neon" ? Color(0x38D8FF) : Ink.purple).frame(width: size * w, height: size * 0.12) }
}

struct HomeView: View {
    @EnvironmentObject var router: Router
    @State private var last: (Game, String)?
    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                if let (g, c) = last {
                    Button { carryOn(g, c) } label: {
                        HStack(spacing: 13) {
                            Badge(game: g, size: 42)
                            VStack(alignment: .leading, spacing: 1) { Text("Carry on").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim); Text(g == .tanglewords ? g.title : "\(g.title), table \(c)").font(.system(.headline, design: .rounded)).lineLimit(1).minimumScaleFactor(0.8) }
                            Spacer(); Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.dim)
                        }.padding(13).background(Ink.raise, in: RoundedRectangle(cornerRadius: 18, style: .continuous)).contentShape(Rectangle())
                    }.buttonStyle(Press())
                    .contextMenu { Button("Forget this table", role: .destructive) { Store.remember(g.rawValue, nil); withAnimation { last = nil } } }
                }
                ForEach(HomeView.shelves, id: \.name) { shelf in
                    VStack(alignment: .leading, spacing: 9) {
                        Text(shelf.name).font(.system(.headline, design: .rounded)).foregroundStyle(Ink.dim).padding(.leading, 4).accessibilityAddTraits(.isHeader)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 3), spacing: 10) {
                            ForEach(shelf.games) { g in
                                Button { router.go(g == .tanglewords ? .words : g == .hueknew ? .hue(nil) : .menu(g)) } label: {
                                    VStack(spacing: 9) { Badge(game: g, size: 58); Text(g.title).font(.system(.subheadline, design: .rounded).weight(.semibold)).multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8).frame(maxWidth: .infinity, minHeight: 38, alignment: .top) }
                                        .padding(.horizontal, 6).padding(.top, 14).padding(.bottom, 6).background(Ink.cell, in: RoundedRectangle(cornerRadius: 20, style: .continuous)).contentShape(Rectangle())
                                }.buttonStyle(Press())
                            }
                        }
                    }
                }
            }.page().padding(.top, 6)
        }.midnight().navigationTitle("Games").onAppear(perform: look)
    }
    private static let shelves: [(name: String, games: [Game])] = [("Board games", [.chess, .checkers, .four, .noughts, .ludo, .snakes, .sea]), ("Skill", [.tumble, .darts, .carrom]), ("Cards, words and quizzes", [.cards, .tanglewords, .hueknew])]
    private func look() {
        let j = Store.json("last")
        if let g = j["game"].str.flatMap(Game.init), let c = j["code"].str, now() - (j["at"].int ?? 0) < 3 * 3_600_000 { last = (g, c) } else { last = nil }
    }
    private func carryOn(_ g: Game, _ c: String) { router.go(g == .tanglewords ? .word(c, nil) : g == .hueknew ? .hue(nil) : .table(g, c, false)) }
}

/// The front page for the games played at a table.
struct MenuView: View {
    var game: Game
    @EnvironmentObject var router: Router
    @State private var help = false
    var body: some View {
        ScrollView {
            VStack(spacing: 11) {
                Badge(game: game, size: 104).padding(.top, 8).padding(.bottom, 10)
                if game.isArcade { ArcadeMenu(game: game) } else { Button { router.go(.online(game)) } label: { MenuRow(icon: "globe", title: "Play online", note: "Send a link, no login needed", main: true) }.buttonStyle(Press()) }
                switch game {
                case .tumble:
                    Button { router.go(.tumble(1)) } label: { MenuRow(icon: "person.fill", title: "On your own", note: Store.json("tumble_best").int.map { "Your best is \($0)" } ?? "See how many you can move") }.buttonStyle(Press())
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Pass the phone").font(.system(.headline, design: .rounded))
                        HStack(spacing: 9) { ForEach(2..<5) { n in Button("\(n) players") { router.go(.tumble(n)) }.pill(height: 46) } }
                    }.panel(16)
                case _ where game.isArcade: EmptyView()
                default:
                    Button { router.go(.setup(game, true)) } label: { MenuRow(icon: "cpu", title: "Play the bot", note: game == .noughts ? "Six modes, four levels" : "Easy, medium, hard or expert") }.buttonStyle(Press())
                    Button { router.go(.setup(game, false)) } label: { MenuRow(icon: "person.2.fill", title: "Two on this phone", note: "Take turns on one screen") }.buttonStyle(Press())
                }
                if game == .noughts {
                    Button { router.go(.ladder) } label: { MenuRow(icon: "flag.fill", title: "Challenges", note: "\(Progress.done) of \(Rung.all.count) done") }.buttonStyle(Press())
                    Button { router.go(.daily) } label: { MenuRow(icon: "sun.max.fill", title: "Daily puzzle", note: Progress.solvedToday ? "Solved. New one tomorrow" : "One position, one right move", badge: Progress.streak > 0 ? "\(Progress.streak) day\(Progress.streak > 1 ? "s" : "")" : nil) }.buttonStyle(Press())
                }
            }.page()
        }
        .midnight().navigationTitle(game.title).navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button { help = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("How to play") } }
        .sheet(isPresented: $help) { Rules(title: "How to play", parts: Help.of(game)) }
    }
}

/// Name, then start a table or join one.
struct OnlineView: View {
    var game: Game
    @EnvironmentObject var router: Router
    @State private var name = Store.name
    @State private var code = ""
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                NameField(name: $name)
                Button("Start a table") { keep(); router.swap(.table(game, Code.fresh(), true)) }.pill(.go)
                HStack { Rectangle().fill(Ink.line).frame(height: 1); Text("or").foregroundStyle(Ink.dim); Rectangle().fill(Ink.line).frame(height: 1) }
                HStack(spacing: 10) {
                    TextField("Code", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled().font(.system(.title3, design: .monospaced).weight(.semibold)).multilineTextAlignment(.center).padding(14).background(Ink.raise, in: RoundedRectangle(cornerRadius: 14, style: .continuous)).submitLabel(.join).onSubmit(join)
                    Button("Join", action: join).pill(height: 52).frame(width: 110)
                }
                Text(game == .tumble ? "Up to eight can take turns." : game.isArcade && game.many ? "Up to \(game.info.seats.1) can play, and you can add computer players." : "Start a table and send the link. Extra people can watch, and the winner stays on.").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center)
            }.page().padding(.top, 14)
        }.scrollDismissesKeyboard(.interactively).midnight().navigationTitle("Play online").navigationBarTitleDisplayMode(.inline)
    }
    private func keep() { name = nice(name); Store.name = name }
    private func join() {
        keep()
        if let r = Router.read(code, game) { router.swap(r) } else { Host.toast("Codes are four letters") }
    }
}

/// Who's at the table, and what they'll play.
struct LobbyView<R: DuelRules, Options: View>: View {
    @ObservedObject var room: DuelRoom<R>
    var share: String, says: String
    @ViewBuilder var options: Options
    var body: some View {
        let more = room.m?.over != nil
        ScrollView {
            VStack(spacing: 14) {
                VStack(spacing: 0) {
                    ForEach(Array(room.folks.enumerated()), id: \.element.pid) { i, p in
                        if i > 0 { Divider().overlay(Ink.line) }
                        HStack { Text(p.name + (p.pid == room.pid ? " (you)" : "")).font(.system(.body, design: .rounded).weight(.semibold)); Spacer(); Text(i == 0 ? "Host" : i > 1 && !more ? "Next up" : "").foregroundStyle(Ink.dim) }.padding(.vertical, 13)
                    }
                    if room.folks.isEmpty { HStack(spacing: 10) { ProgressView(); Text("Connecting…").foregroundStyle(Ink.dim) }.padding(.vertical, 13) }
                }.padding(.horizontal, 15).background(Ink.cell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                if room.folks.count < 2 { Text(room.up ? "Send the link. They tap it, type a name and they're in." : "Connecting…").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center) }
                ShareLink(item: room.url, message: Text("\(share) Table \(room.code)")) { Label("Share link", systemImage: "square.and.arrow.up") }.pill(room.folks.count < 2 ? .go : .plain)
                if room.isHost { VStack(alignment: .leading, spacing: 15) { options }.panel(16) } else { Text("\(room.host?.name ?? "The host") picks the game: \(says).").font(.system(.body, design: .rounded)).multilineTextAlignment(.center).panel() }
                if room.folks.count > 1 { Button(more ? "Next match" : "Start") { room.startMatch() }.pill(.go).disabled(!room.up) }
            }.page().padding(.top, 8)
        }
    }
}

struct JoinView: View {
    @EnvironmentObject var router: Router
    @State private var text = ""
    @State private var name = Store.name
    @State private var game = Game.checkers
    private var digits: Bool { text.count == 4 && text.allSatisfy(\.isNumber) }
    private var letters: Bool { text.count == 4 && Code.clean(text) != nil }
    @StateObject private var words = TangleHome()
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                NameField(name: $name)
                VStack(alignment: .leading, spacing: 7) {
                    Text("Link or code").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
                    HStack(spacing: 10) {
                        TextField("Paste a link, or type a code", text: $text).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.join).onSubmit(join).padding(14).background(Ink.raise, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        PasteButton(payloadType: String.self) { s in let t = s.first ?? ""; DispatchQueue.main.async { text = t; if Router.read(t) != nil { join() } } }.labelStyle(.iconOnly).tint(Ink.go).buttonBorderShape(.capsule)
                    }
                }
                if letters {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Which game?").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 9) {
                            ForEach([Game.checkers, .noughts, .tumble, .hueknew] + Game.arcade) { g in
                                Button { game = g } label: { HStack(spacing: 9) { Badge(game: g, size: 32); Text(g == .noughts ? "Noughts" : g.title).font(.soft(15, .semibold)).lineLimit(1).minimumScaleFactor(0.7); Spacer(minLength: 0) }.padding(9).background(Ink.cell, in: RoundedRectangle(cornerRadius: 13)).overlay(RoundedRectangle(cornerRadius: 13).strokeBorder(game == g ? Ink.purple : .clear, lineWidth: 2)) }.buttonStyle(Press()).accessibilityAddTraits(game == g ? .isSelected : [])
                            }
                        }
                    }
                }
                Button("Join", action: join).pill(.go).disabled(text.isEmpty)
                Text("Works with links from the web versions, four-letter table codes, and the four digits on a Tanglewords TV.").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center)
            }.page().padding(.top, 10)
        }.scrollDismissesKeyboard(.interactively).midnight().navigationTitle("Join")
        .onAppear { name = Store.name }
    }
    private func join() {
        Store.name = nice(name); name = Store.name
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if digits { return words.find(t) { c in text = ""; router.open(.word(c, nil)) } }
        guard let r = Router.read(t, game) else { return Host.toast("That doesn't look like a link or a code") }
        text = ""; router.open(r)
    }
}

struct SettingsView: View {
    @State private var name = Store.name
    @State private var server = Host.base
    @State private var sound = Feel.sound
    @State private var buzz = Feel.buzz
    @ObservedObject private var skin = Skin.shared
    @State private var state = ""
    @State private var checking = false
    var body: some View {
        Form { Group {
            Section("Your name") { TextField("Name", text: $name).textContentType(.nickname).autocorrectionDisabled().onChange(of: name) { v in if v.count > 12 { name = String(v.prefix(12)) }; Store.name = name } }
            Section {
                ForEach(Skin.order, id: \.0) { l in LookRow(look: l, on: skin.name == l.0) { Host.fx(.hit("wood", 0.7)); skin.wear(l.0) } }
                VStack(alignment: .leading, spacing: 10) {
                    Text("View")
                    Picker("View", selection: $skin.flat) { Text("At an angle").tag(false); Text("From above").tag(true) }.pickerStyle(.segmented)
                }.padding(.vertical, 4)
            } header: { Text("Look") } footer: { Text("Changes every game straight away.") }
            Section { Toggle("Sounds", isOn: $sound).onChange(of: sound) { Feel.sound = $0 }; VStack(alignment: .leading, spacing: 10) {
                    Text("Vibration")
                    Picker("Vibration", selection: $buzz) { ForEach(Feel.Buzz.allCases) { Text($0.rawValue).tag($0) } }.pickerStyle(.segmented)
                }.padding(.vertical, 4).onChange(of: buzz) { Feel.buzz = $0; Feel.shared.play(.jump) } }
            Section {
                TextField("Address", text: $server).keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled().submitLabel(.done).onSubmit(check)
                Button { check() } label: { HStack { Text("Save and check"); Spacer(); if checking { ProgressView() } } }.disabled(checking)
                if !state.isEmpty { Text(state).foregroundStyle(Ink.dim) }
            } header: { Text("Game server") } footer: { Text("Online games run on your Home Assistant. Leave this alone unless its address changes.") }
            Section { LabeledContent("Version", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "") }
        }.listRowBackground(Ink.cell) }
        .scrollContentBackground(.hidden).tint(Ink.purple).midnight().navigationTitle("Settings").onAppear { name = Store.name }
    }
    private func check() {
        guard let t = Host.tidy(server) else { state = "That address doesn't look right."; return }
        Host.base = t; server = t; checking = true; state = ""
        Web.ask("/tanglewords/api/health") { r in
            checking = false
            switch r { case .success: state = "Connected."; case .failure(let e): state = e.status == 404 ? "Found Home Assistant, but not the games." : "Couldn't reach the games at that address." }
        }
    }
}

enum Help {
    static func of(_ g: Game) -> [Rules.Part] {
        func p(_ t: String, _ d: String) -> Rules.Part { .init(t: t, d: d) }
        switch g {
        case .checkers: return [
            p("Moving", "Your pieces start at the bottom and move one square diagonally up the board. Tap a piece and then a square, or drag it."),
            p("Jumping", "Jump over a piece next to you if the square behind it is empty, and it comes off the board. If you land where you can jump again, you carry on in the same go."),
            p("Must jump", "Normally you have to jump when you can. The pieces that can are ringed in yellow. The host can make jumps optional."),
            p("Kings", "Reach the far side and your piece becomes a king, which ends your go. Kings move and jump backwards too. With flying kings on, they can go any distance in a line."),
            p("Winning", "Take every piece, or leave the other player with no move."),
            p("Draws", "It's a draw if you both agree, if the same position comes up three times, or after 40 moves each of kings moving about with nothing taken (25 on the small board).")]
        case .noughts: return Noughts.Mode.allCases.map { p($0.title, $0.says) } + [
            p("Swap", "Trade one of your marks with one of theirs. This takes your go."),
            p("Block", "Lock an empty square until your next go, then play as normal. You can't lock a square that would win for you."),
            p("Double go", "Place two marks. Neither can finish a line."),
            p("Cards and blitz", "You get each power card once per game. In a five-second game, a random move is played for you if time runs out.")]
        case .tumble: return [
            p("Pulling a block", "Touch a block and slide it out slowly. Fast pulls make the tower wobble. It then goes on top by itself."),
            p("Loose and tight", "Some blocks slide easily and some are tight. A tight one shakes the tower more, so go gently."),
            p("What stands up", "Every layer has to hold the weight above it. Take the wrong block and it starts to go as it comes out."),
            p("Looking around", "Drag the background to turn the tower, and pinch to zoom."),
            p("Top rows", "The unfinished row on top and the full one under it are off limits."),
            p("Online", "Everyone takes turns, up to eight of you. Whoever knocks it over loses.")]
        case .hueknew: return [
            p("The answers are colours", "Pick every colour in the answer and lock in. You score a point for each colour, but only if you get them all."),
            p("Fastest", "The first person with the right answer gets one extra point."),
            p("Double points", "Once per game you can double what a question is worth."),
            p("Near misses", "Gold counts as yellow and amber as orange.")]
        case .tanglewords: return [
            p("Making words", "On your turn, put tiles in one straight line to make a word. Drag them, or tap a tile and then a square."),
            p("Joining up", "The first word covers the centre star. Every later word must join tiles already on the board. All the crossing words you make must be in the word list, and they all score."),
            p("Bonus squares", "Green squares multiply one letter and purple squares multiply the whole word. Each only counts on the turn you cover it. Tap a square to see what it does."),
            p("All eight", "Using all 8 tiles in one turn adds 40 points."),
            p("Wild tiles", "A tile with a star can be any letter and scores nothing."),
            p("Time limit", "If time runs out, a finished word on the board is played for you. Otherwise your turn is skipped."),
            p("Hints and meanings", "You get 2 hints in each game. Tap any played word to see what it means."),
            p("The end", "The game ends when the bag is empty and someone uses their last tile, or when everyone passes or swaps twice in a row. Tiles left on your rack come off your score, and go to the player who finished.")]
        default: return g.info.help.map { p($0.0, $0.1) }
        }
    }
}
