import Foundation

/// Pixel art for Westbound: portraits, people, the wagon team, scenery, landmarks and event icons.
extension Westbound {

    // MARK: Portraits

    /// Draws a 16x16-cell face scaled by `s`. Mood: 0 happy, 1 neutral, 2 unwell, 3 sick, 4 dead.
    func drawFace(_ fb: Framebuffer, _ x: Int, _ y: Int, _ look: Look, scale s: Int, mood: Int) {
        var skin = Self.skinTones[look.skin % Self.skinTones.count]
        var hair = Self.hairColors[look.hair % Self.hairColors.count]
        var shirt = Self.shirtColors[look.shirt % Self.shirtColors.count]
        var hatC = C(0x6A4A30)
        if mood == 3 { skin = mix(skin, C(0xA8C878), 0.35) }
        if mood == 4 {
            func gray(_ c: UInt32) -> UInt32 {
                let v = (Int((c >> 16) & 0xFF) + Int((c >> 8) & 0xFF) + Int(c & 0xFF)) / 3
                return rgb(v * 3 / 4 + 20, v * 3 / 4 + 20, v * 3 / 4 + 28)
            }
            skin = gray(skin); hair = gray(hair); shirt = gray(shirt); hatC = gray(hatC)
        }
        func p(_ px: Int, _ py: Int, _ w: Int, _ h: Int, _ c: UInt32) { fb.fill(x + px * s, y + py * s, w * s, h * s, c) }
        let shade = dim(skin, 0.82)

        // Shoulders, neck, head, ears.
        p(2, 13, 12, 3, shirt)
        p(1, 14, 14, 2, shirt)
        p(6, 13, 4, 1, mix(shirt, C(0xFFFFFF), 0.35))
        p(6, 11, 4, 2, shade)
        p(5, 3, 6, 9, skin)
        p(4, 4, 8, 7, skin)
        p(3, 6, 1, 2, shade); p(12, 6, 1, 2, shade)

        // Hair.
        switch look.style {
        case 1:
            p(5, 1, 6, 1, hair); p(4, 2, 8, 2, hair); p(3, 3, 2, 9, hair); p(11, 3, 2, 9, hair)
        case 2:
            p(4, 2, 8, 2, hair); p(4, 4, 1, 2, hair); p(11, 4, 1, 2, hair); p(6, 0, 4, 2, hair)
        case 3:
            p(4, 4, 1, 3, hair); p(11, 4, 1, 3, hair); p(5, 3, 1, 1, hair); p(10, 3, 1, 1, hair)
        default:
            p(5, 1, 6, 1, hair); p(4, 2, 8, 2, hair); p(4, 4, 1, 2, hair); p(11, 4, 1, 2, hair)
        }

        // Eyes and brows.
        let eye = C(0x2A1A12)
        if mood == 4 {
            p(6, 6, 1, 1, eye); p(9, 6, 1, 1, eye)
            p(5, 5, 1, 1, eye); p(7, 7, 1, 1, eye); p(8, 5, 1, 1, eye); p(10, 7, 1, 1, eye)
            p(5, 7, 1, 1, eye); p(7, 5, 1, 1, eye); p(8, 7, 1, 1, eye); p(10, 5, 1, 1, eye)
        } else {
            p(6, 6, 1, 1, eye); p(9, 6, 1, 1, eye)
            let brow = dim(hair, 0.85)
            if mood >= 2 { p(5, 4, 2, 1, brow); p(9, 4, 2, 1, brow) } else { p(6, 4, 1, 1, brow); p(9, 4, 1, 1, brow) }
            if mood == 3 { p(6, 7, 1, 1, shade); p(9, 7, 1, 1, shade) }
        }
        p(7, 8, 2, 1, shade)

        // Beard, then mouth.
        if look.beard { p(4, 8, 8, 3, hair); p(5, 11, 6, 1, hair); p(3, 6, 1, 3, hair); p(12, 6, 1, 3, hair) }
        let mouth = look.beard ? mix(hair, C(0xD07060), 0.5) : C(0x9A4A40)
        switch mood {
        case 0: p(6, 9, 1, 1, mouth); p(7, 10, 2, 1, mouth); p(9, 9, 1, 1, mouth)
        case 1: p(7, 10, 2, 1, mouth)
        default: p(6, 10, 1, 1, mouth); p(7, 9, 2, 1, mouth); p(9, 10, 1, 1, mouth)
        }
        if look.female && mood <= 1 { p(5, 8, 1, 1, C(0xE89080)); p(10, 8, 1, 1, C(0xE89080)) }

        // Hats.
        switch look.hat {
        case 1:
            p(4, 0, 8, 3, hatC); p(4, 2, 8, 1, dim(hatC, 0.6)); p(2, 3, 12, 1, hatC)
        case 2:
            let bc = mix(shirt, C(0xFFFFFF), 0.5)
            p(4, 0, 8, 1, bc); p(3, 1, 10, 2, bc); p(3, 3, 2, 8, bc); p(11, 3, 2, 8, bc)
            p(5, 1, 1, 1, dim(bc, 0.8)); p(8, 2, 1, 1, dim(bc, 0.8)); p(10, 1, 1, 1, dim(bc, 0.8))
            p(6, 12, 4, 1, dim(shirt, 0.7))
        case 3:
            let cc = dim(shirt, 0.7)
            p(4, 1, 8, 2, cc); p(2, 3, 9, 1, cc)
        default: break
        }
        if mood == 3 { p(12, 3, 1, 2, C(0x8CC4EE)) }
    }

    /// A framed portrait: 16*s + 4 pixels square.
    func drawPortrait(_ fb: Framebuffer, _ x: Int, _ y: Int, _ look: Look, mood: Int, scale s: Int = 3) {
        let size = 16 * s + 4
        fb.fill(x, y, size, size, C(0x3A2418))
        fb.gradient(x + 2, y + 2, size - 4, size - 4, mood == 4 ? C(0x5A5A68) : C(0x8CB8D8), mood == 4 ? C(0x3A3A48) : C(0xD8E8C0))
        drawFace(fb, x + 2, y + 2, look, scale: s, mood: mood)
        fb.rect(x + 1, y + 1, size - 2, size - 2, C(0xC9A877))
    }

