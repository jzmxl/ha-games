import AVFoundation
import CoreHaptics
import UIKit

/// A live connection using the phone's own networking.
final class SocketWire: NSObject, Wire, URLSessionWebSocketDelegate {
    var onText: ((String) -> Void)?
    var onClose: ((Int) -> Void)?
    private var session: URLSession?, task: URLSessionWebSocketTask?, done = false, beat: Ticker?, waiting = false

    func open(_ url: URL) {
        let c = URLSessionConfiguration.default; c.timeoutIntervalForRequest = 15; c.waitsForConnectivity = false
        let s = URLSession(configuration: c, delegate: self, delegateQueue: .main); session = s
        let t = s.webSocketTask(with: url); task = t; t.resume(); listen()
        beat = Ticker(every: 12) { [weak self] in
            guard let self else { return }
            if self.waiting { return self.finish(0) } // the last check never came back
            self.waiting = true
            self.task?.sendPing { [weak self] e in DispatchQueue.main.async { if e == nil { self?.waiting = false } } }
        }
    }
    private func listen() {
        task?.receive { [weak self] r in
            DispatchQueue.main.async {
                guard let self, !self.done else { return }
                switch r {
                case .success(let m):
                    if case .string(let t) = m { self.onText?(t) }
                    self.listen()
                case .failure:
                    // The close code can arrive just after the failure does.
                    after(0.25) { [weak self] in guard let self else { return }; self.finish(self.task?.closeCode.rawValue ?? 0) }
                }
            }
        }
    }
    private func finish(_ code: Int) {
        guard !done else { return }
        done = true; beat = nil; let tell = onClose; session?.invalidateAndCancel(); session = nil; task = nil; tell?(code)
    }
    func send(_ text: String) { task?.send(.string(text)) { _ in } }
    func close() { guard !done else { return }; done = true; beat = nil; task?.cancel(with: .goingAway, reason: nil); session?.finishTasksAndInvalidate(); session = nil }
    func urlSession(_ s: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith code: URLSessionWebSocketTask.CloseCode, reason: Data?) { finish(code.rawValue) }
}

/// Sounds and taps you can feel. Both have a switch in Settings.
final class Feel {
    static let shared = Feel()
    static var sound: Bool { get { Store.string("quiet") == nil } set { Store.set("quiet", newValue ? nil : "1") } }
    enum Buzz: String, CaseIterable, Identifiable { case off = "Off", normal = "Normal", strong = "Strong"; var id: String { rawValue } }
    static var buzz: Buzz {
        get { Store.string("still") != nil ? .off : Store.string("buzz").flatMap(Buzz.init) ?? .strong }
        set { Store.set("still", newValue == .off ? "1" : nil); Store.set("buzz", newValue == .off ? nil : newValue.rawValue) }
    }
    private let engine = AVAudioEngine()
    private var nodes: [AVAudioPlayerNode] = [], next = 0, ready = false, kept: [String: AVAudioPCMBuffer] = [:]
    private let thumper = Thumper()

    /// The recorded sounds: wood on wood, coins, cards, darts and the rest.
    private func sound(_ n: String) -> AVAudioPCMBuffer? {
        if let b = kept[n] { return b }
        guard let f = try? AVAudioFile(forReading: Kit.root.appendingPathComponent("sound/\(n).wav")), let b = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)), (try? f.read(into: b)) != nil else { return nil }
        kept[n] = b; return b
    }
    private func start(_ format: AVAudioFormat) -> Bool {
        if ready, engine.isRunning { return true }
        if !ready {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
            for _ in 0..<10 { let n = AVAudioPlayerNode(); engine.attach(n); engine.connect(n, to: engine.mainMixerNode, format: format); nodes.append(n) }
            ready = true
        }
        do { try AVAudioSession.sharedInstance().setActive(true); try engine.start(); return true } catch { return false }
    }
    private func hear(_ n: String, _ power: Double = 0.7) {
        guard Feel.sound, let b = sound(n), start(b.format) else { return }
        let node = nodes[next]; next = (next + 1) % nodes.count
        node.stop(); node.volume = Float(min(1, 0.12 + 0.8 * power)); node.scheduleBuffer(b); node.play()
    }
    func play(_ f: Fx) {
        // A 3D table makes its own knocks as the pieces land.
        if Table3.open > 0 { switch f { case .place, .jump: return; default: break } }
        thumper.play(f)
        switch f {
        case .hit(let n, let p): hear(n, p)
        case .place: hear("wood", 0.75)
        case .jump: hear("wood", 1)
        case .crown: hear("crown")
        case .card: hear("card")
        case .bad: hear("bad")
        case .win: hear("win", 0.9)
        case .lose: hear("lose", 0.8)
        case .lock: hear("lock")
        case .knock(let v): hear(v > 0.55 ? "clack" : "wood", v)
        case .tick: hear("tick", 0.35)
        case .dice: hear("clatter")
        case .dart: hear("dart", 0.9)
        case .splash: hear("splash", 0.9)
        case .boom: hear("boom", 1)
        case .pot: hear("pot", 0.9)
        case .deal: hear("deal")
        case .turn: hear("turn")
        }
    }
}

