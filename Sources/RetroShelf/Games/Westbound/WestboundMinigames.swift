import Foundation

/// The hunting ground texture is built once per terrain/season and then copied each frame.
private final class HuntGroundCache {
    var key = ""
    var px: [UInt32] = []
}

/// Hunting and river-rafting action segments for Westbound.
///
/// Positions and collisions stay in logical (320x240) pixels; the art is drawn on the fine
/// (640x480) grid. The mouse aims and shoots while hunting, and steers the raft.
extension Westbound {

    private static let huntGroundCache = HuntGroundCache()

    @inline(__always) static func hash(_ a: Int) -> Int {
        var x = UInt64(bitPattern: Int64(a)) &* 0x9E37_79B9_7F4A_7C15
        x ^= x >> 29; x &*= 0xBF58_476D_1CE4_E5B9; x ^= x >> 32
        return Int(x & 0x7FFF_FFFF)
    }

    // MARK: Fine-pixel shape helpers

    func fellipse(_ fb: WCanvas, _ cx: Int, _ cy: Int, _ rx: Int, _ ry: Int, _ c: UInt32) {
        guard rx > 0, ry > 0 else { return }
        for dy in -ry...ry {
            let f = Double(dy) / Double(ry)
            let span = Int((Double(rx) * (1 - f * f).squareRoot()).rounded())
            fb.ffill(cx - span, cy + dy, span * 2 + 1, 1, c)
        }
    }

    func fellipseBlend(_ fb: WCanvas, _ cx: Int, _ cy: Int, _ rx: Int, _ ry: Int, _ c: UInt32, _ a: Double) {
        guard rx > 0, ry > 0 else { return }
        for dy in -ry...ry {
            let f = Double(dy) / Double(ry)
            let span = Int((Double(rx) * (1 - f * f).squareRoot()).rounded())
            fb.ffillBlend(cx - span, cy + dy, span * 2 + 1, 1, c, a)
        }
    }

    func thickLine(_ fb: WCanvas, _ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ w: Int, _ c: UInt32) {
        for o in 0..<max(1, w) {
            let d = o - w / 2
            if abs(x1 - x0) > abs(y1 - y0) { fb.fline(x0, y0 + d, x1, y1 + d, c) } else { fb.fline(x0 + d, y0, x1 + d, y1, c) }
        }
    }

    /// A two-segment leg. Angles are from vertical, positive toward the facing direction `s`.
    func animalLeg(_ fb: WCanvas, _ hx: Int, _ hy: Int, _ len: Int, _ theta: Double, _ amp: Double, _ s: Int, _ w: Int, _ c: UInt32, _ hoof: UInt32) {
        let swing = sin(theta) * amp
        let lift = max(0, cos(theta))
        let half = Double(len) / 2
        let kx = hx + Int((sin(swing) * half * Double(s)).rounded())
        let ky = hy + Int((cos(swing) * half).rounded())
        let a2 = swing - lift * 0.9
        let fx = kx + Int((sin(a2) * half * Double(s)).rounded())
        let fy = ky + Int((cos(a2) * half).rounded())
        thickLine(fb, hx, hy, kx, ky, w, c)
        thickLine(fb, kx, ky, fx, fy, max(1, w - (w > 2 ? 1 : 0)), c)
        fb.ffill(fx - w / 2, fy, w, 2, hoof)
    }

    // MARK: Hunting

    /// Terrain style for the hunting ground: 0 prairie, 1 desert, 2 foothills, 3 forest; snow on top in winter.
    var huntTerrain: Int { [0, 1, 2, 3, 3][region] }

    func startHunt() {
        hx = 160; hy = 130; hfx = 0; hfy = -1
        aimX = 0; aimY = -1; mouseAim = false
        animals = []; shots = []; floats = []
        huntTimer = 0; huntMeat = 0; shotCooldown = 0; huntSpawn = 30
        trees = []
        let terrain = huntTerrain
        var tries = 0
        let count = terrain == 3 ? 15 : 11
        while trees.count < count && tries < 400 {
            tries += 1
            let x = Int.random(in: 16...304), y = Int.random(in: 36...218)
            if abs(x - 160) < 36 && abs(y - 130) < 36 { continue }
            if trees.contains(where: { abs($0.x - x) < 24 && abs($0.y - y) < 24 }) { continue }
            let rock = trees.count >= count - 4
            let kind: Int
            if rock { kind = 1 } else {
                switch terrain {
                case 1: kind = 3
                case 3: kind = 2
                case 2: kind = Bool.random() ? 0 : 2
                default: kind = 0
                }
            }
            trees.append((x: x, y: y, r: kind == 1 ? 6 : kind == 3 ? 5 : 8, kind: kind))
        }
        spawnAnimal(); spawnAnimal()
        note("Went hunting.")
        go(.hunt)
    }

    func blocked(_ x: Double, _ y: Double) -> Bool {
        trees.contains { tr in
            let dx = x - Double(tr.x), dy = y - Double(tr.y), r = Double(tr.r + 4)
            return dx * dx + dy * dy < r * r
        }
    }

    func spawnAnimal() {
        var pool = [0, 0, 1, 1, 2, 2]
        if region <= 1 { pool += [4, 4, 2] }
        if region >= 2 { pool += [3, 3] }
        let k = pool.randomElement()!
        let sp = Self.animalSpec[k]
        let fromLeft = Bool.random()
        let speed = sp.speed * Double.random(in: 0.85...1.2)
        animals.append(Animal(x: fromLeft ? -20 : 340, y: Double.random(in: 40...214), vx: fromLeft ? speed : -speed, vy: 0,
                              kind: k, hp: sp.hp, turn: Int.random(in: 20...60)))
    }

    var dustColors: [UInt32] {
        if snowCover { return [C(0xFFFFFF), C(0xDCE4EE)] }
        switch huntTerrain {
        case 1: return [C(0xE8D4A0), C(0xC8AE78)]
        case 3: return [C(0x7A6A48), C(0x5A4A30)]
        default: return [C(0xC8B890), C(0xA8987A)]
        }
    }

