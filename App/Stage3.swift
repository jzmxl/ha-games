import SceneKit
import SwiftUI

/// The shapes and pictures the 3D tables are made from, prepared by the build from the same models as the web version.
enum Kit {
    struct Part: Decodable { var s: String, n: Int, v: Int, q: Int, i: Int, k: Int, w: Int, a: Float, b: Float, r: Double }
    static let root = Bundle.main.url(forResource: "bake", withExtension: nil, subdirectory: "Arcade") ?? Bundle.main.bundleURL.appendingPathComponent("Arcade/bake")
    private static let list: [String: [Part]] = (try? Data(contentsOf: root.appendingPathComponent("meshes.json"))).flatMap { try? JSONDecoder().decode([String: [Part]].self, from: $0) } ?? [:]
    private static let bytes = (try? Data(contentsOf: root.appendingPathComponent("meshes.bin"), options: .mappedIfSafe)) ?? Data()
    private static var shapes: [String: [SCNGeometry]] = [:], made: [String: SCNGeometry] = [:], mats: [String: SCNMaterial] = [:], look = ""

    static func parts(_ model: String) -> [Part] { list[model] ?? [] }
    static func wear(_ name: String) { guard look != name else { return }; look = name; made = [:]; mats = [:] }
    private static func shape(_ model: String) -> [SCNGeometry] {
        if let s = shapes[model] { return s }
        let s = parts(model).map { p -> SCNGeometry in
            var f = [Float](repeating: 0, count: p.n * 8)
            bytes.withUnsafeBytes { (raw: UnsafeRawBufferPointer) in
                let v = raw.baseAddress!.advanced(by: p.v).assumingMemoryBound(to: Int16.self), q = raw.baseAddress!.advanced(by: p.q).assumingMemoryBound(to: Int8.self), a = p.a / 32767, b = p.b / 32767
                for i in 0..<p.n {
                    let o = i * 8, j = i * 5, m = i * 3
                    f[o] = Float(v[j]) * a; f[o + 1] = Float(v[j + 1]) * a; f[o + 2] = Float(v[j + 2]) * a
                    let x = Float(q[m]), y = Float(q[m + 1]), z = Float(q[m + 2]), l = max(1, (x * x + y * y + z * z).squareRoot()); f[o + 3] = x / l; f[o + 4] = y / l; f[o + 5] = z / l
                    f[o + 6] = Float(v[j + 3]) * b; f[o + 7] = Float(v[j + 4]) * b
                }
            }
            let d = f.withUnsafeBufferPointer { Data(buffer: $0) }
            func source(_ s: SCNGeometrySource.Semantic, _ n: Int, _ at: Int) -> SCNGeometrySource { SCNGeometrySource(data: d, semantic: s, vectorCount: p.n, usesFloatComponents: true, componentsPerVector: n, bytesPerComponent: 4, dataOffset: at * 4, dataStride: 32) }
            let e = SCNGeometryElement(data: bytes.subdata(in: p.i..<p.i + p.k * p.w), primitiveType: .triangles, primitiveCount: p.k / 3, bytesPerIndex: p.w)
            return SCNGeometry(sources: [source(.vertex, 3, 0), source(.normal, 3, 3), source(.texcoord, 2, 6)], elements: [e])
        }
        shapes[model] = s; return s
    }
    static func geometry(_ model: String, _ i: Int, _ slot: String) -> SCNGeometry {
        let k = "\(model)/\(i)/\(slot)"; if let g = made[k] { return g }
        let g = shape(model)[i].copy() as! SCNGeometry; g.materials = [material(slot)]; made[k] = g; return g
    }
    static func picture(_ t: String) -> UIImage? {
        // White pieces are a capital letter, which a file name can't rely on.
        let n = t.hasPrefix("man:") && t.last!.isUppercase ? "man_white_" + t.suffix(1).lowercased() : t.replacingOccurrences(of: ":", with: "_"), f = root.appendingPathComponent(look).appendingPathComponent(n); return UIImage(contentsOfFile: f.appendingPathExtension("jpg").path) ?? UIImage(contentsOfFile: f.appendingPathExtension("png").path)
    }
    static func paint(_ hex: String?, _ k: CGFloat = 1) -> UIColor { let n = hex.flatMap(Skin.number) ?? 0xFFFFFF; return UIColor(red: CGFloat(n >> 16 & 255) / 255 * k, green: CGFloat(n >> 8 & 255) / 255 * k, blue: CGFloat(n & 255) / 255 * k, alpha: 1) }
    static func detail(_ slot: String) -> JSON { let m = Skin.detail["mats"]; return m[slot].isNull ? m["white"] : m[slot] }
    static func material(_ slot: String) -> SCNMaterial {
        if let m = mats[slot] { return m }
        let m = SCNMaterial(), neon = look == "neon", printed = slot.hasPrefix("tex:"), d = printed ? JSON.null : detail(slot)
        let image = printed ? picture(String(slot.dropFirst(4))) : d["t"].str.flatMap(picture)
        func set(_ p: SCNMaterialProperty, _ c: Any?) { p.contents = c; p.wrapS = .repeat; p.wrapT = .repeat; p.mipFilter = .linear; p.maxAnisotropy = 8 }
        if d["flat"].int == 1 {
            m.lightingModel = .constant; if let image { set(m.diffuse, image) } else { m.diffuse.contents = paint(d["c"].str) }
            m.transparency = CGFloat(d["o"].double ?? 1); m.writesToDepthBuffer = false; m.isDoubleSided = true
        } else {
            m.lightingModel = .physicallyBased; m.isDoubleSided = true
            if let image { set(m.diffuse, image); if let c = d["c"].str, c.uppercased() != "#FFFFFF" { m.multiply.contents = paint(c) } } else { m.diffuse.contents = paint(d["c"].str) }
            let dart = slot.hasPrefix("tex:dart"), coat = printed ? (dart ? 0 : neon ? 1 : 0.75) : d["l"].double ?? 0
            m.roughness.contents = NSNumber(value: printed ? (dart ? 0.85 : neon ? 0.16 : 0.34) : d["r"].double ?? 0.4); m.metalness.contents = NSNumber(value: d["m"].double ?? 0)
            m.clearCoat.contents = NSNumber(value: coat); m.clearCoatRoughness.contents = NSNumber(value: 0.14)
            if printed { if neon { set(m.emission, image); m.emission.intensity = 0.55 } } else if let e = d["e"].str { m.emission.contents = paint(e); m.emission.intensity = CGFloat(d["i"].double ?? 1) }
        }
        mats[slot] = m; return m
    }
    /// The glow around a neon piece.
    static func halo(_ hex: String, _ r: Double) -> SCNNode {
        let k = "halo/\(hex)/\(r)", n = SCNNode()
        if let g = made[k] { n.geometry = g } else {
            let g = SCNPlane(width: r * 4.2, height: r * 4.2), m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = picture("halo"); m.multiply.contents = paint(hex, 0.42); m.blendMode = .add; m.writesToDepthBuffer = false; g.materials = [m]; made[k] = g; n.geometry = g
        }
        n.position = SCNVector3(0, min(0.5, r * 0.7), 0); n.renderingOrder = 3; n.castsShadow = false; let c = SCNBillboardConstraint(); c.freeAxes = .all; n.constraints = [c]; return n
    }
}

