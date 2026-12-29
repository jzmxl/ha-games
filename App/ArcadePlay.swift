import SwiftUI
import JavaScriptCore

/// One copy of the shared game code, the same files the web version uses.
final class Engine {
    let js: JSContext
    static let files = ["base", "chess", "four", "cards", "ludo", "snakes", "darts", "carrom", "sea", "match", "art", "looks", "director", "scenes", "app", "table"]
    init() {
        js = JSContext()!; js.exceptionHandler = { _, e in print("game code:", e?.toString() ?? "", e?.objectForKeyedSubscript("stack")?.toString() ?? "") }
        js.evaluateScript("var native = {}")
        for f in Engine.files { if let u = Bundle.main.url(forResource: f, withExtension: "js", subdirectory: "Arcade") ?? Bundle.main.url(forResource: f, withExtension: "js"), let s = try? String(contentsOf: u, encoding: .utf8) { js.evaluateScript(s, withSourceURL: u) } }
    }
    @discardableResult func call(_ name: String, _ args: [Any] = []) -> JSValue? { js.objectForKeyedSubscript("A")?.objectForKeyedSubscript("app")?.invokeMethod(name, withArguments: args) }
    func text(_ name: String, _ args: [Any] = []) -> String { let v = call(name, args); return v?.isString == true ? v!.toString() : "null" }
    /// The 3D tables' side of the code.
    @discardableResult func table(_ name: String, _ args: [Any] = []) -> String { let v = js.objectForKeyedSubscript("A")?.objectForKeyedSubscript("T")?.invokeMethod(name, withArguments: args); return v?.isString == true ? v!.toString() : "" }
    /// Opens a table and gives back its number.
    func newTable(_ scene: String) -> Int { Int(js.objectForKeyedSubscript("A")?.objectForKeyedSubscript("T")?.invokeMethod("open", withArguments: [scene])?.toInt32() ?? 0) }
    /// The movement from the last `table` call.
    func numbers() -> [Float] {
        guard let v = js.objectForKeyedSubscript("A")?.objectForKeyedSubscript("T")?.objectForKeyedSubscript("keys"), let c = js.jsGlobalContextRef, let o = JSValueToObject(c, v.jsValueRef, nil) else { return [] }
        let n = JSObjectGetTypedArrayLength(c, o, nil); guard n > 0, let p = JSObjectGetTypedArrayBytesPtr(c, o, nil) else { return [] }
        return Array(UnsafeBufferPointer(start: p.assumingMemoryBound(to: Float.self), count: n))
    }
    func json(_ name: String, _ args: [Any] = []) -> JSON { JSON(text(name, args)) ?? .null }
    /// Lets the game code call something in the app. `f` has to be an @convention(block) closure.
    func give<Block>(_ name: String, _ f: Block) { js.objectForKeyedSubscript("native")?.setObject(unsafeBitCast(f, to: AnyObject.self), forKeyedSubscript: name as NSString) }

    /// For menus, drawings and small sums.
    static let shared = Engine()
    static let about: [String: ArcInfo] = Dictionary((shared.json("about").arr ?? []).map { ArcInfo($0) }.map { ($0.k, $0) }, uniquingKeysWith: { a, _ in a })
    static let art = shared.json("art")
    /// Bots think here, so the screen never stutters.
    private static let desk = DispatchQueue(label: "bot", qos: .userInitiated)
    private static var brain: Engine?
    static func think(_ q: String, _ done: @escaping (String) -> Void) {
        desk.async { let e = brain ?? Engine(); brain = e; let v = e.text("think", [q]); DispatchQueue.main.async { done(v) } }
    }
    static func options(_ k: String, _ o: JSON) -> JSON { shared.json("opts", [k, (o.obj == nil ? JSON.obj([:]) : o).text]) }
    static func saved(_ k: String) -> JSON { options(k, Store.json("arc_o_\(k)")) }
    static func save(_ k: String, _ o: JSON) { Store.set("arc_o_\(k)", o) }
}
extension JSON { func with(_ k: String, _ v: JSON) -> JSON { var o = obj ?? [:]; o[k] = v; return .obj(o) } }

/// A game in progress. The rules, bots and online tables live in the shared code; this passes things between it and the phone.
final class ArcadePlay: ObservableObject {
    struct Start { var kind = "bot", level = "medium", n = 2, code = "", fresh = false }
    let game: Game
    @Published private(set) var s = ArcSnap()
    /// The same as `s`, as the shared code wrote it.
    private(set) var raw = ""
    var code3: Engine { engine }
    var refused: (String) -> Void = { _ in }
    private var engine: Engine!, wires: [Int: Wire] = [:], dead = false, watch: NSObjectProtocol?, robot: Ticker?
    var k: String { game.rawValue }