    func memberPortrait(_ fb: Framebuffer, _ x: Int, _ y: Int, _ i: Int, scale s: Int) {
        guard party.indices.contains(i) else { return }
        drawPortrait(fb, x, y, party[i].look, mood: mood(party[i]), scale: s)
    }

    /// A standing or walking figure about 7x16 pixels; feet at `gy`.
    func drawPerson(_ fb: Framebuffer, _ x: Int, _ gy: Int, _ look: Look, step: Int, left: Bool = true) {
        let skin = Self.skinTones[look.skin % Self.skinTones.count]
        let hair = Self.hairColors[look.hair % Self.hairColors.count]
        let shirt = Self.shirtColors[look.shirt % Self.shirtColors.count]
        let dark = C(0x2A1A12)
        if look.female {
            fb.fill(x + 1, gy - 7, 5, 6, dim(shirt, 0.75))
            fb.fill(x, gy - 2, 7, 1, dim(shirt, 0.75))
            fb.fill(x + 1 + step % 2, gy - 1, 2, 1, dark); fb.fill(x + 4 - step % 2, gy - 1, 2, 1, dark)
        } else {
            let leg = C(0x4A3A2A)
            fb.fill(x + 2, gy - 6, 1, 6 - step % 2, leg)
            fb.fill(x + 4, gy - 6, 1, 6 - (step + 1) % 2, leg)
            fb.fill(x + 1, gy - 1, 2, 1, dark); fb.fill(x + 4, gy - 1, 2, 1, dark)
        }
        fb.fill(x + 1, gy - 11, 5, 5, shirt)
        fb.fill(left ? x : x + 6, gy - 10 + step % 2, 1, 3, skin)
        fb.fill(x + 2, gy - 15, 3, 4, skin)
        switch look.hat {
        case 1:
            fb.fill(x + 1, gy - 15, 5, 1, C(0x6A4A30)); fb.fill(x + 2, gy - 17, 3, 2, C(0x6A4A30))
        case 2:
            let bc = mix(shirt, C(0xFFFFFF), 0.5)
            fb.fill(x + 2, gy - 16, 4, 2, bc); fb.fill(left ? x + 4 : x + 1, gy - 15, 2, 3, bc)
        case 3:
            fb.fill(x + 2, gy - 16, 3, 1, dim(shirt, 0.7)); fb.fill(left ? x + 1 : x + 4, gy - 15, 2, 1, dim(shirt, 0.7))
        default:
            fb.fill(x + 2, gy - 16, 3, 1, hair)
            if look.style == 1 || look.female { fb.fill(left ? x + 4 : x + 1, gy - 15, 2, 4, hair) }
        }
        if look.beard { fb.fill(x + 2, gy - 12, 3, 1, hair) }
        fb.set(left ? x + 2 : x + 4, gy - 14, dark)
    }

    // MARK: Wagon team

    func drawWagon(_ fb: Framebuffer, _ x: Int, _ gy: Int, anim: Int, moving: Bool) {
        let step = moving ? (anim / 6) % 4 : 0
        drawOx(fb, x + 3, gy - 1, step, C(0x6B4226))
        drawOx(fb, x, gy, (step + 2) % 4, C(0x8A5A34))
        fb.line(x + 14, gy - 7, x + 24, gy - 7, C(0x4A2E1A))
        let wx = x + 22
        fb.fill(wx, gy - 12, 32, 6, C(0x7A4A28))
        fb.fill(wx, gy - 12, 32, 1, C(0xA8703F))
        fb.fill(wx, gy - 7, 32, 1, C(0x4A2E1A))
        for i in 0..<30 {
            let c = Double(i - 15) / 15.0
            let hgt = Int(14 - c * c * 5)
            fb.fill(wx + 1 + i, gy - 12 - hgt, 1, hgt, i % 7 == 3 ? C(0xD8CBB0) : C(0xF2EAD8))
        }
        fb.fill(wx + 1, gy - 20, 2, 8, C(0x5A3A2A))
        fb.fill(wx + 30, gy - 11, 3, 2, C(0x6A6A6A))
        drawWheel(fb, wx + 6, gy - 4, 4, moving ? anim : 0)
        drawWheel(fb, wx + 26, gy - 5, 5, moving ? anim : 0)
    }

    func drawWheel(_ fb: Framebuffer, _ cx: Int, _ cy: Int, _ r: Int, _ anim: Int) {
        let a = -Double(anim) * 0.15
        for k in 0..<2 {
            let ang = a + Double(k) * .pi / 2
            let dx = Int((cos(ang) * Double(r)).rounded()), dy = Int((sin(ang) * Double(r)).rounded())
            fb.line(cx - dx, cy - dy, cx + dx, cy + dy, C(0x8A6A48))
        }
        fb.circle(cx, cy, r, C(0x3A2418), filled: false)
        fb.set(cx, cy, C(0x2A1A12))
    }

    func drawOx(_ fb: Framebuffer, _ x: Int, _ gy: Int, _ step: Int, _ color: UInt32) {
        let dark = dim(color, 0.6)
        fb.fill(x + 3, gy - 10, 11, 6, color)
        fb.fill(x + 4, gy - 11, 8, 1, color)
        fb.fill(x, gy - 12, 4, 4, color)
        fb.set(x - 1, gy - 10, dark)
        fb.set(x, gy - 13, C(0xEAD4AA)); fb.set(x + 3, gy - 13, C(0xEAD4AA))
        fb.set(x + 1, gy - 11, C(0x000000))
        for (k, lx) in [x + 4, x + 6, x + 10, x + 12].enumerated() {
            let lift = (step + k) % 2 == 0 ? 0 : 1
            fb.fill(lx, gy - 4, 1, 4 - lift, dark)
        }
        fb.set(x + 14, gy - 9, dark); fb.set(x + 15, gy - 8, dark); fb.set(x + 15, gy - 7, dark)
    }

    /// The wagon plus walkers from the party.
    func drawTeam(_ fb: Framebuffer, _ x: Int, _ gy: Int, moving: Bool) {
        let walkers = party.indices.filter { party[$0].alive }
        let step = moving ? (ctx.frame / 8) % 2 : 0
        if let lead = walkers.first {
            drawPerson(fb, x - 10, gy + 3, party[lead].look, step: step)
        }
        drawWagon(fb, x, gy, anim: Int(scroll), moving: moving)
        if walkers.count > 1 {
            drawPerson(fb, x + 58, gy + 1, party[walkers[1]].look, step: (step + 1) % 2)
        }
        if walkers.count > 2 {
            drawPerson(fb, x + 68, gy + 3, party[walkers[2]].look, step: step)
        }
    }

