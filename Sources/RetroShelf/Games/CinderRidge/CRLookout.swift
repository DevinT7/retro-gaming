import Foundation

/// Lookout duty: smoke appears somewhere in the forest. Take a bearing on the Fire Finder in the tower and radio
/// it to Hal, or hike out and put the fire out yourself.
extension CinderRidge {
    struct FinderState {
        var bearing = 0.0
        var result: Int? = nil       // smoke index that was just reported
        var miss = 0                 // frames to show "no smoke on that line"
        var spin = 0.0
    }

    static let smokeSpots: [V2] = [
        V2(1000, 1250), V2(1450, 1150), V2(1650, 1450), V2(880, 640), V2(1500, 700), V2(300, 1150),
        V2(180, 900), V2(1900, 1550), V2(2150, 1300), V2(1350, 1550), V2(600, 560), V2(1100, 700),
    ]

    static func bearing(from a: V2, to b: V2) -> Double {
        var d = atan2(b.x - a.x, -(b.y - a.y)) * 180 / .pi
        if d < 0 { d += 360 }
        return d
    }

    static func compass(_ deg: Double) -> String {
        let names = ["north", "north-northeast", "northeast", "east-northeast", "east", "east-southeast", "southeast", "south-southeast",
                     "south", "south-southwest", "southwest", "west-southwest", "west", "west-northwest", "northwest", "north-northwest"]
        return names[Int((deg / 22.5).rounded()) % 16]
    }

    func smokePlace(_ i: Int) -> String {
        let p = CinderRidge.smokeSpots[i]
        if let r = getMap("world").region(at: p.x, p.y) { return "near \(r)" }
        let b = CinderRidge.bearing(from: CRLayout.towerPos, to: p)
        return "out \(CinderRidge.compass(b)) of your tower"
    }

    /// Picks today's smoke (and any lightning strikes) when a new day starts.
    func scheduleSmokes() {
        ex.smokes = []
        let world = getMap("world")
        world.objects.removeAll { $0.kind == .smallFire }
        world.rebuildBuckets()
        guard day >= 2, !(flag("fire") && !flag("healed")), day != 4 || flag("healed") else { return }
        let chance = flag("postgame") ? 1.0 : 0.7
        if Double.random(in: 0..<1) < chance {
            ex.smokes.append(CRExtra.Smoke(spot: Int.random(in: 0..<CinderRidge.smokeSpots.count), start: Double.random(in: 570...930), state: 0))
        }
    }

    func addLightningSmoke() {
        var spot = Int.random(in: 0..<CinderRidge.smokeSpots.count)
        if ex.smokes.contains(where: { $0.spot == spot && $0.state < 3 }) { spot = (spot + 5) % CinderRidge.smokeSpots.count }
        ex.smokes.append(CRExtra.Smoke(spot: spot, start: minutes, state: 0, lightning: true))
    }

    func lookoutTick() {
        for i in ex.smokes.indices {
            var s = ex.smokes[i]
            if s.state == 0 && minutes >= s.start {
                if ex.weather == 2 && !s.lightning { s.state = 4 }   // steady rain smothers it
                else {
                    s.state = 1
                    let place = smokePlace(s.spot)
                    radioCall("smoke.\(day).\(i)", [
                        ln("hal", s.lightning ? "Nine, that strike just now hit something. I've got a thin column of smoke going up." : "Nine, I've got smoke. A thin gray column, somewhere \(place)."),
                        ln("hal", "Can you get on your Fire Finder and give me a bearing? Or if you're close, go beat it out before it grows."),
                    ])
                    if map.id == "tower" { showToast("Smoke on the horizon. Check the Fire Finder.") }
                }
            }
            if (s.state == 1 || s.state == 2) && minutes >= 20 * 60 {
                let missed = s.state == 1
                s.state = 4
                if missed { ex.bond -= 1; radioCall("smoke.miss.\(day).\(i)", [ln("hal", "Hey, Nine. The crews found that smoke from earlier on their own. Next time give me a holler, okay?")]) }
            }
            if (s.state == 1 || s.state == 2) && raining && !s.lightning && map.id == "world" { s.state = 4 }
            ex.smokes[i] = s
        }
        syncFireObjects()
        // Smoke columns rise from active fires.
        guard map.id == "world" else { return }
        for s in ex.smokes where s.state == 1 || s.state == 2 {
            let p = CinderRidge.smokeSpots[s.spot]
            if abs(p.x - camX) < 520 && abs(p.y - camY) < 420 && t % 3 == 0 {
                parts.append(Part(x: p.x + Double.random(in: -6...6), y: p.y - 10, vx: Double.random(in: 0.05...0.35), vy: -Double.random(in: 0.5...0.9),
                                  life: 240, max: 240, color: hexC(0x8A8680), kind: 4))
            }
        }
    }

