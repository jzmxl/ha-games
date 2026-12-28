import SceneKit
import SwiftUI

struct TumbleView: View {
    @StateObject private var play: TumblePlay
    @EnvironmentObject var router: Router
    init(players: Int) { _play = StateObject(wrappedValue: TumblePlay(players: players)) }
    init(code: String, fresh: Bool) { _play = StateObject(wrappedValue: TumblePlay(code: code, fresh: fresh)) }
    var body: some View {
        ZStack {
            TowerScene(play: play).ignoresSafeArea(edges: .bottom).accessibilityLabel("Block tower. Drag a block to slide it out, drag the background to look around.")
            VStack(spacing: 0) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(play.title).font(.system(.title2, design: .rounded).weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
                        Text(play.notice ?? play.message).font(.system(.subheadline, design: .rounded)).foregroundStyle(play.notice == nil ? Ink.dim : Ink.warn).frame(maxWidth: 230, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 0) { Text("\(play.moves)").font(.soft(42, .bold)).monospacedDigit(); Text(!play.online && play.players == 1 && play.best > 0 ? "best \(play.best)" : "blocks moved").font(.soft(14)).foregroundStyle(Ink.dim) }
                }.allowsHitTesting(false)
                Spacer()
                if let e = play.end { EndPanel(end: e) } else if play.inLobby { waiting } else if play.fall == nil { dock }
            }.padding(.horizontal, 16).padding(.bottom, 10).frame(maxWidth: 560).animation(.spring(response: 0.4, dampingFraction: 0.85), value: play.end != nil)
        }
        .gameBar(play.online ? "Table \(play.code)" : "Tumble Tower", .tumble, ask: play.online && !play.inLobby && play.end == nil ? "Your turns get skipped until you come back." : nil) { play.leave(); router.back() }
        .onAppear { play.change = { play.leave(); router.back() }; play.onRefused = { why in Host.toast(why); router.back() } }
        .onDisappear { play.close() }
    }
    private var dock: some View {
        VStack(spacing: 10) {
            Level(play: play)
            if play.online {
                ScrollView(.horizontal, showsIndicators: false) { HStack(spacing: 7) { ForEach(Array(play.seats.enumerated()), id: \.offset) { _, s in Text(s.name).font(.soft(15, .semibold)).padding(.horizontal, 13).frame(minHeight: 38).background(s.now ? Ink.purple : Ink.raise, in: Capsule()).foregroundStyle(s.now ? Color(0x140A33) : Ink.text).opacity(s.here ? 1 : 0.5) } } }
            } else if play.moves > 0 { Button("Restack") { play.again() }.pill(height: 44) }
        }
    }
    private var waiting: some View {
        VStack(spacing: 12) {
            Text(play.folks.isEmpty ? "Connecting…" : listed(play.folks.map { $0.pid == play.pid ? "You" : $0.name })).font(.system(.headline, design: .rounded)).multilineTextAlignment(.center)
            Text(!play.up ? "Connecting…" : play.folks.count < 2 ? "Send the link. They tap it, type a name and they're in." : "Everyone here? Any player can start.").font(.system(.subheadline, design: .rounded)).foregroundStyle(Ink.dim).multilineTextAlignment(.center)
            ShareLink(item: play.url, message: Text("Join my table: \(play.code)")) { Label("Share link", systemImage: "square.and.arrow.up") }.pill(play.folks.count < 2 ? .go : .plain)
            if play.folks.count > 1 { Button("Start game") { play.deal() }.pill(.go).disabled(!play.up) }
        }.panel(16)
    }
}
/// The spirit level: how close it is to going.
private struct Level: View {
    @ObservedObject var play: TumblePlay
    var body: some View {
        TimelineView(.animation) { _ in
            HStack(spacing: 12) {
                Text(play.mood).font(.soft(15, .semibold)).foregroundStyle(play.wobble > 0.62 ? Ink.warn : Ink.text).frame(width: 92, alignment: .leading)
                GeometryReader { g in
                    let hot = play.wobble > 0.62
                    ZStack {
                        Capsule().fill(Ink.raise); Rectangle().fill(Ink.line).frame(width: 2).offset(x: -22); Rectangle().fill(Ink.line).frame(width: 2).offset(x: 22)
                        Capsule().fill(hot ? Ink.warn : play.wobble > 0.28 ? Ink.purple : Ink.good).frame(width: 34, height: 15).offset(x: CGFloat(play.sway) * (g.size.width / 2 - 20))
                    }
                }.frame(height: 26)
            }.padding(.horizontal, 15).padding(.vertical, 10).background(Ink.cell.opacity(0.95), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        }.accessibilityElement().accessibilityLabel("Tower: \(play.mood)")
    }
}

struct TowerScene: UIViewRepresentable {
    var play: TumblePlay
    func makeUIView(context: Context) -> TowerView { TowerView(play) }
    func updateUIView(_ v: TowerView, context: Context) {}
    static func dismantleUIView(_ v: TowerView, coordinator: ()) { v.stop() }
}
/// Draws the tower and turns touches into pulls.
final class TowerView: SCNView, SCNPhysicsContactDelegate {
    private let play: TumblePlay
    private var nodes: [SCNNode] = [], shown = -1, falling = false, link: CADisplayLink?, before = 0.0
    private let eye = SCNNode()
    private var yaw = 0.72, pitch = 0.3, zoom = 1.0, fit = 30.0, mid = 4.0, midX = 0.0, midZ = 0.0
    private var pull: (x: Double, y: Double, ux: Double, uy: Double, px: Double, from: Double)?
    private var fingers: [UITouch] = [], pinch = 0.0, knocked = 0.0
    private static let woods: [(off: [SCNMaterial], on: [SCNMaterial])] = [(0xF3D3A0, 0xB07A3C), (0xECC68D, 0xA06A2F), (0xF7DCB0, 0xBB8748), (0xE5BA7E, 0x94602A)].map { b, l in (faces(b, l, false), faces(b, l, true)) }

