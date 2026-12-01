import Foundation

/// Two-paddle tennis for one player vs CPU or two local players.
final class PaddleDuel: NativeGame {
    enum State { case title, serve, playing, point, over }

    let ctx: GameContext
    var state: State = .title
    var timer = 0
    var twoPlayer = false
    var menuIndex = 0
    var difficulty = 1
    var ly = 120.0, ry = 120.0, lv = 0.0, rv = 0.0
    var bx = 160.0, by = 120.0, bvx = 0.0, bvy = 0.0
    var ls = 0, rs = 0
    var server = 0
    var trail: [(Double, Double)] = []
    var particles = Particles()
    var aiError = 0.0
    let paddleH = 30.0
    let target = 7

    init(ctx: GameContext) { self.ctx = ctx }

    func serve() {
        bx = 160; by = Double.random(in: 80...160)
        let dirX: Double = server == 0 ? 1 : -1
        bvx = 2.6 * dirX; bvy = Double.random(in: -1.5...1.5)
        state = .serve; timer = 0
        trail = []
    }

    func update(_ p1: PadInput, _ p2: PadInput) {
        timer += 1
        particles.update()
        switch state {
        case .title:
            if p1.p(.up) || p1.p(.down) { menuIndex = (menuIndex + 1) % 2; ctx.sfx(SFXLib.move) }
            if p1.p(.left) { difficulty = max(0, difficulty - 1); ctx.sfx(SFXLib.move) }
            if p1.p(.right) { difficulty = min(2, difficulty + 1); ctx.sfx(SFXLib.move) }
            if p1.startPressed || p1.firePressed {
                twoPlayer = menuIndex == 1
                ls = 0; rs = 0; server = 0
                serve()
                ctx.sfx(SFXLib.select)
            }
            return
        case .over:
            if timer > 60 && (p1.startPressed || p1.firePressed) { state = .title }
            return
        case .point:
            if timer > 50 {
                if ls >= target || rs >= target { state = .over; timer = 0; if !twoPlayer { ctx.highScore = ls * 100 - rs * 10 } }
                else { serve() }
            }
            return
        default: break
        }

        // Paddles
        func move(_ y: inout Double, _ v: inout Double, _ input: Int) {
            v = input == 0 ? v * 0.5 : (v + Double(input) * 0.9).clamped(-5, 5)
            y = (y + v).clamped(22 + paddleH / 2, 230 - paddleH / 2)
        }
        move(&ly, &lv, p1.dy)
        if twoPlayer {
            move(&ry, &rv, p2.dy)
        } else {
            let speed = [2.4, 3.4, 4.6][difficulty]
            let targetY = bvx > 0 ? by + aiError : 120.0
            let diff = targetY - ry
            rv = diff.clamped(-speed, speed)
            ry = (ry + rv).clamped(22 + paddleH / 2, 230 - paddleH / 2)
        }

        if state == .serve {
            if timer > 50 || (timer > 10 && p1.firePressed) { state = .playing }
            return
        }

        trail.append((bx, by)); if trail.count > 8 { trail.removeFirst() }
        let steps = 3
        for _ in 0..<steps {
            bx += bvx / Double(steps); by += bvy / Double(steps)
            if by < 24 { by = 24; bvy = abs(bvy); bounceSound(200) }
            if by > 228 { by = 228; bvy = -abs(bvy); bounceSound(200) }
            if bvx < 0 && bx < 22 && bx > 12 && abs(by - ly) < paddleH / 2 + 3 { hit(left: true) }
            if bvx > 0 && bx > 298 && bx < 308 && abs(by - ry) < paddleH / 2 + 3 { hit(left: false) }
        }
        if bx < -6 || bx > 326 {
            let leftScored = bx > 160
            if leftScored { ls += 1; server = 1 } else { rs += 1; server = 0 }
            particles.burst(leftScored ? 316 : 4, by, count: 30, colors: [leftScored ? Pal.cyan : Pal.pink, Pal.white], speed: 3, life: 35)
            ctx.sfx([.init(.square(0.5), leftScored ? 880 : 220, leftScored ? 1320 : 110, 0.3, vol: 0.18)])
            state = .point; timer = 0
        }
    }

