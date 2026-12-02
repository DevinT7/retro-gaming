import Foundation

enum CRRender {
    /// The painted mountain sunset behind the title screen.
    static func titleVista() -> Img {
        let W = CinderRidge.W, H = CinderRidge.H
        var im = Img(W, H)
        let horizon = 214
        let stops: [(Double, UInt32)] = [(0, hexC(0x1E2250)), (0.35, hexC(0x5A3A78)), (0.62, hexC(0xC05878)), (0.82, hexC(0xF0905A)), (1.0, hexC(0xF8D890))]
        func sky(_ y: Int) -> UInt32 {
            let k = Double(y) / Double(horizon)
            for i in 0..<(stops.count - 1) where k <= stops[i + 1].0 {
                let a = stops[i], b = stops[i + 1]
                return lerpC(a.1, b.1, Int((k - a.0) / (b.0 - a.0) * 256))
            }
            return stops.last!.1
        }
        for y in 0..<H { let c = sky(min(y, horizon)); for x in 0..<W { im.px[y * W + x] = c } }
        // Sun with halo
        let sunX = 420.0, sunY = 196.0
        for y in 100..<horizon {
            for x in 300..<540 {
                let d = hypot(Double(x) - sunX, Double(y) - sunY)
                if d < 30 { im.px[y * W + x] = lerpC(hexC(0xFFF4C8), hexC(0xFFE090), Int(d / 30 * 200)) }
                else if d < 110 { im.px[y * W + x] = lerpC(im.px[y * W + x], hexC(0xFFD890), Int((1 - d / 110) * (1 - d / 110) * 150)) }
            }
        }
        // A few streaky clouds
        for (cy, cx, len) in [(70, 120, 180), (96, 380, 220), (140, 60, 140), (126, 520, 120)] {
            for x in cx..<min(W, cx + len) {
                let k = Double(x - cx) / Double(len)
                let th = Int(3 * sin(k * .pi)) + 1
                for yy in 0..<th { im.px[(cy + yy) * W + x] = lerpC(im.px[(cy + yy) * W + x], hexC(0xF8B8A0), 90) }
            }
        }
        // Mountain layers, far to near
        let layers: [(base: Double, amp: Double, freq: Double, color: UInt32, trees: Bool)] = [
            (200, 50, 0.006, hexC(0xB0607A), false), (222, 40, 0.009, hexC(0x8A4A6E), false),
            (246, 34, 0.012, hexC(0x5E3660), true), (276, 30, 0.016, hexC(0x3A2448), true), (318, 24, 0.02, hexC(0x1E1428), true),
        ]
        var lakeTop = 0
        for (li, L) in layers.enumerated() {
            var heights = [Int](repeating: H, count: W)
            for x in 0..<W {
                let n = Noise.fbm(Double(x) * L.freq, Double(li) * 3.7, 300 + li, octaves: 4)
                heights[x] = Int(L.base - L.amp * (n - 0.3) * 2)
            }
            if L.trees {
                var rng = SeededRNG(UInt64(li * 77 + 5))
                var x = 0
                while x < W {
                    let h = Int.random(in: (6 + li * 3)...(12 + li * 5), using: &rng)
                    let w = h / 2 + 1
                    let top = heights[min(W - 1, x)] - h
                    for dy in 0..<h {
                        let half = (dy * w) / h
                        for xx in (x - half)...(x + half) where xx >= 0 && xx < W { heights[xx] = min(heights[xx], top + dy) }
                    }
                    x += Int.random(in: max(3, w - 1)...(w + 4), using: &rng)
                }
            }
            for x in 0..<W {
                for y in max(0, heights[x])..<H {
                    // Haze toward the bottom of each layer's top edge
                    let k = Double(y - heights[x]) / 60
                    im.px[y * W + x] = lerpC(lerpC(L.color, sky(horizon), 60 - li * 12), shade(L.color, 0.8), Int(min(1, k) * 120))
                }
            }
            if li == 2 {
                // The lookout tower on a peak
                var bestX = 120, bestH = H
                for x in 80..<240 where heights[x] < bestH { bestH = heights[x]; bestX = x }
                let c = shade(L.color, 0.7)
                let baseY = bestH + 2, topY = baseY - 46
                for y in topY..<baseY {
                    let k = Double(y - topY) / Double(baseY - topY)
                    let spread = Int(4 + k * 6)
                    im.set(bestX - spread, y, c); im.set(bestX + spread, y, c)
                    if (y - topY) % 9 == 0 { for x in (bestX - spread)...(bestX + spread) { im.set(x, y, c) } }
                }
                im.fill(bestX - 8, topY - 10, 17, 10, c)
                im.fill(bestX - 6, topY - 8, 13, 4, hexC(0xFFD890))
                im.fill(bestX - 10, topY - 13, 21, 3, c)
                im.fill(bestX - 7, topY - 15, 15, 2, c)
            }
            if li == 3 { lakeTop = 300 }
        }
        // Lake reflecting the sky between the last two layers
        _ = lakeTop
        // Foreground framing pines
        for (x0, h) in [(10, 210), (52, 170), (590, 230), (626, 190), (560, 150)] {
            let w = h / 3
            for dy in 0..<h {
                let y = H - h + dy
                let half = (dy * w) / h / 2 + Int(sin(Double(dy) * 0.6) * 2)
                for x in (x0 - half)...(x0 + half) where x >= 0 && x < W && y >= 0 { im.px[y * W + x] = hexC(0x120C18) }
            }
        }
        return im
    }
}

