import Foundation

/// Cinder Ridge's music engine: a small multi-instrument sequencer with physically-inspired voices
/// (plucked guitar strings, soft piano, string pads, flute, bells, marimba, bass, light drums)
/// and a stereo reverb. Runs on the emulation thread inside the synth's render call.
final class CRMusic {
    enum Inst: Int { case guitar, keys, pad, flute, bass, bell, marimba, kick, snare, shaker, tom, brass, strings }

    struct Ev { var step: Int; var inst: Inst; var midi: Int; var len: Int; var vel: Float; var pan: Float }

    struct Song {
        var bpm: Double
        var events: [Ev]
        var length: Int      // in 16th-note steps
        var reverb: Float = 0.3
    }

    private struct Voice {
        var inst: Inst = .keys
        var active = false
        var freq = 0.0
        var t = 0            // samples since note on
        var dur = 0          // note length in samples
        var vel: Float = 0
        var panL: Float = 0.7, panR: Float = 0.7
        var p1 = 0.0, p2 = 0.0, p3 = 0.0
        var lp: Float = 0, lp2: Float = 0
        var ksIdx = 0
        var seed: UInt32 = 1
        var age = 0
    }

    private struct Comb {
        var buf: [Float]; var idx = 0; var store: Float = 0
        init(_ n: Int) { buf = [Float](repeating: 0, count: n) }
        @inline(__always) mutating func run(_ x: Float, _ fb: Float, _ damp: Float) -> Float {
            let y = buf[idx]
            store = y * (1 - damp) + store * damp
            buf[idx] = x + store * fb
            idx += 1; if idx == buf.count { idx = 0 }
            return y
        }
    }

    private struct Allpass {
        var buf: [Float]; var idx = 0
        init(_ n: Int) { buf = [Float](repeating: 0, count: n) }
        @inline(__always) mutating func run(_ x: Float) -> Float {
            let b = buf[idx]
            buf[idx] = x + b * 0.5
            idx += 1; if idx == buf.count { idx = 0 }
            return b - x
        }
    }

    let sr: Double
    private var voices = [Voice](repeating: Voice(), count: 28)
    /// Karplus-Strong string buffers, one per voice slot (kept apart so they mutate in place).
    private var ks = [[Float]](repeating: [], count: 28)
    private var combsL: [Comb], combsR: [Comb], apL: [Allpass], apR: [Allpass]
    private var song: Song?
    private var stepSamples = 1.0
    private var stepPos = 0.0
    private var step = 0
    private var cursor = 0
    private var ageCounter = 0
    private var noise: UInt32 = 22222
    /// 0...1, set by the game every frame (ducking and crossfades). Smoothed per sample.
    var volume: Double = 0
    private var vol: Float = 0
    private(set) var current = ""

    init(sampleRate: Double) {
        sr = sampleRate
        let k = sampleRate / 44100
        combsL = [1116, 1188, 1277, 1356].map { Comb(Int(Double($0) * k)) }
        combsR = [1139, 1211, 1300, 1379].map { Comb(Int(Double($0) * k)) }
        apL = [556, 441].map { Allpass(Int(Double($0) * k)) }
        apR = [579, 464].map { Allpass(Int(Double($0) * k)) }
    }

    func play(_ key: String) {
        current = key
        song = CRCompositions.song(key)
        if let s = song { stepSamples = sr * 60 / s.bpm / 4 }
        stepPos = 0; step = 0; cursor = 0
        for i in voices.indices where voices[i].active { voices[i].dur = min(voices[i].dur, voices[i].t) }
    }

    @inline(__always) private func rnd() -> Float {
        noise ^= noise << 13; noise ^= noise >> 17; noise ^= noise << 5
        return Float(noise & 0xFFFF) / 32768 - 1
    }

    private func noteOn(_ e: Ev) {
        var slot = voices.firstIndex { !$0.active }
        if slot == nil {
            var oldest = 0
            for i in voices.indices where voices[i].age < voices[oldest].age { oldest = i }
            slot = oldest
        }
        guard let i = slot else { return }
        var v = Voice()
        v.inst = e.inst; v.active = true
        v.freq = 440 * pow(2, Double(e.midi - 69) / 12)
        v.dur = Int(Double(e.len) * stepSamples)
        v.vel = e.vel
        let pan = max(-1, min(1, e.pan))
        v.panL = sqrt((1 - pan) / 2) * 1.41; v.panR = sqrt((1 + pan) / 2) * 1.41
        ageCounter += 1; v.age = ageCounter
        v.seed = UInt32(truncatingIfNeeded: ageCounter &* 2_654_435_761) | 1
        if e.inst == .guitar {
            let n = max(2, Int(sr / v.freq))
            var buf = [Float](repeating: 0, count: n)
            var prev: Float = 0
            for k in 0..<n {
                let r = rnd()
                prev = prev * 0.55 + r * 0.45          // soften the pluck a little
                buf[k] = prev
            }
            ks[i] = buf
        }
        voices[i] = v
    }

