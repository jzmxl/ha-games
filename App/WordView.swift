import SwiftUI

/// The colours of the tiles and squares in each look.
enum Word {
    private static func pick(_ a: UInt32, _ wood: UInt32, _ neon: UInt32) -> Color { Color(Skin.name == "wood" ? wood : Skin.name == "neon" ? neon : a) }
    static var tile: Color { pick(0x8F88E8, 0xF3E0B8, 0x0C1730) }
    static var mine: Color { pick(0xC4BFFF, 0xFFF3CF, 0x0D2A3E) }
    static var last: Color { pick(0x85B7EB, 0xF0C878, 0x3A1560) }
    static var ink: Color { pick(0x14122E, 0x2A1509, 0x9FF0FF) }
    static var square: Color { pick(0x1E2033, 0xC89E63, 0x0E1226) }
    static func fill(_ b: Bonus) -> Color { switch b { case .l2: pick(0x0F6E56, 0xA5BF86, 0x0C3B33); case .l3: pick(0x5DCAA5, 0x47733A, 0x1C9C78); case .w2: pick(0x6E2A86, 0xCDA6CC, 0x3B1560); case .w3: pick(0xE58CFF, 0x7A3A78, 0xB45BFF) } }
    static func text(_ b: Bonus) -> Color { switch b { case .l2: pick(0xE1F5EE, 0x1D3010, 0xE1F5EE); case .l3: pick(0x04342C, 0xF0F8E8, 0x04241C); case .w2: pick(0xF8E9FF, 0x3A1038, 0xF8E9FF); case .w3: pick(0x38104A, 0xFBECFB, 0x240536) } }
}
struct LetterTile: View {
    var l: String, points: Int, size: CGFloat, fill = Word.tile, wild = false
    var body: some View {
        let box = RoundedRectangle(cornerRadius: size * 0.15, style: .continuous), neon = Skin.name == "neon", glow = fill == Word.tile ? Color(0x38D8FF) : fill == Word.last ? Color(0xB46BFF) : Color(0xFFD23F), chosen = fill == Ink.warn
        ZStack(alignment: .bottomTrailing) {
            // A lit top edge and a dark bottom one, so it looks like a real tile.
            if neon { box.fill(fill); box.strokeBorder(glow, lineWidth: max(1, size * 0.05)) } else {
                box.fill(.black.opacity(0.35)).offset(y: size * 0.05); box.fill(fill)
                box.fill(LinearGradient(stops: [.init(color: .white.opacity(0.42), location: 0), .init(color: .white.opacity(0), location: 0.45), .init(color: .black.opacity(0.2), location: 1)], startPoint: .topLeading, endPoint: .bottomTrailing)); box.strokeBorder(LinearGradient(colors: [.white.opacity(0.6), .black.opacity(0.22)], startPoint: .top, endPoint: .bottom), lineWidth: max(0.7, size * 0.035))
            }
            if wild { box.strokeBorder(.white.opacity(0.55), lineWidth: max(1.5, size * 0.05)) }
            Group { if l == "?" { Image(systemName: "sparkle").font(.system(size: size * 0.42, weight: .bold)) } else { Text(l).font(.soft(size * 0.6, .bold)) } }.frame(width: size, height: size).offset(x: points > 0 ? -size * 0.05 : 0)
            if points > 0 { Text("\(points)").font(.soft(size * 0.27, .semibold)).padding(size * 0.06) }
        }.foregroundStyle(chosen ? Color(0x14122E) : neon && fill != Word.tile && fill != Word.last ? Color(0xFFE79A) : Word.ink).frame(width: size, height: size).shadow(color: neon ? glow.opacity(0.5) : .clear, radius: neon ? size * 0.1 : 0)
    }
}