extension CinderRidge {
    // MARK: Ambient light

    func ambientLight() -> (Double, Double, Double) {
        guard let map else { return (1, 1, 1) }
        if map.dark { return (0.07, 0.07, 0.11) }
        let keys: [(Double, (Double, Double, Double))] = [
            (0, (0.20, 0.24, 0.42)), (5, (0.22, 0.26, 0.44)), (6.5, (0.78, 0.64, 0.68)), (8, (1.0, 0.98, 0.94)),
            (16, (1.0, 0.97, 0.9)), (18, (1.06, 0.82, 0.62)), (19.5, (0.78, 0.52, 0.56)), (20.75, (0.32, 0.33, 0.54)), (24, (0.20, 0.24, 0.42)),
        ]
        let h = minutes / 60
        var a = keys[0].1
        for i in 0..<(keys.count - 1) where h >= keys[i].0 && h <= keys[i + 1].0 {
            let k = (h - keys[i].0) / (keys[i + 1].0 - keys[i].0)
            let p = keys[i].1, q = keys[i + 1].1
            a = (p.0 + (q.0 - p.0) * k, p.1 + (q.1 - p.1) * k, p.2 + (q.2 - p.2) * k)
        }
        if flag("fire") && !flag("healed") {
            let f = 0.9 + sin(Double(t) * 0.07) * 0.04
            a = (0.95 * f, 0.55 * f, 0.42 * f)
        }
        if raining { a = (a.0 * 0.55, a.1 * 0.6, a.2 * 0.7) }
        if ex.weather == 3 && raining { a = (a.0 * 0.85, a.1 * 0.85, a.2 * 0.9) }
        if fogA > 0.05 { a = (a.0 * (1 - fogA * 0.1) + fogA * 0.08, a.1 * (1 - fogA * 0.1) + fogA * 0.08, a.2 * (1 - fogA * 0.05) + fogA * 0.1) }
        if map.interior {
            let bright = (a.0 + a.1 + a.2) / 3
            if bright < 0.7 { a = (0.8, 0.68, 0.56) } else { a = (1.1, 1.06, 1.0) }
        }
        return a
    }

    // MARK: World

