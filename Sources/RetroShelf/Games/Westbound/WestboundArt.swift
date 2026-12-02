import Foundation

/// Pixel art for Westbound: portraits, people, the wagon team, scenery, landmarks and event icons.
/// Callers pass logical (320x240) coordinates; detail is painted on the fine (640x480) grid.
extension Westbound {

    // MARK: Color helpers

    static func artGray(_ c: UInt32) -> UInt32 {
        let v = (Int((c >> 16) & 0xFF) * 3 + Int((c >> 8) & 0xFF) * 5 + Int(c & 0xFF) * 2) / 10
        return rgb(v * 3 / 4 + 22, v * 3 / 4 + 22, v * 3 / 4 + 30)
    }
    @inline(__always) static func artLight(_ c: UInt32, _ t: Double) -> UInt32 { mix(c, C(0xFFF8E8), t) }
    @inline(__always) static func artDark(_ c: UInt32, _ t: Double) -> UInt32 { mix(c, C(0x1E1020), t) }

    /// Fills a fine-pixel row span [x0, x1] inclusive.
    @inline(__always) func artSpan(_ fb: WCanvas, _ y: Int, _ x0: Int, _ x1: Int, _ c: UInt32) {
        if x1 >= x0 { fb.ffill(x0, y, x1 - x0 + 1, 1, c) }
    }

    /// A vertically banded, ordered-dithered gradient on the fine grid (16-bit style sky).
    func artBandGradient(_ fb: WCanvas, _ fx: Int, _ fy: Int, _ fw: Int, _ fh: Int, _ top: UInt32, _ bottom: UInt32, bands: Int = 7) {
        guard fh > 0, fw > 0 else { return }
        let img = fb.fb
        let th: [Double] = [0.125, 0.625, 0.875, 0.375]
        for r in 0..<fh {
            let y = fy + r
            if y < 0 || y >= img.height { continue }
            let t = Double(r) / Double(max(1, fh - 1)) * Double(bands)
            let lo = min(bands, Int(t)), frac = t - Double(lo)
            let cLo = mix(top, bottom, Double(lo) / Double(bands)), cHi = mix(top, bottom, Double(min(bands, lo + 1)) / Double(bands))
            let cEven = frac > th[(y & 1) * 2] ? cHi : cLo
            let cOdd = frac > th[(y & 1) * 2 + 1] ? cHi : cLo
            let x0 = max(0, fx), x1 = min(img.width, fx + fw)
            if x1 <= x0 { continue }
            let row = y * img.width
            var x = x0
            while x < x1 { img.pixels[row + x] = (x & 1) == 0 ? cEven : cOdd; x += 1 }
        }
    }

    // MARK: Portraits

    /// Draws a face 16*s logical (32*s fine) pixels square at logical (x, y).
    /// Mood: 0 happy, 1 neutral, 2 unwell, 3 sick, 4 dead.
    func drawFace(_ fb: WCanvas, _ x: Int, _ y: Int, _ look: Look, scale s: Int, mood: Int) {
        let ox = x * 2, oy = y * 2
        let dead = mood == 4
        @inline(__always) func tc(_ c: UInt32) -> UInt32 { dead ? Self.artGray(c) : c }
        func p(_ px: Int, _ py: Int, _ w: Int, _ h: Int, _ c: UInt32) {
            if w > 0 && h > 0 { fb.ffill(ox + px * s, oy + py * s, w * s, h * s, tc(c)) }
        }
        func row(_ r: Int, _ c0: Int, _ c1: Int, _ c: UInt32) { if c1 >= c0 { p(c0, r, c1 - c0 + 1, 1, c) } }

        var skin = Self.skinTones[look.skin % Self.skinTones.count]
        if mood == 3 { skin = mix(skin, C(0xA8C878), 0.38) }
        if mood == 2 { skin = mix(skin, C(0xB8A890), 0.18) }
        let skinD = Self.artDark(skin, 0.16), skinDD = Self.artDark(skin, 0.32), skinL = Self.artLight(skin, 0.22)
        let hair = Self.hairColors[look.hair % Self.hairColors.count]
        let hairD = Self.artDark(hair, 0.35), hairL = Self.artLight(hair, 0.28)
        let shirt = Self.shirtColors[look.shirt % Self.shirtColors.count]
        let shirtD = Self.artDark(shirt, 0.3), shirtL = Self.artLight(shirt, 0.22)
        let dark = C(0x24141A)
        // Head half-widths for rows 5...22 (head spans columns 16-w ... 15+w).
        let hw = [4, 6, 7, 7, 8, 8, 8, 8, 8, 8, 8, 8, 7, 7, 6, 5, 4, 3]
        func headSpan(_ r: Int) -> Int? { r >= 5 && r <= 22 ? hw[r - 5] : nil }

        // Bonnet back.
        if look.hat == 2 {
            let bc = mix(shirt, C(0xFFFFFF), 0.55)
            for r in 2...25 {
                let w = r < 5 ? [6, 8, 9][r - 2] : r > 22 ? [8, 7, 6][r - 23] : hw[r - 5] + 3
                row(r, 16 - w, 15 + w, bc)
                row(r, 15 + w - 1, 15 + w, Self.artDark(bc, 0.18))
            }
        }
        // Long hair behind the head.
        if look.style == 1 {
            for r in 4...26 {
                let w = r < 8 ? [6, 7, 8, 9][r - 4] : r > 22 ? 9 - (r - 22) : (headSpan(r) ?? 8) + 2
                row(r, 16 - w, 15 + w, hairD)
            }
        }
        // Shoulders and clothing.
        row(24, 10, 21, shirt); row(25, 7, 24, shirt); row(26, 5, 26, shirt)
        for r in 27...31 { row(r, 3, 28, shirt) }
        for r in 25...31 { row(r, 23, r > 26 ? 28 : 24 + (r - 25), shirtD) }
        p(4, 27, 2, 3, shirtL)
        p(9, 27, 1, 5, shirtD); p(22, 27, 1, 5, shirtD)
        if look.female {
            for c in stride(from: 11, through: 20, by: 1) { p(c, 24, 1, 1, (c & 1) == 0 ? C(0xF4EEE0) : C(0xD8D0C0)) }
            row(25, 12, 19, C(0xEDE6D6))
            p(15, 26, 2, 1, C(0xD8A830))
        } else {
            p(12, 24, 3, 2, C(0xE8E2D4)); p(17, 24, 3, 2, C(0xE8E2D4))
            p(15, 28, 1, 1, shirtD); p(15, 30, 1, 1, shirtD)
            if look.shirt % 2 == 0 { p(10, 26, 2, 6, C(0x5A3A22)); p(20, 26, 2, 6, C(0x5A3A22)) }
        }
        // Long hair locks over the shoulders.
        if look.style == 1 {
            for r in 18...28 {
                let t = r - 18
                row(r, 5 + t / 4, 8 + (t > 6 ? 1 : 0), hair)
                row(r, 23 - (t > 6 ? 1 : 0), 26 - t / 4, hair)
            }
            p(6, 19, 1, 6, hairL); p(25, 19, 1, 6, hairL)
        }
        // Neck.
        p(12, 20, 8, 5, skinD); row(21, 12, 19, skinDD)
        p(14, 24, 4, 1, skinD); p(15, 25, 2, 1, skinD)
        // Head.
        for r in 5...22 {
            let w = hw[r - 5]
            row(r, 16 - w, 15 + w, skin)
            row(r, 15 + w - (w > 5 ? 1 : 0), 15 + w, skinD)
        }
        row(22, 13, 18, skinD); row(21, 11, 20, skinD); row(21, 12, 19, skin)
        p(10, 7, 3, 2, skinL); p(9, 9, 2, 1, skinL)
        // Ears.
        if look.style != 1 && look.hat != 2 {
            p(6, 12, 2, 4, skin); p(6, 13, 1, 2, skinD)
            p(24, 12, 2, 4, skinD); p(25, 13, 1, 2, skinDD)
        }
        // Hair on top.
        switch look.style {
        case 1:
            row(4, 11, 20, hair); row(5, 9, 22, hair); row(6, 8, 23, hair); row(7, 7, 24, hair)
            row(8, 7, 11, hair); row(8, 20, 24, hair)
            for r in 9...19 { row(r, 7, 8, hair); row(r, 23, 24, hair) }
            p(15, 4, 1, 4, hairD); p(12, 5, 2, 1, hairL); p(18, 5, 2, 1, hairL); p(10, 6, 2, 1, hairL)
        case 2:
            row(5, 10, 21, hair); row(6, 8, 23, hair); row(7, 7, 24, hair); row(8, 7, 9, hair); row(8, 22, 24, hair)
            for r in 9...12 { row(r, 7, 7, hair); row(r, 24, 24, hair) }
            p(13, 1, 6, 4, hair); p(12, 2, 8, 2, hair); p(14, 1, 2, 1, hairL); p(13, 2, 1, 1, hairL)
            p(16, 3, 2, 1, hairD); p(11, 6, 3, 1, hairL); p(18, 7, 3, 1, hairD)
        case 3:
            for r in 9...14 { row(r, 7, 8, hair); row(r, 23, 24, hair) }
            p(7, 9, 1, 2, hairL); p(11, 6, 3, 1, skinL)
        default:
            row(3, 12, 19, hair); row(4, 9, 22, hair); row(5, 8, 23, hair); row(6, 7, 24, hair); row(7, 7, 24, hair)
            row(8, 7, 11, hair); row(8, 18, 24, hair)
            for r in 9...13 { row(r, 7, 8, hair); row(r, 23, 24, hair) }
            p(11, 4, 3, 1, hairL); p(10, 5, 2, 1, hairL); p(14, 6, 1, 1, hairD); p(17, 6, 1, 2, hairD); p(20, 5, 1, 2, hairD)
            p(16, 8, 1, 1, hairD)
        }

        // Eyes and brows.
        let brow = hairD
        let white = C(0xF6F2EA)
        if dead {
            for (ex, _) in [(10, 0), (19, 0)] {
                p(ex, 12, 1, 1, dark); p(ex + 1, 13, 1, 1, dark); p(ex + 2, 14, 1, 1, dark)
                p(ex + 2, 12, 1, 1, dark); p(ex, 14, 1, 1, dark)
            }
            row(11, 10, 12, brow); row(11, 19, 21, brow)
        } else {
            let half = mood >= 2
            for ex in [10, 19] {
                if half {
                    row(13, ex, ex + 2, skinDD)
                    row(14, ex, ex + 2, white); p(ex + 1, 14, 1, 1, dark)
                    row(15, ex, ex + 2, skinD)
                } else {
                    row(12, ex, ex + 2, skinDD)
                    row(13, ex, ex + 2, white); row(14, ex, ex + 2, white)
                    p(ex + 1, 13, 1, 2, dark)
                    if s >= 2 { fb.ffill(ox + (ex + 1) * s, oy + 13 * s, max(1, s / 2), max(1, s / 2), tc(C(0xFFFFFF))) }
                }
            }
            if mood >= 2 {
                p(10, 11, 2, 1, brow); p(12, 10, 1, 1, brow)
                p(19, 10, 1, 1, brow); p(20, 11, 2, 1, brow)
            } else if mood == 0 {
                p(10, 10, 1, 1, brow); p(11, 9, 2, 1, brow); p(19, 9, 2, 1, brow); p(21, 10, 1, 1, brow)
            } else {
                row(10, 10, 12, brow); row(10, 19, 21, brow)
            }
        }
        // Nose.
        p(16, 14, 1, 3, skinD); row(17, 14, 17, skinD); p(14, 17, 1, 1, skinDD); p(17, 17, 1, 1, skinDD); p(15, 15, 1, 2, skinL)
        // Cheeks.
        if !dead && (look.female || mood == 0) {
            let blush = mix(skin, C(0xE05A50), 0.3)
            p(9, 16, 2, 1, blush); p(21, 16, 2, 1, blush)
        }
        // Beard.
        if look.beard {
            for r in 17...23 {
                let w = (headSpan(r) ?? 3)
                if r == 17 { row(r, 16 - w, 10, hair); row(r, 21, 15 + w, hair); continue }
                row(r, 16 - w, 15 + w, hair)
            }
            row(23, 12, 19, hair); row(24, 13, 18, hairD)
            row(18, 12, 19, hair)
            p(10, 19, 1, 1, hairL); p(20, 20, 1, 1, hairL); p(14, 22, 1, 1, hairL); p(17, 21, 1, 1, hairD)
        }
        // Mouth.
        let mc = look.beard ? mix(hairD, C(0xB04A40), 0.5) : C(0x9A4038)
        switch mood {
        case 0:
            p(12, 18, 1, 1, mc); row(19, 13, 18, mc); p(19, 18, 1, 1, mc)
            if !look.beard { row(19, 14, 17, C(0xF4ECE0)) }
            row(20, 14, 17, mc)
        case 1:
            row(19, 13, 18, mc); if !look.beard { row(20, 14, 17, skinD) }
        case 4:
            row(19, 13, 18, C(0x3A3A44))
        default:
            row(19, 14, 17, mc); p(13, 20, 1, 1, mc); p(18, 20, 1, 1, mc)
        }
        // Hats.
        switch look.hat {
        case 1:
            let hc = C(0x6E4C30), hcD = Self.artDark(hc, 0.35), hcL = Self.artLight(hc, 0.25)
            row(0, 11, 20, hc); for r in 1...6 { row(r, 10, 21, hc) }
            p(15, 0, 2, 2, hcD); p(11, 1, 1, 4, hcL); p(20, 1, 1, 5, hcD)
            row(5, 10, 21, C(0x2A1A14)); row(6, 10, 21, hcD)
            row(7, 3, 28, hc); row(8, 2, 6, hc); row(8, 25, 29, hc)
            row(8, 7, 24, hcD); row(7, 4, 10, hcL)
            row(9, 8, 23, skinD)
        case 2:
            let bc = mix(shirt, C(0xFFFFFF), 0.55), bcD = Self.artDark(bc, 0.2)
            row(2, 10, 21, bc); for r in 3...7 { let w = hw[max(0, r - 5)] + 3; row(r, 16 - w, 15 + w, bc) }
            for r in 2...7 { for c in stride(from: 8 + (r & 1) * 2, through: 23, by: 4) { p(c, r, 1, 1, bcD) } }
            for c in stride(from: 7, through: 24, by: 2) { p(c, 8, 1, 1, C(0xFBF7EE)) }
            for c in stride(from: 8, through: 23, by: 2) { p(c, 8, 1, 1, bcD) }
            for k in 0..<4 { p(8 + k * 2, 21 + k, 2, 1, shirtD); p(22 - k * 2, 21 + k, 2, 1, shirtD) }
            p(14, 24, 4, 2, shirtD); p(15, 24, 2, 1, shirtL)
        case 3:
            let cc = Self.artDark(shirt, 0.35), ccD = Self.artDark(shirt, 0.55)
            row(3, 10, 21, cc); for r in 4...7 { row(r, 8, 23, cc) }
            row(8, 4, 19, ccD); row(9, 5, 17, Self.artDark(ccD, 0.3))
            p(15, 3, 2, 1, Self.artLight(cc, 0.3)); p(10, 4, 3, 1, Self.artLight(cc, 0.2))
            row(9, 18, 23, skinD)
        default: break
        }
        if mood == 3 { p(24, 7, 1, 2, C(0x9CD4F4)); p(24, 9, 2, 2, C(0x6CB4E4)); p(24, 9, 1, 1, C(0xFFFFFF)) }
    }

