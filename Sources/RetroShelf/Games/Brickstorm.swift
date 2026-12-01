import Foundation

/// Paddle-and-ball brick breaker with power-ups.
final class Brickstorm: NativeGame {
    enum State { case title, serve, playing, lost, clear, over }
    struct Ball { var x, y, vx, vy: Double; var stuck: Bool }
    struct Brick { var hits: Int; let kind: Character; let x: Int; let y: Int }
    struct Drop { var x, y: Double; let kind: Character }
    struct Laser { var x, y: Double }

    static let left = 8, right = 312, top = 18, padY = 222
    static let levels: [[String]] = [
        ["             ", "  1111111111 ", "  2222222222 ", "  3333333333 ", "  2222222222 ", "  1111111111 ", "             ", "             "].map { String($0.prefix(13)) },
        ["X     X     X", "1 3 1 * 1 3 1", "2 2 2 2 2 2 2", "  3   3   3  ", " 2*2 222 2*2 ", "1111111111111", "             ", "             "],
        ["   33333333  ", "  3222222223 ", " 321111111123", " 321XXXXX123 ", " 321111111123", "  3222*22223 ", "   33333333  ", "             "],
        ["1 1 1 1 1 1 1", " 2 2 2 2 2 2 ", "3 3 3*3 3 3 3", " X X X X X X ", "2 2 2 2 2 2 2", " 1 1*1 1 1 1 ", "1 1 1 1 1 1 1", "             "],
        ["XXXXXX XXXXXX", "3333333333333", "2*22222222*22", "1111111111111", "3333*33333333", "2222222222222", "1111111111111", "X           X"],
    ]
    static let rowColors: [UInt32] = [C(0xE43B44), C(0xF77622), C(0xFEE761), C(0x63C74D), C(0x2CE8F5), C(0x0099DB), C(0xB55088), C(0xFF4D9E)]

    let ctx: GameContext
    var state: State = .title
    var timer = 0
    var bricks: [Brick] = []
    var balls: [Ball] = []
    var drops: [Drop] = []
    var lasers: [Laser] = []
    var padX = 160.0, padV = 0.0, padW = 40.0
    var wideTimer = 0, slowTimer = 0, laserTimer = 0
    var level = 0, score = 0, lives = 3
    var particles = Particles()
    var speed = 3.0

    init(ctx: GameContext) { self.ctx = ctx }

    func loadLevel() {
        bricks = []
        let layout = Brickstorm.levels[level % Brickstorm.levels.count]
        for (r, row) in layout.enumerated() {
            for (c, ch) in row.enumerated() where ch != " " {
                let hits = ch == "X" ? 99 : ch == "*" ? 1 : Int(String(ch)) ?? 1
                bricks.append(Brick(hits: hits + level / Brickstorm.levels.count, kind: ch, x: 12 + c * 23, y: 34 + r * 11))
            }
        }
        speed = 3.0 + Double(level) * 0.2
        resetBall()
    }

    func resetBall() {
        balls = [Ball(x: padX, y: Double(Brickstorm.padY - 4), vx: 0, vy: 0, stuck: true)]
        drops = []; lasers = []
        wideTimer = 0; slowTimer = 0; laserTimer = 0; padW = 40
        state = .serve
    }

    func update(_ p1: PadInput, _ p2: PadInput) {
        particles.update()
        timer += 1
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed { score = 0; lives = 3; level = 0; padX = 160; loadLevel() }
            return
        case .lost:
            if timer > 60 { if lives <= 0 { state = .over; timer = 0; ctx.highScore = score } else { resetBall() } }
            return
        case .clear:
            if timer > 90 { level += 1; loadLevel() }
            return
        case .over:
            if timer > 60 && (p1.startPressed || p1.firePressed) { state = .title }
            return
        default: break
        }