    func drawPlay(_ cv: CRCanvas) {
        guard let map else { cv.clear(hexC(0)); return }
        let W = CinderRidge.W, H = CinderRidge.H
        let shx = shake > 0 ? Double.random(in: -shake...shake) : 0, shy = shake > 0 ? Double.random(in: -shake...shake) : 0
        let sx = Int((camX - Double(W) / 2 + shx).rounded()), sy = Int((camY - Double(H) / 2 + shy).rounded())
        map.ground.withUnsafeBufferPointer { g in
            cv.copyRegion(from: g.baseAddress!, srcW: map.w, srcH: map.h, sx: sx, sy: sy, outside: map.outside)
        }
        animateWater(cv, sx, sy)

        // Gather drawables
        enum D { case obj(Int), npc(Int), enemy(Int), player, drop(Int), animal(Int) }
        var list: [(Double, D)] = []
        let vis = map.objects(inX: sx, sy, sx + W, sy + H, margin: 210)
        for i in vis {
            let o = map.objects[i]
            guard o.alive else { continue }
            if let img = o.img {
                if Int(o.y) - img.h > sy + H + 4 || Int(o.y) < sy - 4 || o.drawX > sx + W || o.drawX + img.w < sx { continue }
            } else if !(o.kind == .spring || o.kind == .waterfall || o.kind == .wheel || o.kind == .floorboard || o.kind == .gateBar || o.kind == .lockDoor
                        || o.kind == .plate || o.kind == .brazier || o.kind == .crystal || o.kind == .blockO || o.kind == .blockB || o.kind == .target
                        || o.kind == .boards || o.kind == .smallFire || o.kind == .telescope || o.kind == .locket || o.kind == .drawbridge || o.kind == .mineLamp) { continue }
            if o.img == nil && (abs(Int(o.x) - sx - W / 2) > W / 2 + 60 || abs(Int(o.y) - sy - H / 2) > H / 2 + 80) { continue }
            list.append((o.y, .obj(i)))
        }
        for (i, n) in npcs.enumerated() { list.append((n.y, .npc(i))) }
        for (i, e) in enemies.enumerated() where !e.dead { list.append((e.y + (e.kind == .cinderfly ? 14 : 0), .enemy(i))) }
        for (i, d) in drops.enumerated() { list.append((d.y, .drop(i))) }
        for (i, a) in animals.enumerated() { list.append((a.kind == .bird && a.state == 2 ? a.y + 400 : a.y, .animal(i))) }
        list.append((player.y, .player))
        list.sort { $0.0 < $1.0 }

        // Shadows first
        for (_, d) in list {
            switch d {
            case .obj(let i):
                let o = map.objects[i]
                guard let img = o.img else { continue }
                let x = Int(o.x) - sx, y = Int(o.y) - sy
                switch o.kind {
                case .tree, .deadTree: cv.shadow(x + 5, y - 1, img.w / 2 - 2, 6, 80)
                case .building: cv.shadow(x + 4, y - 2, img.w / 2 + 6, 9, 70)
                case .tower: cv.shadow(x + 10, y - 2, img.w / 2 + 8, 10, 80)
                case .rock, .bush, .berry, .prop, .chest: cv.shadow(x + 2, y - 1, img.w / 2, 3, 60)
                case .heartwood: cv.shadow(x + 12, y - 6, 86, 22, 90)
                default: break
                }
            case .npc(let i): cv.shadow(Int(npcs[i].x) - sx, Int(npcs[i].y) - sy, 7, 3, 80)
            case .enemy(let i):
                let e = enemies[i]
                let r = e.kind == .warden ? 34 : (e.kind == .boar ? 13 : 7)
                cv.shadow(Int(e.x) - sx, Int(e.y) - sy, r, max(3, r / 3), e.kind == .cinderfly ? 50 : 80)
            case .player:
                if map.terAt(Int(player.x), Int(player.y)) != .shallow { cv.shadow(Int(player.x) - sx, Int(player.y) - sy, 7, 3, 90) }
            case .drop, .animal: break
            }
        }
        // Ember rain markers sit on the ground
        for r in rains where r.t > 0 {
            let k = 1 - Double(r.t) / 90
            cv.ellipseA(Int(r.x) - sx, Int(r.y) - sy, Int(6 + k * 10), Int(3 + k * 5), hexC(0x200800), Int(60 + k * 100))
            if r.t % 10 < 5 { cv.ellipseA(Int(r.x) - sx, Int(r.y) - sy, Int(4 + k * 8), Int(2 + k * 4), hexC(0xF07A2A), 60) }
        }

        let S = CRSprites.shared
        for (_, d) in list {
            switch d {
            case .obj(let i): drawObject(cv, map.objects[i], sx, sy)
            case .npc(let i): drawNPC(cv, npcs[i], sx, sy)
            case .enemy(let i): drawEnemy(cv, enemies[i], sx, sy)
            case .drop(let i):
                let dr = drops[i]
                if dr.t > 700 && (dr.t / 4) % 2 == 0 { continue }
                let bob = Int(sin(Double(dr.t) * 0.15) * 2)
                cv.blit(S.smallHeart, Int(dr.x) - sx - 4, Int(dr.y) - sy - 12 + bob)
            case .player: drawPlayer(cv, sx, sy)
            case .animal(let i): drawAnimal(cv, animals[i], sx, sy)
            }
        }
        // Falling embers of the ember rain
        for r in rains where r.t > 0 && r.t < 22 {
            let fall = Double(r.t) * 9
            let x = Int(r.x) - sx + Int(fall * 0.3), y = Int(r.y) - sy - Int(fall)
            cv.glow(x, y, 10, hexC(0xF07A2A), 200)
            cv.circle(x, y, 3, hexC(0xFFE08A))
        }
        drawSquatch(cv, sx, sy)
        for p in projs {
            let x = Int(p.x) - sx, y = Int(p.y) - sy
            if p.friendly { cv.circle(x, y, 2, hexC(0x3A3430)); cv.set(x - 1, y - 1, hexC(0xB8B0A0)); continue }
            cv.glow(x, y, 9, hexC(0xF07A2A), 220)
            cv.circle(x, y, 3, hexC(0xFFD060)); cv.set(x, y, hexC(0xFFFFFF))
        }
        drawParticles(cv, sx, sy, front: true)
        drawFishingWorld(cv, sx, sy)
        applyLighting(cv, sx, sy)
        if raining && !map.interior { drawRain(cv) }
        drawWeatherOverlay(cv)
        capturePhoto(cv)
        if flag("fire") && !flag("healed") && map.id == "world" {
            for y in 0..<60 { cv.fillA(0, y, W, 1, hexC(0x7A2A1A), (60 - y) * 2) }
        }
    }