    func updateHunt(_ p1: PadInput) {
        huntTimer += 1
        shotCooldown = max(0, shotCooldown - 1)
        let ptr = ctx.pointer
        let px = ptr.x / 2, py = ptr.y / 2

        // The mouse takes over aiming when it moves; an arrow press hands aim back to the keys.
        if ptr.inside && ptr.moved { mouseAim = true }
        if p1.p(.left) || p1.p(.right) || p1.p(.up) || p1.p(.down) { mouseAim = false }

        let dx = p1.dx, dy = p1.dy
        if dx != 0 || dy != 0 {
            let k = (dx != 0 && dy != 0) ? 0.7071 : 1.0
            let nx = (hx + Double(dx) * 1.4 * k).clamped(6, 314)
            let ny = (hy + Double(dy) * 1.4 * k).clamped(30, 222)
            if !blocked(nx, ny) { hx = nx; hy = ny }
            else if !blocked(nx, hy) { hx = nx }
            else if !blocked(hx, ny) { hy = ny }
            if !mouseAim { aimX = Double(dx) * k; aimY = Double(dy) * k }
            if huntTimer % 10 == 0 { particles.burst(hx, hy + 6, count: 2, colors: dustColors, speed: 0.5, life: 16) }
        }
        if mouseAim {
            let ax = px - hx, ay = py - (hy - 4)
            let len = (ax * ax + ay * ay).squareRoot()
            if len > 3 { aimX = ax / len; aimY = ay / len }
        }
        hfx = aimX > 0.38 ? 1 : aimX < -0.38 ? -1 : 0
        hfy = aimY > 0.38 ? 1 : aimY < -0.38 ? -1 : 0
        if hfx == 0 && hfy == 0 { hfy = -1 }

        let fire = p1.p(.a) || p1.p(.b) || (ptr.leftPressed && ptr.inside)
        if fire && shotCooldown == 0 {
            if inv[G.ammo] > 0 {
                inv[G.ammo] -= 1
                shotCooldown = 14
                let vx = aimX * 5, vy = aimY * 5
                let mx = hx + aimX * 10, my = hy - 4 + aimY * 10
                shots.append(Shot(x: mx, y: my, vx: vx, vy: vy))
                particles.burst(mx + aimX * 2, my + aimY * 2, count: 5, colors: [C(0xD8D8D8), C(0xFFFFFF), C(0xB8B8B8)], speed: 0.6, life: 16)
                ctx.sfx(Self.sGun)
            } else { ctx.sfx(SFXLib.error) }
        }

        huntSpawn -= 1
        if huntSpawn <= 0 && animals.filter({ !$0.dead }).count < 6 {
            spawnAnimal(); huntSpawn = Int.random(in: 50...110)
        }

        for i in animals.indices where !animals[i].dead {
            let sp = Self.animalSpec[animals[i].kind]
            animals[i].turn -= 1
            if animals[i].turn <= 0 {
                animals[i].vy = Double.random(in: -0.5...0.5) * sp.speed
                animals[i].turn = Int.random(in: 30...90)
            }
            let ddx = animals[i].x - hx, ddy = animals[i].y - hy
            let boost = ddx * ddx + ddy * ddy < 2500 ? 1.6 : 1.0
            let nx = animals[i].x + animals[i].vx * boost
            let ny = animals[i].y + animals[i].vy * boost
            if trees.contains(where: { abs(Double($0.x) - nx) < Double($0.r + 4) && abs(Double($0.y) - ny) < Double($0.r + 4) }) {
                animals[i].vy = animals[i].vy == 0 ? (Bool.random() ? 0.8 : -0.8) : -animals[i].vy
                animals[i].x = nx
            } else {
                animals[i].x = nx; animals[i].y = ny
            }
            if animals[i].y < 34 || animals[i].y > 220 {
                animals[i].vy = -animals[i].vy
                animals[i].y = animals[i].y.clamped(34, 220)
            }
            if animals[i].kind >= 2 && (huntTimer + i * 5) % 12 == 0 {
                particles.burst(animals[i].x - animals[i].vx * 4, animals[i].y + Double(sp.h) / 2, count: 1,
                                colors: dustColors, speed: 0.4, life: 18)
            }
        }
        animals.removeAll { !$0.dead && ($0.x < -40 || $0.x > 360) }

        var keep: [Shot] = []
        for var s in shots {
            s.x += s.vx; s.y += s.vy
            if s.x < -4 || s.x > 324 || s.y < 16 || s.y > 228 { continue }
            if trees.contains(where: { tr in
                let ex = s.x - Double(tr.x), ey = s.y - Double(tr.y)
                return ex * ex + ey * ey < Double(tr.r * tr.r)
            }) {
                particles.burst(s.x, s.y, count: 5, colors: [C(0x8A5A34), C(0xC9A877)], speed: 1, life: 12)
                continue
            }
            var hit = false
            for i in animals.indices where !animals[i].dead {
                let sp = Self.animalSpec[animals[i].kind]
                if abs(s.x - animals[i].x) < Double(sp.w) / 2 + 1.5 && abs(s.y - animals[i].y) < Double(sp.h) / 2 + 1.5 {
                    hit = true
                    animals[i].hp -= 1
                    if animals[i].hp <= 0 {
                        animals[i].dead = true
                        huntMeat += sp.meat
                        floats.append((x: animals[i].x, y: animals[i].y - 10, text: "+\(sp.meat) lbs", life: 60))
                        ctx.sfx(Self.sHit)
                    } else {
                        animals[i].vx *= 1.4
                        ctx.sfx([T(.square(0.5), 500, 300, 0.05, vol: 0.1)])
                    }
                    particles.burst(s.x, s.y, count: 8, colors: dustColors + [C(0xEAD4AA)], speed: 1.2, life: 16)
                    break
                }
            }
            if !hit { keep.append(s) }
        }
        shots = keep

        if inv[G.ammo] == 0 && shots.isEmpty && huntTimer < Self.huntLength - 90 { huntTimer = Self.huntLength - 90 }
        if p1.startPressed || ptr.rightPressed || huntTimer >= Self.huntLength { endHunt() }
    }

    func endHunt() {
        let carry = min(200, 50 * aliveCount)
        let got = min(huntMeat, carry)
        addGood(G.food, got)
        if huntMeat == 0 { say("You were unable to shoot any game.", .bison) }
        else if huntMeat > carry { say("You shot \(huntMeat) lbs of meat, but your party could only carry \(carry) lbs back to the wagon.", .food) }
        else { say("You shot \(huntMeat) lbs of meat and carried it back to the wagon.", .food) }
        passDay(moving: false, resting: false, events: false)
        proceed { [unowned self] in self.go(.stopMenu); self.sel = self.stopSel }
    }

    // MARK: Hunting ground

    private static func groundPixels(terrain: Int, snow: Bool, autumn: Bool) -> [UInt32] {
        let g = Framebuffer(width: 640, height: 480)
        var rng = SeededRNG(UInt64(terrain * 7 + (snow ? 3 : 0) + (autumn ? 11 : 0) + 1))
        func r(_ a: Int, _ b: Int) -> Int { Int.random(in: a...b, using: &rng) }
        var base: UInt32, dark: UInt32, light: UInt32
        switch terrain {
        case 1: (base, dark, light) = (C(0xD8BC7A), C(0xB89A5A), C(0xEAD49C))
        case 2: (base, dark, light) = (C(0x8FA35B), C(0x6B7F45), C(0xAABD74))
        case 3: (base, dark, light) = (C(0x4E7A44), C(0x355A30), C(0x6A9458))
        default: (base, dark, light) = (C(0x6DBF4F), C(0x4E9A3E), C(0x8CD46A))
        }
        if autumn && terrain != 1 {
            base = mix(base, C(0xC8A050), 0.35); dark = mix(dark, C(0x9A6A30), 0.35); light = mix(light, C(0xE0B860), 0.35)
        }
        let grassDark = dark
        if snow { base = C(0xE8EEF4); dark = C(0xC4CEDA); light = C(0xFFFFFF) }
        g.clear(base)

        // Soft dithered patches of lighter and darker ground.
        for _ in 0..<70 {
            let cx = r(0, 639), cy = r(0, 479), rad = r(10, 34)
            let c = mix(base, r(0, 1) == 0 ? dark : light, 0.55)
            let rr = rad * rad
            for y in max(0, cy - rad)...min(479, cy + rad) {
                for x in max(0, cx - rad)...min(639, cx + rad) {
                    let d = (x - cx) * (x - cx) + (y - cy) * (y - cy)
                    if d < rr && ((x + y) & 1) == 0 && (d < rr / 3 || ((x ^ y) & 2) == 0) { g.set(x, y, c) }
                }
            }
        }

        if snow {
            // Drifts: soft blue shadows on the downhill side of each mound.
            for _ in 0..<45 {
                let cx = r(0, 639), cy = r(0, 479), rx = r(18, 42), ry = r(4, 8)
                for dy in 0...ry {
                    let f = Double(dy) / Double(ry)
                    let span = Int(Double(rx) * (1 - f * f).squareRoot())
                    g.fillBlend(cx - span, cy + dy, span * 2, 1, C(0xA8B8CC), 0.45 * (1 - f * 0.5))
                }
                g.fill(cx - rx / 2, cy - 1, rx, 1, C(0xFFFFFF))
            }
            for _ in 0..<240 { g.set(r(0, 639), r(0, 479), C(0xFFFFFF)) }
            for _ in 0..<180 {
                let x = r(0, 639), y = r(0, 479), h = r(2, 4)
                let c = mix(grassDark, C(0x6A6A5A), 0.4)
                g.line(x, y, x - 1, y - h, c); g.line(x + 2, y, x + 3, y - h, c)
            }
            return g.pixels
        }

        switch terrain {
        case 1:
            let crack = mix(dark, C(0x5A4428), 0.4)
            for _ in 0..<45 {
                var x = r(0, 639), y = r(0, 479)
                for _ in 0..<r(4, 9) {
                    let nx = x + r(-7, 7), ny = y + r(-6, 6)
                    g.line(x, y, nx, ny, crack)
                    if r(0, 3) == 0 { g.line(nx, ny, nx + r(-5, 5), ny + r(-5, 5), crack) }
                    x = nx; y = ny
                }
            }
            let pebbles = [C(0xA09080), C(0x8A7A68), C(0xC0B090), C(0x9A8470)]
            for _ in 0..<170 {
                let x = r(0, 639), y = r(0, 479), c = pebbles[r(0, 3)]
                g.fill(x, y, 2 + r(0, 1), 2, c)
                g.set(x, y, mix(c, C(0xFFFFFF), 0.5))
                g.set(x + 1, y + 2, mix(c, C(0x000000), 0.5))
            }
            for _ in 0..<25 {
                let x = r(0, 639), y = r(0, 479)
                for k in 0..<5 { g.line(x, y, x - 4 + k * 2, y - r(3, 6), C(0x9A8050)) }
            }
        case 3:
            let needles = [C(0x5A4A30), C(0x3A5030), C(0x6A5A38), C(0x2E4628)]
            for _ in 0..<1600 {
                let x = r(0, 639), y = r(0, 479), c = needles[r(0, 3)]
                switch r(0, 3) {
                case 0: g.line(x, y, x + 2, y + 1, c)
                case 1: g.line(x, y, x + 1, y + 2, c)
                case 2: g.line(x, y, x + 2, y - 1, c)
                default: g.line(x, y, x - 1, y + 2, c)
                }
            }
            for _ in 0..<50 {
                let x = r(0, 639), y = r(0, 479), l = r(6, 12)
                g.line(x, y, x + l, y + r(-2, 2), C(0x6A4A30))
                g.line(x + l / 2, y, x + l / 2 + 3, y - 3, C(0x6A4A30))
            }
            for _ in 0..<10 {
                let x = r(0, 639), y = r(0, 479)
                g.fill(x, y, 2, 3, C(0xE8DCC8)); g.fill(x - 1, y - 2, 4, 2, C(0xC83A3A)); g.set(x, y - 2, C(0xFFFFFF))
            }
        default:
            let tufts = terrain == 0 ? 700 : 420
            for _ in 0..<tufts {
                let x = r(0, 639), y = r(0, 479), h = r(3, 6)
                g.line(x, y, x - 1, y - h, dark); g.line(x + 1, y, x + 1, y - h - 1, dark); g.line(x + 2, y, x + 3, y - h + 1, dark)
                g.set(x + 1, y - h - 1, light)
            }
            if terrain == 2 {
                for _ in 0..<40 {
                    let x = r(0, 639), y = r(0, 479)
                    g.circle(x, y, 3, C(0x8A9A78)); g.set(x - 1, y - 1, C(0xA8B898)); g.set(x + 1, y, C(0x6A7A5A))
                }
                for _ in 0..<90 {
                    let x = r(0, 639), y = r(0, 479)
                    g.fill(x, y, 2, 2, C(0x9A9488)); g.set(x, y, C(0xC0BCB0))
                }
            }
            if !autumn {
                let flowers = [C(0xFEE761), C(0xFFFFFF), C(0xB06AD8), C(0xF77622)]
                for _ in 0..<(terrain == 0 ? 60 : 25) {
                    let x = r(0, 639), y = r(0, 479), c = flowers[r(0, 3)]
                    g.set(x, y, c); g.set(x + 1, y, c); g.set(x, y + 1, c); g.set(x + 1, y + 1, mix(c, C(0x000000), 0.3))
                }
            }
        }
        return g.pixels
    }

