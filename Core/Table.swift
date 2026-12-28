import Foundation

/// Someone at the table.
public struct Folk: Equatable { public var pid: String, name: String, t: Double, q: JSON }

public enum Code {
    public static func fresh() -> String { let a = Array("BCDFGHJKLMNPQRSTVWXZ"); return String((0..<4).map { _ in a.randomElement()! }) }
    public static func clean(_ s: String) -> String? {
        let t = s.uppercased().unicodeScalars.filter { $0.value >= 65 && $0.value <= 90 }
        return t.count == 4 ? String(String.UnicodeScalarView(t)) : nil
    }
}

/// The live table: shares my small object and keeps everyone else's. Matches the
/// `dial` function in the web games, so phones and browsers can sit together.
public final class Table {
    public let path: String
    public private(set) var code: String
    public private(set) var up = false
    public var saved: JSON = .null
    public var onTick: () -> Void = {}
    public var onRefused: (String) -> Void = { _ in }
    public var onCode: (String) -> Void = { _ in }
    private var peers: [(id: String, q: [String: JSON])] = []
    private var my: [String: JSON] = [:]
    private var me = "", fresh: Bool, shut = false, tries = 0, wire: Wire?, waiting = 0, watch: NSObjectProtocol?

    public init(path: String, code: String, fresh: Bool) {
        self.path = path; self.code = code; self.fresh = fresh
        watch = NotificationCenter.default.addObserver(forName: Host.woke, object: nil, queue: nil) { [weak self] n in
            guard let self, !self.shut, !self.up || (n.object as? Double ?? 99) > 8 else { return }
            self.connect()
        }
    }
    deinit { if let watch { NotificationCenter.default.removeObserver(watch) }; wire?.close() }

    public var folks: [Folk] {
        var order: [String] = [], got: [String: Folk] = [:]
        for p in peers {
            guard p.q["on"] == .bool(true), let pid = p.q["pid"]?.str, pid.count < 20 else { continue }
            if got[pid] == nil { order.append(pid) }
            got[pid] = Folk(pid: pid, name: nice(p.q["name"]?.str), t: p.q["t"]?.double ?? 0, q: .obj(p.q))
        }
        return order.compactMap { got[$0] }.sorted { $0.t != $1.t ? $0.t < $1.t : $0.pid < $1.pid }
    }

    public func connect() {
        guard !shut else { return }
        waiting += 1; up = false
        let old = wire; wire = nil
        old?.onText = nil; old?.onClose = nil; old?.close()
        let w = Host.wire(); wire = w
        w.onText = { [weak self, weak w] t in guard let self, let w, w === self.wire else { return }; self.heard(t) }
        w.onClose = { [weak self, weak w] c in guard let self, let w, w === self.wire else { return }; self.closed(c) }
        w.open(Host.socket("/\(path)/table?t=\(code)\(fresh ? "&new=1" : "")"))
    }
    private func heard(_ text: String) {
        guard !shut, let m = JSON(text) else { return }
        if let id = m["me"].str {
            peers = (m["all"].obj ?? [:]).sorted { $0.key < $1.key }.map { ($0.key, $0.value.obj ?? [:]) }
            me = id; peers.append((id, my)); saved = m["game"]
            up = true; fresh = false; tries = 0
            send(my)
        } else if let id = m["id"].str {
            if m["gone"].int == 1 { peers.removeAll { $0.id == id } } else if let set = m["set"].obj {
                var o = peers.first { $0.id == id }?.q ?? [:]
                for (k, v) in set { if v.isNull { o[k] = nil } else { o[k] = v } }
                peers.removeAll { $0.id == id }; peers.append((id, o))
            }
        }
        onTick()
    }
    private func closed(_ c: Int) {
        guard !shut else { return }
        up = false
        if c == 4001 { code = Code.fresh(); onCode(code); return connect() }
        if c == 4002 || c == 4003 { return onRefused(c == 4002 ? "That table is full. Try another one." : "That code doesn't look right.") }
        waiting += 1; let w = waiting
        after(min(5, 0.4 * pow(2, Double(tries)))) { [weak self] in guard let self, w == self.waiting else { return }; self.connect() }
        tries += 1
        onTick()
    }
    private func send(_ p: [String: JSON]) { if up { wire?.send(JSON.obj(p).text) } }
    public func share(_ p: [String: JSON]) {
        for (k, v) in p { if v.isNull { my[k] = nil } else { my[k] = v } }
        if let i = peers.firstIndex(where: { $0.id == me }) { peers[i].q = my }
        send(p)
    }
    public func close() { shut = true; waiting += 1; onTick = {}; let w = wire; wire = nil; w?.onClose = nil; w?.onText = nil; w?.close() }
}

/// Keeps your place in the queue if the app is closed for a moment.
public func seatTime(_ game: String, _ code: String) -> Int {
    let s = Store.json("seat_" + game); var t = now()
    if s["code"].str == code, let v = s["t"].int, t - v < 600_000 { t = v }
    Store.set("seat_" + game, .obj(["code": .str(code), "t": .int(t)]))
    return t
}
public func myId(_ game: String) -> String {
    if let v = Store.string("pid_" + game) { return v }
    let v = uid(); Store.set("pid_" + game, v); return v
}