    func drawObject(_ cv: CRCanvas, _ o: CRObj, _ sx: Int, _ sy: Int) {
        if drawExtraObject(cv, o, sx, sy) { return }
        let x = o.drawX - sx, y = o.drawY - sy
        switch o.kind {
        case .tree, .deadTree:
            guard let img = o.img else { return }
            let pxs = player.x - Double(sx), pys = player.y - Double(sy)
            var target = 256
            if player.y < o.y - 2 && pxs > Double(x + 4) && pxs < Double(x + img.w - 4) && pys - 10 > Double(y) && pys - 10 < Double(y + img.h - 12) { target = 110 }
            o.fadeA += (target - o.fadeA) / 6 + (target > o.fadeA ? 1 : (target < o.fadeA ? -1 : 0))
            // A gust rolls across the forest: each canopy leans one pixel as the wave passes, then settles.
            var shift = 0
            if o.kind == .tree {
                let w = sin(Double(t) * 0.011 - o.x * 0.0042 - o.y * 0.0017)
                shift = w > 0.78 ? 1 : (w < -0.92 ? -1 : 0)
            }
            cv.blitCanopy(img, x, y, shift: shift, pivotRow: img.h - 12, alpha: o.fadeA, flip: o.flip)
        case .tuft:
            guard let img = o.img else { return }
            let near = abs(player.x - o.x) < 10 && abs(player.y - o.y) < 6
            let w = sin(Double(t) * 0.02 - o.x * 0.006)
            let shift = near ? (player.x < o.x ? 1 : -1) : (w > 0.7 ? 1 : 0)
            cv.blitCanopy(img, x, y, shift: shift, pivotRow: img.h - 3)
        case .building, .tower:
            guard let img = o.img else { return }
            cv.blit(img, x, y)
            let a = ambientLight()
            let dark = 1 - (a.0 + a.1 + a.2) / 3
            if dark > 0.25 {
                for w in o.windows {
                    cv.fillA(x + w.x, y + w.y, w.w, w.h, hexC(0xFFD890), Int(min(1, (dark - 0.25) * 2.5) * 220))
                }
            }
        case .campfire:
            guard let img = o.img else { return }
            cv.blit(img, x, y)
            let cx = Int(o.x) - sx, cy = Int(o.y) - sy - 6
            for i in 0..<6 {
                let fl = sin(Double(t) * 0.3 + Double(i) * 1.7)
                let h = 5 + Int((fl + 1) * 3)
                let fx = cx - 5 + i * 2
                for k in 0..<h {
                    let c = k < 2 ? hexC(0xFFF0A0) : (k < h / 2 ? hexC(0xFFC040) : hexC(0xF0602A))
                    cv.set(fx + Int(sin(Double(t + k * 3) * 0.2)), cy - k, c)
                }
            }
            if t % 10 == 0 { parts.append(Part(x: o.x + Double.random(in: -3...3), y: o.y - 14, vx: 0.1, vy: -0.4, life: 90, max: 90, color: hexC(0x6A6460), kind: 4)) }
        case .wheel:
            let f = wheelFrames[(t / 7) % wheelFrames.count]
            cv.blit(f, Int(o.x) - sx - f.w / 2, Int(o.y) - sy - f.h + 6)
            if t % 6 == 0 { parts.append(Part(x: o.x + Double.random(in: -14...14), y: o.y + 2, vx: 0, vy: -0.2, life: 20, max: 20, color: hexC(0xE8F8FF), kind: 5)) }
        case .flag:
            guard let img = o.img else { return }
            cv.blit(img, x, y)
            for fy in 0..<10 {
                for fx in 0..<18 {
                    let wave = Int(sin(Double(t) * 0.12 - Double(fx) * 0.5) * 1.5)
                    var c = fy < 5 ? hexC(0x3E6A44) : hexC(0x2E5234)
                    if fx > 6 && fx < 11 && fy > 2 && fy < 7 { c = hexC(0xE8D070) }
                    cv.set(x + 5 + fx, y + 2 + fy + (fx > 2 ? wave : 0), c)
                }
            }
        case .spring:
            let cx = Int(o.x) - sx, cy = Int(o.y) - sy - 30
            for i in 0..<6 {
                let a = Double(t) * 0.02 + Double(i)
                let r = 20 + sin(Double(t) * 0.03 + Double(i) * 2) * 10
                let px = cx + Int(cos(a) * r * 1.6), py = cy + Int(sin(a) * r * 0.6)
                cv.glow(px, py, 5, hexC(0x90E0FF), 160)
            }
        case .page, .seed:
            guard let img = o.img else { return }
            let bob = Int(sin(Double(t) * 0.08 + o.x) * 2)
            cv.glow(Int(o.x) - sx, Int(o.y) - sy - 8 + bob, 16, o.kind == .seed ? hexC(0x80FF80) : hexC(0xFFF0C0), 90)
            cv.blit(img, x, y + bob - 2)
        case .thicket:
            guard let img = o.img else { return }
            cv.blit(img, x, y)
            for i in 0..<4 {
                let px = x + 4 + (i * 7 + t / 6) % (img.w - 6), py = y + 4 + (i * 5) % (img.h - 6)
                if (t / 5 + i) % 3 == 0 { cv.glow(px, py, 4, hexC(0xFF9040), 200) }
            }
        case .heartwood:
            guard let img = o.img else { return }
            let target = (player.y < o.y - 20 && abs(player.x - o.x) < 70 && player.y > o.y - 170) ? 150 : 256
            o.fadeA += (target - o.fadeA) / 6 + (target > o.fadeA ? 1 : (target < o.fadeA ? -1 : 0))
            let w = sin(Double(t) * 0.006)
            cv.blitCanopy(img, x, y, shift: w > 0.8 ? 1 : (w < -0.8 ? -1 : 0), pivotRow: 110, alpha: o.fadeA)
            if !flag("healed") && t % 6 == 0 {
                parts.append(Part(x: o.x + Double.random(in: -70...70), y: o.y - Double.random(in: 80...170), vx: 0, vy: -0.3, life: 80, max: 80, color: hexC(0xF07A2A), kind: 1))
            } else if flag("healed") && t % 8 == 0 {
                parts.append(Part(x: o.x + Double.random(in: -70...70), y: o.y - Double.random(in: 60...170), vx: 0, vy: 0.2, life: 90, max: 90, color: hexC(0xFFF0A0), kind: 5))
            }
        case .door, .waterfall, .floorboard:
            if o.kind == .floorboard && o.alive {
                let fx = Int(o.x) - sx, fy = Int(o.y) - sy
                cv.fill(fx - 10, fy - 3, 20, 5, hexC(0x8A6440)); cv.fill(fx - 10, fy - 3, 20, 1, hexC(0x5A3A22)); cv.set(fx + 8, fy - 1, hexC(0xC8C8C8))
            }
        default:
            guard let img = o.img else { return }
            cv.blit(img, x, y, flip: o.flip)
        }
    }