        // Paddle with a little momentum.
        let accel = 0.9, maxV = 6.5
        if p1.left { padV = max(-maxV, padV - accel) } else if p1.right { padV = min(maxV, padV + accel) } else { padV *= 0.6 }
        padX = (padX + padV).clamped(Double(Brickstorm.left) + padW / 2, Double(Brickstorm.right) - padW / 2)
        padW += ((wideTimer > 0 ? 64 : 40) - padW) * 0.2
        if wideTimer > 0 { wideTimer -= 1 }
        if slowTimer > 0 { slowTimer -= 1 }
        if laserTimer > 0 { laserTimer -= 1 }

        if p1.firePressed {
            if state == .serve {
                state = .playing
                balls[0].stuck = false
                let a = -Double.pi / 2 + (padV / maxV) * 0.5 + Double.random(in: -0.2...0.2)
                balls[0].vx = cos(a) * speed; balls[0].vy = sin(a) * speed
                ctx.sfx([.init(.square(0.5), 440, 880, 0.06, vol: 0.15)])
            } else if laserTimer > 0 && lasers.count < 6 {
                lasers.append(Laser(x: padX - padW / 2 + 4, y: Double(Brickstorm.padY - 4)))
                lasers.append(Laser(x: padX + padW / 2 - 4, y: Double(Brickstorm.padY - 4)))
                ctx.sfx([.init(.square(0.25), 1600, 800, 0.05, vol: 0.1)])
            }
        }

        for i in balls.indices where balls[i].stuck { balls[i].x = padX; balls[i].y = Double(Brickstorm.padY - 4) }
        let slow = slowTimer > 0 ? 0.65 : 1.0
        for i in balls.indices where !balls[i].stuck {
            let steps = 4
            for _ in 0..<steps { stepBall(i, scale: slow / Double(steps)) }
        }
        balls.removeAll { $0.y > 250 }

        for i in lasers.indices { lasers[i].y -= 6 }
        lasers.removeAll { l in
            if l.y < Double(Brickstorm.top) { return true }
            if let b = bricks.firstIndex(where: { l.x >= Double($0.x) && l.x < Double($0.x + 22) && l.y >= Double($0.y) && l.y < Double($0.y + 10) }) {
                hitBrick(b); return true
            }
            return false
        }

        for i in drops.indices { drops[i].y += 1.4 }
        drops.removeAll { d in
            if d.y > 240 { return true }
            if abs(d.x - padX) < padW / 2 + 6 && abs(d.y - Double(Brickstorm.padY)) < 6 {
                collect(d.kind); return true
            }
            return false
        }

