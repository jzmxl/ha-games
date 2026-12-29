import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
#if canImport(Combine)
import Combine
/// Something on screen. `poke()` redraws whatever is watching it.
open class Live: ObservableObject {
    public var onChange: (() -> Void)?
    public init() {}
    public func poke() { objectWillChange.send(); onChange?() }
}
#else
open class Live {
    public var onChange: (() -> Void)?
    public init() {}
    public func poke() { onChange?() }
}
#endif

/// Sounds and taps, played by the app.
public enum Fx { case place, jump, crown, card, bad, win, lose, lock, knock(Double), tick, dice, dart, splash, boom, pot, deal, turn
    /// One of the recorded sounds, and how hard it lands.
    case hit(String, Double) }

/// One live connection. All callbacks arrive on the main thread.
public protocol Wire: AnyObject {
    var onText: ((String) -> Void)? { get set }
    /// The close code, or 0 if the connection just broke.
    var onClose: ((Int) -> Void)? { get set }
    func open(_ url: URL)
    func send(_ text: String)
    func close()
}

/// What the app plugs in.
public enum Host {
    public static var wire: () -> Wire = { fatalError("no connection set") }
    public static var fx: (Fx) -> Void = { _ in }
    public static var toast: (String) -> Void = { _ in }
    public static let home = "https://ha.jzmxl.co.uk"
    public static var base: String {
        get { Store.string("server") ?? home }
        set { Store.set("server", newValue == home ? nil : newValue) }
    }
    public static func link(_ path: String) -> URL { URL(string: base + path) ?? URL(string: home + path)! }
    public static func socket(_ path: String) -> URL {
        let b = base.hasPrefix("http://") ? "ws://" + base.dropFirst(7) : "wss://" + base.replacingOccurrences(of: "https://", with: "")
        return URL(string: b + path) ?? link(path)
    }
    /// Turns what someone typed into an address, or nil if it can't be one.
    public static func tidy(_ s: String) -> String? {
        var t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { return home }
        if !t.lowercased().hasPrefix("http://") && !t.lowercased().hasPrefix("https://") { t = "https://" + t }
        guard let u = URLComponents(string: t), let h = u.host, !h.isEmpty, let scheme = u.scheme?.lowercased() else { return nil }
        return "\(scheme)://\(h)" + (u.port.map { ":\($0)" } ?? "")
    }
    public static let woke = Notification.Name("ha-games-woke") // object: seconds away, as Double
}

public enum Store {
    public static var box = UserDefaults.standard
    public static func string(_ k: String) -> String? { box.string(forKey: k) }
    public static func set(_ k: String, _ v: String?) { if let v { box.set(v, forKey: k) } else { box.removeObject(forKey: k) } }
    public static func json(_ k: String) -> JSON { string(k).flatMap { JSON($0) } ?? .null }
    public static func set(_ k: String, _ v: JSON) { set(k, v.text) }
    public static var name: String { get { string("name") ?? "" } set { set("name", newValue) } }
    /// The last online table, for "Carry on".
    public static func remember(_ game: String, _ code: String?) {
        if let code { set("last", .obj(["game": .str(game), "code": .str(code), "at": .int(now())])) } else if json("last")["game"].str == game { set("last", nil as String?) }
    }
}

public func now() -> Int { Int(Date().timeIntervalSince1970 * 1000) }
public func uid() -> String { let a = Array("0123456789abcdefghijklmnopqrstuvwxyz"); return String((0..<8).map { _ in a.randomElement()! }) }
public func nice(_ s: String?) -> String { let t = String((s ?? "").trimmingCharacters(in: .whitespacesAndNewlines).prefix(12)); return t.isEmpty ? "Player" : t }
/// "A", "A and B", "A, B and C"
public func listed(_ a: [String]) -> String { a.count < 2 ? a.joined() : a.dropLast().joined(separator: ", ") + " and " + a.last! }

/// Runs something on the main thread every so often until it's let go.
public final class Ticker {
    private let source: DispatchSourceTimer
    public init(every s: Double, _ go: @escaping () -> Void) {
        source = DispatchSource.makeTimerSource(queue: .main)
        source.schedule(deadline: .now() + s, repeating: s, leeway: .milliseconds(5)); source.setEventHandler(handler: go); source.resume()
    }
    deinit { source.cancel() }
}
public func after(_ s: Double, _ go: @escaping () -> Void) { DispatchQueue.main.asyncAfter(deadline: .now() + s, execute: go) }

/// The panel at the end of a game.
public struct End {
    public struct Choice { public var title: String, go: () -> Void }
    public var title: String, sub = "", stars = 0, main: Choice, other: Choice? = nil
}
public func uptime() -> Double { ProcessInfo.processInfo.systemUptime }
