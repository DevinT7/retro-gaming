import Foundation

/// Per-frame input for a built-in game.
struct PadInput {
    var held: Pad = []
    var pressed: Pad = []

    func h(_ b: Pad) -> Bool { held.contains(b) }
    func p(_ b: Pad) -> Bool { pressed.contains(b) }
    var left: Bool { h(.left) }
    var right: Bool { h(.right) }
    var up: Bool { h(.up) }
    var down: Bool { h(.down) }
    /// Primary action: A or B (keyboard X/Z/Space, controller bottom/right).
    var fire: Bool { h(.a) || h(.b) }
    var firePressed: Bool { p(.a) || p(.b) }
    var alt: Bool { h(.x) || h(.y) }
    var altPressed: Bool { p(.x) || p(.y) }
    var startPressed: Bool { p(.start) }
    var anyPressed: Bool { !pressed.subtracting([.select]).isEmpty }
    var dx: Int { (right ? 1 : 0) - (left ? 1 : 0) }
    var dy: Int { (down ? 1 : 0) - (up ? 1 : 0) }
}

/// Mouse state for one frame, in the game's framebuffer pixels.
struct PointerState {
    var x = 0.0, y = 0.0
    /// The pointer is over the game picture.
    var inside = false
    /// The pointer moved since the previous frame.
    var moved = false
    var leftPressed = false, rightPressed = false
    var leftHeld = false
    /// Wheel steps since the previous frame; positive scrolls down.
    var scroll = 0
}

final class GameContext {
    let gameID: String
    let synth: ChipSynth
    var frame = 0
    var pointer = PointerState()
    var rng = SystemRandomNumberGenerator()

    init(gameID: String, synth: ChipSynth) {
        self.gameID = gameID
        self.synth = synth
    }

    var highScore: Int {
        get { UserDefaults.standard.integer(forKey: "hs.\(gameID)") }
        set { if newValue > highScore { UserDefaults.standard.set(newValue, forKey: "hs.\(gameID)") } }
    }

    func sfx(_ s: ChipSynth.SFX, pan: Double = 0) { synth.play(s, pan: pan) }
    func music(_ s: ChipSynth.Song?) { synth.playSong(s) }
}

protocol NativeGame: AnyObject {
    init(ctx: GameContext)
    func update(_ p1: PadInput, _ p2: PadInput)
    func draw(_ fb: Framebuffer)
}

struct NativeGameInfo: Identifiable {
    let id: String
    let title: String
    let genre: String
    let blurb: String
    let controls: String
    let players: String
    let make: (GameContext) -> NativeGame
    /// Framebuffer size; games keep a 4:3 picture unless `aspect` says otherwise.
    var width = 320
    var height = 240
    /// Display aspect ratio; nil means 4:3.
    var aspect: Double? = nil
}