    // MARK: Scenery

    func groundColors(region reg: Int) -> (UInt32, UInt32) {
        var (g1, g2) = Self.groundColors[reg]
        if isAutumn && reg != 1 { g1 = mix(g1, C(0xC8A050), 0.45); g2 = mix(g2, C(0xA06A30), 0.4) }
        if snowCover { g1 = mix(g1, C(0xF0F4F8), 0.78); g2 = mix(g2, C(0xC8D0DA), 0.6) }
        return (g1, g2)
    }

    func drawPine(_ fb: Framebuffer, _ x: Int, _ gy: Int, _ h: Int, snow: Bool = false) {
        fb.fill(x - 1, gy - 3, 2, 3, C(0x5A3A2A))
        for r in 0..<max(1, h - 3) {
            let w = 1 + r / 3
            fb.fill(x - w, gy - h + r, w * 2, 1, r % 4 == 0 ? C(0x2E5A34) : C(0x3E7A44))
            if snow && r % 4 == 0 { fb.fill(x - w, gy - h + r, w, 1, C(0xF0F4F8)) }
        }
    }

    func drawProp(_ fb: Framebuffer, _ kind: Int, _ x: Int, _ gy: Int) {
        let autumn = isAutumn, snow = snowCover
        switch kind {
        case 0: // cottonwood
            fb.fill(x, gy - 10, 2, 10, C(0x6A4A30))
            if dateParts.m >= 10 || dateParts.m <= 1 {
                fb.line(x + 1, gy - 9, x - 4, gy - 15, C(0x6A4A30)); fb.line(x + 1, gy - 9, x + 6, gy - 16, C(0x6A4A30))
            } else {
                let leaf = autumn ? C(0xD89A30) : C(0x4E9A44)
                fb.circle(x + 1, gy - 14, 6, dim(leaf, 0.8)); fb.circle(x - 1, gy - 15, 4, leaf); fb.circle(x + 4, gy - 13, 3, leaf)
            }
        case 1: // bush
            let c = autumn ? C(0xB07A38) : C(0x3E7A44)
            fb.circle(x, gy - 3, 3, c); fb.circle(x + 3, gy - 2, 2, c)
        case 2: // cactus
            fb.fill(x, gy - 11, 3, 11, C(0x4E8A44)); fb.fill(x - 3, gy - 7, 3, 2, C(0x4E8A44)); fb.fill(x - 3, gy - 9, 1, 3, C(0x4E8A44))
            fb.fill(x + 3, gy - 6, 2, 2, C(0x4E8A44)); fb.fill(x + 4, gy - 8, 1, 3, C(0x4E8A44)); fb.fill(x + 1, gy - 11, 1, 11, C(0x6AAA5A))
        case 3: // sage
            fb.fill(x - 3, gy - 3, 7, 3, C(0x8A9A78)); fb.fill(x - 1, gy - 5, 4, 2, C(0x9AAA88))
        case 4: // rock
            fb.fill(x - 4, gy - 4, 9, 4, C(0x8A8278)); fb.fill(x - 2, gy - 6, 5, 2, C(0xA09888)); fb.fill(x - 4, gy - 1, 9, 1, C(0x5A5248))
        case 5: // juniper
            fb.fill(x, gy - 3, 2, 3, C(0x5A3A2A)); fb.circle(x + 1, gy - 7, 4, C(0x3A6A40)); fb.circle(x, gy - 9, 2, C(0x4A7A50))
        default: // pine
            drawPine(fb, x, gy, 18 + (x & 3) * 2, snow: snow)
        }
    }

