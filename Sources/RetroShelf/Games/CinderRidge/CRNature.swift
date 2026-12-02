import Foundation

/// Weather, wildlife and the townsfolk's daily routines.
extension CinderRidge {
    // MARK: Weather (0 clear, 1 fog, 2 rain, 3 thunderstorm)

    func startWeather(fresh: Bool) {
        if fresh {
            if day <= 1 || (day == 4 && !flag("healed")) || flag("epilogue") && !flag("postgame") {
                ex.weather = 0
            } else {
                let r = Double.random(in: 0..<1)
                ex.weather = r < 0.55 ? 0 : (r < 0.7 ? 1 : (r < 0.88 ? 2 : 3))
            }
            scheduleSmokes()
            if ex.weather != 0 && !(day == 4 && !flag("healed")) {
                let msg = ["", "Fog rolled in overnight. It should burn off by late morning.", "Rain today. The fish will be biting.", "Thunderstorms today. Watch for lightning strikes."][ex.weather]
                showToast(msg)
            }
        }
        raining = ex.weather >= 2 && !(flag("fire") && !flag("healed"))
        thunderT = Int.random(in: 400...900)
    }

    var weatherName: String { ["Clear", "Foggy", "Rain", "Storms"][min(3, max(0, ex.weather))] }

    func weatherTick() {
        if ex.weather == 1 {
            fogA = max(0, min(1, (11 * 60 - minutes) / 150)) * 0.5 + (isNight ? 0.15 : 0)
        } else {
            fogA = max(0, fogA - 0.01)
        }
        if weatherFlash > 0 { weatherFlash -= 1 }
        guard ex.weather == 3, map.id == "world" || !map.interior else { return }
        thunderT -= 1
        if thunderT <= 0 {
            thunderT = Int.random(in: 600...1500)
            weatherFlash = 12
            sfx(CRSound.thunder)
            if minutes > 10 * 60 && minutes < 18 * 60 && !flag("stormSmoke.\(day)") {
                set("stormSmoke.\(day)")
                addLightningSmoke()
            }
        }
    }

    func drawWeatherOverlay(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        if fogA > 0.01 && !map.interior {
            let k = Int(fogA * 256)
            let ox = camX * 0.5 + Double(t) * 0.15, oy = camY * 0.5
            for gy in stride(from: 0, to: H, by: 4) {
                for gx in stride(from: 0, to: W, by: 4) {
                    let n = Noise.fbm((Double(gx) + ox) / 120, (Double(gy) + oy) / 90, 515, octaves: 2)
                    let a = Int(Double(k) * (0.45 + n * 0.8))
                    if a > 4 { cv.fillA(gx, gy, 4, 4, hexC(0xD8E0E4), min(220, a)) }
                }
            }
        }
        if weatherFlash > 0 && !map.interior {
            cv.fillA(0, 0, W, H, hexC(0xF0F4FF), weatherFlash * 16)
        }
    }

    // MARK: Wildlife

    enum AnimalKind: Int { case rabbit, deer, bird, fox, bear }

    struct Animal {
        var kind: AnimalKind
        var x, y: Double
        var vx = 0.0, vy = 0.0
        var state = 0          // 0 idle, 1 flee, 2 flying, 3 bear warns, 4 bear charges, 5 leaving
        var timer = 0
        var t = 0
        var face = 1.0
        var hp = 8
        var hurt = 0
    }