    /// A framed portrait: 16*s + 4 logical pixels square.
    func drawPortrait(_ fb: WCanvas, _ x: Int, _ y: Int, _ look: Look, mood: Int, scale s: Int = 3) {
        let size = 16 * s + 4
        let fx = x * 2, fy = y * 2, fs = size * 2
        fb.ffill(fx, fy, fs, fs, C(0x3A2418))
        fb.ffill(fx + 1, fy + 1, fs - 2, fs - 2, C(0x8A5A34))
        fb.ffill(fx + 1, fy + 1, fs - 2, 1, C(0xC9A877)); fb.ffill(fx + 1, fy + 1, 1, fs - 2, C(0xC9A877))
        fb.ffill(fx + 2, fy + fs - 2, fs - 3, 1, C(0x4A2E1A)); fb.ffill(fx + fs - 2, fy + 2, 1, fs - 3, C(0x4A2E1A))
        let top = mood == 4 ? C(0x5A5A68) : C(0x8CB8D8), bot = mood == 4 ? C(0x34343F) : C(0xE0E8C4)
        artBandGradient(fb, fx + 4, fy + 4, fs - 8, fs - 8, top, bot, bands: 5)
        fb.ffill(fx + 3, fy + 3, fs - 6, 1, C(0x2A1A12)); fb.ffill(fx + 3, fy + 3, 1, fs - 6, C(0x2A1A12))
        drawFace(fb, x + 2, y + 2, look, scale: s, mood: mood)
    }

    func memberPortrait(_ fb: WCanvas, _ x: Int, _ y: Int, _ i: Int, scale s: Int) {
        guard party.indices.contains(i) else { return }
        drawPortrait(fb, x, y, party[i].look, mood: mood(party[i]), scale: s)
    }

    /// A standing or walking figure about 7x16 logical pixels; feet at `gy`.
    func drawPerson(_ fb: WCanvas, _ x: Int, _ gy: Int, _ look: Look, step: Int, left: Bool = true) {
        let skin = Self.skinTones[look.skin % Self.skinTones.count]
        let hair = Self.hairColors[look.hair % Self.hairColors.count]
        let shirt = Self.shirtColors[look.shirt % Self.shirtColors.count]
        let shirtD = Self.artDark(shirt, 0.3), shirtL = Self.artLight(shirt, 0.2)
        let boot = C(0x2A1A12)
        let bx = x * 2, by = gy * 2          // fine: bx..bx+13, feet at by
        let fl = left ? 1 : -1
        let cx = bx + 7
        func fx(_ dx: Int) -> Int { left ? cx + dx : cx - dx - 1 }
        func f(_ dx: Int, _ dy: Int, _ w: Int, _ h: Int, _ c: UInt32) {
            // dx measured toward the facing direction is negative; mirror for facing right.
            let x0 = left ? cx + dx : cx - dx - w
            fb.ffill(x0, by + dy, w, h, c)
        }
        let st = step % 2
        // Legs / skirt.
        if look.female {
            let skirt = Self.artDark(shirt, 0.22), skirtD = Self.artDark(shirt, 0.42)
            for r in 0..<13 {
                let half = 4 + r / 3
                f(-half, -15 + r, half * 2, 1, skirt)
                f(half - 2, -15 + r, 2, 1, skirtD)
            }
            f(-8, -3, 16, 1, Self.artLight(skirt, 0.25))
            f(-4 + (st == 0 ? -2 : 1), -2, 3, 2, boot); f(1 + (st == 0 ? 1 : -2), -2, 3, 2, boot)
        } else {
            let pants = C(0x4A3A30), pantsD = C(0x34281E)
            let a = st == 0 ? -2 : 1, b = st == 0 ? 2 : -1
            f(-3 + a, -12, 3, 10, pants); f(-3 + a, -12, 1, 10, Self.artLight(pants, 0.15))
            f(1 + b, -12, 3, 10, pantsD)
            f(-4 + a, -2, 4, 2, boot); f(1 + b, -2, 4, 2, boot)
            f(-4, -13, 9, 1, C(0x2A1A12)); f(0, -13, 1, 1, C(0xC8A040))
        }
        // Torso.
        f(-4, -24, 9, 11, shirt)
        f(3, -24, 2, 11, shirtD)
        f(-4, -24, 1, 9, shirtL)
        f(-2, -24, 4, 2, Self.artLight(shirt, 0.45))
        // Arms (front arm swings with the stride).
        let swing = st == 0 ? -2 : 2
        f(-6 + swing / 2, -23, 2, 8, shirtD)
        f(-6 + swing, -15, 2, 2, skin)
        f(4 - swing / 2, -23, 2, 7, Self.artDark(shirt, 0.45))
        // Head.
        f(-1, -26, 3, 2, Self.artDark(skin, 0.2))
        f(-3, -33, 6, 7, skin)
        f(-2, -34, 4, 1, skin)
        f(2, -32, 1, 5, Self.artDark(skin, 0.15))
        f(-4, -30, 1, 2, skin)
        f(-2, -30, 1, 1, C(0x24141A))
        if look.beard { f(-3, -28, 5, 2, hair); f(-3, -29, 1, 1, hair) }
        // Hair and hats.
        switch look.hat {
        case 1:
            let hc = C(0x6E4C30)
            f(-6, -34, 12, 1, hc); f(-3, -38, 7, 4, hc); f(-3, -35, 7, 1, C(0x2A1A14)); f(-2, -38, 2, 1, Self.artLight(hc, 0.3))
            f(1, -33, 3, 3, hair)
        case 2:
            let bc = mix(shirt, C(0xFFFFFF), 0.55)
            f(-4, -36, 9, 3, bc); f(1, -34, 4, 7, bc); f(-5, -34, 2, 2, bc); f(2, -33, 2, 5, Self.artDark(bc, 0.15))
        case 3:
            let cc = Self.artDark(shirt, 0.4)
            f(-3, -36, 7, 3, cc); f(-6, -34, 5, 1, cc)
            f(1, -33, 3, 2, hair)
        default:
            f(-3, -35, 7, 2, hair); f(1, -33, 3, 3, hair)
            if look.style == 1 || look.female { f(1, -33, 3, 8, hair); f(3, -31, 1, 6, Self.artDark(hair, 0.3)) }
            if look.style == 2 { f(2, -37, 3, 3, hair) }
            f(-2, -35, 2, 1, Self.artLight(hair, 0.3))
        }
        _ = fl; _ = fx(0)
    }

    // MARK: Wagon team

