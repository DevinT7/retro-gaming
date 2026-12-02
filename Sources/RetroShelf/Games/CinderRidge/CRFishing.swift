import Foundation

/// Fishing: cast, wait for a bite, then keep the fish inside the reel bar until it tires.
extension CinderRidge {
    struct FishState {
        var phase = 0          // 0 power, 1 flying, 2 waiting, 3 bite, 4 reeling, 5 caught, 6 got away
        var power = 0.0, powerDir = 1.0
        var bobX = 0.0, bobY = 0.0, fromX = 0.0, fromY = 0.0, flyT = 0
        var timer = 0
        var species = 0
        var fishY = 0.5, fishTarget = 0.5, fishV = 0.0
        var barY = 0.6, barV = 0.0
        var progress = 0.3
        var size = 0
        var water = 0          // 0 lake, 1 river, 2 cave
        var baited = false
        var msg = ""
    }

    struct FishKind {
        let id: String, name: String
        let body: UInt32, belly: UInt32
        let waters: Set<Int>
        let hours: ClosedRange<Double>?     // nil = any time; wraps past midnight if lower > upper (written as two kinds)
        let night: Bool
        let weight: Double
        let difficulty: Double
        let price: Int
        let size: ClosedRange<Int>
        let note: String
    }

    static let fishKinds: [FishKind] = [
        FishKind(id: "trout", name: "Lake Trout", body: hexC(0x6A8A6A), belly: hexC(0xD8D0A8), waters: [0], hours: nil, night: false, weight: 30, difficulty: 0.3, price: 6, size: 25...55, note: "The lake's bread and butter."),
        FishKind(id: "perch", name: "Yellow Perch", body: hexC(0xC8B040), belly: hexC(0xF0E8B0), waters: [0, 1], hours: nil, night: false, weight: 28, difficulty: 0.2, price: 4, size: 15...30, note: "Stripy and always hungry."),
        FishKind(id: "sunfish", name: "Pumpkinseed", body: hexC(0x5A9A8A), belly: hexC(0xF0A040), waters: [0], hours: 8...18, night: false, weight: 22, difficulty: 0.15, price: 3, size: 10...20, note: "Basks in the shallows on sunny days."),
        FishKind(id: "bass", name: "Smallmouth Bass", body: hexC(0x8A7040), belly: hexC(0xD8C890), waters: [0], hours: 6...11, night: false, weight: 14, difficulty: 0.5, price: 11, size: 30...50, note: "Fights like it owes you money. Best in the morning."),
        FishKind(id: "rainbow", name: "Rainbow Trout", body: hexC(0x7A9AA0), belly: hexC(0xE87A8A), waters: [1], hours: nil, night: false, weight: 26, difficulty: 0.4, price: 9, size: 25...55, note: "Catches the light like a prism."),
        FishKind(id: "brook", name: "Brook Trout", body: hexC(0x4A6A4A), belly: hexC(0xE0703A), waters: [1], hours: 5...12, night: false, weight: 20, difficulty: 0.35, price: 8, size: 20...40, note: "Likes cold, quick water at dawn."),
        FishKind(id: "chub", name: "Creek Chub", body: hexC(0x8A8A80), belly: hexC(0xD8D8D0), waters: [1], hours: nil, night: false, weight: 24, difficulty: 0.12, price: 2, size: 8...20, note: "Not much to look at. Abe calls them 'practice'."),
        FishKind(id: "crayfish", name: "Crayfish", body: hexC(0xA04A2A), belly: hexC(0xE08A5A), waters: [0, 1], hours: nil, night: true, weight: 18, difficulty: 0.1, price: 3, size: 6...14, note: "Comes out at night, or when it rains."),
        FishKind(id: "moonfin", name: "Moonfin", body: hexC(0x8AA8E0), belly: hexC(0xE8F0FF), waters: [0], hours: nil, night: true, weight: 4, difficulty: 0.7, price: 40, size: 20...35, note: "Glows faintly. Only bites under the stars."),
        FishKind(id: "cavefish", name: "Blind Cavefish", body: hexC(0xE0D8E0), belly: hexC(0xFFF0F8), waters: [2], hours: nil, night: false, weight: 20, difficulty: 0.3, price: 15, size: 8...16, note: "Translucent. Never seen the sun."),
        FishKind(id: "ember", name: "Ember Carp", body: hexC(0xE0602A), belly: hexC(0xFFC060), waters: [0, 1], hours: nil, night: false, weight: 3, difficulty: 0.6, price: 35, size: 30...60, note: "Warm to the touch. Only since the Heartwood healed."),
        FishKind(id: "gramps", name: "Old Gramps", body: hexC(0x4A5A4A), belly: hexC(0xC8C0A0), waters: [0], hours: nil, night: false, weight: 0, difficulty: 0.92, price: 0, size: 95...120, note: "The trout that ate Abe's first rod. Forty years old if he's a day."),
    ]