/// Your games, starting one, and the leaderboard.
struct WordsHome: View {
    @StateObject private var home = TangleHome()
    @EnvironmentObject var router: Router
    @State private var name = Store.name
    @State private var pin = ""
    @State private var leaders = false
    @State private var help = false
    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 3) { ForEach(Array("TANGLEWORDS".enumerated()), id: \.offset) { i, c in LetterTile(l: String(c), points: 0, size: 28, fill: i % 4 == 0 ? Word.last : i % 3 == 1 ? Word.mine : Word.tile).offset(y: i % 3 == 1 ? 5 : 0) } }.padding(.vertical, 8).accessibilityHidden(true)
                if let t = home.trouble { VStack(spacing: 10) { Text(t).foregroundStyle(Ink.warn).multilineTextAlignment(.center); Button("Try again") { home.load() }.pill() }.panel() }
                if home.canStart {
                    NameField(name: $name, limit: 14, done: start)
                    if home.pin { VStack(alignment: .leading, spacing: 7) { Text("Host PIN").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim); SecureField("PIN", text: $pin).keyboardType(.numberPad).padding(14).background(Ink.raise, in: RoundedRectangle(cornerRadius: 14, style: .continuous)) } }
                    Button("Start a new game", action: start).pill(.go).disabled(home.busy)
                }
                if !home.games.isEmpty {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Your games").font(.system(.headline, design: .rounded))
                        ForEach(home.games) { g in
                            Button { router.go(.word(g.id, nil)) } label: {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) { Text(listed(g.names)).font(.system(.body, design: .rounded).weight(.semibold)).lineLimit(2).multilineTextAlignment(.leading); Text(ago(g.updated)).font(.soft(14)).foregroundStyle(Ink.dim) }
                                    Spacer(minLength: 6)
                                    if g.mine { Text("Your turn").font(.soft(14, .semibold)).foregroundStyle(Word.ink).padding(.horizontal, 11).padding(.vertical, 5).background(Word.mine, in: Capsule()) } else { Text(g.status == "lobby" ? "Waiting to start" : g.status == "over" ? "\(g.winners.joined(separator: " & ")) won" : "\(g.turn ?? "")'s turn").font(.soft(14)).foregroundStyle(Ink.dim).lineLimit(1) }
                                }.panel().contentShape(Rectangle())
                            }.buttonStyle(Press())
                        }
                    }
                }
                Button { leaders = true } label: { Label("Leaderboard", systemImage: "trophy.fill") }.pill()
                Text("To join a friend's game, open the Join tab and paste their link. Four digits from a TV work there too.").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center)
            }.page()
        }
        .refreshable { home.load() }.scrollDismissesKeyboard(.interactively).midnight().navigationTitle("Tanglewords").navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { Button { help = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("How to play") } }
        .sheet(isPresented: $help) { Rules(title: "How to play", parts: Help.of(.tanglewords)) }.sheet(isPresented: $leaders) { Leaders() }
        .onAppear { home.load() }
    }
    private func start() {
        let n = name.trimmingCharacters(in: .whitespaces); guard !n.isEmpty else { return Host.toast("Enter your name first") }
        Store.name = String(n.prefix(12)); home.create(n, pin: pin) { router.go(.word($0, nil)) }
    }
    private func ago(_ t: Int) -> String { let f = RelativeDateTimeFormatter(); f.unitsStyle = .full; return now() - t < 60000 ? "Just now" : f.localizedString(for: Date(timeIntervalSince1970: Double(t) / 1000), relativeTo: Date()).capitalizedFirst }
}
extension String { var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() } }

