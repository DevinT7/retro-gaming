import Foundation

/// Cinder Ridge music and sound effects, built for the shared synthesizer with soft sine and triangle voices.
enum CRSound {
    typealias T = ChipSynth.Tone

    // MARK: Sound effects

    static let swing: ChipSynth.SFX = [T(.noise, 1800, 5200, 0.09, vol: 0.10, volEnd: 0)]
    static let hit: ChipSynth.SFX = [T(.square(0.5), 220, 110, 0.06, vol: 0.16, volEnd: 0.04), T(.noise, 900, 300, 0.06, vol: 0.12, volEnd: 0)]
    static let cut: ChipSynth.SFX = [T(.noise, 3000, 1200, 0.07, vol: 0.14, volEnd: 0.02), T(.noise, 1400, 600, 0.06, vol: 0.08, volEnd: 0)]
    static let grass: ChipSynth.SFX = [T(.noise, 5000, 2500, 0.06, vol: 0.08, volEnd: 0)]
    static let enemyDie: ChipSynth.SFX = [T(.noise, 1200, 200, 0.22, vol: 0.16, volEnd: 0), T(.sine, 600, 200, 0.18, vol: 0.08, volEnd: 0)]
    static let bossDie: ChipSynth.SFX = [T(.noise, 800, 60, 0.9, vol: 0.3, volEnd: 0), T(.sine, 300, 40, 1.2, vol: 0.2, volEnd: 0)]
    static let hurt: ChipSynth.SFX = [T(.square(0.25), 330, 160, 0.12, vol: 0.16, volEnd: 0.02), T(.noise, 600, 200, 0.08, vol: 0.1, volEnd: 0)]
    static let down: ChipSynth.SFX = [T(.triangle, 392, 330, 0.25, vol: 0.25), T(.triangle, 294, 262, 0.25, vol: 0.25), T(.triangle, 220, 196, 0.8, vol: 0.25, volEnd: 0)]
    static let door: ChipSynth.SFX = [T(.noise, 400, 200, 0.12, vol: 0.12, volEnd: 0.02), T(.triangle, 140, 110, 0.1, vol: 0.2, volEnd: 0)]
    static let roll: ChipSynth.SFX = [T(.noise, 900, 400, 0.12, vol: 0.09, volEnd: 0)]
    static let splash: ChipSynth.SFX = [T(.noise, 2600, 900, 0.14, vol: 0.06, volEnd: 0)]
    static let stepWood: ChipSynth.SFX = [T(.triangle, 120, 90, 0.04, vol: 0.10, volEnd: 0)]
    static let spit: ChipSynth.SFX = [T(.noise, 1500, 4000, 0.1, vol: 0.08, volEnd: 0), T(.sine, 500, 900, 0.08, vol: 0.06, volEnd: 0)]
    static let snort: ChipSynth.SFX = [T(.noise, 300, 500, 0.12, vol: 0.14, volEnd: 0.02), T(.noise, 300, 200, 0.1, vol: 0.1, volEnd: 0)]
    static let bossRoar: ChipSynth.SFX = [T(.saw, 90, 60, 0.5, vol: 0.18, volEnd: 0.02), T(.noise, 400, 100, 0.4, vol: 0.14, volEnd: 0)]
    static let crash: ChipSynth.SFX = [T(.noise, 600, 80, 0.4, vol: 0.28, volEnd: 0), T(.triangle, 80, 40, 0.3, vol: 0.3, volEnd: 0)]
    static let impact: ChipSynth.SFX = [T(.noise, 1200, 200, 0.15, vol: 0.14, volEnd: 0)]
    static let heart: ChipSynth.SFX = [T(.sine, 880, 880, 0.06, vol: 0.14), T(.sine, 1320, 1320, 0.12, vol: 0.14, volEnd: 0)]
    static let fanfare: ChipSynth.SFX = [T(.triangle, 523, nil, 0.12, vol: 0.22), T(.triangle, 659, nil, 0.12, vol: 0.22), T(.triangle, 784, nil, 0.12, vol: 0.22),
                                         T(.triangle, 1046, nil, 0.45, vol: 0.22, volEnd: 0)]
    static let pageFound: ChipSynth.SFX = [T(.sine, 784, nil, 0.1, vol: 0.14), T(.sine, 988, nil, 0.1, vol: 0.14), T(.sine, 1175, nil, 0.4, vol: 0.14, volEnd: 0)]
    static let page: ChipSynth.SFX = [T(.noise, 6000, 3000, 0.08, vol: 0.06, volEnd: 0)]
    static let radioRing: ChipSynth.SFX = [T(.noise, 4000, 4000, 0.12, vol: 0.05, volEnd: 0.02), T(.square(0.5), 1200, nil, 0.08, vol: 0.06), T(.square(0.5), 1500, nil, 0.08, vol: 0.06, volEnd: 0)]
    static let radioOn: ChipSynth.SFX = [T(.noise, 5000, 2000, 0.16, vol: 0.08, volEnd: 0.0), T(.square(0.5), 1400, nil, 0.04, vol: 0.05, volEnd: 0)]
    static let radioOff: ChipSynth.SFX = [T(.square(0.5), 1000, nil, 0.03, vol: 0.05), T(.noise, 3000, 1000, 0.1, vol: 0.05, volEnd: 0)]
    static let move: ChipSynth.SFX = [T(.sine, 660, nil, 0.03, vol: 0.08, volEnd: 0.02)]
    static let select: ChipSynth.SFX = [T(.sine, 660, nil, 0.05, vol: 0.12), T(.sine, 990, nil, 0.09, vol: 0.12, volEnd: 0)]
    static let menuOpen: ChipSynth.SFX = [T(.sine, 440, 660, 0.08, vol: 0.10, volEnd: 0.02)]
    static let menuClose: ChipSynth.SFX = [T(.sine, 660, 440, 0.08, vol: 0.10, volEnd: 0.02)]
    static let card: ChipSynth.SFX = [T(.triangle, 196, nil, 0.6, vol: 0.2, volEnd: 0.0)]
    static let lanternOn: ChipSynth.SFX = [T(.noise, 3000, 800, 0.1, vol: 0.06, volEnd: 0), T(.sine, 300, 600, 0.15, vol: 0.06, volEnd: 0)]
    static let lanternOff: ChipSynth.SFX = [T(.noise, 1500, 400, 0.12, vol: 0.06, volEnd: 0)]
    static let chest: ChipSynth.SFX = [T(.triangle, 150, 120, 0.1, vol: 0.2), T(.sine, 523, nil, 0.08, vol: 0.1), T(.sine, 784, nil, 0.2, vol: 0.1, volEnd: 0)]
    static let unlock: ChipSynth.SFX = [T(.square(0.5), 600, nil, 0.03, vol: 0.1), T(.noise, 800, 400, 0.08, vol: 0.12, volEnd: 0), T(.triangle, 200, 150, 0.15, vol: 0.2, volEnd: 0)]
    static let sleep: ChipSynth.SFX = [T(.sine, 523, nil, 0.3, vol: 0.12), T(.sine, 392, nil, 0.3, vol: 0.12), T(.sine, 330, nil, 0.8, vol: 0.12, volEnd: 0)]
    static let sizzle: ChipSynth.SFX = [T(.noise, 6000, 2000, 0.9, vol: 0.16, volEnd: 0)]
    static let heal: ChipSynth.SFX = [T(.sine, 392, nil, 0.25, vol: 0.14), T(.sine, 523, nil, 0.25, vol: 0.14), T(.sine, 659, nil, 0.25, vol: 0.14),
                                      T(.sine, 784, nil, 0.25, vol: 0.14), T(.sine, 1046, nil, 1.0, vol: 0.14, volEnd: 0)]
    static let bark: ChipSynth.SFX = [T(.square(0.5), 500, 300, 0.07, vol: 0.12, volEnd: 0.02), T(.square(0.5), 520, 320, 0.07, vol: 0.12, volEnd: 0)]
    static let ambush: ChipSynth.SFX = [T(.noise, 300, 1200, 0.3, vol: 0.12, volEnd: 0), T(.saw, 110, 90, 0.3, vol: 0.08, volEnd: 0)]
    static let victory: ChipSynth.SFX = [T(.triangle, 392, nil, 0.1, vol: 0.2), T(.triangle, 523, nil, 0.1, vol: 0.2), T(.triangle, 659, nil, 0.35, vol: 0.2, volEnd: 0)]