    func drawNPC(_ cv: CRCanvas, _ n: NPC, _ sx: Int, _ sy: Int) {
        let x = Int(n.x) - sx, y = Int(n.y) - sy
        if n.dog {
            let img = CRArtFX.dog(dir: n.dir == 3 ? 3 : 2, frame: n.moving ? Int(n.anim) % 2 : 0)
            cv.blit(img, x - 11, y - 15)
            return
        }
        guard let look = CRStory.looks[n.id] else { return }
        let frames = CRSprites.shared.person(n.id, look)
        let f = n.moving ? Int(n.anim * 1.4) % 4 : 0
        let img = frames[n.dir][f]
        if n.sit {
            cv.blit(img, x - 9, y - 23)
            if n.id == "abe" {
                // Fishing rod and line out over the lake
                cv.line(x - 5, y - 10, x - 34, y - 34, hexC(0x5A3A22))
                let bob = Int(sin(Double(t) * 0.05) * 1.5)
                cv.line(x - 34, y - 34, x - 46, y + 6 + bob, hexC(0xD8D8D8), 140)
                cv.fill(x - 47, y + 5 + bob, 3, 2, hexC(0xE03A3A))
            }
        } else {
            cv.blit(img, x - 9, y - 25)
        }
    }

    func drawEnemy(_ cv: CRCanvas, _ e: Enemy, _ sx: Int, _ sy: Int) {
        let x = Int(e.x) - sx, y = Int(e.y) - sy
        let flip = e.face < 0
        let flash = e.hurt > 0 && (e.hurt / 2) % 2 == 0
        switch e.kind {
        case .ashling:
            let img = enemyArt.ashling[(e.t / 7) % 4]
            let hop = abs(e.vx) + abs(e.vy) > 0.4 ? Int(abs(sin(Double(e.t) * 0.25)) * 3) : 0
            cv.glow(x, y - 9 - hop, 14, hexC(0xF07A2A), 70)
            if flash { cv.blitTint(img, x - 10, y - 19 - hop, hexC(0xFFFFFF), 220, flip: flip) } else { cv.blit(img, x - 10, y - 19 - hop, flip: flip) }
        case .cinderfly:
            let img = enemyArt.fly[(e.t / 5) % 2]
            let bob = Int(sin(Double(e.t) * 0.1) * 3)
            cv.glow(x, y - 22 + bob, 16, hexC(0xF07A2A), 90)
            if flash { cv.blitTint(img, x - 13, y - 30 + bob, hexC(0xFFFFFF), 220) } else { cv.blit(img, x - 13, y - 30 + bob) }
        case .boar:
            let img = enemyArt.boar[e.state == 2 ? (e.t / 3) % 2 : (e.t / 9) % 2]
            var ox = 0
            if e.state == 1 { ox = (e.t / 2) % 2 == 0 ? -1 : 1 }
            if flash { cv.blitTint(img, x - 17 + ox, y - 22, hexC(0xFFFFFF), 220, flip: flip) } else { cv.blit(img, x - 17 + ox, y - 22, flip: flip) }
            if e.state == 3 { for i in 0..<3 { let a = Double(t) * 0.1 + Double(i) * 2.1; cv.set(x + Int(cos(a) * 8), y - 26 + Int(sin(a) * 3), hexC(0xFFE080)) } }
        case .golem:
            drawGolem(cv, e, sx, sy)
        case .warden:
            let img = enemyArt.warden[(e.t / 14) % 2]
            var ox = 0
            if e.state == 1 { ox = (e.t / 2) % 2 == 0 ? -2 : 2 }
            cv.glow(x, y - 44, 60, hexC(0xF07A2A), e.state == 1 ? 160 : 80)
            if flash { cv.blitTint(img, x - 48 + ox, y - 98, hexC(0xFFFFFF), 200, flip: flip) }
            else if e.state == 4 { cv.blitTint(img, x - 48, y - 98, hexC(0x202030), 90, flip: flip) }
            else { cv.blit(img, x - 48 + ox, y - 98, flip: flip) }
            if e.state == 4 {
                for i in 0..<4 { let a = Double(t) * 0.08 + Double(i) * 1.57; cv.circle(x + Int(cos(a) * 18), y - 92 + Int(sin(a) * 5), 1, hexC(0xFFE080)) }
            }
        }
    }

