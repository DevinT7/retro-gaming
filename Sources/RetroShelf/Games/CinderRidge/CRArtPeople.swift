import Foundation

/// How a person looks. Used to build their walking sprite and their dialogue portrait.
struct CRLook {
    var skin: UInt32 = hexC(0xE0AC84)
    var hair: UInt32 = hexC(0x4A3122)
    var hairStyle = 0           // 0 short, 1 long, 2 bun, 3 bald, 4 ponytail, 5 curly
    var shirt: UInt32 = hexC(0xC8A86B)
    var shirt2: UInt32 = hexC(0x9C7F4A)
    var pattern = 0             // 0 plain, 1 plaid, 2 stripes
    var pants: UInt32 = hexC(0x3E5233)
    var boots: UInt32 = hexC(0x5A3A24)
    var hat = 0                 // 0 none, 1 ranger, 2 cap, 3 beanie, 4 bucket, 5 hard hat
    var hatColor: UInt32 = hexC(0x8A6A3A)
    var beard = false
    var beardColor: UInt32? = nil
    var glasses = false
    var apron: UInt32? = nil
    var vest: UInt32? = nil
    var scarf: UInt32? = nil
    var kid = false
    var eyes: UInt32 = hexC(0x3B2A20)
    var lips: UInt32? = nil
}

enum CRPeople {
    static let ink = hexC(0x21181C)

    // MARK: Walking sprites (18 x 26). dir: 0 down, 1 up, 2 right, 3 left. frame 0...3.