    func wildlifeTick() {
        guard map.id == "world" else { animals.removeAll(); return }
        // Spawn
        let cap = isNight ? 3 : 8
        if t % 40 == 0 && animals.count < cap && !(flag("fire") && !flag("healed")) {
            let a = Double.random(in: 0..<(2 * .pi)), r = Double.random(in: 230...360)
            let x = player.x + cos(a) * r, y = player.y + sin(a) * r * 0.75
            let tr = map.terAt(Int(x), Int(y))
            let townD = hypot(x - CRLayout.townPos.x, y - CRLayout.townPos.y)
            let open = !map.objects(inX: Int(x) - 24, Int(y) - 24, Int(x) + 24, Int(y) + 30).contains { i in
                let o = map.objects[i]; return o.alive && (o.kind == .tree || o.kind == .deadTree) && abs(o.x - x) < 22 && o.y > y - 6 && o.y < y + 40 }
            if (tr == .grass || tr == .meadow || tr == .plateau || tr == .sand) && open && townD > 260 && !map.blocked(x, y - 3, 6, 3) {
                let h = minutes / 60
                var kind: AnimalKind
                let roll = Double.random(in: 0..<1)
                let bearZone = x > 1300 && y > 950 && day >= 2
                if bearZone && roll < 0.08 && !animals.contains(where: { $0.kind == .bear }) { kind = .bear }
                else if (h < 8 || h > 17) && roll < 0.45 { kind = .deer }
                else if h > 16 && roll < 0.6 { kind = .fox }
                else if roll < 0.55 { kind = .rabbit }
                else if roll < 0.8 { kind = .bird }
                else { kind = .deer }
                if isNight && kind != .fox && kind != .deer { kind = .fox }
                if kind == .bird {
                    for _ in 0..<Int.random(in: 3...5) {
                        animals.append(Animal(kind: .bird, x: x + Double.random(in: -16...16), y: y + Double.random(in: -10...10), timer: Int.random(in: 0...60)))
                    }
                } else {
                    animals.append(Animal(kind: kind, x: x, y: y, timer: Int.random(in: 30...120)))
                }
            }
        }
        for i in animals.indices {
            var a = animals[i]
            a.t += 1
            if a.hurt > 0 { a.hurt -= 1 }
            let dx = a.x - player.x, dy = a.y - player.y
            let d = hypot(dx, dy)
            let away = V2(dx, dy).norm
            switch a.kind {
            case .rabbit, .deer, .fox:
                let scare: Double = a.kind == .deer ? 95 : (a.kind == .fox ? 55 : 60)
                if a.state == 0 && (d < scare || (player.roll > 0 && d < scare * 1.5)) { a.state = 1; a.timer = 90 }
                if a.state == 1 {
                    let sp: Double = a.kind == .deer ? 2.7 : (a.kind == .fox ? 2.3 : 2.1)
                    a.vx = away.x * sp; a.vy = away.y * sp
                    a.timer -= 1
                    if a.timer <= 0 && d > 160 { a.state = 0; a.timer = 80 }
                } else {
                    a.timer -= 1
                    if a.timer <= 0 {
                        if Double.random(in: 0..<1) < 0.5 { a.vx = 0; a.vy = 0 }
                        else { let ang = Double.random(in: 0..<(2 * .pi)); let sp = a.kind == .rabbit ? 0.9 : 0.45; a.vx = cos(ang) * sp; a.vy = sin(ang) * sp }
                        a.timer = Int.random(in: 60...180)
                    }
                }
            case .bird:
                if a.state == 0 && d < 70 { a.state = 2; a.vx = (away.x >= 0 ? 1 : -1) * Double.random(in: 1.2...2); a.vy = -Double.random(in: 1.0...1.6); sfx(CRSound.flutter) }
                if a.state == 0 && a.t % 40 == 0 { a.face = Bool.random() ? 1 : -1 }
                if a.state == 2 { a.x += a.vx; a.y += a.vy; a.timer += 1; if a.timer > 400 { a.state = 9 } }
            case .bear:
                switch a.state {
                case 0:
                    a.timer -= 1
                    if a.timer <= 0 { let ang = Double.random(in: 0..<(2 * .pi)); a.vx = cos(ang) * 0.4; a.vy = sin(ang) * 0.4; a.timer = Int.random(in: 80...200) }
                    if d < 95 { a.state = 3; a.timer = 70; a.vx = 0; a.vy = 0; sfx(CRSound.growl); if !flag("bearSeen") { set("bearSeen"); showToast("A black bear! Back away slowly...") } }
                case 3:
                    a.timer -= 1
                    a.face = dx < 0 ? 1 : -1
                    if a.timer <= 0 {
                        if d < 85 { a.state = 4; a.timer = 55; let v = V2(-dx, -dy).norm; a.vx = v.x * 2.8; a.vy = v.y * 2.8; sfx(CRSound.growl) }
                        else { a.state = 5; a.timer = 300 }
                    }
                case 4:
                    a.timer -= 1
                    if d < 16 { hurtPlayer(2, from: V2(a.x, a.y)) }
                    if a.timer <= 0 { a.state = 5; a.timer = 300 }
                default:
                    a.vx = away.x * 0.9; a.vy = away.y * 0.9
                    a.timer -= 1
                    if a.timer <= 0 { a.state = 9 }
                }
            }
            if a.kind != .bird || a.state == 0 {
                let nx = a.x + a.vx, ny = a.y + a.vy
                if !map.blocked(nx, ny - 3, 5, 3, ignoreObjects: true) { a.x = nx; a.y = ny }
                else { a.vx = -a.vx; a.vy = -a.vy }
                if abs(a.vx) > 0.05 { a.face = a.vx > 0 ? 1 : -1 }
            }
            if d > 560 { a.state = 9 }
            animals[i] = a
        }
        animals.removeAll { $0.state == 9 }
    }