    func drawWagon(_ fb: WCanvas, _ x: Int, _ gy: Int, anim: Int, moving: Bool) {
        let step = moving ? (anim / 6) % 4 : 0
        drawOx(fb, x + 3, gy - 1, step, C(0x6B4226))
        drawOx(fb, x, gy, (step + 2) % 4, C(0x8A5A34))
        let fx = x * 2, fy = gy * 2
        // Yoke and tongue.
        fb.ffill(fx + 2, fy - 22, 4, 2, C(0x5A3A22)); fb.ffill(fx + 2, fy - 24, 2, 6, C(0x4A2E1A))
        fb.fline(fx + 28, fy - 14, fx + 48, fy - 14, C(0x4A2E1A)); fb.fline(fx + 28, fy - 13, fx + 48, fy - 13, C(0x6A4A30))
        let wx = (x + 22) * 2
        // Bed: planks with grain and iron straps.
        let wood = C(0x7A4A28), woodL = C(0xA8703F), woodD = C(0x4A2E1A)
        fb.ffill(wx, fy - 24, 64, 12, wood)
        fb.ffill(wx, fy - 24, 64, 1, woodL)
        fb.ffill(wx, fy - 18, 64, 1, woodD)
        fb.ffill(wx, fy - 13, 64, 1, woodD)
        for k in 0..<9 { fb.ffill(wx + 3 + k * 7, fy - 21 + (k % 2) * 4, 4, 1, Self.artDark(wood, 0.2)) }
        for sx in [wx + 2, wx + 30, wx + 60] { fb.ffill(sx, fy - 24, 2, 12, C(0x3A3A40)); fb.fset(sx, fy - 22, C(0x8A8A92)) }
        fb.ffill(wx - 2, fy - 26, 68, 2, woodD)
        // Canvas bonnet with hoops and folds.
        let canvas = C(0xF2EAD8), canvasD = C(0xD4C8AE), canvasDD = C(0xB8AA8C)
        for i in 0..<60 {
            let c = Double(i - 30) / 30.0
            let hgt = Int(28 - c * c * 10)
            let top = fy - 26 - hgt
            let shade: UInt32
            switch (i + 2) % 14 { case 0, 1: shade = canvasD; case 2: shade = canvasDD; default: shade = canvas }
            fb.ffill(wx + 2 + i, top, 1, hgt, shade)
            fb.fset(wx + 2 + i, top, C(0xFFFCF4))
            fb.ffill(wx + 2 + i, fy - 30, 1, 4, canvasD)
            if i % 5 == 2 { fb.fset(wx + 2 + i, top + hgt / 2, canvasD) }
        }
        // Puckered front opening and drawstring.
        fb.ffill(wx + 2, fy - 44, 3, 16, C(0x3A2418)); fb.ffill(wx + 5, fy - 42, 2, 12, C(0x5A3A2A))
        fb.fline(wx + 2, fy - 44, wx + 6, fy - 47, canvasDD)
        // Water barrel and bucket.
        fb.ffill(wx + 54, fy - 23, 6, 8, C(0x8A5A34)); fb.ffill(wx + 54, fy - 21, 6, 1, C(0x3A3A40)); fb.ffill(wx + 54, fy - 17, 6, 1, C(0x3A3A40))
        fb.ffill(wx + 12, fy - 12, 5, 4, C(0x7A7A84)); fb.fline(wx + 12, fy - 12, wx + 14, fy - 15, C(0x5A5A64))
        drawWheel(fb, x + 22 + 6, gy - 4, 4, moving ? anim : 0)
        drawWheel(fb, x + 22 + 26, gy - 5, 5, moving ? anim : 0)
    }

    func drawWheel(_ fb: WCanvas, _ cx: Int, _ cy: Int, _ r: Int, _ anim: Int) {
        let fcx = cx * 2 + 1, fcy = cy * 2 + 1, fr = r * 2 + 1
        let a = -Double(anim) * 0.15
        let spoke = C(0x9A7048)
        for k in 0..<5 {
            let ang = a + Double(k) * .pi / 5
            let dx = Int((cos(ang) * Double(fr - 1)).rounded()), dy = Int((sin(ang) * Double(fr - 1)).rounded())
            fb.fline(fcx - dx, fcy - dy, fcx + dx, fcy + dy, spoke)
        }
        fb.fcircle(fcx, fcy, fr, C(0x2A1A12), filled: false)
        fb.fcircle(fcx, fcy, fr - 1, C(0x6A4A30), filled: false)
        fb.fcircle(fcx, fcy, 2, C(0x3A3A40))
        fb.fset(fcx - 1, fcy - 1, C(0x9A9AA4))
    }

    func drawOx(_ fb: WCanvas, _ x: Int, _ gy: Int, _ step: Int, _ color: UInt32) {
        let fx = x * 2, fy = gy * 2
        let d = Self.artDark(color, 0.35), dd = Self.artDark(color, 0.55), l = Self.artLight(color, 0.22)
        // Legs (behind body).
        for (k, lx) in [fx + 8, fx + 12, fx + 21, fx + 25].enumerated() {
            let lift = (step + k) % 2 == 0 ? 0 : 2
            let c = k % 2 == 0 ? d : dd
            fb.ffill(lx, fy - 9, 3, 9 - lift, c)
            fb.ffill(lx, fy - 1 - lift, 3, 1, C(0x2A1A12))
        }
        // Body: rounded barrel with hump and belly shading.
        for r in 0..<13 {
            let inset = r < 2 ? 2 - r : r > 10 ? r - 10 : 0
            fb.ffill(fx + 6 + inset, fy - 21 + r, 23 - inset * 2, 1, r > 8 ? d : color)
        }
        fb.ffill(fx + 8, fy - 23, 7, 2, color); fb.ffill(fx + 9, fy - 23, 4, 1, l)
        fb.ffill(fx + 8, fy - 20, 14, 1, l)
        fb.ffill(fx + 26, fy - 18, 2, 6, d)
        // Tail.
        fb.ffill(fx + 29, fy - 19, 1, 9, d); fb.ffill(fx + 28, fy - 11, 3, 3, dd)
        // Head with muzzle, eye, ear and horns.
        fb.ffill(fx + 1, fy - 25, 8, 9, color)
        fb.ffill(fx, fy - 20, 4, 4, Self.artLight(color, 0.35))
        fb.fset(fx + 1, fy - 18, C(0x2A1A12))
        fb.fset(fx + 3, fy - 23, C(0x101010)); fb.fset(fx + 3, fy - 24, l)
        fb.ffill(fx + 7, fy - 25, 3, 2, d)
        let horn = C(0xEAD8B0)
        fb.fset(fx + 2, fy - 26, horn); fb.fset(fx + 1, fy - 27, horn); fb.fset(fx + 1, fy - 28, Self.artDark(horn, 0.3))
        fb.fset(fx + 6, fy - 26, horn); fb.fset(fx + 7, fy - 27, horn); fb.fset(fx + 7, fy - 28, Self.artDark(horn, 0.3))
        fb.ffill(fx + 7, fy - 22, 3, 8, d)
    }

    /// The wagon plus walkers from the party.
    func drawTeam(_ fb: WCanvas, _ x: Int, _ gy: Int, moving: Bool) {
        let walkers = party.indices.filter { party[$0].alive }
        let step = moving ? (ctx.frame / 8) % 2 : 0
        // Ground shadow.
        fb.ffillBlend(x * 2 - 4, gy * 2 - 1, 120, 3, C(0x1E1020), 0.25)
        if let lead = walkers.first {
            drawPerson(fb, x - 10, gy + 3, party[lead].look, step: step)
        }
        drawWagon(fb, x, gy, anim: Int(scroll), moving: moving)
        if walkers.count > 1 { drawPerson(fb, x + 58, gy + 1, party[walkers[1]].look, step: (step + 1) % 2) }
        if walkers.count > 2 { drawPerson(fb, x + 68, gy + 3, party[walkers[2]].look, step: step) }
    }

    // MARK: Scenery

    func groundColors(region reg: Int) -> (UInt32, UInt32) {
        var (g1, g2) = Self.groundColors[reg]
        if isAutumn && reg != 1 { g1 = mix(g1, C(0xC8A050), 0.45); g2 = mix(g2, C(0xA06A30), 0.4) }
        if snowCover { g1 = mix(g1, C(0xF0F4F8), 0.78); g2 = mix(g2, C(0xC8D0DA), 0.6) }
        return (g1, g2)
    }

    /// Pine tree in logical coordinates; trunk base at (x, gy), height h.
    func drawPine(_ fb: WCanvas, _ x: Int, _ gy: Int, _ h: Int, snow: Bool = false) {
        let fx = x * 2, fy = gy * 2, fh = max(4, h * 2)
        let dark = C(0x24482C), mid = C(0x34643C), light = C(0x4E8452)
        fb.ffill(fx - 1, fy - 6, 3, 6, C(0x5A3A2A)); fb.fset(fx - 1, fy - 5, C(0x7A5038))
        let tiers = max(2, fh / 9)
        for t in 0..<tiers {
            let top = fy - fh + t * (fh - 6) / tiers
            let hgt = (fh - 6) / tiers + 4
            for r in 0..<hgt {
                let w = 1 + (r + t * 2) * 2 / 3
                let y = top + r
                fb.ffill(fx - w, y, w * 2 + 1, 1, mid)
                fb.ffill(fx + 1, y, w, 1, dark)
                if r % 3 == 0 { fb.fset(fx - w, y, light) }
                if snow && r < 2 { fb.ffill(fx - w, y, w + 1, 1, C(0xF2F6FA)) }
            }
            if snow { fb.ffill(fx - (hgt * 2 / 3), top + hgt - 1, hgt * 2 / 3, 1, C(0xE6ECF2)) }
        }
    }

    func drawProp(_ fb: WCanvas, _ kind: Int, _ x: Int, _ gy: Int) {
        let autumn = isAutumn, snow = snowCover
        let fx = x * 2, fy = gy * 2
        let m = dateParts.m
        switch kind {
        case 0: // cottonwood
            fb.ffill(fx, fy - 20, 4, 20, C(0x6A4A30)); fb.ffill(fx + 3, fy - 20, 1, 20, C(0x4A3020))
            fb.fline(fx + 2, fy - 16, fx - 5, fy - 24, C(0x6A4A30)); fb.fline(fx + 2, fy - 18, fx + 9, fy - 26, C(0x6A4A30))
            if m >= 10 || m <= 1 {
                fb.fline(fx - 5, fy - 24, fx - 8, fy - 30, C(0x6A4A30)); fb.fline(fx + 9, fy - 26, fx + 12, fy - 32, C(0x6A4A30))
                fb.fline(fx + 2, fy - 20, fx + 2, fy - 34, C(0x6A4A30))
            } else {
                let leaf = autumn ? C(0xD89A30) : C(0x4E9A44)
                let leafD = Self.artDark(leaf, 0.3), leafL = Self.artLight(leaf, 0.25)
                fb.fcircle(fx + 2, fy - 28, 12, leafD); fb.fcircle(fx - 3, fy - 31, 8, leaf); fb.fcircle(fx + 8, fy - 27, 7, leaf)
                fb.fcircle(fx + 1, fy - 34, 6, leaf)
                for k in 0..<8 { fb.ffill(fx - 7 + (k * 5) % 15, fy - 38 + (k * 7) % 12, 2, 1, leafL) }
            }
        case 1: // bush
            let c = autumn ? C(0xB07A38) : C(0x3E7A44)
            fb.fcircle(fx, fy - 5, 6, Self.artDark(c, 0.25)); fb.fcircle(fx + 5, fy - 4, 4, c); fb.fcircle(fx - 2, fy - 7, 4, c)
            fb.ffill(fx - 3, fy - 9, 3, 1, Self.artLight(c, 0.3))
        case 2: // saguaro-style cactus
            let g = C(0x4E8A44), gL = C(0x72AA5E), gD = C(0x34683A)
            fb.ffill(fx, fy - 22, 6, 22, g); fb.ffill(fx + 1, fy - 22, 1, 22, gL); fb.ffill(fx + 4, fy - 22, 2, 22, gD)
            fb.ffill(fx + 1, fy - 23, 4, 1, g)
            fb.ffill(fx - 6, fy - 14, 6, 3, g); fb.ffill(fx - 6, fy - 20, 3, 8, g); fb.fset(fx - 5, fy - 20, gL)
            fb.ffill(fx + 6, fy - 11, 5, 3, g); fb.ffill(fx + 8, fy - 17, 3, 8, gD)
            for k in 0..<5 { fb.fset(fx + 3, fy - 20 + k * 4, C(0xE8E0C0)) }
        case 3: // sagebrush
            for k in 0..<5 {
                let c = k % 2 == 0 ? C(0x8A9A78) : C(0x9CAC8A)
                fb.fcircle(fx - 4 + k * 2, fy - 3 - (k % 3), 3, c)
            }
            fb.ffill(fx - 4, fy - 8, 3, 1, C(0xBCCAA8))
        case 4: // rock
            fb.ffill(fx - 8, fy - 7, 17, 7, C(0x8A8278)); fb.ffill(fx - 5, fy - 11, 11, 4, C(0x9C9488))
            fb.ffill(fx - 4, fy - 11, 5, 1, C(0xBCB4A6)); fb.ffill(fx - 7, fy - 7, 4, 1, C(0xB0A898))
            fb.ffill(fx + 4, fy - 9, 5, 9, C(0x6A6258)); fb.ffill(fx - 8, fy - 1, 17, 1, C(0x4A4238))
            if snow { fb.ffill(fx - 5, fy - 12, 10, 2, C(0xF2F6FA)) }
        case 5: // juniper
            fb.ffill(fx, fy - 6, 3, 6, C(0x5A3A2A))
            fb.fcircle(fx + 1, fy - 13, 8, C(0x2E5A38)); fb.fcircle(fx - 1, fy - 17, 5, C(0x3E6E48)); fb.fcircle(fx + 4, fy - 12, 4, C(0x3E6E48))
            for k in 0..<5 { fb.fset(fx - 4 + k * 2, fy - 16 + (k % 2) * 4, C(0x8AA0C8)) }
            if snow { fb.ffill(fx - 4, fy - 21, 9, 2, C(0xF2F6FA)) }
        default:
            drawPine(fb, x, gy, 18 + (x & 3) * 2, snow: snow)
        }
    }

