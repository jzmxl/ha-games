import SwiftUI

/// The look everything has: Midnight, Real wood or Neon. The colours come from the same file as the web version.
final class Skin: ObservableObject {
    struct Palette {
        var back = Color(0x12131F), cell = Color(0x1E2033), raise = Color(0x2A2D47), line = Color(0x3A3E60), text = Color(0xE9E8FF), dim = Color(0xA9AACB)
        var x = Color(0xA58BFF), on = Color(0x140A33), warn = Color(0xFFC861), good = Color(0x6FE0A8), bad = Color(0xFF8A9B), six = [Color(0xA58BFF), Color(0x5CC8FF), Color(0x5FE0A8), Color(0xFFC861), Color(0xF58DB8), Color(0xFF9A62)]
        init() {}
        init(_ j: JSON) {
            let u = j["ui"]; func c(_ k: String, _ d: Color) -> Color { u[k].str.flatMap(Skin.number).map { Color($0) } ?? d }
            back = c("bg", back); cell = c("cell", cell); raise = c("raise", raise); line = c("line", line); text = c("ink", text); dim = c("dim", dim); x = c("x", x); on = c("on", on); warn = c("warn", warn); good = c("good", good); bad = c("bad", bad)
            let s = (j["six"].arr ?? []).compactMap { $0.str.flatMap(Skin.number) }.map { Color($0) }; if s.count == 6 { six = s }
        }
    }
    static let order = [("midnight", "Midnight", "Glossy purple, softly lit"), ("wood", "Real wood", "Polished boards, brass and ivory"), ("neon", "Neon", "Glowing pieces on black glass")]
    static let shared = Skin()
    /// What everything draws with now.
    private(set) static var now = Palette()
    private(set) static var detail = JSON.null
    static var name: String { shared.name }
    static var flat: Bool { shared.flat }
    @Published private(set) var name: String
    @Published var flat: Bool { didSet { Store.set("flat", flat ? "1" : nil) } }
    private init() {
        name = Store.string("look") ?? "midnight"; flat = Store.string("flat") != nil
        if !Skin.order.contains(where: { $0.0 == name }) { name = "midnight" }
    }
    func wear(_ n: String? = nil) {
        let n = Skin.order.contains { $0.0 == n } ? n : nil; if let n { Store.set("look", n) }
        let k = n ?? name; Skin.detail = Skin.sheet(k); Skin.now = Palette(Skin.detail); Kit.wear(k); GamesApp.dress(); if k != name { name = k }
    }
    static func sheet(_ k: String) -> JSON { JSON(Engine.shared.table("look", [k])) ?? .null }
    static func number(_ s: String) -> UInt32? { s.hasPrefix("#") ? UInt32(s.dropFirst(), radix: 16) : nil }
}

/// A small board in a look's own colours, for choosing one.
struct Swatch: View {
    var look: String
    var body: some View {
        let j = Skin.sheet(look), p = Skin.Palette(j), wood: [String: UInt32] = ["maple": 0xD9B37E, "walnut": 0x6E3F20]
        let ink = { (k: String) -> Color in let s = j["ink"][k].str ?? ""; return Color(wood[s] ?? Skin.number(s) ?? 0) }
        return Canvas { g, size in
            g.scaleBy(x: size.width / 90, y: size.height / 60); g.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: 90, height: 60), cornerRadius: 10), with: .color(p.back))
            for i in 0..<12 { g.fill(Path(CGRect(x: 9 + i % 6 * 12, y: 34 + i / 6 * 10, width: 12, height: 10)), with: .color(ink((i + i / 6) % 2 == 1 ? "dark" : "light"))) }
            for i in 0..<4 {
                let x = 18 + CGFloat(i) * 18, c = GraphicsContext.Shading.color(p.six[i]); g.fill(Path(ellipseIn: CGRect(x: x - 4.5, y: 9, width: 9, height: 9)), with: c)
                var b = Path(); b.move(to: CGPoint(x: x - 2, y: 17)); b.addLine(to: CGPoint(x: x + 2, y: 17)); b.addLine(to: CGPoint(x: x + 6.5, y: 32)); b.addLine(to: CGPoint(x: x - 6.5, y: 32)); b.closeSubpath(); g.fill(b, with: c)
            }
        }.frame(width: 90, height: 60).accessibilityHidden(true)
    }
}
struct LookRow: View {
    var look: (String, String, String), on: Bool, pick: () -> Void
    var body: some View {
        Button(action: pick) {
            HStack(spacing: 14) {
                Swatch(look: look.0)
                VStack(alignment: .leading, spacing: 2) { Text(look.1).font(.system(.headline, design: .rounded)).foregroundStyle(Ink.text); Text(look.2).font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim) }.multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if on { Image(systemName: "checkmark").font(.system(size: 17, weight: .bold)).foregroundStyle(Ink.purple) }
            }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityElement(children: .ignore).accessibilityLabel(look.1).accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
    }
}