/// A 3D table. It asks the shared game code what should be on it, then moves everything there.
final class Table3: ObservableObject {
    struct Thing { var id = "", m = "", t = "", p = SIMD3<Double>(), r = SIMD3<Double>(), s = 1.0, w: (Double, Double)? }
    /// How many are on screen. The boards make their own knocks, so the games don't need to.
    private(set) static var open = 0
    let view: StageView
    @Published private(set) var box: [Double] = []
    private(set) var tilt = 57.0, upright = false, things: [String: Thing] = [:]
    private let engine: Engine, id: Int
    private var held: (id: String, p: SIMD3<Double>)?, dead = false
    var noisy = true

    /// `engine` is a game's own copy of the code, or nil for a game whose rules live in the app.
    init(_ scene: String, _ e: Engine? = nil) {
        engine = e ?? .shared; id = engine.newTable(scene)
        Kit.wear(Skin.name); view = StageView(); Table3.open += 1
    }
    deinit { Table3.open -= 1; engine.table("close", [id]); view.stop() }

    func lens(_ size: CGSize) -> Lens? { box.count == 6 && size.width > 1 ? Lens(box: box, tilt: tilt, width: Double(size.width), height: Double(size.height)) : nil }
    /// Puts out what the game says. `v` is only for games whose rules live in the app.
    func show(_ snap: String = "", v: JSON? = nil, ui: [String: JSON] = [:], fresh: Bool = false) {
        guard !dead else { return }
        if !snap.isEmpty { engine.table("snap", [snap]) }
        var hand = ""; if let h = held { hand = JSON.arr([.str(h.id), .num(h.p.x), .num(h.p.y), .num(h.p.z)]).text; held = nil }
        take(engine.table("show", [id, v?.text ?? "", JSON.obj(ui).text, fresh || things.isEmpty, UIAccessibility.isReduceMotionEnabled, hand]), fresh: fresh || things.isEmpty)
    }
    /// Plays the last carrom shot. Returns how long it takes.
    func film() -> Double? {
        guard !dead, !UIAccessibility.isReduceMotionEnabled else { return nil }
        let s = engine.table("film", [id]); guard !s.isEmpty else { return nil }
        view.settle(); return take(s, fresh: true)
    }
    @discardableResult private func take(_ text: String, fresh: Bool) -> Double? {
        guard let j = JSON(text) else { return nil }
        let keys = engine.numbers(); func three(_ q: JSON) -> SIMD3<Double> { SIMD3(q[0].double ?? 0, q[1].double ?? 0, q[2].double ?? 0) }
        let list = (j["all"].arr ?? []).map { q in (Thing(id: q["i"].str ?? "", m: q["m"].str ?? "", t: q["t"].str ?? "", p: three(q["p"]), r: three(q["r"]), s: q["s"].double ?? 1, w: q["w"].arr == nil ? nil : (q["w"][0].double ?? 1, q["w"][1].double ?? 1)), q["n"].int == 1) }
        var runs: [String: [Float]] = [:]; for t in j["tr"].arr ?? [] { if let k = t[0].str, let o = t[1].int, let n = t[2].int, o + n * 8 <= keys.count { runs[k] = Array(keys[o..<o + n * 8]) } }
        things = Dictionary(list.map { ($0.0.id, $0.0) }, uniquingKeysWith: { _, b in b })
        let b = (j["box"].arr ?? []).compactMap(\.double), up = j["flat"].bool == true && Skin.flat ? 89.4 : j["up"].double ?? 57; upright = j["flat"].bool == false; tilt = up; if b.count == 6, b != box { box = b }
        view.frame3(b, up, upright)
        view.show(list, gone: (j["gone"].arr ?? []).map { ($0[0].str ?? "", $0[1].double ?? 0) }, runs: runs, fresh: fresh)
        if noisy { for e in j["ev"].arr ?? [] { let n = e[1].str ?? "", p = e[2].double ?? 0.6; view.later(e[0].double ?? 0) { Host.fx(.hit(n, p)) } } }
        return j["d"].double
    }
    /// Which piece stands at a spot.
    func piece(_ x: Double, _ z: Double) -> String? { things.values.first { $0.id.hasPrefix("m") && abs($0.p.x - x) < 0.01 && abs($0.p.z - z) < 0.01 }?.id }
    func hold(_ id: String, _ x: Double, _ y: Double, _ z: Double) { held = (id, SIMD3(x, y, z)); view.hold(id, SIMD3(x, y, z)) }
    var hand: SIMD3<Double>? { held?.p }
    func close() { dead = true; view.stop() }
}

