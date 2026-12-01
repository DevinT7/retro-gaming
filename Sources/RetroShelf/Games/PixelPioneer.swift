import Foundation

/// Side-scrolling platformer with three hand-built worlds.
final class PixelPioneer: NativeGame {
    enum State { case title, intro, playing, dying, clear, over, won }
    struct Enemy { var x, y, vx, vy: Double; var flyer: Bool; var alive = true; var squash = 0; var baseY: Double; var t = 0 }
    struct Pop { var x, y: Double; var vy: Double; var life: Int; var text: String? }

    static let T = 16, rowsN = 15
    struct Level {
        var w: Int
        var tiles: [Character]
        var name: String
        var theme: Int
        init(w: Int, name: String, theme: Int) { self.w = w; self.name = name; self.theme = theme; tiles = Array(repeating: " ", count: w * PixelPioneer.rowsN) }
        subscript(x: Int, y: Int) -> Character {
            get { x < 0 || x >= w ? "#" : (y < 0 || y >= PixelPioneer.rowsN ? " " : tiles[y * w + x]) }
            set { if x >= 0 && x < w && y >= 0 && y < PixelPioneer.rowsN { tiles[y * w + x] = newValue } }
        }
        mutating func ground(_ r: Range<Int>, top: Int = 13) { for x in r { for y in top..<PixelPioneer.rowsN { self[x, y] = "#" } } }
        mutating func pit(_ r: ClosedRange<Int>) { for x in r { for y in 0..<PixelPioneer.rowsN where self[x, y] == "#" { self[x, y] = " " } } }
        mutating func put(_ x: Int, _ y: Int, _ s: String) { for (i, ch) in s.enumerated() { self[x + i, y] = ch } }
        mutating func column(_ x: Int, from top: Int, _ ch: Character = "#") { for y in top..<PixelPioneer.rowsN { self[x, y] = ch } }
        mutating func stairs(_ x: Int, _ n: Int, up: Bool = true) { for i in 0..<n { column(x + i, from: 13 - (up ? i + 1 : n - i)) } }
    }