    // MARK: Starting

    /// A water point in front of the player suitable for casting, plus its water type.
    func fishingSpotAhead() -> (V2, Int)? {
        guard has("rod"), map.id == "world" || map.id == "cave" else { return nil }
        let d = dirVec
        for dist in stride(from: 14.0, through: 40.0, by: 6.0) {
            let x = player.x + d.x * dist, y = player.y - 2 + d.y * dist
            let tr = map.terAt(Int(x), Int(y))
            if tr == .water || tr == .deep || (tr == .shallow && dist > 20) { return (V2(x, y), waterType(x, y)) }
        }
        return nil
    }

    func waterType(_ x: Double, _ y: Double) -> Int {
        if map.id == "cave" { return 2 }
        for l in CRLayout.lakes.prefix(3) {
            let dx = (x - l.x) / l.rx, dy = (y - l.y) / l.ry
            if dx * dx + dy * dy < 1.3 { return 0 }
        }
        return 1
    }

    func startFishing(_ water: Int) {
        activity = .fishing
        fish = FishState()
        fish.water = water
        sfx(CRSound.select)
        if !flag("fishHint") {
            set("fishHint")
            showToast("Press \(btn(.a)) to cast when the meter is full. \(btn(.b)) to reel in.")
        }
    }

    func pickFish(_ water: Int) -> Int {
        let h = minutes / 60
        let night = isNight
        let rainy = raining || ex.weather == 2 || ex.weather == 3
        var pool: [(Int, Double)] = []
        for (i, k) in CinderRidge.fishKinds.enumerated() where k.waters.contains(water) {
            if k.id == "ember" && !flag("healed") { continue }
            if k.id == "gramps" {
                guard flag("grampsQuest") && !flag("grampsCaught") && water == 0 else { continue }
                let dawn = h >= 5 && h < 8.5
                if dawn || rainy { pool.append((i, fish.baited ? 9 : 3)) }
                continue
            }
            if k.night && !(night || rainy) { continue }
            if let r = k.hours, !r.contains(h) { continue }
            var w = k.weight
            if fish.baited && k.weight < 15 { w *= 2 }
            if rainy { w *= 1.15 }
            pool.append((i, w))
        }
        let total = pool.reduce(0) { $0 + $1.1 }
        var r = Double.random(in: 0..<max(0.001, total))
        for (i, w) in pool { r -= w; if r <= 0 { return i } }
        return pool.first?.0 ?? 0
    }

    // MARK: Update