    func drawFeature(_ fb: Framebuffer, _ kind: Kind, _ cx: Int, _ gy: Int, _ s: Int) {
        switch kind {
        case .fort:
            let w = 56 * s, h = 14 * s, x0 = cx - w / 2
            fb.fill(x0, gy - h, w, h, C(0x8A5A34))
            for k in stride(from: 0, to: w, by: 3 * s) {
                fb.fill(x0 + k, gy - h, 1, h, C(0x5E3A20))
                fb.fill(x0 + k + s, gy - h - s, s, s, C(0x8A5A34))
            }
            for tx in [x0 - 4 * s, x0 + w - 6 * s] {
                fb.fill(tx, gy - h - 8 * s, 10 * s, h + 8 * s, C(0x7A4A28))
                fb.fill(tx - s, gy - h - 10 * s, 12 * s, 2 * s, C(0x4A2E1A))
                fb.fill(tx + 3 * s, gy - h - 5 * s, 3 * s, 2 * s, C(0x2A1A12))
            }
            fb.fill(cx - 6 * s, gy - 9 * s, 12 * s, 9 * s, C(0x3A2418))
            fb.fill(cx, gy - h - 16 * s, s, 16 * s, C(0x3A2418))
            let wave = (ctx.frame / 12) % 2
            fb.fill(cx + s, gy - h - 16 * s + wave, 8 * s, 5 * s, C(0xC83A3A))
            fb.fill(cx + s, gy - h - 16 * s + wave, 3 * s, 3 * s, C(0x2C5AA0))
        case .rock:
            fb.fill(cx - 24 * s, gy - 8 * s, 48 * s, 8 * s, C(0xB8693E))
            fb.fill(cx - 15 * s, gy - 28 * s, 30 * s, 20 * s, C(0xC97B4A))
            fb.fill(cx - 7 * s, gy - 44 * s, 14 * s, 16 * s, C(0xD98C58))
            fb.fill(cx - 4 * s, gy - 48 * s, 8 * s, 4 * s, C(0xD98C58))
            fb.fill(cx + 7 * s, gy - 28 * s, 8 * s, 20 * s, C(0x9A5432))
            fb.fill(cx + 3 * s, gy - 44 * s, 4 * s, 16 * s, C(0xB8693E))
            for k in 0..<4 { fb.fill(cx - 14 * s, gy - (12 + k * 5) * s, 22 * s, 1, C(0xA85E38)) }
        case .springs:
            for dy in -4 * s...4 * s {
                let f = Double(dy) / Double(4 * s)
                let span = Int(26.0 * Double(s) * (1 - f * f).squareRoot())
                fb.fill(cx - span, gy - 4 * s + dy, span * 2, 1, C(0x5FB8C8))
            }
            fb.fill(cx - 10 * s, gy - 6 * s, 14 * s, 1, C(0xBDE8F0))
            for k in 0..<5 {
                let x = cx - 20 * s + k * 10 * s
                let yy = gy - 10 * s - (ctx.frame / 3 + k * 7) % (12 * s)
                fb.set(x + Int(sin(Double(yy) * 0.3) * 2), yy, C(0xF0F4F8))
                fb.set(x + 1 + Int(sin(Double(yy) * 0.3) * 2), yy - 1, C(0xF0F4F8))
            }
            for k in 0..<6 { fb.fill(cx + 26 * s + k * 2 * s, gy - (6 + k % 3 * 2) * s, 1, (6 + k % 3 * 2) * s, C(0x3E6B2E)) }
        case .basin:
            for k in 0..<10 {
                let x = cx - 40 * s + k * 9 * s
                fb.line(x, gy - 2 * s, x + 5 * s, gy - 4 * s, C(0x8A6A3A))
                fb.line(x + 5 * s, gy - 4 * s, x + 8 * s, gy - s, C(0x8A6A3A))
            }
            let tx = cx + 10 * s
            fb.fill(tx, gy - 24 * s, 2 * s, 24 * s, C(0x6A5038))
            fb.line(tx, gy - 16 * s, tx - 8 * s, gy - 24 * s, C(0x6A5038))
            fb.line(tx + 1, gy - 12 * s, tx + 9 * s, gy - 20 * s, C(0x6A5038))
            fb.line(tx - 5 * s, gy - 21 * s, tx - 7 * s, gy - 27 * s, C(0x6A5038))
            fb.fill(cx - 24 * s, gy - 12 * s, 3 * s, 12 * s, C(0x5E8A4E))
            fb.fill(cx - 28 * s, gy - 9 * s, 3 * s, 2 * s, C(0x5E8A4E)); fb.fill(cx - 28 * s, gy - 12 * s, s, 4 * s, C(0x5E8A4E))
        case .pass:
            for dx in -50 * s...50 * s {
                let h1 = max(0, 46 * s - abs(dx + 18 * s) * 4 / 3)
                let h2 = max(0, 38 * s - abs(dx - 22 * s) * 4 / 3)
                let h = max(h1, h2)
                if h > 0 {
                    fb.fill(cx + dx, gy - h, 1, h, C(0x6E6A78))
                    let snow = h - (h1 > h2 ? 30 * s : 24 * s)
                    if snow > 0 { fb.fill(cx + dx, gy - h, 1, snow, C(0xF4F6FA)) }
                }
            }
            fb.fill(cx + 34 * s, gy - 12 * s, s, 12 * s, C(0x6A4A30))
            fb.fill(cx + 28 * s, gy - 13 * s, 12 * s, 4 * s, C(0x9A7048))
        case .valley:
            for k in 0..<5 { drawPine(fb, cx - 46 * s + k * 9 * s, gy - (k % 2) * 3, (14 + (k % 3) * 4) * s) }
            fb.fill(cx + 4 * s, gy - 12 * s, 22 * s, 12 * s, C(0x8A5A34))
            for k in 0..<6 { fb.fill(cx + 4 * s, gy - 12 * s + k * 2 * s, 22 * s, 1, C(0x6A4226)) }
            for r in 0..<(8 * s) { fb.fill(cx + 2 * s + r, gy - 20 * s + r, 26 * s - r * 2, 1, C(0x5A3A2A)) }
            fb.fill(cx + 13 * s, gy - 7 * s, 4 * s, 7 * s, C(0x3A2418))
            fb.fill(cx + 7 * s, gy - 9 * s, 3 * s, 3 * s, C(0xFEE761))
            fb.fill(cx + 20 * s, gy - 22 * s, 3 * s, 6 * s, C(0x6A6A6A))
            let sm = (ctx.frame / 10) % 3
            fb.fill(cx + 21 * s + sm, gy - 26 * s, 2 * s, 2 * s, C(0xD8D8D8))
            for k in 0..<8 { fb.fill(cx + 30 * s + k * 5 * s, gy - 6 * s, s, 6 * s, C(0x9A7048)) }
            fb.fill(cx + 30 * s, gy - 5 * s, 38 * s, s, C(0x9A7048))
        case .town:
            for (k, hgt) in [16, 22, 14].enumerated() {
                let x = cx - 30 * s + k * 20 * s
                fb.fill(x, gy - hgt * s, 18 * s, hgt * s, k == 1 ? C(0xA87850) : C(0x8A5A34))
                fb.fill(x - s, gy - hgt * s - s, 20 * s, s, C(0x5A3A22))
                fb.fill(x + 3 * s, gy - hgt * s + 4 * s, 4 * s, 4 * s, C(0x3A2418))
                fb.fill(x + 11 * s, gy - 8 * s, 4 * s, 8 * s, C(0x3A2418))
            }
        case .toll:
            for k in 0..<6 { drawPine(fb, cx - 40 * s + k * 14 * s, gy, (16 + (k % 3) * 5) * s) }
            fb.fill(cx - 8 * s, gy - 14 * s, 14 * s, 14 * s, C(0x7A4A28))
            for r in 0..<(5 * s) { fb.fill(cx - 10 * s + r, gy - 19 * s + r, 18 * s - r * 2, 1, C(0x4A2E1A)) }
            fb.fill(cx - 4 * s, gy - 10 * s, 4 * s, 4 * s, C(0xFEE761))
            fb.fill(cx + 8 * s, gy - 10 * s, s, 10 * s, C(0x3A2418))
            let bar = (ctx.frame / 90) % 2 == 0
            if bar { fb.fill(cx + 8 * s, gy - 10 * s, 28 * s, 2 * s, C(0xC8C0A8)); for k in 0..<4 { fb.fill(cx + 12 * s + k * 7 * s, gy - 10 * s, 3 * s, 2 * s, C(0xA0302A)) } }
            else { fb.line(cx + 8 * s, gy - 10 * s, cx + 20 * s, gy - 34 * s, C(0xC8C0A8)) }
        case .river:
            break
        }
    }

