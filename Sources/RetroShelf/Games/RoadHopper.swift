import Foundation

/// Lane-crossing action: hop over roads and a river to fill the nests.
final class RoadHopper: NativeGame {
    enum State { case title, playing, dying, levelUp, over }
    struct Mover { var x: Double; let w: Int; let kind: Int; var sink = 0 }  // kind: 0 car,1 truck,2 log,3 lily pad
    struct Lane { let y: Int; let speed: Double; var items: [Mover]; let river: Bool }

    let ctx: GameContext
    var state: State = .title
    var timer = 0
    var lanes: [Lane] = []
    var gx = 9, gy = 14            // grid position (16px tiles, 20x15)
    var hop = 0, hopDir = (0, 0), ride = 0.0
    var nests = [Bool](repeating: false, count: 5)
    var lives = 3, score = 0, level = 1, maxRow = 14, clock = 0
    var facing = 0
    var particles = Particles()
    static let nestX = [1, 5, 9, 13, 17]

    init(ctx: GameContext) {
        self.ctx = ctx
        buildLanes()
    }

    func buildLanes() {
        let s = 1 + Double(level - 1) * 0.18
        func row(_ y: Int, _ speed: Double, _ kind: Int, _ w: Int, _ gap: Int, river: Bool) -> Lane {
            var items: [Mover] = []
            var x = Double.random(in: 0...40)
            while x < 360 { items.append(Mover(x: x, w: w, kind: kind)); x += Double(w + gap) + Double.random(in: 0...30) }
            return Lane(y: y, speed: speed * s, items: items, river: river)
        }
        lanes = [
            row(13, -0.8, 0, 16, 60, river: false), row(12, 1.1, 0, 16, 70, river: false), row(11, -0.6, 1, 32, 90, river: false),
            row(10, 1.6, 0, 16, 110, river: false), row(9, -1.0, 1, 40, 100, river: false),
            row(7, 0.7, 2, 64, 60, river: true), row(6, -0.9, 3, 48, 50, river: true), row(5, 1.2, 2, 96, 70, river: true),
            row(4, 0.6, 2, 48, 50, river: true), row(3, -1.1, 3, 32, 50, river: true),
        ]
    }

    func respawn() { gx = 9; gy = 14; hop = 0; maxRow = 14; clock = 60 * 40; facing = 0; px = 0 }

    func update(_ p1: PadInput, _ p2: PadInput) {
        timer += 1
        particles.update()
        for i in lanes.indices {
            for j in lanes[i].items.indices {
                var x = lanes[i].items[j].x + lanes[i].speed
                let w = Double(lanes[i].items[j].w)
                if x > 340 { x -= 360 + w } else if x < -w - 20 { x += 360 + w }
                lanes[i].items[j].x = x
                if lanes[i].items[j].kind == 3 { lanes[i].items[j].sink = (timer + j * 97) % 360 }
            }
        }
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed { score = 0; lives = 3; level = 1; nests = Array(repeating: false, count: 5); buildLanes(); respawn(); state = .playing }
            return
        case .over:
            if timer > 60 && (p1.startPressed || p1.firePressed) { state = .title }
            return
        case .dying:
            if timer > 70 {
                lives -= 1
                if lives <= 0 { state = .over; timer = 0; ctx.highScore = score } else { respawn(); state = .playing }
            }
            return
        case .levelUp:
            if timer > 120 { level += 1; nests = Array(repeating: false, count: 5); buildLanes(); respawn(); state = .playing }
            return
        case .playing: break
        }

        clock -= 1
        if clock <= 0 { die(); return }