    static func makeLevels() -> [Level] {
        var a = Level(w: 124, name: "GREEN HILLS", theme: 0)
        a.ground(0..<124)
        a.put(2, 12, "P")
        a.put(6, 10, "oooo")
        a.put(10, 9, "B?B?B")
        a.put(12, 5, "?")
        a.put(17, 12, "e")
        a.pit(21...23)
        a.stairs(27, 3)
        a.put(33, 9, "-----"); a.put(34, 7, "ooo")
        a.put(39, 12, "e"); a.put(45, 12, "e")
        a.pit(48...50)
        a.put(47, 8, "o"); a.put(49, 7, "o"); a.put(51, 8, "o")
        a.put(55, 12, "^^")
        a.put(59, 8, "B??B")
        a.put(62, 12, "e")
        a.put(67, 12, "s"); a.put(66, 4, "ooo")
        a.put(66, 6, "---")
        a.stairs(73, 4); a.stairs(77, 4, up: false)
        a.put(84, 12, "e"); a.put(88, 12, "e")
        a.put(85, 9, "?BBB?")
        a.pit(93...95)
        a.put(96, 12, "e")
        a.stairs(102, 7)
        a.put(102, 4, "ooooooo")
        a.put(114, 12, "G")
        a.ground(109..<124)

        var b = Level(w: 130, name: "CRYSTAL CAVES", theme: 1)
        b.ground(0..<130)
        for x in 0..<130 { b[x, 0] = "#"; b[x, 1] = "#" }
        b.put(2, 12, "P")
        b.put(8, 10, "-----"); b.put(9, 8, "ooo")
        b.put(15, 12, "e"); b.put(19, 12, "e")
        b.pit(22...25)
        b.put(21, 9, "------")
        b.put(30, 7, "f")
        b.put(30, 9, "B?B")
        b.column(36, from: 10); b.column(37, from: 10)
        b.put(40, 12, "^^^^")
        b.put(39, 9, "------")
        b.put(46, 12, "e")
        for x in 50..<70 where x % 6 < 2 { for y in 2..<(4 + (x / 6) % 3) { b[x, y] = "#" } }
        b.put(50, 12, "o"); b.put(56, 12, "o"); b.put(62, 12, "o")
        b.put(53, 6, "f"); b.put(60, 8, "f")
        b.pit(72...76)
        b.put(71, 10, "--"); b.put(74, 8, "--"); b.put(77, 10, "--")
        b.put(74, 6, "o")
        b.put(82, 12, "e"); b.put(85, 12, "e"); b.put(88, 12, "e")
        b.put(83, 9, "B?B?B")
        b.put(93, 12, "s"); b.put(92, 4, "?")
        b.put(97, 12, "^^^")
        b.put(96, 9, "-----")
        b.put(104, 6, "f")
        b.stairs(108, 6)
        b.put(118, 12, "G")
        b.ground(114..<130)

        var c = Level(w: 136, name: "SKY FORTRESS", theme: 2)
        c.ground(0..<12)
        c.put(2, 12, "P")
        c.put(13, 11, "---"); c.put(18, 9, "---"); c.put(23, 11, "---")
        c.put(18, 7, "ooo")
        c.ground(27..<40)
        c.put(31, 12, "e"); c.put(35, 12, "e")
        c.put(32, 9, "B?B")
        c.put(42, 10, "----"); c.put(48, 8, "----"); c.put(46, 5, "f")
        c.ground(54..<66)
        c.put(56, 12, "^"); c.put(60, 12, "^"); c.put(63, 12, "e")
        c.put(58, 9, "?")
        c.put(68, 12, "s")
        c.ground(67..<70)
        c.put(72, 6, "-----"); c.put(73, 4, "ooo")
        c.put(80, 8, "---"); c.put(85, 10, "---"); c.put(84, 6, "f")
        c.ground(90..<104)
        c.put(93, 12, "e"); c.put(97, 12, "e"); c.put(101, 12, "e")
        c.put(94, 9, "B?B?B")
        c.put(106, 11, "--"); c.put(110, 9, "--"); c.put(114, 11, "--"); c.put(111, 6, "f")
        c.ground(118..<136)
        c.stairs(119, 5)
        c.put(128, 12, "G")
        return [a, b, c]
    }

    // Sprites (facing right)
    static let pal: [Character: UInt32] = ["G": C(0x3E8948), "g": C(0x63C74D), "S": C(0xEAD4AA), "K": C(0x1B1F3B),
                                           "R": C(0xE43B44), "B": C(0x0099DB), "W": C(0xFFFFFF)]
    static let head = ["...GGGG...", "..GgGGGG..", ".GGGGGGGGG", "..SSSSS...", "..SSKSK...", "..SSSSSS..", "...SSSS..."]
    static let idle = Sprite(head + ["..RRRRRR..", ".SRRRRRRS.", ".SRRRRRRS.", "..BBBBBB..", "..BB..BB..", "..BB..BB..", ".KKK..KKK."], pal)
    static let run1 = Sprite(head + ["..RRRRRR..", ".SRRRRRRS.", "..RRRRRRS.", "..BBBBBB..", ".BB....BB.", "BB......BB", "KK......KK"], pal)
    static let run2 = Sprite(head + ["..RRRRRR..", "..RRRRRS..", "..SRRRRR..", "..BBBBBB..", "...BBBB...", "...BBBB...", "...KKKK..."], pal)
    static let jump = Sprite(head + ["S.RRRRRR.S", "SRRRRRRRRS", "..RRRRRR..", "..BBBBBB..", "..BB..BB..", ".BB...BB..", ".KK...KK.."], pal)
    static let beetle = Sprite(["...PPPPPP...", "..PLLPPPPPP.", ".PLLPPPPPPPP", ".PPPPPPPPPPP", "WKPPPPPPPPPP", "PPPPPPPPPPP.", ".K..K..K..K.", "K..K..K..K.."],
                               ["P": C(0x8A3F6E), "L": C(0xFF4D9E), "W": C(0xFFFFFF), "K": C(0x1B1F3B)])
    static let bat1 = Sprite(["P.........P", "PP.......PP", "PPP.PPP.PPP", ".PPPWPWPPP.", "...PPPPP...", "....P.P...."], ["P": C(0x53306B), "W": C(0xFEE761)])
    static let bat2 = Sprite(["...........", "....PPP....", "..PPWPWPP..", ".PPPPPPPPP.", "PP..P.P..PP", "P.........P"], ["P": C(0x53306B), "W": C(0xFEE761)])