    /// Adds the music into an interleaved stereo buffer.
    func render(_ out: UnsafeMutablePointer<Float>, _ n: Int) {
        let target = Float(max(0, min(1, volume)))
        if target <= 0.0001 && vol <= 0.0001 && !voices.contains(where: { $0.active }) { return }
        let wetAmt = song?.reverb ?? 0.3
        let twoPi = 2 * Double.pi
        for i in 0..<n {
            // Sequencer
            if let s = song {
                stepPos -= 1
                if stepPos <= 0 {
                    stepPos += stepSamples
                    while cursor < s.events.count && s.events[cursor].step == step {
                        noteOn(s.events[cursor]); cursor += 1
                    }
                    step += 1
                    if step >= s.length { step = 0; cursor = 0 }
                }
            }
            var l: Float = 0, r: Float = 0, send: Float = 0
            for vi in 0..<voices.count where voices[vi].active {
                var v = voices[vi]
                let t = Double(v.t) / sr
                let released = v.t > v.dur
                let rt = released ? Double(v.t - v.dur) / sr : 0
                var s: Float = 0
                var sendK: Float = 0.3
                switch v.inst {
                case .guitar:
                    let n = ks[vi].count
                    let a = ks[vi][v.ksIdx]
                    let b = ks[vi][v.ksIdx + 1 < n ? v.ksIdx + 1 : 0]
                    let damp: Float = released ? 0.985 : 0.9985
                    ks[vi][v.ksIdx] = (a + b) * 0.5 * damp
                    v.ksIdx += 1; if v.ksIdx >= n { v.ksIdx = 0 }
                    v.lp += (a - v.lp) * 0.6
                    s = v.lp * 0.55
                    sendK = 0.25
                    if t > 4 || (released && rt > 0.5) { v.active = false }
                case .keys:
                    v.p1 += v.freq / sr; if v.p1 > 1 { v.p1 -= 1 }
                    let ph = v.p1 * twoPi
                    let decay = exp(-t / (1.1 * pow(440 / v.freq, 0.35)))
                    var x = sin(ph) + 0.32 * sin(2 * ph) * exp(-t / 0.3) + 0.12 * sin(3 * ph) * exp(-t / 0.12)
                    x *= decay * min(1, t / 0.004)
                    if released { x *= exp(-rt / 0.12) }
                    s = Float(x) * 0.32
                    sendK = 0.3
                    if (released && rt > 0.6) || decay < 0.002 { v.active = false }
                case .pad, .strings:
                    let det = [0.997, 1.0, 1.0031]
                    var x = 0.0
                    v.p1 += v.freq * det[0] / sr; if v.p1 > 1 { v.p1 -= 1 }
                    v.p2 += v.freq * det[1] / sr; if v.p2 > 1 { v.p2 -= 1 }
                    v.p3 += v.freq * det[2] / sr; if v.p3 > 1 { v.p3 -= 1 }
                    x = (v.p1 * 2 - 1) + (v.p2 * 2 - 1) + (v.p3 * 2 - 1)
                    let cut: Float = v.inst == .pad ? 0.045 : 0.09
                    v.lp += (Float(x) - v.lp) * cut
                    v.lp2 += (v.lp - v.lp2) * cut
                    let atk = v.inst == .pad ? 0.7 : 0.03
                    var env = min(1, t / atk)
                    if released { env *= exp(-rt / (v.inst == .pad ? 0.9 : 0.15)) }
                    s = v.lp2 * Float(env) * 0.16
                    sendK = 0.45
                    if released && rt > (v.inst == .pad ? 3.5 : 0.8) { v.active = false }
                case .flute:
                    let vib = t > 0.22 ? sin(t * 2 * .pi * 5.2) * 0.004 * min(1, (t - 0.22) * 3) : 0
                    v.p1 += v.freq * (1 + vib) / sr; if v.p1 > 1 { v.p1 -= 1 }
                    let ph = v.p1 * twoPi
                    var x = sin(ph) + 0.18 * sin(2 * ph) + 0.06 * sin(3 * ph)
                    v.lp += (rnd() - v.lp) * 0.08
                    x += Double(v.lp) * 0.25
                    var env = min(1, t / 0.07)
                    if released { env *= exp(-rt / 0.1) }
                    s = Float(x * env) * 0.22
                    sendK = 0.45
                    if released && rt > 0.6 { v.active = false }
                case .bass:
                    v.p1 += v.freq / sr; if v.p1 > 1 { v.p1 -= 1 }
                    let ph = v.p1 * twoPi
                    let tri = v.p1 < 0.5 ? v.p1 * 4 - 1 : 3 - v.p1 * 4
                    var x = sin(ph) * 0.8 + tri * 0.3
                    var env = min(1, t / 0.006) * (0.65 + 0.35 * exp(-t / 0.25))
                    if released { env *= exp(-rt / 0.07) }
                    x *= env
                    s = Float(x) * 0.34
                    sendK = 0.05
                    if released && rt > 0.4 { v.active = false }
                case .bell:
                    v.p1 += v.freq / sr; if v.p1 > 1 { v.p1 -= 1 }
                    v.p2 += v.freq * 2.76 / sr; if v.p2 > 1 { v.p2 -= 1 }
                    v.p3 += v.freq * 5.4 / sr; if v.p3 > 1 { v.p3 -= 1 }
                    let x = sin(v.p1 * twoPi) * exp(-t / 1.3) + 0.45 * sin(v.p2 * twoPi) * exp(-t / 0.45) + 0.2 * sin(v.p3 * twoPi) * exp(-t / 0.15)
                    s = Float(x * min(1, t / 0.002)) * 0.16
                    sendK = 0.55
                    if t > 3 { v.active = false }
                case .marimba:
                    v.p1 += v.freq / sr; if v.p1 > 1 { v.p1 -= 1 }
                    v.p2 += v.freq * 4 / sr; if v.p2 > 1 { v.p2 -= 1 }
                    let x = (sin(v.p1 * twoPi) + 0.35 * sin(v.p2 * twoPi) * exp(-t / 0.04)) * exp(-t / 0.38)
                    s = Float(x * min(1, t / 0.002)) * 0.3
                    sendK = 0.25
                    if t > 1.6 { v.active = false }
                case .brass:
                    v.p1 += v.freq / sr; if v.p1 > 1 { v.p1 -= 1 }
                    v.p2 += v.freq * 1.004 / sr; if v.p2 > 1 { v.p2 -= 1 }
                    let x = (v.p1 * 2 - 1) + (v.p2 * 2 - 1)
                    let open = Float(0.03 + 0.12 * min(1, t / 0.08))
                    v.lp += (Float(x) - v.lp) * open
                    var env = min(1, t / 0.04)
                    if released { env *= exp(-rt / 0.1) }
                    s = v.lp * Float(env) * 0.17
                    sendK = 0.35
                    if released && rt > 0.6 { v.active = false }
                case .kick:
                    let f = 45 + 90 * exp(-t / 0.035)
                    v.p1 += f / sr; if v.p1 > 1 { v.p1 -= 1 }
                    s = Float(sin(v.p1 * twoPi) * exp(-t / 0.16)) * 0.55
                    sendK = 0.05
                    if t > 0.5 { v.active = false }
                case .tom:
                    let f = v.freq * (0.7 + 0.3 * exp(-t / 0.06))
                    v.p1 += f / sr; if v.p1 > 1 { v.p1 -= 1 }
                    s = Float(sin(v.p1 * twoPi) * exp(-t / 0.22)) * 0.4
                    sendK = 0.2
                    if t > 0.7 { v.active = false }
                case .snare:
                    let nz = rnd()
                    v.lp += (nz - v.lp) * 0.5
                    v.p1 += 190 / sr; if v.p1 > 1 { v.p1 -= 1 }
                    s = (v.lp * Float(exp(-t / 0.09)) * 0.4 + Float(sin(v.p1 * twoPi) * exp(-t / 0.05)) * 0.25) * 0.8
                    sendK = 0.2
                    if t > 0.4 { v.active = false }
                case .shaker:
                    let nz = rnd()
                    let hp = nz - v.lp
                    v.lp = nz
                    s = hp * Float(exp(-t / 0.035)) * 0.1
                    sendK = 0.1
                    if t > 0.2 { v.active = false }
                }
                s *= v.vel
                l += s * v.panL; r += s * v.panR
                send += s * sendK
                v.t += 1
                voices[vi] = v
            }
            // Reverb
            var wl: Float = 0, wr: Float = 0
            let inp = send * 0.2
            for c in 0..<4 { wl += combsL[c].run(inp, 0.83, 0.25); wr += combsR[c].run(inp, 0.83, 0.25) }
            for a in 0..<2 { wl = apL[a].run(wl); wr = apR[a].run(wr) }
            vol += (target - vol) * 0.0006
            let ol = (l + wl * wetAmt * 3) * vol, or = (r + wr * wetAmt * 3) * vol
            out[i * 2] += ol / (1 + abs(ol))
            out[i * 2 + 1] += or / (1 + abs(or))
        }
    }
}

