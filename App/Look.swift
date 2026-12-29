import SwiftUI

extension Color {
    init(_ hex: UInt32) { self.init(.sRGB, red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
}
/// The screen colours of the chosen look.
enum Ink {
    static var back: Color { Skin.now.back }
    static var cell: Color { Skin.now.cell }
    static var raise: Color { Skin.now.raise }
    static var line: Color { Skin.now.line }
    static var text: Color { Skin.now.text }
    static var dim: Color { Skin.now.dim }
    /// The look's main colour, for buttons and whatever is chosen, and the colour of words on top of it.
    static var purple: Color { Skin.now.x }
    static var go: Color { Skin.now.x }
    static var on: Color { Skin.now.on }
    static var warn: Color { Skin.now.warn }
    static var good: Color { Skin.now.good }
    static var bad: Color { Skin.now.bad }
    static func side(_ p: Int) -> Color { Skin.now.six[p == 1 ? 1 : 0] }
}
extension Font {
    static func soft(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight, design: .rounded) }
}

/// The app's buttons: one filled, one quiet.
struct Pill: ButtonStyle {
    enum Kind { case go, plain, danger }
    var kind = Kind.plain, height: CGFloat = 50, faint = false
    @Environment(\.isEnabled) private var on
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(.body, design: .rounded).weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, minHeight: height).padding(.horizontal, 10)
            .foregroundStyle(!on || faint ? Ink.dim : kind == .go ? Ink.on : kind == .danger ? Ink.bad : Ink.text)
            .background(!on || faint ? Ink.cell : kind == .go ? Ink.purple : Ink.raise, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(!on || faint ? Ink.line : .clear, lineWidth: 1)).scaleEffect(c.isPressed ? 0.97 : 1).animation(.easeOut(duration: 0.12), value: c.isPressed)
    }
}
extension View {
    func pill(_ k: Pill.Kind = .plain, height: CGFloat = 50, faint: Bool = false) -> some View { buttonStyle(Pill(kind: k, height: height, faint: faint)) }
    func panel(_ pad: CGFloat = 14) -> some View { padding(pad).background(Ink.cell, in: RoundedRectangle(cornerRadius: 16, style: .continuous)) }
    func midnight() -> some View { background(Ink.back.ignoresSafeArea()).foregroundStyle(Ink.text).toolbarBackground(Ink.back, for: .navigationBar) }
    /// A page of settings or text that scrolls.
    func page() -> some View { frame(maxWidth: 560).frame(maxWidth: .infinity).padding(.horizontal, 16).padding(.bottom, 20) }
}

/// A big tappable row on a game's front page.
struct MenuRow: View {
    var icon: String, title: String, note: String, badge: String? = nil, main = false
    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon).font(.system(size: 21, weight: .semibold)).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(.headline, design: .rounded))
                Text(note).font(.system(.subheadline, design: .rounded)).foregroundStyle(main ? Ink.on.opacity(0.75) : Ink.dim)
            }
            Spacer(minLength: 0)
            if let badge { Text(badge).font(.soft(14, .semibold)).padding(.horizontal, 9).padding(.vertical, 4).background(Ink.warn, in: Capsule()).foregroundStyle(Color(0x2B1D00)) }
            Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).opacity(0.6)
        }
        .multilineTextAlignment(.leading).padding(16).frame(maxWidth: .infinity, minHeight: 68)
        .foregroundStyle(main ? Ink.on : Ink.text)
        .background(main ? Ink.purple : Ink.cell, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(Rectangle())
    }
}
struct Press: ButtonStyle { func makeBody(configuration c: Configuration) -> some View { c.label.scaleEffect(c.isPressed ? 0.98 : 1).opacity(c.isPressed ? 0.85 : 1).animation(.easeOut(duration: 0.12), value: c.isPressed) } }

