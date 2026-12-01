import Foundation

/// Inertia-based vector shooter in a wrap-around rock field.
final class RockDrifter: NativeGame {
    enum State { case title, playing, respawn, over }
    struct Rock { var x, y, vx, vy, a, spin: Double; var size: Int; var shape: [Double] }
    struct Bullet { var x, y, vx, vy: Double; var life: Int; var enemy: Bool }
    struct Saucer { var x, y, vx: Double; var t: Int; var small: Bool }

    let ctx: GameContext
    var state: State = .title
    var timer = 0
    var sx = 160.0, sy = 120.0, svx = 0.0, svy = 0.0, angle = -Double.pi / 2
    var rocks: [Rock] = []
    var bullets: [Bullet] = []
    var saucer: Saucer?
    var particles = Particles()
    var lives = 3, score = 0, wave = 0, nextLife = 10000
    var thrusting = false, invuln = 0, beat = 0, beatTimer = 0
    var debris: [(x: Double, y: Double, vx: Double, vy: Double, a: Double, va: Double, life: Int)] = []

    init(ctx: GameContext) {
        self.ctx = ctx
        spawnWave(count: 5)
    }

    func makeRock(x: Double, y: Double, size: Int) -> Rock {
        let a = Double.random(in: 0..<(2 * .pi)), s = Double.random(in: 0.4...1.2) * (1 + Double(3 - size) * 0.35)
        return Rock(x: x, y: y, vx: cos(a) * s, vy: sin(a) * s, a: 0, spin: Double.random(in: -0.03...0.03), size: size,
                    shape: (0..<10).map { _ in Double.random(in: 0.72...1.15) })
    }

    func spawnWave(count: Int) {
        rocks = (0..<count).map { _ in
            var x: Double, y: Double
            repeat { x = Double.random(in: 0..<320); y = Double.random(in: 0..<240) } while hypot(x - sx, y - sy) < 80
            return makeRock(x: x, y: y, size: 3)
        }
    }

    func radius(_ size: Int) -> Double { [0, 6, 12, 22][size] }

    func update(_ p1: PadInput, _ p2: PadInput) {
        timer += 1
        particles.update()
        debris = debris.compactMap { d in d.life > 1 ? (d.x + d.vx, d.y + d.vy, d.vx, d.vy, d.a + d.va, d.va, d.life - 1) : nil }
        for i in rocks.indices {
            rocks[i].x = (rocks[i].x + rocks[i].vx + 320).truncatingRemainder(dividingBy: 320)
            rocks[i].y = (rocks[i].y + rocks[i].vy + 240).truncatingRemainder(dividingBy: 240)
            rocks[i].a += rocks[i].spin
        }
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed {
                score = 0; lives = 3; wave = 1; nextLife = 10000
                sx = 160; sy = 120; svx = 0; svy = 0; angle = -.pi / 2
                bullets = []; saucer = nil
                spawnWave(count: 4); state = .playing; invuln = 120
            }
            return
        case .over:
            if timer > 90 && (p1.startPressed || p1.firePressed) { state = .title }
            return
        case .respawn:
            if timer > 90 && !rocks.contains(where: { hypot($0.x - 160, $0.y - 120) < radius($0.size) + 30 }) {
                sx = 160; sy = 120; svx = 0; svy = 0; angle = -.pi / 2; invuln = 120; state = .playing
            }
        case .playing:
            if p1.left { angle -= 0.085 }
            if p1.right { angle += 0.085 }
            thrusting = p1.up
            if thrusting {
                svx += cos(angle) * 0.11; svy += sin(angle) * 0.11
                if timer % 3 == 0 { particles.list.append(Particle(x: sx - cos(angle) * 6, y: sy - sin(angle) * 6,
                    vx: -cos(angle) * 1.5 + Double.random(in: -0.4...0.4), vy: -sin(angle) * 1.5 + Double.random(in: -0.4...0.4), life: 14, color: Pal.orange)) }
                if timer % 6 == 0 { ctx.sfx([.init(.noise, 800, 600, 0.08, vol: 0.06)]) }
            }
            let sp = hypot(svx, svy)
            if sp > 4 { svx *= 4 / sp; svy *= 4 / sp }
            svx *= 0.992; svy *= 0.992
            sx = (sx + svx + 320).truncatingRemainder(dividingBy: 320)
            sy = (sy + svy + 240).truncatingRemainder(dividingBy: 240)
            if invuln > 0 { invuln -= 1 }
            if p1.firePressed && bullets.filter({ !$0.enemy }).count < 5 {
                bullets.append(Bullet(x: sx + cos(angle) * 7, y: sy + sin(angle) * 7, vx: svx + cos(angle) * 5, vy: svy + sin(angle) * 5, life: 55, enemy: false))
                ctx.sfx([.init(.square(0.5), 1200, 300, 0.08, vol: 0.12)])
            }
            if p1.altPressed {
                particles.burst(sx, sy, count: 12, colors: [Pal.cyan, Pal.white], speed: 1.5, life: 20)
                sx = Double.random(in: 20..<300); sy = Double.random(in: 20..<220); svx = 0; svy = 0
                ctx.sfx([.init(.sine, 1800, 200, 0.25, vol: 0.15)])
                if Int.random(in: 0..<8) == 0 { explodeShip() }
            }
        }

