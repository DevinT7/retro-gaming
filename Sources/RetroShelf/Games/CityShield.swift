import Foundation

/// Missile defense: aim interceptors to protect six cities.
final class CityShield: NativeGame {
    enum State { case title, intro, playing, tally, over }
    struct Missile { var sx, sy, x, y, tx, ty, speed: Double; var split: Bool; var alive = true }
    struct Interceptor { var sx, sy, x, y, tx, ty: Double }
    struct Blast { var x, y: Double; var r: Double; var growing = true; var max: Double }

    static let groundY = 222
    static let cityX = [44, 76, 108, 212, 244, 276]
    static let baseX = [16, 160, 304]

    let ctx: GameContext
    var state: State = .title
    var timer = 0
    var cx = 160.0, cy = 120.0, cursorV = 0.0
    var cities = [Bool](repeating: true, count: 6)
    var ammo = [10, 10, 10]
    var missiles: [Missile] = []
    var interceptors: [Interceptor] = []
    var blasts: [Blast] = []
    var toLaunch = 0, launchTimer = 0
    var wave = 0, score = 0, bonusCities = 0, nextBonus = 10000
    var tallyStep = 0

    init(ctx: GameContext) { self.ctx = ctx }

    func startWave() {
        wave += 1
        ammo = [10, 10, 10]
        toLaunch = 8 + wave * 2
        launchTimer = 60
        missiles = []; interceptors = []; blasts = []
        state = .intro; timer = 0
    }

    func launchMissile(from x: Double? = nil, y: Double = 0) {
        let targets: [Double] = CityShield.cityX.enumerated().filter { cities[$0.offset] }.map { Double($0.element) }
            + CityShield.baseX.enumerated().filter { ammo[$0.offset] > 0 }.map { Double($0.element) }
        let tx = targets.randomElement() ?? 160
        let sx = x ?? Double.random(in: 10...310)
        let speed = 0.28 + Double(wave) * 0.06
        missiles.append(Missile(sx: sx, sy: y, x: sx, y: y, tx: tx, ty: Double(CityShield.groundY), speed: speed,
                                split: wave >= 2 && Int.random(in: 0..<6) == 0))
    }

    func update(_ p1: PadInput, _ p2: PadInput) {
        timer += 1
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed {
                cities = Array(repeating: true, count: 6); score = 0; wave = 0; nextBonus = 10000; bonusCities = 0
                startWave()
            }
            return
        case .intro:
            if timer > 90 { state = .playing }
            return
        case .over:
            if timer > 90 && (p1.startPressed || p1.firePressed) { state = .title }
            return
        case .tally:
            if timer % 12 == 0 {
                tallyStep += 1
                ctx.sfx([.init(.square(0.5), 600 + Double(tallyStep) * 40, nil, 0.05, vol: 0.12)])
            }
            if timer > 12 * 10 {
                let leftAmmo = ammo.reduce(0, +)
                score += leftAmmo * 5 * wave + cities.filter { $0 }.count * 100 * wave
                while score >= nextBonus { nextBonus += 10000; if let i = cities.firstIndex(of: false) { cities[i] = true } else { bonusCities += 1 } }
                startWave()
            }
            return
        case .playing: break
        }

        // Cursor with acceleration
        if p1.dx != 0 || p1.dy != 0 { cursorV = min(5, cursorV + 0.35) } else { cursorV = 1.5 }
        cx = (cx + Double(p1.dx) * cursorV).clamped(4, 316)
        cy = (cy + Double(p1.dy) * cursorV).clamped(16, Double(CityShield.groundY - 20))

        if p1.firePressed || p1.altPressed {
            // Nearest base with ammo
            let order = CityShield.baseX.indices.sorted { abs(Double(CityShield.baseX[$0]) - cx) < abs(Double(CityShield.baseX[$1]) - cx) }
            if let b = order.first(where: { ammo[$0] > 0 }) {
                ammo[b] -= 1
                let bx = Double(CityShield.baseX[b])
                interceptors.append(Interceptor(sx: bx, sy: Double(CityShield.groundY - 10), x: bx, y: Double(CityShield.groundY - 10), tx: cx, ty: cy))
                ctx.sfx([.init(.square(0.25), 300, 1200, 0.12, vol: 0.12)])
            } else {
                ctx.sfx(SFXLib.error)
            }
        }