    static func sprite(_ L: CRLook, dir: Int, frame: Int) -> Img {
        if dir == 3 { return sprite(L, dir: 2, frame: frame).flippedX() }
        var im = Img(18, 26)
        let step = frame % 4
        let bob = (step == 1 || step == 3) ? -1 : 0
        let legTop = L.kid ? 20 : 19
        let beltY = legTop - 1
        let torsoTop = beltY - (L.kid ? 5 : 6) + bob
        let headCY = Double(torsoTop) - 3.6 + (L.kid ? 0.4 : 0)
        let skinD = shade(L.skin, 0.84)
        let hairD = shade(L.hair, 0.78)

        func shirtAt(_ x: Int, _ y: Int) -> UInt32 {
            var c = L.shirt
            switch L.pattern {
            case 1: if (x + y) % 4 == 0 || (x - y + 40) % 4 == 0 { c = L.shirt2 }
            case 2: if y % 2 == 0 { c = L.shirt2 }
            default: break
            }
            return c
        }

        if dir == 0 || dir == 1 {
            // Legs and boots
            let lUp = step == 1 ? 1 : 0, rUp = step == 3 ? 1 : 0
            for (x0, up) in [(6, lUp), (9, rUp)] {
                for y in (beltY + 1)...(22 - up) { for x in x0..<(x0 + 3) { im.set(x, y, x == x0 + 2 && x0 == 6 ? shade(L.pants, 0.82) : L.pants) } }
                im.fill(x0, 23 - up, 3, 2, L.boots)
                im.set(x0 + (x0 == 6 ? 0 : 2), 24 - up, shade(L.boots, 0.75))
            }
            // Torso
            for y in torsoTop...beltY {
                let inset = y == torsoTop ? 1 : 0
                for x in (5 + inset)...(12 - inset) {
                    var c = shirtAt(x, y)
                    if x >= 11 { c = shade(c, 0.86) }
                    im.set(x, y, c)
                }
            }
            im.fill(5, beltY, 8, 1, hexC(0x3A2618))
            if dir == 0 { im.set(9, beltY, hexC(0xC9A94A)) }
            if let v = L.vest {
                for y in torsoTop...(beltY - 1) { im.set(5, y, v); im.set(6, y, v); im.set(11, y, v); im.set(12, y, v) }
                im.fill(5, torsoTop + 3, 8, 1, hexC(0xE8E8D0))
            }
            if let a = L.apron, dir == 0 {
                im.fill(6, torsoTop + 2, 6, beltY - torsoTop + 2, a)
                im.fill(7, torsoTop + 1, 4, 1, a)
            }
            if let s = L.scarf { im.fill(6, torsoTop, 6, 2, s); im.set(dir == 0 ? 10 : 7, torsoTop + 2, s) }
            // Arms swing opposite to legs
            let la = step == 1 ? 1 : (step == 3 ? -1 : 0)
            for (x, sw) in [(4, la), (13, -la)] {
                for y in (torsoTop + 1)...(torsoTop + 4) { im.set(x, y + max(0, sw), shade(shirtAt(x, y), x == 13 ? 0.82 : 0.95)) }
                im.set(x, torsoTop + 5 + sw, x == 13 ? skinD : L.skin)
            }
            // Long hair behind the shoulders (front view shows it at the sides)
            if L.hairStyle == 1 || (dir == 1 && L.hairStyle == 4) {
                let bottom = dir == 1 ? torsoTop + 4 : torsoTop + 2
                for y in Int(headCY)...bottom { im.set(5, y, L.hair); im.set(12, y, hairD) }
                if dir == 1 { im.fill(6, torsoTop, 6, bottom - torsoTop + 1, L.hair) }
            }
            if L.hairStyle == 5 { im.ellipse(9, headCY - 0.5, 5.6, 5.4, L.hair) }
            // Head
            im.ellipse(9, headCY, 4.5, 4.7) { dx, dy in
                if dir == 1 && L.hairStyle != 3 { return dx > 0.4 ? hairD : L.hair }
                return (dx > 0.5 || dy > 0.62) ? skinD : L.skin
            }
            if dir == 0 {
                // Hair on top and sides
                if L.hairStyle != 3 {
                    im.ellipse(9, headCY, 4.5, 4.7) { dx, dy in
                        if dy < -0.32 { return dx > 0.45 ? hairD : L.hair }
                        if dy < 0.05 && abs(dx) > 0.78 { return L.hair }
                        if dy < -0.12 && (Int((dx + 1) * 6) % 3 == 0) { return L.hair }
                        return nil
                    }
                }
                let ey = Int(headCY.rounded()) + 1
                if L.glasses {
                    im.fill(6, ey, 2, 1, hexC(0x9FC4D8)); im.fill(10, ey, 2, 1, hexC(0x9FC4D8)); im.fill(8, ey, 2, 1, hexC(0x3A3030))
                }
                im.set(7, ey, L.eyes); im.set(7, ey + 1, L.eyes)
                im.set(10, ey, L.eyes); im.set(10, ey + 1, L.eyes)
                if L.beard {
                    let bc = L.beardColor ?? L.hair
                    im.ellipse(9, headCY + 2.6, 4.0, 2.6) { _, dy in dy > -0.3 ? bc : nil }
                    im.set(8, ey + 2, shade(bc, 0.7)); im.set(9, ey + 2, shade(bc, 0.7))
                } else {
                    im.set(6, ey + 2, lerpC(L.skin, hexC(0xE07A6A), 70)); im.set(11, ey + 2, lerpC(L.skin, hexC(0xE07A6A), 70))
                }
            } else if L.hairStyle == 4 {
                im.fill(8, Int(headCY) + 2, 2, 5, hairD)
            }
            if L.hairStyle == 2 { im.ellipse(9, headCY - 4.6, 2.4, 2.0, L.hair) }
            drawHat(&im, L, headCY: headCY, side: false, back: dir == 1)
        } else {
            // Side view, facing right.
            let fwd = step == 1 ? 1 : (step == 3 ? -1 : 0)
            // Back leg then front leg
            let backX = 7 - fwd * 2, frontX = 7 + fwd * 2
            for (lx, c) in [(backX, shade(L.pants, 0.78)), (frontX, L.pants)] {
                for y in (beltY + 1)...22 { im.fill(lx, y, 3, 1, c) }
                im.fill(lx, 23, 4, 2, c == L.pants ? L.boots : shade(L.boots, 0.8))
            }
            for y in torsoTop...beltY {
                for x in 6...11 {
                    var c = shirtAt(x, y)
                    if x <= 6 { c = shade(c, 0.86) }
                    if y == torsoTop && (x == 6 || x == 11) { continue }
                    im.set(x, y, c)
                }
            }
            im.fill(6, beltY, 6, 1, hexC(0x3A2618))
            if let v = L.vest { for y in torsoTop...(beltY - 1) { im.set(6, y, v); im.set(10, y, v); im.set(11, y, v) }; im.fill(6, torsoTop + 3, 6, 1, hexC(0xE8E8D0)) }
            if let a = L.apron { im.fill(10, torsoTop + 2, 3, beltY - torsoTop + 2, a) }
            if let s = L.scarf { im.fill(7, torsoTop, 5, 2, s); im.set(6, torsoTop + 2, s) }
            if L.hairStyle == 1 { for y in Int(headCY)...(torsoTop + 3) { im.fill(6, y, 2, 1, L.hair) } }
            if L.hairStyle == 4 { im.fill(4, Int(headCY) + 1, 2, 5, L.hair); im.set(5, Int(headCY), L.hair) }
            if L.hairStyle == 5 { im.ellipse(8.6, headCY - 0.5, 5.4, 5.4, L.hair) }
            // Head
            im.ellipse(9.6, headCY, 4.3, 4.7) { dx, dy in (dx < -0.55 || dy > 0.65) ? skinD : L.skin }
            if L.hairStyle != 3 {
                im.ellipse(9.6, headCY, 4.3, 4.7) { dx, dy in
                    if dy < -0.3 || dx < -0.1 { return dx < -0.5 ? hairD : L.hair }
                    if dy < 0.1 && dx < 0.2 { return L.hair }
                    return nil
                }
            }
            if L.hairStyle == 2 { im.ellipse(7.5, headCY - 4.0, 2.2, 2.0, L.hair) }
            let ey = Int(headCY.rounded()) + 1
            im.set(13, ey + 1, skinD)        // nose
            im.set(12, ey, L.eyes); im.set(12, ey + 1, L.eyes)
            if L.glasses { im.set(13, ey, hexC(0x9FC4D8)); im.set(11, ey, hexC(0x3A3030)) }
            if L.beard {
                let bc = L.beardColor ?? L.hair
                im.ellipse(10.5, headCY + 2.8, 3.6, 2.4) { dx, dy in dy > -0.4 && dx > -0.6 ? bc : nil }
            }
            // Front arm
            let ax = 8 + fwd
            for y in (torsoTop + 1)...(torsoTop + 4) { im.fill(ax, y, 2, 1, shade(shirtAt(ax, y), 0.9)) }
            im.fill(ax + (fwd > 0 ? 1 : 0), torsoTop + 5, 2, 1, L.skin)
            drawHat(&im, L, headCY: headCY, side: true, back: false)
        }
        im.outline()
        return im
    }