    func drawFeature(_ fb: WCanvas, _ kind: Kind, _ cx: Int, _ gy: Int, _ s: Int) {
        let fcx = cx * 2, fgy = gy * 2, k = s * 2   // k: fine pixels per design unit
        switch kind {
        case .fort:
            let w = 56 * k, h = 14 * k, x0 = fcx - w / 2
            let log = C(0x8A5A34), logD = C(0x5E3A20), logL = C(0xA8763F)
            fb.ffill(x0, fgy - h, w, h, log)
            for lx in stride(from: 0, to: w, by: 3 * k) {
                fb.ffill(x0 + lx, fgy - h, max(1, k / 2), h, logD)
                fb.ffill(x0 + lx + k / 2 + 1, fgy - h, 1, h, logL)
                // Pointed tops.
                for r in 0..<k { fb.ffill(x0 + lx + r / 2 + 1, fgy - h - k + r, max(1, 3 * k - r - 2), 1, log) }
                fb.fset(x0 + lx + k, fgy - h - k, logL)
            }
            fb.ffill(x0, fgy - h / 2, w, max(1, k / 2), logD)
            for tx in [x0 - 4 * k, x0 + w - 6 * k] {
                fb.ffill(tx, fgy - h - 8 * k, 10 * k, h + 8 * k, C(0x7A4A28))
                fb.ffill(tx + 10 * k - k, fgy - h - 8 * k, k, h + 8 * k, C(0x5A3418))
                for r in stride(from: 0, to: h + 8 * k, by: 2 * k) { fb.ffill(tx, fgy - h - 8 * k + r, 10 * k, 1, C(0x5E3A20)) }
                for r in 0..<(3 * k) { fb.ffill(tx - k + r / 2, fgy - h - 11 * k + r, 12 * k - r, 1, r % 2 == 0 ? C(0x4A2E1A) : C(0x5A3A22)) }
                fb.ffill(tx + 3 * k, fgy - h - 5 * k, 3 * k, 2 * k, C(0x1A0E0A))
            }
            fb.ffill(fcx - 6 * k, fgy - 9 * k, 12 * k, 9 * k, C(0x3A2418))
            fb.ffill(fcx - 6 * k, fgy - 9 * k, 12 * k, 1, C(0x2A1A12))
            for g in stride(from: fcx - 6 * k + k, to: fcx + 6 * k, by: 2 * k) { fb.ffill(g, fgy - 9 * k, 1, 9 * k, C(0x4A2E1A)) }
            fb.ffill(fcx - 1, fgy - 9 * k, 2, 9 * k, C(0x1A0E0A))
            fb.ffill(fcx, fgy - h - 16 * k, max(1, k / 2), 16 * k, C(0x3A2418))
            let wave = (ctx.frame / 10) % 4
            for r in 0..<(5 * k) {
                let off = Int(sin(Double(r + wave * 2) * 0.6) * Double(k) * 0.5)
                fb.ffill(fcx + k / 2 + 1, fgy - h - 16 * k + r + off, 8 * k, 1, r % (2 * k) < k ? C(0xC83A3A) : C(0xF0EAE0))
            }
            fb.ffill(fcx + k / 2 + 1, fgy - h - 16 * k + Int(sin(Double(wave * 2) * 0.6) * Double(k) * 0.5), 3 * k, 3 * k, C(0x2C5AA0))
        case .rock:
            let base = C(0xC97B4A), sh = C(0x9A5432), hi = C(0xE8A070), mid = C(0xB8693E)
            fb.ffill(fcx - 24 * k, fgy - 8 * k, 48 * k, 8 * k, mid)
            fb.ffill(fcx - 15 * k, fgy - 28 * k, 30 * k, 20 * k, base)
            fb.ffill(fcx - 7 * k, fgy - 44 * k, 14 * k, 16 * k, C(0xD98C58))
            fb.ffill(fcx - 4 * k, fgy - 48 * k, 8 * k, 4 * k, C(0xD98C58))
            fb.ffill(fcx + 7 * k, fgy - 28 * k, 8 * k, 20 * k, sh)
            fb.ffill(fcx + 3 * k, fgy - 48 * k, 4 * k, 20 * k, mid)
            fb.ffill(fcx - 15 * k, fgy - 28 * k, 3 * k, 20 * k, hi)
            fb.ffill(fcx - 7 * k, fgy - 44 * k, 2 * k, 16 * k, hi)
            for r in stride(from: 3 * k, to: 48 * k, by: 5 * k) {
                let w = r < 20 * k ? 14 * k : r < 40 * k ? 30 * k : 48 * k
                fb.ffill(fcx - w / 2, fgy - 48 * k + r, w, max(1, k / 2), C(0xA85E38))
            }
            for i in 0..<6 { fb.ffill(fcx - 20 * k + i * 7 * k, fgy - 4 * k + (i % 2) * k, 3 * k, k, C(0x8A4A2A)) }
            fb.ffill(fcx - 24 * k, fgy - 8 * k, 48 * k, 1, hi)
        case .springs:
            for dy in -4 * k...4 * k {
                let f = Double(dy) / Double(4 * k)
                let span = Int(26.0 * Double(k) * (1 - f * f).squareRoot())
                fb.ffill(fcx - span, fgy - 4 * k + dy, span * 2, 1, dy < 0 ? C(0x6FC8D8) : C(0x4FA8BC))
            }
            for r in 0..<5 {
                let w = (6 + ((ctx.frame / 8 + r * 5) % 10)) * k
                fb.ffill(fcx - 16 * k + (r * 9 * k) % (30 * k), fgy - 6 * k + (r % 3) * 2 * k, w, 1, C(0xA6DCEA))
            }
            // Mineral crust around the rim.
            for dx in stride(from: -26 * k, to: 26 * k, by: 3) { fb.fset(fcx + dx, fgy - 4 * k + Int(sqrt(max(0, 1 - pow(Double(dx) / Double(26 * k), 2))) * Double(4 * k)), C(0xE8E0C8)) }
            fb.ffill(fcx - 10 * k, fgy - 6 * k, 14 * k, 1, C(0xE6F8FC))
            for i in 0..<5 {
                let px = fcx - 20 * k + i * 10 * k
                for j in 0..<6 {
                    let yy = fgy - 8 * k - ((ctx.frame / 2 + i * 9 + j * 4) % (14 * k))
                    fb.fset(px + Int(sin(Double(yy) * 0.25) * 3), yy, C(0xF4F8FA))
                }
            }
            for i in 0..<8 {
                let rx = fcx + 26 * k + i * 2 * k, hgt = (6 + i % 3 * 2) * k
                fb.ffill(rx, fgy - hgt, max(1, k / 2), hgt, i % 2 == 0 ? C(0x3E6B2E) : C(0x5A8A3E))
                if i % 3 == 0 { fb.ffill(rx - 1, fgy - hgt, 2, k * 2, C(0x6A4A30)) }
            }
        case .basin:
            let crack = C(0x8A6A3A)
            for i in 0..<12 {
                let x = fcx - 44 * k + i * 8 * k
                fb.fline(x, fgy - 2 * k, x + 5 * k, fgy - 4 * k, crack)
                fb.fline(x + 5 * k, fgy - 4 * k, x + 8 * k, fgy - k, crack)
                fb.fline(x + 3 * k, fgy - 3 * k, x + 3 * k, fgy, crack)
            }
            let tx = fcx + 10 * k, wood = C(0x7A6048), woodD = C(0x5A4430)
            fb.ffill(tx, fgy - 24 * k, 2 * k, 24 * k, wood); fb.ffill(tx + k, fgy - 24 * k, k, 24 * k, woodD)
            fb.fline(tx, fgy - 16 * k, tx - 8 * k, fgy - 24 * k, wood); fb.fline(tx + 1, fgy - 16 * k, tx - 7 * k, fgy - 24 * k, wood)
            fb.fline(tx + 1, fgy - 12 * k, tx + 9 * k, fgy - 20 * k, wood); fb.fline(tx + 2, fgy - 12 * k, tx + 10 * k, fgy - 20 * k, woodD)
            fb.fline(tx - 5 * k, fgy - 21 * k, tx - 7 * k, fgy - 27 * k, wood)
            fb.fline(tx + 7 * k, fgy - 18 * k, tx + 11 * k, fgy - 22 * k, wood)
            // Skull.
            fb.ffill(fcx - 10 * k, fgy - 3 * k, 5 * k, 3 * k, C(0xEDE6D6)); fb.fset(fcx - 9 * k, fgy - 2 * k, C(0x3A2418))
            fb.fline(fcx - 11 * k, fgy - 3 * k, fcx - 13 * k, fgy - 5 * k, C(0xEDE6D6))
            drawProp(fb, 2, cx - 26 * s, gy)
        case .pass:
            let rock = C(0x6E6A78), rockL = C(0x8E8A98), rockD = C(0x4E4A58)
            for dx in -50 * k...50 * k {
                let h1 = max(0, 46 * k - abs(dx + 18 * k) * 4 / 3)
                let h2 = max(0, 38 * k - abs(dx - 22 * k) * 4 / 3)
                let h = max(h1, h2)
                guard h > 0 else { continue }
                let leftFace = h1 >= h2 ? dx < -18 * k : dx < 22 * k
                fb.ffill(fcx + dx, fgy - h, 1, h, leftFace ? rockL : rock)
                fb.ffill(fcx + dx, fgy - h / 4, 1, h / 4, leftFace ? rock : rockD)
                let snowLine = h - (h1 > h2 ? 30 * k : 24 * k) + Int(sin(Double(dx) * 0.4) * Double(k))
                if snowLine > 0 { fb.ffill(fcx + dx, fgy - h, 1, snowLine, leftFace ? C(0xF8FAFC) : C(0xD4DCE8)) }
            }
            for (pk, ph) in [(-18 * k, 46 * k), (22 * k, 38 * k)] {
                fb.fline(fcx + pk, fgy - ph + 4, fcx + pk - ph / 4, fgy - ph / 3, rockD)
                fb.fline(fcx + pk + 2, fgy - ph + 8, fcx + pk + ph / 5, fgy - ph / 4, rockD)
            }
            fb.ffill(fcx + 34 * k, fgy - 12 * k, k, 12 * k, C(0x6A4A30))
            fb.ffill(fcx + 28 * k, fgy - 13 * k, 12 * k, 4 * k, C(0x9A7048)); fb.ffill(fcx + 28 * k, fgy - 13 * k, 12 * k, 1, C(0xC09468))
            fb.ffill(fcx + 30 * k, fgy - 11 * k, 8 * k, 1, C(0x5A3A22))
        case .valley:
            for i in 0..<5 { drawPine(fb, cx - 46 * s + i * 9 * s, gy - (i % 2) * 3, (14 + (i % 3) * 4) * s) }
            let logC = C(0x8A5A34)
            fb.ffill(fcx + 4 * k, fgy - 12 * k, 22 * k, 12 * k, logC)
            for i in 0..<6 {
                fb.ffill(fcx + 4 * k, fgy - 12 * k + i * 2 * k, 22 * k, 1, C(0x5E3A20))
                fb.ffill(fcx + 4 * k, fgy - 12 * k + i * 2 * k + 1, 22 * k, 1, C(0xA8763F))
                fb.fcircle(fcx + 4 * k, fgy - 11 * k + i * 2 * k, k / 2 + 1, C(0xC09468))
            }
            for r in 0..<(8 * k) {
                fb.ffill(fcx + 2 * k + r / 2 * 1, fgy - 20 * k + r, 26 * k - r, 1, r % 3 == 0 ? C(0x4A2A1E) : C(0x5A3A2A))
            }
            fb.ffill(fcx + 13 * k, fgy - 7 * k, 4 * k, 7 * k, C(0x3A2418)); fb.fset(fcx + 16 * k, fgy - 4 * k, C(0xD8A830))
            fb.ffill(fcx + 7 * k, fgy - 9 * k, 3 * k, 3 * k, C(0xFEE761)); fb.ffill(fcx + 8 * k, fgy - 9 * k, max(1, k / 2), 3 * k, C(0x6A4A30))
            fb.ffill(fcx + 20 * k, fgy - 22 * k, 3 * k, 6 * k, C(0x7A7070)); fb.ffill(fcx + 20 * k, fgy - 22 * k, 3 * k, 1, C(0x9A9090))
            for i in 0..<4 {
                let t = (ctx.frame / 3 + i * 20) % 80
                fb.fcircle(fcx + 21 * k + t / 6 + i, fgy - 24 * k - t / 2, 2 + t / 20, C(0xE0E0E4))
            }
            for i in 0..<8 { fb.ffill(fcx + 30 * k + i * 5 * k, fgy - 6 * k, k, 6 * k, C(0x9A7048)); fb.fset(fcx + 30 * k + i * 5 * k, fgy - 6 * k, C(0xC09468)) }
            fb.ffill(fcx + 30 * k, fgy - 5 * k, 38 * k, max(1, k / 2), C(0x9A7048)); fb.ffill(fcx + 30 * k, fgy - 3 * k, 38 * k, max(1, k / 2), C(0x8A6038))
        case .town:
            for (i, hgt) in [16, 22, 14].enumerated() {
                let x = fcx - 30 * k + i * 20 * k
                let wall = i == 1 ? C(0xA87850) : C(0x8A5A34)
                fb.ffill(x, fgy - hgt * k, 18 * k, hgt * k, wall)
                for r in stride(from: 0, to: hgt * k, by: k + 1) { fb.ffill(x, fgy - hgt * k + r, 18 * k, 1, Self.artDark(wall, 0.15)) }
                fb.ffill(x - k, fgy - hgt * k - k, 20 * k, k, C(0x5A3A22))
                fb.ffill(x + 3 * k, fgy - hgt * k + 4 * k, 4 * k, 4 * k, C(0x2A1A12)); fb.ffill(x + 3 * k, fgy - hgt * k + 4 * k, 4 * k, 1, C(0xC9A877))
                fb.ffill(x + 4 * k + k / 2, fgy - hgt * k + 4 * k, 1, 4 * k, C(0xC9A877))
                fb.ffill(x + 11 * k, fgy - 8 * k, 4 * k, 8 * k, C(0x3A2418))
                fb.ffill(x + 2 * k, fgy - hgt * k + k, 14 * k, 2 * k, C(0xE8D5A8))
                fb.ffill(x + 4 * k, fgy - hgt * k + k + k / 2, 10 * k, 1, C(0x5A3A22))
            }
            fb.ffill(fcx - 32 * k, fgy - 2 * k, 62 * k, 2 * k, C(0x7A5A38))
        case .toll:
            for i in 0..<6 { drawPine(fb, cx - 40 * s + i * 14 * s, gy, (16 + (i % 3) * 5) * s) }
            fb.ffill(fcx - 8 * k, fgy - 14 * k, 14 * k, 14 * k, C(0x7A4A28))
            for r in stride(from: 0, to: 14 * k, by: 2 * k) { fb.ffill(fcx - 8 * k, fgy - 14 * k + r, 14 * k, 1, C(0x5E3A20)) }
            for r in 0..<(5 * k) { fb.ffill(fcx - 10 * k + r, fgy - 19 * k + r, 18 * k - r * 2, 1, r % 2 == 0 ? C(0x4A2E1A) : C(0x3A2418)) }
            fb.ffill(fcx - 4 * k, fgy - 10 * k, 4 * k, 4 * k, C(0xFEE761)); fb.ffill(fcx - 2 * k, fgy - 10 * k, 1, 4 * k, C(0x6A4A30))
            fb.ffill(fcx + 8 * k, fgy - 10 * k, k, 10 * k, C(0x3A2418))
            let bar = (ctx.frame / 90) % 2 == 0
            if bar {
                fb.ffill(fcx + 8 * k, fgy - 10 * k, 28 * k, 2 * k, C(0xE8E0C8))
                for i in 0..<4 { fb.ffill(fcx + 12 * k + i * 7 * k, fgy - 10 * k, 3 * k, 2 * k, C(0xA0302A)) }
            } else {
                for t in 0..<(2 * k) { fb.fline(fcx + 8 * k + t, fgy - 10 * k, fcx + 20 * k + t, fgy - 34 * k, C(0xE8E0C8)) }
            }
        case .river:
            break
        }
    }