/// The built-in game catalog.
enum NativeGames {
    static let all: [NativeGameInfo] = [
        NativeGameInfo(id: "glitchmaze", title: "Glitch Maze", genre: "Maze Chase",
                       blurb: "Guide Bit-Bot through a fresh circuit maze every level. Collect data, grab power cores and debug the glitches.",
                       controls: "D-pad: move", players: "1", make: { GlitchMaze(ctx: $0) }),
        NativeGameInfo(id: "blockfall", title: "Blockfall", genre: "Puzzle",
                       blurb: "Stack falling blocks, clear lines, and chase gem bonuses as the drop speed climbs.",
                       controls: "←→ move · ↓ soft drop · ↑ hard drop · A/B rotate · X hold", players: "1", make: { Blockfall(ctx: $0) }),
        NativeGameInfo(id: "brickstorm", title: "Brickstorm", genre: "Breakout",
                       blurb: "Smash through hand-built brick walls with lasers, multi-ball and a paddle that grows.",
                       controls: "←→ move · A launch/fire", players: "1", make: { Brickstorm(ctx: $0) }),
        NativeGameInfo(id: "starwarden", title: "Star Warden", genre: "Shoot 'em Up",
                       blurb: "Hold the line against wave after wave of invaders and the warships that lead them.",
                       controls: "D-pad: fly · A fire · X bomb", players: "1", make: { StarWarden(ctx: $0) }),
        NativeGameInfo(id: "pixelpioneer", title: "Pixel Pioneer", genre: "Platformer",
                       blurb: "Run, jump and stomp across three hand-made worlds with Pip the explorer.",
                       controls: "←→ run · A jump · B dash", players: "1", make: { PixelPioneer(ctx: $0) }),
        NativeGameInfo(id: "rockdrifter", title: "Rock Drifter", genre: "Vector Shooter",
                       blurb: "Drift through a glowing vector rock field. Thrust, turn, blast, and warp out of trouble.",
                       controls: "←→ turn · ↑ thrust · A fire · X warp", players: "1", make: { RockDrifter(ctx: $0) }),
        NativeGameInfo(id: "roadhopper", title: "Road Hopper", genre: "Action",
                       blurb: "Help Peep hop across busy roads and a rushing river to reach the nests.",
                       controls: "D-pad: hop", players: "1", make: { RoadHopper(ctx: $0) }),
        NativeGameInfo(id: "neonnoodle", title: "Neon Noodle", genre: "Snake",
                       blurb: "Grow the longest glowing noodle you can without tying yourself in knots.",
                       controls: "D-pad: steer", players: "1", make: { NeonNoodle(ctx: $0) }),
        NativeGameInfo(id: "paddleduel", title: "Paddle Duel", genre: "Sports",
                       blurb: "Fast paddle tennis against the CPU or a friend on the same keyboard or two controllers.",
                       controls: "P1 ↑↓ · P2 I/K · A serve", players: "1-2", make: { PaddleDuel(ctx: $0) }),
        NativeGameInfo(id: "cityshield", title: "City Shield", genre: "Missile Defense",
                       blurb: "Aim interceptors to protect six cities from the falling barrage.",
                       controls: "D-pad: aim · A fire", players: "1", make: { CityShield(ctx: $0) }),
        NativeGameInfo(id: "westbound", title: "Westbound", genre: "Trail Survival",
                       blurb: "Outfit a covered wagon and lead your party 1,800 miles west. Hunt, ford rivers, and outrun winter to Juniper Valley.",
                       controls: "Arrows/mouse: choose · Enter/click: select · Z/right-click: back · Mouse: aim and shoot",
                       players: "1", make: { Westbound(ctx: $0) }, width: 640, height: 480),
        NativeGameInfo(id: "cinderridge", title: "Cinder Ridge", genre: "Adventure",
                       blurb: "Spend a summer as the new fire lookout at Tower Nine. Explore the forest, talk to Hal over the radio, and uncover what happened to the lookout before you.",
                       controls: "WASD/arrows: move · Space/E/Enter/click: act · Shift: roll · F: lantern · R: radio · M: menu",
                       players: "1", make: { CinderRidge(ctx: $0) }, width: 640, height: 360, aspect: 16.0 / 9.0),
    ]

    static func info(_ id: String) -> NativeGameInfo? { all.first { $0.id == id } }
}

/// Adapts a NativeGame to the EmulatorCore interface.
final class NativeCore: EmulatorCore {
    static let width = 320, height = 240
    let fps: Double = 60
    let sampleRate: Double = 48000
    let aspectRatio: Double
    let rotation = 0
    let supportsSaveStates = false

    private let info: NativeGameInfo
    private var game: NativeGame
    private let ctx: GameContext
    private let fb: Framebuffer
    private var prev: [Pad] = [[], []]
    private var audio = [Float](repeating: 0, count: 1600)
    private let output: FrameExchange?

    init(info: NativeGameInfo, output: FrameExchange?) {
        self.info = info
        self.output = output
        aspectRatio = info.aspect ?? 4.0 / 3.0
        fb = Framebuffer(width: info.width, height: info.height)
        let synth = ChipSynth(sampleRate: 48000)
        synth.musicEnabled = UserDefaults.standard.object(forKey: "gameMusic") as? Bool ?? true
        ctx = GameContext(gameID: info.id, synth: synth)
        game = info.make(ctx)
    }

    func runFrame(pads: [Pad]) {
        let p1 = PadInput(held: pads[0], pressed: pads[0].subtracting(prev[0]))
        let p2 = PadInput(held: pads[1], pressed: pads[1].subtracting(prev[1]))
        prev = pads
        ctx.pointer = InputManager.shared.takePointer()
        game.update(p1, p2)
        ctx.frame += 1
        game.draw(fb)
        output?.publish(fb)
        audio.withUnsafeMutableBufferPointer { buf in
            buf.update(repeating: 0)
            ctx.synth.render(into: buf.baseAddress!, frames: 800)
            AudioOutput.shared.push(float: buf.baseAddress!, frames: 800)
        }
    }

    func reset() {
        ctx.synth.stopAll()
        game = info.make(ctx)
    }

    func saveState() -> Data? { nil }
    func loadState(_ data: Data) -> Bool { false }
    func flushSaveData() {}
    func shutdown() { ctx.synth.stopAll() }

    /// Renders a title-screen frame for shelf label art (no audio, no output).
    static func labelArt(for info: NativeGameInfo, frames: Int = 90) -> Framebuffer {
        let ctx = GameContext(gameID: info.id + ".label", synth: ChipSynth(sampleRate: 48000))
        let game = info.make(ctx)
        let fb = Framebuffer(width: info.width, height: info.height)
        for _ in 0..<frames { game.update(PadInput(), PadInput()); ctx.frame += 1 }
        game.draw(fb)
        return fb
    }
}