/// A plain sheet with a title and Done.
struct SheetPage<V: View>: View {
    var title: String; @ViewBuilder var content: V
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack { ScrollView { VStack(alignment: .leading, spacing: 14) { content }.page().padding(.top, 8) }.midnight().navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } } }.presentationDetents([.medium, .large])
    }
}
private struct Leaders: View {
    @State private var list: [TangleLeader]?
    @State private var trouble = ""
    var body: some View {
        SheetPage(title: "Leaderboard") {
            if let list {
                if list.isEmpty { Text("Finish a game to get the leaderboard started.").foregroundStyle(Ink.dim) }
                ForEach(Array(list.enumerated()), id: \.offset) { i, p in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) { if i == 0, p.wins > 0 { Image(systemName: "crown.fill").foregroundStyle(Ink.warn) }; Text(p.name).font(.system(.headline, design: .rounded)) }
                            Text("Highest score \(p.high)").font(.soft(14)).foregroundStyle(Ink.dim); if let w = p.word { Text("Best word \(w), \(p.points) points").font(.soft(14)).foregroundStyle(Ink.dim) }
                        }
                        Spacer(); VStack(alignment: .trailing, spacing: 2) { Text("\(p.wins) \(p.wins == 1 ? "win" : "wins")").font(.system(.headline, design: .rounded)); Text("\(p.games) \(p.games == 1 ? "game" : "games")").font(.soft(14)).foregroundStyle(Ink.dim) }
                    }.panel()
                }
                Text("Players are matched by name, so use the same one each time.").font(.soft(14)).foregroundStyle(Ink.dim)
            } else if !trouble.isEmpty { Text(trouble).foregroundStyle(Ink.warn) } else { ProgressView().frame(maxWidth: .infinity) }
        }.onAppear { TangleHome.leaders { r in switch r { case .success(let l): list = l; case .failure(let e): trouble = e.text } } }
    }
}
private struct Meanings: View {
    var words: [String]
    @State private var got: [String: Result<Meaning, Trouble>] = [:]
    var body: some View {
        SheetPage(title: words.count > 1 ? "What these words mean" : "What it means") {
            ForEach(words, id: \.self) { w in
                VStack(alignment: .leading, spacing: 6) {
                    Text(w).font(.system(.title3, design: .rounded).weight(.bold))
                    switch got[w] {
                    case nil: Text("Looking it up…").foregroundStyle(Ink.dim)
                    case .failure(let e): Text(e.text).foregroundStyle(Ink.dim)
                    case .success(let m):
                        if m.senses.isEmpty { Text("No meaning found, but it is in the word list.").foregroundStyle(Ink.dim) }
                        senses(m.senses)
                        if let b = m.base, !m.baseSenses.isEmpty { Text(b.uppercased()).font(.system(.headline, design: .rounded)).padding(.top, 4); senses(m.baseSenses) }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).panel()
            }
            Text("Meanings from Wiktionary, CC BY-SA.").font(.soft(13)).foregroundStyle(Ink.dim)
        }.onAppear { for w in words { TangleHome.meaning(w) { got[w] = $0 } } }
    }
    private func senses(_ s: [Meaning.Sense]) -> some View { ForEach(Array(s.enumerated()), id: \.offset) { _, x in Text("\(Text(x.part).italic().foregroundColor(Ink.dim)) \(x.text)").font(.system(.body, design: .rounded)).fixedSize(horizontal: false, vertical: true) } }
}

struct WordView: View {
    enum Sheet: Identifiable { case menu, settings, bots, moves, swap, faces, help, leaders, remove, words([String]); var id: String { if case .words(let w) = self { return w.joined() }; return "\(self)" } }
    @StateObject private var play: TanglePlay
    @EnvironmentObject var router: Router
    @State private var sheet: Sheet?
    @State private var hint: TanglePlay.Hint?
    @State private var leaving = false
    @State private var name = Store.name
    init(code: String, seat: String?) { _play = StateObject(wrappedValue: WordView.make(code, seat)) }
    private static func make(_ c: String, _ seat: String?) -> TanglePlay {
        #if DEBUG
        if c == "demo" { return TanglePlay(sample: Demo.rules, Demo.words) }
        #endif
        return TanglePlay(code: c, seat: seat)
    }
    var body: some View {
        Group {
            if let g = play.gone { VStack(spacing: 14) { Text(g).multilineTextAlignment(.center); Button("Back") { router.back() }.pill(.go).frame(width: 180) }.padding(30).frame(maxWidth: .infinity, maxHeight: .infinity) } else if let s = play.s, let r = play.r {
                if s.status == "lobby" { lobby(s) } else if s.status == "over" { results(s, r) } else { WordTable(play: play, s: s, r: r, sheet: $sheet, hint: $hint) }
            } else { VStack(spacing: 12) { ProgressView(); Text(play.offline ? "Can't reach the game. Still trying…" : "Opening the game…").foregroundStyle(Ink.dim) }.frame(maxWidth: .infinity, maxHeight: .infinity) }
        }
        .midnight().navigationTitle("Tanglewords").navigationBarTitleDisplayMode(.inline).navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) { Button { router.back() } label: { Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold)) }.accessibilityLabel("Back to your games") }
            ToolbarItem(placement: .navigationBarTrailing) { Button { sheet = .menu } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("Game menu") }
        }
        .sheet(item: $sheet) { page($0) }
        .alert("Hint", isPresented: Binding(get: { hint != nil }, set: { if !$0 { hint = nil } }), presenting: hint) { h in Button("Put it on the board") { play.lay(h) }; Button("I'll place it myself", role: .cancel) {} } message: { h in Text("You could play \(h.word) for \(h.score) points. \(h.left > 0 ? "You have 1 hint left in this game." : "That was your last hint in this game.")") }
        .confirmationDialog("Leave this game?", isPresented: $leaving, titleVisibility: .visible) { Button("Leave the game", role: .destructive) { play.act("leave") { if $0 { Store.remember("tanglewords", nil); router.back() } } } } message: { Text("You can't come back in, and your tiles go back in the bag.") }
        .onAppear { Store.remember("tanglewords", play.code) }.onDisappear { play.close(); if play.s?.status == "over" || play.gone != nil { Store.remember("tanglewords", nil) } }
    }
    // MARK: before the start
    private func lobby(_ s: TanglePlay.State) -> some View {
        ScrollView {
            VStack(spacing: 15) {
                Text(s.me >= 0 ? (s.players.count < 2 ? "Who is playing?" : "Ready when you are") : s.players.first.map { "\($0.name) invited you to play" } ?? "Join the game on the TV").font(.system(.title2, design: .rounded).weight(.bold)).multilineTextAlignment(.center)
                VStack(spacing: 0) {
                    ForEach(Array(s.players.enumerated()), id: \.offset) { i, p in
                        if i > 0 { Divider().overlay(Ink.line) }
                        HStack { Text(p.name).font(.system(.body, design: .rounded).weight(.semibold)); Spacer()
                            if p.bot != nil, s.host { Button("Remove") { play.act("remove", ["index": .int(i)]) }.tint(Ink.bad) } else { Text(p.bot != nil ? "Computer" : i == s.me ? "You" : i == 0 ? "Host" : "Joined").foregroundStyle(Ink.dim) } }.padding(.vertical, 13)
                    }
                }.padding(.horizontal, 15).background(Ink.cell, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                if s.me < 0 {
                    if s.players.count >= s.max { Text("This game is full.").foregroundStyle(Ink.dim) } else { NameField(name: $name, limit: 14, done: join); Button("Join the game", action: join).pill(.go).disabled(play.busy) }
                } else {
                    if s.tv, let j = s.join { Text("Friends can scan the code on the TV, or type \(j) in the Join tab.").foregroundStyle(Ink.dim).multilineTextAlignment(.center) }
                    if s.players.count < s.max { ShareLink(item: play.url, message: Text("Join my Tanglewords game")) { Label("Invite friends", systemImage: "square.and.arrow.up") }.pill(s.players.count < 2 ? .go : .plain); if s.host { Button("Add a computer player") { sheet = .bots }.pill() } }
                    if s.host { settings(s).panel(16); if s.players.count > 1 { Button("Start the game") { play.act("start") }.pill(.go).disabled(play.busy) } } else { Text("Waiting for \(s.players.first?.name ?? "the host") to start the game. \(s.timer > 0 ? secs(s.timer) + " for each turn" : "No time limit")\(s.quick ? ", quick game" : "").").foregroundStyle(Ink.dim).multilineTextAlignment(.center) }
                }
            }.page().padding(.top, 10)
        }
    }
    private func join() { Store.name = nice(name); play.join(name) }
    private func secs(_ n: Int) -> String { n == 0 ? "Off" : n < 120 || n % 60 > 0 ? "\(n) sec" : "\(n / 60) min" }
    private func settings(_ s: TanglePlay.State) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack { Text("Time for each turn").font(.system(.body, design: .rounded).weight(.medium)); Spacer()
                Picker("Time for each turn", selection: Binding(get: { s.timer }, set: { play.act("settings", ["timer": .int($0)]) })) { ForEach(Array(Set([0, 30, 45, 60, 90, 120, 180, 300, s.timer])).sorted(), id: \.self) { Text(secs($0)).tag($0) } }.pickerStyle(.menu).labelsHidden() }
            if s.status == "lobby" { Switch("Quick game", "About half the tiles", Binding(get: { s.quick }, set: { play.act("settings", ["quick": .bool($0)]) })) }
        }
    }
    // MARK: afterwards
    private func results(_ s: TanglePlay.State, _ r: TangleRules) -> some View {
        let plays = s.log.filter { $0.t == "play" }, best = plays.max { $0.s < $1.s }, me = s.me >= 0 ? s.players[s.me].name : nil
        return ScrollView {
            VStack(spacing: 15) {
                Text(s.winners.count > 1 ? "\(listed(s.winners)) tie" : s.winners.first == me && me != nil ? "You won!" : "\(s.winners.first ?? "Nobody") won").font(.system(.largeTitle, design: .rounded).weight(.bold)).multilineTextAlignment(.center)
                if let n = s.next { Button("Go to the next game") { router.swap(.word(n, nil)) }.pill(.go) } else if s.me >= 0 { Button("Play again with the same people") { play.act("again") }.pill(.go).disabled(play.busy) }
                Button { sheet = .leaders } label: { Label("Leaderboard", systemImage: "trophy.fill") }.pill()
                if let b = best { Text("Best word: \(Text(b.w.first ?? "").bold()) by \(b.n), \(b.s) points").multilineTextAlignment(.center) }
                Text("Tap a word to see what it means.").font(.soft(14)).foregroundStyle(Ink.dim)
                ForEach(Array(s.players.enumerated()).sorted { $0.element.out != $1.element.out ? $1.element.out : $0.element.score > $1.element.score }, id: \.offset) { i, p in
                    let own = plays.filter { $0.n == p.name }, rest = p.score - own.reduce(0) { $0 + $1.s }
                    VStack(spacing: 0) {
                        HStack(spacing: 6) { if s.leads(p) { Image(systemName: "crown.fill").foregroundStyle(Ink.warn) }; Text(i == s.me ? "You" : p.name); if p.out { Text("left early").font(.soft(14)).foregroundStyle(Ink.dim) }; Spacer(); Text("\(p.score)").monospacedDigit() }.font(.system(.title3, design: .rounded).weight(.bold)).padding(.bottom, 6)
                        ForEach(Array(own.enumerated()), id: \.offset) { _, x in
                            Button { sheet = .words(x.w) } label: { HStack { VStack(alignment: .leading, spacing: 2) { Text(x.w.first ?? "").font(.system(.body, design: .rounded).weight(.semibold)); if x.w.count > 1 { Text("also made \(x.w.dropFirst().joined(separator: ", "))").font(.soft(13)).foregroundStyle(Ink.dim) }; if x.sweep { Text("all eight tiles, \(r.sweep) bonus").font(.soft(13)).foregroundStyle(Ink.dim) } }; Spacer(); Text("+\(x.s)").foregroundStyle(Ink.good) }.padding(.vertical, 8).contentShape(Rectangle()) }.buttonStyle(.plain)
                        }
                        if own.isEmpty { Text("No words played").foregroundStyle(Ink.dim).frame(maxWidth: .infinity, alignment: .leading) }
                        if rest != 0 { HStack { Text(rest < 0 ? "Tiles left on the rack" : "Points from everyone's leftover tiles"); Spacer(); Text("\(rest > 0 ? "+" : "−")\(abs(rest))") }.font(.soft(15)).foregroundStyle(Ink.dim).padding(.top, 6) }
                    }.panel()
                }
                WordBoard(play: play, s: s, r: r, over: nil) { i in let w = play.words(at: i); if !w.isEmpty { sheet = .words(w) } }.aspectRatio(1, contentMode: .fit)
            }.page().padding(.top, 8)
        }
    }
    // MARK: sheets
    @ViewBuilder private func page(_ x: Sheet) -> some View {
        switch x {
        case .words(let w): Meanings(words: w)
        case .leaders: Leaders()
        case .help: Rules(title: "How to play", parts: Help.of(.tanglewords))
        case .settings: SheetPage(title: "Game settings") { if let s = play.s { settings(s) } }
        case .bots: SheetPage(title: "Add a computer player") { ForEach([("easy", "Easy", "Plays short, everyday words"), ("medium", "Medium", "Plays its best everyday word"), ("hard", "Hard", "Always finds the highest score")], id: \.0) { k, t, d in Button { sheet = nil; play.act("bot", ["level": .str(k)]) } label: { MenuRow(icon: "cpu", title: t, note: d) }.buttonStyle(Press()) } }
        case .moves: SheetPage(title: "Moves so far") { ForEach(Array((play.s?.log ?? []).reversed().enumerated()), id: \.offset) { _, l in VStack(alignment: .leading, spacing: 2) { Text(l.text); if l.w.count > 1 { Text("Also \(l.w.dropFirst().joined(separator: ", "))").font(.soft(14)).foregroundStyle(Ink.dim) } }.frame(maxWidth: .infinity, alignment: .leading).panel(12) } }
        case .faces: SheetPage(title: "Send a reaction") { LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) { ForEach(Array((play.r?.faces ?? []).enumerated()), id: \.offset) { i, f in Button { sheet = nil; play.send(face: i) } label: { Text(f).font(.system(size: 38)).frame(maxWidth: .infinity, minHeight: 66).background(Ink.raise, in: RoundedRectangle(cornerRadius: 16, style: .continuous)) }.buttonStyle(Press()) } } }
        case .swap: SwapSheet(play: play) { sheet = nil }
        case .remove: SheetPage(title: "Remove a player") { Text("Their tiles go back in the bag and the game carries on.").foregroundStyle(Ink.dim); if let s = play.s { ForEach(Array(s.players.enumerated()), id: \.offset) { i, p in if i != s.me, !p.out { Button("Remove \(p.name)") { sheet = nil; play.act("remove", ["index": .int(i)]) }.pill(.danger) } } } }
        case .menu: menu
        }
    }
    private var menu: some View {
        SheetPage(title: "Game menu") {
            if let s = play.s {
                let on = play.inGame && s.playing
                if s.playing { Text("\(s.bag) tiles left in the bag").foregroundStyle(Ink.dim) }
                if on, s.host { Button("Game settings") { sheet = .settings }.pill() }
                if on, s.timer > 0 { Button(s.paused ? "Restart the clock" : "Pause the clock") { sheet = nil; play.act("pause", ["on": .bool(!s.paused)]) }.pill() }
                if on { Button("Send a reaction") { sheet = .faces }.pill() }
                if !s.log.isEmpty { Button("Moves so far") { sheet = .moves }.pill() }
                Button("How to play") { sheet = .help }.pill()
                if s.status != "over" { ShareLink(item: play.url) { Text("Share link to this game") }.pill() }
                if on, let u = play.seatURL { ShareLink(item: u) { Text("Continue on another device") }.pill(); Text("That link moves your seat to whoever opens it, so only send it to yourself.").font(.soft(13)).foregroundStyle(Ink.dim) }
                if on, s.host, s.players.filter({ !$0.out }).count > 2 { Button("Remove a player") { sheet = .remove }.pill() }
                if play.inGame, s.status != "over" { Button("Leave this game") { sheet = nil; after(0.4) { leaving = true } }.pill(.danger) }
            }
        }
    }
}
private struct SwapSheet: View {
    @ObservedObject var play: TanglePlay
    var done: () -> Void
    @State private var on: Set<Int> = []
    var body: some View {
        SheetPage(title: "Swap tiles") {
            Text("This uses your turn. \(play.s?.bag ?? 0) left in the bag.").foregroundStyle(Ink.dim)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                ForEach(play.rack) { t in
                    Button { if on.contains(t.id) { on.remove(t.id) } else { on.insert(t.id) }; Host.fx(.tick) } label: { LetterTile(l: t.l, points: play.r?.points(t.l) ?? 0, size: 58, fill: on.contains(t.id) ? Ink.warn : Word.tile) }.buttonStyle(Press()).accessibilityLabel(t.l == "?" ? "Wild tile" : t.l).accessibilityAddTraits(on.contains(t.id) ? .isSelected : [])
                }
            }
            Button(on.isEmpty ? "Choose tiles to swap" : "Swap \(on.count) tile\(on.count > 1 ? "s" : "")") { done(); play.swap(on) }.pill(.go).disabled(on.isEmpty)
            Button("Pass without swapping") { done(); play.act("pass") }.pill()
        }
    }
}