    func drawGraveMarker(_ fb: Framebuffer, _ x: Int, _ gy: Int) {
        fb.fill(x, gy - 9, 1, 9, C(0x6A4A30))
        fb.fill(x - 3, gy - 7, 7, 1, C(0x6A4A30))
        fb.fill(x - 4, gy, 9, 2, C(0x7A5A3A))
        fb.fill(x - 3, gy - 1, 7, 1, C(0x8A6A48))
    }

    /// The main side-on travel scene (148 px tall). `big` shows that landmark up close.
    func drawScene(_ fb: Framebuffer, big: Int?) {
        let H = 148, horizon = 100
        let snowy = precip > 0 && temp < 33
        let skyTop: UInt32 = precip == 0 ? C(0x3F8FD8) : snowy ? C(0x8A94A6) : C(0x5D6B80)
        let skyBot: UInt32 = precip == 0 ? C(0xBFE6F2) : snowy ? C(0xDCE2EA) : C(0xA9B3BF)
        fb.gradient(0, 0, 320, horizon, skyTop, skyBot)
        if precip == 0 { fb.circle(262, 24, 9, C(0xFFF3B0)); fb.circle(262, 24, 7, C(0xFFFBE0)) }
        for k in 0..<4 {
            let cx = (k * 97 + Int(scroll * 0.06) + 40) % 380 - 30
            let cy = 14 + (k * 17) % 30
            let cc = precip == 0 ? C(0xF4FAFF) : C(0xC5CCD6)
            fb.fill(cx, cy, 26, 5, cc); fb.fill(cx + 5, cy - 3, 14, 4, cc)
        }
        if precip == 0 {
            for k in 0..<3 {
                let bx = (ctx.frame / 2 + k * 150) % 480 - 80
                let by = 34 + k * 8 + Int(sin(Double(ctx.frame + k * 30) * 0.08) * 2)
                let wing = (ctx.frame / 8 + k) % 2
                let bc = C(0x3A3A48)
                fb.set(bx, by, bc); fb.set(bx - 1, by - wing, bc); fb.set(bx + 1, by - wing, bc)
                fb.set(bx - 2, by - 1 + wing, bc); fb.set(bx + 2, by - 1 + wing, bc)
            }
        }
        let reg = big.map { Self.regionOf[$0] } ?? region
        let prog = Double(vMiles) / Double(max(1, totalMiles))
        let amp = 10.0 + prog * 46.0
        let mcol = mix(C(0x7C8DB5), skyBot, 0.25)
        for x in 0..<320 {
            let wx = Double(x) - scroll * 0.05
            let hgt = amp * (0.55 + 0.3 * sin(wx * 0.029) + 0.15 * sin(wx * 0.087 + 1.7))
            let h = Int(hgt)
            fb.fill(x, horizon - h, 1, h, mcol)
            if (prog > 0.55 || snowCover) && hgt > amp * 0.78 { fb.fill(x, horizon - h, 1, Int(hgt - amp * 0.78) + 1, C(0xF2F6FA)) }
        }
        let (g1, g2) = groundColors(region: reg)
        for x in 0..<320 {
            let wx = Double(x) - scroll * 0.25
            let h = Int(6 + 4 * sin(wx * 0.045) + 3 * sin(wx * 0.11 + 0.5))
            fb.fill(x, horizon - h, 1, h, g2)
        }
        fb.fill(0, horizon, 320, H - horizon, g1)

        // Midground props.
        let props: [[Int]] = [[0, 1, 1, 4], [2, 3, 3, 4], [5, 3, 4, 5], [6, 6, 4, 5], [6, 0, 1, 6]]
        for k in 0..<9 {
            let x = (k * 83 + Int(scroll * 0.6)) % 747 - 60
            let kind = props[reg][(k * 7 + 3) % 4]
            drawProp(fb, kind, x, horizon + 8 + (k * 5) % 10)
        }

        // Landmarks just ahead or just behind.
        if big == nil {
            let vm = vMiles
            for pp in max(1, pathPos - 1)...min(pathPos, path.count - 1) {
                let lm = Self.landmarks[path[pp]]
                let dist = Double(cumMiles[pp]) - vm
                guard dist < 60 && dist > -100 else { continue }
                let lx = 100 - Int(dist * 2.2)
                if lm.kind == .river {
                    for y in horizon..<H {
                        let xx = lx + (y - horizon) / 3
                        fb.fill(xx - 12, y, 24, 1, C(0x3B7BC0))
                        if (y + ctx.frame / 4) % 6 == 0 { fb.fill(xx - 6, y, 5, 1, C(0x8CC4EE)) }
                    }
                } else if lm.kind != .valley {
                    drawFeature(fb, lm.kind, lx, horizon + 2, 1)
                }
            }
        }

        var wagonX = 140, wagonY = 133
        let riverBig = big.map { Self.landmarks[$0].kind == .river } ?? false
        if let b = big {
            let kind = Self.landmarks[b].kind
            if kind == .river {
                fb.fill(0, 104, 320, 24, C(0x3B7BC0))
                for k in 0..<30 {
                    let x = (k * 43 + ctx.frame / 2) % 330 - 5
                    fb.fill(x, 106 + (k * 7) % 20, 7, 1, C(0x8CC4EE))
                }
                fb.fill(0, 102, 320, 2, g2)
                fb.fill(0, 128, 320, 3, C(0xC8B48A))
                wagonX = 196; wagonY = 144
            } else {
                drawFeature(fb, kind, 96, 124, 2)
                wagonX = 204
            }
        }
        fb.fill(0, riverBig ? 138 : 126, 320, riverBig ? 8 : 9, mix(g1, C(0x8A6A44), 0.6))
        for k in 0..<34 {
            let x = (k * 37 + Int(scroll)) % 340 - 10
            let y = 103 + (k * 13) % 44
            if y >= 124 && y <= 136 { continue }
            if riverBig && y < 131 { continue }
            fb.fill(x, y, 3, 1, g2); fb.set(x + 1, y - 1, g2)
        }
        // Graves by the trail.
        if big == nil {
            let vm = vMiles
            for g in graves {
                let gx = 100 - Int((Double(g.mile) - vm) * 2.2)
                if gx > -10 && gx < 330 { drawGraveMarker(fb, gx, 124) }
            }
        }
        // People at a landmark.
        if let b = big, !riverBig {
            for (i, npc) in Self.npcs[b].prefix(2).enumerated() {
                drawPerson(fb, 150 + i * 14, 134, npc.look, step: 0, left: false)
            }
        } else if let b = big, let npc = Self.npcs[b].first {
            drawPerson(fb, 160, 144, npc.look, step: 0, left: false)
        }
        drawTeam(fb, wagonX, wagonY, moving: mode == .travel)
        drawWeather(fb, H: H)
    }