    private static func drawHat(_ im: inout Img, _ L: CRLook, headCY: Double, side: Bool, back: Bool) {
        let c = L.hatColor, d = shade(c, 0.72), lt = lerpC(c, hexC(0xFFFFFF), 50)
        let cx = side ? 9.4 : 9.0
        switch L.hat {
        case 1: // ranger campaign hat
            im.ellipse(cx, headCY - 2.6, 7.2, 1.7) { _, dy in dy < 0 ? lt : d }
            for (i, y) in stride(from: Int(headCY) - 6, through: Int(headCY) - 3, by: 1).enumerated() {
                let half = i == 0 ? 2 : 3
                for x in (Int(cx) - half)...(Int(cx) + half - (side ? 0 : 1)) { im.set(x, y, i == 3 ? hexC(0x3A2A1A) : (x > Int(cx) ? d : c)) }
            }
            if !side { im.set(Int(cx) - 1, Int(headCY) - 6, d); im.set(Int(cx), Int(headCY) - 6, d) }
        case 2: // cap
            im.ellipse(cx, headCY - 1.6, 4.7, 3.3) { dx, dy in dy < 0.2 ? (dx > 0.4 ? d : c) : nil }
            if side { im.fill(Int(cx) + 3, Int(headCY) - 1, 3, 1, d) }
            else if !back { im.fill(5, Int(headCY) - 1, 8, 1, d) }
        case 3: // beanie
            im.ellipse(cx, headCY - 1.4, 4.8, 3.8) { dx, dy in
                if dy > 0.45 { return nil }
                if dy > 0.15 { return d }
                return (Int((dx + 2) * 5) % 2 == 0) ? c : lt
            }
            im.ellipse(cx, headCY - 5.4, 1.4, 1.2, hexC(0xF2EEE6))
        case 4: // bucket hat
            im.ellipse(cx, headCY - 1.9, 6.0, 1.8) { _, dy in dy < 0 ? c : d }
            im.ellipse(cx, headCY - 3.4, 3.8, 2.6) { dx, _ in dx > 0.3 ? d : lt }
        case 5: // hard hat
            im.ellipse(cx, headCY - 1.8, 5.0, 3.8) { dx, dy in dy > 0.35 ? nil : (dx < -0.3 && dy < -0.2 ? lt : c) }
            im.fill(Int(cx) - 5, Int(headCY) - 1, 10, 1, d)
        default: break
        }
    }

