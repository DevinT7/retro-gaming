import Foundation

/// A small chiptune synthesizer: square, triangle, saw, sine and noise voices with
/// pitch slides and envelopes, plus a step sequencer for looping music.
final class ChipSynth {
    enum Wave { case square(Double), triangle, saw, noise, sine }

    /// One segment of a sound effect.
    struct Tone {
        var wave: Wave
        var f0: Double
        var f1: Double
        var dur: Double
        var vol: Double = 0.25
        var volEnd: Double = 0
        init(_ wave: Wave, _ f0: Double, _ f1: Double? = nil, _ dur: Double, vol: Double = 0.25, volEnd: Double = 0) {
            self.wave = wave; self.f0 = f0; self.f1 = f1 ?? f0; self.dur = dur; self.vol = vol; self.volEnd = volEnd
        }
    }

    typealias SFX = [Tone]

    struct Track {
        var wave: Wave
        var vol: Double
        var notes: [Int]          // MIDI note numbers, 0 = rest, -1 = hold previous
        var decay: Double = 0.85  // fraction of a step a note lasts
    }

    struct Song {
        var bpm: Double
        var stepsPerBeat: Double = 4
        var tracks: [Track]
    }

    private struct Voice {
        var tones: [Tone] = []
        var index = 0
        var t = 0            // samples into current tone
        var phase = 0.0
        var lfsr: UInt16 = 0x7FFF
        var noiseOut = 1.0
        var pan = 0.0
        var active: Bool { index < tones.count }
    }

    private struct TrackState {
        var freq = 0.0
        var phase = 0.0
        var env = 0.0
        var lfsr: UInt16 = 0x4001
        var noiseOut = 1.0
    }

    let sampleRate: Double
    private var voices = [Voice](repeating: Voice(), count: 10)
    private var nextVoice = 0
    private let lock = UnfairLock()
    private var song: Song?
    private var songStep = 0
    private var stepSample = 0
    private var trackStates: [TrackState] = []
    var masterVolume: Double = 0.8
    var musicVolume: Double = 0.55
    var musicEnabled = true
    /// Optional extra music generator mixed into the output (stereo, interleaved). Built-in games with
    /// their own music engine use this; it is skipped when the player turns game music off.
    var musicSource: ((UnsafeMutablePointer<Float>, Int) -> Void)?

    init(sampleRate: Double) { self.sampleRate = sampleRate }

    static func freq(_ midi: Int) -> Double { 440 * pow(2, Double(midi - 69) / 12) }

    func play(_ sfx: SFX, pan: Double = 0) {
        guard !sfx.isEmpty else { return }
        lock.with {
            var v = Voice()
            v.tones = sfx
            v.pan = pan
            voices[nextVoice] = v
            nextVoice = (nextVoice + 1) % voices.count
        }
    }

    func playSong(_ s: Song?) {
        lock.with {
            song = s
            songStep = 0
            stepSample = 0
            trackStates = Array(repeating: TrackState(), count: s?.tracks.count ?? 0)
        }
    }

    func stopAll() {
        lock.with {
            for i in voices.indices { voices[i] = Voice() }
            song = nil
        }
    }

    @inline(__always) private func osc(_ wave: Wave, _ phase: Double, _ lfsr: inout UInt16, _ noiseOut: inout Double, _ wrapped: Bool) -> Double {
        switch wave {
        case .square(let duty): return phase < duty ? 1 : -1
        case .triangle: return phase < 0.5 ? (phase * 4 - 1) : (3 - phase * 4)
        case .saw: return phase * 2 - 1
        case .sine: return sin(phase * 2 * .pi)
        case .noise:
            if wrapped {
                let bit = (lfsr ^ (lfsr >> 1)) & 1
                lfsr = (lfsr >> 1) | (bit << 14)
                noiseOut = (lfsr & 1) == 0 ? 1 : -1
            }
            return noiseOut
        }
    }