        if toLaunch > 0 {
            launchTimer -= 1
            if launchTimer <= 0 {
                let burst = min(toLaunch, Int.random(in: 1...min(4, 1 + wave / 2)))
                for _ in 0..<burst { launchMissile() }
                toLaunch -= burst
                launchTimer = max(40, 150 - wave * 10)
            }
        }

        for i in interceptors.indices {
            let it = interceptors[i]
            let dx = it.tx - it.x, dy = it.ty - it.y, d = hypot(dx, dy)
            if d < 5 {
                blasts.append(Blast(x: it.tx, y: it.ty, r: 1, max: 16))
                interceptors[i].x = -999
                ctx.sfx([.init(.noise, 2500, 300, 0.35, vol: 0.2)])
            } else {
                interceptors[i].x += dx / d * 5; interceptors[i].y += dy / d * 5
            }
        }
        interceptors.removeAll { $0.x == -999 }

        for i in blasts.indices {
            if blasts[i].growing { blasts[i].r += 0.6; if blasts[i].r >= blasts[i].max { blasts[i].growing = false } }
            else { blasts[i].r -= 0.35 }
        }
        blasts.removeAll { $0.r <= 0 }

        for i in missiles.indices where missiles[i].alive {
            var m = missiles[i]
            let dx = m.tx - m.x, dy = m.ty - m.y, d = hypot(dx, dy)
            m.x += dx / d * m.speed; m.y += dy / d * m.speed
            if m.split && m.y > 70 && m.y < 72 {
                m.split = false
                for _ in 0..<2 { launchMissile(from: m.x, y: m.y) }
            }
            if blasts.contains(where: { hypot($0.x - m.x, $0.y - m.y) < $0.r }) {
                m.alive = false; score += 25 * wave
                blasts.append(Blast(x: m.x, y: m.y, r: 1, max: 12))
                ctx.sfx([.init(.noise, 1800, 200, 0.25, vol: 0.15)])
            } else if m.y >= Double(CityShield.groundY - 4) {
                m.alive = false
                blasts.append(Blast(x: m.x, y: m.y, r: 1, max: 18))
                if let c = CityShield.cityX.firstIndex(where: { abs(Double($0) - m.x) < 12 }), cities[c] { cities[c] = false }
                if let b = CityShield.baseX.firstIndex(where: { abs(Double($0) - m.x) < 12 }) { ammo[b] = 0 }
                ctx.sfx([.init(.noise, 900, 60, 0.6, vol: 0.3)])
            }
            missiles[i] = m
        }
        missiles.removeAll { !$0.alive && blasts.isEmpty }