    // MARK: Roll (a tucked tumble), 20 x 20 frames. dir: 0 down, 1 up, 2 right, 3 left. phase 0...7.

    static func rollBall(_ L: CRLook, dir: Int, phase: Int) -> Img {
        if dir == 3 { return rollBall(L, dir: 2, phase: phase).flippedX() }
        var im = Img(20, 20)
        let cx = 10.0, cy = 11.0, R = 6.6
        let th = Double(phase) / 8 * 2 * .pi
        let shirtD = shade(L.shirt, 0.78), hairD = shade(L.hair, 0.78)
        let headTop = L.hat != 0 ? shade(L.hatColor, 0.82) : L.hair
        let rim = lerpC(shade(L.shirt, 0.45), hexC(0x21181C), 120)
        func body() {
            im.ellipse(cx, cy, R, R) { dx, dy in
                let l = -dx * 0.45 - dy * 0.55
                return l > 0.25 ? lerpC(L.shirt, hexC(0xFFFFFF), 40) : (l < -0.3 ? shirtD : L.shirt)
            }
        }
        if dir == 2 {
            // Side tumble: head travels clockwise around the ball.
            let a = -Double.pi / 2 + th
            body()
            // Legs tucked opposite the head
            im.ellipse(cx, cy, R, R) { dx, dy in
                var d = atan2(dy, dx) - (a + .pi)
                while d > .pi { d -= 2 * .pi }; while d < -.pi { d += 2 * .pi }
                return abs(d) < 0.9 && dx * dx + dy * dy > 0.15 ? L.pants : nil
            }
            for off in [-0.45, 0.45] {
                let b = a + .pi + off
                im.ellipse(cx + cos(b) * 6.2, cy + sin(b) * 6.2, 1.8, 1.8, L.boots)
            }
            let hx = cx + cos(a) * 4.6, hy = cy + sin(a) * 4.6
            im.ellipse(hx, hy, 5.1, 5.1, rim)
            im.ellipse(hx, hy, 4.2, 4.2) { dx, dy in dx * cos(a) + dy * sin(a) > -0.2 ? headTop : (dx > 0.3 ? shade(L.skin, 0.85) : L.skin) }
            if L.hat == 1 {
                let bx = cx + cos(a) * 8.2, by = cy + sin(a) * 8.2
                im.line(Int(bx - sin(a) * 4), Int(by + cos(a) * 4), Int(bx + sin(a) * 4), Int(by - cos(a) * 4), shade(L.hatColor, 0.75))
            }
            im.set(Int(cx + cos(a + .pi / 2) * 6), Int(cy + sin(a + .pi / 2) * 6), L.skin)
        } else {
            // Forward/backward tumble: the head rolls over the top toward (or away from) the camera.
            let sgn = dir == 0 ? 1.0 : -1.0
            let hy = cy - cos(th) * 4.8 * sgn
            let headFront = sin(th) > 0
            let footY = cy + cos(th) * 5.2 * sgn
            func head() {
                im.ellipse(cx, hy, 5.2, 4.9, rim)
                im.ellipse(cx, hy, 4.3, 4.0) { dx, dy in
                    if !headFront || dir == 1 { return dx > 0.4 ? hairD : headTop }
                    if dy < -0.15 { return headTop }
                    return dx > 0.5 ? shade(L.skin, 0.85) : L.skin
                }
                if headFront && dir == 0 && hy > cy - 2 { im.set(Int(cx) - 2, Int(hy) + 1, L.eyes); im.set(Int(cx) + 1, Int(hy) + 1, L.eyes) }
            }
            func feet() { im.ellipse(cx - 2.6, footY, 1.9, 1.7, L.boots); im.ellipse(cx + 2.6, footY, 1.9, 1.7, L.boots) }
            if !headFront { head() } else { feet() }
            body()
            im.ellipse(cx, cy + cos(th) * 3 * sgn, R * 0.8, 2.4) { _, _ in L.pants }
            if headFront { head() } else { feet() }
            im.set(Int(cx) - 6, Int(cy), L.skin); im.set(Int(cx) + 6, Int(cy), L.skin)
        }
        im.outline()
        return im
    }