// MARK: - Compositions

/// Builds songs from chord charts, accompaniment patterns and written melodies.
final class CRArranger {
    typealias Inst = CRMusic.Inst
    var events: [CRMusic.Ev] = []
    var bar = 0
    let barSteps = 16

    static let pcs: [Character: Int] = ["C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11]

    static func noteNumber(_ s: Substring) -> Int? {
        var c = Array(s)
        guard !c.isEmpty, let base = pcs[c.removeFirst()] else { return nil }
        var pc = base
        if c.first == "#" { pc += 1; c.removeFirst() } else if c.first == "b" { pc -= 1; c.removeFirst() }
        guard let oct = Int(String(c)) else { return nil }
        return 12 * (oct + 1) + pc
    }

    /// (root pitch class, intervals)
    static func chord(_ name: String) -> (Int, [Int]) {
        var c = Array(name)
        guard !c.isEmpty, var pc = pcs[c.removeFirst()] else { return (0, [0, 4, 7]) }
        if c.first == "#" { pc += 1; c.removeFirst() } else if c.first == "b" { pc -= 1; c.removeFirst() }
        let q = String(c)
        let iv: [Int]
        switch q {
        case "m": iv = [0, 3, 7]
        case "7": iv = [0, 4, 7, 10]
        case "m7": iv = [0, 3, 7, 10]
        case "maj7": iv = [0, 4, 7, 11]
        case "sus2": iv = [0, 2, 7]
        case "sus4": iv = [0, 5, 7]
        case "add9": iv = [0, 4, 7, 14]
        case "madd9": iv = [0, 3, 7, 14]
        case "dim": iv = [0, 3, 6]
        default: iv = [0, 4, 7]
        }
        return ((pc + 12) % 12, iv)
    }

    /// Chord per half bar, from tokens like "G", "C_D" (two chords in one bar).
    func halves(_ chart: String) -> [(Int, [Int])] {
        var out: [(Int, [Int])] = []
        for tok in chart.split(separator: " ") {
            let parts = tok.split(separator: "_").map(String.init)
            if parts.count == 2 { out.append(CRArranger.chord(parts[0])); out.append(CRArranger.chord(parts[1])) }
            else { let c = CRArranger.chord(parts[0]); out.append(c); out.append(c) }
        }
        return out
    }

    func add(_ step: Int, _ inst: Inst, _ midi: Int, _ len: Int, _ vel: Float, _ pan: Float = 0) {
        events.append(CRMusic.Ev(step: step, inst: inst, midi: midi, len: len, vel: vel, pan: pan))
    }

    /// One section: chords for N bars, with a closure adding layers. Advances the bar counter.
    func section(_ chart: String, _ build: (Sec) -> Void) {
        let s = Sec(self, start: bar * barSteps, chords: halves(chart))
        build(s)
        bar += s.chords.count / 2
    }

    func song(bpm: Double, reverb: Float = 0.3) -> CRMusic.Song {
        events.sort { $0.step < $1.step }
        return CRMusic.Song(bpm: bpm, events: events, length: bar * barSteps, reverb: reverb)
    }

    final class Sec {
        let a: CRArranger
        let start: Int
        let chords: [(Int, [Int])]
        init(_ a: CRArranger, start: Int, chords: [(Int, [Int])]) { self.a = a; self.start = start; self.chords = chords }
        var bars: Int { chords.count / 2 }

        func chordAt(_ step: Int) -> (Int, [Int]) { chords[min(chords.count - 1, step / 8)] }

        /// Guitar voicing: low root, fifth, octave, third, fifth, top.
        func voicing(_ c: (Int, [Int])) -> [Int] {
            var r = 36 + c.0
            if r < 40 { r += 12 }
            let iv = c.1
            let top = iv.count > 3 ? r + 12 + iv[3] : r + 24
            return [r, r + iv[2], r + 12, r + 12 + iv[1], r + 12 + iv[2], top]
        }

        /// Fingerpicked guitar. pattern: one entry per 8th note, index into the voicing (-1 rests).
        func guitar(_ pattern: [Int] = [0, 3, 1, 4, 0, 3, 1, 5], vel: Float = 0.8, sixteenths: Bool = false) {
            let unit = sixteenths ? 1 : 2
            let per = 16 / unit
            for b in 0..<bars {
                for k in 0..<per {
                    let idx = pattern[k % pattern.count]
                    if idx < 0 { continue }
                    let st = b * 16 + k * unit
                    let v = voicing(chordAt(st))
                    let accent: Float = k % (per / 2) == 0 ? 1.0 : 0.78
                    a.add(start + st, .guitar, v[min(idx, v.count - 1)], 8, vel * accent, idx == 0 ? -0.15 : 0.25)
                }
            }
        }

        /// Sustained chord pad, one per half bar where the chord changes.
        func pad(_ inst: Inst = .pad, vel: Float = 0.6, octave: Int = 0) {
            var i = 0
            while i < chords.count {
                var j = i + 1
                while j < chords.count && chords[j].0 == chords[i].0 && chords[j].1 == chords[i].1 { j += 1 }
                let c = chords[i]
                var r = 48 + c.0 + octave * 12
                if r > 55 + octave * 12 { r -= 12 }
                for (n, iv) in c.1.enumerated() {
                    a.add(start + i * 8, inst, r + iv + (n == 0 ? 12 : 0), (j - i) * 8 - 1, vel, n % 2 == 0 ? -0.35 : 0.35)
                }
                i = j
            }
        }

        /// Bass line. style 0: root on 1 and fifth on 3; 1: driving 8ths on the root; 2: root whole notes; 3: walking quarters.
        func bass(style: Int = 0, vel: Float = 0.8) {
            for h in 0..<chords.count {
                let c = chords[h]
                var r = 28 + c.0
                if r < 33 { r += 12 }
                let st = start + h * 8
                switch style {
                case 1: for k in 0..<4 { a.add(st + k * 2, .bass, r, 2, vel * (k % 2 == 0 ? 1 : 0.8)) }
                case 2: if h % 2 == 0 { a.add(st, .bass, r, 16, vel) } else if chords[h].0 != chords[h - 1].0 { a.add(st, .bass, r, 8, vel) }
                case 3: a.add(st, .bass, r, 3, vel); a.add(st + 4, .bass, r + c.1[h % 2 == 0 ? 2 : 1], 3, vel * 0.85)
                default:
                    let f = r + c.1[2] - 12
                    a.add(st, .bass, h % 2 == 0 ? r : (f < 28 ? f + 12 : f), 7, vel)
                }
            }
        }

        /// Arpeggio of chord tones in the middle register (keys, marimba, bells).
        func arp(_ inst: Inst, _ pattern: [Int], vel: Float, octave: Int = 0, sixteenths: Bool = false, len: Int = 3) {
            let unit = sixteenths ? 1 : 2
            for b in 0..<bars {
                for k in 0..<(16 / unit) {
                    let idx = pattern[k % pattern.count]
                    if idx < 0 { continue }
                    let st = b * 16 + k * unit
                    let c = chordAt(st)
                    var r = 60 + c.0 + octave * 12
                    if r > 66 + octave * 12 { r -= 12 }
                    let tones = c.1 + [12, 12 + c.1[1], 12 + c.1[2]]
                    a.add(start + st, inst, r + tones[idx % tones.count], len, vel, k % 2 == 0 ? -0.3 : 0.3)
                }
            }
        }

        /// Off-beat chord stabs.
        func stabs(_ inst: Inst, vel: Float, every: [Int] = [2, 6, 10, 14], len: Int = 2) {
            for b in 0..<bars {
                for k in every {
                    let st = b * 16 + k
                    let c = chordAt(st)
                    var r = 60 + c.0
                    if r > 66 { r -= 12 }
                    for iv in c.1.prefix(3) { a.add(start + st, inst, r + iv, len, vel) }
                }
            }
        }

        /// A written line: "F#5:3 E5:1 r:2 ..." durations in 8th notes ('|' separators are ignored).
        func line(_ text: String, _ inst: Inst, vel: Float, transpose: Int = 0, pan: Float = 0, staccato: Bool = false) {
            var st = 0
            for tok in text.split(separator: " ") where tok != "|" {
                let parts = tok.split(separator: ":")
                let dur = parts.count > 1 ? (Int(parts[1]) ?? 1) : 1
                if parts[0] != "r", let n = CRArranger.noteNumber(parts[0]) {
                    a.add(start + st * 2, inst, n + transpose, staccato ? max(1, dur) : dur * 2 - 1, vel, pan)
                }
                st += dur
            }
        }

        /// Drums: one string per bar of 16 characters (k kick, s snare, h shaker, t tom, T high tom). Repeats.
        func drums(_ pattern: String, vel: Float = 0.8) {
            let chars = Array(pattern.replacingOccurrences(of: " ", with: ""))
            for b in 0..<bars {
                for k in 0..<16 {
                    let ch = chars[(b * 16 + k) % chars.count]
                    let st = start + b * 16 + k
                    switch ch {
                    case "k": a.add(st, .kick, 36, 2, vel)
                    case "s": a.add(st, .snare, 38, 2, vel * 0.8)
                    case "h": a.add(st, .shaker, 42, 1, vel * (k % 4 == 2 ? 1 : 0.6), 0.3)
                    case "t": a.add(st, .tom, 45, 2, vel, -0.2)
                    case "T": a.add(st, .tom, 52, 2, vel, 0.2)
                    default: break
                    }
                }
            }
        }
    }
}

enum CRCompositions {
    typealias A = CRArranger

