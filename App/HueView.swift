import CoreImage.CIFilterBuiltins
import SwiftUI

enum Hue {
    static let table: [String: (UInt32, UInt32)] = ["Red": (0xE0342F, 0xFFFFFF), "Orange": (0xF58220, 0x2B1500), "Yellow": (0xFFD21F, 0x332900), "Green": (0x2FA84F, 0x04210D), "Blue": (0x2673DD, 0xFFFFFF), "Purple": (0x7B45C4, 0xFFFFFF), "Pink": (0xF58DB8, 0x3D0A20), "Brown": (0x7A4A2B, 0xFFFFFF), "Black": (0x0A0A0D, 0xFFFFFF), "White": (0xFFFFFF, 0x1B1B1B)]
    static func fill(_ c: String) -> Color { Color(table[c]?.0 ?? 0x888888) }
    static func ink(_ c: String) -> Color { Color(table[c]?.1 ?? 0xFFFFFF) }
}
private struct Dot: View {
    var c: String, size: CGFloat
    var body: some View { Circle().fill(Hue.fill(c)).overlay(Circle().fill(RadialGradient(colors: [.clear, .black.opacity(0.4)], center: UnitPoint(x: 0.38, y: 0.32), startRadius: size * 0.22, endRadius: size * 0.62))).overlay(Ellipse().fill(RadialGradient(colors: [.white.opacity(0.85), .white.opacity(0)], center: .center, startRadius: 0, endRadius: size * 0.2)).frame(width: size * 0.42, height: size * 0.26).rotationEffect(.degrees(-24)).offset(x: -size * 0.12, y: -size * 0.27)).overlay(Circle().strokeBorder(c == "Black" ? Color(0x6B6E96) : .clear, lineWidth: max(1, size * 0.04))).frame(width: size, height: size).shadow(color: Skin.name == "neon" ? Hue.fill(c).opacity(0.7) : .black.opacity(0.45), radius: size * 0.08, y: Skin.name == "neon" ? 0 : size * 0.05).accessibilityLabel(c) }
}
struct QR: View {
    var url: URL
    var body: some View {
        if let i = QR.image(url) { Image(uiImage: i).interpolation(.none).resizable().scaledToFit().padding(9).background(.white, in: RoundedRectangle(cornerRadius: 12)).accessibilityLabel("QR code to join this game") }
    }
    static func image(_ u: URL) -> UIImage? {
        let f = CIFilter.qrCodeGenerator(); f.message = Data(u.absoluteString.utf8); f.correctionLevel = "M"
        return f.outputImage.flatMap { CIContext().createCGImage($0, from: $0.extent) }.map { UIImage(cgImage: $0) }
    }
}

struct HueView: View {
    var code: String?
    @StateObject private var play: HuePlay
    @EnvironmentObject var router: Router
    @State private var leaving = false
    init(code: String?) { self.code = code; _play = StateObject(wrappedValue: HueView.make(code)) }
    private static func make(_ c: String?) -> HuePlay {
        #if DEBUG
        switch c { case "demo-lobby": return HuePlay(sample: Demo.lobby); case "demo-question": return HuePlay(sample: Demo.question); case "demo-reveal": return HuePlay(sample: Demo.reveal); case "demo-over": return HuePlay(sample: Demo.over); default: break }
        #endif
        return HuePlay(invite: c)
    }
    var body: some View {
        Group {
            if let s = play.s {
                switch s.phase {
                case "lobby": lobby(s)
                case "question": question(s)
                case "reveal": reveal(s)
                default: over(s)
                }
            } else if play.playing { VStack(spacing: 14) { ProgressView(); Text("Joining your game…").foregroundStyle(Ink.dim); Button("Start again") { play.leave() }.pill().frame(width: 180) }.frame(maxWidth: .infinity, maxHeight: .infinity) } else { HueStart(play: play, invite: code) }
        }
        .safeAreaInset(edge: .top) { if play.offline { Text("Reconnecting…").font(.soft(14, .semibold)).foregroundStyle(Ink.warn).padding(6) } }
        .gameBar(play.s == nil ? "Hue Knew" : play.s!.phase == "lobby" ? "Game \(play.s!.code)" : "Hue Knew", .hueknew) { router.back() }
        .toolbar { if play.s != nil { ToolbarItem(placement: .navigationBarTrailing) { Button { leaving = true } label: { Image(systemName: "rectangle.portrait.and.arrow.right") }.accessibilityLabel("Leave game") } } }
        .confirmationDialog("Leave this game?", isPresented: $leaving, titleVisibility: .visible) { Button("Leave game", role: .destructive) { play.leave() } }
        .onDisappear { play.close() }
    }