struct Choice<T: Hashable>: View {
    var title: String, list: [(T, String)]; @Binding var pick: T
    init(_ title: String, _ list: [(T, String)], _ pick: Binding<T>) { self.title = title; self.list = list; _pick = pick }
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(title).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
            Picker(title, selection: $pick) { ForEach(list, id: \.0) { Text($0.1).tag($0.0) } }.pickerStyle(.segmented)
        }
    }
}
struct Switch: View {
    var title: String, note: String; @Binding var on: Bool
    init(_ title: String, _ note: String, _ on: Binding<Bool>) { self.title = title; self.note = note; _on = on }
    var body: some View {
        Toggle(isOn: $on) {
            VStack(alignment: .leading, spacing: 2) { Text(title).font(.system(.body, design: .rounded).weight(.medium)); Text(note).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim) }
        }.tint(Ink.go)
    }
}
struct NameField: View {
    @Binding var name: String; var label = "Your name"; var limit = 12; var done: () -> Void = {}
    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(label).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim)
            TextField("Name", text: $name).textContentType(.nickname).autocorrectionDisabled().submitLabel(.go).onSubmit(done).font(.system(.title3, design: .rounded)).padding(14).background(Ink.raise, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .onChange(of: name) { v in if v.count > limit { name = String(v.prefix(limit)) } }
        }
    }
}

/// Who's playing, with their score and whose go it is.
struct SideCard<Badge: View>: View {
    var name: String, note: String, score: Int?, on: Bool, off: Bool, tint: Color; @ViewBuilder var badge: Badge
    var body: some View {
        HStack(spacing: 11) {
            badge.frame(width: 28, height: 28)
            Text(name).font(.system(.body, design: .rounded).weight(.semibold)).foregroundStyle(tint).lineLimit(1)
            Spacer(minLength: 4)
            if !note.isEmpty { Text(note).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).monospacedDigit() }
            if let score { Text("\(score)").font(.soft(21, .bold)).monospacedDigit().frame(minWidth: 20) }
        }
        .padding(.horizontal, 13).frame(minHeight: 48).background(Ink.cell, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(on ? tint : .clear, lineWidth: 2))
        .opacity(off ? 0.5 : 1).animation(.easeOut(duration: 0.2), value: on).accessibilityElement(children: .combine)
    }
}
struct SayLine: View {
    var line: (text: String, warn: Bool)
    var body: some View { Text(line.text.isEmpty ? " " : line.text).font(.system(.body, design: .rounded).weight(.medium)).foregroundStyle(line.warn ? Ink.warn : Ink.text).lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center).frame(maxWidth: .infinity, minHeight: 26) }
}
/// Shrinks as the time for a move runs out.
struct TimeBar: View {
    var due: Double, total: Double, running: Bool
    var body: some View {
        TimelineView(.periodic(from: .now, by: running ? 0.1 : 60)) { _ in
            let f = running ? max(0, min(1, (due - uptime()) / total)) : 0
            GeometryReader { g in Capsule().fill(Ink.raise); Capsule().fill(f < 0.25 ? Ink.warn : Ink.purple).frame(width: g.size.width * f) }
        }.frame(height: 6).accessibilityHidden(true)
    }
}
struct EndPanel: View {
    var end: End
    var body: some View {
        VStack(spacing: 10) {
            Text(end.title).font(.system(.title, design: .rounded).weight(.bold)).multilineTextAlignment(.center)
            if end.stars > 0 { Stars(n: end.stars, size: 26) }
            if !end.sub.isEmpty { Text(end.sub).font(.system(.body, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true) }
            HStack(spacing: 9) {
                if let o = end.other { Button(o.title, action: o.go).pill() }
                Button(end.main.title, action: end.main.go).pill(.go)
            }
        }.frame(maxWidth: .infinity).panel(16).transition(.move(edge: .bottom).combined(with: .opacity))
    }
}
struct Stars: View {
    var n: Int, size: CGFloat = 12
    var body: some View { HStack(spacing: size * 0.18) { ForEach(0..<3, id: \.self) { Image(systemName: $0 < n ? "star.fill" : "star").font(.system(size: size)).foregroundStyle($0 < n ? Ink.warn : Ink.line) } }.accessibilityLabel("\(n) of 3 stars") }
}
struct Cross: Shape {
    func path(in r: CGRect) -> Path { var p = Path(); p.move(to: r.origin); p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.move(to: CGPoint(x: r.maxX, y: r.minY)); p.addLine(to: CGPoint(x: r.minX, y: r.maxY)); return p }
}
/// A cross or a nought.
struct Mark: View {
    var p: Int, weight: CGFloat = 0.16
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height), w = s * weight, style = StrokeStyle(lineWidth: w, lineCap: .round)
            Group { if p == 0 { Cross().stroke(Ink.side(0), style: style).padding(w * 0.9) } else { Circle().stroke(Ink.side(1), style: style).padding(w * 0.6) } }.frame(width: s, height: s).position(x: g.size.width / 2, y: g.size.height / 2)
        }
    }
}
struct Crown: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path(); let pts: [(CGFloat, CGFloat)] = [(0, 0.14), (0.25, 0.46), (0.5, 0), (0.75, 0.46), (1, 0.14), (0.88, 1), (0.12, 1)]
        for (i, v) in pts.enumerated() { let q = CGPoint(x: r.minX + v.0 * r.width, y: r.minY + v.1 * r.height); if i == 0 { p.move(to: q) } else { p.addLine(to: q) } }
        p.closeSubpath(); return p
    }
}
/// A round checkers piece, patterned differently for each side.
struct Disc: View {
    var p: Int, king = false
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height), a = Ink.side(p), b = Color.black.opacity(0.38)
            ZStack {
                Circle().fill(p == 0 ? Color(0x6A48D6) : Color(0x2187BE)).frame(width: s * 0.88, height: s * 0.88).offset(y: s * 0.03)
                Circle().fill(a).frame(width: s * 0.84, height: s * 0.84)
                if p == 0 { Circle().stroke(b, lineWidth: s * 0.04).frame(width: s * 0.58, height: s * 0.58) } else { Circle().stroke(b, style: StrokeStyle(lineWidth: s * 0.05, lineCap: .round, dash: [s * 0.01, s * 0.0905])).frame(width: s * 0.64, height: s * 0.64) }
                if king { Crown().fill(Ink.back).frame(width: s * 0.4, height: s * 0.31) } else if p == 0 { Circle().stroke(b, lineWidth: s * 0.04).frame(width: s * 0.34, height: s * 0.34) } else { Circle().fill(b).frame(width: s * 0.24, height: s * 0.24) }
            }.frame(width: g.size.width, height: g.size.height)
        }.accessibilityHidden(true)
    }
}