    static func song(_ key: String) -> CRMusic.Song? {
        switch key {
        case "title": return title(prologue: false)
        case "prologue": return title(prologue: true)
        case "day": return day()
        case "town": return town()
        case "night": return night()
        case "home": return home()
        case "cave": return cave()
        case "danger": return danger()
        case "fire": return fire()
        case "boss": return boss()
        case "ending": return ending()
        default: return nil
        }
    }

    /// "Cinder Ridge": fingerpicked guitar, a piano theme and strings.
    static func title(prologue: Bool) -> CRMusic.Song {
        let a = A()
        let melody = "A5:3 G5:1 F5:2 E5:2 | D5:4 F5:4 | C5:3 D5:1 E5:2 F5:2 | G5:6 r:2 | A5:3 G5:1 F5:2 A5:2 | D6:4 C6:2 Bb5:2 | A5:2 G5:2 F5:2 E5:2 | E5:4 C#5:4"
        let chart = "Dm Bb F C Dm Bb Gm A"
        if prologue {
            a.section(chart) { s in s.arp(.keys, [0, 2, 4, 2, 1, 2, 4, 2], vel: 0.5, len: 6); s.pad(vel: 0.5) }
            return a.song(bpm: 62, reverb: 0.45)
        }
        a.section("Dm Bb F C") { s in s.guitar(vel: 0.75) }
        a.section(chart) { s in s.guitar(vel: 0.7); s.bass(style: 2, vel: 0.6); s.line(melody, .keys, vel: 0.85) }
        a.section(chart) { s in
            s.guitar(vel: 0.7); s.bass(style: 0, vel: 0.65); s.pad(vel: 0.55)
            s.line(melody, .flute, vel: 0.8)
            s.line("r:8 | r:4 A6:2 F6:2 | r:8 | r:4 G6:2 E6:2 | r:8 | r:4 D7:2 A6:2 | r:8 | r:4 E6:4", .bell, vel: 0.5, pan: 0.4)
        }
        a.section("Bb C Dm Dm") { s in s.guitar([0, 3, 1, 4, -1, 3, -1, 5], vel: 0.6); s.pad(vel: 0.5) }
        return a.song(bpm: 72, reverb: 0.4)
    }

