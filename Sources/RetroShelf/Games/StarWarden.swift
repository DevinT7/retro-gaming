import Foundation

/// Vertical shoot 'em up with waves, power-ups, bombs and boss warships.
final class StarWarden: NativeGame {
    enum State { case title, playing, dead, over, waveIntro }
    enum Kind { case drone, darter, turret, boss }
    struct Enemy {
        var kind: Kind
        var x, y, vx, vy: Double
        var hp: Int
        var t = 0
        var phase: Double
        var flash = 0
        let maxHP: Int
    }
    struct Shot { var x, y, vx, vy: Double; var enemy: Bool }
    struct Item { var x, y: Double; let kind: Character }

    static let x0 = 64, x1 = 256
    let ctx: GameContext
    var state: State = .title
    var timer = 0
    var px = 160.0, py = 200.0
    var power = 1, bombs = 3, lives = 3, score = 0
    var shield = 0, invuln = 0, fireCooldown = 0, bombFlash = 0
    var wave = 0, spawnQueue: [(Int, Enemy)] = [], waveTimer = 0
    var enemies: [Enemy] = []
    var shots: [Shot] = []
    var items: [Item] = []
    var stars = Starfield(count: 70, x0: 64, w: 192, h: 240)
    var particles = Particles()
    var nextLife = 20000

    static let ship = Sprite([
        ".....W.....",
        ".....C.....",
        "....WCW....",
        "....WBW....",
        "...WWBWW...",
        "R..WBBBW..R",
        "W.WWBWBWW.W",
        "WWWWWWWWWWW",
        "WW.WWWWW.WW",
        "W...OOO...W",
        ".....O.....",
    ], ["W": C(0xC0CBDC), "C": C(0x2CE8F5), "B": C(0x0099DB), "R": C(0xE43B44), "O": C(0xF77622)])
    static let drone = Sprite([
        "..PPPPP..",
        ".PPYPYPP.",
        "PPPPPPPPP",
        "P.P.P.P.P",
        "..P...P..",
    ], ["P": C(0xB55088), "Y": C(0xFEE761)])
    static let darter = Sprite([
        "R.....R",
        "RR...RR",
        ".RRWRR.",
        "..RRR..",
        "...R...",
    ], ["R": C(0xE43B44), "W": C(0xFFFFFF)])
    static let turret = Sprite([
        ".GGGGGGG.",
        "GGLLLLLGG",
        "GL.DDD.LG",
        "GL.DYD.LG",
        "GGLLLLLGG",
        ".G..G..G.",
    ], ["G": C(0x3E8948), "L": C(0x63C74D), "D": C(0x1B1F3B), "Y": C(0xFEE761)])

    static let song = ChipSynth.Song(bpm: 150, tracks: [
        .init(wave: .square(0.25), vol: 0.07, notes: [64, 0, 67, 0, 71, 0, 69, 67, 64, 0, 62, 0, 64, 0, 0, 0,
                                                    64, 0, 67, 0, 72, 0, 71, 69, 67, 0, 69, 0, 71, 0, 0, 0]),
        .init(wave: .triangle, vol: 0.22, notes: [40, 40, 52, 40, 40, 52, 40, 52, 38, 38, 50, 38, 38, 50, 38, 50,
                                                 36, 36, 48, 36, 36, 48, 36, 48, 35, 35, 47, 35, 35, 47, 35, 47]),
        .init(wave: .noise, vol: 0.05, notes: [100, 0, 80, 0, 100, 0, 80, 80], decay: 0.25),
    ])

    init(ctx: GameContext) { self.ctx = ctx }

    func startGame() {
        score = 0; lives = 3; bombs = 3; power = 1; wave = 0; nextLife = 20000
        enemies = []; shots = []; items = []
        px = 160; py = 200
        nextWave()
        ctx.music(StarWarden.song)
    }