    private func lobby(_ s: HuePlay.State) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(spacing: 16) {
                    QR(url: play.url).frame(width: 138)
                    VStack(alignment: .leading, spacing: 6) { Text("Scan to join, or use code").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim); Text(s.code).font(.system(size: 36, weight: .bold, design: .monospaced)).minimumScaleFactor(0.6).lineLimit(1); ShareLink(item: play.url, message: Text("Join my colour quiz")) { Label("Share link", systemImage: "square.and.arrow.up").font(.system(.subheadline, design: .rounded).weight(.semibold)) } }
                }.frame(maxWidth: .infinity, alignment: .leading).panel()
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(s.teams ? "Teams" : "Players") (\(s.players.count))").font(.system(.headline, design: .rounded)).padding(.bottom, 6)
                    ForEach(s.players) { p in
                        HStack { Text(p.name + (p.id == s.you ? " (you)" : "")).font(.system(.body, design: .rounded).weight(.semibold)); Spacer(); if p.id == s.host { Text("Host").foregroundStyle(Ink.dim) } else if !p.online { Text("Away").foregroundStyle(Ink.dim) }
                            if play.isHost, p.id != s.you { Button("Remove") { play.act("remove", ["id": .str(p.id)]) }.font(.system(.subheadline, design: .rounded)).tint(Ink.bad) } }.padding(.vertical, 10).opacity(p.online ? 1 : 0.6)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).panel()
                VStack(alignment: .leading, spacing: 15) {
                    Choice("Questions", play.rounds.map { ($0, "\($0)") }, Binding(get: { s.rounds }, set: { play.act("settings", ["rounds": .int($0)]) }))
                    Choice("Seconds to answer", play.timers.map { ($0, "\($0)") }, Binding(get: { s.timer }, set: { play.act("settings", ["timer": .int($0)]) }))
                }.disabled(!play.isHost).panel()
                Text("Pick every colour in the answer to score a point for each. The fastest gets one extra.").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center)
            }.page().padding(.top, 8)
        }.safeAreaInset(edge: .bottom) { foot { if play.isHost { Button("Start game") { play.act("start") }.pill(.go) } else { Text("Waiting for \(s.name(s.host) ?? "the host") to start").foregroundStyle(Ink.dim).frame(minHeight: 44) } } }
    }
    private func foot<V: View>(@ViewBuilder _ v: () -> V) -> some View { HStack(spacing: 10) { v() }.frame(maxWidth: 560).padding(.horizontal, 16).padding(.vertical, 10).frame(maxWidth: .infinity).background(Ink.back) }
    private func top(_ s: HuePlay.State, _ right: @escaping () -> String, low: @escaping () -> Bool = { false }) -> some View {
        HStack { Text("Question \(s.n) of \(s.total), \(s.cat)").foregroundStyle(Ink.dim); Spacer(); TimelineView(.periodic(from: .now, by: 0.2)) { _ in Text(right()).monospacedDigit().fontWeight(.semibold).foregroundStyle(low() ? Ink.warn : Ink.text) } }.font(.system(.subheadline, design: .rounded))
    }
    private func question(_ s: HuePlay.State) -> some View {
        ScrollView {
            VStack(spacing: 14) {
                top(s, { "\(Int(play.left.rounded(.up)))" }, low: { play.left <= 5 })
                TimeBar(due: play.end, total: Double(s.timer), running: true)
                Text(s.q).font(.system(.title2, design: .rounded).weight(.bold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true).frame(minHeight: 84)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 14) {
                    ForEach(HuePlay.colours, id: \.self) { c in
                        let on = play.chosen.contains(c)
                        Button { play.toggle(c) } label: {
                            VStack(spacing: 6) {
                                ZStack { Dot(c: c, size: 56); if on { Circle().strokeBorder(Ink.text, lineWidth: 3.5).frame(width: 66, height: 66); Image(systemName: "checkmark").font(.system(size: 22, weight: .heavy)).foregroundStyle(Hue.ink(c)) } }.frame(width: 66, height: 66)
                                Text(c).font(.soft(13, .medium)).lineLimit(1).minimumScaleFactor(0.8)
                            }.opacity(play.locked && !on ? 0.4 : 1).animation(.spring(response: 0.22, dampingFraction: 0.7), value: on)
                        }.buttonStyle(Press()).disabled(play.locked).accessibilityLabel(c).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                if s.players.count > 1 { Flow(items: s.players.map { ($0.id, $0.name, $0.locked, $0.crown) }) }
            }.page().padding(.top, 8)
        }.safeAreaInset(edge: .bottom) {
            foot {
                if let p = s.pick { Text("Locked in\(p.double ? " for double points" : "")").font(.system(.headline, design: .rounded)).foregroundStyle(Ink.good).frame(maxWidth: .infinity, minHeight: 50) } else {
                    if !s.doubled { Button { play.double.toggle(); Host.fx(.tick) } label: { VStack(spacing: 0) { Text("Double points"); Text("Once per game").font(.soft(12)).opacity(0.75) } }.pill(play.double ? .go : .plain).accessibilityAddTraits(play.double ? .isSelected : []) }
                    Button("Lock in") { play.lock() }.pill(.go)
                }
            }
        }
    }
    private func points(_ n: Int) -> String { "\(n) \(n == 1 ? "point" : "points")" }
    private func reveal(_ s: HuePlay.State) -> some View {
        let m = play.me, won = (m?.gain ?? 0) > 0, last = s.n >= s.total
        let t = won ? "Correct, \(points(m!.gain))\(m!.pick?.double == true ? " with double" : "")\(m!.pick?.first == true && s.players.count > 1 ? ", and you were fastest" : "")" : m?.pick != nil ? "Not this time" : "You did not lock in"
        return ScrollView {
            VStack(spacing: 14) {
                top(s, { s.paused ? "Paused" : "\(last ? "Results" : "Next") in \(Int(play.left.rounded(.up)))" })
                Text(s.q).font(.system(.title3, design: .rounded).weight(.bold)).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 16) { ForEach(s.answer, id: \.self) { c in VStack(spacing: 6) { Dot(c: c, size: 66); Text(c).font(.soft(15, .semibold)) } } }
                if !s.note.isEmpty { Text(s.note).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
                Text(t).font(.system(.headline, design: .rounded)).foregroundStyle(won ? Ink.good : Ink.text).multilineTextAlignment(.center)
                VStack(spacing: 0) {
                    ForEach(s.ranked) { p in
                        HStack(spacing: 10) {
                            VStack(alignment: .leading, spacing: 4) { name(p, s); HStack(spacing: 4) { if let k = p.pick { ForEach(k.colours, id: \.self) { Dot(c: $0, size: 15) }; if k.double { Text("x2").font(.soft(13, .bold)).foregroundStyle(Ink.warn) }; if k.first, s.players.count > 1 { Text("Fastest").font(.soft(13)).foregroundStyle(Ink.dim) } } else { Text("No answer").font(.soft(13)).foregroundStyle(Ink.dim) } } }
                            Spacer(); if p.gain > 0 { Text("+\(p.gain)").font(.soft(16, .semibold)).foregroundStyle(Ink.good) }; Text("\(p.score)").font(.soft(22, .bold)).monospacedDigit().frame(minWidth: 32, alignment: .trailing)
                        }.padding(.vertical, 10)
                    }
                }.panel()
            }.page().padding(.top, 8)
        }.safeAreaInset(edge: .bottom) { if play.isHost { foot { Button(s.paused ? "Resume" : "Pause") { play.act("pause") }.pill(); Button(last ? "See results" : "Next question") { play.act("next") }.pill(.go) } } }
    }
    private func name(_ p: HuePlay.Player, _ s: HuePlay.State) -> some View {
        HStack(spacing: 6) { if p.crown { Image(systemName: "crown.fill").font(.system(size: 13)).foregroundStyle(Ink.warn).accessibilityLabel("Leading") }; Text(p.name).font(.system(.body, design: .rounded).weight(.semibold)).foregroundStyle(p.id == s.you ? Ink.purple : Ink.text) }
    }
    private func over(_ s: HuePlay.State) -> some View {
        let r = s.ranked, best = r.first?.score ?? 0, w = best > 0 ? r.filter { $0.score == best } : []
        return ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 5) {
                    if !w.isEmpty { Image(systemName: "crown.fill").font(.system(size: 34)).foregroundStyle(Ink.warn) }
                    Text(w.isEmpty ? "No points this time" : listed(w.map(\.name))).font(.system(.largeTitle, design: .rounded).weight(.bold)).multilineTextAlignment(.center)
                    Text(w.isEmpty ? "Everyone finished on zero" : w.count > 1 ? "Joint winners with \(points(best)) each" : "Wins with \(points(best))").foregroundStyle(Ink.dim)
                }.padding(.top, 10)
                VStack(spacing: 0) {
                    ForEach(r) { p in HStack { VStack(alignment: .leading, spacing: 3) { name(p, s); Text("\(p.right) of \(s.total) right\(s.players.count > 1 ? ", fastest \(p.quick) \(p.quick == 1 ? "time" : "times")" : "")").font(.soft(14)).foregroundStyle(Ink.dim) }; Spacer(); Text("\(p.score)").font(.soft(24, .bold)).monospacedDigit() }.padding(.vertical, 10) }
                }.panel()
                VStack(alignment: .leading, spacing: 14) {
                    Text("Who got what").font(.system(.headline, design: .rounded))
                    ForEach(Array(s.log.enumerated()), id: \.offset) { _, l in
                        let n = l.right.compactMap(s.name)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(l.q).font(.system(.body, design: .rounded)).fixedSize(horizontal: false, vertical: true)
                            HStack(spacing: 5) { ForEach(l.answer, id: \.self) { Dot(c: $0, size: 15) }; Text(listed(l.answer)).foregroundStyle(Ink.dim) }.font(.soft(14))
                            Text(n.isEmpty ? "Nobody got it" : n.count == s.players.count && n.count > 1 ? "Everyone got it" : listed(n)).font(.soft(14, .medium)).foregroundStyle(n.isEmpty ? Ink.dim : Ink.good)
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).panel()
            }.page()
        }.safeAreaInset(edge: .bottom) { foot { if play.isHost { Button("Play again") { play.act("again") }.pill(.go) } else { Text("The host can start another game").foregroundStyle(Ink.dim).frame(minHeight: 44) } } }
    }
}
/// Names that wrap, with a tick for anyone who has answered.
private struct Flow: View {
    var items: [(String, String, Bool, Bool)]
    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 7)], spacing: 7) {
            ForEach(items, id: \.0) { _, n, done, crown in
                HStack(spacing: 5) { if crown { Image(systemName: "crown.fill").font(.system(size: 10)).foregroundStyle(Ink.warn) }; Text(n).lineLimit(1).minimumScaleFactor(0.7); if done { Image(systemName: "checkmark").font(.system(size: 11, weight: .heavy)).foregroundStyle(Ink.good) } }
                    .font(.soft(14, .medium)).padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 34).background(done ? Ink.raise : Ink.cell, in: Capsule()).accessibilityElement(children: .combine).accessibilityLabel("\(n)\(done ? ", locked in" : "")")
            }
        }
    }
}
private struct HueStart: View {
    @ObservedObject var play: HuePlay
    var invite: String?
    @State private var joining = false
    @State private var teams = false
    @State private var name = Store.name
    @State private var code = ""
    @State private var pin = ""
    var body: some View {
        ScrollView {
            VStack(spacing: 17) {
                ZStack { ForEach(Array(HuePlay.colours.enumerated()), id: \.offset) { i, c in Dot(c: c, size: 30).offset(y: -58).rotationEffect(.degrees(Double(i) * 36)) } }.frame(width: 150, height: 150).padding(.top, 4)
                Text("The colour quiz where the answers are all colours.").font(.system(.body, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center)
                Picker("Start or join", selection: $joining) { Text("New game").tag(false); Text("Join a game").tag(true) }.pickerStyle(.segmented)
                if joining {
                    VStack(alignment: .leading, spacing: 7) { Text("Game code").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim); TextField("ABCD", text: $code).textInputAutocapitalization(.characters).autocorrectionDisabled().font(.system(.title2, design: .monospaced).weight(.semibold)).padding(13).background(Ink.raise, in: RoundedRectangle(cornerRadius: 14, style: .continuous)) }
                } else { Choice("Who is playing?", [(false, "A phone each"), (true, "Teams sharing")], $teams) }
                NameField(name: $name, label: joining ? "Your name or team name" : teams ? "Your team name" : "Your name", limit: 14, done: go)
                if !joining, play.pin { VStack(alignment: .leading, spacing: 7) { Text("Host PIN").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim); SecureField("PIN", text: $pin).keyboardType(.numberPad).padding(14).background(Ink.raise, in: RoundedRectangle(cornerRadius: 14, style: .continuous)) } }
                Button(joining ? "Join game" : "Create game", action: go).pill(.go).disabled(play.busy)
            }.page()
        }.scrollDismissesKeyboard(.interactively).onAppear { if let invite { code = invite; joining = true } }
    }
    private func go() {
        if joining, Code.clean(code) == nil { return Host.toast("Type the four-letter game code") }
        let n = name.trimmingCharacters(in: .whitespaces); if !n.isEmpty { Store.name = String(n.prefix(12)) }
        joining ? play.join(Code.clean(code)!, n) : play.create(n, teams: teams, pin: pin)
    }
}