/// Draws a table. It only redraws while something moves.
final class StageView: SCNView {
    private struct Run { var k: [Float], t0: Double, i = 0, end = false }
    private let world = SCNScene(), eye = SCNNode(), key = SCNNode(), rim = SCNNode()
    private var nodes: [String: SCNNode] = [:], kinds: [String: String] = [:], runs: [String: Run] = [:], rest: [String: Table3.Thing] = [:], link: CADisplayLink?, queue: [(at: Double, n: Int, f: () -> Void)] = [], count = 0
    private var box: [Double] = [], tilt = 57.0, laid = CGSize.zero

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: 320, height: 300), options: nil)
        scene = world; backgroundColor = UIColor(Ink.back); world.background.contents = UIColor(Ink.back); antialiasingMode = .multisampling4X; autoenablesDefaultLighting = false; preferredFramesPerSecond = 60; isUserInteractionEnabled = false; rendersContinuously = false
        let l = Skin.detail["light"], c = SCNCamera(); c.fieldOfView = 28; c.projectionDirection = .vertical; c.zNear = 1; c.zFar = 90; eye.camera = c; world.rootNode.addChildNode(eye); pointOfView = eye
        let k = SCNLight(); k.type = .directional; k.color = Kit.paint(l["keyc"].str); k.intensity = CGFloat((l["key"].double ?? 2.6) / .pi * 860)
        k.castsShadow = true; k.shadowMode = .forward; k.shadowMapSize = CGSize(width: 2048, height: 2048); k.shadowSampleCount = 16; k.shadowRadius = 4; k.shadowColor = UIColor(white: 0, alpha: 0.85); k.shadowBias = 4; k.automaticallyAdjustsShadowProjection = false; k.maximumShadowDistance = 100; key.light = k; world.rootNode.addChildNode(key)
        let r = SCNLight(); r.type = .directional; r.color = Kit.paint(l["rimc"].str); r.intensity = CGFloat((l["rim"].double ?? 0.9) / .pi * 1000); rim.light = r; world.rootNode.addChildNode(rim)
    }
    required init?(coder: NSCoder) { nil }
    private final class Beat: NSObject { weak var v: StageView?; init(_ v: StageView) { self.v = v }; @objc func tick(_ l: CADisplayLink) { if let v { v.tick() } else { l.invalidate() } } }
    private func now(_ f: () -> Void) { SCNTransaction.begin(); SCNTransaction.animationDuration = 0; SCNTransaction.disableActions = true; f(); SCNTransaction.commit() }

    func frame3(_ b: [Double], _ up: Double, _ upright: Bool) {
        guard b.count == 6, b != box || up != tilt else { return }
        box = b; tilt = up; laid = .zero
        let R = max(b[1] - b[0], b[5] - b[4], b[3] - b[2]) * 0.62, m = SIMD3((b[0] + b[1]) / 2, (b[2] + b[3]) / 2, (b[4] + b[5]) / 2)
        now {
            let l = key.light!; l.orthographicScale = CGFloat(R); l.zNear = 0.1; l.zFar = CGFloat(R * 6)
            key.position = SCNVector3(m.x - R * 0.9, m.y + (upright ? R * 1.3 : R * 2.4), m.z + (upright ? R * 2.2 : R * 0.75)); key.look(at: SCNVector3(m.x, m.y, m.z))
            rim.position = SCNVector3(R, R * 0.8, upright ? R : -R * 1.2); rim.look(at: SCNVector3(0, 0, 0))
            // From above, use the room turned so its lamps aren't mirrored in the middle of the board.
            let e = CGFloat(Skin.detail["light"]["env"].double ?? 0.42) * 0.72; world.lightingEnvironment.contents = Kit.root.appendingPathComponent(up > 89 ? "above.hdr" : "room.hdr"); world.lightingEnvironment.intensity = up > 89 ? e * 1.25 : e
        }
        setNeedsLayout()
    }
    override func layoutSubviews() { super.layoutSubviews(); aim() }
    /// Keeps drawing for a moment when it first appears, in case the phone is still getting the materials ready.
    override func didMoveToWindow() {
        super.didMoveToWindow(); guard window != nil else { return }
        rendersContinuously = true; after(4) { [weak self] in self?.rendersContinuously = false }
    }
    private func aim() {
        guard box.count == 6, bounds.width > 1, bounds.size != laid else { return }
        laid = bounds.size; let l = Lens(box: box, tilt: tilt, width: Double(bounds.width), height: Double(bounds.height))
        now { eye.position = SCNVector3(l.from.x, l.from.y, l.from.z); eye.look(at: SCNVector3(l.at.x, l.at.y, l.at.z), up: SCNVector3(l.up.x, l.up.y, l.up.z), localFront: SCNVector3(0, 0, -1)); let d = V3(l.from.x - l.at.x, l.from.y - l.at.y, l.from.z - l.at.z), far = (d.x * d.x + d.y * d.y + d.z * d.z).squareRoot(); eye.camera!.zNear = max(0.3, far * 0.2); eye.camera!.zFar = far * 3 }
    }

    func show(_ list: [(Table3.Thing, Bool)], gone: [(String, Double)], runs new: [String: [Float]], fresh: Bool) {
        let t = uptime()
        now {
            if fresh { settle(); let stay = Set(list.map { $0.0.id }); for k in Array(nodes.keys) where !stay.contains(k) { drop(k) } }
            for (n, put) in list {
                let had = nodes[n.id] != nil, moving = new[n.id] != nil
                rest[n.id] = n; if !had || put { make(n) }
                if moving { if !had { nodes[n.id]?.isHidden = true } } else if runs[n.id] == nil || put { pose(n) }
            }
            for (k, q) in new { runs[k] = Run(k: q, t0: t) }
            for (k, d) in gone { if d <= 0 { drop(k) } else if runs[k] != nil { runs[k]!.end = true } else { later(d) { [weak self] in self?.now { self?.drop(k) } } } }
        }
        beat()
    }
    func later(_ d: Double, _ f: @escaping () -> Void) { count += 1; queue.append((uptime() + d, count, f)); queue.sort { ($0.at, $0.n) < ($1.at, $1.n) }; beat() }
    func hold(_ id: String, _ p: SIMD3<Double>) { runs[id] = nil; now { nodes[id]?.simdPosition = SIMD3<Float>(p) } }
    /// Everything goes straight to where it's heading.
    func settle() { queue = []; now { for k in Array(runs.keys) { finish(k) } } }
    func stop() { link?.invalidate(); link = nil; queue = []; runs = [:] }

    private func make(_ n: Table3.Thing) {
        nodes[n.id]?.removeFromParentNode(); let g = SCNNode(); var glow: String?, r = 0.0
        for (i, p) in Kit.parts(n.m).enumerated() {
            let slot = p.s == "*" ? (n.t.isEmpty ? "white" : n.t) : p.s, c = SCNNode(geometry: Kit.geometry(n.m, i, slot)), flat = !slot.hasPrefix("tex:") && Kit.detail(slot)["flat"].int == 1
            c.castsShadow = !flat && !slot.hasPrefix("tex:"); if flat { c.renderingOrder = n.m == "shade" ? 0 : 2 }
            r = max(r, p.r); g.addChildNode(c)
        }
        if !n.t.isEmpty { glow = Kit.detail(n.t)["h"].str }
        if let glow { g.addChildNode(Kit.halo(glow, r)) }
        nodes[n.id] = g; world.rootNode.addChildNode(g); pose(n)
    }
    private func drop(_ id: String) { nodes.removeValue(forKey: id)?.removeFromParentNode(); runs[id] = nil; rest[id] = nil }
    private static func turn(_ x: Float, _ y: Float, _ z: Float) -> simd_quatf { simd_quatf(angle: x, axis: SIMD3(1, 0, 0)) * simd_quatf(angle: y, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: z, axis: SIMD3(0, 0, 1)) }
    private func pose(_ n: Table3.Thing) {
        guard let g = nodes[n.id] else { return }
        g.simdPosition = SIMD3<Float>(n.p); g.simdOrientation = Self.turn(Float(n.r.x), Float(n.r.y), Float(n.r.z)); g.simdScale = n.w.map { SIMD3(Float($0.0), 1, Float($0.1)) } ?? SIMD3(repeating: Float(max(0.0001, n.s))); g.isHidden = false
    }
    private func finish(_ id: String) { guard let r = runs.removeValue(forKey: id) else { return }; if r.end { drop(id) } else if let n = rest[id] { pose(n) } }
    private func beat() { guard link == nil, !runs.isEmpty || !queue.isEmpty else { return }; let l = CADisplayLink(target: Beat(self), selector: #selector(Beat.tick(_:))); l.add(to: .main, forMode: .common); link = l }
    private func tick() {
        let t = uptime()
        while let q = queue.first, q.at <= t { queue.removeFirst(); q.f() }
        now {
            for id in Array(runs.keys) {
                guard var r = runs[id] else { continue }
                guard let g = nodes[id] else { runs[id] = nil; continue }
                let n = r.k.count / 8, u = Float(t - r.t0)
                while r.i < n - 2, r.k[(r.i + 1) * 8] <= u { r.i += 1 }
                let a = r.i * 8, b = min(n - 1, r.i + 1) * 8, k = max(0, min(1, (u - r.k[a]) / max(1e-6, r.k[b] - r.k[a])))
                func q(_ j: Int) -> Float { r.k[a + j] + (r.k[b + j] - r.k[a + j]) * k }
                if u >= r.k[0] { g.isHidden = false; g.simdOrientation = Self.turn(q(4), q(5), q(6)); g.simdScale = SIMD3(repeating: max(0.0001, q(7))) }
                g.simdPosition = u >= r.k[0] ? SIMD3(q(1), q(2), q(3)) : SIMD3(r.k[1], r.k[2], r.k[3])
                if u >= r.k[(n - 1) * 8] { finish(id) } else { runs[id] = r }
            }
        }
        if runs.isEmpty, queue.isEmpty { link?.invalidate(); link = nil }
    }
}
private struct Host3: UIViewRepresentable {
    var view: StageView
    func makeUIView(context: Context) -> StageView { view }
    func updateUIView(_ v: StageView, context: Context) {}
}

/// A table with a finger on it, and unseen labels where things are for anyone using VoiceOver.
struct Table3View<Spots: View>: View {
    @ObservedObject var table: Table3
    var shape: CGFloat, flat: CGFloat = 1
    var down: (Lens, DragGesture.Value) -> Void = { _, _ in }, up: (Lens, DragGesture.Value) -> Void = { _, _ in }
    @ViewBuilder var spots: (Lens) -> Spots
    var body: some View {
        GeometryReader { g in
            let l = table.lens(g.size)
            Host3(view: table.view).frame(width: g.size.width, height: g.size.height).contentShape(Rectangle()).accessibilityHidden(true)
                .gesture(DragGesture(minimumDistance: 0).onChanged { e in if let l { down(l, e) } }.onEnded { e in if let l { up(l, e) } })
                .overlay(alignment: .topLeading) { if let l { ZStack(alignment: .topLeading) { spots(l) }.frame(width: g.size.width, height: g.size.height, alignment: .topLeading).allowsHitTesting(false) } }
        }.aspectRatio(Skin.flat && !table.upright ? flat : shape, contentMode: .fit)
    }
}
extension Lens {
    func on(_ p: CGPoint, lift: Double = 0.05) -> (Double, Double) { touch(Double(p.x), Double(p.y), lift: lift) }
    func point(_ x: Double, _ z: Double, _ y: Double = 0.05) -> CGPoint { let q = spot(x, y, z); return CGPoint(x: q.x, y: q.y) }
    /// An unseen label over a square of the table.
    func label(_ text: String, _ x: Double, _ z: Double, w: Double = 1, d: Double = 1, tap: (() -> Void)? = nil) -> some View {
        let a = point(x - w / 2, z), b = point(x + w / 2, z), c = point(x, z - d / 2), e = point(x, z + d / 2)
        return Color.clear.frame(width: max(8, b.x - a.x), height: max(8, e.y - c.y)).position(x: (a.x + b.x) / 2, y: (c.y + e.y) / 2)
            .accessibilityElement().accessibilityLabel(text).accessibilityAddTraits(tap == nil ? [] : .isButton).accessibilityAction { tap?() }
    }
}