/// Short messages at the top of the screen.
final class Toaster: ObservableObject {
    static let shared = Toaster()
    @Published var text: String?
    private var n = 0
    func show(_ t: String) {
        n += 1; let k = n
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { text = t }
        UIAccessibility.post(notification: .announcement, argument: t)
        after(2.8) { if k == self.n { withAnimation(.easeIn(duration: 0.2)) { self.text = nil } } }
    }
}
struct ToastView: View {
    @ObservedObject var t = Toaster.shared
    var body: some View {
        if let s = t.text {
            Text(s).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(Ink.back).multilineTextAlignment(.center).padding(.horizontal, 18).padding(.vertical, 12)
                .background(Ink.text, in: Capsule()).padding(.horizontal, 24).padding(.top, 6).transition(.move(edge: .top).combined(with: .opacity)).allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}
/// How to play, as titled paragraphs.
struct Rules: View {
    struct Part: Identifiable { var id: String { t }; var t: String, d: String }
    var title: String, parts: [Part]
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(parts) { p in VStack(alignment: .leading, spacing: 4) { Text(p.t).font(.system(.headline, design: .rounded)); Text(p.d).font(.system(.body, design: .rounded)).foregroundStyle(Ink.dim) }.fixedSize(horizontal: false, vertical: true) }
                }.page().padding(.top, 8)
            }.midnight().navigationTitle(title).navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }.presentationDetents([.large, .medium])
    }
}