        for i in bullets.indices {
            bullets[i].x = (bullets[i].x + bullets[i].vx + 320).truncatingRemainder(dividingBy: 320)
            bullets[i].y = (bullets[i].y + bullets[i].vy + 240).truncatingRemainder(dividingBy: 240)
            bullets[i].life -= 1
        }
        bullets.removeAll { $0.life <= 0 }
        updateSaucer()
        collisions()

        // Heartbeat speeds up as the field empties.
        if state == .playing {
            beatTimer -= 1
            if beatTimer <= 0 {
                beatTimer = max(14, 60 - (24 - rocks.count) * 2)
                beat ^= 1
                ctx.sfx([.init(.triangle, beat == 0 ? 55 : 49, nil, 0.12, vol: 0.4, volEnd: 0.1)])
            }
            if rocks.isEmpty && saucer == nil {
                wave += 1
                spawnWave(count: min(11, 3 + wave))
                invuln = max(invuln, 60)
            }
        }
        if score >= nextLife { lives += 1; nextLife += 10000; ctx.sfx(SFXLib.coin) }
    }

    func updateSaucer() {
        if saucer == nil, state == .playing, timer % 900 == 450 {
            let left = Bool.random()
            saucer = Saucer(x: left ? -10 : 330, y: Double.random(in: 30...210), vx: left ? 1.2 : -1.2, t: 0, small: score > 20000 || Bool.random())
        }
        guard var s = saucer else { return }
        s.t += 1
        s.x += s.vx
        if s.t % 60 == 0 { s.y += Double.random(in: -30...30); s.y = s.y.clamped(20, 220) }
        if s.t % 50 == 25 && state == .playing {
            let a = s.small ? atan2(sy - s.y, sx - s.x) + Double.random(in: -0.2...0.2) : Double.random(in: 0..<(2 * .pi))
            bullets.append(Bullet(x: s.x, y: s.y, vx: cos(a) * 3, vy: sin(a) * 3, life: 70, enemy: true))
            ctx.sfx([.init(.square(0.25), 600, 900, 0.05, vol: 0.08)])
        }
        if s.t % 12 == 0 { ctx.sfx([.init(.square(0.5), s.small ? 1100 : 700, s.small ? 1300 : 800, 0.1, vol: 0.04)]) }
        saucer = (s.x < -20 || s.x > 340) ? nil : s
    }

    func splitRock(_ i: Int) {
        let r = rocks.remove(at: i)
        score += [0, 100, 50, 20][r.size]
        particles.burst(r.x, r.y, count: 6 + r.size * 4, colors: [Pal.light, Pal.gray, Pal.cyan], speed: 1.8, life: 25)
        ctx.sfx([.init(.noise, Double(1200 - r.size * 300), 100, 0.15 + Double(r.size) * 0.08, vol: 0.25)])
        if r.size > 1 {
            for _ in 0..<2 { rocks.append(makeRock(x: r.x, y: r.y, size: r.size - 1)) }
        }
    }

    func explodeShip() {
        guard state == .playing else { return }
        lives -= 1
        for k in 0..<3 {
            let a = Double(k) * 2.1
            debris.append((sx, sy, cos(a) * 0.8 + svx * 0.3, sin(a) * 0.8 + svy * 0.3, a, Double.random(in: -0.1...0.1), 80))
        }
        particles.burst(sx, sy, count: 30, colors: [Pal.white, Pal.cyan, Pal.orange], speed: 2.5, life: 45)
        ctx.sfx([.init(.noise, 1500, 60, 0.9, vol: 0.35)])
        timer = 0
        state = lives <= 0 ? .over : .respawn
        if lives <= 0 { ctx.highScore = score }
    }

    func wrapDist(_ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> Double {
        var dx = abs(ax - bx), dy = abs(ay - by)
        if dx > 160 { dx = 320 - dx }
        if dy > 120 { dy = 240 - dy }
        return hypot(dx, dy)
    }

    func collisions() {
        var bi = 0
        while bi < bullets.count {
            let b = bullets[bi]
            var consumed = false
            if let ri = rocks.firstIndex(where: { wrapDist($0.x, $0.y, b.x, b.y) < radius($0.size) }) {
                splitRock(ri); consumed = true
            } else if !b.enemy, let s = saucer, abs(b.x - s.x) < (s.small ? 6 : 10) && abs(b.y - s.y) < 5 {
                score += s.small ? 1000 : 200
                particles.burst(s.x, s.y, count: 25, colors: [Pal.pink, Pal.white], speed: 2.5, life: 35)
                ctx.sfx([.init(.noise, 2000, 100, 0.5, vol: 0.3)])
                saucer = nil; consumed = true
            } else if b.enemy && state == .playing && invuln == 0 && wrapDist(b.x, b.y, sx, sy) < 5 {
                explodeShip(); consumed = true
            }
            if consumed { bullets.remove(at: bi) } else { bi += 1 }
        }
        guard state == .playing, invuln == 0 else { return }
        if let ri = rocks.firstIndex(where: { wrapDist($0.x, $0.y, sx, sy) < radius($0.size) + 4 }) {
            splitRock(ri); explodeShip()
        } else if let s = saucer, abs(s.x - sx) < 12 && abs(s.y - sy) < 8 {
            saucer = nil; explodeShip()
        }
    }

    func drawPoly(_ fb: Framebuffer, _ pts: [(Double, Double)], _ c: UInt32, closed: Bool = true) {
        for i in 0..<(closed ? pts.count : pts.count - 1) {
            let a = pts[i], b = pts[(i + 1) % pts.count]
            fb.glowLine(a.0, a.1, b.0, b.1, c)
        }
    }

    func shipPoints(_ x: Double, _ y: Double, _ a: Double, scale: Double = 1) -> [(Double, Double)] {
        [(8, 0), (-6, -5), (-3, 0), (-6, 5)].map { (px, py) in
            (x + (px * cos(a) - py * sin(a)) * scale, y + (px * sin(a) + py * cos(a)) * scale)
        }
    }

    func draw(_ fb: Framebuffer) {
        fb.clear(C(0x05060C))
        for k in 0..<40 { fb.set((k * 73) % 320, (k * 131) % 240, C(0x1B1F3B)) }
        for r in rocks {
            let rad = radius(r.size)
            let pts = r.shape.enumerated().map { (i, m) -> (Double, Double) in
                let a = r.a + Double(i) / Double(r.shape.count) * 2 * .pi
                return (r.x + cos(a) * rad * m, r.y + sin(a) * rad * m)
            }
            for (ox, oy) in [(0.0, 0.0), (320, 0), (-320, 0), (0, 240), (0, -240)] {
                let shifted = pts.map { ($0.0 + ox, $0.1 + oy) }
                if shifted.contains(where: { $0.0 > -30 && $0.0 < 350 && $0.1 > -30 && $0.1 < 270 }) && (ox != 0 || oy != 0 ? abs(r.x + ox - 160) < 200 && abs(r.y + oy - 120) < 160 : true) {
                    drawPoly(fb, shifted, C(0xC0CBDC))
                }
            }
        }
        if let s = saucer {
            let w = s.small ? 6.0 : 10.0
            drawPoly(fb, [(s.x - w, s.y), (s.x - w / 2, s.y - 3), (s.x + w / 2, s.y - 3), (s.x + w, s.y), (s.x + w / 2, s.y + 3), (s.x - w / 2, s.y + 3)], Pal.pink)
            drawPoly(fb, [(s.x - w / 2, s.y - 3), (s.x - w / 4, s.y - 6), (s.x + w / 4, s.y - 6), (s.x + w / 2, s.y - 3)], Pal.pink, closed: false)
        }
        for b in bullets {
            fb.fill(Int(b.x) - 1, Int(b.y), 3, 1, dim(b.enemy ? Pal.pink : Pal.cyan, 0.5)); fb.fill(Int(b.x), Int(b.y) - 1, 1, 3, dim(b.enemy ? Pal.pink : Pal.cyan, 0.5))
            fb.set(Int(b.x), Int(b.y), Pal.white)
        }
        if state == .playing && (invuln / 4) % 2 == 0 {
            drawPoly(fb, shipPoints(sx, sy, angle), Pal.cyan)
            if thrusting && timer % 4 < 2 {
                let f = shipPoints(sx, sy, angle)
                fb.glowLine(f[1].0 * 0.5 + f[3].0 * 0.5 - cos(angle) * 5, f[1].1 * 0.5 + f[3].1 * 0.5 - sin(angle) * 5, f[2].0, f[2].1, Pal.orange)
            }
        }
        for d in debris {
            fb.glowLine(d.x - cos(d.a) * 5, d.y - sin(d.a) * 5, d.x + cos(d.a) * 5, d.y + sin(d.a) * 5, dim(Pal.cyan, Double(d.life) / 80))
        }
        particles.draw(fb)

        fb.text("\(score)", 10, 8, Pal.white, scale: 2)
        for i in 0..<max(0, lives - (state == .playing ? 1 : 0)) where state != .title { drawPoly(fb, shipPoints(16 + Double(i) * 14, 34, -.pi / 2, scale: 0.8), Pal.cyan) }
        fb.textRight("HI \(max(score, ctx.highScore))", 312, 8, Pal.gray)
        if state == .title {
            fb.textCentered("ROCK", 160, 70, Pal.cyan, scale: 4, shadow: Pal.darkBlue)
            fb.textCentered("DRIFTER", 160, 104, Pal.white, scale: 3, shadow: Pal.dark)
            if (timer / 30) % 2 == 0 { fb.textCentered("PRESS START", 160, 150, Pal.white) }
            fb.textCentered("TURN, THRUST, FIRE. X TO WARP.", 160, 172, Pal.gray)
        } else if state == .over {
            fb.textCentered("GAME OVER", 160, 110, Pal.red, scale: 2, shadow: Pal.black)
        }
    }
}