    /// "Morning on the Ridge": the overworld theme. Folk guitar, flute and bells.
    static func day() -> CRMusic.Song {
        let a = A()
        let melA = "F#5:3 E5:1 D5:2 A4:2 | C#5:3 D5:1 E5:4 | D5:3 C#5:1 B4:2 F#4:2 | G4:2 A4:2 B4:4 | F#5:3 E5:1 D5:2 A5:2 | A5:3 G5:1 E5:4 | D5:2 E5:2 G5:2 F#5:1 E5:1 | E5:6 r:2"
        let melB = "B5:2 G5:2 E5:2 G5:2 | B5:3 A5:1 G5:4 | A5:2 F#5:2 D5:2 F#5:2 | A5:3 G5:1 E5:4 | F#5:2 D5:2 B4:2 D5:2 | G5:3 F#5:1 E5:2 D5:2 | E5:2 F#5:2 G5:2 B5:2 | A5:4 C#5:2 E5:2"
        a.section("D G D A") { s in s.guitar(vel: 0.8) }
        a.section("D A Bm G D A G A") { s in
            s.guitar(vel: 0.72); s.bass(vel: 0.55); s.line(melA, .flute, vel: 0.85)
            s.drums("....h.......h...", vel: 0.5)
        }
        a.section("Em G D A Bm G Em A") { s in
            s.guitar(vel: 0.72); s.bass(vel: 0.6); s.pad(vel: 0.45)
            s.line(melB, .bell, vel: 0.75, pan: 0.2)
            s.line(melB, .flute, vel: 0.35, transpose: -12, pan: -0.2)
            s.drums("k...h...k...h.h.", vel: 0.45)
        }
        a.section("D A Bm G D A G A") { s in
            s.guitar(vel: 0.72); s.bass(vel: 0.6); s.pad(vel: 0.4)
            s.line(melA, .flute, vel: 0.85)
            s.line("r:8 | r:4 A5:4 | r:8 | r:4 D6:4 | r:8 | r:4 C#6:4 | r:8 | r:4 E6:4", .bell, vel: 0.45, pan: 0.4)
            s.drums("k...h...k...h.h.", vel: 0.45)
        }
        a.section("G A D D") { s in s.guitar([0, 3, 1, 4, 2, 3, 1, 5], vel: 0.65); s.pad(vel: 0.45) }
        return a.song(bpm: 88, reverb: 0.33)
    }