    func drawWeather(_ fb: Framebuffer, H: Int) {
        guard precip > 0 else { return }
        let snowy = temp < 33
        let n = precip == 2 ? 90 : 45
        let f = ctx.frame
        for k in 0..<n {
            if snowy {
                let x = (k * 47 + f / 2 + Int(sin(Double(f + k * 20) * 0.05) * 3) + 400) % 320
                let y = (k * 29 + f) % H
                fb.set(x, y, C(0xFFFFFF))
            } else {
                let x = (k * 53 + f * 3) % 330 - 5
                let y = (k * 31 + f * 6) % H
                if y + 5 < H { fb.line(x, y, x - 2, y + 5, C(0xB4C8E0)) }
            }
        }
    }

    /// Night camp: stars, a campfire and the party gathered around it.
    func drawCampScene(_ fb: Framebuffer) {
        let H = 148, horizon = 100
        fb.gradient(0, 0, 320, horizon, C(0x0B0B22), C(0x2B2B58))
        for k in 0..<70 {
            let x = (k * 71 + k * k) % 320, y = (k * 37) % 92
            let tw = (ctx.frame / 10 + k) % 9 == 0
            fb.set(x, y, tw ? C(0x8B9BB4) : (k % 4 == 0 ? C(0xFFFFFF) : C(0xC0CBDC)))
        }
        fb.circle(60, 24, 8, C(0xF4F0D8)); fb.circle(64, 21, 7, C(0x0F0F2A))
        for x in 0..<320 {
            let d = Double(x)
            let h = Int(26 + 12 * sin(d * 0.03 + 1) + 7 * sin(d * 0.09))
            fb.fill(x, horizon - h, 1, h, C(0x1E1E38))
        }
        let (g1, _) = groundColors(region: region)
        fb.fill(0, horizon, 320, H - horizon, dim(g1, 0.3))
        drawWagon(fb, 200, 128, anim: 0, moving: false)
        let groundNight = dim(g1, 0.3)
        for y in horizon..<132 {
            for x in 190..<262 where fb.get(x, y) != groundNight { fb.blend(x, y, C(0x0B0B22), 0.5) }
        }
        // Fire glow.
        let fx = 130, fy = 132
        let flick = Double((ctx.frame / 3) % 5) * 0.02
        for r in stride(from: 40, to: 0, by: -4) {
            let a = 0.05 + flick * 0.3
            for dy in -r / 2...r / 2 {
                let span = Int(Double(r) * (1 - pow(Double(dy) / Double(r / 2 + 1), 2)).squareRoot())
                fb.fillBlend(fx - span, fy + dy - 4, span * 2, 1, C(0xF7A048), a)
            }
        }
        // Party around the fire.
        let seats = [(98, 136), (112, 142), (148, 142), (162, 136), (130, 145)]
        for (i, m) in party.enumerated() where m.alive {
            let s = seats[i % seats.count]
            drawPerson(fb, s.0, s.1, m.look, step: 0, left: s.0 > fx)
        }
        // Logs and flames.
        fb.fill(fx - 7, fy + 1, 14, 3, C(0x5A3A22)); fb.line(fx - 6, fy + 4, fx + 6, fy, C(0x6A4A30))
        for k in 0..<6 {
            let hgt = 6 + (ctx.frame / 2 + k * 5) % 7
            let x = fx - 5 + k * 2
            fb.fill(x, fy - hgt + 1, 2, hgt, k % 2 == 0 ? C(0xF77622) : C(0xFEE761))
        }
        fb.fill(fx - 2, fy - 3, 4, 3, C(0xFFF8D0))
        if (ctx.frame / 6) % 3 == 0 {
            particles.burst(Double(fx), Double(fy - 8), count: 1, colors: [C(0xFEE761), C(0xF77622)], speed: 0.6, life: 30)
        }
    }