    static let song = ChipSynth.Song(bpm: 132, tracks: [
        .init(wave: .square(0.5), vol: 0.07, notes: [72, 0, 76, 79, 0, 76, 72, 0, 74, 0, 77, 81, 0, 77, 74, 0,
                                                   76, 0, 79, 84, 0, 79, 76, 0, 74, 76, 77, 79, 0, 0, 0, 0]),
        .init(wave: .triangle, vol: 0.2, notes: [48, 0, 55, 0, 48, 0, 55, 0, 50, 0, 57, 0, 50, 0, 57, 0,
                                                52, 0, 59, 0, 52, 0, 59, 0, 43, 0, 50, 0, 43, 47, 50, 0]),
        .init(wave: .noise, vol: 0.04, notes: [0, 0, 110, 0], decay: 0.2),
    ])

    let ctx: GameContext
    let levels = PixelPioneer.makeLevels()
    var level: Level
    var levelIndex = 0
    var state: State = .title
    var timer = 0
    var px = 32.0, py = 180.0, vx = 0.0, vy = 0.0
    var onGround = false, facing = 1, coyote = 0, jumpBuffer = 0
    var hearts = 3, lives = 3, coins = 0, score = 0
    var invuln = 0, camX = 0.0, clock = 0
    var enemies: [Enemy] = []
    var pops: [Pop] = []
    var bumps: [Int: Int] = [:]  // tile index -> frames
    var particles = Particles()
    var checkpoint = 32.0

    init(ctx: GameContext) {
        self.ctx = ctx
        level = levels[0]
    }

    func load(_ i: Int, keepCheckpoint: Bool = false) {
        levelIndex = i
        level = levels[i]
        enemies = []
        for y in 0..<PixelPioneer.rowsN { for x in 0..<level.w {
            switch level[x, y] {
            case "P":
                if !keepCheckpoint { checkpoint = Double(x * 16) }
                level[x, y] = " "
            case "e": enemies.append(Enemy(x: Double(x * 16 + 2), y: Double(y * 16 + 8), vx: -0.5, vy: 0, flyer: false, baseY: 0)); level[x, y] = " "
            case "f": enemies.append(Enemy(x: Double(x * 16), y: Double(y * 16), vx: -0.6, vy: 0, flyer: true, baseY: Double(y * 16))); level[x, y] = " "
            default: break
            }
        } }
        px = checkpoint; py = 13 * 16 - 14 - 1; vx = 0; vy = 0
        // Spawn on solid ground near the checkpoint.
        while !solid(level[Int(px + 5) / 16, 13]) && px > 16 { px -= 16 }
        camX = max(0, px - 140)
        hearts = 3; invuln = 0; clock = 300 * 60
        state = .intro; timer = 100
        pops = []; bumps = [:]
    }

    func solid(_ c: Character) -> Bool { c == "#" || c == "B" || c == "?" || c == "u" }