struct WordBoard: View {
    @ObservedObject var play: TanglePlay
    var s: TanglePlay.State, r: TangleRules, over: Int?
    var hidden: Int? = nil
    var tap: ((Int) -> Void)? = nil
    init(play: TanglePlay, s: TanglePlay.State, r: TangleRules, over: Int?, hidden: Int? = nil, tap: ((Int) -> Void)? = nil) { self.play = play; self.s = s; self.r = r; self.over = over; self.hidden = hidden; self.tap = tap }
    var body: some View {
        GeometryReader { geo in
            let u = min(geo.size.width, geo.size.height) / CGFloat(r.size), k = u - 2
            ZStack(alignment: .topLeading) {
                ForEach(0..<r.size * r.size, id: \.self) { i in
                    cell(i, k).frame(width: k, height: k).overlay { if over == i { RoundedRectangle(cornerRadius: 4).strokeBorder(Ink.text, lineWidth: 2.5) } }
                        .offset(x: CGFloat(i % r.size) * u + 1, y: CGFloat(i / r.size) * u + 1)
                        .accessibilityElement(children: .ignore).accessibilityLabel(label(i)).accessibilityAddTraits(.isButton).accessibilityAction { tap?(i) }
                }
            }.frame(width: u * CGFloat(r.size), height: u * CGFloat(r.size), alignment: .topLeading).contentShape(Rectangle())
            .simultaneousGesture(SpatialTapGesture().onEnded { e in if let tap { let x = Int(e.location.x / u), y = Int(e.location.y / u); if x >= 0, y >= 0, x < r.size, y < r.size { tap(y * r.size + x) } } }, including: tap == nil ? .none : .all)
        }
    }
    @ViewBuilder private func cell(_ i: Int, _ k: CGFloat) -> some View {
        if let c = s.board[i] { LetterTile(l: c.l, points: c.wild ? 0 : r.points(c.l), size: k, fill: s.last.contains(i) ? Word.last : Word.tile, wild: c.wild).transition(.scale(scale: 1.35).combined(with: .opacity)) } else if let p = play.placed.first(where: { $0.at == i }), p.id != hidden { LetterTile(l: p.l, points: p.wild ? 0 : r.points(p.l), size: k, fill: Word.mine, wild: p.wild) } else {
            let mid = i == r.mid * r.size + r.mid, b = r.bonus[i]
            ZStack {
                RoundedRectangle(cornerRadius: 4, style: .continuous).fill(b.map(Word.fill) ?? Word.square)
                if mid { Image(systemName: "star.fill").font(.system(size: k * 0.5)).foregroundStyle(Ink.warn) } else if let b { VStack(spacing: 0) { Text(b.words.0); Text(b.words.1) }.font(.soft(k * 0.215, .bold)).lineLimit(1).minimumScaleFactor(0.5).foregroundStyle(Word.text(b)) }
            }
        }
    }
    private func label(_ i: Int) -> String {
        let at = "row \(i / r.size + 1), column \(i % r.size + 1)"
        if let c = s.board[i] { return "\(c.l), \(at)" }
        if let p = play.placed.first(where: { $0.at == i }) { return "Your \(p.l), \(at). Tap to take back" }
        return "Empty, \(at)" + (r.bonus[i].map { ", \($0.words.0) \($0.words.1)".lowercased() } ?? "")
    }
}