    /// River crossing animation: the wagon fords or rides a ferry from the east bank to the west bank.
    func drawCrossingScene(_ fb: Framebuffer) {
        let H = 148
        fb.gradient(0, 0, 320, 80, C(0x3F8FD8), C(0xBFE6F2))
        for x in 0..<320 {
            let d = Double(x)
            let h = Int(18 + 8 * sin(d * 0.04) + 5 * sin(d * 0.1 + 2))
            fb.fill(x, 80 - h, 1, h, C(0x7C8DB5))
        }
        let (g1, g2) = groundColors(region: atLandmark.map { Self.regionOf[$0] } ?? 0)
        fb.fill(0, 80, 320, H - 80, g1)
        // River runs top to bottom between x 104 and 216.
        for y in 80..<H {
            let w = 44 + (y - 80) / 2
            fb.fill(160 - w, y, w * 2, 1, C(0x3B7BC0))
            fb.set(160 - w - 1, y, C(0xC8B48A)); fb.set(160 + w, y, C(0xC8B48A))
        }
        for k in 0..<36 {
            let y = 82 + (k * 13 + ctx.frame) % (H - 82)
            let w = 44 + (y - 80) / 2
            fb.fill(160 - w + (k * 29) % (w * 2), y, 5, 1, C(0x8CC4EE))
        }
        for k in 0..<10 { fb.fill((k * 31) % 90, 90 + (k * 11) % 50, 3, 1, g2); fb.fill(230 + (k * 23) % 90, 90 + (k * 17) % 50, 3, 1, g2) }

        let tt = Double(crossTimer) / 250.0
        let wx = 250 - Int(tt * 230)
        let gy = 128
        let wobble = crossBad && crossTimer > 90 && crossTimer < 170 ? Int(sin(Double(crossTimer) * 0.6) * 2) : 0
        let inWater = wx + 30 > 104 && wx + 10 < 216
        if crossKind == 1 {
            fb.line(100, 96, 220, 96, C(0x6A4A30))
            fb.fill(wx + 14, gy - 2, 48, 5, C(0x8A5A34))
            for k in 0..<6 { fb.fill(wx + 14 + k * 8, gy - 2, 1, 5, C(0x5E3A20)) }
            fb.line(wx + 38, gy - 2, wx + 38, 96, C(0x6A4A30))
            drawWagon(fb, wx + 6, gy - 1 + wobble, anim: 0, moving: false)
            if let ferryman = atLandmark.flatMap({ Self.npcs[$0].first }) {
                drawPerson(fb, wx + 58, gy - 1, ferryman.look, step: 0)
            }
        } else {
            let sink = inWater ? Int(min(10, riverDepth * 2.6)) : 0
            drawWagon(fb, wx, gy + sink / 3 + wobble, anim: crossTimer * 3, moving: true)
            if inWater {
                for y in (gy - sink)..<(gy + 3) {
                    let w = 44 + (y - 80) / 2
                    let x0 = max(160 - w, wx - 6), x1 = min(160 + w, wx + 60)
                    if x1 > x0 { fb.fillBlend(x0, y, x1 - x0, 1, C(0x3B7BC0), 0.8) }
                }
                if crossTimer % 6 == 0 {
                    particles.burst(Double(wx + Int.random(in: 0...50)), Double(gy - sink), count: 3,
                                    colors: [C(0xFFFFFF), C(0x8CC4EE)], speed: 1.2, life: 16, gravity: 0.08)
                }
            }
        }
        if crossBad && crossTimer > 110 && crossTimer < 200 {
            for k in 0..<4 {
                let y = Double(gy - 4 + k * 3) + Double(crossTimer - 110) * 0.25
                let x = 150 + k * 9 + Int(sin(Double(crossTimer + k * 20) * 0.1) * 4)
                if y < Double(H) { fb.fill(x, Int(y), 4, 3, k % 2 == 0 ? C(0xC8B890) : C(0x8A5A34)) }
            }
        }
    }

    // MARK: Event icons (32x32)