/// The vibration. Every thump is a sharp knock with a short rumble behind it, which is much stronger than the phone's ordinary taps.
final class Thumper {
    /// When, how hard, how crisp, and how long the rumble lasts.
    typealias Hit = (at: Double, hard: Float, crisp: Float, long: Double)
    private var engine: CHHapticEngine?, on = false, lastAt = 0.0
    private let able = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)

    static func hits(_ f: Fx) -> [Hit] {
        switch f {
        case .hit(let n, let p):
            let h = Float(min(1, max(0.3, p)))
            switch n {
            case "boom": return hits(.boom)
            case "splash": return hits(.splash)
            case "dart": return hits(.dart)
            case "pot": return hits(.pot)
            case "slide": return [(0, 0.45, 0.2, 0.25)]
            case "step": return [(0, 0.6, 0.6, 0)]
            case "coin", "clack": return [(0, h, 0.9, h > 0.6 ? 0.03 : 0)]
            case "cushion": return [(0, h, 0.3, h > 0.6 ? 0.04 : 0)]
            case "clatter": return [(0, h, 0.7, 0), (0.05, h * 0.7, 0.9, 0)]
            default: return [(0, h, 0.55, h > 0.5 ? 0.05 : 0)]
            }
        case .place: return [(0, 1, 0.6, 0.05)]
        case .jump: return [(0, 1, 0.7, 0.06), (0.09, 1, 0.3, 0.1)]
        case .crown: return [(0, 0.8, 0.6, 0.06), (0.11, 1, 0.8, 0.16)]
        case .card: return [(0, 0.85, 0.8, 0.03)]
        case .bad: return [(0, 1, 0.2, 0.08), (0.12, 1, 0.2, 0.08)]
        case .win: return [(0, 0.8, 0.5, 0.08), (0.11, 0.9, 0.6, 0.08), (0.22, 1, 0.7, 0.08), (0.36, 1, 0.4, 0.4)]
        case .lose: return [(0, 1, 0.3, 0.16), (0.24, 1, 0.1, 0.36)]
        case .lock: return [(0, 1, 0.9, 0.05)]
        case .knock(let v): let h = Float(min(1, max(0.25, v))); return [(0, h, 0.7, h > 0.6 ? 0.04 : 0)]
        case .tick: return [(0, 0.6, 0.9, 0)]
        case .dice: return [(0, 0.7, 0.8, 0), (0.08, 0.8, 0.7, 0), (0.17, 0.7, 0.9, 0), (0.27, 0.9, 0.7, 0), (0.4, 1, 0.5, 0.07)]
        case .dart: return [(0, 1, 1, 0.07)]
        case .splash: return [(0, 0.6, 0.1, 0.18)]
        case .boom: return [(0, 1, 0.5, 0.45), (0.1, 1, 0.1, 0.35)]
        case .pot: return [(0, 1, 0.3, 0.12)]
        case .deal: return [(0, 0.7, 0.8, 0), (0.07, 0.8, 0.8, 0), (0.14, 0.9, 0.8, 0.04)]
        case .turn: return [(0, 0.9, 0.5, 0.07), (0.16, 1, 0.6, 0.12)]
        }
    }
    func play(_ f: Fx) {
        let level = Feel.buzz, t = uptime()
        guard level != .off else { return }
        switch f { case .knock, .hit: guard t - lastAt > 0.035 else { return }; default: break } // a break can be a dozen knocks at once
        lastAt = t
        let l = Thumper.hits(f), power: Float = level == .strong ? 1 : 0.55
        guard able, wake() else { for h in l { after(h.at) { self.heavy.impactOccurred(intensity: CGFloat(h.hard * power)) } }; return }
        var e: [CHHapticEvent] = []
        for h in l {
            let p = [CHHapticEventParameter(parameterID: .hapticIntensity, value: h.hard * power), CHHapticEventParameter(parameterID: .hapticSharpness, value: h.crisp)]
            e.append(CHHapticEvent(eventType: .hapticTransient, parameters: p, relativeTime: h.at))
            if h.long > 0, level == .strong || h.long > 0.1 { e.append(CHHapticEvent(eventType: .hapticContinuous, parameters: p, relativeTime: h.at, duration: h.long)) }
        }
        do { try engine?.makePlayer(with: CHHapticPattern(events: e, parameters: [])).start(atTime: CHHapticTimeImmediate) } catch { on = false; heavy.impactOccurred(intensity: CGFloat(power)) }
    }
    private func wake() -> Bool {
        if on { return true }
        if engine == nil {
            guard let e = try? CHHapticEngine() else { return false }
            e.playsHapticsOnly = true
            e.stoppedHandler = { [weak self] _ in DispatchQueue.main.async { self?.on = false } }
            e.resetHandler = { [weak self] in DispatchQueue.main.async { self?.on = false } }
            engine = e
        }
        do { try engine?.start(); on = true } catch { engine = nil }
        return on
    }
}