    /// "Pinecrest Square": bouncy marimba, piano stabs and a walking bass.
    static func town() -> CRMusic.Song {
        let a = A()
        let melA = "A5:1 C6:1 A5:1 F5:1 G5:2 A5:2 | G5:2 E5:2 C5:4 | D5:1 F5:1 A5:1 D6:1 C6:2 A5:2 | Bb5:3 A5:1 G5:4 | A5:1 C6:1 A5:1 F5:1 G5:2 A5:2 | G5:2 C6:2 E6:4 | D6:2 C6:2 Bb5:2 A5:2 | G5:6 r:2"
        let melB = "F5:4 E5:2 D5:2 | E5:4 C5:4 | D5:3 E5:1 F5:2 G5:2 | A5:6 r:2 | Bb5:4 A5:2 G5:2 | A5:2 G5:2 E5:4 | F5:2 A5:2 C6:2 A5:2 | G5:4 E5:2 C5:2"
        for pass in 0..<2 {
            a.section("F C Dm Bb F C Bb C") { s in
                s.line(melA, .marimba, vel: 0.85, transpose: pass == 1 ? 12 : 0)
                if pass == 1 { s.line(melA, .flute, vel: 0.35) }
                s.stabs(.keys, vel: 0.45); s.bass(style: 3, vel: 0.65); s.drums("k.h.s.h.k.h.s.hh", vel: 0.5)
            }
            a.section("Dm Am Bb F Gm C F C") { s in
                s.line(melB, .flute, vel: 0.8)
                s.arp(.marimba, [0, 1, 2, 3, 2, 1], vel: 0.35, octave: 0, len: 2)
                s.bass(style: 3, vel: 0.6); s.pad(vel: 0.3); s.drums("k.h.s.h.k.h.s.h.", vel: 0.45)
            }
        }
        return a.song(bpm: 112, reverb: 0.25)
    }