    init(_ p: TumblePlay) {
        play = p
        super.init(frame: .zero, options: nil)
        let s = SCNScene(); scene = s; backgroundColor = UIColor(Ink.back); s.background.contents = UIColor(Ink.back)
        antialiasingMode = .multisampling4X; isMultipleTouchEnabled = true; rendersContinuously = true; isPlaying = true; preferredFramesPerSecond = 60; autoenablesDefaultLighting = false
        s.physicsWorld.gravity = SCNVector3(0, -18, 0); s.physicsWorld.contactDelegate = self
        let c = SCNCamera(); c.fieldOfView = 32; c.projectionDirection = .vertical; c.zNear = 0.1; c.zFar = 200; eye.camera = c; s.rootNode.addChildNode(eye); pointOfView = eye
        let sky = SCNNode(); sky.light = SCNLight(); sky.light!.type = .ambient; sky.light!.color = UIColor(Color(0xB9B4E8)); sky.light!.intensity = 520; s.rootNode.addChildNode(sky)
        let sun = SCNNode(); let d = SCNLight(); d.type = .directional; d.color = UIColor(Color(0xFFF1DC)); d.intensity = 820; d.castsShadow = true; d.shadowMode = .deferred; d.shadowColor = UIColor(white: 0, alpha: 0.45); d.shadowRadius = 5; d.shadowSampleCount = 12; d.shadowMapSize = CGSize(width: 2048, height: 2048); d.orthographicScale = 15; d.zNear = 1; d.zFar = 60
        sun.light = d; sun.position = SCNVector3(10, 23, 13); sun.look(at: SCNVector3(0, 4, 0)); s.rootNode.addChildNode(sun)
        let top = SCNCylinder(radius: 9, height: 0.7); top.radialSegmentCount = 96
        let felt = SCNMaterial(); felt.diffuse.contents = UIColor(Color(0x5B45B8)); felt.lightingModel = .lambert; let edge = SCNMaterial(); edge.diffuse.contents = UIColor(Color(0x3A2A86)); edge.lightingModel = .lambert
        top.materials = [edge, felt, edge]; let t = SCNNode(geometry: top); t.position = SCNVector3(0, -0.35, 0); s.rootNode.addChildNode(t)
        let floor = SCNNode(); floor.physicsBody = SCNPhysicsBody(type: .static, shape: SCNPhysicsShape(geometry: SCNBox(width: 200, height: 2, length: 200, chamferRadius: 0), options: nil)); floor.position = SCNVector3(0, -1, 0); floor.physicsBody!.friction = 0.6; s.rootNode.addChildNode(floor)
        let l = CADisplayLink(target: Pull(self), selector: #selector(Pull.tick(_:))); l.add(to: .main, forMode: .common); link = l
    }
    required init?(coder: NSCoder) { nil }
    func stop() { link?.invalidate(); link = nil }
    private final class Pull: NSObject { weak var v: TowerView?; init(_ v: TowerView) { self.v = v }; @objc func tick(_ l: CADisplayLink) { v?.draw(at: l.timestamp) } }

    private static func faces(_ base: UInt32, _ line: UInt32, _ lit: Bool) -> [SCNMaterial] {
        func face(_ end: Bool) -> SCNMaterial {
            let size = CGSize(width: end ? 96 : 288, height: 66)
            let img = UIGraphicsImageRenderer(size: size).image { x in
                let g = x.cgContext; UIColor(Color(base)).setFill(); g.fill(CGRect(origin: .zero, size: size))
                for i in 0..<(end ? 9 : 15) {
                    g.setStrokeColor(UIColor(Color(line)).withAlphaComponent(.random(in: 0.12...0.42)).cgColor); g.setLineWidth(.random(in: 0.6...2)); g.beginPath()
                    if end { g.addArc(center: CGPoint(x: 48 + .random(in: -3...3), y: 110), radius: 30 + CGFloat(i) * 11, startAngle: .pi, endAngle: 0, clockwise: false) } else { let y = CGFloat.random(in: 0...66), a = CGFloat.random(in: -7...7); g.move(to: CGPoint(x: 0, y: y)); g.addCurve(to: CGPoint(x: 288, y: y + .random(in: -4...4)), control1: CGPoint(x: 90, y: y + a), control2: CGPoint(x: 190, y: y - a)) }
                    g.strokePath()
                }
                g.setStrokeColor(UIColor(Color(0x7A4517)).withAlphaComponent(0.3).cgColor); g.setLineWidth(4); g.stroke(CGRect(origin: .zero, size: size))
            }
            let m = SCNMaterial(); m.lightingModel = .lambert; m.diffuse.contents = img; m.diffuse.mipFilter = .linear; m.diffuse.maxAnisotropy = 8
            if end { m.multiply.contents = UIColor(Color(0xF0DCC4)) }
            if lit { m.emission.contents = UIColor(Color(0x4A3A8C)) }
            return m
        }
        let side = face(false), end = face(true); return [side, end, side, end, side, side] // front, right, back, left, top, bottom
    }
    private func build() {
        nodes.forEach { $0.removeFromParentNode() }; falling = false; shown = play.tower
        nodes = play.blocks.map { b in let g = SCNBox(width: 2.97, height: 0.685, length: 0.965, chamferRadius: 0.035); g.materials = Self.woods[b.wood].off; let n = SCNNode(geometry: g); scene!.rootNode.addChildNode(n); return n }
    }
    private func draw(at t: Double) {
        let dt = before == 0 ? 0.016 : t - before; before = t
        guard window != nil, bounds.width > 0 else { return }
        play.step(dt)
        SCNTransaction.begin(); SCNTransaction.animationDuration = 0; SCNTransaction.disableActions = true
        if shown != play.tower { build() }
        if let f = play.fall { if !falling { drop(f) } } else {
            for (i, b) in play.blocks.enumerated() {
                let n = nodes[i]; n.simdPosition = SIMD3(Float(b.pos.x), Float(b.pos.y), Float(b.pos.z)); n.simdOrientation = simd_quatf(ix: Float(b.rot.x), iy: Float(b.rot.y), iz: Float(b.rot.z), r: Float(b.rot.w))
                let want = b.lit ? Self.woods[b.wood].on : Self.woods[b.wood].off; if n.geometry!.materials.first !== want.first { n.geometry!.materials = want }
            }
        }
        // Keep the whole tower in view, whatever the shape of the screen.
        let w = bounds.width, h = bounds.height, tan16 = tan(16 * Double.pi / 180), aspect = Double(w / h), step = min(0.04, dt)
        let d = play.fall != nil ? max(24, 7 / tan16 / aspect * 0.75) : max((play.tall + 2) / 2 / tan16 * Double(h) / max(200, Double(h) - 230), 3.1 / tan16 / aspect)
        fit += (d * zoom - fit) * min(1, step * 3); mid += ((play.fall != nil ? 1.6 : play.tall * 0.5) - mid) * min(1, step * 3)
        // Once it has fallen, look at the middle of the pile instead.
        var x = 0.0, z = 0.0
        if falling { for n in nodes { let p = n.presentation.position; x += Double(p.x); z += Double(p.z) }; x /= Double(nodes.count); z /= Double(nodes.count) }
        midX += (x - midX) * min(1, step * 3); midZ += (z - midZ) * min(1, step * 3)
        eye.position = SCNVector3(midX + sin(yaw) * cos(pitch) * fit, mid + sin(pitch) * fit, midZ + cos(yaw) * cos(pitch) * fit); eye.look(at: SCNVector3(midX, mid - 0.2, midZ))
        SCNTransaction.commit()
    }
    private func drop(_ f: TumblePlay.Fall) {
        falling = true
        for (i, n) in nodes.enumerated() {
            let b = SCNPhysicsBody(type: .dynamic, shape: SCNPhysicsShape(geometry: SCNBox(width: 2.94, height: 0.676, length: 0.95, chamferRadius: 0), options: nil))
            b.mass = 1; b.friction = 0.35; b.restitution = 0.16; b.damping = 0.05; b.angularDamping = 0.12; b.contactTestBitMask = ~0
            n.geometry!.materials = Self.woods[play.blocks[i].wood].off; n.physicsBody = b
            // A little extra scatter, so it breaks up instead of landing as one piece.
            let loose = min(1, Double(i) / 12), v0 = f.velocity[i], s0 = f.spin[i]
            let v = V3(v0.x + .random(in: -1.5...1.5) * loose, .random(in: 0...1.2) * loose, v0.z + .random(in: -1.5...1.5) * loose), s = V3(s0.x + .random(in: -1.6...1.6) * loose, s0.y + .random(in: -1.6...1.6) * loose, s0.z + .random(in: -1.6...1.6) * loose), m = (s.x * s.x + s.y * s.y + s.z * s.z).squareRoot()
            b.velocity = SCNVector3(v.x, v.y, v.z); if m > 0.0001 { b.angularVelocity = SCNVector4(s.x / m, s.y / m, s.z / m, m) }
        }
    }
    func physicsWorld(_ world: SCNPhysicsWorld, didBegin c: SCNPhysicsContact) {
        let v = Double(c.collisionImpulse); guard v > 1.6 else { return }
        DispatchQueue.main.async { let t = uptime(); if t - self.knocked > 0.045 { self.knocked = t; Host.fx(.knock(min(0.9, v * 0.09))) } }
    }

    // MARK: touch
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches where !fingers.contains(t) { fingers.append(t) }
        if fingers.count > 1 { play.release(); pull = nil; pinch = 0; return }
        guard let p = touches.first?.location(in: self) else { return }
        let hit = hitTest(p, options: [.searchMode: SCNHitTestSearchMode.closest.rawValue]).first?.node
        guard let n = hit, let i = nodes.firstIndex(of: n), play.grab(i) else { return }
        let (a, b, from) = play.track(i), q = projectPoint(SCNVector3(a.x, a.y, a.z)), z = projectPoint(SCNVector3(b.x, b.y, b.z))
        let x = Double(z.x - q.x), y = Double(z.y - q.y), l = max(1, hypot(x, y))
        pull = (Double(p.x), Double(p.y), x / l, y / l, max(l, 30), from)
    }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        if fingers.count >= 2 {
            let a = fingers[0].location(in: self), b = fingers[1].location(in: self), d = Double(hypot(a.x - b.x, a.y - b.y))
            if pinch > 0, d > 0 { zoom = min(1.4, max(0.5, zoom * pinch / d)) }; pinch = d; return
        }
        guard let t = fingers.first else { return }
        let p = t.location(in: self), o = t.previousLocation(in: self)
        if let g = pull, play.held != nil { play.pull(to: g.from + ((Double(p.x) - g.x) * g.ux + (Double(p.y) - g.y) * g.uy) / g.px) } else if pull == nil { yaw -= Double(p.x - o.x) * 0.009; pitch = min(1.25, max(0.04, pitch + Double(p.y - o.y) * 0.006)) }
    }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { lift(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { lift(touches) }
    private func lift(_ t: Set<UITouch>) { fingers.removeAll { t.contains($0) }; pinch = 0; play.release(); if fingers.isEmpty { pull = nil } }
}