    /// The axe can startle (and, for a bear, provoke) wildlife.
    func swingAtAnimals(_ hx: Double, _ hy: Double) {
        for i in animals.indices where hypot(animals[i].x - hx, animals[i].y - 8 - hy) < 22 {
            if animals[i].kind == .bear {
                if animals[i].hurt > 0 { continue }
                animals[i].hp -= flag("upAxe") ? 2 : 1
                animals[i].hurt = 20
                sfx(CRSound.hit)
                if animals[i].hp <= 0 { animals[i].state = 5; animals[i].timer = 400; showToast("The bear decides you're not worth it.") }
                else if animals[i].state < 3 { animals[i].state = 3; animals[i].timer = 20 }
            } else if animals[i].kind == .bird {
                animals[i].state = 2; animals[i].vx = 1.5; animals[i].vy = -1.4
            } else {
                animals[i].state = 1; animals[i].timer = 90
            }
        }
    }

    func drawAnimal(_ cv: CRCanvas, _ a: Animal, _ sx: Int, _ sy: Int) {
        let x = Int(a.x) - sx, y = Int(a.y) - sy
        let moving = abs(a.vx) + abs(a.vy) > 0.1
        let frame = moving ? (a.t / (a.state == 1 || a.state == 4 ? 4 : 9)) % 2 : 0
        let flip = a.face < 0
        switch a.kind {
        case .bird:
            let flying = a.state == 2
            let img = CRExtraArt.bird[flying ? 1 + (a.t / 4) % 2 : 0]
            if !flying { cv.shadow(x, y, 3, 1, 50) } else { cv.shadow(x, y + a.timer / 3, 3, 1, 30) }
            cv.blit(img, x - img.w / 2, y - img.h - (flying ? 0 : 0) + (!flying && (a.t / 20) % 3 == 0 ? 1 : 0), flip: flip)
        case .rabbit:
            let hop = moving ? Int(abs(sin(Double(a.t) * 0.3)) * 3) : 0
            cv.shadow(x, y, 5, 2, 60)
            cv.blit(CRExtraArt.rabbit[frame], x - 6, y - 10 - hop, flip: flip)
        case .deer:
            cv.shadow(x, y, 12, 3, 70)
            let img = (!moving && a.state == 0 && (a.t / 90) % 2 == 0) ? CRExtraArt.deer[2] : CRExtraArt.deer[frame]
            cv.blit(img, x - img.w / 2, y - img.h, flip: flip)
        case .fox:
            cv.shadow(x, y, 8, 2, 60)
            cv.blit(CRExtraArt.fox[frame], x - 10, y - 13, flip: flip)
        case .bear:
            cv.shadow(x, y, 16, 4, 90)
            let img = a.state == 3 ? CRExtraArt.bear[2] : CRExtraArt.bear[frame]
            if a.hurt > 0 && (a.hurt / 3) % 2 == 0 { cv.blitTint(img, x - img.w / 2, y - img.h, hexC(0xFFFFFF), 200, flip: flip) }
            else { cv.blit(img, x - img.w / 2, y - img.h, flip: flip) }
        }
    }

    // MARK: Routines