    init(_ game: Game, _ start: Start) {
        self.game = game; let k = game.rawValue
        engine = Engine()
        let changed: @convention(block) () -> Void = { [weak self] in self?.refresh() }
        let fx: @convention(block) (String) -> Void = { [weak self] n in self?.noise(n) }
        let toast: @convention(block) (String) -> Void = { Host.toast($0) }
        let wait: @convention(block) (Double, Int) -> Void = { [weak self] ms, i in after(ms / 1000) { [weak self] in guard let self, !self.dead else { return }; self.engine.call("fire", [i]) } }
        let think: @convention(block) (String, Int) -> Void = { [weak self] q, i in Engine.think(q) { [weak self] v in guard let self, !self.dead else { return }; self.engine.call("thought", [i, v]) } }
        let store: @convention(block) (String) -> String = { Store.string("arc_\($0)") ?? "" }
        let keep: @convention(block) (String, String) -> Void = { Store.set("arc_\($0)", $1.isEmpty ? nil : $1) }
        let dial: @convention(block) (String, String, Bool, Int) -> Void = { [weak self] path, code, fresh, i in self?.dial(path, code, fresh, i) }
        let send: @convention(block) (Int, String) -> Void = { [weak self] i, t in self?.wires[i]?.send(t) }
        let hang: @convention(block) (Int) -> Void = { [weak self] i in self?.wires.removeValue(forKey: i)?.close() }
        engine.give("changed", changed); engine.give("fx", fx); engine.give("toast", toast); engine.give("after", wait); engine.give("think", think)
        engine.give("store", store); engine.give("keep", keep); engine.give("dial", dial); engine.give("send", send); engine.give("hang", hang)
        let o = Engine.saved(k)
        engine.call("begin", [JSON.obj(["k": .str(k), "kind": .str(start.kind), "o": o, "level": .str(start.level), "n": .int(start.n), "name": .str(nice(Store.name)), "code": .str(start.code), "fresh": .bool(start.fresh)]).text])
        refresh()
        watch = NotificationCenter.default.addObserver(forName: Host.woke, object: nil, queue: .main) { [weak self] n in self?.act("woke", [.num(((n.object as? Double) ?? 0) * 1000)]) }
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "auto") { robot = Ticker(every: 0.7) { [weak self] in guard let self, self.s.kind == "net" || self.s.m < 16 else { return }; self.engine.call("auto") } }
        #endif
    }
    deinit { watch.map(NotificationCenter.default.removeObserver) }

    private func dial(_ path: String, _ code: String, _ fresh: Bool, _ i: Int) {
        let w = Host.wire(); wires[i] = w
        w.onText = { [weak self] t in guard let self, !self.dead else { return }; self.engine.call("text", [i, t]) }
        w.onClose = { [weak self] c in guard let self, !self.dead else { return }; self.wires[i] = nil; self.engine.call("closed", [i, c]) }
        w.open(Host.socket("/play/\(path)/table?t=\(code)\(fresh ? "&new=1" : "")"))
    }
    private func refresh() {
        guard !dead else { return }
        let t = engine.text("snap"); guard let j = JSON(t) else { return }
        let x = ArcSnap(j)
        if !x.refused.isEmpty { let why = x.refused; dead = true; DispatchQueue.main.async { self.refused(why) }; return }
        if x.kind == "net", x.code != s.code { Store.remember(k, x.code) }
        raw = t
        s = x
    }
    private func noise(_ n: String) {
        let map: [String: Fx] = ["place": .place, "jump": .jump, "crown": .crown, "card": .card, "bad": .bad, "win": .win, "lose": .lose, "lock": .lock, "tick": .tick, "dice": .dice, "dart": .dart, "splash": .splash, "boom": .boom, "deal": .deal, "turn": .turn]
        // The 3D tables make these themselves, as things land.
        if game != .cards, ["place", "jump", "dice", "dart", "splash", "boom", "card"].contains(n) { return }
        if let f = map[n] { Host.fx(f) }
    }

    func act(_ name: String, _ args: [JSON] = []) { guard !dead else { return }; engine.call("act", [name, JSON.arr(args).text]) }
    func move(_ v: JSON) { act("move", [v]) }
    func set(_ o: JSON, bots: Int? = nil, level: String? = nil) { Engine.save(k, o); act("setting", [o, .int(bots ?? s.bots), level.map { .str($0) } ?? .null]) }
    /// When the time for this go runs out, on the phone's own clock.
    var due: Double { uptime() + (s.due - Double(now())) / 1000 }
    func leave() { act("leave"); if s.kind == "net" { Store.remember(k, nil) }; close() }
    func close() { guard !dead else { return }; act("close"); dead = true; robot = nil; wires.values.forEach { $0.close() }; wires = [:] }
}