// MARK: - Shared helpers

enum Pal {
    static let black = C(0x0B0B14), ink = C(0x141428), navy = C(0x1B1F3B), deep = C(0x262B55)
    static let purple = C(0x53306B), plum = C(0x8A3F6E), red = C(0xE43B44), orange = C(0xF77622)
    static let yellow = C(0xFEE761), lime = C(0x63C74D), green = C(0x3E8948), cyan = C(0x2CE8F5)
    static let blue = C(0x0099DB), darkBlue = C(0x124E89), white = C(0xFFFFFF), light = C(0xC0CBDC)
    static let gray = C(0x8B9BB4), dark = C(0x3A4466), pink = C(0xFF4D9E), peach = C(0xEAD4AA)
    static let brown = C(0xB86F50), darkBrown = C(0x743F39), sky = C(0x5FCDE4), grass = C(0x5AB552)
}

struct Particle {
    var x, y, vx, vy: Double
    var life: Int
    var color: UInt32
    var gravity: Double = 0
}

struct Particles {
    var list: [Particle] = []

    mutating func burst(_ x: Double, _ y: Double, count: Int, colors: [UInt32], speed: Double = 2, life: Int = 30, gravity: Double = 0) {
        for _ in 0..<count {
            let a = Double.random(in: 0..<(2 * .pi)), s = Double.random(in: 0.3...speed)
            list.append(Particle(x: x, y: y, vx: cos(a) * s, vy: sin(a) * s, life: Int.random(in: life / 2...life),
                                 color: colors.randomElement()!, gravity: gravity))
        }
    }

    mutating func update() {
        for i in list.indices {
            list[i].x += list[i].vx; list[i].y += list[i].vy
            list[i].vy += list[i].gravity
            list[i].vx *= 0.97; list[i].vy *= 0.97
            list[i].life -= 1
        }
        list.removeAll { $0.life <= 0 }
    }

    func draw(_ fb: Framebuffer, offsetX: Int = 0) {
        for p in list {
            fb.set(Int(p.x) - offsetX, Int(p.y), p.life < 6 ? dim(p.color, 0.5) : p.color)
        }
    }
}

struct Starfield {
    struct Star { var x: Double; var y: Double; var speed: Double; var c: UInt32 }
    var stars: [Star] = []
    let w: Int, h: Int, x0: Int

    init(count: Int, x0: Int = 0, w: Int = 320, h: Int = 240) {
        self.w = w; self.h = h; self.x0 = x0
        for _ in 0..<count {
            let layer = Int.random(in: 0..<3)
            stars.append(Star(x: Double.random(in: 0..<Double(w)), y: Double.random(in: 0..<Double(h)),
                              speed: [0.3, 0.8, 1.6][layer], c: [C(0x3A4466), C(0x8B9BB4), C(0xFFFFFF)][layer]))
        }
    }

    mutating func update(speedScale: Double = 1) {
        for i in stars.indices {
            stars[i].y += stars[i].speed * speedScale
            if stars[i].y >= Double(h) { stars[i].y -= Double(h); stars[i].x = Double.random(in: 0..<Double(w)) }
        }
    }

    func draw(_ fb: Framebuffer) {
        for s in stars { fb.set(x0 + Int(s.x), Int(s.y), s.c) }
    }
}

/// Draws a standard "press start" title card used by several games.
func drawTitle(_ fb: Framebuffer, title: String, subtitle: String, color: UInt32, frame: Int, hi: Int, y: Int = 70) {
    let scale = PixelFont.width(title, scale: 4) > 300 ? 3 : 4
    fb.textCentered(title, 160, y, dim(color, 0.4), scale: scale)
    fb.textCentered(title, 160, y - 2, color, scale: scale, shadow: nil)
    fb.textCentered(subtitle, 160, y + 7 * scale + 10, Pal.light)
    if (frame / 30) % 2 == 0 { fb.textCentered("PRESS START", 160, 170, Pal.white, shadow: Pal.dark) }
    fb.textCentered("HI \(hi)", 160, 200, Pal.yellow)
}

extension Double {
    func clamped(_ lo: Double, _ hi: Double) -> Double { Swift.min(hi, Swift.max(lo, self)) }
}
extension Int {
    func clamped(_ lo: Int, _ hi: Int) -> Int { Swift.min(hi, Swift.max(lo, self)) }
}

/// Simple deterministic RNG for reproducible level generation.
struct SeededRNG: RandomNumberGenerator {
    var state: UInt64
    init(_ seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
