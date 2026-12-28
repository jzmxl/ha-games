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
    private let engine = AVAudioEngine(), format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private var nodes: [AVAudioPlayerNode] = [], next = 0, ready = false
    private let thumper = Thumper()

    private func start() -> Bool {
        if ready, engine.isRunning { return true }
        if !ready {
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
            for _ in 0..<6 { let n = AVAudioPlayerNode(); engine.attach(n); engine.connect(n, to: engine.mainMixerNode, format: format); nodes.append(n) }
            ready = true
        }
        do { try AVAudioSession.sharedInstance().setActive(true); try engine.start(); return true } catch { return false }
    }
    private func tone(_ from: Double, _ to: Double, _ secs: Double, _ vol: Double, _ wait: Double = 0) {
        guard Feel.sound, start() else { return }
        let n = Int((secs + wait) * 44100)
        guard let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(n)), let d = b.floatChannelData?[0] else { return }
        b.frameLength = AVAudioFrameCount(n); var phase = 0.0; let lead = Int(wait * 44100)
        for i in 0..<n {
            if i < lead { d[i] = 0; continue }
            let t = Double(i - lead) / Double(n - lead); phase += from * pow(to / from, t) / 44100
            let tri = 4 * abs(phase - (phase + 0.5).rounded(.down)) - 1
            d[i] = Float(tri * vol * exp(-5 * t) * min(1, Double(i - lead) / 60))
        }
        let node = nodes[next]; next = (next + 1) % nodes.count
        node.stop(); node.scheduleBuffer(b); node.play()
    }
    func play(_ f: Fx) {
        thumper.play(f)
        switch f {
        case .place: tone(420, 400, 0.09, 0.35)
        case .jump: tone(300, 280, 0.1, 0.45); tone(190, 180, 0.12, 0.4, 0.06)
        case .crown: tone(523, 523, 0.2, 0.35); tone(784, 784, 0.25, 0.35, 0.11)
        case .card: tone(620, 600, 0.16, 0.3)
        case .bad: tone(180, 160, 0.16, 0.3)
        case .win: for (i, h) in [523.0, 659, 784].enumerated() { tone(h, h, 0.24, 0.38, Double(i) * 0.11) }
        case .lose: tone(262, 262, 0.22, 0.35); tone(208, 208, 0.28, 0.35, 0.12)
        case .lock: tone(660, 660, 0.12, 0.3)
        case .knock(let v): let h = Double.random(in: 200...420); tone(h, h * 0.45, 0.1, min(0.6, v * 0.7))
        case .tick: break
        case .dice: for i in 0..<4 { tone(Double.random(in: 260...520), 180, 0.06, 0.25, Double(i) * 0.09) }
        case .dart: tone(170, 80, 0.1, 0.55)
        case .splash: tone(420, 90, 0.28, 0.25)
        case .boom: tone(150, 34, 0.5, 0.6); tone(90, 30, 0.6, 0.5, 0.05)
        case .pot: tone(260, 90, 0.18, 0.5)
        case .deal: for i in 0..<3 { tone(500 + Double(i) * 90, 460 + Double(i) * 90, 0.07, 0.22, Double(i) * 0.07) }
        case .turn: tone(587, 587, 0.13, 0.3); tone(880, 880, 0.18, 0.3, 0.1)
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
        if case .knock = f { guard t - lastAt > 0.035 else { return } } // a break can be a dozen knocks at once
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