    /// "Fireflies": night on the ridge. Slow piano, strings and a distant flute.
    static func night() -> CRMusic.Song {
        let a = A()
        let mel = "r:4 E5:2 D5:2 | C5:6 r:2 | r:2 E5:2 G5:2 A5:2 | G5:6 r:2 | r:4 A5:2 B5:2 | C6:3 B5:1 A5:4 | G5:4 E5:4 | E5:6 r:2"
        let chart = "Am Fmaj7 C G Am Fmaj7 Em7 Esus4_E"
        a.section(chart) { s in s.arp(.keys, [0, 2, 4, 2, 1, 2, 4, 2], vel: 0.45, len: 6); s.pad(vel: 0.45) }
        a.section(chart) { s in
            s.arp(.keys, [0, 2, 4, 2, 1, 2, 4, 2], vel: 0.42, len: 6); s.pad(vel: 0.5); s.bass(style: 2, vel: 0.45)
            s.line(mel, .flute, vel: 0.7)
            s.line("r:6 E6:2 | r:8 | r:4 G6:2 r:2 | r:8 | r:6 C7:2 | r:8 | r:2 B6:2 r:4 | r:8", .bell, vel: 0.35, pan: 0.5)
        }
        a.section("Fmaj7 G Am Am") { s in s.pad(vel: 0.5); s.arp(.bell, [4, -1, 2, -1, 0, -1, -1, -1], vel: 0.3, octave: 1, len: 8) }
        return a.song(bpm: 64, reverb: 0.5)
    }

    /// "Tower Nine": the cozy theme inside the lookout. Guitar and soft piano.
    static func home() -> CRMusic.Song {
        let a = A()
        let mel = "B4:2 D5:2 G5:3 F#5:1 | E5:4 G5:4 | B4:2 E5:2 G5:2 F#5:2 | F#5:4 A5:4 | B5:3 A5:1 G5:2 D5:2 | E5:2 G5:2 B5:4 | A5:2 G5:2 E5:2 C5:2 | D5:6 r:2"
        let chart = "G Cmaj7 Em D G Cmaj7 Am7 Dsus4_D"
        a.section(chart) { s in s.guitar([0, 3, 2, 4, 1, 3, 2, 4], vel: 0.7) }
        a.section(chart) { s in s.guitar([0, 3, 2, 4, 1, 3, 2, 4], vel: 0.65); s.line(mel, .keys, vel: 0.75); s.pad(vel: 0.3) }
        a.section(chart) { s in s.guitar([0, 3, 2, 4, 1, 3, 2, 4], vel: 0.65); s.line(mel, .flute, vel: 0.6, transpose: 0); s.bass(style: 2, vel: 0.45); s.pad(vel: 0.35) }
        return a.song(bpm: 72, reverb: 0.35)
    }

    /// "Fernhollow": the cave. Low strings, dripping bells and a lonely flute.
    static func cave() -> CRMusic.Song {
        let a = A()
        let chart = "Dm Dm Bb Bb Gm Gm A A"
        a.section(chart) { s in
            s.pad(vel: 0.55, octave: -1); s.bass(style: 2, vel: 0.5)
            s.line("D6:2 r:6 | r:4 A6:2 r:2 | r:8 | F6:2 r:6 | r:8 | Bb6:2 r:6 | r:4 E6:2 r:2 | r:8", .bell, vel: 0.35, pan: -0.4)
        }
        a.section(chart) { s in
            s.pad(vel: 0.55, octave: -1); s.bass(style: 2, vel: 0.5)
            s.line("r:8 | A5:4 F5:2 E5:2 | D5:8 | r:8 | r:4 G5:2 A5:2 | Bb5:4 A5:4 | C#5:4 E5:4 | D5:6 r:2", .flute, vel: 0.55)
            s.line("r:8 | r:8 | r:4 D7:2 r:2 | r:8 | r:8 | r:8 | r:8 | r:4 A6:2 r:2", .bell, vel: 0.3, pan: 0.4)
        }
        return a.song(bpm: 56, reverb: 0.6)
    }

