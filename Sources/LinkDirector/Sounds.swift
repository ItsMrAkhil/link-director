import AVFoundation

/// Picker sounds: Mixkit's "Cool interface click tone" for moving (free licence, bundled in
/// Contents/Resources/Sounds) and a soft two-note chime, made here, for choosing.
/// Off when Settings → "Play sounds" is off.
enum Sounds {
    enum Kind { case tick, choose }

    private static let rate = 44_100.0
    private static let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 2)!
    private static var engine: AVAudioEngine?
    private static var players: [AVAudioPlayerNode] = []
    private static var idleTimer: Timer?

    /// Turned down: the file is mastered loud.
    private static let tickFile = file("tick", volume: 0.07)

    private static func file(_ name: String, volume: Float) -> AVAudioPCMBuffer? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mp3", subdirectory: "Sounds"),
              let f = try? AVAudioFile(forReading: url),
              let read = AVAudioPCMBuffer(pcmFormat: f.processingFormat, frameCapacity: AVAudioFrameCount(f.length)),
              (try? f.read(into: read)) != nil,
              let conv = AVAudioConverter(from: f.processingFormat, to: format),
              let out = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(Double(read.frameLength) * rate / f.processingFormat.sampleRate) + 64)
        else { return nil }
        var fed = false
        var err: NSError?
        conv.convert(to: out, error: &err) { _, status in
            if fed { status.pointee = .endOfStream; return nil }
            fed = true
            status.pointee = .haveData
            return read
        }
        guard err == nil, let ch = out.floatChannelData else { return nil }
        for c in 0..<Int(format.channelCount) {
            for i in 0..<Int(out.frameLength) { ch[c][i] *= volume }
        }
        return out
    }

    private static let softTick = buffer(seconds: 0.06) { t in
        // A faint, muffled tap: a single low sine, eased in, gone in about 40 ms.
        let ease = min(1, t / 0.006)
        return sin(2 * .pi * 760 * t) * exp(-75 * t) * ease * 0.06
    }

    private static let softChime = buffer(seconds: 0.55) { t in
        // Two soft bell notes a fifth apart (A5, then E6 70 ms later).
        let first = tone(t, 880, decay: 9) * 0.10 + tone(t, 1760, decay: 16) * 0.015
        let t2 = t - 0.07
        let second = t2 < 0 ? 0 : tone(t2, 1318.5, decay: 8) * 0.09 + tone(t2, 2637, decay: 15) * 0.012
        return (first + second) * 0.25  // about as loud as the click
    }

    /// For `--check-sounds`: whether the bundled files decoded, without playing them.
    static func describe() -> String {
        func line(_ n: String, _ b: AVAudioPCMBuffer?) -> String {
            guard let b, let ch = b.floatChannelData else { return "\(n): not found, using the built-in sound" }
            var peak: Float = 0
            for i in 0..<Int(b.frameLength) { peak = max(peak, abs(ch[0][i])) }
            return "\(n): \(String(format: "%.2f", Double(b.frameLength) / rate))s, peak \(String(format: "%.2f", peak))"
        }
        return line("tick", tickFile) + "\n" + line("choose (chime)", softChime)
    }

    static func play(_ kind: Kind) {
        guard Store.shared.prefs.sounds else { return }
        playAlways(kind)
    }

    /// Ignores the setting: used to preview the sound when it is switched on.
    static func playAlways(_ kind: Kind) {
        guard start() else { return }
        // Moving and choosing play on separate voices, so a tick never cuts off the chime.
        let player = players[kind == .tick ? 0 : 1]
        let b = kind == .tick ? (tickFile ?? softTick) : softChime
        // A new click cuts off the last one, so holding an arrow key doesn't pile sounds up.
        player.scheduleBuffer(b, at: nil, options: .interrupts)
        if !player.isPlaying { player.play() }
        // Let the audio hardware sleep again once the picker is quiet.
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 4, repeats: false) { _ in stop() }
    }

    /// Called when the picker opens, so the first sound has no start-up delay.
    static func prepare() {
        guard Store.shared.prefs.sounds else { return }
        _ = start()
        idleTimer?.invalidate()
        idleTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: false) { _ in stop() }
    }

    private static func start() -> Bool {
        if let engine, engine.isRunning, players.count == 2 { return true }
        let e = AVAudioEngine()
        let ps = [AVAudioPlayerNode(), AVAudioPlayerNode()]
        for p in ps {
            e.attach(p)
            e.connect(p, to: e.mainMixerNode, format: format)
        }
        do { try e.start() } catch { return false }
        engine = e
        players = ps
        return true
    }

    private static func stop() {
        players.forEach { $0.stop() }
        engine?.stop()
        players = []
        engine = nil
    }

    // MARK: Synthesis

    private static func tone(_ t: Double, _ freq: Double, decay: Double) -> Double {
        // 3 ms fade-in so the start doesn't click.
        let attack = min(1, t / 0.003)
        return sin(2 * .pi * freq * t) * exp(-decay * t) * attack
    }

    private static func buffer(seconds: Double, _ sample: (Double) -> Double) -> AVAudioPCMBuffer {
        let frames = AVAudioFrameCount(seconds * rate)
        let b = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
        b.frameLength = frames
        let channels = b.floatChannelData!
        let fadeOut = Int(rate * 0.01)
        for i in 0..<Int(frames) {
            var v = sample(Double(i) / rate)
            let left = Int(frames) - i
            if left < fadeOut { v *= Double(left) / Double(fadeOut) }
            for c in 0..<Int(format.channelCount) { channels[c][i] = Float(v) }
        }
        return b
    }
}