        if hop > 0 {
            hop -= 1
            if hop == 0 { gx += hopDir.0; gy += hopDir.1; landed() }
        } else {
            var d = (0, 0)
            if p1.p(.up) { d = (0, -1); facing = 0 } else if p1.p(.down) { d = (0, 1); facing = 2 }
            else if p1.p(.left) { d = (-1, 0); facing = 3 } else if p1.p(.right) { d = (1, 0); facing = 1 }
            if d != (0, 0) {
                let nx = gx + d.0, ny = gy + d.1
                if nx >= 0 && nx < 20 && ny >= 2 && ny <= 14 {
                    hopDir = d; hop = 6
                    ctx.sfx([.init(.square(0.5), 400, 600, 0.04, vol: 0.1)])
                }
            }
        }
        // Riding logs
        if let lane = lanes.first(where: { $0.y == gy && $0.river }), hop == 0 {
            ride += lane.speed
            let whole = ride.rounded(.towardZero)
            if abs(whole) >= 1 { ride -= whole }
            px += lane.speed
        }
        checkHazards()
    }

    /// Fractional horizontal offset while riding a log (in pixels).
    var px = 0.0

    var pixelX: Double { Double(gx * 16) + px + (hop > 0 ? Double(hopDir.0 * (6 - hop) * 16) / 6 : 0) }
    var pixelY: Double { Double(gy * 16) + (hop > 0 ? Double(hopDir.1 * (6 - hop) * 16) / 6 : 0) }

    func landed() {
        // Snap riding offset into the grid.
        let total = Double(gx * 16) + px
        gx = Int((total / 16).rounded()); px = total - Double(gx * 16)
        if gy < maxRow { score += 10; maxRow = gy }
        if gy == 2 {
            if let n = RoadHopper.nestX.firstIndex(where: { abs($0 - gx) <= 1 }), !nests[n] {
                nests[n] = true
                score += 50 + clock / 30
                ctx.sfx([.init(.square(0.5), 784, nil, 0.08), .init(.square(0.5), 1046, nil, 0.08), .init(.square(0.5), 1318, nil, 0.2)])
                particles.burst(Double(RoadHopper.nestX[n] * 16 + 8), 40, count: 20, colors: [Pal.yellow, Pal.white], speed: 2, life: 30)
                if nests.allSatisfy({ $0 }) { score += 1000; state = .levelUp; timer = 0 } else { respawn() }
            } else { die() }
        }
    }

    func checkHazards() {
        guard hop == 0 || hop > 3 else { return }
        let x = pixelX + 8
        if x < -4 || x > 324 { die(); return }
        let row = hop > 3 ? gy : gy
        guard let lane = lanes.first(where: { $0.y == row }) else { px = 0; return }
        let onItem = lane.items.contains { it in x > it.x + 2 && x < it.x + Double(it.w) - 2 && !(it.kind == 3 && it.sink > 300) }
        if lane.river { if !onItem && hop == 0 { die() } }
        else if lane.items.contains(where: { it in x + 6 > it.x && x - 6 < it.x + Double(it.w) }) { die() }
    }

    func die() {
        guard state == .playing else { return }
        state = .dying; timer = 0
        let river = lanes.first(where: { $0.y == gy })?.river ?? false
        particles.burst(pixelX + 8, pixelY + 8, count: 25, colors: river ? [Pal.cyan, Pal.white, Pal.blue] : [Pal.yellow, Pal.white, Pal.orange], speed: 2, life: 40)
        ctx.sfx(river ? [.init(.noise, 3000, 400, 0.4, vol: 0.25)] : [.init(.square(0.5), 600, 80, 0.4, vol: 0.2)])
        px = 0
    }

    func draw(_ fb: Framebuffer) {
        // Background rows
        fb.fill(0, 0, 320, 32, C(0x1B1F3B))
        fb.fill(0, 32, 320, 16, C(0x3E8948))
        for (i, nx) in RoadHopper.nestX.enumerated() {
            fb.fill(nx * 16 - 6, 32, 28, 16, C(0x1A3D2A))
            fb.fill(nx * 16 - 4, 40, 24, 6, C(0x743F39)); fb.fill(nx * 16 - 2, 38, 20, 3, C(0xB86F50))
            if nests[i] { drawChick(fb, nx * 16, 30, facing: 2, happy: true) }
        }
        fb.gradient(0, 48, 320, 80, C(0x124E89), C(0x0099DB))
        for k in 0..<20 { fb.fill((k * 47 + timer / 2) % 340 - 10, 52 + (k * 29) % 72, 6, 1, C(0x5FCDE4)) }
        fb.fill(0, 128, 320, 16, C(0x5AB552)); for x in stride(from: 0, to: 320, by: 6) { fb.set(x + (x / 6) % 3, 130, C(0x8FD3A5)) }
        fb.fill(0, 144, 320, 80, C(0x262B44))
        for y in [160, 176, 192, 208] { for x in stride(from: 0, to: 320, by: 24) { fb.fill(x + 4, y - 1, 12, 2, C(0x8B9BB4)) } }
        fb.fill(0, 144, 320, 2, C(0xC0CBDC)); fb.fill(0, 222, 320, 2, C(0xC0CBDC))
        fb.fill(0, 224, 320, 16, C(0x5AB552))

        for lane in lanes {
            let y = lane.y * 16
            for it in lane.items {
                let x = Int(it.x)
                switch it.kind {
                case 0:
                    let c = [Pal.red, Pal.yellow, Pal.pink, Pal.cyan][(lane.y + x / 50) % 4]
                    fb.fill(x + 1, y + 3, 14, 10, c); fb.fill(x + 4, y + 4, 8, 8, dim(c, 0.6))
                    fb.fill(x + 5, y + 5, 6, 6, C(0x5FCDE4))
                    for (wx, wy) in [(0, 2), (12, 2), (0, 12), (12, 12)] { fb.fill(x + wx, y + wy, 4, 2, Pal.black) }
                    fb.set(lane.speed > 0 ? x + 15 : x, y + 5, Pal.yellow); fb.set(lane.speed > 0 ? x + 15 : x, y + 10, Pal.yellow)
                case 1:
                    fb.fill(x, y + 2, it.w, 12, Pal.light); fb.fill(x, y + 2, it.w, 1, Pal.white)
                    let cab = lane.speed > 0 ? x + it.w - 10 : x
                    fb.fill(cab, y + 3, 10, 10, Pal.blue); fb.fill(cab + 2, y + 5, 6, 4, C(0x5FCDE4))
                    for wx in stride(from: 2, to: it.w - 2, by: 12) { fb.fill(x + wx, y + 13, 5, 2, Pal.black); fb.fill(x + wx, y + 1, 5, 2, Pal.black) }
                case 2:
                    fb.fill(x, y + 2, it.w, 12, C(0x743F39)); fb.fill(x, y + 3, it.w, 3, C(0xB86F50))
                    for k in stride(from: 6, to: it.w - 4, by: 14) { fb.fill(x + k, y + 8, 6, 1, C(0x3A2020)) }
                    fb.fill(x, y + 2, 3, 12, C(0xEAD4AA)); fb.fill(x + it.w - 3, y + 2, 3, 12, C(0xEAD4AA))
                default:
                    let sunk = it.sink > 300
                    let warn = it.sink > 250
                    for k in stride(from: 0, to: it.w, by: 16) where !sunk {
                        fb.circle(x + k + 8, y + 8, 6, warn && (timer / 4) % 2 == 0 ? C(0x3E8948) : Pal.lime)
                        fb.fill(x + k + 8, y + 2, 1, 6, C(0x3E8948))
                    }
                    if sunk { for k in stride(from: 0, to: it.w, by: 16) { fb.circle(x + k + 8, y + 8, 6, C(0x5FCDE4), filled: false) } }
                }
            }
        }

        if state == .playing || state == .levelUp || (state == .dying && timer < 10) {
            let jump = hop > 0 ? Int(sin(Double(6 - hop) / 6 * .pi) * 5) : 0
            drawChick(fb, Int(pixelX), Int(pixelY) - jump, facing: facing, happy: false)
        }
        particles.draw(fb)

        fb.text("SCORE \(score)", 6, 4, Pal.white)
        fb.text("HI \(max(score, ctx.highScore))", 6, 16, Pal.gray)
        fb.textCentered("LEVEL \(level)", 160, 4, Pal.yellow)
        for i in 0..<max(0, lives - 1) { drawChick(fb, 250 + i * 16, 0, facing: 2, happy: true, small: true) }
        if state == .playing || state == .dying {
            let w = max(0, clock) * 100 / (60 * 40)
            fb.text("TIME", 160 - 50, 18, Pal.gray)
            fb.fill(140, 19, 100, 5, C(0x3A4466)); fb.fill(140, 19, w, 5, w < 25 ? Pal.red : Pal.lime)
        }
        switch state {
        case .title:
            fb.fillBlend(30, 70, 260, 110, Pal.black, 0.75)
            fb.textCentered("ROAD", 160, 82, Pal.yellow, scale: 3, shadow: C(0x743F39))
            fb.textCentered("HOPPER", 160, 108, Pal.lime, scale: 3, shadow: Pal.green)
            if (timer / 30) % 2 == 0 { fb.textCentered("PRESS START", 160, 145, Pal.white) }
            fb.textCentered("GET PEEP TO ALL 5 NESTS", 160, 162, Pal.light)
        case .levelUp: fb.textCentered("ALL NESTS FULL!", 160, 132, Pal.yellow, scale: 2, shadow: Pal.black)
        case .over: fb.textCentered("GAME OVER", 160, 132, Pal.red, scale: 2, shadow: Pal.black)
        default: break
        }
    }

    func drawChick(_ fb: Framebuffer, _ x: Int, _ y: Int, facing: Int, happy: Bool, small: Bool = false) {
        if small {
            fb.fill(x + 3, y + 3, 8, 7, Pal.yellow); fb.set(x + 5, y + 5, Pal.black); fb.set(x + 9, y + 5, Pal.black); fb.fill(x + 6, y + 7, 2, 1, Pal.orange)
            return
        }
        fb.fill(x + 3, y + 4, 10, 10, Pal.yellow)
        fb.fill(x + 4, y + 3, 8, 1, Pal.yellow)
        fb.fill(x + 5, y + 1, 2, 2, Pal.orange)
        fb.fill(x + 3, y + 13, 10, 1, C(0xF2B632))
        let (ex, ey): (Int, Int) = [(0, -1), (1, 0), (0, 1), (-1, 0)][facing]
        fb.set(x + 6 + ex, y + 6 + ey, Pal.black); fb.set(x + 10 + ex, y + 6 + ey, Pal.black)
        fb.fill(x + 7 + ex * 2, y + 9 + ey, 3, 2, Pal.orange)
        fb.fill(x + 1, y + 8, 2, 3, happy ? Pal.yellow : C(0xF2B632)); fb.fill(x + 13, y + 8, 2, 3, happy ? Pal.yellow : C(0xF2B632))
        fb.fill(x + 5, y + 14, 2, 2, Pal.orange); fb.fill(x + 9, y + 14, 2, 2, Pal.orange)
    }
}