    var enemyArt: (ashling: [Img], fly: [Img], boar: [Img], warden: [Img]) {
        CinderRidge.enemyArtCache
    }

    static let enemyArtCache: (ashling: [Img], fly: [Img], boar: [Img], warden: [Img]) = (
        (0..<4).map { CRArtFX.ashling(frame: $0) }, (0..<2).map { CRArtFX.cinderfly(frame: $0) },
        (0..<2).map { CRArtFX.boar(frame: $0) }, (0..<2).map { CRArtFX.warden(frame: $0) }
    )

    func drawPlayer(_ cv: CRCanvas, _ sx: Int, _ sy: Int) {
        guard let look = CRStory.looks["wren"] else { return }
        if player.inv > 0 && player.roll == 0 && (player.inv / 3) % 2 == 0 { return }
        let frames = CRSprites.shared.person("wren", look)
        let x = Int(player.x) - sx, y = Int(player.y) - sy
        let f = player.moving ? Int(player.anim) % 4 : 0
        let wading = map.terAt(Int(player.x), Int(player.y)) == .shallow
        let img = frames[player.dir][f]
        let drawAxe = player.swing > 0
        if player.roll > 0 {
            // Crouch, tuck and tumble, then spring back up.
            let total = CinderRidge.rollFrames, k = total - player.roll
            if k < 2 || player.roll <= 2 {
                cv.blitSquash(frames[player.dir][0], x - 9, y, k < 2 ? 0.78 : 0.82, widen: 1)
            } else {
                let prog = Double(k - 2) / Double(total - 4)
                let phase = Int(prog * 8) % 8
                let hop = Int((sin(prog * .pi) * 3).rounded())
                let ball = CRSprites.shared.rolls("wren", look)[player.dir][phase]
                cv.blit(ball, x - 10, y - 19 - hop)
            }
            return
        }
        if drawAxe && player.dir == 1 { drawAxeSwing(cv, x, y) }
        if wading {
            // Cut off the legs in the water and draw a ripple
            for sy2 in 0..<(img.h - 6) {
                for sx2 in 0..<img.w {
                    let c = img.px[sy2 * img.w + sx2]
                    if c != 0 { cv.set(x - 9 + sx2, y - 25 + 3 + sy2, c) }
                }
            }
            cv.ellipseA(x, y - 1, 9, 2, hexC(0xD8F0F8), 120)
        } else {
            cv.blit(img, x - 9, y - 25)
        }
        if drawAxe && player.dir != 1 { drawAxeSwing(cv, x, y) }
    }

    func drawAxeSwing(_ cv: CRCanvas, _ x: Int, _ y: Int) {
        let center: Double
        switch player.dir { case 0: center = .pi / 2; case 1: center = -.pi / 2; case 2: center = 0; default: center = .pi }
        let p = min(1, Double(18 - player.swing) / 11)
        let ease = 1 - pow(1 - p, 3)
        let sweep = 1.5
        let dirSign: Double = player.dir == 3 ? -1 : 1
        let ang = center - sweep * dirSign + 2 * sweep * ease * dirSign
        let px = Double(x), py = Double(y - 11)
        // Trail
        if p > 0.15 && p < 1 {
            var a = center - sweep * dirSign
            let steps = 14
            for i in 0..<steps {
                let k = Double(i) / Double(steps)
                if k > ease { break }
                a = center - sweep * dirSign + 2 * sweep * k * dirSign
                for r in stride(from: 15.0, to: 21.0, by: 1.0) {
                    cv.blend(Int(px + cos(a) * r), Int(py + sin(a) * r * 0.85), hexC(0xFFFFFF), Int(40 + k * 120))
                }
            }
        }
        let hx = px + cos(ang) * 16, hy = py + sin(ang) * 14
        cv.line(Int(px), Int(py), Int(hx), Int(hy), hexC(0x6A4428))
        cv.line(Int(px) + 1, Int(py), Int(hx) + 1, Int(hy), hexC(0x8A5E36))
        cv.circle(Int(hx), Int(hy), 3, hexC(0xC8CCD4))
        cv.set(Int(hx + cos(ang) * 3), Int(hy + sin(ang) * 3), hexC(0xFFFFFF))
    }

    func drawParticles(_ cv: CRCanvas, _ sx: Int, _ sy: Int, front: Bool) {
        for p in parts {
            let x = Int(p.x) - sx, y = Int(p.y) - sy
            if x < -10 || y < -10 || x > CinderRidge.W + 10 || y > CinderRidge.H + 10 { continue }
            let fade = min(256, p.life * 256 / max(1, min(p.max, 20)))
            switch p.kind {
            case 1:
                cv.glow(x, y, 4, p.color, fade * 200 / 256)
                cv.set(x, y, lerpC(p.color, hexC(0xFFFFFF), 80))
            case 2:
                let ph = (p.life / 8) % 2
                cv.set(x, y, p.color); cv.set(x + (ph == 0 ? 1 : 0), y + (ph == 0 ? 0 : 1), shade(p.color, 0.8))
            case 3:
                let k = 1 - Double(p.life) / Double(p.max)
                cv.ring(x, y, Int(3 + k * 7), p.color, Int((1 - k) * 200))
            case 4:
                let k = 1 - Double(p.life) / Double(p.max)
                cv.circle(x, y, Int(2 + k * 6), p.color, Int((1 - k) * 90))
            case 5:
                let tw = (p.life / 4) % 3
                cv.blend(x, y, p.color, fade)
                if tw == 0 { cv.blend(x - 1, y, p.color, fade / 2); cv.blend(x + 1, y, p.color, fade / 2); cv.blend(x, y - 1, p.color, fade / 2); cv.blend(x, y + 1, p.color, fade / 2) }
            case 6:
                let pulse = (sin(Double(p.life) * 0.08 + p.x) + 1) / 2
                if pulse > 0.3 { cv.glow(x, y, 5, p.color, Int(pulse * 180) * fade / 256); cv.set(x, y, hexC(0xFFFFE0)) }
            case 7:
                cv.blend(x, y, p.color, fade)
            default:
                cv.fill(x, y, 2, 2, p.color)
            }
        }
    }