        if balls.isEmpty && state == .playing {
            lives -= 1; state = .lost; timer = 0
            ctx.sfx([.init(.square(0.5), 400, 80, 0.6, vol: 0.2)])
        }
        if !bricks.contains(where: { $0.kind != "X" }) && state == .playing {
            state = .clear; timer = 0
            ctx.sfx([.init(.square(0.25), 523, nil, 0.1), .init(.square(0.25), 659, nil, 0.1), .init(.square(0.25), 784, nil, 0.1), .init(.square(0.25), 1046, nil, 0.3)])
        }
    }

    func collect(_ k: Character) {
        score += 100
        ctx.sfx([.init(.square(0.5), 660, 1320, 0.12, vol: 0.15)])
        switch k {
        case "W": wideTimer = 900
        case "S": slowTimer = 600
        case "L": laserTimer = 720
        case "+": lives += 1; ctx.sfx(SFXLib.coin)
        case "M":
            if let b = balls.first {
                for a in [-0.5, 0.5] {
                    let s = hypot(b.vx, b.vy), ang = atan2(b.vy, b.vx) + a
                    balls.append(Ball(x: b.x, y: b.y, vx: cos(ang) * s, vy: sin(ang) * s, stuck: false))
                }
            }
        default: break
        }
    }

    func hitBrick(_ i: Int) {
        let b = bricks[i]
        if b.kind == "X" {
            ctx.sfx([.init(.square(0.5), 1200, nil, 0.03, vol: 0.1)])
            return
        }
        bricks[i].hits -= 1
        if bricks[i].hits <= 0 {
            score += 50 + level * 10
            let color = Brickstorm.rowColors[((b.y - 34) / 11) % 8]
            particles.burst(Double(b.x + 11), Double(b.y + 5), count: 10, colors: [color, Pal.white], speed: 2, life: 25, gravity: 0.1)
            bricks.remove(at: i)
            if b.kind == "*" || Int.random(in: 0..<9) == 0 {
                drops.append(Drop(x: Double(b.x + 11), y: Double(b.y + 5), kind: ["W", "M", "S", "L", "W", "M", "+"].randomElement()!))
            }
            ctx.sfx([.init(.square(0.5), 520 + Double(score % 7) * 60, nil, 0.05, vol: 0.15)])
        } else {
            score += 10
            ctx.sfx([.init(.square(0.25), 900, nil, 0.04, vol: 0.12)])
        }
    }

    func stepBall(_ i: Int, scale: Double) {
        var b = balls[i]
        b.x += b.vx * scale
        b.y += b.vy * scale
        let r = 2.5
        if b.x < Double(Brickstorm.left) + r { b.x = Double(Brickstorm.left) + r; b.vx = abs(b.vx); wallTick() }
        if b.x > Double(Brickstorm.right) - r { b.x = Double(Brickstorm.right) - r; b.vx = -abs(b.vx); wallTick() }
        if b.y < Double(Brickstorm.top) + r { b.y = Double(Brickstorm.top) + r; b.vy = abs(b.vy); wallTick() }
        // Paddle
        if b.vy > 0 && b.y + r >= Double(Brickstorm.padY) && b.y + r <= Double(Brickstorm.padY + 6) && abs(b.x - padX) <= padW / 2 + r {
            let off = ((b.x - padX) / (padW / 2)).clamped(-1, 1)
            let ang = -Double.pi / 2 + off * 1.05
            let s = min(speed + 2.5, hypot(b.vx, b.vy) * 1.015)
            b.vx = cos(ang) * s; b.vy = sin(ang) * s
            b.y = Double(Brickstorm.padY) - r
            ctx.sfx([.init(.square(0.5), 330, nil, 0.04, vol: 0.15)])
        }
        // Bricks
        if let k = bricks.firstIndex(where: { b.x + r > Double($0.x) && b.x - r < Double($0.x + 22) && b.y + r > Double($0.y) && b.y - r < Double($0.y + 10) }) {
            let br = bricks[k]
            let overlapX = min(b.x + r - Double(br.x), Double(br.x + 22) - (b.x - r))
            let overlapY = min(b.y + r - Double(br.y), Double(br.y + 10) - (b.y - r))
            if overlapX < overlapY {
                b.vx = b.x < Double(br.x + 11) ? -abs(b.vx) : abs(b.vx)
            } else {
                b.vy = b.y < Double(br.y + 5) ? -abs(b.vy) : abs(b.vy)
            }
            hitBrick(k)
        }
        // Avoid near-horizontal loops.
        if abs(b.vy) < 0.8 { b.vy = b.vy < 0 ? -0.8 : 0.8 }
        balls[i] = b
    }

    func wallTick() { ctx.sfx([.init(.square(0.5), 220, nil, 0.03, vol: 0.1)]) }

    func draw(_ fb: Framebuffer) {
        fb.gradient(0, 0, 320, 240, C(0x10122A), C(0x2A1838))
        for y in stride(from: 0, to: 240, by: 16) { for x in stride(from: (y / 16) % 2 * 8, to: 320, by: 16) { fb.fill(x, y, 8, 8, C(0x14163A)) } }
        // Frame
        fb.fill(0, Brickstorm.top - 6, 320, 6, C(0x8B9BB4)); fb.fill(0, Brickstorm.top - 6, 320, 1, Pal.white)
        fb.fill(0, Brickstorm.top - 6, Brickstorm.left, 240, C(0x8B9BB4)); fb.fill(Brickstorm.right, Brickstorm.top - 6, 8, 240, C(0x8B9BB4))
        fb.fill(Brickstorm.left - 1, Brickstorm.top, 1, 240, C(0x3A4466)); fb.fill(Brickstorm.right, Brickstorm.top, 1, 240, C(0x3A4466))

        for b in bricks {
            let base = b.kind == "X" ? C(0x8B9BB4) : Brickstorm.rowColors[((b.y - 34) / 11) % 8]
            let c = b.hits >= 3 && b.kind != "X" ? mix(base, Pal.white, 0.25) : (b.hits == 2 ? base : (b.kind == "X" ? base : dim(base, 0.85)))
            fb.fill(b.x, b.y, 22, 10, c)
            fb.fill(b.x, b.y, 22, 1, mix(c, Pal.white, 0.5))
            fb.fill(b.x, b.y + 9, 22, 1, dim(c, 0.5))
            fb.fill(b.x + 21, b.y, 1, 10, dim(c, 0.6))
            if b.hits >= 2 && b.kind != "X" { fb.fill(b.x + 9, b.y + 4, 4, 2, dim(c, 0.6)) }
            if b.kind == "*" { fb.text("$", b.x + 8, b.y + 2, (timer / 8) % 2 == 0 ? Pal.white : Pal.yellow) }
            if b.kind == "X" { fb.set(b.x + 3, b.y + 3, Pal.white); fb.set(b.x + 18, b.y + 6, Pal.white) }
        }
        for d in drops {
            let col: UInt32 = ["W": Pal.blue, "M": Pal.pink, "S": Pal.lime, "L": Pal.red, "+": Pal.yellow][d.kind] ?? Pal.white
            fb.fill(Int(d.x) - 7, Int(d.y) - 4, 14, 8, col)
            fb.rect(Int(d.x) - 7, Int(d.y) - 4, 14, 8, mix(col, Pal.white, 0.5))
            fb.text(String(d.kind), Int(d.x) - 2, Int(d.y) - 3, Pal.white)
        }
        for l in lasers { fb.fill(Int(l.x), Int(l.y), 1, 6, Pal.red); fb.fill(Int(l.x) - 1, Int(l.y) + 2, 3, 2, Pal.orange) }

        // Paddle
        let pw = Int(padW), px = Int(padX) - pw / 2
        fb.fill(px, Brickstorm.padY, pw, 6, Pal.light)
        fb.fill(px + 3, Brickstorm.padY + 1, pw - 6, 4, laserTimer > 0 ? Pal.red : Pal.blue)
        fb.fill(px, Brickstorm.padY, pw, 1, Pal.white)
        fb.fill(px, Brickstorm.padY + 1, 3, 4, Pal.red); fb.fill(px + pw - 3, Brickstorm.padY + 1, 3, 4, Pal.red)

        for b in balls {
            fb.circle(Int(b.x), Int(b.y), 2, Pal.white)
            fb.set(Int(b.x) - 1, Int(b.y) - 1, Pal.cyan)
        }
        particles.draw(fb)

        fb.text("SCORE \(score)", 10, 3, Pal.white)
        fb.textCentered("ROUND \(level + 1)", 160, 3, Pal.yellow)
        fb.textRight("BALLS \(max(0, lives))", 310, 3, Pal.white)

        switch state {
        case .title:
            fb.fillBlend(40, 110, 240, 100, Pal.black, 0.75)
            fb.textCentered("BRICKSTORM", 160, 122, Pal.orange, scale: 3, shadow: C(0x743F39))
            fb.textCentered("CATCH CAPSULES: W M S L +", 160, 155, Pal.light)
            if (timer / 30) % 2 == 0 { fb.textCentered("PRESS START", 160, 175, Pal.white) }
            fb.textCentered("HI \(ctx.highScore)", 160, 195, Pal.yellow)
        case .serve: fb.textCentered("PRESS A TO LAUNCH", 160, 160, Pal.white, shadow: Pal.black)
        case .clear: fb.textCentered("ROUND CLEAR!", 160, 150, Pal.yellow, scale: 2, shadow: Pal.black)
        case .over:
            fb.textCentered("GAME OVER", 160, 140, Pal.red, scale: 2, shadow: Pal.black)
            fb.textCentered("SCORE \(score)", 160, 165, Pal.white)
        default: break
        }
    }
}
