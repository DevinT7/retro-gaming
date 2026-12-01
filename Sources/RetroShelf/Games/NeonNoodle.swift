import Foundation

/// Snake with a neon glow, bonus orbs and rising speed.
final class NeonNoodle: NativeGame {
    enum State { case title, playing, dead, over }
    static let cols = 30, rows = 20, cs = 10, ox = 10, oy = 30

    let ctx: GameContext
    var state: State = .title
    var timer = 0
    var body: [(Int, Int)] = []
    var dir = (1, 0)
    var queue: [(Int, Int)] = []
    var food = (0, 0)
    var bonus: (Int, Int)?
    var bonusTimer = 0
    var grow = 0
    var stepTimer = 0
    var score = 0, eatenCount = 0
    var walls: Set<Int> = []
    var particles = Particles()

    init(ctx: GameContext) { self.ctx = ctx; reset() }

    func reset() {
        body = [(8, 10), (7, 10), (6, 10), (5, 10)]
        dir = (1, 0); queue = []; grow = 0; score = 0; eatenCount = 0; bonus = nil
        walls = []
        placeFood()
    }

    func free(_ p: (Int, Int)) -> Bool {
        !body.contains(where: { $0 == p }) && !walls.contains(p.1 * NeonNoodle.cols + p.0) && !(bonus.map { $0 == p } ?? false)
    }

    func placeFood() {
        var p: (Int, Int)
        repeat { p = (Int.random(in: 0..<NeonNoodle.cols), Int.random(in: 0..<NeonNoodle.rows)) } while !free(p) || p == food
        food = p
    }

    var stepDelay: Int { max(3, 8 - eatenCount / 6) }