    /// Animated highlights on water and the waterfall.
    func animateWater(_ cv: CRCanvas, _ sx: Int, _ sy: Int) {
        guard let map else { return }
        let W = CinderRidge.W, H = CinderRidge.H
        let tt = Double(t)
        map.ter.withUnsafeBufferPointer { tp in
            for y in 0..<H {
                let wy = y + sy
                if wy < 0 || wy >= map.h { continue }
                let rowT = wy * map.w
                let wave = sin(Double(wy) * 0.21 - tt * 0.03)
                for x in 0..<W {
                    let wx = x + sx
                    if wx < 0 || wx >= map.w { continue }
                    let tv = tp[rowT + wx]
                    if tv == Ter.fall.rawValue {
                        let s = (wy * 3 - t * 5 + Int(Noise.hash(wx, 0, 3) & 31)) & 31
                        if s < 5 { cv.p[y * W + x] = lerpC(cv.p[y * W + x], hexC(0xFFFFFF), 160) }
                        else if s > 26 { cv.p[y * W + x] = shade(cv.p[y * W + x], 0.85) }
                    } else if tv == Ter.water.rawValue || tv == Ter.deep.rawValue || tv == Ter.shallow.rawValue {
                        let v = sin(Double(wx) * 0.09 + tt * 0.04 + wave * 1.4) * wave
                        if v > 0.86 { cv.p[y * W + x] = lerpC(cv.p[y * W + x], hexC(0xE8FAFF), Int((v - 0.86) * 1100)) }
                    }
                }
            }
        }
        // Foam where the waterfall lands
        if map.id == "world" {
            let fx = 762 - sx, fy = Int(CRLayout.cliffY(762) + CRLayout.faceH) - sy
            if fx > -40 && fx < W + 40 && fy > -20 && fy < H + 20 {
                for i in 0..<14 {
                    let a = Double(i) / 14 * 2 * .pi + tt * 0.05
                    cv.circle(fx + Int(cos(a) * 12), fy + 4 + Int(sin(a) * 4), 2 + Int((sin(tt * 0.2 + Double(i)) + 1) * 1.5), hexC(0xF0FAFF), 180)
                }
            }
        }
    }

    // MARK: Lighting

