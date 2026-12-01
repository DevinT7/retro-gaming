import Foundation

/// Hunting and river-rafting action segments for Westbound.
extension Westbound {

    // MARK: Hunting

    /// Terrain style for the hunting ground: 0 prairie, 1 desert, 2 foothills, 3 forest; snow on top in winter.
    var huntTerrain: Int { [0, 1, 2, 3, 3][region] }

    func startHunt() {
        hx = 160; hy = 130; hfx = 0; hfy = -1
        animals = []; shots = []; floats = []
        huntTimer = 0; huntMeat = 0; shotCooldown = 0; huntSpawn = 30
        trees = []
        let terrain = huntTerrain
        var tries = 0
        let count = terrain == 3 ? 15 : 11
        while trees.count < count && tries < 400 {
            tries += 1
            let x = Int.random(in: 16...304), y = Int.random(in: 32...218)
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
        animals.append(Animal(x: fromLeft ? -20 : 340, y: Double.random(in: 36...214), vx: fromLeft ? speed : -speed, vy: 0,
                              kind: k, hp: sp.hp, turn: Int.random(in: 20...60)))
    }

    func updateHunt(_ p1: PadInput) {
        huntTimer += 1
        shotCooldown = max(0, shotCooldown - 1)
        let dx = p1.dx, dy = p1.dy
        if dx != 0 || dy != 0 {
            hfx = dx; hfy = dy
            let k = (dx != 0 && dy != 0) ? 0.7071 : 1.0
            let nx = (hx + Double(dx) * 1.4 * k).clamped(6, 314)
            let ny = (hy + Double(dy) * 1.4 * k).clamped(24, 222)
            if !blocked(nx, ny) { hx = nx; hy = ny }
            else if !blocked(nx, hy) { hx = nx }
            else if !blocked(hx, ny) { hy = ny }
        }
        if (p1.p(.a) || p1.p(.b)) && shotCooldown == 0 {
            if inv[G.ammo] > 0 {
                inv[G.ammo] -= 1
                shotCooldown = 14
                let k = (hfx != 0 && hfy != 0) ? 0.7071 : 1.0
                let vx = Double(hfx) * 5 * k, vy = Double(hfy) * 5 * k
                shots.append(Shot(x: hx + vx * 1.4, y: hy - 2 + vy * 1.4, vx: vx, vy: vy))
                particles.burst(hx + vx * 2, hy - 2 + vy * 2, count: 4, colors: [C(0xD8D8D8), C(0xFFFFFF)], speed: 0.6, life: 14)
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
            if animals[i].y < 30 || animals[i].y > 220 {
                animals[i].vy = -animals[i].vy
                animals[i].y = animals[i].y.clamped(30, 220)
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
                particles.burst(s.x, s.y, count: 4, colors: [C(0x8A5A34), C(0xC9A877)], speed: 1, life: 12)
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
                        floats.append((x: animals[i].x, y: animals[i].y - 8, text: "+\(sp.meat) LBS", life: 60))
                        ctx.sfx(Self.sHit)
                    } else {
                        animals[i].vx *= 1.4
                        ctx.sfx([T(.square(0.5), 500, 300, 0.05, vol: 0.1)])
                    }
                    particles.burst(s.x, s.y, count: 6, colors: [C(0xEAD4AA), C(0xC9A877)], speed: 1.2, life: 14)
                    break
                }
            }
            if !hit { keep.append(s) }
        }
        shots = keep

        if inv[G.ammo] == 0 && shots.isEmpty && huntTimer < Self.huntLength - 90 { huntTimer = Self.huntLength - 90 }
        if p1.startPressed || huntTimer >= Self.huntLength { endHunt() }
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

    func drawHunt(_ fb: Framebuffer) {
        let terrain = huntTerrain
        var (g1, g2): (UInt32, UInt32)
        switch terrain {
        case 1: (g1, g2) = (C(0xD8BC7A), C(0xB89A5A))
        case 2: (g1, g2) = (C(0x8FA35B), C(0x6B7F45))
        case 3: (g1, g2) = (C(0x4E7A44), C(0x3A6034))
        default: (g1, g2) = (C(0x6DBF4F), C(0x4E9A3E))
        }
        if snowCover { g1 = mix(g1, C(0xF0F4F8), 0.8); g2 = mix(g2, C(0xC8D0DA), 0.6) }
        fb.clear(g1)
        for k in 0..<160 {
            let x = (k * 89) % 316, y = 16 + (k * 47 + k * k) % 210
            fb.fill(x, y, 3, 1, g2); fb.set(x + 1, y - 1, g2)
        }
        for tr in trees where tr.kind == 1 {
            fb.circle(tr.x, tr.y, tr.r, C(0x7A7A80)); fb.circle(tr.x - 2, tr.y - 2, tr.r - 3, C(0xA0A0A8))
            if snowCover { fb.fill(tr.x - 3, tr.y - tr.r, 6, 2, C(0xF4F6FA)) }
        }
        for a in animals where a.dead { drawAnimal(fb, a) }
        for a in animals where !a.dead { drawAnimal(fb, a) }
        drawHunter(fb)
        for s in shots { fb.fill(Int(s.x), Int(s.y), 2, 2, gold) }
        for tr in trees where tr.kind != 1 {
            switch tr.kind {
            case 2: drawPine(fb, tr.x, tr.y + 8, 22, snow: snowCover)
            case 3:
                fb.fill(tr.x - 1, tr.y - 8, 3, 14, C(0x4E8A44)); fb.fill(tr.x - 5, tr.y - 3, 4, 2, C(0x4E8A44)); fb.fill(tr.x - 5, tr.y - 6, 1, 4, C(0x4E8A44))
                fb.fill(tr.x + 2, tr.y - 1, 3, 2, C(0x4E8A44)); fb.fill(tr.x + 4, tr.y - 5, 1, 5, C(0x4E8A44))
            default:
                fb.fill(tr.x - 1, tr.y + 3, 3, 7, C(0x5A3A2A))
                let leaf: UInt32 = isAutumn ? C(0xC88A30) : C(0x2E5A34)
                fb.circle(tr.x, tr.y, tr.r, leaf)
                fb.circle(tr.x - 2, tr.y - 2, tr.r - 3, isAutumn ? C(0xE8A848) : C(0x3E7A44))
                if snowCover { fb.fill(tr.x - 4, tr.y - tr.r, 8, 2, C(0xF4F6FA)) }
            }
        }
        for f in floats { fb.textCentered(f.text, Int(f.x), Int(f.y), C(0xFFFFFF), shadow: C(0x000000)) }
        if snowCover && precip > 0 { drawWeather(fb, H: 228) }

        fb.fill(0, 0, 320, 14, panelBG)
        fb.text("BULLETS \(inv[G.ammo])", 6, 4, inv[G.ammo] == 0 ? C(0xE8705A) : panelVal)
        fb.textCentered("MEAT \(huntMeat) LBS", 160, 4, gold)
        fb.textRight("TIME \(max(0, (Self.huntLength - huntTimer) / 60))", 314, 4, panelVal)
        fb.fill(0, 228, 320, 12, panelBG)
        if inv[G.ammo] == 0 { fb.textCentered("OUT OF BULLETS!", 160, 230, C(0xE8705A)) }
        else { fb.textCentered("D-PAD: MOVE/AIM   A: SHOOT   START: GO BACK", 160, 230, panelLab) }
    }

    func drawHunter(_ fb: Framebuffer) {
        let x = Int(hx), y = Int(hy)
        let look = party.first(where: \.alive)?.look ?? Look()
        let k = (hfx != 0 && hfy != 0) ? 0.7071 : 1.0
        fb.line(x, y - 4, x + Int(Double(hfx) * 10 * k), y - 4 + Int(Double(hfy) * 10 * k), C(0x3A2418))
        drawPerson(fb, x - 3, y + 6, look, step: (huntTimer / 8) % 2, left: hfx <= 0)
    }

    func drawAnimal(_ fb: Framebuffer, _ a: Animal) {
        let sp = Self.animalSpec[a.kind]
        let x = Int(a.x) - sp.w / 2, y = Int(a.y) - sp.h / 2
        let left = a.vx < 0
        let legStep = a.dead ? 0 : (ctx.frame / 5) % 2
        let body: UInt32
        switch a.kind {
        case 0: body = snowCover ? C(0xE8E8EC) : C(0x9A8A78)
        case 1: body = C(0x8A6A48)
        case 2: body = C(0xB88050)
        case 3: body = C(0x8A5A34)
        default: body = C(0x4A3020)
        }
        let c = a.dead ? dim(body, 0.6) : body
        let hw = max(3, sp.w / 4)
        let hx0 = left ? x : x + sp.w - hw
        switch a.kind {
        case 0:
            fb.fill(x + 1, y + 2, sp.w - 2, sp.h - 2, c)
            fb.fill(hx0, y + 1, 3, 3, c)
            if !a.dead { fb.fill(hx0 + 1, y - 2, 1, 3, c) }
            fb.set(left ? x + sp.w - 1 : x, y + 2, C(0xFFFFFF))
        case 1:
            fb.fill(x, y + 1, sp.w, sp.h - 2, c)
            fb.fill(hx0, y, 2, 2, C(0x3A2418))
            fb.set(x + sp.w / 2, y + 2, C(0xEAD4AA))
        default:
            let bodyH = sp.h * 5 / 9
            fb.fill(x + 1, y + 2, sp.w - 2, bodyH, c)
            if a.kind == 4 { fb.fill(left ? x + 2 : x + sp.w / 2 - 2, y, sp.w / 2, 4, dim(c, 0.85)) }
            if a.kind == 2 { fb.fill(left ? x + sp.w - 3 : x + 1, y + 3, 2, 2, C(0xF4F0E8)) }
            fb.fill(hx0, y, hw, sp.h / 3 + 1, c)
            if a.kind == 3 && !a.dead {
                let ax = left ? hx0 : hx0 + hw - 1
                fb.fill(ax, y - 4, 1, 4, C(0xD8C8A8)); fb.fill(ax - 1, y - 4, 3, 1, C(0xD8C8A8))
            }
            if a.kind == 4 { fb.set(left ? hx0 : hx0 + hw - 1, y - 1, C(0xEAD4AA)) }
            if !a.dead {
                let ly = y + 2 + bodyH
                let lh = sp.h - bodyH - 2
                for (i, lx) in [x + 2, x + 4, x + sp.w - 5, x + sp.w - 3].enumerated() {
                    fb.fill(lx, ly, 1, max(1, lh - ((i + legStep) % 2)), dim(c, 0.7))
                }
            }
        }
    }

    // MARK: Rafting

    func riverCenter(_ y: Double) -> Double { 160 + sin((rScroll - y) * 0.011) * 38 }
    func riverHalf(_ y: Double) -> Double { 88 + sin((rScroll - y) * 0.023 + 1) * 14 }

    func startRaft() {
        rHits = 0; rTimer = 0; rInv = 0; rScroll = 0; obst = []
        ry = 180
        rx = riverCenter(ry)
        go(.raft)
    }

    func updateRaft(_ p1: PadInput) {
        rTimer += 1
        rScroll += 2.4
        rInv = max(0, rInv - 1)
        let remaining = Self.raftLength - rTimer
        rx += Double(p1.dx) * 1.9 + sin(Double(rTimer) * 0.03) * 0.4
        ry = (ry + Double(p1.dy) * 1.2).clamped(110, 205)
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

    func drawRaft(_ fb: Framebuffer) {
        let bank: UInt32 = snowCover ? C(0xDCE4EA) : C(0x4E9A44)
        fb.clear(bank)
        for y in 0..<240 {
            let c = riverCenter(Double(y)), hw = riverHalf(Double(y))
            let l = Int(c - hw), w = Int(hw * 2)
            fb.fill(l - 3, y, w + 6, 1, C(0xD8C08A))
            fb.fill(l, y, w, 1, C(0x2F7FC0))
        }
        for k in 0..<50 {
            let yy = (k * 37 + Int(rScroll)) % 260 - 10
            let c = riverCenter(Double(yy)), hw = riverHalf(Double(yy))
            fb.fill(Int(c + sin(Double(k) * 1.7) * hw * 0.8), yy, 5, 1, C(0x8CC4EE))
        }
        for k in 0..<14 {
            let yy = (k * 53 + Int(rScroll)) % 280 - 20
            let c = riverCenter(Double(yy)), hw = riverHalf(Double(yy))
            drawPine(fb, Int(c - hw) - 18 - (k % 3) * 10, yy, 14 + (k % 3) * 3, snow: snowCover)
            drawPine(fb, Int(c + hw) + 16 + (k % 4) * 8, yy + 20, 12 + (k % 2) * 4, snow: snowCover)
        }
        let remaining = Self.raftLength - rTimer
        let shore = Int(ry - 14 - Double(remaining) * 2.4)
        if shore > 0 {
            fb.fill(0, 0, 320, shore, bank)
            fb.fill(0, shore - 3, 320, 3, C(0xD8C08A))
        }
        for o in obst {
            let x = Int(o.x), y = Int(o.y)
            if o.log {
                fb.fill(x - 17, y - 4, 34, 8, C(0x7A4A28)); fb.fill(x - 17, y - 4, 34, 2, C(0xA8703F))
                fb.fill(x - 17, y - 4, 3, 8, C(0xEAD4AA)); fb.fill(x + 14, y - 4, 3, 8, C(0xEAD4AA))
            } else {
                fb.circle(x, y + 1, 9, C(0xC8E4F4), filled: false)
                fb.circle(x, y, 7, C(0x6A6A72)); fb.circle(x - 2, y - 2, 4, C(0x9A9AA2))
            }
        }
        if rInv == 0 || (rInv / 4) % 2 == 0 {
            let x = Int(rx), y = Int(ry)
            fb.fill(x - 12, y - 9, 24, 18, C(0x8A5A34))
            for k in 0..<4 { fb.fill(x - 12, y - 9 + k * 5, 24, 1, C(0x5E3A20)) }
            fb.fill(x - 8, y - 6, 16, 12, C(0xF2EAD8))
            for k in 0..<3 { fb.fill(x - 8, y - 5 + k * 5, 16, 1, C(0xD8CBB0)) }
            fb.fill(x - 14, y + 7, 28, 2, C(0xC8E4F4))
            if let lead = party.first(where: \.alive) {
                fb.fill(x + 9, y + 2, 3, 3, Self.shirtColors[lead.look.shirt % Self.shirtColors.count])
                fb.fill(x + 9, y, 3, 2, Self.skinTones[lead.look.skin % Self.skinTones.count])
            }
        }
        fb.fill(0, 0, 320, 14, panelBG)
        fb.text("FLOATING ACROSS", 6, 4, panelLab)
        fb.textRight("KNOCKS \(rHits)/3", 314, 4, rHits > 0 ? C(0xE8705A) : panelVal)
        let pw = min(100, rTimer * 100 / Self.raftLength)
        fb.fill(110, 5, 100, 5, C(0x4A3A2E)); fb.fill(110, 5, pw, 5, C(0x8FD36A))
        if rTimer < 150 { fb.textCentered("STEER AROUND ROCKS AND LOGS!", 160, 226, C(0xFFFFFF), shadow: C(0x000000)) }
    }
}