    // MARK: Portraits (48 x 48) for the dialogue box

    static func portrait(_ L: CRLook, blink: Bool, talk: Bool) -> Img {
        var im = Img(48, 48)
        let skinL = lerpC(L.skin, hexC(0xFFF1E0), 50), skinD = shade(L.skin, 0.82), skinDD = shade(L.skin, 0.68)
        let hairL = lerpC(L.hair, hexC(0xFFFFFF), 40), hairD = shade(L.hair, 0.72)
        let headCY = L.kid ? 24.0 : 21.0
        // Hair behind the head
        switch L.hairStyle {
        case 1:
            im.ellipse(24, headCY + 3, 14.5, 17) { dx, _ in dx > 0.3 ? hairD : L.hair }
            im.fill(9, 34, 6, 12, L.hair); im.fill(33, 34, 6, 12, hairD)
        case 4: im.ellipse(37.5, headCY + 6, 3.4, 9) { dx, _ in dx > 0 ? hairD : L.hair }
        case 5: im.ellipse(24, headCY - 3, 16, 14) { dx, dy in
            let bump = Noise.white(Int((dx + 2) * 9), Int((dy + 2) * 9), 7) > 0.8
            return bump ? hairL : (dx > 0.35 ? hairD : L.hair)
        }
        default: break
        }
        // Shoulders
        im.ellipse(24, 54, 22, 17) { dx, dy in
            var c = L.shirt
            let x = Int((dx + 1) * 22), y = Int((dy + 1) * 17)
            if L.pattern == 1, (x / 3 + y / 3) % 2 == 0 || x % 6 == 0 { c = L.shirt2 }
            if L.pattern == 2, y % 4 < 2 { c = L.shirt2 }
            if dx > 0.45 { c = shade(c, 0.85) }
            return c
        }
        if let v = L.vest {
            im.ellipse(24, 54, 22, 17) { dx, _ in abs(dx) > 0.36 ? v : nil }
            im.fill(4, 42, 10, 2, hexC(0xE8E8D8)); im.fill(34, 42, 10, 2, hexC(0xE8E8D8))
        }
        if let a = L.apron { im.fill(14, 40, 20, 8, a); im.fill(14, 39, 2, 1, a); im.fill(32, 39, 2, 1, a) }
        // Neck and collar
        im.fill(19, Int(headCY) + 9, 10, 10, skinD)
        im.ellipse(24, headCY + 17, 5, 4) { _, dy in dy < 0.2 ? skinD : nil }
        if let s = L.scarf { im.ellipse(24, headCY + 18.5, 12, 4.5) { dx, _ in dx > 0.4 ? shade(s, 0.8) : s } }
        else { im.fill(17, Int(headCY) + 16, 3, 3, shade(L.shirt, 0.8)); im.fill(28, Int(headCY) + 16, 3, 3, shade(L.shirt, 0.8)) }
        // Ears
        im.ellipse(12.6, headCY + 1, 2.4, 3.4) { dx, _ in dx < 0 ? L.skin : skinD }
        im.ellipse(35.4, headCY + 1, 2.4, 3.4) { dx, _ in dx > 0 ? skinD : L.skin }
        // Face
        im.ellipse(24, headCY, 11.2, 13) { dx, dy in
            let l = -dx * 0.5 - dy * 0.55 + 0.1 - (dx * dx + dy * dy) * 0.35
            if l > 0.28 { return skinL }
            if l > -0.18 { return L.skin }
            if l > -0.42 { return skinD }
            return skinDD
        }
        // Cheeks
        im.fill(15, Int(headCY) + 4, 3, 2, lerpC(L.skin, hexC(0xE0705A), 60))
        im.fill(30, Int(headCY) + 4, 3, 2, lerpC(L.skin, hexC(0xE0705A), 60))
        // Hair on top
        if L.hairStyle != 3 {
            im.ellipse(24, headCY - 6.5, 12.6, 9.4) { dx, dy in
                if dy > 0.25 {
                    // Fringe: a jagged lower edge
                    let k = Int((dx + 1) * 6)
                    if dy > 0.25 + Double(k % 3) * 0.12 { return nil }
                }
                let l = -dx * 0.6 - dy * 0.4
                return l > 0.45 ? hairL : (l < -0.25 ? hairD : L.hair)
            }
            im.fill(12, Int(headCY) - 4, 2, 7, L.hair); im.fill(34, Int(headCY) - 4, 2, 7, hairD)
        } else {
            im.fill(12, Int(headCY) - 2, 2, 4, hairD); im.fill(34, Int(headCY) - 2, 2, 4, hairD)
        }
        if L.hairStyle == 2 { im.ball(24, headCY - 15, 5, 4.4, light: hairL, mid: L.hair, dark: hairD) }
        // Eyes
        let ey = Int(headCY) + 1
        let brow = L.hairStyle == 3 ? shade(L.hair, 0.6) : hairD
        im.fill(16, ey - 4, 5, 1, brow); im.fill(27, ey - 4, 5, 1, brow)
        im.set(16, ey - 3, brow); im.set(31, ey - 3, brow)
        if blink {
            im.fill(17, ey, 4, 1, skinDD); im.fill(27, ey, 4, 1, skinDD)
        } else {
            for ex in [17, 27] {
                im.fill(ex, ey - 1, 4, 3, hexC(0xF4EFE8))
                im.fill(ex + 1, ey - 1, 2, 3, L.eyes)
                im.set(ex + 1, ey - 1, hexC(0xFFFFFF))
                im.fill(ex, ey - 2, 4, 1, shade(L.skin, 0.55))
            }
        }
        // Nose
        im.set(25, ey + 3, skinD); im.set(25, ey + 4, skinDD); im.set(23, ey + 5, skinD); im.set(24, ey + 5, skinDD)
        // Mouth
        let mouthC = L.lips ?? lerpC(shade(L.skin, 0.6), hexC(0xB0484A), 120)
        if talk {
            im.fill(21, ey + 8, 6, 2, hexC(0x5A2228)); im.fill(22, ey + 10, 4, 1, hexC(0x5A2228)); im.fill(22, ey + 8, 4, 1, hexC(0xF0E6E0))
        } else {
            im.fill(21, ey + 8, 6, 1, mouthC); im.set(20, ey + 7, mouthC); im.set(27, ey + 7, mouthC)
        }
        if L.beard {
            let bc = L.beardColor ?? L.hair, bd = shade(bc, 0.75)
            im.ellipse(24, headCY + 6.5, 11, 9.5) { dx, dy in dy < -0.35 ? nil : (dx > 0.4 ? bd : bc) }
            im.fill(19, ey + 6, 10, 2, bd)
            if talk { im.fill(21, ey + 8, 6, 2, hexC(0x4A1E22)) } else { im.fill(21, ey + 8, 6, 1, shade(bc, 0.55)) }
        }
        if L.glasses {
            let fr = hexC(0x2E2A2A)
            for ex in [15, 26] {
                im.fill(ex, ey - 3, 7, 1, fr); im.fill(ex, ey + 3, 7, 1, fr)
                im.fill(ex, ey - 3, 1, 7, fr); im.fill(ex + 6, ey - 3, 1, 7, fr)
            }
            im.fill(22, ey - 1, 4, 1, fr)
        }
        // Hats
        let c = L.hatColor, d = shade(c, 0.72), lt = lerpC(c, hexC(0xFFFFFF), 60)
        let hy = headCY - 10
        switch L.hat {
        case 1:
            im.ellipse(24, hy + 1, 21, 4.6) { _, dy in dy < -0.1 ? lt : d }
            for y in Int(hy) - 10...Int(hy) {
                let t = Double(y - Int(hy) + 10) / 10
                let half = Int(7 + t * 4)
                for x in (24 - half)...(23 + half) { im.set(x, y, y >= Int(hy) - 2 ? hexC(0x3A2A1A) : (x > 25 ? d : c)) }
            }
            im.fill(22, Int(hy) - 10, 4, 3, d)
        case 2:
            im.ellipse(24, hy + 3, 13.5, 9) { dx, dy in dy > 0.3 ? nil : (dx > 0.4 ? d : (dx < -0.4 && dy < -0.3 ? lt : c)) }
            im.ellipse(24, hy + 6, 14, 3.2) { _, _ in d }
        case 3:
            im.ellipse(24, hy + 4, 13.5, 11) { dx, dy in
                if dy > 0.4 { return nil }
                if dy > 0.05 { return d }
                return Int((dx + 1) * 10) % 2 == 0 ? c : lt
            }
            im.ball(24, hy - 7, 3.5, 3.5, light: hexC(0xFFFFFF), mid: hexC(0xEDE6DA), dark: hexC(0xC8BFB0))
        case 4:
            im.ellipse(24, hy + 6, 17, 4.5) { _, dy in dy < 0 ? c : d }
            im.ellipse(24, hy + 1, 11, 7.5) { dx, _ in dx > 0.3 ? d : lt }
        case 5:
            im.ellipse(24, hy + 3, 14, 11) { dx, dy in dy > 0.4 ? nil : (dx < -0.3 && dy < -0.2 ? lt : (dx > 0.5 ? d : c)) }
            im.fill(8, Int(hy) + 6, 32, 2, d)
            im.fill(22, Int(hy) - 7, 4, 12, lt)
        default: break
        }
        im.outline(0.45)
        return im
    }