    func applyLighting(_ cv: CRCanvas, _ sx: Int, _ sy: Int) {
        let amb = ambientLight()
        let W = CinderRidge.W, H = CinderRidge.H
        let lum = (amb.0 + amb.1 + amb.2) / 3
        let outdoorDay = map.id == "world" && !raining && lum > 0.85 && !(flag("fire") && !flag("healed"))
        // Gather lights in screen space
        var lights: [(x: Double, y: Double, r: Double, c: (Double, Double, Double))] = []
        func addLight(_ x: Double, _ y: Double, _ r: Double, _ color: UInt32, _ k: Double) {
            let lx = x - Double(sx), ly = y - Double(sy)
            if lx < -r || ly < -r || lx > Double(W) + r || ly > Double(H) + r { return }
            lights.append((lx, ly, r, (Double(cr(color)) / 255 * k, Double(cg(color)) / 255 * k, Double(cb(color)) / 255 * k)))
        }
        let darkness = max(0, 1 - lum)
        if darkness > 0.08 {
            let flick = 1 + sin(Double(t) * 0.3) * 0.04 + sin(Double(t) * 0.71) * 0.03
            if lanternOn && has("lantern") { addLight(player.x, player.y - 10, (map.dark ? 120 : 100) * flick, hexC(0xFFD8A0), 1.1) }
            else if map.dark { addLight(player.x, player.y - 10, 34, hexC(0x8090B0), 0.35) }
            for i in map.objects(inX: sx, sy, sx + W, sy + H, margin: 160) {
                let o = map.objects[i]
                guard o.alive, let l = o.light else { continue }
                switch o.kind {
                case .building, .tower:
                    if darkness > 0.3, let img = o.img {
                        for w in o.windows { addLight(Double(o.drawX + w.x + w.w / 2), Double(o.drawY + w.y + w.h / 2) + 10, Double(l.r), l.color, 0.6) }
                        _ = img
                    }
                case .lamp:
                    if darkness > 0.3 { addLight(o.x, o.y - 30, Double(l.r), l.color, 0.9) }
                case .campfire:
                    addLight(o.x, o.y - 8, Double(l.r) * flick, l.color, 1.0)
                default:
                    addLight(o.x, o.y - 10, Double(l.r), l.color, 0.85)
                }
            }
            for e in enemies where !e.dead {
                switch e.kind {
                case .ashling: addLight(e.x, e.y - 10, 34, hexC(0xFF8040), 0.8)
                case .cinderfly: addLight(e.x, e.y - 24, 30, hexC(0xFF9040), 0.7)
                case .boar: addLight(e.x, e.y - 10, 24, hexC(0xFF7030), 0.5)
                case .warden: addLight(e.x, e.y - 50, 110, hexC(0xFF7030), 1.0)
                case .golem: addLight(e.x, e.y - 30, 70, hexC(0xFF9040), 0.8)
                }
            }
            for p in projs { addLight(p.x, p.y, 26, hexC(0xFF9040), 0.8) }
            var n = 0
            for p in parts where p.kind == 1 || p.kind == 6 {
                n += 1
                if n > 60 { break }
                addLight(p.x, p.y, p.kind == 6 ? 14 : 10, p.color, 0.5)
            }
        }
        if outdoorDay == false && lights.isEmpty && abs(amb.0 - 1) < 0.03 && abs(amb.1 - 1) < 0.03 && abs(amb.2 - 1) < 0.03 { return }

        // Light grid at quarter resolution
        let gw = W / 4 + 1, gh = H / 4 + 1
        var lr = [Int32](repeating: 0, count: gw * gh), lg = lr, lb = lr
        let cloudT = Double(t) * 0.0004
        for gy in 0..<gh {
            for gx in 0..<gw {
                var r = amb.0, g = amb.1, b = amb.2
                // Vignette
                let vx = Double(gx) / Double(gw - 1) - 0.5, vy = Double(gy) / Double(gh - 1) - 0.5
                let vig = 1 - (vx * vx + vy * vy) * (map.dark ? 0.2 : (map.interior ? 0.25 : 0.45))
                r *= vig; g *= vig; b *= vig
                if outdoorDay {
                    let wx = (Double(gx * 4 + sx)) / 420 + cloudT, wy = Double(gy * 4 + sy) / 420 + cloudT * 0.6
                    let c = Noise.value(wx, wy, 909)
                    if c > 0.55 { let k = 1 - min(1, (c - 0.55) * 5) * 0.16; r *= k; g *= k; b *= k * 1.02 }
                }
                let px = Double(gx * 4), py = Double(gy * 4)
                for l in lights {
                    let dx = px - l.x, dy = (py - l.y) * 1.15
                    let d2 = dx * dx + dy * dy, r2 = l.r * l.r
                    if d2 >= r2 { continue }
                    let f = 1 - d2 / r2
                    let k = f * f * darkness * 1.4
                    r += l.c.0 * k; g += l.c.1 * k; b += l.c.2 * k
                }
                let i = gy * gw + gx
                lr[i] = Int32(min(2.0, r) * 256); lg[i] = Int32(min(2.0, g) * 256); lb[i] = Int32(min(2.0, b) * 256)
            }
        }
        var rowR = [Int32](repeating: 0, count: gw), rowG = rowR, rowB = rowR
        for y in 0..<H {
            let gy = y >> 2, ty = Int32((y & 3) * 64)
            let i0 = gy * gw, i1 = min(gh - 1, gy + 1) * gw
            for gx in 0..<gw {
                rowR[gx] = lr[i0 + gx] + ((lr[i1 + gx] - lr[i0 + gx]) * ty >> 8)
                rowG[gx] = lg[i0 + gx] + ((lg[i1 + gx] - lg[i0 + gx]) * ty >> 8)
                rowB[gx] = lb[i0 + gx] + ((lb[i1 + gx] - lb[i0 + gx]) * ty >> 8)
            }
            let row = cv.p + y * W
            for x in 0..<W {
                let gx = x >> 2, tx = Int32((x & 3) * 64)
                let r = rowR[gx] + ((rowR[gx + 1] - rowR[gx]) * tx >> 8)
                let g = rowG[gx] + ((rowG[gx + 1] - rowG[gx]) * tx >> 8)
                let b = rowB[gx] + ((rowB[gx + 1] - rowB[gx]) * tx >> 8)
                let c = row[x]
                let nr = min(255, (Int32(cr(c)) * r) >> 8), ng = min(255, (Int32(cg(c)) * g) >> 8), nb = min(255, (Int32(cb(c)) * b) >> 8)
                row[x] = 0xFF00_0000 | UInt32(nr) << 16 | UInt32(ng) << 8 | UInt32(nb)
            }
        }
    }

    func drawRain(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        for i in 0..<160 {
            let seed = Noise.hash(i, 0, 5)
            let x = (Int(seed % UInt32(W + 100)) + t * 3) % (W + 100) - 50
            let y = (Int((seed >> 10) % UInt32(H + 40)) + t * 9 + i * 7) % (H + 40) - 20
            cv.line(x, y, x - 3, y + 9, hexC(0xB8CCE0), 110)
        }
    }
}