    /// A short, soft text blip whose pitch depends on who is talking.
    static func blip(_ who: String) -> ChipSynth.SFX {
        let base: Double
        switch who {
        case "hal", "abe", "diaz": base = 170
        case "theo": base = 520
        case "marge", "priya", "rosa", "elena": base = 330
        case "wren": base = 260
        case "silas", "cal": base = 230
        default: base = 400
        }
        let f = base * Double.random(in: 0.95...1.08)
        return [T(.triangle, f, f * 0.98, 0.03, vol: who.isEmpty || who == "sign" ? 0.04 : 0.07, volEnd: 0)]
    }

    static let coin: ChipSynth.SFX = [T(.sine, 1320, nil, 0.05, vol: 0.12), T(.sine, 1760, nil, 0.14, vol: 0.12, volEnd: 0)]
    static let buy: ChipSynth.SFX = [T(.sine, 880, nil, 0.05, vol: 0.12), T(.sine, 1320, nil, 0.05, vol: 0.12), T(.sine, 1760, nil, 0.16, vol: 0.12, volEnd: 0)]
    static let error: ChipSynth.SFX = [T(.triangle, 220, 180, 0.12, vol: 0.18, volEnd: 0.02)]
    static let tick: ChipSynth.SFX = [T(.noise, 6000, 6000, 0.012, vol: 0.05, volEnd: 0)]
    static let bite: ChipSynth.SFX = [T(.noise, 2400, 800, 0.1, vol: 0.12, volEnd: 0), T(.sine, 500, 300, 0.1, vol: 0.12, volEnd: 0)]
    static let reel: ChipSynth.SFX = [T(.noise, 4500, 4000, 0.02, vol: 0.05, volEnd: 0)]
    static let catchFish: ChipSynth.SFX = [T(.noise, 2600, 900, 0.14, vol: 0.08, volEnd: 0), T(.sine, 660, nil, 0.08, vol: 0.12), T(.sine, 990, nil, 0.18, vol: 0.12, volEnd: 0)]
    static let thunder: ChipSynth.SFX = [T(.noise, 220, 60, 1.4, vol: 0.32, volEnd: 0), T(.triangle, 45, 30, 1.0, vol: 0.25, volEnd: 0)]
    static let flutter: ChipSynth.SFX = [T(.noise, 3500, 2500, 0.05, vol: 0.06), T(.noise, 3500, 2500, 0.05, vol: 0.05), T(.noise, 3000, 2000, 0.06, vol: 0.04, volEnd: 0)]
    static let growl: ChipSynth.SFX = [T(.saw, 80, 60, 0.45, vol: 0.14, volEnd: 0.02), T(.noise, 300, 120, 0.35, vol: 0.1, volEnd: 0)]
    static let camera: ChipSynth.SFX = [T(.square(0.5), 1800, nil, 0.02, vol: 0.06), T(.square(0.5), 2400, nil, 0.02, vol: 0.05, volEnd: 0)]
    static let shutter: ChipSynth.SFX = [T(.noise, 5000, 3000, 0.04, vol: 0.18, volEnd: 0.02), T(.noise, 3000, 1500, 0.06, vol: 0.12, volEnd: 0)]
    static let push: ChipSynth.SFX = [T(.noise, 300, 200, 0.25, vol: 0.14, volEnd: 0.02)]
    static let bump: ChipSynth.SFX = [T(.triangle, 110, 80, 0.06, vol: 0.18, volEnd: 0)]
    static let crystal: ChipSynth.SFX = [T(.sine, 1568, nil, 0.06, vol: 0.12), T(.sine, 2093, nil, 0.25, vol: 0.12, volEnd: 0)]
    static let clank: ChipSynth.SFX = [T(.square(0.25), 1400, 900, 0.06, vol: 0.12, volEnd: 0.02), T(.noise, 4000, 2000, 0.05, vol: 0.08, volEnd: 0)]
    static let sling: ChipSynth.SFX = [T(.noise, 2000, 5000, 0.06, vol: 0.08, volEnd: 0), T(.triangle, 300, 600, 0.05, vol: 0.1, volEnd: 0)]
}