        if !cities.contains(true) && blasts.isEmpty {
            if bonusCities > 0 { bonusCities -= 1; cities[Int.random(in: 0..<6)] = true }
            else { state = .over; timer = 0; ctx.highScore = score; ctx.sfx([.init(.square(0.5), 300, 50, 1.2, vol: 0.2)]) }
        } else if toLaunch == 0 && !missiles.contains(where: \.alive) && blasts.isEmpty && interceptors.isEmpty {
            state = .tally; timer = 0; tallyStep = 0
        }
    }

    func draw(_ fb: Framebuffer) {
        let skyTop = [C(0x0B0B1A), C(0x1B0B2A), C(0x0B1A2A), C(0x2A0B12)][wave % 4]
        fb.gradient(0, 0, 320, CityShield.groundY, skyTop, C(0x262B55))
        for k in 0..<50 { fb.set((k * 97) % 320, (k * 61) % 150, k % 5 == 0 ? Pal.white : Pal.dark) }
        // Ground with hills for the bases
        fb.fill(0, CityShield.groundY, 320, 18, C(0xB86F50))
        fb.fill(0, CityShield.groundY, 320, 2, C(0xF77622))
        for (i, bx) in CityShield.baseX.enumerated() {
            for k in 0..<12 { fb.fill(bx - 14 + k, CityShield.groundY - k / 2, 28 - k * 2 + k, k / 2 + 1, C(0xB86F50)) }
            for a in 0..<ammo[i] {
                let row = a < 4 ? 0 : (a < 7 ? 1 : (a < 9 ? 2 : 3))
                let col = [0, 1, 2, 3, 0, 1, 2, 0, 1, 0][a]
                let w = [4, 3, 2, 1][row]
                fb.fill(bx - w * 3 + col * 6 + 1, CityShield.groundY + 3 + row * 4, 2, 3, Pal.cyan)
            }
        }
        for (i, x) in CityShield.cityX.enumerated() {
            if cities[i] {
                for (k, h) in [6, 10, 8, 12, 7].enumerated() {
                    let c = [Pal.blue, Pal.cyan, Pal.lime, Pal.yellow, Pal.pink][(i + k) % 5]
                    fb.fill(x - 10 + k * 4, CityShield.groundY - h, 4, h, c)
                    if h > 7 { fb.set(x - 9 + k * 4, CityShield.groundY - h + 2, Pal.white) }
                }
            } else {
                fb.fill(x - 10, CityShield.groundY - 3, 20, 3, C(0x3A4466))
                fb.set(x - 4, CityShield.groundY - 5, C(0x3A4466)); fb.set(x + 3, CityShield.groundY - 4, C(0x3A4466))
            }
        }
        for m in missiles where m.alive {
            fb.line(Int(m.sx), Int(m.sy), Int(m.x), Int(m.y), C(0xE43B44))
            fb.fill(Int(m.x) - 1, Int(m.y) - 1, 2, 2, timer % 4 < 2 ? Pal.white : Pal.yellow)
        }
        for it in interceptors {
            fb.line(Int(it.sx), Int(it.sy), Int(it.x), Int(it.y), Pal.cyan)
            fb.set(Int(it.tx) - 2, Int(it.ty) - 2, Pal.white); fb.set(Int(it.tx) + 2, Int(it.ty) + 2, Pal.white)
            fb.set(Int(it.tx) - 2, Int(it.ty) + 2, Pal.white); fb.set(Int(it.tx) + 2, Int(it.ty) - 2, Pal.white)
        }
        for b in blasts {
            let c = [Pal.white, Pal.yellow, Pal.orange, Pal.pink, Pal.cyan][(timer / 2 + Int(b.x)) % 5]
            fb.circle(Int(b.x), Int(b.y), Int(b.r), c)
        }
        if state == .playing {
            let x = Int(cx), y = Int(cy)
            fb.fill(x - 6, y, 4, 1, Pal.white); fb.fill(x + 3, y, 4, 1, Pal.white)
            fb.fill(x, y - 6, 1, 4, Pal.white); fb.fill(x, y + 3, 1, 4, Pal.white)
        }
        fb.text("SCORE \(score)", 6, 4, Pal.white)
        fb.textCentered("WAVE \(wave)", 160, 4, Pal.yellow)
        fb.textRight("HI \(max(score, ctx.highScore))", 314, 4, Pal.gray)
        switch state {
        case .title:
            fb.textCentered("CITY", 160, 60, Pal.cyan, scale: 4, shadow: Pal.darkBlue)
            fb.textCentered("SHIELD", 160, 94, Pal.yellow, scale: 3, shadow: C(0x743F39))
            if (timer / 30) % 2 == 0 { fb.textCentered("PRESS START", 160, 140, Pal.white) }
            fb.textCentered("AIM AND FIRE BEFORE THEY LAND", 160, 158, Pal.light)
        case .intro:
            fb.textCentered("DEFEND THE CITIES!", 160, 100, Pal.white, scale: 2, shadow: Pal.black)
            fb.textCentered("WAVE \(wave)   x\(wave) POINTS", 160, 124, Pal.yellow)
        case .tally:
            fb.textCentered("WAVE \(wave) CLEAR", 160, 90, Pal.lime, scale: 2, shadow: Pal.black)
            fb.textCentered("AMMO BONUS \(ammo.reduce(0, +) * 5 * wave)", 160, 116, Pal.cyan)
            fb.textCentered("CITY BONUS \(cities.filter { $0 }.count * 100 * wave)", 160, 128, Pal.yellow)
        case .over:
            fb.textCentered("THE END", 160, 100, Pal.red, scale: 3, shadow: Pal.black)
            fb.textCentered("SCORE \(score)", 160, 130, Pal.white)
        default: break
        }
    }
}