    func update(_ p1: PadInput, _ p2: PadInput) {
        timer -= 1
        particles.update()
        for k in bumps.keys { bumps[k]! -= 1; if bumps[k]! <= 0 { bumps[k] = nil } }
        pops = pops.compactMap { var p = $0; p.y += p.vy; p.vy += p.text == nil ? 0.3 : 0; p.life -= 1; return p.life > 0 ? p : nil }
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed { score = 0; coins = 0; lives = 3; checkpoint = 32; load(0) }
            return
        case .intro:
            if timer <= 0 { state = .playing; ctx.music(PixelPioneer.song) }
            return
        case .dying:
            vy += 0.3; py += vy
            if timer <= 0 {
                lives -= 1
                if lives <= 0 { state = .over; timer = 0; ctx.highScore = score; ctx.music(nil) }
                else { load(levelIndex, keepCheckpoint: true) }
            }
            return
        case .clear:
            px += 1; vx = 1
            if clock > 0 { let t = min(clock, 60 * 5); clock -= t; score += t / 6 }
            if timer <= 0 {
                if levelIndex + 1 < levels.count { checkpoint = 32; load(levelIndex + 1) }
                else { state = .won; timer = 0; ctx.highScore = score; ctx.music(nil)
                    ctx.sfx([.init(.square(0.5), 523, nil, 0.15), .init(.square(0.5), 659, nil, 0.15), .init(.square(0.5), 784, nil, 0.15), .init(.square(0.5), 1046, nil, 0.6)]) }
            }
            return
        case .over, .won:
            if timer < -60 && (p1.startPressed || p1.firePressed) { state = .title }
            return
        case .playing: break
        }

        clock -= 1
        if clock <= 0 { die() ; return }
        if invuln > 0 { invuln -= 1 }

        // Horizontal movement
        let running = p1.h(.b) || p1.h(.y)
        let maxV = running ? 3.0 : 2.0
        if p1.dx != 0 {
            facing = p1.dx
            vx += Double(p1.dx) * (onGround ? 0.25 : 0.18)
            vx = vx.clamped(-maxV, maxV)
        } else {
            vx *= onGround ? 0.75 : 0.95
            if abs(vx) < 0.05 { vx = 0 }
        }
        // Jumping with coyote time, buffering and variable height
        coyote = onGround ? 6 : max(0, coyote - 1)
        jumpBuffer = p1.p(.a) || p1.p(.x) || p1.p(.up) ? 7 : max(0, jumpBuffer - 1)
        if jumpBuffer > 0 && coyote > 0 {
            vy = -5.4 - abs(vx) * 0.25
            jumpBuffer = 0; coyote = 0; onGround = false
            ctx.sfx([.init(.square(0.5), 300, 700, 0.12, vol: 0.12)])
        }
        let jumpHeld = p1.h(.a) || p1.h(.x) || p1.h(.up)
        if !jumpHeld && vy < -2 { vy = -2 }
        vy = min(7, vy + 0.32)

        moveX()
        moveY()
        collectTiles()
        updateEnemies(jumpHeld: jumpHeld)