    func drawGraveMarker(_ fb: WCanvas, _ x: Int, _ gy: Int) {
        let fx = x * 2, fy = gy * 2
        let wood = C(0x7A5A3A), woodD = C(0x5A3E28), woodL = C(0x9A7A58)
        fb.ffill(fx - 9, fy - 1, 19, 4, C(0x6A5038)); fb.ffill(fx - 7, fy - 3, 15, 2, C(0x8A6A48)); fb.ffill(fx - 5, fy - 3, 6, 1, C(0xA08060))
        fb.ffill(fx - 1, fy - 19, 3, 18, wood); fb.ffill(fx + 1, fy - 19, 1, 18, woodD); fb.fset(fx - 1, fy - 19, woodL)
        fb.ffill(fx - 7, fy - 15, 15, 3, wood); fb.ffill(fx - 7, fy - 13, 15, 1, woodD); fb.ffill(fx - 7, fy - 15, 15, 1, woodL)
        fb.fset(fx - 5, fy - 4, C(0xE8D070)); fb.fset(fx + 4, fy - 4, C(0xD878A0))
    }

    /// Draws a mountain range across the fine width with smooth, dithered slope shading and ragged snow.
    /// `phase` offsets the shape; `snowFrac` is the share of the peak height that stays bare (1 = no snow).
    func artMountains(_ fb: WCanvas, baseY: Int, amp: Double, shift: Double, phase: Double, color: UInt32, snowFrac: Double, haze: UInt32) {
        let lit = mix(color, C(0xF0F2FA), 0.3), lit2 = mix(color, C(0xF0F2FA), 0.14)
        let shade = Self.artDark(color, 0.12), shade2 = Self.artDark(color, 0.24)
        let levels = [shade2, shade, lit2, lit]
        let snowLit = C(0xF8FAFE), snowShade = C(0xC4CEE0)
        for x in 0..<640 {
            let wx = Double(x) - shift + phase
            let a1 = wx * 0.0145, a2 = wx * 0.0435 + 1.7 + phase * 0.01
            let smooth = 0.55 + 0.3 * sin(a1) + 0.15 * sin(a2)
            let detail = 0.022 * sin(wx * 0.19 + phase) + 0.01 * sin(wx * 0.53)
            let hgt = amp * (smooth + detail)
            guard hgt > 1 else { continue }
            let slope = 0.3 * 0.0145 * cos(a1) + 0.15 * 0.0435 * cos(a2)
            let t = min(1, max(0, 0.5 + slope * 55))
            let lvl = min(3, max(0, Int((t * 3).rounded())))
            let h = Int(hgt)
            let top = baseY - h
            fb.ffill(x, top, 1, h, levels[lvl])
            // A lighter ridge line along the crest, and a darker foot.
            fb.fset(x, top, lvl >= 2 ? Self.artLight(lit, 0.3) : lit2)
            fb.ffill(x, baseY - h / 5, 1, h / 5, lvl >= 2 ? lit2 : shade2)
            if snowFrac < 1 {
                let line = amp * snowFrac + sin(wx * 0.31) * 3 + sin(wx * 0.07) * 4
                if hgt > line { fb.ffill(x, top, 1, Int(hgt - line) + 1, t > 0.5 ? snowLit : snowShade) }
            }
        }
        fb.ffillBlend(0, baseY - 12, 640, 12, haze, 0.28)
    }

