import AVFoundation

/// Owns the single AVAudioEngine. Game audio arrives through a ring buffer at the
/// core's sample rate and is resampled (with gentle dynamic rate control to absorb
/// clock drift) to the output device rate. UI sounds are synthesized directly.
final class AudioOutput {
    static let shared = AudioOutput()

    private let engine = AVAudioEngine()
    private var source: AVAudioSourceNode?
    private(set) var outRate: Double = 48000
    let ui: ChipSynth

    private let lock = UnfairLock()
    private let capacity = 1 << 16             // frames
    private let ring: UnsafeMutablePointer<Float>
    private var writeIndex = 0
    private var readIndex = 0
    private var count = 0
    private var frac = 0.0
    private var inRate: Double = 48000
    private var targetFill: Double = 0.06     // seconds of buffered audio we aim for
    private let scratchFrames = 16384
    private let scratch: UnsafeMutablePointer<Float>

    var gameVolume: Float = 1.0
    var uiSoundsEnabled = true
    var muted = false

    private init() {
        ring = .allocate(capacity: capacity * 2)
        ring.initialize(repeating: 0, count: capacity * 2)
        scratch = .allocate(capacity: scratchFrames * 2)
        scratch.initialize(repeating: 0, count: scratchFrames * 2)
        let hw = engine.outputNode.outputFormat(forBus: 0).sampleRate
        outRate = hw > 0 ? hw : 48000
        ui = ChipSynth(sampleRate: outRate)
        ui.masterVolume = 0.6
    }

    func start() {
        guard source == nil else { return }
        let format = AVAudioFormat(standardFormatWithSampleRate: outRate, channels: 2)!
        let node = AVAudioSourceNode(format: format) { [unowned self] _, _, frameCount, abl -> OSStatus in
            self.render(frames: Int(frameCount), abl: UnsafeMutableAudioBufferListPointer(abl))
            return noErr
        }
        source = node
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = 1
        do { try engine.start() } catch { NSLog("RetroShelf audio failed to start: \(error)") }
        NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { [weak self] _ in
            guard let self else { return }
            try? self.engine.start()
        }
    }

    /// Prepares the ring buffer for a new stream at `rate` Hz.
    func configure(inputRate rate: Double) {
        lock.with {
            inRate = rate > 1000 ? rate : 48000
            writeIndex = 0; readIndex = 0; count = 0; frac = 0
        }
    }

    func clear() { lock.with { writeIndex = 0; readIndex = 0; count = 0; frac = 0 } }

    func push(int16 data: UnsafePointer<Int16>, frames: Int) {
        lock.with {
            for i in 0..<frames {
                let w = writeIndex * 2
                ring[w] = Float(data[i * 2]) / 32768
                ring[w + 1] = Float(data[i * 2 + 1]) / 32768
                advanceWrite()
            }
        }
    }

    func push(float data: UnsafePointer<Float>, frames: Int) {
        lock.with {
            for i in 0..<frames {
                let w = writeIndex * 2
                ring[w] = data[i * 2]
                ring[w + 1] = data[i * 2 + 1]
                advanceWrite()
            }
        }
    }

    @inline(__always) private func advanceWrite() {
        writeIndex = (writeIndex + 1) & (capacity - 1)
        if count < capacity - 1 { count += 1 } else { readIndex = (readIndex + 1) & (capacity - 1) }
    }

    private func render(frames: Int, abl: UnsafeMutableAudioBufferListPointer) {
        let frames = min(frames, scratchFrames)
        scratch.update(repeating: 0, count: frames * 2)

        lock.lock()
        // Drop excess latency (e.g. after fast-forward or a stall).
        let maxFrames = Int(inRate * 0.25)
        if count > maxFrames {
            let drop = count - Int(inRate * targetFill)
            readIndex = (readIndex + drop) & (capacity - 1)
            count -= drop
        }
        let fill = Double(count) / max(1, inRate * targetFill)
        let adjust = max(0.995, min(1.005, 1 + 0.005 * (fill - 1)))
        let step = inRate / outRate * adjust
        let vol = muted ? 0 : gameVolume
        for i in 0..<frames {
            guard count >= 2 else { break }
            let a = readIndex * 2, b = ((readIndex + 1) & (capacity - 1)) * 2
            let t = Float(frac)
            scratch[i * 2] = (ring[a] + (ring[b] - ring[a]) * t) * vol
            scratch[i * 2 + 1] = (ring[a + 1] + (ring[b + 1] - ring[a + 1]) * t) * vol
            frac += step
            while frac >= 1 && count >= 2 {
                frac -= 1
                readIndex = (readIndex + 1) & (capacity - 1)
                count -= 1
            }
        }
        lock.unlock()

        if !muted { ui.render(into: scratch, frames: frames) }   // UI blips are gated in uiSound(); menu music always mixes

        // Deinterleave into the (non-interleaved) output buffers.
        if abl.count >= 2,
           let l = abl[0].mData?.assumingMemoryBound(to: Float.self),
           let r = abl[1].mData?.assumingMemoryBound(to: Float.self) {
            for i in 0..<frames { l[i] = scratch[i * 2]; r[i] = scratch[i * 2 + 1] }
        } else if abl.count == 1, let m = abl[0].mData?.assumingMemoryBound(to: Float.self) {
            for i in 0..<frames { m[i] = (scratch[i * 2] + scratch[i * 2 + 1]) * 0.5 }
        }
    }

    // MARK: UI sounds

    func uiSound(_ sfx: ChipSynth.SFX) {
        guard uiSoundsEnabled else { return }
        ui.play(sfx)
    }
}