    func updateFishing(_ p: PadInput) {
        switch fish.phase {
        case 0:
            fish.power += 0.022 * fish.powerDir
            if fish.power >= 1 { fish.power = 1; fish.powerDir = -1 }
            if fish.power <= 0 { fish.power = 0; fish.powerDir = 1 }
            if p.p(.b) { activity = nil; return }
            if p.p(.a) {
                let d = dirVec
                fish.fromX = player.x + d.x * 8; fish.fromY = player.y - 18
                let dist = 24 + fish.power * 74
                fish.bobX = player.x + d.x * dist; fish.bobY = player.y - 2 + d.y * dist
                fish.phase = 1; fish.flyT = 0
                sfx(CRSound.swing)
            }
        case 1:
            fish.flyT += 1
            if fish.flyT >= 22 {
                let tr = map.terAt(Int(fish.bobX), Int(fish.bobY))
                if !(tr == .water || tr == .deep || tr == .shallow) {
                    fish.phase = 0; fish.power = 0
                    showToast("Your line landed on the bank. Try again.")
                    return
                }
                sfx(CRSound.splash)
                parts.append(Part(x: fish.bobX, y: fish.bobY, vx: 0, vy: 0, life: 30, max: 30, color: hexC(0xE0F4FA), kind: 3))
                fish.baited = count("bait") > 0
                if fish.baited { addCount("bait", -1) }
                var wait = Int.random(in: 120...420)
                if fish.baited { wait = wait * 3 / 5 }
                if raining || ex.weather >= 2 { wait = wait * 7 / 10 }
                fish.timer = wait
                fish.phase = 2
            }
        case 2:
            fish.timer -= 1
            if t % 50 == 0 { parts.append(Part(x: fish.bobX, y: fish.bobY, vx: 0, vy: 0, life: 30, max: 30, color: hexC(0xE0F4FA), kind: 3)) }
            if p.p(.b) { activity = nil; sfx(CRSound.menuClose); return }
            if p.p(.a) { fish.timer = Int.random(in: 90...200); showToast("Too soon. Wait for the bobber to dip.") }
            if fish.timer <= 0 {
                fish.phase = 3; fish.timer = 38
                fish.species = pickFish(fish.water)
                sfx(CRSound.bite)
            }
        case 3:
            fish.timer -= 1
            if p.p(.a) {
                fish.phase = 4
                let k = CinderRidge.fishKinds[fish.species]
                fish.fishY = 0.5; fish.fishTarget = 0.5; fish.barY = 0.55; fish.barV = 0; fish.progress = 0.3
                _ = k
                sfx(CRSound.reel)
            } else if fish.timer <= 0 {
                fish.phase = 2; fish.timer = Int.random(in: 100...260)
                showToast("It got away. Be quicker when the bobber dips!")
            }
        case 4:
            let k = CinderRidge.fishKinds[fish.species]
            let dfc = k.difficulty
            if Double.random(in: 0..<1) < 0.012 + dfc * 0.05 { fish.fishTarget = Double.random(in: 0.05...0.95) }
            fish.fishV += (fish.fishTarget - fish.fishY) * (0.004 + dfc * 0.01)
            fish.fishV *= 0.86
            fish.fishY = (fish.fishY + fish.fishV).clamped(0.03, 0.97)
            if p.h(.a) { fish.barV -= 0.0032 } else { fish.barV += 0.0026 }
            fish.barV *= 0.93
            fish.barY += fish.barV
            if fish.barY < 0.1 { fish.barY = 0.1; fish.barV = abs(fish.barV) * 0.3 }
            if fish.barY > 0.9 { fish.barY = 0.9; fish.barV = -abs(fish.barV) * 0.3 }
            let half = flag("upRod") ? 0.15 : 0.12
            if abs(fish.fishY - fish.barY) < half {
                fish.progress += 0.0065
                if t % 6 == 0 { sfx(CRSound.reel) }
            } else {
                fish.progress -= 0.0035 + dfc * 0.003
            }
            if fish.progress >= 1 { landFish(k) }
            else if fish.progress <= 0 {
                fish.phase = 6; fish.timer = 90
                sfx(CRSound.error)
            }
        case 5, 6:
            fish.timer -= 1
            if fish.timer <= 0 || p.p(.a) {
                if fish.phase == 5 && CinderRidge.fishKinds[fish.species].id == "gramps" { activity = nil; grampsCaught(); return }
                fish.phase = 0; fish.power = 0
            }
            if p.p(.b) { activity = nil }
        default: activity = nil
        }
    }

    func landFish(_ k: FishKind) {
        fish.phase = 5; fish.timer = 150
        var size = Int.random(in: k.size)
        if fish.baited { size = min(k.size.upperBound, size + 3) }
        fish.size = size
        let first = ex.fishLog[k.id] == nil
        ex.fishLog[k.id] = max(ex.fishLog[k.id] ?? 0, size)
        if k.id != "gramps" { ex.fishBag[k.id, default: 0] += 1 }
        ex.fishCaught += 1
        fish.msg = first ? "New! Added to your fish log." : "Best: \(ex.fishLog[k.id] ?? size) cm"
        sfx(first ? CRSound.fanfare : CRSound.catchFish)
        burst(player.x, player.y - 14, 10, [hexC(0xE0F4FA)], kind: 5)
        if ex.fishCaught == 5 && !flag("grampsQuest") { radioCall("fish5", [ln("hal", "Abe radioed the station. Says the new lookout's 'got a decent wrist'. From Abe, that's practically a medal.")]) }
        if k.id == "moonfin" && first { radioCall("moonfin", [ln("hal", "A Moonfin? I thought those were a story Abe made up to sell bait.")]) }
    }