    func nextWave() {
        wave += 1
        state = .waveIntro; timer = 90
        spawnQueue = []
        let boss = wave % 5 == 0
        if boss {
            let hp = 120 + wave * 20
            spawnQueue.append((60, Enemy(kind: .boss, x: 160, y: -30, vx: 0, vy: 0.6, hp: hp, phase: 0, maxHP: hp)))
            return
        }
        var t = 30
        let groups = 4 + wave
        for g in 0..<groups {
            let kind: Kind = wave >= 3 && g % 4 == 3 ? .turret : (wave >= 2 && g % 3 == 2 ? .darter : .drone)
            let count = kind == .turret ? 1 : 5
            let side = Double(g % 2 == 0 ? 1 : -1)
            for i in 0..<count {
                let x = kind == .turret ? Double.random(in: 90...230) : (kind == .darter ? Double.random(in: 80...240) : 160 - side * 60)
                let hp = kind == .turret ? 8 + wave : (kind == .darter ? 1 : 2)
                spawnQueue.append((t + i * 12, Enemy(kind: kind, x: x, y: -10, vx: 0, vy: kind == .darter ? 2.4 : 1.1, hp: hp, phase: side, maxHP: hp)))
            }
            t += max(50, 110 - wave * 5)
        }
    }

    func update(_ p1: PadInput, _ p2: PadInput) {
        timer -= 1
        stars.update(speedScale: state == .waveIntro ? 2 : 1)
        particles.update()
        if bombFlash > 0 { bombFlash -= 1 }
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed { startGame() }
            return
        case .over:
            if timer < -60 && (p1.startPressed || p1.firePressed) { state = .title; ctx.music(nil) }
            return
        case .waveIntro:
            if timer <= 0 { state = .playing; waveTimer = 0 }
        case .dead:
            if timer <= 0 {
                if lives <= 0 { state = .over; timer = 0; ctx.highScore = score; ctx.music(nil) }
                else { state = .playing; px = 160; py = 200; invuln = 120 }
            }
        case .playing: break
        }

        if state == .playing || state == .waveIntro {
            let spd = 2.6
            var dx = Double(p1.dx), dy = Double(p1.dy)
            if dx != 0 && dy != 0 { dx *= 0.707; dy *= 0.707 }
            px = (px + dx * spd).clamped(Double(StarWarden.x0 + 6), Double(StarWarden.x1 - 6))
            py = (py + dy * spd).clamped(20, 228)
            if invuln > 0 { invuln -= 1 }
            if shield > 0 { shield -= 1 }
            fireCooldown -= 1
            if p1.fire && fireCooldown <= 0 {
                fireCooldown = 7
                shots.append(Shot(x: px, y: py - 8, vx: 0, vy: -6, enemy: false))
                if power >= 2 { shots.append(Shot(x: px - 5, y: py - 4, vx: 0, vy: -6, enemy: false)); shots.append(Shot(x: px + 5, y: py - 4, vx: 0, vy: -6, enemy: false)) }
                if power >= 3 { shots.append(Shot(x: px - 4, y: py - 4, vx: -1.4, vy: -5.6, enemy: false)); shots.append(Shot(x: px + 4, y: py - 4, vx: 1.4, vy: -5.6, enemy: false)) }
                ctx.sfx([.init(.square(0.25), 1400, 700, 0.04, vol: 0.06)])
            }
            if p1.altPressed && bombs > 0 { bomb() }
        }

        if state == .playing {
            waveTimer += 1
            while let first = spawnQueue.first, first.0 <= waveTimer {
                enemies.append(first.1); spawnQueue.removeFirst()
            }
            if spawnQueue.isEmpty && enemies.isEmpty { nextWave() }
        }