    /// The walkie-talkie shown when someone speaks over the radio.
    static func radioPortrait(led: Bool) -> Img {
        var im = Img(48, 48)
        im.fill(29, 3, 3, 12, hexC(0x2A2A2E)); im.fill(29, 2, 3, 2, hexC(0x555560))
        for y in 12..<46 {
            for x in 13..<36 {
                let edge = (x == 13 || x == 35 || y == 12 || y == 45)
                var c = x > 31 ? hexC(0x2E3A33) : hexC(0x3C4A40)
                if x < 16 { c = hexC(0x4C5C50) }
                if edge { c = hexC(0x232A25) }
                im.set(x, y, c)
            }
        }
        im.fill(13, 12, 1, 1, 0); im.fill(35, 12, 1, 1, 0); im.fill(13, 45, 1, 1, 0); im.fill(35, 45, 1, 1, 0)
        im.fill(17, 16, 15, 8, hexC(0x1A221C))
        im.fill(18, 17, 13, 6, led ? hexC(0x8FD18A) : hexC(0x557A52))
        for y in stride(from: 27, to: 41, by: 3) { im.fill(18, y, 13, 1, hexC(0x1E2620)) }
        im.fill(20, 9, 4, 3, hexC(0x222226))
        im.ball(22, 8, 2.5, 2, light: hexC(0x888890), mid: hexC(0x5A5A62), dark: hexC(0x333338))
        im.fill(33, 14, 2, 2, led ? hexC(0xFF5A3A) : hexC(0x6A2A20))
        im.outline(0.4)
        return im
    }
}