/// The game itself: scores, board, rack and buttons, with tiles you can drag.
private struct WordTable: View {
    @ObservedObject var play: TanglePlay
    var s: TanglePlay.State, r: TangleRules
    @Binding var sheet: WordView.Sheet?
    @Binding var hint: TanglePlay.Hint?
    @State private var board = CGRect.zero
    @State private var rack = CGRect.zero
    @State private var drag: (id: Int, l: String, wild: Bool, at: CGPoint)?
    @State private var float: (n: Int, up: Bool) = (0, false)
    private let lift: CGFloat = 46
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) { ForEach(Array(s.players.enumerated()), id: \.offset) { i, p in who(i, p) } }
            if s.timer > 0 { clock }
            WordBoard(play: play, s: s, r: r, over: drag.flatMap { spot($0.at) }, hidden: drag?.id).aspectRatio(1, contentMode: .fit)
                .background(GeometryReader { g in Color.clear.onAppear { board = g.frame(in: .named("game")) }.onChange(of: g.frame(in: .named("game"))) { board = $0 } })
                .gesture(boardDrag).animation(.spring(response: 0.3, dampingFraction: 0.7), value: s.board.count)
            legend
            SayLine(line: play.line)
            if play.inGame { rackRow; buttons } else { Text(s.me < 0 ? "You are watching this game." : "You left this game.").foregroundStyle(Ink.dim).padding() }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6).padding(.top, 4).frame(maxWidth: 600).frame(maxWidth: .infinity, maxHeight: .infinity).coordinateSpace(name: "game")
        .overlay(alignment: .topLeading) { if let d = drag { LetterTile(l: d.l, points: d.wild ? 0 : r.points(d.l), size: 50, fill: Word.mine, wild: d.wild).shadow(color: .black.opacity(0.5), radius: 9, y: 6).position(d.at).allowsHitTesting(false) } }
        .overlay { if let c = play.cheer, !c.face.isEmpty, float.n == c.n { VStack(spacing: 2) { Text(c.face).font(.system(size: 62)); Text(c.who).font(.soft(15, .semibold)) }.offset(y: float.up ? -170 : 60).opacity(float.up ? 0 : 1).allowsHitTesting(false) } }
        .onChange(of: play.cheer?.n) { n in guard let n, play.cheer?.face.isEmpty == false else { return }; float = (n, false); withAnimation(.easeOut(duration: 2.4)) { float = (n, true) } }
        .sheet(isPresented: Binding(get: { play.wild != nil }, set: { if !$0, play.wild != nil { play.wild = nil } })) {
            SheetPage(title: "Choose a letter") { LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 9) { ForEach(Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ"), id: \.self) { l in Button { play.choose(String(l)) } label: { LetterTile(l: String(l), points: 0, size: 48) }.buttonStyle(Press()).accessibilityLabel(String(l)) } } }
        }
    }
    private func who(_ i: Int, _ p: TanglePlay.Player) -> some View {
        let on = i == s.turn
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) { if s.leads(p) { Image(systemName: "crown.fill").font(.system(size: 10)).foregroundStyle(on ? Ink.on : Ink.warn) } else if p.here, i != s.me, p.bot == nil { Circle().fill(Ink.good).frame(width: 6, height: 6) }; Text(i == s.me ? "You" : p.name).lineLimit(1).minimumScaleFactor(0.7) }.font(.soft(14, .medium)).foregroundStyle(on ? Ink.on : Ink.dim)
            Text("\(p.score)").font(.soft(20, .bold)).monospacedDigit().foregroundStyle(on ? Ink.on : Ink.text)
        }.padding(.horizontal, 9).padding(.vertical, 5).frame(maxWidth: .infinity, alignment: .leading).background(on ? Ink.purple : Ink.cell, in: RoundedRectangle(cornerRadius: 11, style: .continuous)).opacity(p.out ? 0.45 : 1).accessibilityElement(children: .combine)
    }
    private var clock: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { _ in
            let l = play.left, n = Int(l.rounded(.up)), hot = !s.paused && n <= 10
            HStack(spacing: 9) { GeometryReader { g in Capsule().fill(Ink.raise); Capsule().fill(hot ? Ink.warn : Ink.purple).frame(width: g.size.width * min(1, l / Double(max(1, s.timer)))) }.frame(height: 6); Text(s.paused ? "Paused" : String(format: "%d:%02d", n / 60, n % 60)).font(.soft(14, .semibold)).monospacedDigit().foregroundStyle(hot ? Ink.warn : Ink.text) }
        }.padding(.horizontal, 4)
    }
    private var legend: some View {
        HStack(spacing: 5) { ForEach([Bonus.l2, .l3, .w2, .w3], id: \.self) { b in Text("\(b.words.0) \(b.words.1)").font(.soft(10, .bold)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity, minHeight: 20).foregroundStyle(Word.text(b)).background(Word.fill(b), in: RoundedRectangle(cornerRadius: 5)) } }.accessibilityHidden(true)
    }
    private var rackRow: some View {
        GeometryReader { g in
            let w = g.size.width / CGFloat(r.rack), k = min(w - 5, 52)
            HStack(spacing: 0) {
                ForEach(play.rack) { t in
                    let down = play.placed.contains { $0.id == t.id } || drag?.id == t.id
                    LetterTile(l: t.l, points: r.points(t.l), size: k, fill: play.sel == t.id ? Ink.warn : Word.tile).opacity(down ? 0.18 : 1).offset(y: play.sel == t.id ? -5 : 0).frame(width: w).animation(.spring(response: 0.25, dampingFraction: 0.7), value: play.sel)
                        .accessibilityElement(children: .ignore).accessibilityLabel(t.l == "?" ? "Wild tile" : "\(t.l), \(r.points(t.l)) points").accessibilityAddTraits(play.sel == t.id ? [.isButton, .isSelected] : .isButton).accessibilityAction { play.sel = play.sel == t.id ? nil : t.id }
                }
                Spacer(minLength: 0)
            }.frame(height: g.size.height).animation(.spring(response: 0.3, dampingFraction: 0.8), value: play.rack)
            .onAppear { rack = g.frame(in: .named("game")) }.onChange(of: g.frame(in: .named("game"))) { rack = $0 }
        }.frame(height: 54).padding(.horizontal, 4).background(Ink.cell, in: RoundedRectangle(cornerRadius: 13, style: .continuous)).contentShape(Rectangle()).gesture(rackDrag)
    }
    private var buttons: some View {
        let good = play.preview?.good == true && !play.placed.isEmpty, turn = s.players.indices.contains(s.turn) ? s.players[s.turn].name : ""
        return VStack(spacing: 8) {
            HStack(spacing: 7) {
                if play.placed.isEmpty { Button("Shuffle") { withAnimation { play.shuffle() } }.pill(height: 44) } else { Button("Clear") { play.clear() }.pill(height: 44) }
                Button("Swap") { if play.mine { play.clear(); sheet = .swap } else { Host.toast("You can swap tiles on your turn") } }.pill(height: 44)
                Button("Hint \(s.hints)") { play.hint { hint = $0 } }.pill(height: 44, faint: !(play.mine && s.hints > 0))
                Button { sheet = .faces } label: { Image(systemName: "face.smiling") }.pill(height: 44).frame(width: 52).accessibilityLabel("Send a reaction")
            }
            Button(!play.mine ? "\(turn)'s turn" : good ? "Play for \(play.preview!.score)" : play.placed.isEmpty ? "Your turn" : "Play word") { play.play() }.pill(.go, faint: !(play.mine && good))
        }
    }
    // MARK: dragging
    private func spot(_ p: CGPoint) -> Int? {
        guard board.width > 0 else { return nil }
        let u = min(board.width, board.height) / CGFloat(r.size), x = Int(((p.x - board.minX) / u).rounded(.down)), y = Int(((p.y - board.minY) / u).rounded(.down))
        return x >= 0 && y >= 0 && x < r.size && y < r.size ? y * r.size + x : nil
    }
    private func far(_ e: DragGesture.Value) -> Bool { hypot(e.translation.width, e.translation.height) > 7 }
    private func raised(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: p.y - lift) }
    private func slot(_ p: CGPoint) -> Int { max(0, min(play.rack.count - 1, Int((p.x - rack.minX) / (rack.width / CGFloat(r.rack))))) }
    private func dropped(_ e: DragGesture.Value) {
        guard let d = drag else { return }; drag = nil
        if let i = spot(raised(e.location)) { play.free(i) ? play.put(d.id, i) : Host.fx(.bad) } else if e.location.y > rack.minY - 20 { withAnimation { play.reorder(d.id, to: slot(e.location)) } }
    }
    private var rackDrag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("game")).onChanged { e in
            guard drag != nil || far(e) else { return }
            if drag == nil {
                let i = Int((e.startLocation.x - rack.minX) / (rack.width / CGFloat(r.rack))); guard play.rack.indices.contains(i) else { return }
                let t = play.rack[i]; guard !play.placed.contains(where: { $0.id == t.id }) else { return }
                play.sel = nil; Host.fx(.tick); drag = (t.id, t.l, false, raised(e.location))
            }
            drag?.at = raised(e.location)
        }.onEnded { e in
            if drag != nil { return dropped(e) }
            let i = Int((e.startLocation.x - rack.minX) / (rack.width / CGFloat(r.rack))); guard !far(e), play.rack.indices.contains(i) else { return }
            let t = play.rack[i]; if play.placed.contains(where: { $0.id == t.id }) { return play.back(t.id) }
            Host.fx(.tick); play.sel = play.sel == t.id ? nil : t.id
        }
    }
    private var boardDrag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("game")).onChanged { e in
            guard drag != nil || far(e) else { return }
            if drag == nil { guard let i = spot(e.startLocation), let p = play.placed.first(where: { $0.at == i }) else { return }; Host.fx(.tick); drag = (p.id, p.l, p.wild, raised(e.location)) }
            drag?.at = raised(e.location)
        }.onEnded { e in
            if drag != nil { return dropped(e) }
            guard !far(e), let i = spot(e.startLocation) else { return }
            if let p = play.placed.first(where: { $0.at == i }) { return play.back(p.id) }
            if s.board[i] != nil { if play.sel == nil { let w = play.words(at: i); if !w.isEmpty { sheet = .words(w) } }; return }
            if let x = play.sel { return play.put(x, i) }
            if i == r.mid * r.size + r.mid { Host.toast("CENTRE STAR: the first word goes across here and scores twice") } else if let b = r.bonus[i] { Host.toast("\(b.words.0) \(b.words.1): \(b.does)") }
        }
    }
}