    func grampsCaught() {
        set("grampsCaught")
        sfx(CRSound.fanfare)
        say([
            ln("", "Old Gramps! A trout as long as your arm, with a jaw full of old hooks. One of them still has a bit of bamboo attached."),
            ln("wren", "That's Abe's first rod. I'd better show him."),
        ])
        save()
    }

    func fishValue() -> Int {
        var v = 0
        for (id, n) in ex.fishBag { v += (CinderRidge.fishKinds.first { $0.id == id }?.price ?? 0) * n }
        return v
    }

    // MARK: Drawing

    static func fishSprite(_ k: FishKind, scale: Int = 1) -> Img {
        let w = 26, h = 12
        var im = Img(w, h)
        im.ellipse(11, 6, 9, 4.2) { dx, dy in
            if dy > 0.25 { return k.belly }
            return dx < -0.3 && dy < -0.3 ? lerpC(k.body, hexC(0xFFFFFF), 60) : k.body
        }
        for y in 2...9 { let span = abs(y - 6); im.fill(19, y, 4 - min(3, span), 1, shade(k.body, 0.8)); if span < 4 { im.set(22 - span, y, shade(k.body, 0.7)) } }
        im.line(9, 2, 13, 1, shade(k.body, 0.75))
        im.set(5, 5, hexC(0x101010)); im.set(5, 4, hexC(0xFFFFFF))
        if k.id == "perch" || k.id == "bass" { for x in stride(from: 8, to: 17, by: 3) { im.fill(x, 3, 1, 4, shade(k.body, 0.7)) } }
        if k.id == "rainbow" { im.fill(6, 6, 12, 1, hexC(0xE87A8A)) }
        if k.id == "crayfish" {
            im = Img(w, h)
            im.ellipse(12, 6, 8, 3) { _, _ in k.body }
            im.ellipse(3, 3, 3, 2, k.body); im.ellipse(3, 9, 3, 2, k.body)
            for x in stride(from: 9, to: 18, by: 3) { im.set(x, 9, shade(k.body, 0.7)); im.set(x, 3, shade(k.body, 0.7)) }
        }
        im.outline(0.45)
        return im
    }

    func drawFishingWorld(_ cv: CRCanvas, _ sx: Int, _ sy: Int) {
        guard activity == .fishing, fish.phase >= 1 else { return }
        let d = dirVec
        let rx = Int(player.x + d.x * 10) - sx, ry = Int(player.y - 20) - sy
        var bx = fish.bobX, by = fish.bobY
        if fish.phase == 1 {
            let k = Double(fish.flyT) / 22
            bx = player.x + (fish.bobX - player.x) * k
            by = player.y - 18 + (fish.bobY - player.y + 18) * k - sin(k * .pi) * 26
        }
        let bxs = Int(bx) - sx, bys = Int(by) - sy + (fish.phase == 3 ? 2 + (t / 3) % 2 : Int(sin(Double(t) * 0.1) * 1))
        cv.line(rx, ry, bxs, bys, hexC(0xE8E8E8), 150)
        if fish.phase == 4 {
            cv.ellipseA(bxs, bys + 2, 6, 2, hexC(0xFFFFFF), 120)
        } else {
            cv.fill(bxs - 1, bys - 2, 3, 2, hexC(0xF0F0F0)); cv.fill(bxs - 1, bys, 3, 2, hexC(0xE03A3A))
        }
        if fish.phase == 3 { cv.ring(bxs, bys + 2, 5 + (t / 4) % 4, hexC(0xFFFFFF), 160) }
    }