    /// The main side-on travel scene (148 logical px tall). `big` shows that landmark up close.
    func drawScene(_ fb: WCanvas, big: Int?) {
        let H = 148, horizon = 100
        let FH = H * 2, FHZ = horizon * 2
        let snowy = precip > 0 && temp < 33
        let skyTop: UInt32 = precip == 0 ? C(0x3A86D2) : snowy ? C(0x8A94A6) : C(0x5D6B80)
        let skyBot: UInt32 = precip == 0 ? C(0xC4EAF4) : snowy ? C(0xDCE2EA) : C(0xA9B3BF)
        artBandGradient(fb, 0, 0, 640, FHZ, skyTop, skyBot, bands: 8)
        if precip == 0 {
            fb.fcircle(525, 49, 30, mix(skyBot, C(0xFFF6C8), 0.35))
            fb.fcircle(525, 49, 24, mix(skyBot, C(0xFFF2B0), 0.6))
            fb.fcircle(525, 49, 18, C(0xFFF3B0)); fb.fcircle(523, 47, 14, C(0xFFFBE0))
        }
        // Clouds with shaded undersides.
        for k in 0..<5 {
            let cx = ((k * 194 + Int(scroll * 0.12) + 80) % 780) - 70
            let cy = 26 + (k * 37) % 64
            let lit = precip == 0 ? C(0xFBFDFF) : C(0xCCD2DC)
            let sh = precip == 0 ? C(0xD4E2EE) : C(0xA8B0BC)
            let w = 40 + (k % 3) * 14
            fb.fcircle(cx + w / 4, cy, 9 + k % 3 * 2, lit); fb.fcircle(cx + w / 2, cy - 5, 12 + k % 2 * 3, lit); fb.fcircle(cx + w * 3 / 4, cy, 9, lit)
            fb.ffill(cx + 4, cy, w - 4, 8, lit)
            fb.ffill(cx + 4, cy + 6, w - 4, 3, sh); fb.ffill(cx + 10, cy + 8, w - 16, 2, sh)
        }
        if precip == 0 {
            for k in 0..<3 {
                let bx = (ctx.frame + k * 300) % 960 - 160
                let by = 68 + k * 16 + Int(sin(Double(ctx.frame + k * 30) * 0.08) * 4)
                let wing = (ctx.frame / 8 + k) % 2
                let bc = C(0x3A3A48)
                fb.ffill(bx - 1, by, 3, 2, bc)
                fb.fline(bx - 1, by, bx - 5, by - 3 + wing * 4, bc); fb.fline(bx + 1, by, bx + 5, by - 3 + wing * 4, bc)
            }
        }
        let reg = big.map { Self.regionOf[$0] } ?? region
        let prog = Double(vMiles) / Double(max(1, totalMiles))
        let famp = (10.0 + prog * 46.0) * 2
        let mcol = mix(C(0x7C8DB5), skyBot, 0.25)
        let snowAll = prog > 0.55 || snowCover
        artMountains(fb, baseY: FHZ, amp: famp, shift: scroll * 0.1, phase: 0, color: mcol, snowFrac: snowAll ? 0.72 : (prog > 0.35 ? 0.9 : 1), haze: skyBot)
        if prog > 0.3 {
            let near = mix(C(0x5E7096), C(0x4E6A5A), 0.35)
            artMountains(fb, baseY: FHZ, amp: famp * 0.55, shift: scroll * 0.18, phase: 917, color: near, snowFrac: snowAll ? 0.86 : 1, haze: skyBot)
        }
        let (g1, g2) = groundColors(region: reg)
        let g2L = Self.artLight(g2, 0.18)
        for x in 0..<640 {
            let wx = Double(x) - scroll * 0.5
            let h = Int(12 + 8 * sin(wx * 0.0225) + 6 * sin(wx * 0.055 + 0.5))
            fb.ffill(x, FHZ - h, 1, h, g2)
            fb.fset(x, FHZ - h, g2L)
        }
        fb.ffill(0, FHZ, 640, FH - FHZ, g1)
        // Ground texture: tufts and pebbles that get larger toward the viewer.
        let gD = Self.artDark(g1, 0.14), gL = Self.artLight(g1, 0.14)
        for k in 0..<160 {
            let y = FHZ + 4 + (k * 37 + k * k * 3) % (FH - FHZ - 4)
            let speed = 0.5 + Double(y - FHZ) / Double(FH - FHZ) * 1.6
            let x = ((k * 97 + Int(scroll * speed)) % 680) - 20
            let big2 = y > FHZ + 50
            if k % 5 == 0 { fb.ffill(x, y, big2 ? 3 : 2, 1, gL) }
            else { fb.fset(x, y, gD); fb.fset(x + 1, y - 1, gD); if big2 { fb.fset(x + 2, y, gD); fb.fset(x + 1, y - 2, gD) } }
        }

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
                    for y in FHZ..<FH {
                        let xx = lx * 2 + (y - FHZ) / 3
                        let w = 20 + (y - FHZ) / 5
                        fb.ffill(xx - w, y, w * 2, 1, C(0x3B7BC0))
                        fb.fset(xx - w, y, C(0xC8B48A)); fb.fset(xx + w - 1, y, C(0xC8B48A))
                        if (y + ctx.frame / 2) % 9 == 0 { fb.ffill(xx - w / 2 + (y * 7) % w, y, 6, 1, C(0x8CC4EE)) }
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
                fb.ffill(0, 208, 640, 48, C(0x3B7BC0))
                fb.ffill(0, 208, 640, 4, C(0x2E6AA8))
                for i in 0..<60 {
                    let x = (i * 43 + ctx.frame) % 660 - 10
                    let y = 214 + (i * 7) % 40
                    fb.ffill(x, y, 6 + (i % 3) * 3, 1, i % 4 == 0 ? C(0xC8E6F8) : C(0x6AA8DC))
                }
                fb.ffill(0, 204, 640, 4, g2)
                fb.ffill(0, 256, 640, 6, C(0xC8B48A)); fb.ffill(0, 256, 640, 1, C(0xE0CCA0))
                for i in 0..<30 { fb.fset((i * 61) % 640, 258 + i % 4, C(0x9A8A68)) }
                wagonX = 196; wagonY = 144
            } else {
                drawFeature(fb, kind, 96, 124, 2)
                wagonX = 204
            }
        }
        // Trail with wheel ruts.
        let ty = riverBig ? 276 : 252, th = riverBig ? 16 : 18
        let trail = mix(g1, C(0x8A6A44), 0.6), trailD = Self.artDark(trail, 0.18), trailL = Self.artLight(trail, 0.15)
        fb.ffill(0, ty, 640, th, trail)
        fb.ffill(0, ty, 640, 1, trailD); fb.ffill(0, ty + th - 1, 640, 1, trailL)
        fb.ffill(0, ty + 4, 640, 2, trailD); fb.ffill(0, ty + th - 6, 640, 2, trailD)
        for i in 0..<40 {
            let x = (i * 53 + Int(scroll * 2)) % 660 - 10
            fb.fset(x, ty + 8 + (i % 3) * 2, i % 2 == 0 ? trailL : trailD)
            if i % 4 == 0 { fb.ffill(x + 3, ty + 7, 3, 1, g2) }
        }
        for k in 0..<34 {
            let x = ((k * 37 + Int(scroll)) % 340 - 10) * 2
            let y = (103 + (k * 13) % 44) * 2
            if y >= 248 && y <= 274 { continue }
            if riverBig && y < 262 { continue }
            fb.ffill(x, y, 2, 1, g2); fb.ffill(x + 2, y - 2, 1, 3, g2); fb.ffill(x + 4, y - 1, 1, 2, g2); fb.fset(x + 2, y - 3, g2L)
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

    func drawWeather(_ fb: WCanvas, H: Int) {
        guard precip > 0 else { return }
        let snowy = temp < 33
        let n = precip == 2 ? 160 : 80
        let f = ctx.frame
        let FH = H * 2
        for k in 0..<n {
            if snowy {
                let x = (k * 47 * 2 + f + Int(sin(Double(f + k * 20) * 0.05) * 6) + 800) % 640
                let y = (k * 29 * 2 + f * (2 + k % 2)) % FH
                if k % 3 == 0 { fb.ffill(x, y, 2, 2, C(0xFFFFFF)) } else { fb.fset(x, y, C(0xF0F4F8)) }
            } else {
                let x = (k * 53 * 2 + f * 6) % 660 - 10
                let y = (k * 31 * 2 + f * 12) % FH
                if y + 10 < FH {
                    fb.fline(x, y, x - 3, y + 9, k % 3 == 0 ? C(0xD4E2F0) : C(0xA8BCD4))
                }
            }
        }
    }

    /// Night camp: stars, a campfire and the party gathered around it.
    func drawCampScene(_ fb: WCanvas) {
        let H = 148, horizon = 100
        artBandGradient(fb, 0, 0, 640, horizon * 2, C(0x08081C), C(0x2E2C5C), bands: 7)
        for k in 0..<140 {
            let x = (k * 71 + k * k * 3) % 640, y = (k * 37 + k * 11) % 184
            let tw = (ctx.frame / 10 + k) % 11 == 0
            if k % 9 == 0 && !tw {
                fb.fset(x, y, C(0xFFFFFF)); fb.fset(x - 1, y, C(0x8B9BB4)); fb.fset(x + 1, y, C(0x8B9BB4)); fb.fset(x, y - 1, C(0x8B9BB4)); fb.fset(x, y + 1, C(0x8B9BB4))
            } else {
                fb.fset(x, y, tw ? C(0x5A6A84) : (k % 4 == 0 ? C(0xF4F4FF) : C(0xA8B4CC)))
            }
        }
        // Moon with craters.
        fb.fcircle(120, 48, 22, mix(C(0x2E2C5C), C(0xF4F0D8), 0.15))
        fb.fcircle(120, 48, 16, C(0xF4F0D8)); fb.fcircle(128, 42, 14, C(0x10102C))
        fb.fcircle(112, 52, 2, C(0xD8D2B8)); fb.fcircle(116, 42, 1, C(0xD8D2B8))
        for x in 0..<640 {
            let d = Double(x) / 2
            let h = Int((26 + 12 * sin(d * 0.03 + 1) + 7 * sin(d * 0.09) + 2 * sin(d * 0.4)) * 2)
            fb.ffill(x, horizon * 2 - h, 1, h, C(0x1E1E3A))
            fb.fset(x, horizon * 2 - h, C(0x34345A))
        }
        let (g1, _) = groundColors(region: region)
        let night = dim(g1, 0.28)
        fb.ffill(0, horizon * 2, 640, (H - horizon) * 2, night)
        for k in 0..<60 { fb.fset((k * 97) % 640, horizon * 2 + 4 + (k * 23) % 90, dim(g1, 0.4)) }
        drawWagon(fb, 200, 128, anim: 0, moving: false)
        for y in (horizon * 2)..<264 {
            for x in 380..<524 where fb.fget(x, y) != night { fb.fblend(x, y, C(0x0B0B22), 0.5) }
        }
        // Fire glow (fine rings).
        let fx = 260, fy = 264
        let flick = Double((ctx.frame / 3) % 5) * 0.012
        for r in stride(from: 84, to: 0, by: -6) {
            let a = 0.045 + flick
            for dy in -r / 2...r / 2 {
                let span = Int(Double(r) * (1 - pow(Double(dy) / Double(r / 2 + 1), 2)).squareRoot())
                fb.ffillBlend(fx - span, fy + dy - 6, span * 2, 1, C(0xF7A048), a)
            }
        }
        let seats = [(98, 136), (112, 142), (148, 142), (162, 136), (130, 145)]
        for (i, m) in party.enumerated() where m.alive {
            let s = seats[i % seats.count]
            drawPerson(fb, s.0, s.1, m.look, step: 0, left: s.0 > fx / 2)
            // Warm rim light on the side facing the fire.
            let rimX = s.0 > fx / 2 ? s.0 * 2 + 1 : s.0 * 2 + 12
            fb.ffillBlend(rimX, s.1 * 2 - 30, 2, 26, C(0xF7A048), 0.35)
        }
        // Logs, stones and flames.
        for i in 0..<7 {
            let a = Double(i) / 7 * .pi * 2
            fb.fcircle(fx + Int(cos(a) * 16), fy + 6 + Int(sin(a) * 5), 3, i % 2 == 0 ? C(0x5A5A62) : C(0x6E6E76))
        }
        fb.ffill(fx - 14, fy + 2, 28, 5, C(0x5A3A22)); fb.ffill(fx - 14, fy + 2, 28, 1, C(0x7A5232))
        fb.fline(fx - 12, fy + 9, fx + 12, fy + 1, C(0x6A4A30)); fb.fline(fx - 12, fy + 8, fx + 12, fy, C(0x8A6040))
        for i in 0..<11 {
            let hgt = 10 + (ctx.frame / 2 + i * 5) % 14 - abs(i - 5) * 2
            guard hgt > 0 else { continue }
            let x = fx - 11 + i * 2
            fb.ffill(x, fy - hgt + 2, 2, hgt, i % 3 == 0 ? C(0xE8501E) : C(0xF77622))
            fb.ffill(x, fy - hgt / 2 + 2, 2, hgt / 2, C(0xFEC040))
        }
        fb.ffill(fx - 4, fy - 6, 8, 7, C(0xFEE761)); fb.ffill(fx - 2, fy - 4, 4, 5, C(0xFFF8D0))
        if (ctx.frame / 6) % 3 == 0 {
            particles.burst(Double(fx / 2), Double(fy / 2 - 8), count: 1, colors: [C(0xFEE761), C(0xF77622)], speed: 0.6, life: 30)
        }
    }

    /// River crossing animation: the wagon fords or rides a ferry from the east bank to the west bank.
    func drawCrossingScene(_ fb: WCanvas) {
        let H = 148
        artBandGradient(fb, 0, 0, 640, 160, C(0x3A86D2), C(0xC4EAF4), bands: 7)
        artMountains(fb, baseY: 160, amp: 56, shift: 0, phase: 300, color: C(0x7C8DB5), snowFrac: 0.8, haze: C(0xC4EAF4))
        let (g1, g2) = groundColors(region: atLandmark.map { Self.regionOf[$0] } ?? 0)
        fb.ffill(0, 160, 640, H * 2 - 160, g1)
        // River runs top to bottom between the banks.
        let water = C(0x3B7BC0), waterD = C(0x2E6AA8)
        for y in 160..<(H * 2) {
            let w = 88 + (y - 160) / 2
            fb.ffill(320 - w, y, w * 2, 1, water)
            fb.ffill(320 - w, y, 6, 1, waterD)
            fb.ffill(320 - w - 4, y, 4, 1, C(0xC8B48A)); fb.ffill(320 + w, y, 4, 1, C(0xB8A47A))
        }
        for i in 0..<70 {
            let y = 164 + (i * 13 + ctx.frame * 2) % (H * 2 - 164)
            let w = 88 + (y - 160) / 2
            fb.ffill(320 - w + 8 + (i * 29) % max(1, w * 2 - 16), y, 6 + i % 4 * 2, 1, i % 5 == 0 ? C(0xD8EEFA) : C(0x7CB8E4))
        }
        for i in 0..<120 {
            let tx = (i * 97) % 640, ty = 164 + (i * 37 + i * i) % 130
            fb.fset(tx, ty, Self.artDark(g1, 0.14)); fb.fset(tx + 1, ty - 1, Self.artDark(g1, 0.14))
        }
        for i in 0..<24 {
            let gx = (i * 31) % 180, gy = 180 + (i * 11) % 100
            fb.ffill(gx, gy, 2, 1, g2); fb.ffill(gx + 1, gy - 2, 1, 2, g2)
            fb.ffill(460 + (i * 23) % 180, 180 + (i * 17) % 100, 2, 1, g2)
        }

        let tt = Double(crossTimer) / 250.0
        let wx = 250 - Int(tt * 230)
        let gy = 128
        let wobble = crossBad && crossTimer > 90 && crossTimer < 170 ? Int(sin(Double(crossTimer) * 0.6) * 2) : 0
        let inWater = wx + 30 > 104 && wx + 10 < 216
        if crossKind == 1 {
            // Ferry rope, pulleys and raft.
            fb.fline(200, 192, 440, 192, C(0x6A4A30)); fb.fline(200, 193, 440, 193, C(0x8A6A48))
            fb.ffill(196, 184, 4, 76, C(0x5A3A22)); fb.ffill(440, 184, 4, 76, C(0x5A3A22))
            let rx = (wx + 14) * 2, ry = (gy - 2) * 2
            fb.ffill(rx, ry, 96, 10, C(0x8A5A34)); fb.ffill(rx, ry, 96, 1, C(0xA8763F))
            for i in 0..<12 { fb.ffill(rx + i * 8, ry, 1, 10, C(0x5E3A20)) }
            fb.ffill(rx, ry + 10, 96, 2, C(0xC8E4F4))
            fb.fline((wx + 38) * 2, ry, (wx + 38) * 2, 192, C(0x6A4A30))
            drawWagon(fb, wx + 6, gy - 1 + wobble, anim: 0, moving: false)
            if let ferryman = atLandmark.flatMap({ Self.npcs[$0].first }) {
                drawPerson(fb, wx + 58, gy - 1, ferryman.look, step: 0)
            }
        } else {
            let sink = inWater ? Int(min(10, riverDepth * 2.6)) : 0
            drawWagon(fb, wx, gy + sink / 3 + wobble, anim: crossTimer * 3, moving: true)
            if inWater {
                for y in ((gy - sink) * 2)..<((gy + 3) * 2) {
                    let w = 88 + (y - 160) / 2
                    let x0 = max(320 - w, wx * 2 - 12), x1 = min(320 + w, wx * 2 + 120)
                    if x1 > x0 { fb.ffillBlend(x0, y, x1 - x0, 1, water, 0.78) }
                }
                let foamY = (gy - sink) * 2
                for i in 0..<12 { fb.ffill(wx * 2 - 8 + i * 10 + (ctx.frame / 3 + i) % 4, foamY, 5, 1, C(0xE8F4FC)) }
                if crossTimer % 6 == 0 {
                    particles.burst(Double(wx + Int.random(in: 0...50)), Double(gy - sink), count: 3,
                                    colors: [C(0xFFFFFF), C(0x8CC4EE)], speed: 1.2, life: 16, gravity: 0.08)
                }
            }
        }
        if crossBad && crossTimer > 110 && crossTimer < 200 {
            for i in 0..<5 {
                let y = Double(gy - 4 + i * 3) + Double(crossTimer - 110) * 0.25
                let x = 150 + i * 9 + Int(sin(Double(crossTimer + i * 20) * 0.1) * 4)
                if y < Double(H) {
                    let c: UInt32 = i % 2 == 0 ? C(0xC8B890) : C(0x8A5A34)
                    fb.ffill(x * 2, Int(y) * 2, 8, 6, c); fb.ffill(x * 2, Int(y) * 2, 8, 1, Self.artLight(c, 0.3))
                    fb.ffill(x * 2 - 2, Int(y) * 2 + 6, 12, 1, C(0xC8E4F4))
                }
            }
        }
    }

    // MARK: Event icons (32x32 logical, 64x64 fine)

    func drawIcon(_ fb: WCanvas, _ icon: Icon, _ x: Int, _ y: Int) {
        if case .none = icon { return }
        let ox = x * 2, oy = y * 2
        // Frame.
        fb.ffill(ox - 4, oy - 4, 72, 72, C(0x3A2418))
        fb.ffill(ox - 2, oy - 2, 68, 68, C(0xC9A877))
        fb.ffill(ox - 2, oy + 64, 68, 2, C(0x8A6A48)); fb.ffill(ox + 64, oy - 2, 2, 68, C(0x8A6A48))
        artBandGradient(fb, ox, oy, 64, 64, C(0xF0E2BC), C(0xD8C496), bands: 4)
        // Fine helpers: p() draws in a 64x64 grid.
        func p(_ px: Int, _ py: Int, _ w: Int, _ h: Int, _ c: UInt32) { fb.ffill(ox + px, oy + py, w, h, c) }
        func cir(_ cx: Int, _ cy: Int, _ r: Int, _ c: UInt32, _ filled: Bool = true) { fb.fcircle(ox + cx, oy + cy, r, c, filled: filled) }
        func ln(_ a: Int, _ b: Int, _ c2: Int, _ d: Int, _ c: UInt32) { fb.fline(ox + a, oy + b, ox + c2, oy + d, c) }
        let f = ctx.frame
        switch icon {
        case .none: break
        case .face(let i):
            if party.indices.contains(i) {
                artBandGradient(fb, ox, oy, 64, 64, C(0x8CB8D8), C(0xE0E8C4), bands: 5)
                drawFace(fb, x, y, party[i].look, scale: 2, mood: mood(party[i]))
            }
        case .look(let l):
            artBandGradient(fb, ox, oy, 64, 64, C(0x8CB8D8), C(0xE0E8C4), bands: 5)
            drawFace(fb, x, y, l, scale: 2, mood: 0)
        case .wheel:
            for k in 0..<8 {
                let a = Double(k) * .pi / 4
                ln(32, 32, 32 + Int(cos(a) * 21), 32 + Int(sin(a) * 21), C(0x9A7048))
                ln(33, 32, 33 + Int(cos(a) * 21), 32 + Int(sin(a) * 21), C(0x7A5030))
            }
            for r in 21...25 { cir(32, 32, r, r >= 24 ? C(0x2A2A30) : C(0x6A4A30), false) }
            cir(32, 32, 5, C(0x4A4A52)); cir(31, 31, 2, C(0x9A9AA4))
            ln(44, 10, 52, 22, C(0xA0302A)); ln(45, 10, 53, 22, C(0xA0302A)); ln(48, 14, 44, 18, C(0xA0302A))
        case .ox:
            let b = C(0x8A5A34), bd = C(0x5E3A20), bl = C(0xA8763F)
            p(18, 20, 28, 30, b); p(16, 24, 32, 22, b); p(40, 22, 6, 26, bd); p(18, 22, 6, 10, bl)
            p(22, 40, 20, 14, C(0xC89A70)); p(26, 46, 3, 3, C(0x3A2418)); p(35, 46, 3, 3, C(0x3A2418))
            let horn = C(0xEAD8B0)
            p(4, 16, 14, 5, horn); p(4, 10, 5, 8, horn); p(46, 16, 14, 5, horn); p(55, 10, 5, 8, horn)
            p(4, 10, 5, 2, Self.artDark(horn, 0.3)); p(55, 10, 5, 2, Self.artDark(horn, 0.3))
            p(10, 22, 8, 5, bd); p(46, 22, 8, 5, bd)
            p(23, 28, 5, 5, C(0xF6F2EA)); p(37, 28, 5, 5, C(0xF6F2EA)); p(25, 29, 3, 4, C(0x101010)); p(38, 29, 3, 4, C(0x101010))
        case .thief:
            p(18, 6, 28, 10, C(0x2A2A2A)); p(12, 14, 40, 3, C(0x1A1A1A)); p(20, 7, 6, 3, C(0x4A4A4A))
            p(22, 17, 20, 16, C(0xE0B088)); p(38, 17, 4, 16, C(0xC09068))
            p(20, 21, 24, 6, C(0x1A1A1A)); p(25, 23, 4, 2, C(0xFFFFFF)); p(35, 23, 4, 2, C(0xFFFFFF))
            p(28, 29, 8, 1, C(0x8A4A40))
            p(16, 34, 30, 28, C(0x4A4A58)); p(16, 34, 4, 28, C(0x5A5A68)); p(29, 36, 2, 24, C(0x34343F))
            p(42, 38, 18, 22, C(0xC8B890)); p(42, 38, 18, 2, C(0xDCCCA4)); p(48, 34, 6, 5, C(0x8A6A48)); p(56, 42, 4, 16, C(0xA89878))
        case .snake:
            for k in 4..<54 {
                let yy = 36 + Int(sin(Double(k) * 0.24) * 10)
                p(k, yy, 2, 6, C(0x5E8A3E)); p(k, yy, 2, 1, C(0x8AB45E)); p(k, yy + 5, 2, 1, C(0x3E6A2E))
                if k % 6 == 0 { p(k, yy + 2, 2, 2, C(0xD8C070)) }
            }
            p(50, 22, 10, 8, C(0x5E8A3E)); p(50, 22, 10, 2, C(0x8AB45E)); p(55, 24, 2, 2, C(0x101010))
            p(60, 27, 4, 1, C(0xC83A3A)); p(62, 26, 2, 1, C(0xC83A3A)); p(62, 28, 2, 1, C(0xC83A3A))
            p(4, 40, 4, 3, C(0xD8C070)); p(2, 42, 3, 2, C(0xC8B060))
        case .food:
            let sack = C(0xD8C8A0)
            p(16, 20, 32, 38, sack); p(12, 26, 40, 30, sack); p(44, 24, 8, 32, C(0xB8A880)); p(14, 26, 4, 24, C(0xECE0C0))
            p(22, 14, 20, 8, C(0xC8B890)); p(26, 10, 12, 5, C(0x8A6A48)); p(24, 16, 16, 2, C(0x8A6A48))
            p(12, 38, 40, 4, C(0xA0302A)); p(22, 30, 20, 1, C(0xA89878)); p(20, 48, 24, 1, C(0xA89878))
            for k in 0..<3 { p(26 + k * 5, 6 - k % 2, 2, 2, C(0xEFE4C8)) }
        case .berries:
            cir(32, 38, 22, C(0x2E6A38)); cir(20, 28, 12, C(0x3E7A44)); cir(44, 30, 11, C(0x3E7A44)); cir(30, 22, 10, C(0x4E8A54))
            for k in 0..<16 {
                let bx = 10 + (k * 13) % 42, by = 18 + (k * 9) % 32
                cir(bx, by, 3, C(0x5A2278)); p(bx - 1, by - 2, 2, 1, C(0xB880D8))
            }
        case .storm:
            cir(22, 20, 13, C(0x6A6A78)); cir(38, 17, 15, C(0x5A5A68)); cir(48, 24, 10, C(0x5A5A68)); p(10, 20, 46, 12, C(0x6A6A78))
            p(10, 28, 46, 4, C(0x4A4A58)); p(22, 9, 12, 3, C(0x8A8A98))
            if (f / 12) % 3 != 0 {
                ln(32, 32, 24, 46, C(0xFEE761)); ln(33, 32, 25, 46, C(0xFEE761)); ln(24, 46, 36, 46, C(0xFEE761))
                ln(36, 46, 26, 60, C(0xFEE761)); ln(37, 46, 27, 60, C(0xFFF8C0))
            }
            for k in 0..<7 { ln(8 + k * 8, 38, 4 + k * 8, 50, C(0x5D8AC0)) }
        case .snow:
            cir(22, 20, 13, C(0xB8C0CC)); cir(38, 17, 15, C(0xC8D0DA)); p(10, 20, 46, 12, C(0xB8C0CC)); p(10, 28, 46, 4, C(0x9AA4B4))
            for k in 0..<9 {
                let sx = 6 + k * 6, sy = 36 + (f / 4 + k * 9) % 26
                p(sx - 2, sy, 5, 1, C(0xFFFFFF)); p(sx, sy - 2, 1, 5, C(0xFFFFFF)); p(sx, sy, 1, 1, C(0x8A94A6))
            }
        case .grave:
            p(0, 50, 64, 14, C(0x6A9A50)); p(0, 50, 64, 2, C(0x8ABA6A))
            cir(32, 22, 16, C(0x8A8A92)); p(16, 22, 33, 32, C(0x8A8A92))
            cir(31, 22, 14, C(0xA8A8B0)); p(18, 22, 28, 30, C(0xA8A8B0))
            p(30, 16, 4, 26, C(0x5A5A62)); p(22, 22, 20, 4, C(0x5A5A62)); p(18, 22, 3, 30, C(0xC0C0C8))
            p(8, 50, 6, 4, C(0xE8D070)); p(50, 52, 5, 3, C(0xD878A0)); p(10, 48, 2, 3, C(0x3E7A44))
        case .river:
            p(0, 10, 64, 46, C(0x3B7BC0)); p(0, 10, 64, 4, C(0x2E6AA8)); p(0, 6, 64, 4, C(0x6A9A50)); p(0, 56, 64, 8, C(0xC8B48A))
            for k in 0..<5 {
                for xx in 0..<64 { p(xx, 17 + k * 8 + Int(sin(Double(xx + f / 2 + k * 9) * 0.2) * 2), 1, 1, C(0x8CC4EE)) }
            }
        case .fire:
            p(8, 52, 48, 8, C(0x5A3A22)); p(8, 52, 48, 2, C(0x7A5232)); ln(10, 60, 54, 50, C(0x6A4A30))
            for k in 0..<9 {
                let h = 20 + (f / 3 + k * 7) % 18 - abs(k - 4) * 3
                guard h > 0 else { continue }
                p(10 + k * 5, 52 - h, 5, h, k % 2 == 0 ? C(0xE8501E) : C(0xF77622))
                p(11 + k * 5, 52 - h / 2, 3, h / 2, C(0xFEC040))
            }
            p(26, 36, 12, 16, C(0xFEE761)); p(29, 42, 6, 10, C(0xFFF8D0))
        case .gift:
            // A drawn heart.
            let red = C(0xC83A3A), redL = C(0xE86A5A), redD = C(0x8A2228)
            cir(22, 24, 12, red); cir(42, 24, 12, red)
            for r in 0..<24 { p(10 + r, 26 + r, 44 - r * 2, 1, red) }
            cir(19, 20, 4, redL); p(16, 19, 3, 3, C(0xF8B0A0))
            for r in 0..<20 { p(52 - r - 2, 28 + r, 2, 1, redD) }
        case .water:
            let wood = C(0x8A5A34)
            p(16, 12, 32, 44, wood); p(13, 18, 38, 32, wood); p(42, 14, 6, 40, C(0x6A4226)); p(17, 14, 4, 40, C(0xA8763F))
            for yy in [20, 44] { p(13, yy, 38, 3, C(0x3A3A40)); p(13, yy, 38, 1, C(0x6A6A74)) }
            p(18, 10, 28, 4, C(0x6A8A4A))
            for k in 0..<4 {
                let by = 8 - (f / 4 + k * 4) % 12
                cir(22 + k * 7, by, 2 + k % 2, C(0x8AAA4A), false)
            }
        case .fog:
            for k in 0..<9 {
                let xo = (k * 9 + f / 4) % 12
                p(xo, 4 + k * 6, 52, 4, k % 2 == 0 ? C(0xB4B8C0) : C(0xCCD0D6))
            }
        case .bison:
            let b = C(0x4A3020), bd = C(0x2E1C12), bl = C(0x6A4630)
            p(14, 22, 40, 22, b); p(8, 16, 26, 20, C(0x5A3A26)); p(10, 14, 20, 4, bl)
            p(2, 24, 14, 16, bd); p(4, 26, 4, 4, C(0x101010))
            p(1, 20, 4, 4, C(0xEAD4AA)); p(13, 20, 4, 4, C(0xEAD4AA)); p(0, 18, 2, 3, C(0xEAD4AA))
            p(4, 36, 8, 8, bd)
            for lx in [16, 24, 40, 48] { p(lx, 44, 5, 14, bd); p(lx, 56, 5, 2, C(0x1A0E08)) }
            p(54, 24, 6, 2, bd); p(58, 24, 3, 6, bd)
            for k in 0..<6 { p(14 + k * 3, 18 + k % 2, 2, 1, bl) }
        case .signpost:
            p(0, 54, 64, 10, C(0x6A9A50)); p(0, 54, 64, 2, C(0x8ABA6A))
            p(30, 10, 6, 46, C(0x6A4A30)); p(30, 10, 2, 46, C(0x8A6A48))
            p(8, 14, 44, 12, C(0x9A7048)); for r in 0..<6 { p(52 + r, 14 + r, 1, 12 - r * 2, C(0x9A7048)) }
            p(8, 14, 44, 2, C(0xC09468)); p(14, 19, 28, 2, C(0x5A3A22))
            p(16, 30, 40, 12, C(0x9A7048)); for r in 0..<6 { p(15 - r, 30 + r, 1, 12 - r * 2, C(0x9A7048)) }
            p(16, 30, 40, 2, C(0xC09468)); p(22, 35, 28, 2, C(0x5A3A22))
        case .medicine:
            p(22, 18, 20, 38, C(0x8CC4EE)); p(20, 22, 24, 32, C(0x8CC4EE)); p(38, 20, 4, 34, C(0x6AA4D0)); p(23, 20, 3, 32, C(0xD8F0FC))
            p(26, 8, 12, 10, C(0x8A6A48)); p(26, 8, 12, 2, C(0xAA8A68))
            p(24, 26, 16, 22, C(0xF8F8F8))
            p(29, 29, 6, 16, C(0xC83A3A)); p(25, 34, 14, 6, C(0xC83A3A))
        case .spring:
            p(0, 40, 64, 24, C(0x6A9A50))
            cir(34, 46, 18, C(0x4FA8BC)); p(14, 44, 40, 10, C(0x4FA8BC)); cir(30, 42, 10, C(0x6FC8D8))
            p(20, 44, 18, 1, C(0xE6F8FC))
            let tw = (f / 10) % 2 == 0
            p(tw ? 20 : 28, tw ? 20 : 8, 2, 6, C(0xFFFFFF)); p(tw ? 18 : 26, tw ? 22 : 10, 6, 2, C(0xFFFFFF))
            p(tw ? 46 : 50, tw ? 12 : 24, 2, 4, C(0xFFFFFF)); p(tw ? 45 : 49, tw ? 13 : 25, 4, 2, C(0xFFFFFF))
            drawPine(fb, x + 5, y + 22, 14)
        case .wagon:
            p(8, 40, 48, 10, C(0x7A4A28)); p(8, 40, 48, 2, C(0xA8703F)); p(8, 47, 48, 1, C(0x4A2E1A))
            for i in 0..<44 {
                let c = Double(i - 22) / 22.0
                let h = Int(24 - c * c * 8)
                p(10 + i, 40 - h, 1, h, (i + 2) % 11 < 2 ? C(0xD4C8AE) : C(0xF2EAD8))
            }
            p(10, 20, 3, 20, C(0x3A2418))
            for (wx2, r) in [(18, 8), (46, 9)] {
                for k in 0..<4 { let a = Double(k) * .pi / 4; ln(wx2 - Int(cos(a) * Double(r)), 52 - Int(sin(a) * Double(r)), wx2 + Int(cos(a) * Double(r)), 52 + Int(sin(a) * Double(r)), C(0x9A7048)) }
                cir(wx2, 52, r, C(0x2A1A12), false); cir(wx2, 52, r - 1, C(0x6A4A30), false)
            }
        case .money:
            cir(32, 32, 24, C(0xB08420)); cir(32, 32, 22, C(0xD8A830)); cir(32, 32, 18, C(0xF2C850)); cir(28, 28, 8, C(0xFCE08A))
            // A drawn dollar sign.
            let d = C(0x8A6418)
            p(27, 20, 12, 3, d); p(25, 22, 4, 6, d); p(27, 28, 10, 3, d); p(35, 30, 4, 6, d); p(25, 36, 12, 3, d)
            p(31, 16, 3, 28, d)
        case .book:
            p(4, 14, 28, 38, C(0x7A4A28)); p(32, 14, 28, 38, C(0x7A4A28))
            p(6, 12, 25, 38, C(0xF4ECD8)); p(33, 12, 25, 38, C(0xF4ECD8)); p(30, 10, 4, 42, C(0x5A3418))
            p(26, 12, 5, 38, C(0xE0D4B8)); p(33, 12, 5, 38, C(0xE0D4B8))
            for k in 0..<8 { p(10, 18 + k * 4, 16, 1, C(0xA89878)); p(38, 18 + k * 4, k == 7 ? 8 : 16, 1, C(0xA89878)) }
            p(48, 10, 3, 14, C(0xC83A3A))
        case .sun:
            for k in 0..<12 {
                let a = Double(k) * .pi / 6 + Double(f) * 0.01
                ln(32 + Int(cos(a) * 17), 32 + Int(sin(a) * 17), 32 + Int(cos(a) * 27), 32 + Int(sin(a) * 27), C(0xF7A048))
                ln(33 + Int(cos(a) * 17), 32 + Int(sin(a) * 17), 33 + Int(cos(a) * 27), 32 + Int(sin(a) * 27), C(0xF7A048))
            }
            cir(32, 32, 15, C(0xF7C040)); cir(32, 32, 13, C(0xFEE761)); cir(28, 28, 5, C(0xFFF8C0))
        }
    }
}