    func drawIcon(_ fb: Framebuffer, _ icon: Icon, _ x: Int, _ y: Int) {
        if case .none = icon { return }
        fb.fill(x - 2, y - 2, 36, 36, C(0x3A2418))
        fb.fill(x, y, 32, 32, C(0xE8D5A8))
        func p(_ px: Int, _ py: Int, _ w: Int, _ h: Int, _ c: UInt32) { fb.fill(x + px, y + py, w, h, c) }
        let f = ctx.frame
        switch icon {
        case .none: break
        case .face(let i):
            if party.indices.contains(i) {
                fb.gradient(x, y, 32, 32, C(0x8CB8D8), C(0xD8E8C0))
                drawFace(fb, x, y, party[i].look, scale: 2, mood: mood(party[i]))
            }
        case .look(let l):
            fb.gradient(x, y, 32, 32, C(0x8CB8D8), C(0xD8E8C0))
            drawFace(fb, x, y, l, scale: 2, mood: 0)
        case .wheel:
            fb.circle(x + 16, y + 16, 12, C(0x5A3A22), filled: false); fb.circle(x + 16, y + 16, 11, C(0x5A3A22), filled: false)
            for k in 0..<4 {
                let a = Double(k) * .pi / 4
                fb.line(x + 16 - Int(cos(a) * 10), y + 16 - Int(sin(a) * 10), x + 16 + Int(cos(a) * 10), y + 16 + Int(sin(a) * 10), C(0x8A6A48))
            }
            p(14, 14, 4, 4, C(0x3A2418)); p(24, 4, 4, 6, C(0xE8D5A8)); fb.line(x + 22, y + 4, x + 28, y + 11, C(0xA0302A))
        case .ox:
            p(9, 10, 14, 15, C(0x8A5A34)); p(11, 20, 10, 6, C(0xB88050))
            p(3, 8, 7, 3, C(0xEAD4AA)); p(22, 8, 7, 3, C(0xEAD4AA)); p(3, 5, 2, 3, C(0xEAD4AA)); p(27, 5, 2, 3, C(0xEAD4AA))
            p(12, 14, 2, 2, C(0x000000)); p(18, 14, 2, 2, C(0x000000)); p(13, 23, 2, 1, C(0x3A2418)); p(17, 23, 2, 1, C(0x3A2418))
        case .thief:
            p(10, 3, 12, 4, C(0x2A2A2A)); p(7, 7, 18, 1, C(0x2A2A2A)); p(11, 8, 10, 8, C(0xE0B088))
            p(10, 10, 12, 3, C(0x1A1A1A)); p(13, 11, 2, 1, C(0xFFFFFF)); p(18, 11, 2, 1, C(0xFFFFFF))
            p(9, 16, 14, 14, C(0x4A4A58)); p(21, 18, 9, 11, C(0xC8B890)); p(24, 17, 3, 2, C(0x8A6A48))
        case .snake:
            for k in 3..<26 { p(k, 18 + Int(sin(Double(k) * 0.5) * 5), 2, 3, C(0x5E8A3E)) }
            p(25, 12, 5, 4, C(0x5E8A3E)); p(27, 13, 1, 1, C(0x000000)); p(30, 14, 2, 1, C(0xC83A3A))
            for k in stride(from: 4, to: 24, by: 4) { p(k, 19 + Int(sin(Double(k) * 0.5) * 5), 1, 1, C(0xD8C070)) }
        case .food:
            p(8, 10, 16, 18, C(0xD8C8A0)); p(10, 8, 12, 3, C(0xC8B890)); p(12, 6, 8, 2, C(0x8A6A48))
            p(8, 18, 16, 2, C(0xA0302A)); p(12, 13, 8, 1, C(0xA89878))
        case .berries:
            fb.circle(x + 16, y + 18, 11, C(0x3E7A44)); fb.circle(x + 10, y + 14, 6, C(0x4E8A54))
            for k in 0..<9 { p(6 + (k * 7) % 20, 10 + (k * 5) % 16, 3, 3, C(0x6A2A8A)) }
        case .storm:
            fb.circle(x + 12, y + 10, 7, C(0x6A6A78)); fb.circle(x + 20, y + 9, 8, C(0x5A5A68)); p(5, 10, 23, 6, C(0x6A6A78))
            if (f / 12) % 3 != 0 { fb.line(x + 16, y + 16, x + 12, y + 23, C(0xFEE761)); fb.line(x + 12, y + 23, x + 18, y + 23, C(0xFEE761)); fb.line(x + 18, y + 23, x + 13, y + 30, C(0xFEE761)) }
            for k in 0..<5 { fb.line(x + 5 + k * 5, y + 19, x + 3 + k * 5, y + 25, C(0x5D8AC0)) }
        case .snow:
            fb.circle(x + 12, y + 10, 7, C(0xB8C0CC)); fb.circle(x + 20, y + 9, 8, C(0xC8D0DA)); p(5, 10, 23, 6, C(0xB8C0CC))
            for k in 0..<7 { let sy = 18 + (f / 4 + k * 5) % 13; p(4 + k * 4, sy, 2, 2, C(0xFFFFFF)); p(4 + k * 4, sy, 1, 1, C(0x8A94A6)) }
        case .grave:
            p(0, 26, 32, 6, C(0x6A9A50)); fb.circle(x + 16, y + 11, 8, C(0x9A9AA2)); p(8, 11, 17, 17, C(0x9A9AA2))
            p(15, 9, 2, 12, C(0x5A5A62)); p(11, 13, 10, 2, C(0x5A5A62)); p(5, 26, 4, 2, C(0xE8D070))
        case .river:
            p(0, 6, 32, 22, C(0x3B7BC0))
            for k in 0..<4 { for xx in 0..<32 { p(xx, 9 + k * 5 + Int(sin(Double(xx + f / 3) * 0.4) * 1.5), 1, 1, C(0x8CC4EE)) } }
        case .fire:
            p(6, 26, 20, 4, C(0x5A3A22))
            for k in 0..<5 {
                let h = 12 + (f / 3 + k * 7) % 9
                p(6 + k * 4, 26 - h, 4, h, k % 2 == 0 ? C(0xF77622) : C(0xFEE761))
            }
            p(13, 18, 6, 8, C(0xFFF8D0))
        case .gift:
            fb.text("~", x + 6, y + 5, C(0xC83A3A), scale: 3)
        case .water:
            p(8, 6, 16, 22, C(0x8A5A34)); p(8, 10, 16, 2, C(0x4A3A2A)); p(8, 22, 16, 2, C(0x4A3A2A)); p(10, 6, 12, 2, C(0x6A8A4A))
            for k in 0..<3 { let by = 4 - (f / 5 + k * 3) % 6; p(11 + k * 4, by, 2, 2, C(0x8AAA4A)) }
        case .fog:
            for k in 0..<6 { p((k * 7 + f / 6) % 10, 4 + k * 5, 26, 3, k % 2 == 0 ? C(0xB0B4BC) : C(0xC8CCD2)) }
        case .bison:
            p(6, 12, 20, 10, C(0x4A3020)); p(4, 9, 12, 8, C(0x5A3A26)); p(2, 13, 6, 7, C(0x3A2418))
            p(1, 11, 2, 2, C(0xEAD4AA)); p(7, 11, 2, 2, C(0xEAD4AA)); p(4, 15, 1, 1, C(0x000000))
            for k in [8, 12, 20, 24] { p(k, 22, 2, 6, C(0x3A2418)) }
            p(26, 13, 3, 1, C(0x3A2418))
        case .signpost:
            p(15, 6, 3, 24, C(0x6A4A30)); p(4, 7, 22, 6, C(0x9A7048)); p(26, 8, 3, 4, C(0x9A7048))
            p(8, 15, 20, 6, C(0x9A7048)); p(5, 16, 3, 4, C(0x9A7048)); p(0, 28, 32, 4, C(0x6A9A50))
            p(8, 9, 12, 1, C(0x5A3A22)); p(12, 17, 12, 1, C(0x5A3A22))
        case .medicine:
            p(11, 9, 10, 19, C(0x8CC4EE)); p(13, 5, 6, 4, C(0x8A6A48)); p(12, 12, 8, 13, C(0xF4F4F4))
            p(15, 14, 2, 9, C(0xC83A3A)); p(12, 17, 8, 2, C(0xC83A3A))
        case .spring:
            p(0, 20, 32, 12, C(0x6A9A50)); fb.circle(x + 16, y + 22, 9, C(0x5FB8C8)); p(7, 22, 18, 6, C(0x5FB8C8))
            if (f / 10) % 2 == 0 { p(10, 10, 2, 2, C(0xFFFFFF)); p(22, 6, 2, 2, C(0xFFFFFF)) } else { p(14, 4, 2, 2, C(0xFFFFFF)); p(25, 12, 2, 2, C(0xFFFFFF)) }
            drawPine(fb, x + 5, y + 22, 14)
        case .wagon:
            p(4, 20, 24, 5, C(0x7A4A28))
            for i in 0..<22 { let c = Double(i - 11) / 11.0; let h = Int(12 - c * c * 4); p(5 + i, 20 - h, 1, h, C(0xF2EAD8)) }
            fb.circle(x + 9, y + 26, 4, C(0x3A2418), filled: false); fb.circle(x + 23, y + 26, 4, C(0x3A2418), filled: false)
        case .money:
            fb.circle(x + 16, y + 16, 11, C(0xD8A830)); fb.circle(x + 16, y + 16, 9, C(0xF2C850))
            fb.text("$", x + 11, y + 10, C(0x9A7020), scale: 2)
        case .book:
            p(3, 8, 13, 18, C(0xF4ECD8)); p(16, 8, 13, 18, C(0xF4ECD8)); p(15, 7, 2, 20, C(0x7A4A28))
            for k in 0..<5 { p(5, 11 + k * 3, 9, 1, C(0xA89878)); p(18, 11 + k * 3, 9, 1, C(0xA89878)) }
        case .sun:
            fb.circle(x + 16, y + 16, 7, C(0xFEE761))
            for k in 0..<8 {
                let a = Double(k) * .pi / 4 + Double(f) * 0.01
                fb.line(x + 16 + Int(cos(a) * 9), y + 16 + Int(sin(a) * 9), x + 16 + Int(cos(a) * 13), y + 16 + Int(sin(a) * 13), C(0xF7A048))
            }
        }
        fb.rect(x - 1, y - 1, 34, 34, C(0xC9A877))
    }
}