    /// Moves townsfolk to where they'd be at this hour; removes those who've gone home.
    func applyRoutines(_ list: [NPC]) -> [NPC] {
        guard !flag("epilogue") else { return list }
        let h = minutes / 60
        var out: [NPC] = []
        func at(_ n: NPC, _ x: Double, _ y: Double, wander: Double = 0, sit: Bool = false, dir: Int = 0) -> NPC {
            var m = n
            m.x = x; m.y = y; m.home = V2(x, y); m.tx = x; m.ty = y; m.wander = wander; m.sit = sit; m.dir = dir
            return m
        }
        for n in list {
            switch n.id {
            case "abe":
                if h >= 5 && h < 13 || h >= 15 && h < 20.5 { out.append(n) }
                else if h >= 13 && h < 15 && map.id == "world" { out.append(at(n, 300, 1470, wander: 30)) }
            case "theo":
                if h >= 7.5 && h < 20 { out.append(n) }
            case "biscuit":
                if n.follow || (h >= 7.5 && h < 20) { out.append(n) }
            case "rosa":
                if h >= 6 && h < 21 { out.append(n) }
            case "silas":
                if h >= 7 && h < 20.5 || flag("fire") { out.append(n) }
            case "marge":
                if shopOpenNow { out.append(n) }
            case "diaz":
                if h >= 8 && h < 17 { out.append(n) }
            default:
                out.append(n)
            }
        }
        if map.id == "world" {
            // Evening in the square
            if h >= 18 && h < 21.5 {
                var m = NPC(id: "marge", x: 448, y: 1492, dir: 0, home: V2(448, 1492), tx: 448, ty: 1492)
                m.sit = true
                out.append(m)
            }
            if h >= 17 && h < 20 {
                out.append(NPC(id: "diaz", x: 430, y: 1440, dir: 0, home: V2(430, 1440), wander: 60, tx: 430, ty: 1440))
            }
            if flag("jonahSaved") && h >= 9 && h < 19 {
                out.append(NPC(id: "jonah", x: 520, y: 1420, dir: 0, home: V2(520, 1420), wander: 24, tx: 520, ty: 1420))
            }
        }
        return out
    }

    func routineTick() {
        let h = Int(minutes / 60)
        if h != lastHour {
            let first = lastHour == -1
            lastHour = h
            if !first && dialog == nil { refreshNPCs() }
        }
    }

    /// A reason a door won't open right now.
    func doorClosedReason(_ target: String) -> String? {
        if target == "store" && !shopOpenNow { return "CLOSED. Open 8 AM to 6 PM. -Marge" }
        if target == "station" && (minutes < 8 * 60 || minutes >= 17 * 60) && !flag("epilogue") { return "The station is closed. Hours: 8 AM to 5 PM." }
        return nil
    }
}

extension CRExtraArt {
    static let rabbit: [Img] = (0..<2).map { f in
        var im = Img(13, 11)
        let fur = hexC(0xA89078), d = hexC(0x7A6450)
        im.ellipse(6, 7, 4.5, 3.2) { dx, dy in dy > 0.3 ? d : fur }
        im.ellipse(10, 5, 2.4, 2.2, fur)
        im.fill(9, 0, 1, 4, fur); im.fill(11, f == 0 ? 0 : 1, 1, 4, d)
        im.set(11, 5, hexC(0x1A1410)); im.fill(1, 6, 2, 2, hexC(0xF0F0E8))
        im.fill(f == 0 ? 3 : 4, 9, 2, 2, d); im.fill(8, 9, 2, 2, d)
        im.outline(0.45)
        return im
    }

    static let deer: [Img] = (0..<3).map { f in
        var im = Img(30, 28)
        let c = hexC(0xA8784A), d = hexC(0x7A5232), l = hexC(0xE8D8C0)
        let legs: [(Int, Int)] = f == 1 ? [(7, 1), (10, -1), (19, -1), (22, 1)] : [(7, 0), (10, 0), (19, 0), (22, 0)]
        for (x, o) in legs { im.fill(x + o, 17, 2, 10, d); im.set(x + o, 26, hexC(0x2A2018)) }
        im.ellipse(15, 15, 10, 5) { dx, dy in dy > 0.35 ? l : (dy < -0.4 ? lerpC(c, hexC(0xFFFFFF), 40) : c) }
        if f == 2 {
            im.fill(23, 15, 3, 6, c); im.ellipse(25, 21, 3, 2.4, c); im.set(27, 21, hexC(0x1A1410))
        } else {
            im.fill(23, 7, 3, 9, c); im.ellipse(26, 7, 3.6, 2.6, c); im.set(28, 6, hexC(0x1A1410)); im.set(29, 8, hexC(0x2A2018))
            im.line(24, 4, 22, 0, d); im.line(26, 4, 28, 0, d); im.set(21, 1, d); im.set(29, 1, d)
            im.fill(23, 5, 2, 2, d)
        }
        im.fill(4, 12, 3, 3, l)
        im.outline(0.45)
        return im
    }