    /// Keeps a burning-brush object in the world for each active fire.
    func syncFireObjects() {
        let world = getMap("world")
        var changed = false
        for (i, s) in ex.smokes.enumerated() {
            let id = "fire.\(day).\(i)"
            let burning = s.state == 1 || s.state == 2
            if let o = world.object(id) {
                if !burning && o.alive { o.alive = false }
            } else if burning {
                let p = CinderRidge.smokeSpots[s.spot]
                let o = CRObj(id, .smallFire, p.x, p.y)
                o.hp = 3; o.tag = i
                o.light = (60, hexC(0xFF8040))
                world.objects.append(o)
                changed = true
            }
        }
        if changed { world.rebuildBuckets() }
    }

    func putOutFire(_ o: CRObj, doused: Bool) {
        o.alive = false
        let i = o.tag
        guard i < ex.smokes.count else { return }
        let wasReported = ex.smokes[i].state == 2
        ex.smokes[i].state = 3
        burst(o.x, o.y - 8, 30, [hexC(0xE8F0F8), hexC(0xB8C8D0), hexC(0x8A9AA8)], kind: 4)
        sfx(CRSound.sizzle)
        addMoney(20, "Fire's out")
        ex.bond += 1
        radioCall("smoke.out.\(day).\(i)", [
            ln("hal", wasReported ? "Crews just radioed. They got there and found nothing but a soggy ranger and a lot of steam. Ha! Good work, Nine." :
                "Smoke's gone. Did you just... put that out yourself? With an axe? I'm putting you in for a commendation. And a nap."),
        ])
        save()
    }

    // MARK: Fire Finder

    func openFinder() {
        activity = .finder
        finder = FinderState()
        finder.bearing = Double(Int.random(in: 0..<36) * 10)
        sfx(CRSound.menuOpen)
    }

    var visibleSmokes: [(index: Int, bearing: Double, dist: Double)] {
        ex.smokes.enumerated().compactMap { i, s in
            guard s.state == 1 || s.state == 2 else { return nil }
            let p = CinderRidge.smokeSpots[s.spot]
            return (i, CinderRidge.bearing(from: CRLayout.towerPos, to: p), hypot(p.x - CRLayout.towerPos.x, p.y - CRLayout.towerPos.y))
        }
    }

    func updateFinder(_ p: PadInput) {
        if p.p(.b) || p.startPressed { activity = nil; sfx(CRSound.menuClose); return }
        if finder.miss > 0 { finder.miss -= 1 }
        let fast = p.h(.up) ? 2.4 : (p.h(.down) ? 0.25 : 0.9)
        if p.h(.left) { finder.bearing -= fast; finder.spin = -1 }
        else if p.h(.right) { finder.bearing += fast; finder.spin = 1 }
        else { finder.spin = 0 }
        if finder.bearing < 0 { finder.bearing += 360 }
        if finder.bearing >= 360 { finder.bearing -= 360 }
        if p.h(.left) || p.h(.right), t % 6 == 0 { sfx(CRSound.tick) }
        guard p.p(.a) else { return }
        let b = finder.bearing
        let hit = visibleSmokes.first { s in
            var d = abs(s.bearing - b); if d > 180 { d = 360 - d }
            return d <= 5
        }
        guard let hit else {
            finder.miss = 90
            sfx(CRSound.error)
            return
        }
        let reading = Int(b.rounded()) % 360
        if ex.smokes[hit.index].state == 2 {
            activity = nil
            say([ln("hal", "Already got that one logged, Nine. Crews are on it.")], radio: true)
            return
        }
        ex.smokes[hit.index].state = 2
        ex.reports += 1
        ex.bond += 1
        let halB = Int(CinderRidge.bearing(from: CRLayout.halTowerPos, to: CinderRidge.smokeSpots[ex.smokes[hit.index].spot]).rounded()) % 360
        activity = nil
        sfx(CRSound.radioOn)
        let place = smokePlace(ex.smokes[hit.index].spot)
        say([
            ln("wren", "Tower Four, Tower Nine. Smoke report, bearing \(String(format: "%03d", reading))."),
            ln("hal", "Copy, Nine. I've got it at \(String(format: "%03d", halB)) from Four. Cross those and it's sitting right about \(place)."),
            ln("hal", ex.reports == 1 ? "Your first smoke report! I'm marking it on the board. Crews are rolling. Forest Service pays fifteen bucks a report, by the way." :
                ["Nice spotting. Crews are on their way.", "Logged. You've got good eyes, Nine.", "That's a clean bearing. Elena used to be that quick."][ex.reports % 3]),
            ln("", "Reported! The fire is marked on your map. Put it out yourself for a bonus.", { [self] in addMoney(15, "Smoke report") }),
        ], radio: true) { [self] in save() }
    }