    /// Renders interleaved stereo float samples, mixing into `out` (adds to existing contents).
    func render(into out: UnsafeMutablePointer<Float>, frames: Int) {
        lock.lock(); defer { lock.unlock() }
        let sr = sampleRate
        for i in 0..<frames {
            var l = 0.0, r = 0.0
            for vi in 0..<voices.count where voices[vi].active {
                var v = voices[vi]
                let tone = v.tones[v.index]
                let total = max(1, Int(tone.dur * sr))
                let p = Double(v.t) / Double(total)
                let f = tone.f0 + (tone.f1 - tone.f0) * p
                let vol = tone.vol + (tone.volEnd - tone.vol) * p
                var newPhase = v.phase + f / sr
                var wrapped = false
                if newPhase >= 1 { newPhase -= floor(newPhase); wrapped = true }
                if case .noise = tone.wave { wrapped = v.phase + f / sr >= 1 || f / sr >= 1 }
                v.phase = newPhase
                let s = osc(tone.wave, v.phase, &v.lfsr, &v.noiseOut, wrapped) * vol
                l += s * (1 - max(0, v.pan)); r += s * (1 + min(0, v.pan))
                v.t += 1
                if v.t >= total { v.t = 0; v.index += 1 }
                voices[vi] = v
            }
            if let song, musicEnabled {
                let stepLen = max(1, Int(sr * 60 / song.bpm / song.stepsPerBeat))
                if stepSample == 0 {
                    for (ti, track) in song.tracks.enumerated() where !track.notes.isEmpty {
                        let n = track.notes[songStep % track.notes.count]
                        if n > 0 { trackStates[ti].freq = ChipSynth.freq(n); trackStates[ti].env = 1 }
                        else if n == 0 { trackStates[ti].env = 0 }
                    }
                }
                for (ti, track) in song.tracks.enumerated() {
                    var ts = trackStates[ti]
                    guard ts.env > 0, ts.freq > 0 else { continue }
                    var np = ts.phase + ts.freq / sr
                    let wrapped = np >= 1
                    if wrapped { np -= floor(np) }
                    ts.phase = np
                    let s = osc(track.wave, ts.phase, &ts.lfsr, &ts.noiseOut, wrapped)
                    let stepPos = Double(stepSample) / Double(stepLen)
                    let envShape = stepPos < track.decay ? 1.0 - stepPos / track.decay * 0.5 : max(0, 0.5 - (stepPos - track.decay) * 4)
                    let v = s * track.vol * envShape * musicVolume
                    l += v; r += v
                    trackStates[ti] = ts
                }
                stepSample += 1
                if stepSample >= stepLen {
                    stepSample = 0
                    let len = song.tracks.map(\.notes.count).max() ?? 1
                    songStep = (songStep + 1) % max(1, len)
                }
            }
            out[i * 2] += Float(tanh(l * masterVolume))
            out[i * 2 + 1] += Float(tanh(r * masterVolume))
        }
        if musicEnabled, let source = musicSource { source(out, frames) }
    }
}

/// Reusable sound effects for the UI and games.
enum SFXLib {
    typealias T = ChipSynth.Tone
    static let blip: ChipSynth.SFX = [T(.square(0.25), 880, 990, 0.035, vol: 0.12, volEnd: 0.05)]
    static let move: ChipSynth.SFX = [T(.square(0.5), 660, 660, 0.025, vol: 0.08, volEnd: 0.02)]
    static let select: ChipSynth.SFX = [T(.square(0.25), 523, 523, 0.05, vol: 0.15), T(.square(0.25), 784, 1046, 0.09, vol: 0.15, volEnd: 0)]
    static let back: ChipSynth.SFX = [T(.square(0.5), 600, 300, 0.08, vol: 0.12, volEnd: 0)]
    static let coin: ChipSynth.SFX = [T(.square(0.5), 988, 988, 0.07, vol: 0.18), T(.square(0.5), 1319, 1319, 0.3, vol: 0.18, volEnd: 0)]
    static let insert: ChipSynth.SFX = [T(.triangle, 200, 120, 0.06, vol: 0.35, volEnd: 0.1), T(.noise, 3000, 3000, 0.04, vol: 0.1, volEnd: 0)]
    static let boot: ChipSynth.SFX = [
        T(.square(0.5), 523, 523, 0.09, vol: 0.14), T(.square(0.5), 659, 659, 0.09, vol: 0.14),
        T(.square(0.5), 784, 784, 0.09, vol: 0.14), T(.square(0.25), 1046, 1046, 0.5, vol: 0.16, volEnd: 0),
    ]
    static let bootBass: ChipSynth.SFX = [T(.triangle, 131, 131, 0.27, vol: 0.4), T(.triangle, 262, 262, 0.5, vol: 0.4, volEnd: 0)]
    static let powerOn: ChipSynth.SFX = [T(.sine, 60, 1800, 0.25, vol: 0.18, volEnd: 0.02)]
    static let error: ChipSynth.SFX = [T(.square(0.5), 220, 220, 0.12, vol: 0.15), T(.square(0.5), 165, 165, 0.2, vol: 0.15, volEnd: 0)]
}