    /// Something is chasing you.
    static func danger() -> CRMusic.Song {
        let a = A()
        let lead = "E5:2 G5:2 B5:4 | A5:2 G5:2 F#5:4 | E5:2 G5:2 C6:4 | D6:4 B5:4 | E5:2 G5:2 B5:4 | E6:4 D6:2 B5:2 | C6:2 B5:2 A5:2 G5:2 | F#5:4 D#5:4"
        a.section("Em Em C D Em Em C B") { s in
            s.bass(style: 1, vel: 0.75)
            s.guitar([0, 3, 4, 3, 0, 3, 4, 5], vel: 0.55, sixteenths: true)
            s.stabs(.strings, vel: 0.5, every: [0, 6, 12], len: 3)
            s.line(lead, .brass, vel: 0.6)
            s.drums("k..tk.s.k..tk.sT", vel: 0.6)
        }
        return a.song(bpm: 132, reverb: 0.22)
    }

    /// The ridge is burning.
    static func fire() -> CRMusic.Song {
        let a = A()
        let mel = "E5:3 D5:1 C5:2 B4:2 | A4:4 C5:4 | B4:3 C5:1 D5:4 | E5:8 | E5:3 F5:1 G5:2 A5:2 | F5:4 C5:4 | D5:2 E5:2 F5:2 D5:2 | G#5:8"
        for pass in 0..<2 {
            a.section("Am F G Em Am F G E") { s in
                s.pad(.strings, vel: 0.5); s.bass(style: 1, vel: 0.65)
                s.arp(.keys, [0, 2, 4, 2], vel: 0.35, sixteenths: true, len: 1)
                s.line(mel, pass == 0 ? .flute : .brass, vel: 0.75)
                s.drums(pass == 0 ? "t...t...t...t.T." : "k.t.k.s.k.t.k.sT", vel: 0.6)
            }
        }
        return a.song(bpm: 112, reverb: 0.3)
    }

    /// The Cinder Warden.
    static func boss() -> CRMusic.Song {
        let a = A()
        let lead = "C5:4 Eb5:2 G5:2 | F5:2 Eb5:2 D5:4 | Eb5:2 F5:2 Ab5:4 | Bb5:4 G5:4 | C6:3 Bb5:1 G5:4 | Ab5:2 G5:2 F5:4 | Eb5:2 F5:2 G5:2 Ab5:2 | B5:4 D6:4"
        for pass in 0..<2 {
            a.section("Cm Cm Ab Bb Cm Cm Ab G") { s in
                s.bass(style: 1, vel: 0.85)
                s.stabs(.strings, vel: 0.55, every: [0, 3, 6, 10, 12], len: 2)
                s.line(lead, .brass, vel: 0.7, transpose: pass == 1 ? 12 : 0)
                if pass == 1 { s.line(lead, .strings, vel: 0.4) }
                s.drums("k.s.k.s.kks.k.sT", vel: 0.75)
            }
        }
        a.section("Ab Bb G G") { s in s.pad(.strings, vel: 0.6); s.bass(style: 1, vel: 0.8); s.drums("t.t.T.T.t.t.TTTT", vel: 0.7) }
        return a.song(bpm: 144, reverb: 0.25)
    }

    /// "Lookout Nine, Signing Off".
    static func ending() -> CRMusic.Song {
        let a = A()
        let mel = "E5:3 D5:1 C5:2 G5:2 | D5:4 B4:4 | C5:2 E5:2 A5:3 G5:1 | F5:6 r:2 | E5:3 F5:1 G5:2 C6:2 | B5:4 D6:2 B5:2 | A5:3 G5:1 F5:2 D5:2 | C5:6 r:2"
        let chart = "C G Am F C G F_G C"
        a.section("C G Am F") { s in s.guitar(vel: 0.7) }
        a.section(chart) { s in s.guitar(vel: 0.65); s.line(mel, .flute, vel: 0.8); s.bass(vel: 0.55); s.pad(vel: 0.35) }
        a.section(chart) { s in
            s.guitar(vel: 0.65); s.bass(vel: 0.6); s.pad(vel: 0.5)
            s.line(mel, .keys, vel: 0.8, transpose: 12)
            s.line(mel, .bell, vel: 0.35, transpose: 12, pan: 0.4)
            s.drums("k...h...k...h.h.", vel: 0.4)
        }
        return a.song(bpm: 76, reverb: 0.4)
    }
}