        updateEnemies()
        for i in shots.indices { shots[i].x += shots[i].vx; shots[i].y += shots[i].vy }
        shots.removeAll { $0.y < -8 || $0.y > 248 || $0.x < Double(StarWarden.x0 - 8) || $0.x > Double(StarWarden.x1 + 8) }
        collide()
        for i in items.indices { items[i].y += 0.9 }
        items.removeAll { it in
            if it.y > 250 { return true }
            if abs(it.x - px) < 10 && abs(it.y - py) < 10 && (state == .playing || state == .waveIntro) {
                switch it.kind {
                case "P": power = min(3, power + 1); score += power == 3 ? 1000 : 0
                case "B": bombs = min(5, bombs + 1)
                default: shield = 600
                }
                ctx.sfx([.init(.square(0.5), 660, 1320, 0.15, vol: 0.15)])
                return true
            }
            return false
        }
        if score >= nextLife { lives += 1; nextLife += 20000; ctx.sfx(SFXLib.coin) }
    }

    func bomb() {
        bombs -= 1; bombFlash = 20
        shots.removeAll { $0.enemy }
        for i in enemies.indices { damage(i, 12) }
        enemies.removeAll { $0.hp <= 0 }
        ctx.sfx([.init(.noise, 4000, 200, 0.8, vol: 0.3)])
    }

    func updateEnemies() {
        for i in enemies.indices {
            var e = enemies[i]
            e.t += 1
            if e.flash > 0 { e.flash -= 1 }
            switch e.kind {
            case .drone:
                e.y += e.vy
                e.x += sin(Double(e.t) * 0.05) * 1.6 * e.phase
                if e.t % 120 == 60 && Int.random(in: 0..<3) == 0 { fireAt(e.x, e.y, speed: 2) }
            case .darter:
                e.y += e.vy
                if e.y < py - 40 { e.x += (px - e.x) * 0.02 }
            case .turret:
                if e.y < 60 { e.y += 0.8 } else if e.t > 600 { e.y += 1 }
                if e.t % max(30, 70 - wave * 3) == 0 { fireAt(e.x, e.y + 4, speed: 2.3) }
            case .boss:
                if e.y < 50 { e.y += e.vy } else {
                    e.x = 160 + sin(Double(e.t) * 0.015) * 60
                    if e.t % 50 == 0 {
                        for k in 0..<12 {
                            let a = Double(k) / 12 * 2 * .pi + Double(e.t) * 0.01
                            shots.append(Shot(x: e.x, y: e.y + 10, vx: cos(a) * 1.6, vy: sin(a) * 1.6, enemy: true))
                        }
                    }
                    if e.t % 20 == 10 { fireAt(e.x - 20, e.y + 12, speed: 2.8); fireAt(e.x + 20, e.y + 12, speed: 2.8) }
                }
            }
            enemies[i] = e
        }
        enemies.removeAll { $0.y > 260 }
    }

    func fireAt(_ x: Double, _ y: Double, speed: Double) {
        guard state == .playing else { return }
        let a = atan2(py - y, px - x)
        shots.append(Shot(x: x, y: y, vx: cos(a) * speed, vy: sin(a) * speed, enemy: true))
    }

    func damage(_ i: Int, _ amount: Int) {
        enemies[i].hp -= amount
        enemies[i].flash = 3
        if enemies[i].hp <= 0 {
            let e = enemies[i]
            let pts = [Kind.drone: 100, .darter: 150, .turret: 400, .boss: 5000][e.kind]!
            score += pts
            let big = e.kind == .boss
            particles.burst(e.x, e.y, count: big ? 120 : 16, colors: [Pal.yellow, Pal.orange, Pal.red, Pal.white], speed: big ? 4 : 2.2, life: big ? 70 : 28)
            ctx.sfx([.init(.noise, big ? 1500 : 3000, 300, big ? 1.2 : 0.25, vol: big ? 0.35 : 0.2)])
            if e.kind == .turret || big || Int.random(in: 0..<14) == 0 {
                items.append(Item(x: e.x, y: e.y, kind: big ? "P" : ["P", "P", "B", "S"].randomElement()!))
            }
        } else {
            ctx.sfx([.init(.square(0.5), 200, nil, 0.02, vol: 0.06)])
        }
    }

    func collide() {
        // Player shots vs enemies
        var hitShots = Set<Int>()
        for (si, s) in shots.enumerated() where !s.enemy {
            for ei in enemies.indices where enemies[ei].hp > 0 {
                let e = enemies[ei]
                let (w, h): (Double, Double) = e.kind == .boss ? (34, 16) : (e.kind == .turret ? 5 : 4.5, 4)
                if abs(s.x - e.x) < w && abs(s.y - e.y) < h + 2 {
                    hitShots.insert(si); damage(ei, 1); break
                }
            }
        }
        if !hitShots.isEmpty { shots = shots.enumerated().filter { !hitShots.contains($0.offset) }.map(\.element) }
        enemies.removeAll { $0.hp <= 0 }

        guard state == .playing, invuln == 0 else { return }
        var hit = false
        shots.removeAll { s in
            if s.enemy && abs(s.x - px) < 3 && abs(s.y - py) < 4 { hit = true; return true }
            return false
        }
        if enemies.contains(where: { abs($0.x - px) < ($0.kind == .boss ? 30 : 7) && abs($0.y - py) < ($0.kind == .boss ? 14 : 6) }) { hit = true }
        if hit {
            if shield > 0 { shield = 0; invuln = 60; ctx.sfx([.init(.square(0.5), 800, 200, 0.2, vol: 0.15)]); return }
            lives -= 1; power = max(1, power - 1)
            state = .dead; timer = 90
            particles.burst(px, py, count: 50, colors: [Pal.white, Pal.cyan, Pal.orange], speed: 3, life: 60)
            ctx.sfx([.init(.noise, 2500, 100, 1.0, vol: 0.35)])
            shots.removeAll { $0.enemy }
        }
    }

    func draw(_ fb: Framebuffer) {
        fb.clear(C(0x07070F))
        fb.fill(StarWarden.x0, 0, StarWarden.x1 - StarWarden.x0, 240, bombFlash > 0 ? mix(C(0x0B0B1A), Pal.white, Double(bombFlash) / 30) : C(0x0B0B1A))
        stars.draw(fb)
        for it in items {
            let c: UInt32 = it.kind == "P" ? Pal.red : it.kind == "B" ? Pal.orange : Pal.cyan
            fb.circle(Int(it.x), Int(it.y), 5, c)
            fb.circle(Int(it.x), Int(it.y), 5, Pal.white, filled: false)
            fb.text(String(it.kind), Int(it.x) - 2, Int(it.y) - 3, Pal.white)
        }
        for e in enemies {
            let ix = Int(e.x), iy = Int(e.y)
            switch e.kind {
            case .drone: fb.sprite(StarWarden.drone, ix - 4, iy - 2, tint: e.flash > 0 ? Pal.white : nil)
            case .darter: fb.sprite(StarWarden.darter, ix - 3, iy - 2, tint: e.flash > 0 ? Pal.white : nil)
            case .turret: fb.sprite(StarWarden.turret, ix - 4, iy - 3, tint: e.flash > 0 ? Pal.white : nil)
            case .boss: drawBoss(fb, e)
            }
        }
        for s in shots {
            if s.enemy {
                fb.circle(Int(s.x), Int(s.y), 2, Pal.pink); fb.set(Int(s.x), Int(s.y), Pal.white)
            } else {
                fb.fill(Int(s.x), Int(s.y), 1, 5, Pal.yellow); fb.set(Int(s.x), Int(s.y), Pal.white)
            }
        }
        if state != .dead && state != .over && state != .title && (invuln / 4) % 2 == 0 {
            fb.sprite(StarWarden.ship, Int(px) - 5, Int(py) - 5)
            if (ctx.frame / 2) % 2 == 0 { fb.set(Int(px), Int(py) + 6, Pal.yellow) }
            if shield > 0 && (shield > 120 || (shield / 6) % 2 == 0) { fb.circle(Int(px), Int(py), 10, Pal.cyan, filled: false) }
        }
        particles.draw(fb)

        // Side panels
        for side in [0, StarWarden.x1] {
            fb.gradient(side, 0, 64, 240, C(0x1B1F3B), C(0x0F1020))
            fb.fill(side == 0 ? 63 : StarWarden.x1, 0, 1, 240, Pal.blue)
        }
        fb.text("STAR", 8, 12, Pal.cyan, scale: 2)
        fb.text("WARDEN", 2, 30, Pal.white, scale: 1)
        fb.text("SCORE", 6, 60, Pal.gray); fb.text("\(score)", 6, 70, Pal.white)
        fb.text("HI", 6, 86, Pal.gray); fb.text("\(max(score, ctx.highScore))", 6, 96, Pal.yellow)
        fb.text("WAVE", 6, 116, Pal.gray); fb.text("\(wave)", 6, 126, Pal.white)
        let rx = StarWarden.x1 + 6
        fb.text("SHIPS", rx, 12, Pal.gray)
        for i in 0..<min(5, max(0, lives - (state == .dead ? 0 : 1))) { fb.sprite(StarWarden.ship, rx + i * 11, 24) }
        fb.text("BOMBS", rx, 46, Pal.gray)
        for i in 0..<bombs { fb.circle(rx + 4 + i * 10, 62, 3, Pal.orange) }
        fb.text("POWER", rx, 78, Pal.gray)
        for i in 0..<3 { fb.fill(rx + i * 16, 90, 13, 5, i < power ? Pal.red : C(0x3A4466)) }
        fb.text("X: BOMB", rx, 210, Pal.dark)

        switch state {
        case .title:
            fb.textCentered("STAR", 160, 60, Pal.cyan, scale: 4, shadow: Pal.darkBlue)
            fb.textCentered("WARDEN", 160, 95, Pal.white, scale: 3, shadow: Pal.dark)
            fb.sprite(StarWarden.ship, 155, 130)
            if (ctx.frame / 30) % 2 == 0 { fb.textCentered("PRESS START", 160, 160, Pal.white) }
            fb.textCentered("HI \(ctx.highScore)", 160, 180, Pal.yellow)
        case .waveIntro:
            fb.textCentered(wave % 5 == 0 ? "WARNING!" : "WAVE \(wave)", 160, 110, wave % 5 == 0 ? Pal.red : Pal.yellow, scale: 2, shadow: Pal.black)
        case .over:
            fb.textCentered("GAME OVER", 160, 110, Pal.red, scale: 2, shadow: Pal.black)
        default: break
        }
    }

    func drawBoss(_ fb: Framebuffer, _ e: Enemy) {
        let x = Int(e.x), y = Int(e.y)
        let body = e.flash > 0 ? Pal.white : C(0x5A4E8C)
        fb.fill(x - 34, y - 6, 68, 12, body)
        fb.fill(x - 24, y - 14, 48, 10, mix(body, Pal.black, 0.2))
        fb.fill(x - 10, y - 18, 20, 6, mix(body, Pal.white, 0.2))
        fb.fill(x - 34, y + 6, 10, 6, body); fb.fill(x + 24, y + 6, 10, 6, body)
        fb.fill(x - 4, y + 6, 8, 8, C(0x3A4466))
        let eye = (e.t / 10) % 2 == 0 ? Pal.red : Pal.orange
        fb.fill(x - 3, y - 2, 6, 4, eye)
        for k in 0..<6 { fb.set(x - 30 + k * 12, y, Pal.cyan) }
        // HP bar
        let w = 100 * max(0, e.hp) / e.maxHP
        fb.fill(110, 6, 100, 4, C(0x3A4466)); fb.fill(110, 6, w, 4, Pal.red)
    }
}