    func update(_ p1: PadInput, _ p2: PadInput) {
        timer += 1
        particles.update()
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed { reset(); state = .playing }
            return
        case .dead:
            if timer > 60 { state = .over; timer = 0; ctx.highScore = score }
            return
        case .over:
            if timer > 40 && (p1.startPressed || p1.firePressed) { state = .title }
            return
        case .playing: break
        }
        // Buffer turns so quick double-taps work.
        let wants: [(Pad, (Int, Int))] = [(.up, (0, -1)), (.down, (0, 1)), (.left, (-1, 0)), (.right, (1, 0))]
        for (b, d) in wants where p1.pressed.contains(b) {
            let last = queue.last ?? dir
            if d.0 != -last.0 || d.1 != -last.1, d != last, queue.count < 3 { queue.append(d) }
        }
        if bonusTimer > 0 { bonusTimer -= 1; if bonusTimer == 0 { bonus = nil } }
        stepTimer += 1
        guard stepTimer >= stepDelay else { return }
        stepTimer = 0
        if !queue.isEmpty { dir = queue.removeFirst() }
        let head = body[0]
        let next = (head.0 + dir.0, head.1 + dir.1)
        let hitSelf = body.dropLast(grow > 0 ? 0 : 1).contains(where: { $0 == next })
        if next.0 < 0 || next.1 < 0 || next.0 >= NeonNoodle.cols || next.1 >= NeonNoodle.rows || hitSelf || walls.contains(next.1 * NeonNoodle.cols + next.0) {
            state = .dead; timer = 0
            for (i, s) in body.enumerated() where i % 2 == 0 {
                particles.burst(Double(NeonNoodle.ox + s.0 * 10 + 5), Double(NeonNoodle.oy + s.1 * 10 + 5), count: 3, colors: [hsv(Double(i) * 0.03, 0.8, 1)], speed: 2, life: 40)
            }
            ctx.sfx([.init(.square(0.5), 500, 60, 0.6, vol: 0.2)])
            return
        }
        body.insert(next, at: 0)
        if grow > 0 { grow -= 1 } else { body.removeLast() }
        if next == food {
            grow += 3; score += 10 + eatenCount; eatenCount += 1
            particles.burst(Double(NeonNoodle.ox + next.0 * 10 + 5), Double(NeonNoodle.oy + next.1 * 10 + 5), count: 12, colors: [Pal.pink, Pal.white], speed: 1.8, life: 20)
            ctx.sfx([.init(.square(0.25), 600 + Double(eatenCount % 8) * 80, nil, 0.05, vol: 0.15), .init(.square(0.25), 900 + Double(eatenCount % 8) * 80, nil, 0.06, vol: 0.12)])
            placeFood()
            if eatenCount % 5 == 0 {
                var p: (Int, Int)
                repeat { p = (Int.random(in: 0..<NeonNoodle.cols), Int.random(in: 0..<NeonNoodle.rows)) } while !free(p) || p == food
                bonus = p; bonusTimer = 300
            }
            if eatenCount % 10 == 0 { addWalls() }
        }
        if let b = bonus, next == b {
            score += 50 + bonusTimer / 3; grow += 6; bonus = nil; bonusTimer = 0
            ctx.sfx(SFXLib.coin)
            particles.burst(Double(NeonNoodle.ox + next.0 * 10 + 5), Double(NeonNoodle.oy + next.1 * 10 + 5), count: 25, colors: [Pal.yellow, Pal.white, Pal.orange], speed: 2.5, life: 30)
        }
    }

    func addWalls() {
        for _ in 0..<4 {
            let x = Int.random(in: 2..<(NeonNoodle.cols - 6)), y = Int.random(in: 2..<(NeonNoodle.rows - 2))
            let horizontal = Bool.random()
            for k in 0..<4 {
                let p = horizontal ? (x + k, y) : (x, min(NeonNoodle.rows - 1, y + k))
                if free(p) && abs(p.0 - body[0].0) + abs(p.1 - body[0].1) > 4 && p != food { walls.insert(p.1 * NeonNoodle.cols + p.0) }
            }
        }
    }

    func draw(_ fb: Framebuffer) {
        fb.clear(C(0x07060F))
        let ox = NeonNoodle.ox, oy = NeonNoodle.oy, cs = NeonNoodle.cs
        for c in 0...NeonNoodle.cols { fb.fill(ox + c * cs, oy, 1, NeonNoodle.rows * cs, C(0x14112A)) }
        for r in 0...NeonNoodle.rows { fb.fill(ox, oy + r * cs, NeonNoodle.cols * cs, 1, C(0x14112A)) }
        fb.rect(ox - 2, oy - 2, NeonNoodle.cols * cs + 5, NeonNoodle.rows * cs + 5, Pal.purple)
        fb.rect(ox - 1, oy - 1, NeonNoodle.cols * cs + 3, NeonNoodle.rows * cs + 3, Pal.pink)
        for w in walls {
            let x = ox + (w % NeonNoodle.cols) * cs, y = oy + (w / NeonNoodle.cols) * cs
            fb.fill(x + 1, y + 1, cs - 1, cs - 1, C(0x262B55)); fb.rect(x + 1, y + 1, cs - 1, cs - 1, C(0x5A6AAA))
        }
        // Food: pulsing orb with glow
        let pulse = Int(2 + sin(Double(timer) * 0.2) * 1.2)
        let fx = ox + food.0 * cs + 5, fy = oy + food.1 * cs + 5
        fb.circle(fx, fy, pulse + 3, dim(Pal.pink, 0.25)); fb.circle(fx, fy, pulse + 1, Pal.pink); fb.set(fx - 1, fy - 1, Pal.white)
        if let b = bonus, bonusTimer > 60 || (timer / 4) % 2 == 0 {
            let bx = ox + b.0 * cs + 5, by = oy + b.1 * cs + 5
            fb.circle(bx, by, 6, dim(Pal.yellow, 0.3)); fb.circle(bx, by, 4, Pal.yellow); fb.text("$", bx - 2, by - 3, Pal.orange)
        }
        if state != .title {
            for (i, s) in body.enumerated().reversed() {
                let c = hsv(Double(i) * 0.025 + Double(timer) * 0.004, state == .dead ? 0.2 : 0.75, 1)
                let x = ox + s.0 * cs, y = oy + s.1 * cs
                fb.fillBlend(x - 1, y - 1, cs + 3, cs + 3, c, 0.18)
                fb.fill(x + 1, y + 1, cs - 1, cs - 1, c)
                fb.fill(x + 2, y + 2, cs - 5, 2, mix(c, Pal.white, 0.5))
                if i == 0 {
                    let (dx, dy) = dir
                    let ex = x + 5 + dx * 2, ey = y + 5 + dy * 2
                    fb.set(ex - dy * 2, ey - dx * 2, Pal.black); fb.set(ex + dy * 2, ey + dx * 2, Pal.black)
                }
            }
        }
        particles.draw(fb)
        fb.text("NEON NOODLE", 10, 10, Pal.pink, scale: 2, shadow: Pal.purple)
        fb.textRight("SCORE \(score)", 310, 8, Pal.white)
        fb.textRight("HI \(max(score, ctx.highScore))", 310, 18, Pal.yellow)
        switch state {
        case .title:
            fb.fillBlend(60, 90, 200, 80, Pal.black, 0.8)
            fb.textCentered("EAT ORBS. GROW LONG.", 160, 104, Pal.light)
            fb.textCentered("DON'T BITE YOURSELF.", 160, 116, Pal.light)
            if (timer / 30) % 2 == 0 { fb.textCentered("PRESS START", 160, 144, Pal.white) }
        case .over:
            fb.fillBlend(80, 100, 160, 50, Pal.black, 0.8)
            fb.textCentered("GAME OVER", 160, 110, Pal.red, scale: 2)
            fb.textCentered("LENGTH \(body.count)", 160, 132, Pal.white)
        default: break
        }
    }
}