    static let fox: [Img] = (0..<2).map { f in
        var im = Img(22, 15)
        let c = hexC(0xD8702A), w = hexC(0xF4EADC), d = hexC(0x2A2018)
        for (x, o) in [(5, f), (8, -f), (13, f), (16, -f)] { im.fill(x + o, 10, 2, 4, d) }
        im.ellipse(11, 8, 7, 3.4) { _, dy in dy > 0.4 ? w : c }
        im.ellipse(17, 6, 3.2, 2.8) { dx, dy in dy > 0.3 && dx > 0 ? w : c }
        im.fill(16, 1, 2, 3, c); im.fill(19, 2, 1, 2, c); im.set(19, 5, d); im.set(20, 7, d)
        im.ellipse(3, 7, 3.4, 2.2) { dx, _ in dx < -0.4 ? w : c }
        im.outline(0.45)
        return im
    }

    static let bear: [Img] = (0..<3).map { f in
        if f == 2 {
            var im = Img(30, 38)
            let c = hexC(0x2E2622), l = hexC(0x4A3E36)
            im.ellipse(15, 22, 9, 12) { dx, _ in dx < -0.3 ? l : c }
            im.ellipse(15, 9, 6, 5.5) { dx, _ in dx < -0.3 ? l : c }
            im.ellipse(15, 11, 3, 2.4, hexC(0x8A6A4A)); im.set(15, 10, hexC(0x101010))
            im.set(12, 7, hexC(0xE8D8A0)); im.set(18, 7, hexC(0xE8D8A0))
            im.ellipse(10, 5, 2, 2, c); im.ellipse(20, 5, 2, 2, c)
            im.fill(5, 14, 4, 8, c); im.fill(21, 14, 4, 8, c)
            im.fill(9, 33, 4, 4, c); im.fill(17, 33, 4, 4, c)
            im.outline(0.45)
            return im
        }
        var im = Img(38, 24)
        let c = hexC(0x2E2622), l = hexC(0x4A3E36)
        for (x, o) in [(8, f), (13, -f), (23, f), (28, -f)] { im.fill(x + o, 15, 4, 8, c) }
        im.ellipse(18, 12, 13, 7.5) { dx, dy in dy < -0.4 || dx < -0.5 ? l : c }
        im.ellipse(31, 12, 5, 4.5) { dx, _ in dx < 0 ? l : c }
        im.ellipse(35, 13, 2.4, 2, hexC(0x8A6A4A)); im.set(36, 12, hexC(0x101010)); im.set(32, 10, hexC(0xE8D8A0))
        im.ellipse(29, 7, 1.8, 1.8, c)
        im.outline(0.45)
        return im
    }

    static let bird: [Img] = (0..<3).map { f in
        var im = Img(9, 7)
        let c = hexC(0x6A4A3A), b = hexC(0xC87A5A)
        if f == 0 {
            im.ellipse(4, 4, 3, 2.2) { _, dy in dy > 0.2 ? b : c }
            im.set(7, 3, c); im.set(8, 3, hexC(0xE8C040)); im.set(6, 3, hexC(0x101010)); im.set(1, 3, c); im.set(0, 2, c)
        } else {
            im.ellipse(4, 4, 2.4, 1.6, c); im.set(7, 4, hexC(0xE8C040))
            if f == 1 { im.line(1, 1, 4, 3, c); im.line(7, 1, 4, 3, c) } else { im.line(0, 5, 3, 4, c); im.line(8, 5, 5, 4, c) }
        }
        im.outline(0.45)
        return im
    }
}