    func drawFishingUI(_ cv: CRCanvas) {
        let W = CinderRidge.W
        switch fish.phase {
        case 0:
            let x = W / 2 - 60, y = 260
            panel(cv, x - 8, y - 8, 136, 30, alpha: 230)
            cv.fill(x, y + 4, 120, 8, hexC(0x2A1E16))
            let w = Int(fish.power * 120)
            cv.fill(x, y + 4, w, 8, lerpC(hexC(0x7AC070), hexC(0xF0A040), Int(fish.power * 256)))
            cv.textCentered("Cast", W / 2, y - 4, CinderRidge.cream)
        case 2:
            hintBar(cv, "Wait for a bite...", [(.b, "Reel in")])
        case 3:
            panel(cv, W / 2 - 60, 120, 120, 26, alpha: 240, edge: CinderRidge.accent)
            let kw = drawKey(cv, W / 2 - 50, 127, .a)
            cv.text("HOOK IT!", W / 2 - 44 + kw, 129, hexC(0xFFFFFF))
        case 4:
            let tx = W - 120, ty = 70, th = 220
            panel(cv, tx - 18, ty - 18, 70, th + 36, alpha: 235)
            cv.fill(tx, ty, 18, th, hexC(0x1E3A4A))
            for yy in stride(from: ty, to: ty + th, by: 8) { cv.fill(tx, yy, 18, 1, hexC(0x26485A)) }
            let half = flag("upRod") ? 0.15 : 0.12
            let by0 = ty + Int((fish.barY - half) * Double(th)), bh = Int(half * 2 * Double(th))
            let inside = abs(fish.fishY - fish.barY) < half
            cv.fill(tx + 1, by0, 16, bh, inside ? hexC(0x7AC070) : hexC(0x5A8A50))
            cv.fill(tx + 1, by0, 16, 2, hexC(0xB8F0A0))
            let k = CinderRidge.fishKinds[fish.species]
            let img = CinderRidge.fishSprite(k)
            cv.blit(img, tx - 4, ty + Int(fish.fishY * Double(th)) - 6)
            // Progress
            cv.fill(tx + 26, ty, 8, th, hexC(0x2A1E16))
            let ph = Int(fish.progress * Double(th))
            cv.fill(tx + 26, ty + th - ph, 8, ph, lerpC(hexC(0xE0602A), hexC(0x7AC070), Int(fish.progress * 256)))
            hintBar(cv, "Hold to raise the bar. Keep the fish inside it.", [(.a, "Reel")])
        case 5:
            let k = CinderRidge.fishKinds[fish.species]
            let pw = 240, px = W / 2 - pw / 2, py = 90
            panel(cv, px, py, pw, 110, alpha: 245, edge: CinderRidge.accent)
            let img = CinderRidge.fishSprite(k)
            for yy in 0..<img.h { for xx in 0..<img.w where img.px[yy * img.w + xx] != 0 { cv.fill(px + pw / 2 - img.w * 2 + xx * 4, py + 16 + yy * 4, 4, 4, img.px[yy * img.w + xx]) } }
            cv.textCentered("\(k.name)  ·  \(fish.size) cm", W / 2, py + 70, hexC(0xFFFFFF))
            cv.textCentered(fish.msg, W / 2, py + 86, CinderRidge.accent)
        case 6:
            panel(cv, W / 2 - 80, 120, 160, 26, alpha: 240)
            cv.textCentered("It slipped the hook...", W / 2, 128, CinderRidge.cream)
        default: break
        }
    }

    func hintBar(_ cv: CRCanvas, _ text: String, _ keys: [(Pad, String)]) {
        let W = CinderRidge.W, H = CinderRidge.H
        var w = CRCanvas.textWidth(text) + 20
        for k in keys { w += CRCanvas.textWidth(k.1) + 30 }
        let x = W / 2 - w / 2, y = H - 34
        panel(cv, x, y, w, 22, alpha: 225)
        cv.text(text, x + 10, y + 6, CinderRidge.cream)
        var cx = x + 16 + CRCanvas.textWidth(text)
        for k in keys {
            cx += drawKey(cv, cx, y + 4, k.0) + 4
            cv.text(k.1, cx, y + 6, CinderRidge.dimText)
            cx += CRCanvas.textWidth(k.1) + 10
        }
    }
}