    // MARK: Hunting art

    func drawHunt(_ fb: WCanvas) {
        let terrain = huntTerrain
        let key = "\(terrain)|\(snowCover)|\(isAutumn)"
        let cache = Self.huntGroundCache
        if cache.key != key { cache.px = Self.groundPixels(terrain: terrain, snow: snowCover, autumn: isAutumn); cache.key = key }
        if fb.fb.pixels.count == cache.px.count {
            fb.fb.pixels.withUnsafeMutableBufferPointer { dst in
                cache.px.withUnsafeBufferPointer { src in dst.baseAddress!.update(from: src.baseAddress!, count: src.count) }
            }
        } else {
            fb.clear(C(0x6DBF4F))
        }

        // Ground-level things first: shadows, rocks and cacti.
        for tr in trees { drawObstacleShadow(fb, tr) }
        for tr in trees where tr.kind == 1 || tr.kind == 3 { drawObstacle(fb, tr) }
        // Animals and the hunter, back to front.
        for a in animals where a.dead { drawAnimal(fb, a) }
        let live = animals.filter { !$0.dead }.sorted { $0.y < $1.y }
        var hunterDrawn = false
        for a in live {
            if !hunterDrawn && a.y > hy { drawHunter(fb); hunterDrawn = true }
            drawAnimal(fb, a)
        }
        if !hunterDrawn { drawHunter(fb) }
        for s in shots {
            let x = Int(s.x * 2), y = Int(s.y * 2)
            fb.fline(x - Int(s.vx * 2.4), y - Int(s.vy * 2.4), x, y, C(0xFFF3B0))
            fb.ffill(x - 1, y - 1, 2, 2, C(0xFFFFFF))
        }
        // Tree canopies over everything walking beneath them.
        for tr in trees where tr.kind == 0 || tr.kind == 2 { drawObstacle(fb, tr) }
        for f in floats {
            fb.textCentered(f.text, Int(f.x), Int(f.y), C(0xFFFFFF), shadow: C(0x2A1A12))
        }
        if snowCover && precip > 0 { drawWeather(fb, H: 228) }

        // Crosshair at the mouse.
        let ptr = ctx.pointer
        if mouseAim && ptr.inside && mode == .hunt {
            let cx = Int(ptr.x), cy = Int(ptr.y)
            let ring: UInt32 = inv[G.ammo] > 0 ? C(0xFFFFFF) : C(0xE8705A)
            fb.fcircle(cx, cy, 8, C(0x2A1A12), filled: false)
            fb.fcircle(cx, cy, 7, ring, filled: false)
            for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1)] {
                fb.ffill(cx + dx * 5 - (dy == 0 ? 0 : 1) + (dx < 0 ? -6 : 0), cy + dy * 5 - (dx == 0 ? 0 : 1) + (dy < 0 ? -6 : 0),
                         dx == 0 ? 2 : 7, dy == 0 ? 2 : 7, ring)
            }
            fb.ffill(cx - 1, cy - 1, 2, 2, C(0xE8403A))
        }
        drawHuntHUD(fb)
    }

    func drawObstacleShadow(_ fb: WCanvas, _ tr: (x: Int, y: Int, r: Int, kind: Int)) {
        let cx = tr.x * 2, cy = tr.y * 2, r = tr.r * 2
        switch tr.kind {
        case 1: fellipseBlend(fb, cx + 3, cy + r / 2 + 2, r + 2, r / 2, C(0x1A1A10), 0.28)
        case 3: fellipseBlend(fb, cx + 6, cy + 10, 10, 3, C(0x1A1A10), 0.28)
        case 2: fellipseBlend(fb, cx + 6, cy + 14, r + 6, 5, C(0x1A1A10), 0.3)
        default: fellipseBlend(fb, cx + 5, cy + 16, r + 4, 5, C(0x1A1A10), 0.3)
        }
    }

    func drawObstacle(_ fb: WCanvas, _ tr: (x: Int, y: Int, r: Int, kind: Int)) {
        let cx = tr.x * 2, cy = tr.y * 2, r = tr.r * 2
        let snow = snowCover
        switch tr.kind {
        case 1: // rock
            fb.fcircle(cx, cy, r, C(0x5A5A62))
            fb.fcircle(cx - 1, cy - 1, r - 1, C(0x84848C))
            fb.fcircle(cx - r / 3, cy - r / 3, r / 2, C(0xA4A4AC))
            fb.fset(cx - r / 2, cy - r / 2, C(0xD0D0D8))
            fb.fline(cx + 1, cy - 2, cx + 4, cy + 3, C(0x5A5A62))
            fb.fline(cx + 4, cy + 3, cx + 7, cy + 4, C(0x5A5A62))
            if huntTerrain == 3 { fb.ffill(cx - 4, cy + 3, 4, 2, C(0x5A8A4A)); fb.fset(cx - 3, cy + 2, C(0x6A9A5A)) }
            if snow {
                for dy in -r...(-r / 3) {
                    let span = Int((Double(r * r - dy * dy)).squareRoot())
                    fb.ffill(cx - span, cy + dy, span * 2, 1, C(0xF4F8FC))
                }
            }
        case 3: // cactus
            let g = C(0x4E8A44), gl = C(0x7ABA6A), gd = C(0x33663A)
            let base = cy + 9, top = cy - 20
            fb.ffill(cx - 4, top + 3, 8, base - top - 3, g)
            fb.ffill(cx - 3, top + 1, 6, 2, g); fb.ffill(cx - 2, top, 4, 1, g)
            fb.ffill(cx + 2, top + 3, 2, base - top - 3, gd)
            fb.ffill(cx - 2, top + 2, 1, base - top - 2, gl)
            fb.ffill(cx, top + 2, 1, base - top - 3, mix(g, gl, 0.5))
            // Arms.
            fb.ffill(cx - 11, cy - 4, 7, 5, g); fb.ffill(cx - 11, cy - 14, 5, 12, g); fb.ffill(cx - 11, cy - 14, 1, 14, gl)
            fb.ffill(cx - 10, cy - 15, 3, 1, g)
            fb.ffill(cx + 4, cy - 1, 6, 4, g); fb.ffill(cx + 6, cy - 9, 4, 10, g); fb.ffill(cx + 9, cy - 9, 1, 10, gd)
            for k in 0..<7 { fb.fset(cx - 5 + (k % 2) * 10, top + 5 + k * 4, C(0xE8E4C8)) }
            if snow { fb.ffill(cx - 3, top, 6, 2, C(0xF4F8FC)); fb.ffill(cx - 11, cy - 15, 5, 2, C(0xF4F8FC)) }
            if !snow && (tr.x + tr.y) % 3 == 0 { fb.ffill(cx - 1, top - 2, 3, 2, C(0xE860A0)) }
        case 2: // pine
            finePine(fb, cx, cy + 14, 46 + (tr.x % 3) * 4, snow: snow)
        default: // broadleaf tree
            let leafDark: UInt32 = isAutumn ? C(0x9A5A20) : C(0x24502C)
            let leaf: UInt32 = isAutumn ? C(0xD88A30) : C(0x3A7040)
            let leafLight: UInt32 = isAutumn ? C(0xF2C050) : C(0x5A9450)
            fb.ffill(cx - 2, cy + 4, 5, 13, C(0x6A4A30)); fb.ffill(cx + 1, cy + 4, 2, 13, C(0x4A3020))
            fb.fline(cx, cy + 6, cx - 5, cy + 1, C(0x6A4A30))
            fb.fcircle(cx, cy, r + 2, leafDark)
            // Lumpy crown edge so the canopy reads as leaves, not a ball.
            for k in 0..<7 {
                let ang = Double(k) * .pi * 2 / 7 + Double(tr.x % 5)
                let bx = cx + Int(cos(ang) * Double(r)), by = cy + Int(sin(ang) * Double(r) * 0.9)
                fb.fcircle(bx, by, r / 3 + 1, leafDark)
                fb.fcircle(bx - 1, by - 1, r / 3 - 1, k % 2 == 0 ? leaf : mix(leaf, leafDark, 0.4))
            }
            fb.fcircle(cx - 3, cy - 2, r - 2, leaf)
            fb.fcircle(cx + 5, cy + 2, r - 6, leaf)
            fb.fcircle(cx - 6, cy + 4, r - 7, leaf)
            fb.fcircle(cx - 6, cy - 7, r / 3 + 1, leafLight)
            for k in 0..<22 {
                let h = Self.hash(tr.x * 131 + tr.y * 17 + k)
                let ox = h % (r * 2) - r, oy = (h / 97) % (r * 2) - r
                if ox * ox + oy * oy < r * r { fb.fset(cx + ox, cy + oy, k % 2 == 0 ? leafLight : leafDark) }
            }
            if snow {
                for dy in -(r + 2)...(-r / 2) {
                    let span = Int(Double((r + 2) * (r + 2) - dy * dy).squareRoot())
                    fb.ffill(cx - span, cy + dy, span * 2 - 2, 1, C(0xF4F8FC))
                }
            }
        }
    }

    /// A side-view pine at fine resolution with shaded tiers.
    func finePine(_ fb: WCanvas, _ cx: Int, _ baseY: Int, _ h: Int, snow: Bool) {
        fb.ffill(cx - 2, baseY - 7, 5, 8, C(0x5A3A2A)); fb.ffill(cx + 1, baseY - 7, 2, 8, C(0x3A2418))
        let tiers = 4
        for t in 0..<tiers {
            let top = baseY - h + t * h / 5
            let th = h * 2 / 5
            for row in 0..<th {
                let y = top + row
                if y > baseY - 6 { break }
                let half = 1 + row * (5 + t * 3) / th
                fb.ffill(cx - half, y, half, 1, C(0x3E7A44))
                fb.ffill(cx, y, half + 1, 1, C(0x2A5A34))
                if row >= th - 2 { fb.ffill(cx - half, y, half * 2 + 1, 1, C(0x1E4428)) }
                if snow && row < 2 + t { fb.ffill(cx - half, y, max(1, half), 1, C(0xF4F8FC)) }
                else if row % 3 == 1 { fb.fset(cx - half + 1, y, C(0x5A9A5A)) }
            }
        }
    }

    func drawHunter(_ fb: WCanvas) {
        let x = Int(hx), y = Int(hy)
        let look = party.first(where: \.alive)?.look ?? Look()
        // Shadow under the hunter.
        fellipseBlend(fb, x * 2 + 1, y * 2 + 12, 7, 2, C(0x1A1A10), 0.3)
        let rifleBehind = aimY < -0.3
        if rifleBehind { drawRifle(fb) }
        let moving = (ctx.frame / 8) % 2
        drawPerson(fb, x - 3, y + 6, look, step: moving, left: aimX <= 0)
        if !rifleBehind { drawRifle(fb) }
    }

    func drawRifle(_ fb: WCanvas) {
        let sx = Int(hx * 2), sy = Int((hy - 4) * 2)
        let wx = sx + Int(aimX * 11), wy = sy + Int(aimY * 11)
        let ex = sx + Int(aimX * 22), ey = sy + Int(aimY * 22)
        thickLine(fb, sx - Int(aimX * 4), sy - Int(aimY * 4), wx, wy, 3, C(0x6A4A30))
        thickLine(fb, wx, wy, ex, ey, 2, C(0x3A3A44))
        fb.fset(ex, ey, C(0x8A8A94))
        if shotCooldown >= 11 {
            let fx = sx + Int(aimX * 26), fy = sy + Int(aimY * 26)
            let size = shotCooldown - 9
            fb.fcircle(fx, fy, size + 1, C(0xF7A048))
            fb.fcircle(fx, fy, size, C(0xFFF3B0))
            fb.fline(fx - size * 2, fy, fx + size * 2, fy, C(0xFFF3B0))
            fb.fline(fx, fy - size * 2, fx, fy + size * 2, C(0xFFF3B0))
        }
    }

    func drawAnimal(_ fb: WCanvas, _ a: Animal) {
        let s = a.vx < 0 ? -1 : 1
        let cx = Int(a.x * 2), cy = Int(a.y * 2)
        let sp = Self.animalSpec[a.kind]
        let dead = a.dead
        func col(_ c: UInt32) -> UInt32 { dead ? mix(c, C(0x6A5A4A), 0.35) : c }
        let phase = Double(ctx.frame + Int(a.y * 7)) * (0.22 + sp.speed * 0.12)
        let black = C(0x14100C)
        // Shadow.
        fellipseBlend(fb, cx, cy + sp.h + 2, sp.w - 2, 3, C(0x1A1A10), 0.28)
        if dead {
            drawDeadAnimal(fb, a, cx, cy, s, col)
            return
        }
        switch a.kind {
        case 0: // rabbit
            let bob = Int((abs(sin(phase)) * 3).rounded())
            let body = col(snowCover ? C(0xE8E8EC) : C(0x9A8A78)), dark = col(snowCover ? C(0xB8B8C4) : C(0x6A5A4A))
            let stretch = Int((sin(phase) * 2).rounded())
            fb.ffill(cx - 6 * s - (s < 0 ? 4 + stretch : 0), cy + 6 - bob / 2, 5 + max(0, stretch), 2, dark)
            fellipse(fb, cx - s, cy + 1 - bob, 8, 5, dark)
            fellipse(fb, cx - s, cy - bob, 7, 4, body)
            fellipse(fb, cx, cy + 2 - bob, 4, 2, col(C(0xD8CCBC)))
            fb.fcircle(cx + 6 * s, cy - 3 - bob, 4, body)
            thickLine(fb, cx + 5 * s, cy - 6 - bob, cx + 3 * s, cy - 13 - bob, 2, body)
            thickLine(fb, cx + 7 * s, cy - 6 - bob, cx + 7 * s, cy - 13 - bob, 2, dark)
            fb.fline(cx + 4 * s, cy - 8 - bob, cx + 3 * s, cy - 11 - bob, C(0xE8A0A0))
            fb.fset(cx + 8 * s, cy - 4 - bob, black); fb.fset(cx + 8 * s, cy - 5 - bob, C(0xFFFFFF))
            fb.fset(cx + 10 * s, cy - 2 - bob, C(0xE89090))
            fb.fcircle(cx - 8 * s, cy - 1 - bob, 2, C(0xFFFFFF))
            fb.ffill(cx + 4 * s - (s < 0 ? 2 : 0), cy + 4 - bob, 3, 2, dark)
        case 1: // quail
            let body = col(C(0x8A6A48)), dark = col(C(0x5A4430)), breast = col(C(0x8A8AA0))
            let bob = Int((abs(sin(phase * 1.4)) * 1.5).rounded())
            animalLeg(fb, cx - 2 * s, cy + 3, 6, phase * 1.6, 0.6, s, 1, col(C(0x9A6A40)), dark)
            animalLeg(fb, cx + s, cy + 3, 6, phase * 1.6 + .pi, 0.6, s, 1, col(C(0x9A6A40)), dark)
            fellipse(fb, cx, cy - bob, 7, 5, dark)
            fellipse(fb, cx, cy - 1 - bob, 6, 4, body)
            fellipse(fb, cx + 3 * s, cy + 1 - bob, 3, 3, breast)
            for k in 0..<5 { fb.fset(cx - 4 * s + (k % 3) * 2 * s, cy - 2 - bob + (k / 3) * 2, col(C(0xE8DCC8))) }
            fb.fcircle(cx + 5 * s, cy - 5 - bob, 3, col(C(0x4A3424)))
            fb.fline(cx + 4 * s, cy - 4 - bob, cx + 7 * s, cy - 4 - bob, col(C(0xF0F0F0)))
            fb.fline(cx + 5 * s, cy - 8 - bob, cx + 6 * s, cy - 11 - bob, black)
            fb.fline(cx + 6 * s, cy - 11 - bob, cx + 8 * s, cy - 11 - bob, black)
            fb.fset(cx + 6 * s, cy - 6 - bob, black)
            fb.ffill(cx + 8 * s - (s < 0 ? 1 : 0), cy - 5 - bob, 2, 1, col(C(0x3A3A3A)))
        case 2: // deer
            let body = col(C(0xB88050)), dark = col(C(0x7A5030)), light = col(C(0xE8D0B0))
            let bob = Int((sin(phase * 2) * 1).rounded())
            let legC = col(C(0x9A6A40)), hoof = col(C(0x2A1A10))
            animalLeg(fb, cx - 9 * s, cy + 4 + bob, 13, phase, 0.55, s, 2, dim(legC, 0.8), hoof)
            animalLeg(fb, cx + 7 * s, cy + 4 + bob, 13, phase + .pi, 0.55, s, 2, dim(legC, 0.8), hoof)
            fellipse(fb, cx - 2 * s, cy + bob, 13, 7, dark)
            fellipse(fb, cx - 2 * s, cy - 1 + bob, 12, 6, body)
            fellipse(fb, cx - 3 * s, cy - 4 + bob, 9, 2, mix(body, C(0xFFFFFF), 0.15))
            fellipse(fb, cx - 2 * s, cy + 3 + bob, 8, 2, light)
            thickLine(fb, cx + 7 * s, cy - 2 + bob, cx + 12 * s, cy - 11 + bob, 6, body)
            fb.fline(cx + 9 * s, cy - 1 + bob, cx + 13 * s, cy - 9 + bob, light)
            fellipse(fb, cx + 14 * s, cy - 13 + bob, 4, 3, body)
            fellipse(fb, cx + 18 * s, cy - 12 + bob, 2, 2, dark)
            fb.fset(cx + 20 * s, cy - 12 + bob, black)
            fb.fset(cx + 15 * s, cy - 14 + bob, black)
            thickLine(fb, cx + 12 * s, cy - 15 + bob, cx + 10 * s, cy - 20 + bob, 2, dark)
            fb.fset(cx + 11 * s, cy - 17 + bob, C(0xE8C0B0))
            fellipse(fb, cx - 14 * s, cy - 3 + bob, 2, 3, C(0xFFFFFF))
            animalLeg(fb, cx - 6 * s, cy + 4 + bob, 13, phase + 0.5, 0.55, s, 2, legC, hoof)
            animalLeg(fb, cx + 10 * s, cy + 4 + bob, 13, phase + .pi + 0.5, 0.55, s, 2, legC, hoof)
        case 3: // elk
            let body = col(C(0x9A6A40)), dark = col(C(0x5A3A22)), rump = col(C(0xD8B888))
            let bob = Int((sin(phase * 2) * 1).rounded())
            let legC = col(C(0x6A4428)), hoof = col(C(0x1A100A))
            animalLeg(fb, cx - 11 * s, cy + 5 + bob, 15, phase, 0.5, s, 3, dim(legC, 0.8), hoof)
            animalLeg(fb, cx + 8 * s, cy + 5 + bob, 15, phase + .pi, 0.5, s, 3, dim(legC, 0.8), hoof)
            fellipse(fb, cx - 2 * s, cy + bob, 16, 8, dim(body, 0.75))
            fellipse(fb, cx - 2 * s, cy - 1 + bob, 15, 7, body)
            fellipse(fb, cx - 12 * s, cy - 1 + bob, 5, 5, rump)
            thickLine(fb, cx + 8 * s, cy - 3 + bob, cx + 14 * s, cy - 13 + bob, 9, dark)
            for k in 0..<6 { fb.fset(cx + (9 + k) * s, cy + 1 - k * 2 + bob, mix(dark, C(0x000000), 0.3)) }
            fellipse(fb, cx + 17 * s, cy - 15 + bob, 5, 4, dark)
            fellipse(fb, cx + 21 * s, cy - 14 + bob, 3, 2, mix(dark, C(0x000000), 0.3))
            fb.fset(cx + 18 * s, cy - 17 + bob, C(0xE8D8B8))
            let antler = C(0xE8D8B8), tip = C(0xFFFFFF)
            for off in [0, 3] {
                let bx = cx + (15 + off) * s, by = cy - 18 + bob
                fb.fline(bx, by, bx - 3 * s, by - 8, antler)
                fb.fline(bx - 3 * s, by - 8, bx - 8 * s, by - 15, antler)
                fb.fline(bx - 1 * s, by - 3, bx + 3 * s, by - 6, antler)
                fb.fline(bx - 3 * s, by - 8, bx + 1 * s, by - 12, antler)
                fb.fline(bx - 6 * s, by - 12, bx - 3 * s, by - 17, antler)
                fb.fset(bx - 8 * s, by - 15, tip); fb.fset(bx - 3 * s, by - 17, tip)
            }
            animalLeg(fb, cx - 8 * s, cy + 5 + bob, 15, phase + 0.5, 0.5, s, 3, legC, hoof)
            animalLeg(fb, cx + 11 * s, cy + 5 + bob, 15, phase + .pi + 0.5, 0.5, s, 3, legC, hoof)
        default: // bison
            let body = col(C(0x4A3020)), hump = col(C(0x5A3A22)), mane = col(C(0x8A6038)), head = col(C(0x2A1A10))
            let bob = Int((sin(phase * 2) * 1).rounded())
            let legC = col(C(0x3A2416)), hoof = col(C(0x140C08))
            animalLeg(fb, cx - 14 * s, cy + 8 + bob, 10, phase, 0.45, s, 3, dim(legC, 0.8), hoof)
            animalLeg(fb, cx + 6 * s, cy + 8 + bob, 10, phase + .pi, 0.45, s, 4, dim(legC, 0.8), hoof)
            fellipse(fb, cx - 6 * s, cy + 1 + bob, 17, 10, dim(body, 0.8))
            fellipse(fb, cx - 6 * s, cy + bob, 16, 9, body)
            fellipse(fb, cx - 9 * s, cy - 4 + bob, 11, 3, col(C(0x6A4A30)))
            fellipse(fb, cx + 5 * s, cy - 5 + bob, 12, 12, hump)
            for k in 0..<40 {
                let h = Self.hash(k * 31 + a.kind)
                let ox = h % 20 - 4, oy = (h / 31) % 22 - 14
                if ox * ox / 2 + (oy + 4) * (oy + 4) < 150 { fb.fset(cx + (5 + ox) * s, cy + oy + bob, k % 3 == 0 ? mix(mane, C(0xFFFFFF), 0.2) : mane) }
            }
            thickLine(fb, cx - 22 * s, cy - 3 + bob, cx - 23 * s, cy + 5 + bob, 1, body)
            fb.ffill(cx - 24 * s - (s < 0 ? 0 : 1), cy + 5 + bob, 3, 3, head)
            fb.fcircle(cx + 16 * s, cy + 4 + bob, 6, head)
            fellipse(fb, cx + 15 * s, cy + 11 + bob, 3, 4, col(C(0x3A2416)))
            fb.fline(cx + 14 * s, cy - 1 + bob, cx + 17 * s, cy - 4 + bob, C(0xE8DCC0))
            fb.fline(cx + 17 * s, cy - 4 + bob, cx + 19 * s, cy - 4 + bob, C(0xE8DCC0))
            fb.fset(cx + 19 * s, cy + 2 + bob, C(0x8A6A48))
            fb.fset(cx + 21 * s, cy + 6 + bob, C(0x000000))
            animalLeg(fb, cx - 10 * s, cy + 8 + bob, 10, phase + 0.5, 0.45, s, 3, legC, hoof)
            animalLeg(fb, cx + 10 * s, cy + 8 + bob, 10, phase + .pi + 0.5, 0.45, s, 4, legC, hoof)
        }
    }

    /// A fallen animal lying on its side, legs out stiff.
    func drawDeadAnimal(_ fb: WCanvas, _ a: Animal, _ cx: Int, _ cy: Int, _ s: Int, _ col: (UInt32) -> UInt32) {
        let sp = Self.animalSpec[a.kind]
        let body: UInt32
        switch a.kind {
        case 0: body = snowCover ? C(0xE8E8EC) : C(0x9A8A78)
        case 1: body = C(0x8A6A48)
        case 2: body = C(0xB88050)
        case 3: body = C(0x9A6A40)
        default: body = C(0x4A3020)
        }
        let c = col(body), d = col(dim(body, 0.7))
        let rx = sp.w - 2, ry = max(3, sp.h / 2)
        let y = cy + sp.h / 2
        if sp.w > 8 {
            for k in 0..<4 {
                let lx = cx - rx / 2 + k * rx / 3
                fb.fline(lx, y + ry - 2, lx + (k < 2 ? -5 : 5) * s, y + ry + 4, d)
                fb.fline(lx + 1, y + ry - 2, lx + 1 + (k < 2 ? -5 : 5) * s, y + ry + 4, d)
            }
        }
        fellipse(fb, cx, y, rx, ry, d)
        fellipse(fb, cx, y - 1, rx - 1, ry - 1, c)
        let hx = cx + (rx + 2) * s
        fb.fcircle(hx, y + 1, max(2, ry - 1), c)
        if a.kind == 3 { fb.fline(hx, y - 2, hx + 5 * s, y - 9, C(0xD8C8A8)); fb.fline(hx + 2 * s, y - 5, hx + 6 * s, y - 5, C(0xD8C8A8)) }
        if a.kind == 4 { fb.fline(hx, y - 3, hx + 3 * s, y - 5, C(0xD8CCB0)) }
        let ex = hx + s, ey = y
        fb.fset(ex - 1, ey - 1, C(0x14100C)); fb.fset(ex + 1, ey + 1, C(0x14100C))
        fb.fset(ex + 1, ey - 1, C(0x14100C)); fb.fset(ex - 1, ey + 1, C(0x14100C))
    }

    func drawHuntHUD(_ fb: WCanvas) {
        // Top bar: bullets, meat against what the party can carry, and time left.
        fb.ffill(0, 0, 640, 32, panelBG)
        fb.ffill(0, 32, 640, 2, C(0x8A5A34))
        let ammo = inv[G.ammo]
        for k in 0..<min(5, ammo) {
            let x = 10 + k * 5
            fb.ffill(x, 8, 3, 10, C(0xD8A830)); fb.ffill(x, 6, 3, 2, C(0xE8C860)); fb.ffill(x, 16, 3, 2, C(0x8A6A30))
        }
        fb.text("\(ammo)", 22, 3, ammo == 0 ? C(0xE8705A) : panelVal)
        let carry = min(200, 50 * aliveCount)
        let mx = 104
        fb.fcircle(mx * 2 + 4, 13, 6, C(0xB85A3A)); fb.fcircle(mx * 2 + 3, 12, 3, C(0xD8805A))
        fb.ffill(mx * 2 + 8, 15, 7, 3, C(0xEAD4AA)); fb.ffill(mx * 2 + 14, 13, 3, 3, C(0xF4E8D0)); fb.ffill(mx * 2 + 14, 17, 3, 3, C(0xF4E8D0))
        let over = huntMeat > carry
        let meatText = "Meat \(huntMeat) / \(carry) lbs"
        fb.text(meatText, mx + 12, 3, over ? C(0xF7A048) : gold)
        let bw = max(60, fb.textWidth(meatText))
        fb.ffill((mx + 12) * 2, 24, bw * 2, 3, C(0x4A3A2E))
        fb.ffill((mx + 12) * 2, 24, min(bw * 2, huntMeat * bw * 2 / max(1, carry)), 3, over ? C(0xF7A048) : C(0x8FD36A))
        let secs = max(0, (Self.huntLength - huntTimer) / 60)
        let tx = 312 - fb.textWidth("00s")
        fb.fcircle(tx * 2 - 12, 13, 7, C(0xC9A877)); fb.fcircle(tx * 2 - 12, 13, 5, panelBG)
        fb.fline(tx * 2 - 12, 13, tx * 2 - 12, 9, C(0xC9A877)); fb.fline(tx * 2 - 12, 13, tx * 2 - 9, 13, C(0xC9A877))
        fb.textRight("\(secs)s", 312, 3, secs <= 5 ? C(0xE8705A) : panelVal)
        let tw = 640 * max(0, Self.huntLength - huntTimer) / Self.huntLength
        fb.ffill(0, 30, tw, 2, secs <= 5 ? C(0xE8705A) : C(0x8A6A48))

        // Bottom hint bar.
        fb.ffill(0, 456, 640, 24, panelBG)
        fb.ffill(0, 454, 640, 2, C(0x8A5A34))
        if inv[G.ammo] == 0 {
            fb.textCentered("Out of bullets! Heading back to the wagon...", 160, 230, C(0xE8705A))
        } else {
            let options = ["Arrows: move   Mouse: aim   Click or Space: shoot   Enter: back to wagon",
                           "Arrows: move  Mouse: aim  Click/Space: shoot  Enter: back",
                           "Arrows move  Mouse aims  Click shoots  Enter leaves",
                           "Arrows move · Click shoots · Enter leaves"]
            let hint = options.first { fb.textWidth($0) <= 304 } ?? options[3]
            fb.textCentered(hint, 160, 230, panelLab)
        }
    }

    // MARK: Rafting

    func riverCenter(_ y: Double) -> Double { 160 + sin((rScroll - y) * 0.011) * 38 }
    func riverHalf(_ y: Double) -> Double { 88 + sin((rScroll - y) * 0.023 + 1) * 14 }

    func startRaft() {
        rHits = 0; rTimer = 0; rInv = 0; rScroll = 0; obst = []
        mouseAim = false
        ry = 180
        rx = riverCenter(ry)
        go(.raft)
    }

    func updateRaft(_ p1: PadInput) {
        rTimer += 1
        rScroll += 2.4
        rInv = max(0, rInv - 1)
        let remaining = Self.raftLength - rTimer
        let ptr = ctx.pointer
        if ptr.inside && (ptr.moved || ptr.leftHeld) { mouseAim = true }
        if p1.dx != 0 || p1.dy != 0 { mouseAim = false }
        var mx = Double(p1.dx) * 1.9, my = Double(p1.dy) * 1.2
        if mouseAim && ptr.inside && p1.dx == 0 && p1.dy == 0 {
            mx = (ptr.x / 2 - rx).clamped(-1.9, 1.9)
            my = (ptr.y / 2 - ry).clamped(-1.2, 1.2)
        }
        rx += mx + sin(Double(rTimer) * 0.03) * 0.4
        ry = (ry + my).clamped(110, 205)
        let c = riverCenter(ry), hw = riverHalf(ry) - 14
        rx = rx.clamped(c - hw, c + hw)

        if rTimer % 22 == 0 && remaining > 110 && Int.random(in: 0..<3) > 0 {
            let w = riverHalf(-16) - 16
            obst.append(Obst(x: riverCenter(-16) + Double.random(in: -w...w), y: -16, log: Int.random(in: 0..<3) == 0))
        }
        for i in obst.indices { obst[i].y += 2.4 }
        obst.removeAll { $0.y > 260 }
        if rTimer % 5 == 0 {
            particles.burst(rx + Double.random(in: -10...10), ry + 10, count: 1, colors: [C(0xC8E4F4)], speed: 0.4, life: 18)
        }

        if rInv == 0 {
            for o in obst {
                let ow = o.log ? 34.0 : 16.0, oh = o.log ? 8.0 : 14.0
                if abs(o.x - rx) < ow / 2 + 11 && abs(o.y - ry) < oh / 2 + 8 {
                    rHits += 1
                    rInv = 50
                    particles.burst(rx, ry, count: 18, colors: [C(0xFFFFFF), C(0xA8D8F0), C(0x5FCDE4)], speed: 2, life: 26)
                    ctx.sfx(Self.sCrash)
                    if rHits >= 3 {
                        capsize()
                        afterCrossing()
                        return
                    }
                    break
                }
            }
        }
        if rTimer >= Self.raftLength {
            if rHits == 0 { say("You float the wagon safely across the river.", .river) }
            else { say("You made it across, but the wagon took \(rHits == 1 ? "a hard knock" : "two hard knocks"). " + loseSupplies(0.1 * Double(rHits)), .river) }
            afterCrossing()
        }
    }

    // MARK: Rafting art

    func drawRaft(_ fb: WCanvas) {
        let snow = snowCover
        let bank: UInt32 = snow ? C(0xDCE4EA) : C(0x4E9A44)
        let bankDark: UInt32 = snow ? C(0xBAC6D2) : C(0x3E8038)
        let sand: UInt32 = snow ? C(0xC8C4B8) : C(0xD8C08A), wetSand = snow ? C(0xA8A49A) : C(0xB09A68)
        let deep = C(0x245E9C), mid = C(0x2F7FC0), shallow = C(0x4A9CCC)
        let scroll2 = Int(rScroll * 2)
        let remaining = Self.raftLength - rTimer
        let shore = Int((ry - 14 - Double(remaining) * 2.4) * 2)
        fb.clear(bank)

        // Bank texture, fixed to the world so it scrolls with the river.
        for wy in stride(from: -scroll2 - 8, to: 480 - scroll2, by: 3) {
            let h = Self.hash(wy)
            if h % 3 != 0 { continue }
            let y = wy + scroll2
            let x = (h / 7) % 640
            fb.fline(x, y, x - 1, y - 3, bankDark); fb.fline(x + 2, y, x + 3, y - 3, bankDark)
        }

        // The river, row by row at fine resolution.
        for y in 0..<480 {
            let ly = Double(y) / 2
            let c = riverCenter(ly) * 2, hw = riverHalf(ly) * 2
            let l = Int(c - hw), r = Int(c + hw)
            fb.ffill(l - 9, y, 9, 1, sand); fb.ffill(r, y, 9, 1, sand)
            fb.ffill(l - 3, y, 3, 1, wetSand); fb.ffill(r, y, 3, 1, wetSand)
            fb.ffill(l, y, r - l, 1, mid)
            fb.ffill(l, y, 7, 1, shallow); fb.ffill(r - 7, y, 7, 1, shallow)
            let ch1 = Int(hw * 0.55), ch2 = Int(hw * 0.38)
            let dither = (y & 1) * 2
            fb.ffill(Int(c) - ch1 + dither, y, ch1 * 2 - dither * 2, 1, mix(mid, deep, 0.5))
            fb.ffill(Int(c) - ch2 + dither, y, ch2 * 2 - dither * 2, 1, deep)
            if (y + scroll2) % 2 == 0 { fb.fset(l, y, C(0xC8E4F4)); fb.fset(r - 1, y, C(0xC8E4F4)) }
        }
        // Sand speckles, reeds at the waterline and trees on the banks.
        for wy in stride(from: -scroll2 - 40, to: 520 - scroll2, by: 4) {
            let h = Self.hash(wy * 3 + 1)
            let y = wy + scroll2
            let ly = Double(y) / 2
            let c = riverCenter(ly) * 2, hw = riverHalf(ly) * 2
            let side = h % 2 == 0 ? -1 : 1
            let edge = side < 0 ? Int(c - hw) - 4 : Int(c + hw) + 3
            switch h % 9 {
            case 0, 1:
                for k in 0..<4 {
                    let rx0 = edge + side * (k * 2), ry0 = y + (k % 2) * 2
                    fb.fline(rx0, ry0, rx0 + side * 2, ry0 - 5 - k, snow ? C(0x8A9A7A) : C(0x3E7A3A))
                    if k % 2 == 0 && !snow { fb.ffill(rx0 + side * 2, ry0 - 7 - k, 2, 3, C(0x6A4A30)) }
                }
            case 2, 3:
                fb.fset(edge - side * 2, y, C(0xA09080)); fb.fset(edge - side * 4, y + 1, C(0xC0B090))
            case 4:
                let tx = side < 0 ? Int(c - hw) - 26 - (h / 11) % 70 : Int(c + hw) + 26 + (h / 11) % 70
                topDownTree(fb, tx, y, 9 + (h / 5) % 6, snow: snow, pine: h % 4 != 0)
            default: break
            }
        }

        // Shimmering ripples fixed to the water.
        for k in 0..<70 {
            let h = Self.hash(k * 977)
            let wy = h % 520
            let y = (wy + scroll2) % 520 - 20
            let ly = Double(y) / 2
            let c = riverCenter(ly) * 2, hw = riverHalf(ly) * 2
            let off = Double((h / 520) % 1000) / 1000 * 1.7 - 0.85
            let x = Int(c + off * hw + sin(Double(rTimer) * 0.05 + Double(k)) * 4)
            let len = 6 + (h / 3) % 10
            let a = 0.35 + 0.35 * sin(Double(rTimer) * 0.12 + Double(k) * 1.3)
            fb.ffillBlend(x, y, len, 1, C(0xDDF0FA), max(0.1, a))
            if k % 3 == 0 { fb.ffillBlend(x + 2, y + 2, len / 2, 1, C(0x8CC4EE), 0.5) }
        }

        if shore > 0 {
            fb.ffill(0, 0, 640, shore, bank)
            fb.ffill(0, shore - 8, 640, 8, sand)
            fb.ffill(0, shore - 2, 640, 2, wetSand)
            for k in 0..<16 { topDownTree(fb, 20 + k * 40 + (k % 3) * 7, shore - 24 - (k % 2) * 10, 10, snow: snow, pine: k % 3 != 0) }
        }

        for o in obst { drawObstacleInRiver(fb, o) }
        drawRaftBoat(fb)
        drawRaftHUD(fb)
    }

    func topDownTree(_ fb: WCanvas, _ x: Int, _ y: Int, _ r: Int, snow: Bool, pine: Bool) {
        fellipseBlend(fb, x + 4, y + 4, r, r - 1, C(0x10200C), 0.3)
        if pine {
            let dark = C(0x1E4428), mid = C(0x2E5A34), light = snow ? C(0xF0F4F8) : C(0x4A8A4E)
            fb.fcircle(x, y, r, dark)
            for k in 0..<8 {
                let a = Double(k) * .pi / 4
                fb.fline(x, y, x + Int(cos(a) * Double(r + 2)), y + Int(sin(a) * Double(r + 2)), dark)
            }
            fb.fcircle(x - 1, y - 1, r * 2 / 3, mid)
            fb.fcircle(x - 2, y - 2, r / 3, light)
        } else {
            let leaf: UInt32 = isAutumn ? C(0xD88A30) : C(0x3A7040)
            fb.fcircle(x, y, r, dim(leaf, 0.7))
            fb.fcircle(x - 2, y - 2, r - 3, leaf)
            fb.fcircle(x - 3, y - 4, r / 3, snow ? C(0xF0F4F8) : mix(leaf, C(0xFFFFFF), 0.25))
        }
    }

    func drawObstacleInRiver(_ fb: WCanvas, _ o: Obst) {
        let x = Int(o.x * 2), y = Int(o.y * 2)
        let t = Double(rTimer)
        if o.log {
            // Foam on the upstream side and a fading wake below.
            fellipseBlend(fb, x, y - 9, 34, 4, C(0xFFFFFF), 0.4)
            for k in 0..<3 {
                let wy = y + 12 + k * 6
                fb.ffillBlend(x - 30 - k * 4, wy, 14, 1, C(0xFFFFFF), 0.35 - Double(k) * 0.1)
                fb.ffillBlend(x + 16 + k * 4, wy, 14, 1, C(0xFFFFFF), 0.35 - Double(k) * 0.1)
            }
            fb.ffill(x - 34, y - 8, 68, 16, C(0x5A3A20))
            fb.ffill(x - 33, y - 7, 66, 14, C(0x7A4A28))
            fb.ffill(x - 33, y - 7, 66, 3, C(0xA8703F))
            for k in 0..<5 { fb.ffill(x - 28 + k * 13, y - 2 + (k % 2) * 3, 9, 1, C(0x5A3A20)) }
            fb.ffill(x + 6, y - 12, 3, 5, C(0x6A4226))
            for ex in [x - 34, x + 30] {
                fb.ffill(ex, y - 8, 5, 16, C(0xEAD4AA))
                fb.frect(ex + 1, y - 5, 3, 10, C(0xC8A878))
                fb.fset(ex + 2, y, C(0xA88858))
            }
        } else {
            fb.fcircle(x, y + 2, 19, C(0x4A9CCC))
            for k in 0..<10 {
                let a = t * 0.08 + Double(k) * .pi / 5
                let rr = 16.0 + sin(t * 0.2 + Double(k)) * 2
                fb.ffill(x + Int(cos(a) * rr), y + 2 + Int(sin(a) * rr * 0.8), 2, 2, C(0xFFFFFF))
            }
            fb.fcircle(x, y + 2, 17, C(0xC8E4F4), filled: false)
            for k in 0..<3 {
                let wy = y + 18 + k * 7
                fb.ffillBlend(x - 10 - k * 6, wy, 8, 1, C(0xFFFFFF), 0.4 - Double(k) * 0.12)
                fb.ffillBlend(x + 2 + k * 6, wy, 8, 1, C(0xFFFFFF), 0.4 - Double(k) * 0.12)
            }
            fb.fcircle(x, y, 14, C(0x4A4A52))
            fb.fcircle(x - 1, y - 1, 12, C(0x6E6E78))
            fb.fcircle(x - 4, y - 4, 6, C(0x9A9AA4))
            fb.fset(x - 6, y - 6, C(0xD0D0D8))
            fb.fline(x + 2, y - 3, x + 7, y + 4, C(0x4A4A52))
            if snowCover { fb.fcircle(x - 3, y - 5, 5, C(0xF4F8FC)) } else { fb.ffill(x + 3, y + 6, 4, 2, C(0x5A8A4A)) }
        }
    }

    func drawRaftBoat(_ fb: WCanvas) {
        let cx = Int(rx * 2), cy = Int(ry * 2)
        let t = Double(rTimer)
        // Wake trailing behind and a bow wave in front.
        for k in 0..<5 {
            let d = 22 + k * 7
            let a = 0.4 - Double(k) * 0.07
            fb.ffillBlend(cx - 18 - k * 5, cy + d, 10, 2, C(0xFFFFFF), a)
            fb.ffillBlend(cx + 8 + k * 5, cy + d, 10, 2, C(0xFFFFFF), a)
        }
        fellipseBlend(fb, cx, cy - 20, 22, 4, C(0xFFFFFF), 0.5)
        guard rInv == 0 || (rInv / 4) % 2 == 0 else { return }
        fellipseBlend(fb, cx + 3, cy + 4, 26, 22, C(0x10203A), 0.25)
        // Raft logs running lengthwise.
        for k in 0..<6 {
            let lx = cx - 24 + k * 8
            let shade: UInt32 = k % 2 == 0 ? C(0x8A5A34) : C(0x7A4A28)
            fb.ffill(lx, cy - 19, 8, 38, C(0x4A2E1A))
            fb.ffill(lx + 1, cy - 18, 6, 36, shade)
            fb.ffill(lx + 1, cy - 18, 2, 36, mix(shade, C(0xFFFFFF), 0.18))
            fb.ffill(lx + 2, cy - 20, 4, 2, C(0xC8A878))
            fb.ffill(lx + 2, cy + 18, 4, 2, C(0xC8A878))
            fb.fset(lx + 4, cy - 6 + (k % 3) * 9, C(0x4A2E1A))
        }
        for by in [cy - 13, cy + 12] {
            fb.ffill(cx - 25, by, 50, 2, C(0xC8B07A))
            for k in 0..<6 { fb.fset(cx - 22 + k * 8, by + 1, C(0x8A7448)) }
        }
        // The wagon riding on top, seen from above: wheels, bed, canvas cover with its hoops.
        for (wx, wy) in [(-17, -12), (14, -12), (-17, 6), (14, 6)] {
            fb.ffill(cx + wx, cy + wy, 3, 9, C(0x2A1A12))
            fb.ffill(cx + wx, cy + wy + 3, 3, 2, C(0x6A4A30))
        }
        fb.ffill(cx - 14, cy - 15, 28, 28, C(0x5A3A20))
        fb.ffill(cx - 13, cy - 14, 26, 26, C(0x7A4A28))
        fb.ffill(cx - 2, cy - 22, 3, 8, C(0x6A4A30))
        for col in 0..<24 {
            let f = Double(col - 12) / 12.0
            let c = mix(C(0xF4ECDA), C(0xC8BCA0), abs(f) * 0.8)
            fb.ffill(cx - 12 + col, cy - 13, 1, 22, c)
        }
        for k in 0..<4 { fb.ffill(cx - 12, cy - 11 + k * 6, 24, 1, C(0xB8AC90)) }
        fb.frect(cx - 12, cy - 13, 24, 22, C(0xA89C80))
        // The leader poling at the stern.
        let lead = party.first(where: \.alive)?.look ?? Look()
        let shirt = Self.shirtColors[lead.shirt % Self.shirtColors.count]
        let skin = Self.skinTones[lead.skin % Self.skinTones.count]
        let px = cx + 8, py = cy + 14
        let poleSwing = Int(sin(t * 0.08) * 6)
        fb.fline(px + 2, py, px + 16 + poleSwing, py + 20, C(0x8A6A48))
        fb.fline(px + 3, py, px + 17 + poleSwing, py + 20, C(0x6A4A30))
        fb.fcircle(px + 17 + poleSwing, py + 21, 3, C(0xC8E4F4), filled: false)
        fellipse(fb, px, py, 5, 3, shirt)
        fb.fcircle(px, py - 1, 3, skin)
        if lead.hat == 1 { fb.fcircle(px, py - 1, 4, C(0x6A4A30)); fb.fcircle(px, py - 1, 2, C(0x4A3020)) }
        else if lead.hat == 2 { fb.fcircle(px, py - 1, 3, mix(shirt, C(0xFFFFFF), 0.5)) }
        else { fb.fcircle(px, py - 1, 2, Self.hairColors[lead.hair % Self.hairColors.count]) }
    }

    func drawRaftHUD(_ fb: WCanvas) {
        fb.ffill(0, 0, 640, 32, panelBG)
        fb.ffill(0, 32, 640, 2, C(0x8A5A34))
        let river = atLandmark.map { Self.landmarks[$0].name.capitalized } ?? "the river"
        let label = fb.textWidth(river) < 120 ? fb.textWidth("Floating across") : -4
        if label > 0 { fb.text("Floating across", 6, 4, panelLab) }
        fb.text(river, 6 + label + 8, 4, panelVal)
        // Progress toward the far bank, between the title and the knock counter.
        let textEnd = (6 + label + 8 + fb.textWidth(river)) * 2
        let knocksStart = (280 - fb.textWidth("Knocks")) * 2
        let barX = textEnd + 16, barW = max(40, knocksStart - 16 - barX)
        fb.ffill(barX, 12, barW, 6, C(0x4A3A2E))
        let pw = min(barW, rTimer * barW / Self.raftLength)
        fb.ffill(barX, 12, pw, 6, C(0x5FA8E0))
        fb.ffill(barX + pw - 3, 9, 7, 12, C(0x8A5A34)); fb.ffill(barX + pw - 2, 10, 5, 6, C(0xF2EAD8))
        // Knocks left before the wagon tips.
        fb.textRight("Knocks", 280, 4, panelLab)
        for k in 0..<3 {
            let x = 572 + k * 20
            let broken = k < rHits
            fb.ffill(x, 8, 14, 14, broken ? C(0x5A2A22) : C(0x8A5A34))
            fb.ffill(x + 1, 9, 12, 3, broken ? C(0x7A3A2A) : C(0xA8703F))
            if broken {
                fb.fline(x + 2, 10, x + 11, 20, C(0xE8705A)); fb.fline(x + 11, 10, x + 2, 20, C(0xE8705A))
            }
        }
        if rTimer < 180 {
            fb.ffillBlend(0, 448, 640, 32, C(0x000000), 0.45)
            fb.textCentered("Steer around rocks and logs with the arrows or the mouse", 160, 228, C(0xFFFFFF), shadow: C(0x000000))
        }
    }
}
