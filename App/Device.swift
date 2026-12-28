import AVFoundation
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
    static var touch: Bool { get { Store.string("still") == nil } set { Store.set("still", newValue ? nil : "1") } }
    private let engine = AVAudioEngine(), format = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private var nodes: [AVAudioPlayerNode] = [], next = 0, ready = false
    private let light = UIImpactFeedbackGenerator(style: .light), firm = UIImpactFeedbackGenerator(style: .medium), notice = UINotificationFeedbackGenerator(), pick = UISelectionFeedbackGenerator()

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
        let t = Feel.touch
        switch f {
        case .place: tone(420, 400, 0.09, 0.35); if t { light.impactOccurred() }
        case .jump: tone(300, 280, 0.1, 0.45); tone(190, 180, 0.12, 0.4, 0.06); if t { firm.impactOccurred() }
        case .crown: tone(523, 523, 0.2, 0.35); tone(784, 784, 0.25, 0.35, 0.11); if t { notice.notificationOccurred(.success) }
        case .card: tone(620, 600, 0.16, 0.3); if t { light.impactOccurred() }
        case .bad: tone(180, 160, 0.16, 0.3); if t { notice.notificationOccurred(.warning) }
        case .win: for (i, h) in [523.0, 659, 784].enumerated() { tone(h, h, 0.24, 0.38, Double(i) * 0.11) }; if t { notice.notificationOccurred(.success) }
        case .lose: tone(262, 262, 0.22, 0.35); tone(208, 208, 0.28, 0.35, 0.12); if t { notice.notificationOccurred(.error) }
        case .lock: tone(660, 660, 0.12, 0.3); if t { firm.impactOccurred() }
        case .knock(let v): let h = Double.random(in: 200...420); tone(h, h * 0.45, 0.1, min(0.6, v * 0.7)); if t { firm.impactOccurred(intensity: min(1, max(0.2, v))) }
        case .tick: if t { pick.selectionChanged() }
        }
    }
}
