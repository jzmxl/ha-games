import Foundation

/// A small JSON value. The web games check for things like `null` being present,
/// so this keeps exact control over what is sent.
public enum JSON: Equatable {
    case null, bool(Bool), int(Int), num(Double), str(String), arr([JSON]), obj([String: JSON])

    public subscript(_ key: String) -> JSON { if case .obj(let o) = self { return o[key] ?? .null }; return .null }
    public subscript(_ i: Int) -> JSON { if case .arr(let a) = self, a.indices.contains(i) { return a[i] }; return .null }
    public var int: Int? {
        switch self {
        case .int(let v): return v
        case .num(let d) where d == d.rounded() && abs(d) < 9e15: return Int(d)
        default: return nil
        }
    }
    public var double: Double? {
        switch self {
        case .int(let v): return Double(v)
        case .num(let d): return d
        default: return nil
        }
    }
    public var str: String? { if case .str(let s) = self { return s }; return nil }
    public var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    public var arr: [JSON]? { if case .arr(let a) = self { return a }; return nil }
    public var obj: [String: JSON]? { if case .obj(let o) = self { return o }; return nil }
    public var isNull: Bool { self == .null }
    /// Every item as a whole number in a range, or nil if anything isn't.
    public func ints(_ range: ClosedRange<Int>) -> [Int]? {
        guard let a = arr else { return nil }
        var out: [Int] = []; out.reserveCapacity(a.count)
        for x in a { guard let v = x.int, range.contains(v) else { return nil }; out.append(v) }
        return out
    }
    public func int(in range: ClosedRange<Int>) -> Int? { int.flatMap { range.contains($0) ? $0 : nil } }
    public static func ints(_ a: [Int]) -> JSON { .arr(a.map { .int($0) }) }
    public static func maybe(_ v: Int?) -> JSON { v.map { .int($0) } ?? .null }

    // MARK: writing
    public var text: String { var s = ""; write(&s); return s }
    private func write(_ s: inout String) {
        switch self {
        case .null: s += "null"
        case .bool(let b): s += b ? "true" : "false"
        case .int(let v): s += String(v)
        case .num(let d): s += d.isFinite ? (d == d.rounded() && abs(d) < 9e15 ? String(Int(d)) : "\(d)") : "null"
        case .str(let t): JSON.quote(t, &s)
        case .arr(let a):
            s += "["
            for (i, v) in a.enumerated() { if i > 0 { s += "," }; v.write(&s) }
            s += "]"
        case .obj(let o):
            s += "{"
            for (i, k) in o.keys.sorted().enumerated() { if i > 0 { s += "," }; JSON.quote(k, &s); s += ":"; o[k]!.write(&s) }
            s += "}"
        }
    }
    private static func quote(_ t: String, _ s: inout String) {
        s += "\""
        for u in t.unicodeScalars {
            switch u {
            case "\"": s += "\\\""
            case "\\": s += "\\\\"
            case "\n": s += "\\n"
            case "\r": s += "\\r"
            case "\t": s += "\\t"
            default:
                if u.value < 0x20 { let h = String(u.value, radix: 16); s += "\\u" + String(repeating: "0", count: 4 - h.count) + h } else { s.unicodeScalars.append(u) }
            }
        }
        s += "\""
    }

    // MARK: reading
    public init?(_ text: String) { self.init(bytes: Array(text.utf8)) }
    public init?(data: Data) { self.init(bytes: Array(data)) }
    private init?(bytes: [UInt8]) {
        var p = Reader(b: bytes)
        guard let v = p.value(0) else { return nil }
        p.space()
        guard p.i == bytes.count else { return nil }
        self = v
    }
    private struct Reader {
        let b: [UInt8]; var i = 0
        mutating func space() { while i < b.count, b[i] == 32 || b[i] == 10 || b[i] == 13 || b[i] == 9 { i += 1 } }
        mutating func eat(_ c: UInt8) -> Bool { space(); if i < b.count, b[i] == c { i += 1; return true }; return false }
        mutating func word(_ w: StaticString, _ v: JSON) -> JSON? {
            let n = w.utf8CodeUnitCount
            guard i + n <= b.count, (0..<n).allSatisfy({ b[i + $0] == w.utf8Start[$0] }) else { return nil }
            i += n; return v
        }
        mutating func value(_ depth: Int) -> JSON? {
            guard depth < 40 else { return nil }
            space()
            guard i < b.count else { return nil }
            switch b[i] {
            case UInt8(ascii: "n"): return word("null", .null)
            case UInt8(ascii: "t"): return word("true", .bool(true))
            case UInt8(ascii: "f"): return word("false", .bool(false))
            case UInt8(ascii: "\""): return string().map { .str($0) }
            case UInt8(ascii: "["):
                i += 1; var a: [JSON] = []
                if eat(UInt8(ascii: "]")) { return .arr(a) }
                repeat { guard let v = value(depth + 1) else { return nil }; a.append(v) } while eat(UInt8(ascii: ","))
                return eat(UInt8(ascii: "]")) ? .arr(a) : nil
            case UInt8(ascii: "{"):
                i += 1; var o: [String: JSON] = [:]
                if eat(UInt8(ascii: "}")) { return .obj(o) }
                repeat {
                    space()
                    guard i < b.count, b[i] == UInt8(ascii: "\""), let k = string(), eat(UInt8(ascii: ":")), let v = value(depth + 1) else { return nil }
                    o[k] = v
                } while eat(UInt8(ascii: ","))
                return eat(UInt8(ascii: "}")) ? .obj(o) : nil
            default: return number()
            }
        }
        mutating func number() -> JSON? {
            let s = i; var whole = true
            while i < b.count {
                let c = b[i]
                if c >= 48 && c <= 57 || c == 45 || c == 43 { i += 1 } else if c == 46 || c == 101 || c == 69 { whole = false; i += 1 } else { break }
            }
            guard i > s, let t = String(bytes: b[s..<i], encoding: .utf8) else { return nil }
            if whole, let v = Int(t) { return .int(v) }
            return Double(t).map { .num($0) }
        }
        mutating func string() -> String? {
            i += 1; var out: [UInt8] = []
            while i < b.count {
                let c = b[i]; i += 1
                if c == UInt8(ascii: "\"") { return String(decoding: out, as: UTF8.self) }
                guard c == UInt8(ascii: "\\") else { out.append(c); continue }
                guard i < b.count else { return nil }
                let e = b[i]; i += 1
                switch e {
                case UInt8(ascii: "n"): out.append(10)
                case UInt8(ascii: "r"): out.append(13)
                case UInt8(ascii: "t"): out.append(9)
                case UInt8(ascii: "b"): out.append(8)
                case UInt8(ascii: "f"): out.append(12)
                case UInt8(ascii: "u"):
                    guard var u = hex() else { return nil }
                    if u >= 0xD800, u < 0xDC00, i + 1 < b.count, b[i] == UInt8(ascii: "\\"), b[i + 1] == UInt8(ascii: "u") {
                        i += 2
                        guard let lo = hex() else { return nil }
                        u = lo >= 0xDC00 && lo < 0xE000 ? 0x10000 + (u - 0xD800) << 10 + (lo - 0xDC00) : 0xFFFD
                    }
                    out.append(contentsOf: Array(String(Unicode.Scalar(u) ?? "\u{FFFD}").utf8))
                default: out.append(e)
                }
            }
            return nil
        }
        mutating func hex() -> UInt32? {
            guard i + 4 <= b.count, let t = String(bytes: b[i..<i + 4], encoding: .utf8), let v = UInt32(t, radix: 16) else { return nil }
            i += 4; return v
        }
    }
}