    func drawFinder(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.clear(hexC(0x120E10))
        let view = finder.bearing
        let fov = 80.0
        let top = 26, bottom = 150
        // Sky by time of day
        let a = ambientLight()
        let skyTop = lerpC(hexC(0x1E2A4A), hexC(0x6AA8D8), Int(min(1, (a.0 + a.1 + a.2) / 3) * 256))
        let skyLow = lerpC(hexC(0x3A3050), hexC(0xD8E8F0), Int(min(1, (a.0 + a.1 + a.2) / 3) * 256))
        for y in top..<bottom { cv.fill(20, y, W - 40, 1, lerpC(skyTop, skyLow, (y - top) * 256 / (bottom - top))) }
        func screenX(_ deg: Double) -> Double {
            var d = deg - view
            while d > 180 { d -= 360 }; while d < -180 { d += 360 }
            return Double(W) / 2 + d / fov * Double(W - 40)
        }
        // Ridges (far, near) as functions of bearing
        for x in 20..<(W - 20) {
            let deg = view + (Double(x) - Double(W) / 2) / Double(W - 40) * fov
            let far = 108 - Noise.fbm(deg / 30, 1, 77, octaves: 3) * 34
            let near = 128 - Noise.fbm(deg / 14, 5, 78, octaves: 3) * 22
            let nf = Int(far), nn = Int(near)
            if nf < bottom { cv.fill(x, nf, 1, bottom - nf, lerpC(hexC(0x6A7A9A), skyLow, 90)) }
            if nn < bottom { cv.fill(x, nn, 1, bottom - nn, hexC(0x2E4A3A)) }
            // Treetops along the near ridge
            if Int(deg * 3) % 4 == 0 { cv.fill(x, nn - 3, 1, 3, hexC(0x264032)) }
        }
        // Smoke plumes at their true bearings
        for s in visibleSmokes {
            let sx = screenX(s.bearing)
            guard sx > 10 && sx < Double(W - 10) else { continue }
            let scale = max(0.5, 1.6 - s.dist / 1400)
            for k in 0..<14 {
                let rise = Double(k) * 6 * scale
                let drift = sin(Double(t) * 0.02 + Double(k) * 0.6) * Double(k) * 0.8 + Double(k) * 1.2
                cv.circle(Int(sx + drift), Int(136 - rise), Int((3 + Double(k) * 0.9) * scale), hexC(0xB8B4AE), 150 - k * 8)
            }
        }
        // Window frame and sight slit
        cv.rect(19, top - 1, W - 38, bottom - top + 2, hexC(0x8A6A48))
        cv.fill(W / 2, top, 1, bottom - top, hexC(0xF0D070))
        cv.fill(W / 2 - 4, top, 9, 2, hexC(0xF0D070)); cv.fill(W / 2 - 4, bottom - 2, 9, 2, hexC(0xF0D070))
        // Compass tape
        cv.fill(20, bottom + 2, W - 40, 18, hexC(0x2A2018))
        var deg = (view - fov / 2).rounded(.down)
        while deg <= view + fov / 2 {
            let x = Int(screenX(deg))
            let d = (Int(deg) % 360 + 360) % 360
            if d % 5 == 0 {
                cv.fill(x, bottom + 2, 1, d % 15 == 0 ? 6 : 3, CinderRidge.cream)
                let inTape = x > 34 && x < W - 34
                if d % 45 == 0 && inTape {
                    let label = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][d / 45]
                    cv.textCentered(label, x, bottom + 9, CinderRidge.accent)
                } else if d % 15 == 0 && inTape { cv.textCentered("\(d)", x, bottom + 9, CinderRidge.dimText) }
            }
            deg += 1
        }
        // Osborne disc
        let cx = W / 2, cy = 268, R = 80
        cv.circle(cx, cy, R + 6, hexC(0x6A5038))
        cv.circle(cx, cy, R + 3, hexC(0xB89A68))
        let mm = worldMinimap
        let scale = 16.0
        for yy in -R...R {
            for xx in -R...R where xx * xx + yy * yy <= R * R {
                let wx = CRLayout.towerPos.x + Double(xx) * scale, wy = CRLayout.towerPos.y + Double(yy) * scale
                let mx = Int(wx / 7), my = Int(wy / 7)
                let c = (mx >= 0 && my >= 0 && mx < mm.w && my < mm.h) ? mm.px[my * mm.w + mx] : hexC(0xC8B890)
                cv.set(cx + xx, cy + yy, lerpC(c, hexC(0xE8DCB8), 70))
            }
        }
        for k in 0..<72 {
            let ang = Double(k) * 5 * .pi / 180
            let r0 = Double(R) - (k % 9 == 0 ? 8 : (k % 3 == 0 ? 5 : 3))
            cv.line(cx + Int(sin(ang) * r0), cy - Int(cos(ang) * r0), cx + Int(sin(ang) * Double(R)), cy - Int(cos(ang) * Double(R)), hexC(0x5A4028))
        }
        for s in ex.smokes where s.state == 2 {
            let p = CinderRidge.smokeSpots[s.spot]
            cv.circle(cx + Int((p.x - CRLayout.towerPos.x) / scale), cy + Int((p.y - CRLayout.towerPos.y) / scale), 3, hexC(0xE03A2A))
        }
        let ang = view * .pi / 180
        cv.line(cx, cy, cx + Int(sin(ang) * Double(R)), cy - Int(cos(ang) * Double(R)), hexC(0xC0302A))
        cv.line(cx + 1, cy, cx + 1 + Int(sin(ang) * Double(R)), cy - Int(cos(ang) * Double(R)), hexC(0xC0302A))
        cv.circle(cx, cy, 4, hexC(0x3A2A1A)); cv.circle(cx, cy, 2, hexC(0xF0D070))
        // Readout and help
        cv.bigText(String(format: "%03d°", Int(view.rounded()) % 360), 40, baseline: 218, size: 30, font: CRFont.display, CinderRidge.cream, tracking: 2)
        cv.text("BEARING", 42, 224, CinderRidge.dimText)
        cv.text(CinderRidge.compass(view).uppercased(), 42, 238, CinderRidge.accent)
        let helpX = W - 186
        var hy = 196
        func help(_ b: Pad?, _ label: String, _ text: String) {
            var x = helpX
            if let b { x += drawKey(cv, x, hy - 1, b) + 4 } else { cv.text(label, x, hy, CinderRidge.dimText); x += CRCanvas.textWidth(label) + 6 }
            cv.text(text, x, hy, CinderRidge.cream)
            hy += 18
        }
        help(nil, usingPad ? "Stick" : "A / D", "Turn the sight")
        help(nil, usingPad ? "Up/Down" : "W / S", "Faster / finer")
        help(.a, "", "Radio the bearing")
        help(.b, "", "Step away")
        if visibleSmokes.isEmpty { cv.textCentered("No smoke on the horizon. A quiet day.", W / 2, 6, CinderRidge.dimText) }
        else { cv.textCentered("Line the sight up with the smoke column, then radio it in.", W / 2, 6, CinderRidge.cream) }
        if finder.miss > 0 {
            panel(cv, W / 2 - 130, 60, 260, 24, alpha: 240, edge: hexC(0xC0502A))
            cv.textCentered("Nothing but trees on that line. Try again.", W / 2, 67, CinderRidge.cream)
        }
        _ = H
    }

    func drawSmallFire(_ cv: CRCanvas, _ o: CRObj, _ sx: Int, _ sy: Int) {
        let x = Int(o.x) - sx, y = Int(o.y) - sy
        cv.ellipseA(x, y, 14, 4, hexC(0x2A1A10), 150)
        for i in 0..<9 {
            let fl = sin(Double(t) * 0.35 + Double(i) * 1.3)
            let h = 6 + Int((fl + 1) * 4) + (i % 3 == 1 ? 4 : 0)
            let fx = x - 9 + i * 2
            for k in 0..<h {
                let c = k < 2 ? hexC(0xFFF0A0) : (k < h / 2 ? hexC(0xFFC040) : hexC(0xF0602A))
                cv.set(fx + Int(sin(Double(t + k * 3 + i) * 0.25)), y - 1 - k, c)
            }
        }
        cv.glow(x, y - 6, 18, hexC(0xFF8040), 120)
    }
}