    func hit(left: Bool) {
        let py = left ? ly : ry, pv = left ? lv : rv
        let off = ((by - py) / (paddleH / 2)).clamped(-1, 1)
        let speed = min(8.5, hypot(bvx, bvy) * 1.06 + 0.15)
        let ang = off * 0.9
        bvx = cos(ang) * speed * (left ? 1 : -1)
        bvy = sin(ang) * speed + pv * 0.35
        bx = left ? 22 : 298
        aiError = Double.random(in: -1...1) * [22, 12, 5][difficulty]
        particles.burst(bx, by, count: 8, colors: [left ? Pal.cyan : Pal.pink, Pal.white], speed: 2, life: 15)
        bounceSound(left ? 440 : 520)
    }

    func bounceSound(_ f: Double) { ctx.sfx([.init(.square(0.5), f, nil, 0.04, vol: 0.18)]) }

    func draw(_ fb: Framebuffer) {
        fb.clear(C(0x0A0A16))
        fb.fill(0, 18, 320, 2, Pal.light); fb.fill(0, 232, 320, 2, Pal.light)
        for y in stride(from: 22, to: 230, by: 10) { fb.fill(159, y, 2, 5, C(0x3A4466)) }
        fb.circle(160, 125, 30, C(0x1B1F3B), filled: false)
        // Big score digits
        fb.textCentered("\(ls)", 110, 40, dim(Pal.cyan, 0.7), scale: 5)
        fb.textCentered("\(rs)", 210, 40, dim(Pal.pink, 0.7), scale: 5)
        fb.text(twoPlayer ? "P1" : "YOU", 6, 6, Pal.cyan)
        fb.textRight(twoPlayer ? "P2" : ["CPU EASY", "CPU", "CPU HARD"][difficulty], 314, 6, Pal.pink)
        fb.textCentered("FIRST TO \(target)", 160, 6, Pal.gray)

        let h = Int(paddleH)
        fb.fillBlend(9, Int(ly) - h / 2 - 2, 10, h + 4, Pal.cyan, 0.25); fb.fill(11, Int(ly) - h / 2, 6, h, Pal.cyan); fb.fill(11, Int(ly) - h / 2, 2, h, Pal.white)
        fb.fillBlend(301, Int(ry) - h / 2 - 2, 10, h + 4, Pal.pink, 0.25); fb.fill(303, Int(ry) - h / 2, 6, h, Pal.pink); fb.fill(307, Int(ry) - h / 2, 2, h, Pal.white)

        if state == .playing || state == .serve {
            for (i, t) in trail.enumerated() { fb.fillBlend(Int(t.0) - 2, Int(t.1) - 2, 4, 4, Pal.white, Double(i) / 16) }
            if state == .playing || (timer / 6) % 2 == 0 { fb.fill(Int(bx) - 3, Int(by) - 3, 6, 6, Pal.white) }
        }
        particles.draw(fb)

        switch state {
        case .title:
            fb.fillBlend(50, 70, 220, 130, Pal.black, 0.85)
            fb.textCentered("PADDLE", 160, 80, Pal.cyan, scale: 3, shadow: Pal.darkBlue)
            fb.textCentered("DUEL", 160, 104, Pal.pink, scale: 3, shadow: Pal.purple)
            for (i, label) in ["1 PLAYER VS CPU", "2 PLAYERS"].enumerated() {
                fb.textCentered((menuIndex == i ? "> " : "  ") + label, 160, 140 + i * 14, menuIndex == i ? Pal.white : Pal.gray)
            }
            fb.textCentered("< CPU: \(["EASY", "NORMAL", "HARD"][difficulty]) >", 160, 172, Pal.yellow)
            fb.textCentered("P2 KEYS: I/K  OR 2ND CONTROLLER", 160, 188, Pal.dark)
        case .over:
            let leftWon = ls > rs
            fb.fillBlend(60, 90, 200, 50, Pal.black, 0.85)
            fb.textCentered(twoPlayer ? (leftWon ? "P1 WINS!" : "P2 WINS!") : (leftWon ? "YOU WIN!" : "CPU WINS"), 160, 102, leftWon ? Pal.cyan : Pal.pink, scale: 2)
            fb.textCentered("PRESS START", 160, 124, Pal.white)
        default: break
        }
    }
}