        if py > 250 { die(); return }
        if px > checkpoint + 16 && Int(px) / 16 == level.w / 2 { checkpoint = Double(level.w / 2 * 16) }
        let target = (px - 140).clamped(0, Double(level.w * 16 - 320))
        camX += (target - camX) * 0.2
    }

    func boxHits(_ x: Double, _ y: Double) -> [(Int, Int)] {
        var out: [(Int, Int)] = []
        for ty in Int(floor(y / 16))...Int(floor((y + 13.9) / 16)) {
            for tx in Int(floor(x / 16))...Int(floor((x + 9.9) / 16)) { out.append((tx, ty)) }
        }
        return out
    }

    func moveX() {
        px += vx
        if px < 0 { px = 0; vx = 0 }
        for (tx, ty) in boxHits(px, py) where solid(level[tx, ty]) {
            if vx > 0 { px = Double(tx * 16) - 10 } else if vx < 0 { px = Double(tx * 16 + 16) }
            vx = 0
        }
    }

    func moveY() {
        let prevBottom = py + 14
        py += vy
        onGround = false
        for (tx, ty) in boxHits(px, py) {
            let c = level[tx, ty]
            if solid(c) {
                if vy > 0 { py = Double(ty * 16) - 14; vy = 0; onGround = true }
                else if vy < 0 { py = Double(ty * 16 + 16); vy = 0; hitBlock(tx, ty) }
            } else if c == "-" && vy >= 0 && prevBottom <= Double(ty * 16) + 0.5 {
                py = Double(ty * 16) - 14; vy = 0; onGround = true
            } else if c == "s" && vy > 0 && prevBottom <= Double(ty * 16 + 8) {
                vy = -8.6; bumps[ty * level.w + tx] = 8
                ctx.sfx([.init(.square(0.5), 200, 1200, 0.25, vol: 0.15)])
            }
        }
    }

    func hitBlock(_ tx: Int, _ ty: Int) {
        let c = level[tx, ty]
        bumps[ty * level.w + tx] = 8
        if c == "?" {
            level[tx, ty] = "u"
            coins += 1; score += 200
            pops.append(Pop(x: Double(tx * 16 + 5), y: Double(ty * 16 - 8), vy: -4, life: 22, text: nil))
            ctx.sfx([.init(.square(0.5), 988, nil, 0.06, vol: 0.15), .init(.square(0.5), 1319, nil, 0.2, vol: 0.15, volEnd: 0)])
        } else if c == "B" {
            level[tx, ty] = " "
            score += 50
            particles.burst(Double(tx * 16 + 8), Double(ty * 16 + 8), count: 14, colors: [C(0xB86F50), C(0x743F39)], speed: 2.5, life: 35, gravity: 0.2)
            ctx.sfx([.init(.noise, 3000, 500, 0.15, vol: 0.2)])
        } else {
            ctx.sfx([.init(.square(0.5), 150, nil, 0.05, vol: 0.12)])
        }
        // Bonk enemies standing on the block.
        for i in enemies.indices where enemies[i].alive && abs(enemies[i].x + 6 - Double(tx * 16 + 8)) < 14 && abs(enemies[i].y + 8 - Double(ty * 16)) < 6 {
            kill(i)
        }
    }

    func collectTiles() {
        for (tx, ty) in boxHits(px, py) {
            switch level[tx, ty] {
            case "o":
                level[tx, ty] = " "; coins += 1; score += 100
                ctx.sfx([.init(.square(0.5), 988, nil, 0.05, vol: 0.12), .init(.square(0.5), 1319, nil, 0.15, vol: 0.12, volEnd: 0)])
                if coins % 50 == 0 { lives += 1; ctx.sfx(SFXLib.coin) }
            case "^":
                if py + 14 > Double(ty * 16 + 8) { hurt() }
            case "G":
                state = .clear; timer = 180; vx = 0
                score += 1000
                ctx.music(nil)
                ctx.sfx([.init(.square(0.5), 784, nil, 0.1), .init(.square(0.5), 988, nil, 0.1), .init(.square(0.5), 1175, nil, 0.1), .init(.square(0.5), 1568, nil, 0.4)])
            default: break
            }
        }
    }

    func kill(_ i: Int) {
        enemies[i].alive = false; enemies[i].squash = 30
        score += 200
        pops.append(Pop(x: enemies[i].x, y: enemies[i].y - 6, vy: -0.6, life: 40, text: "200"))
        ctx.sfx([.init(.square(0.5), 600, 150, 0.12, vol: 0.18)])
    }

    func updateEnemies(jumpHeld: Bool) {
        for i in enemies.indices {
            var e = enemies[i]
            if !e.alive { e.squash -= 1; enemies[i] = e; continue }
            guard abs(e.x - camX - 160) < 260 else { continue }
            e.t += 1
            if e.flyer {
                e.x += e.vx
                e.y = e.baseY + sin(Double(e.t) * 0.06) * 18
                if e.t % 180 == 0 { e.vx = -e.vx }
            } else {
                e.vy = min(6, e.vy + 0.3)
                e.x += e.vx
                let ahead = Int((e.vx < 0 ? e.x - 1 : e.x + 13) / 16)
                let footY = Int((e.y + 8) / 16)
                if solid(level[ahead, Int((e.y + 4) / 16)]) || (!solid(level[ahead, footY]) && level[ahead, footY] != "-") { e.vx = -e.vx }
                e.y += e.vy
                let ty = Int((e.y + 8) / 16)
                if solid(level[Int((e.x + 6) / 16), ty]) || level[Int((e.x + 6) / 16), ty] == "-" { e.y = Double(ty * 16) - 8; e.vy = 0 }
                if e.y > 260 { e.alive = false; e.squash = 0 }
            }
            enemies[i] = e
            // Player interaction
            let ew = 12.0, eh = e.flyer ? 7.0 : 8.0
            if px + 10 > e.x && px < e.x + ew && py + 14 > e.y && py < e.y + eh {
                if vy > 0.5 && py + 14 - e.y < 9 {
                    kill(i)
                    vy = jumpHeld ? -6.5 : -4.2
                } else { hurt() }
            }
        }
        enemies.removeAll { !$0.alive && $0.squash <= 0 }
    }

    func hurt() {
        guard invuln == 0, state == .playing else { return }
        hearts -= 1; invuln = 90
        vy = -3.5; vx = Double(-facing) * 2
        ctx.sfx([.init(.square(0.5), 400, 120, 0.25, vol: 0.18)])
        if hearts <= 0 { die() }
    }

    func die() {
        state = .dying; timer = 110; vy = -6
        ctx.music(nil)
        ctx.sfx([.init(.square(0.5), 700, 500, 0.15), .init(.square(0.5), 500, 300, 0.15), .init(.square(0.5), 300, 80, 0.5)])
    }

    // MARK: Drawing

    func drawBackground(_ fb: Framebuffer) {
        let theme = level.theme
        let skies: [(UInt32, UInt32)] = [(C(0x5FCDE4), C(0xCBF1F5)), (C(0x0B0B1A), C(0x262B55)), (C(0xF77622), C(0x53306B))]
        fb.gradient(0, 0, 320, 240, skies[theme].0, skies[theme].1)
        let cam = Int(camX)
        if theme == 0 || theme == 2 {
            // Far hills / clouds
            let farC = theme == 0 ? C(0x8FD3A5) : C(0x8A3F6E), nearC = theme == 0 ? C(0x5AB552) : C(0x53306B)
            for x in 0..<320 {
                let wx = Double(x + cam / 4)
                let h1 = Int(40 + sin(wx * 0.02) * 18 + sin(wx * 0.05) * 8)
                fb.fill(x, 200 - h1, 1, h1 + 40, farC)
                let wx2 = Double(x + cam / 2)
                let h2 = Int(22 + sin(wx2 * 0.03 + 1) * 14)
                fb.fill(x, 215 - h2, 1, h2 + 30, nearC)
            }
            for k in 0..<6 {
                let cx = (k * 97 - cam / 6) % 400 - 40, cy = 24 + (k * 37) % 50
                let cc = theme == 0 ? Pal.white : C(0xFEC1A8)
                fb.circle(cx, cy, 8, cc); fb.circle(cx + 10, cy - 3, 10, cc); fb.circle(cx + 22, cy, 8, cc); fb.fill(cx, cy, 22, 8, cc)
            }
        } else {
            for k in 0..<30 {
                let x = (k * 53 - cam / 3) % 360 - 20, y = 30 + (k * 71) % 180
                let c = [Pal.cyan, Pal.pink, C(0xA78BFA)][k % 3]
                fb.line(x, y, x + 3, y - 6, dim(c, 0.6)); fb.line(x + 3, y - 6, x + 6, y, dim(c, 0.6))
                fb.set(x + 3, y - 3, c)
            }
        }
    }

    func draw(_ fb: Framebuffer) {
        if state == .title {
            level = levels[0]
            camX = Double((ctx.frame / 2) % (level.w * 16 - 320))
        }
        drawBackground(fb)
        let cam = Int(camX)
        let t0 = cam / 16
        let theme = level.theme
        let groundTop: [UInt32] = [C(0x63C74D), C(0x2CE8F5), C(0xFEE761)]
        let groundBody: [UInt32] = [C(0xB86F50), C(0x3A4466), C(0x8B9BB4)]
        for ty in 0..<PixelPioneer.rowsN {
            for tx in t0...(t0 + 21) {
                let c = level[tx, ty]
                if c == " " || tx < 0 || tx >= level.w { continue }
                let x = tx * 16 - cam
                var y = ty * 16
                if let b = bumps[ty * level.w + tx] { y -= b > 4 ? 8 - b : b }
                switch c {
                case "#":
                    let body = groundBody[theme]
                    fb.fill(x, y, 16, 16, body)
                    for k in 0..<4 { fb.set(x + (k * 5 + ty * 3) % 16, y + 4 + (k * 7) % 11, dim(body, 0.75)) }
                    if level[tx, ty - 1] != "#" {
                        fb.fill(x, y, 16, 4, groundTop[theme]); fb.fill(x, y + 4, 16, 1, dim(groundTop[theme], 0.6))
                        for k in stride(from: 1, to: 16, by: 4) { fb.set(x + k, y + 4, groundTop[theme]) }
                    }
                case "B":
                    fb.fill(x, y, 16, 16, C(0xB86F50))
                    fb.fill(x, y + 7, 16, 1, C(0x743F39)); fb.fill(x, y + 15, 16, 1, C(0x743F39))
                    fb.fill(x + 7, y, 1, 7, C(0x743F39)); fb.fill(x + 3, y + 8, 1, 7, C(0x743F39)); fb.fill(x + 11, y + 8, 1, 7, C(0x743F39))
                    fb.fill(x, y, 16, 1, C(0xEAD4AA))
                case "?", "u":
                    let used = c == "u"
                    fb.fill(x, y, 16, 16, used ? C(0x743F39) : C(0xF77622))
                    fb.rect(x, y, 16, 16, used ? C(0x3A2020) : C(0x743F39))
                    if !used { fb.text("?", x + 5, y + 4, (ctx.frame / 10) % 3 == 0 ? Pal.white : Pal.yellow) }
                    for (dx, dy) in [(2, 2), (13, 2), (2, 13), (13, 13)] { fb.set(x + dx, y + dy, used ? C(0x3A2020) : Pal.yellow) }
                case "-":
                    fb.fill(x, y, 16, 4, theme == 1 ? C(0xA78BFA) : C(0xC0CBDC))
                    fb.fill(x, y + 4, 16, 1, C(0x3A4466))
                case "^":
                    for k in 0..<4 { fb.line(x + k * 4, y + 15, x + k * 4 + 2, y + 8, Pal.light); fb.line(x + k * 4 + 2, y + 8, x + k * 4 + 4, y + 15, Pal.gray) }
                case "o":
                    let w = [3, 2, 1, 2][(ctx.frame / 8) % 4]
                    fb.fill(x + 8 - w, y + 3, w * 2, 10, Pal.yellow)
                    fb.fill(x + 8 - w, y + 3, 1, 10, Pal.white)
                case "s":
                    let squish = bumps[ty * level.w + tx] != nil ? 4 : 0
                    fb.fill(x + 2, y + 6 + squish, 12, 3, Pal.red)
                    for k in 0..<3 { fb.fill(x + 4, y + 9 + k * 2 + squish / 2, 8, 1, Pal.light) }
                    fb.fill(x + 1, y + 14, 14, 2, Pal.gray)
                case "G":
                    fb.fill(x + 7, y - 96, 2, 112, Pal.light)
                    fb.circle(x + 8, y - 98, 3, Pal.yellow)
                    let wave = Int(sin(Double(ctx.frame) * 0.15) * 2)
                    fb.fill(x + 9, y - 92 + wave, 14, 10, Pal.lime); fb.text("~", x + 12, y - 91 + wave, Pal.white)
                    fb.fill(x + 2, y + 12, 12, 4, Pal.gray)
                default: break
                }
            }
        }
        for p in pops {
            if let text = p.text { fb.textCentered(text, Int(p.x) - cam + 6, Int(p.y), Pal.white, shadow: Pal.black) }
            else { fb.fill(Int(p.x) - cam + 2, Int(p.y), 4, 8, Pal.yellow) }
        }
        for e in enemies {
            let x = Int(e.x) - cam, y = Int(e.y)
            if !e.alive {
                if !e.flyer { fb.fill(x, y + 5, 12, 3, C(0x8A3F6E)) }
                continue
            }
            if e.flyer { fb.sprite((ctx.frame / 8) % 2 == 0 ? PixelPioneer.bat1 : PixelPioneer.bat2, x, y, flipX: e.vx > 0) }
            else { fb.sprite(PixelPioneer.beetle, x, y, flipX: e.vx > 0) }
        }
        particles.draw(fb, offsetX: cam)

        if state != .title && state != .over && state != .won && (invuln / 3) % 2 == 0 {
            let sprite: Sprite
            if state == .dying || !onGround { sprite = PixelPioneer.jump }
            else if abs(vx) > 0.3 { sprite = (Int(px) / 6) % 2 == 0 ? PixelPioneer.run1 : PixelPioneer.run2 }
            else { sprite = PixelPioneer.idle }
            fb.sprite(sprite, Int(px) - cam, Int(py), flipX: facing < 0, flipY: state == .dying)
        }

        // HUD
        if state != .title {
            fb.fillBlend(0, 0, 320, 14, Pal.black, 0.45)
            fb.text("SCORE \(score)", 6, 4, Pal.white)
            fb.text("$x\(coins)", 104, 4, Pal.yellow)
            for h in 0..<3 { fb.text("~", 150 + h * 8, 4, h < hearts ? Pal.red : Pal.dark) }
            fb.text("PIPx\(lives)", 186, 4, Pal.white)
            fb.textRight("TIME \(max(0, clock / 60))", 314, 4, clock < 60 * 60 ? Pal.red : Pal.white)
        }
        switch state {
        case .title:
            fb.fillBlend(40, 40, 240, 150, Pal.black, 0.55)
            fb.textCentered("PIXEL", 160, 56, Pal.lime, scale: 4, shadow: Pal.green)
            fb.textCentered("PIONEER", 160, 90, Pal.yellow, scale: 3, shadow: C(0x743F39))
            fb.spriteScaled(PixelPioneer.idle, 150, 120, scale: 2)
            if (ctx.frame / 30) % 2 == 0 { fb.textCentered("PRESS START", 160, 158, Pal.white) }
            fb.textCentered("HI \(ctx.highScore)", 160, 174, Pal.yellow)
        case .intro:
            fb.fill(0, 0, 320, 240, Pal.black)
            fb.textCentered("WORLD \(levelIndex + 1)", 160, 90, Pal.white, scale: 2)
            fb.textCentered(level.name, 160, 116, Pal.yellow)
            fb.spriteScaled(PixelPioneer.idle, 135, 140, scale: 2)
            fb.text("x \(lives)", 165, 152, Pal.white)
        case .over:
            fb.fill(0, 0, 320, 240, Pal.black)
            fb.textCentered("GAME OVER", 160, 104, Pal.red, scale: 2)
            fb.textCentered("SCORE \(score)", 160, 130, Pal.white)
        case .won:
            fb.fillBlend(30, 70, 260, 100, Pal.black, 0.7)
            fb.textCentered("YOU DID IT!", 160, 86, Pal.yellow, scale: 2)
            fb.textCentered("PIP EXPLORED EVERY WORLD", 160, 116, Pal.white)
            fb.textCentered("SCORE \(score)", 160, 136, Pal.lime)
        default: break
        }
    }
}
