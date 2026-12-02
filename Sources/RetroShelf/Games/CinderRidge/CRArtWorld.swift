import Foundation

/// Procedural art for the world: trees, plants, rocks, buildings and props.
enum CRArt {
    // MARK: Trees

    /// A layered conifer. size 0...2.
    static func pine(size: Int, seed: Int, dry: Bool = false) -> Img {
        let h = [58, 72, 88][size], w = [34, 42, 50][size]
        var im = Img(w, h)
        let cx = Double(w) / 2
        let trunkH = 9
        let dark = dry ? hexC(0x41502C) : hexC(0x1F4A34), mid = dry ? hexC(0x5F7036) : hexC(0x2E6B44)
        let light = dry ? hexC(0x8A9848) : hexC(0x4A8E52), hi = dry ? hexC(0xB0B860) : hexC(0x74B068)
        // Trunk
        for y in (h - trunkH - 4)..<(h - 1) {
            for x in Int(cx) - 3...Int(cx) + 2 {
                let c = x < Int(cx) - 1 ? hexC(0x7A5232) : (x > Int(cx) ? hexC(0x4A2E1C) : hexC(0x5E3C24))
                im.set(x, y, c)
            }
        }
        im.set(Int(cx) - 4, h - 2, hexC(0x4A2E1C)); im.set(Int(cx) + 3, h - 2, hexC(0x4A2E1C))
        // Tiers from bottom to top
        let tiers = 4 + size
        let foliageBottom = Double(h - trunkH - 1), foliageTop = 2.0
        let span = foliageBottom - foliageTop
        for t in 0..<tiers {
            let ft = Double(t) / Double(tiers)
            let bottom = foliageBottom - span * ft * 0.82
            let top = bottom - span * (0.38 - ft * 0.05)
            let halfW = (Double(w) / 2 - 1) * (1 - ft * 0.72)
            let yTop = max(0, Int(top)), yBot = min(h - 1, Int(bottom))
            guard yTop <= yBot else { continue }
            for y in yTop...yBot {
                let k = max(0, min(1, (Double(y) - top) / max(1, bottom - top)))
                let edge = halfW * pow(k, 0.85)
                let jag = Noise.white(y, t, seed) * 1.6
                let x0 = Int((cx - edge - jag).rounded()), x1 = Int((cx + edge + jag * 0.6).rounded())
                guard x0 <= x1 else { continue }
                for x in x0...x1 {
                    let dx = (Double(x) - cx) / max(1, edge)
                    var l = 0.55 - dx * 0.45 - k * 0.25
                    if k > 0.82 { l -= 0.35 }                     // underside of a tier
                    l += (Noise.white(x, y, seed &+ 3) - 0.5) * 0.35
                    let c = l > 0.72 ? hi : (l > 0.45 ? light : (l > 0.15 ? mid : dark))
                    im.set(x, y, c)
                }
            }
        }
        im.outline(0.45)
        return im
    }

    /// A broad-leaf tree made from clumps. palette 0 green, 1 autumn orange, 2 autumn red, 3 birch.
    static func leafy(seed: Int, palette: Int) -> Img {
        let w = 46, h = 60
        var im = Img(w, h)
        let birch = palette == 3
        let pals: [[UInt32]] = [
            [hexC(0x2C5A30), hexC(0x3F7A3A), hexC(0x62A048), hexC(0x93C860)],
            [hexC(0x8A3E1C), hexC(0xC0602A), hexC(0xE89040), hexC(0xF6C46A)],
            [hexC(0x6E2422), hexC(0xA63A2C), hexC(0xD8603E), hexC(0xF29A6A)],
            [hexC(0x4C7A30), hexC(0x6C9C3C), hexC(0x96C050), hexC(0xC6E07A)],
        ]
        let P = pals[palette]
        // Trunk and a couple of branches
        let tc = birch ? hexC(0xE8E4DA) : hexC(0x6A4428), td = birch ? hexC(0xB8B2A6) : hexC(0x4A2E1C)
        for y in 30..<(h - 1) { for x in 20...25 { im.set(x, y, x > 23 ? td : tc) } }
        if birch { for y in stride(from: 32, to: h - 2, by: 5) { im.fill(20 + (y / 5) % 3, y, 3, 1, hexC(0x2A2A2A)) } }
        im.line(22, 40, 15, 30, td, thick: 2); im.line(24, 38, 31, 29, td, thick: 2)
        // Clumps
        var rng = SeededRNG(UInt64(seed &* 7 &+ 1))
        var clumps: [(Double, Double, Double)] = [(23, 20, 15)]
        for _ in 0..<6 {
            let a = Double.random(in: 0..<(2 * .pi), using: &rng), d = Double.random(in: 5...10, using: &rng)
            clumps.append((23 + cos(a) * d * 1.1, 20 + sin(a) * d * 0.8, Double.random(in: 7...10, using: &rng)))
        }
        clumps.sort { $0.1 > $1.1 }   // draw lower clumps first; upper clumps overlap them
        for (i, cl) in clumps.enumerated() {
            im.ellipse(cl.0, cl.1, cl.2, cl.2 * 0.9) { dx, dy in
                var l = 0.55 - dx * 0.4 - dy * 0.55 - (dx * dx + dy * dy) * 0.2
                l += (Noise.white(Int(cl.0 * 3 + dx * 30), Int(cl.1 * 3 + dy * 30), seed &+ i) - 0.5) * 0.3
                if dy > 0.7 { l -= 0.2 }
                return l > 0.7 ? P[3] : (l > 0.42 ? P[2] : (l > 0.12 ? P[1] : P[0]))
            }
        }
        im.outline(0.45)
        return im
    }

    /// A burned, leafless tree for the Scorch.
    static func deadTree(seed: Int) -> Img {
        let w = 40, h = 62
        var im = Img(w, h)
        var rng = SeededRNG(UInt64(seed &+ 99))
        let c = hexC(0x2E2622), l = hexC(0x4A3E36)
        for y in 18..<(h - 1) { for x in 18...22 { im.set(x, y, x < 20 ? l : c) } }
        im.set(16, h - 2, c); im.set(24, h - 2, c)
        func branch(_ x: Double, _ y: Double, _ a: Double, _ len: Double, _ depth: Int) {
            let ex = x + cos(a) * len, ey = y + sin(a) * len
            im.line(Int(x), Int(y), Int(ex), Int(ey), depth > 1 ? l : c, thick: depth > 1 ? 2 : 1)
            if depth > 0 {
                branch(ex, ey, a - Double.random(in: 0.3...0.7, using: &rng), len * 0.7, depth - 1)
                branch(ex, ey, a + Double.random(in: 0.3...0.7, using: &rng), len * 0.65, depth - 1)
            }
        }
        branch(20, 24, -.pi / 2, 12, 3)
        branch(20, 34, -.pi / 2 - 0.9, 8, 1)
        branch(20, 30, -.pi / 2 + 0.8, 9, 2)
        // Glowing scars
        im.set(19, 40, hexC(0xD8602A)); im.set(21, 47, hexC(0xF08A3A)); im.set(19, 52, hexC(0xA8401E))
        im.outline(0.5)
        return im
    }

    // MARK: Small plants and rocks

    static func bush(seed: Int, berries: UInt32? = nil) -> Img {
        var im = Img(24, 18)
        let P = [hexC(0x24502E), hexC(0x356C3A), hexC(0x52904A), hexC(0x80B860)]
        for (i, cl) in [(8.0, 11.0, 7.0), (16.0, 11.0, 7.0), (12.0, 7.0, 7.5)].enumerated() {
            im.ellipse(cl.0, cl.1, cl.2, cl.2 * 0.85) { dx, dy in
                var l = 0.5 - dx * 0.4 - dy * 0.6
                l += (Noise.white(Int(cl.0 * 5 + dx * 20), Int(cl.1 * 5 + dy * 20), seed &+ i) - 0.5) * 0.4
                return l > 0.7 ? P[3] : (l > 0.4 ? P[2] : (l > 0.05 ? P[1] : P[0]))
            }
        }
        if let b = berries {
            var rng = SeededRNG(UInt64(seed &+ 5))
            for _ in 0..<7 {
                let x = Int.random(in: 4...19, using: &rng), y = Int.random(in: 3...14, using: &rng)
                if im.get(x, y) != 0 { im.set(x, y, b); im.set(x, y - 1, lerpC(b, hexC(0xFFFFFF), 110)) }
            }
        }
        im.outline(0.45)
        return im
    }

    static func rock(size: Int, seed: Int, mossy: Bool = true) -> Img {
        let w = [14, 22, 32][size], h = [11, 16, 24][size]
        var im = Img(w, h)
        let P = [hexC(0x4E4A48), hexC(0x6E6862), hexC(0x908A80), hexC(0xB6AEA2)]
        im.ellipse(Double(w) / 2, Double(h) / 2 + 1, Double(w) / 2 - 1, Double(h) / 2 - 1) { dx, dy in
            var l = 0.5 - dx * 0.45 - dy * 0.6
            l += (Noise.value(Double(dx * 3), Double(dy * 3), seed) - 0.5) * 0.5
            if mossy && dy < -0.35 && Noise.white(Int(dx * 20), Int(dy * 20), seed) > 0.35 { return l > 0.5 ? hexC(0x7EA850) : hexC(0x5A8A40) }
            return l > 0.75 ? P[3] : (l > 0.45 ? P[2] : (l > 0.1 ? P[1] : P[0]))
        }
        im.outline(0.5)
        return im
    }

    static func tuft(seed: Int, color: UInt32 = hexC(0x4E8A3C)) -> Img {
        var im = Img(12, 10)
        let l = lerpC(color, hexC(0xD8F0A0), 90), d = shade(color, 0.7)
        var rng = SeededRNG(UInt64(seed))
        for i in 0..<6 {
            let x = 1 + i * 2, top = Int.random(in: 0...4, using: &rng), lean = Int.random(in: -1...1, using: &rng)
            im.line(x, 9, x + lean, top, i % 2 == 0 ? l : color)
            im.set(x, 9, d)
        }
        im.outline(0.5)
        return im
    }

    static func stump() -> Img {
        var im = Img(20, 16)
        im.fill(3, 6, 14, 9, hexC(0x6A4428)); im.fill(13, 6, 4, 9, hexC(0x4E301C))
        im.ellipse(10, 6, 7.5, 3.5) { dx, dy in dx * dx + dy * dy < 0.25 ? hexC(0xC89A62) : (dx * dx + dy * dy < 0.6 ? hexC(0xB0844E) : hexC(0xD8AE76)) }
        im.set(1, 14, hexC(0x4E301C)); im.set(18, 14, hexC(0x4E301C))
        im.outline(0.5)
        return im
    }

    static func log() -> Img {
        var im = Img(44, 16)
        for y in 2..<14 {
            for x in 4..<40 {
                let k = Double(y - 2) / 12
                im.set(x, y, k < 0.3 ? hexC(0x8A5E3A) : (k < 0.7 ? hexC(0x6A4428) : hexC(0x4A2E1C)))
            }
        }
        for x in stride(from: 8, to: 38, by: 7) { im.fill(x, 5 + (x % 3), 4, 1, hexC(0x4E301C)) }
        im.ellipse(4, 8, 3.5, 6) { dx, dy in dx * dx + dy * dy < 0.3 ? hexC(0xC89A62) : hexC(0xB08450) }
        im.fill(22, 1, 6, 2, hexC(0x5A8A40))
        im.outline(0.5)
        return im
    }

    static func mushrooms(glow: Bool) -> Img {
        var im = Img(16, 12)
        let cap = glow ? hexC(0x7AE0D0) : hexC(0xC0402E), dot = glow ? hexC(0xD8FFF4) : hexC(0xF4E8D8)
        for (x, y, r) in [(4.0, 6.0, 3.2), (10.0, 4.0, 4.0), (13.0, 8.0, 2.4)] {
            im.fill(Int(x) - 1, Int(y), 2, 12 - Int(y) - 1, hexC(0xE8DCC4))
            im.ellipse(x, y, r, r * 0.7) { dx, dy in dy > 0.3 ? shade(cap, 0.75) : cap }
            im.set(Int(x) - 1, Int(y) - 1, dot)
        }
        im.outline(0.5)
        return im
    }

    static func fern() -> Img {
        var im = Img(20, 14)
        for (a, len) in [(-2.4, 9.0), (-1.9, 10.0), (-1.2, 10.0), (-0.7, 9.0), (-1.57, 11.0)] {
            let ex = 10 + cos(a) * len, ey = 13 + sin(a) * len
            im.line(10, 13, Int(ex), Int(ey), hexC(0x3E7A3A))
            for t in stride(from: 0.3, to: 1.0, by: 0.2) {
                let px = 10 + cos(a) * len * t, py = 13 + sin(a) * len * t
                im.set(Int(px) - 1, Int(py), hexC(0x5AA048)); im.set(Int(px) + 1, Int(py) - 1, hexC(0x6AB050))
            }
        }
        im.outline(0.5)
        return im
    }

    // MARK: Building pieces

    /// Horizontal log wall courses.
    static func logWall(_ im: inout Img, _ x: Int, _ y: Int, _ w: Int, _ h: Int, base: UInt32) {
        let l = lerpC(base, hexC(0xFFE8C0), 60), d = shade(base, 0.62), m = shade(base, 0.85)
        for yy in 0..<h {
            let r = yy % 5
            let c = r == 0 ? l : (r == 4 ? d : (r == 3 ? m : base))
            im.fill(x, y + yy, w, 1, c)
        }
        for yy in stride(from: 0, to: h, by: 5) {
            im.ellipse(Double(x) + 1, Double(y + yy) + 2.5, 2.4, 2.4) { _, _ in hexC(0xC89A62) }
            im.ellipse(Double(x + w) - 1, Double(y + yy) + 2.5, 2.4, 2.4) { _, _ in hexC(0xB0844E) }
        }
    }

    static func shingles(_ im: inout Img, _ x: Int, _ y: Int, _ w: Int, _ h: Int, base: UInt32, seed: Int) {
        for yy in 0..<h {
            let row = yy / 5, r = yy % 5
            let k = Double(yy) / Double(max(1, h))
            let b = lerpC(lerpC(base, hexC(0xFFFFFF), 30), shade(base, 0.78), Int(k * 256))
            for xx in 0..<w {
                let off = (row % 2) * 4
                let edge = (xx + off) % 8 == 0
                var c = b
                if r == 4 { c = shade(b, 0.65) } else if r == 0 { c = lerpC(b, hexC(0xFFFFFF), 25) }
                if edge && r < 4 { c = shade(b, 0.8) }
                if Noise.white(xx / 8 + off, row, seed) > 0.85 && r < 4 { c = shade(c, 0.9) }
                im.set(x + xx, y + yy, c)
            }
        }
        im.fill(x, y, w, 2, shade(base, 0.55))
    }

    static func window(_ im: inout Img, _ x: Int, _ y: Int, _ w: Int = 12, _ h: Int = 10) {
        im.fill(x - 1, y - 1, w + 2, h + 2, hexC(0xE0C898))
        im.fill(x, y, w, h, hexC(0x2A3A52))
        im.fill(x, y, w, h / 2, hexC(0x3A5274))
        im.fill(x + w / 2, y, 1, h, hexC(0xE0C898)); im.fill(x, y + h / 2, w, 1, hexC(0xE0C898))
        im.set(x + 1, y + 1, hexC(0x9AB8D8)); im.set(x + 2, y + 1, hexC(0x7A98B8))
        im.fill(x - 2, y + h + 1, w + 4, 2, hexC(0xB89868))
    }

    static func door(_ im: inout Img, _ x: Int, _ y: Int, _ w: Int = 12, _ h: Int = 20, color: UInt32 = hexC(0x7A4A2A)) {
        im.fill(x - 2, y - 2, w + 4, h + 2, hexC(0x4A2E1C))
        for xx in 0..<w { im.fill(x + xx, y, 1, h, xx % 4 == 3 ? shade(color, 0.75) : (xx % 4 == 0 ? lerpC(color, hexC(0xFFFFFF), 30) : color)) }
        im.set(x + w - 3, y + h / 2, hexC(0xE8C860)); im.set(x + w - 3, y + h / 2 + 1, hexC(0xA88830))
    }

    struct Building {
        let img: Img
        let windows: [(x: Int, y: Int, w: Int, h: Int)]
        /// Door center x and bottom y, relative to the image.
        let door: (x: Int, y: Int)
        /// Solid footprint height measured up from the bottom of the image.
        let footH: Int
    }

    /// A log cabin seen from the front at three-quarter view.
    static func cabin(w: Int, wallH: Int = 34, roofH: Int = 38, roof: UInt32, wall: UInt32 = hexC(0x9A6A3E), doorX: Int? = nil,
                      windows wx: [Int] = [], chimney: Bool = true, seed: Int = 1, sign: String? = nil, porch: Bool = false) -> Building {
        let h = roofH + wallH + (porch ? 10 : 2) + 6
        var im = Img(w + 8, h)
        let ox = 4, wallY = roofH + 4
        // Chimney behind roof
        if chimney {
            im.fill(w - 18 + ox, 0, 10, roofH, hexC(0x7A746C))
            for yy in stride(from: 0, to: roofH, by: 4) { im.fill(w - 18 + ox, yy, 10, 1, hexC(0x5A544C)) }
            im.fill(w - 19 + ox, 0, 12, 3, hexC(0x4A4440))
        }
        // Roof with overhang
        shingles(&im, 0, 6, w + 8, roofH, base: roof, seed: seed)
        im.fill(0, roofH + 5, w + 8, 2, shade(roof, 0.45))
        // Wall
        logWall(&im, ox, wallY + 2, w, wallH, base: wall)
        im.fill(ox, wallY + 2, w, 3, shade(wall, 0.45))   // eave shadow
        // Foundation
        im.fill(ox - 1, wallY + 2 + wallH, w + 2, 3, hexC(0x6E6860))
        for xx in stride(from: 0, to: w + 2, by: 6) { im.fill(ox - 1 + xx, wallY + 2 + wallH, 1, 3, hexC(0x4E4844)) }
        var wins: [(Int, Int, Int, Int)] = []
        for x in wx {
            window(&im, ox + x, wallY + 10)
            wins.append((ox + x, wallY + 10, 12, 10))
        }
        let dx = doorX ?? (w / 2 - 6)
        door(&im, ox + dx, wallY + wallH - 18, 12, 20)
        if porch {
            let py = wallY + 2 + wallH + 3
            for yy in 0..<7 { im.fill(ox - 2, py + yy, w + 4, 1, yy % 3 == 2 ? hexC(0x7A5232) : hexC(0xA87A4A)) }
            for px in [ox, ox + w - 3] { im.fill(px, wallY + 4, 3, wallH + 3, hexC(0x6A4428)) }
        }
        if let sign {
            let tw = CRCanvas.textWidth(sign) + 10
            let sx = ox + w / 2 - tw / 2, sy = wallY - 9
            im.fill(sx, sy, tw, 14, hexC(0x3E2A1A)); im.fill(sx + 1, sy + 1, tw - 2, 12, hexC(0xE8D6AE))
            imgText(&im, sign, sx + 5, sy + 2, hexC(0x5A2A1A))
        }
        im.outline(0.5)
        return Building(img: im, windows: wins, door: (ox + dx + 6, wallY + wallH + 2), footH: wallH + (porch ? 12 : 6))
    }

    /// Draws pixel-font text into an image.
    static func imgText(_ im: inout Img, _ s: String, _ x: Int, _ y: Int, _ c: UInt32) {
        var cx = x
        let baseline = y + 10
        for ch in s {
            let g = WPixelFont.glyph(ch)
            let oy = baseline + (g.top - 11)
            for (i, bits) in g.rows.enumerated() where bits != 0 {
                for col in 0..<g.width where bits & (1 << UInt16(g.width - 1 - col)) != 0 { im.set(cx + col, oy + i, c) }
            }
            cx += g.width + 1
        }
    }

    /// Lookout Tower Nine: a timber tower with a glass cab on top.
    static func tower(small: Bool = false) -> Img {
        let w = small ? 50 : 76, h = small ? 104 : 156
        var im = Img(w, h)
        let cabTop = 4, cabH = small ? 30 : 42, legTop = cabTop + cabH
        let timber = hexC(0x8A6440), timberD = hexC(0x5E4028), timberL = hexC(0xB08A5C)
        let lx0 = small ? 8 : 12, rx0 = w - (small ? 11 : 15), topInset = small ? 4 : 6
        // Legs (back pair darker, slightly inset)
        for (x0, c) in [(lx0 + 6, timberD), (rx0 - 6, timberD)] {
            im.line(x0 + topInset / 2, legTop, x0, h - 4, c, thick: 2)
        }
        // Stairs zigzag
        let flights = small ? 3 : 4
        let fh = Double(h - 6 - legTop) / Double(flights)
        for f in 0..<flights {
            let y0 = Double(h - 6) - fh * Double(f), y1 = y0 - fh
            let goingRight = f % 2 == 0
            let xa = goingRight ? lx0 + 8 : rx0 - 8, xb = goingRight ? rx0 - 8 : lx0 + 8
            im.line(xa, Int(y0), xb, Int(y1), timberD, thick: 2)
            let steps = Int(fh / 4)
            for s in 0..<steps {
                let t = Double(s) / Double(steps)
                let sx = Double(xa) + Double(xb - xa) * t, sy = y0 + (y1 - y0) * t
                im.fill(Int(sx) - 2, Int(sy) - 1, 5, 1, timberL)
            }
            im.fill(min(xa, xb) - 2, Int(y1) - 1, abs(xb - xa) + 5, 2, timber)   // landing
        }
        // Cross bracing
        for f in 0..<flights {
            let y0 = Int(Double(h - 6) - fh * Double(f)), y1 = Int(Double(h - 6) - fh * Double(f + 1))
            im.line(lx0 + 2, y0, rx0 - 2, y1, timberD); im.line(rx0 - 2, y0, lx0 + 2, y1, timberD)
            im.fill(lx0, y1, rx0 - lx0 + 2, 2, timber)
        }
        // Front legs
        im.line(lx0 + topInset, legTop, lx0, h - 4, timber, thick: 3)
        im.line(rx0 - topInset, legTop, rx0, h - 4, timber, thick: 3)
        for x in [lx0, rx0] { im.fill(x - 3, h - 5, 7, 4, hexC(0x8E8A84)) }
        // Catwalk
        let cwY = legTop - 4
        im.fill(1, cwY, w - 2, 4, timber); im.fill(1, cwY + 3, w - 2, 2, timberD)
        im.fill(1, cwY - 9, w - 2, 1, timberL)
        for x in stride(from: 1, to: w - 1, by: 6) { im.fill(x, cwY - 9, 1, 9, timberD) }
        // Cab
        let cx0 = small ? 7 : 10, cw = w - cx0 * 2
        im.fill(cx0, cabTop + 10, cw, cabH - 14, hexC(0xD8CCB0))
        let glassY = cabTop + 13, glassH = cabH - 24
        im.fill(cx0 + 2, glassY, cw - 4, glassH, hexC(0x5A7A98))
        im.fill(cx0 + 2, glassY, cw - 4, glassH / 2, hexC(0x86A8C4))
        for x in stride(from: cx0 + 2, to: cx0 + cw - 2, by: small ? 7 : 9) { im.fill(x, glassY, 1, glassH, hexC(0xD8CCB0)) }
        im.line(cx0 + 4, glassY + glassH - 2, cx0 + 10, glassY + 1, hexC(0xC8DCEC))
        // Hip roof
        for y in 0..<14 {
            let inset = 14 - y
            let rowW = cw + 8 - inset * 2 / 2
            let x0 = cx0 - 4 + (cw + 8 - rowW) / 2
            let c = y < 3 ? hexC(0x3E5A3E) : (y > 11 ? hexC(0x23362A) : hexC(0x2E4A34))
            im.fill(x0, cabTop + y - 2, rowW, 1, c)
        }
        im.fill(cx0 - 5, cabTop + 11, cw + 10, 2, hexC(0x1E2E22))
        im.fill(w / 2 - 1, 0, 2, 4, hexC(0x4A4A4A))
        im.outline(0.5)
        return im
    }

    static func waterWheel(angle: Double) -> Img {
        var im = Img(40, 40)
        let c = 19.5
        im.ellipse(c, c, 18, 18) { dx, dy in dx * dx + dy * dy > 0.78 ? hexC(0x5E3C24) : nil }
        for i in 0..<8 {
            let a = angle + Double(i) * .pi / 4
            im.line(Int(c), Int(c), Int(c + cos(a) * 17), Int(c + sin(a) * 17), hexC(0x7A5232), thick: 2)
            let px = c + cos(a) * 17, py = c + sin(a) * 17
            im.fill(Int(px) - 2, Int(py) - 2, 4, 4, hexC(0x8A6440))
        }
        im.ellipse(c, c, 3, 3, hexC(0x3A2A1C))
        im.outline(0.5)
        return im
    }

    static func tent(color: UInt32) -> Img {
        var im = Img(44, 30)
        im.ellipse(22, 28, 21, 26) { dx, dy in
            if dy > 0 { return nil }
            let l = -dx * 0.5 - dy * 0.3
            return l > 0.25 ? lerpC(color, hexC(0xFFFFFF), 60) : (l < -0.2 ? shade(color, 0.72) : color)
        }
        im.line(22, 3, 22, 27, shade(color, 0.6))
        im.ellipse(22, 28, 6, 12) { _, dy in dy < 0 ? hexC(0x2A1E1A) : nil }
        im.line(2, 28, 42, 28, shade(color, 0.5))
        im.outline(0.5)
        return im
    }

    static func truck(color: UInt32, text: String?) -> Img {
        var im = Img(62, 34)
        // Body
        im.fill(4, 12, 54, 14, color)
        im.fill(4, 12, 54, 3, lerpC(color, hexC(0xFFFFFF), 70))
        im.fill(4, 23, 54, 3, shade(color, 0.7))
        // Cab
        im.fill(30, 2, 22, 12, color)
        im.fill(32, 4, 18, 7, hexC(0x4A6A88)); im.fill(32, 4, 8, 3, hexC(0x8AAECC))
        im.fill(4, 8, 24, 5, shade(color, 0.6))  // bed rim
        // Wheels
        for x in [14, 46] {
            im.ellipse(Double(x), 27, 6, 6) { dx, dy in dx * dx + dy * dy < 0.25 ? hexC(0xA8A8A8) : hexC(0x222224) }
        }
        im.fill(56, 16, 4, 4, hexC(0xF8E8A0))
        if let text { imgText(&im, text, 8, 13, hexC(0xF4F0E4)) }
        im.outline(0.5)
        return im
    }

    static func signpost(_ wide: Bool = false) -> Img {
        let w = wide ? 30 : 20
        var im = Img(w, 24)
        im.fill(w / 2 - 1, 10, 3, 14, hexC(0x5E3C24))
        im.fill(1, 2, w - 2, 11, hexC(0xA87A4A)); im.fill(1, 2, w - 2, 2, hexC(0xC89A62)); im.fill(1, 11, w - 2, 2, hexC(0x7A5232))
        for x in stride(from: 4, to: w - 4, by: 3) { im.set(x, 6, hexC(0x5E3C24)); im.set(x + 1, 8, hexC(0x5E3C24)) }
        im.outline(0.5)
        return im
    }

    static func fence(vertical: Bool) -> Img {
        if vertical {
            var im = Img(6, 18)
            im.fill(1, 0, 4, 18, hexC(0x8A6440)); im.fill(1, 0, 2, 18, hexC(0xA87E52))
            im.outline(0.5)
            return im
        }
        var im = Img(18, 16)
        im.fill(0, 4, 18, 2, hexC(0xA87E52)); im.fill(0, 9, 18, 2, hexC(0x8A6440))
        im.fill(1, 1, 3, 15, hexC(0x7A5232)); im.fill(1, 1, 3, 2, hexC(0xA87E52))
        im.outline(0.5)
        return im
    }

    static func gate(open: Bool) -> Img {
        var im = Img(56, 34)
        for x in [2, 48] {
            im.fill(x, 0, 6, 32, hexC(0x6E4A2C)); im.fill(x, 0, 3, 32, hexC(0x8A6440)); im.fill(x - 1, 0, 8, 3, hexC(0x4E3220))
        }
        if open {
            im.fill(8, 4, 4, 26, hexC(0x8A6440)); im.fill(44, 4, 4, 26, hexC(0x8A6440))
        } else {
            for x in stride(from: 8, to: 48, by: 5) { im.fill(x, 6, 4, 24, hexC(0x9A7048)); im.fill(x, 6, 1, 24, hexC(0xB88E62)) }
            im.fill(8, 9, 40, 3, hexC(0x6E4A2C)); im.fill(8, 23, 40, 3, hexC(0x6E4A2C))
            im.line(9, 23, 46, 11, hexC(0x6E4A2C), thick: 2)
            im.fill(25, 14, 6, 7, hexC(0x8A8A90)); im.fill(26, 11, 4, 4, hexC(0x6A6A70)); im.fill(27, 12, 2, 2, 0)
            im.set(27, 17, hexC(0x2A2A2A))
        }
        im.outline(0.5)
        return im
    }

    static func barrel() -> Img {
        var im = Img(14, 18)
        im.ellipse(7, 9, 6.5, 8.5) { dx, _ in dx < -0.3 ? hexC(0xA87A4A) : (dx > 0.4 ? hexC(0x6A4428) : hexC(0x8A5E36)) }
        im.fill(0, 4, 14, 1, hexC(0x5A5A5E)); im.fill(0, 13, 14, 1, hexC(0x5A5A5E))
        im.ellipse(7, 2.5, 5.5, 2) { _, _ in hexC(0x5E3C24) }
        im.outline(0.5)
        return im
    }

    static func crate() -> Img {
        var im = Img(16, 16)
        im.fill(1, 1, 14, 14, hexC(0xB08A5A)); im.fill(1, 1, 14, 2, hexC(0xD0AA78)); im.fill(1, 13, 14, 2, hexC(0x8A6440))
        im.line(2, 3, 13, 12, hexC(0x8A6440)); im.rectOutline(1, 1, 14, 14, hexC(0x7A5432))
        im.outline(0.5)
        return im
    }

    static func well() -> Img {
        var im = Img(30, 34)
        im.ellipse(15, 26, 13, 7) { dx, dy in dy < -0.2 && dx * dx + dy * dy < 0.55 ? hexC(0x1E2A3A) : (Int((dx + 1) * 6) % 2 == 0 ? hexC(0x8E8A84) : hexC(0x7A766E)) }
        im.fill(3, 8, 3, 18, hexC(0x6A4428)); im.fill(24, 8, 3, 18, hexC(0x6A4428))
        for y in 0..<8 { im.fill(1 + y / 2, y + 2, 28 - y, 1, y % 2 == 0 ? hexC(0x9A3A2A) : hexC(0x7A2A20)) }
        im.fill(14, 10, 2, 10, hexC(0xC8B08A))
        im.fill(12, 18, 6, 4, hexC(0x7A5232))
        im.outline(0.5)
        return im
    }

    static func lamppost() -> Img {
        var im = Img(10, 34)
        im.fill(4, 8, 2, 26, hexC(0x2E2E32)); im.fill(2, 32, 6, 2, hexC(0x2E2E32))
        im.fill(1, 1, 8, 8, hexC(0x2E2E32)); im.fill(2, 2, 6, 6, hexC(0xF8E0A0)); im.fill(2, 0, 6, 1, hexC(0x2E2E32))
        im.outline(0.5)
        return im
    }

    static func bench() -> Img {
        var im = Img(30, 14)
        im.fill(1, 2, 28, 3, hexC(0xA87A4A)); im.fill(1, 7, 28, 3, hexC(0x8A6440))
        im.fill(3, 9, 2, 5, hexC(0x3A3A3E)); im.fill(25, 9, 2, 5, hexC(0x3A3A3E))
        im.outline(0.5)
        return im
    }

    static func campfire() -> Img {
        var im = Img(22, 12)
        for i in 0..<8 {
            let a = Double(i) / 8 * 2 * .pi
            im.ball(11 + cos(a) * 8, 7 + sin(a) * 3.5, 2.6, 2.0, light: hexC(0xA8A49C), mid: hexC(0x7E7A72), dark: hexC(0x56524C))
        }
        im.line(6, 8, 15, 5, hexC(0x5E3C24), thick: 2); im.line(6, 5, 16, 8, hexC(0x4A2E1C), thick: 2)
        im.outline(0.5)
        return im
    }

    static func flagpole() -> Img {
        var im = Img(6, 52)
        im.fill(2, 0, 2, 52, hexC(0xC8C8D0)); im.fill(1, 0, 4, 2, hexC(0xE8D070)); im.fill(0, 49, 6, 3, hexC(0x6A6A70))
        return im
    }

    static func chest(open: Bool) -> Img {
        var im = Img(20, 18)
        if open {
            im.fill(2, 0, 16, 6, hexC(0x6A4428)); im.fill(3, 1, 14, 4, hexC(0x3A2218))
            im.fill(2, 6, 16, 11, hexC(0x8A5E36)); im.fill(3, 7, 14, 3, hexC(0x2A1810))
        } else {
            im.ellipse(10, 6, 8, 5) { dx, dy in dy > 0.4 ? nil : (dx < -0.3 ? hexC(0xA87A4A) : hexC(0x8A5E36)) }
            im.fill(2, 6, 16, 11, hexC(0x8A5E36)); im.fill(2, 6, 16, 2, hexC(0x6A4428))
            im.fill(9, 6, 3, 5, hexC(0xE8C860)); im.set(10, 9, hexC(0x5A4A20))
        }
        for x in [2, 16] { im.fill(x, 2, 2, 15, hexC(0x5A5A60)) }
        im.outline(0.5)
        return im
    }

    static func bramble(ember: Bool) -> Img {
        var im = Img(28, 22)
        var rng = SeededRNG(ember ? 77 : 33)
        let vine = ember ? hexC(0x3A2420) : hexC(0x3E4A26), vine2 = ember ? hexC(0x5A3028) : hexC(0x5A6A32)
        for _ in 0..<14 {
            let x0 = Int.random(in: 2...25, using: &rng), y0 = Int.random(in: 6...21, using: &rng)
            let x1 = x0 + Int.random(in: -9...9, using: &rng), y1 = Int.random(in: 0...12, using: &rng)
            im.line(x0, y0, x1, y1, Bool.random(using: &rng) ? vine : vine2, thick: 2)
            im.set(x1, y1, ember ? hexC(0xF08A3A) : hexC(0xC8D080))
        }
        if ember { for _ in 0..<6 { im.set(Int.random(in: 3...24, using: &rng), Int.random(in: 4...20, using: &rng), hexC(0xFFB050)) } }
        else { for _ in 0..<5 { im.set(Int.random(in: 3...24, using: &rng), Int.random(in: 4...20, using: &rng), hexC(0xB03050)) } }
        im.outline(0.5)
        return im
    }

    /// The ancient tree at the heart of the forest, sick with embers or healed.
    static func heartwood(healed: Bool) -> Img {
        let w = 170, h = 190
        var im = Img(w, h)
        let bark = healed ? hexC(0x6A4A30) : hexC(0x3A2E28), barkL = healed ? hexC(0x8E6A44) : hexC(0x574740), barkD = healed ? hexC(0x40281A) : hexC(0x211A18)
        // Roots
        for (a, len) in [(0.25, 52.0), (0.6, 40.0), (2.55, 50.0), (2.9, 44.0), (1.4, 30.0), (1.75, 34.0)] {
            let sx = 85.0, sy = 168.0
            for t in stride(from: 0.0, to: 1.0, by: 0.02) {
                let x = sx + cos(a) * len * t, y = sy + sin(a) * len * t * 0.35
                let r = 7 * (1 - t) + 1
                im.ellipse(x, y, r, r * 0.7) { dx, _ in dx < -0.3 ? barkL : (dx > 0.4 ? barkD : bark) }
            }
        }
        // Trunk
        for y in 70..<174 {
            let k = Double(y - 70) / 104
            let half = 15 + k * k * 14
            for x in Int(85 - half)...Int(85 + half) {
                let dx = (Double(x) - 85) / half
                var c = dx < -0.45 ? barkL : (dx > 0.4 ? barkD : bark)
                if Int(Double(x) + sin(Double(y) * 0.15) * 3) % 7 == 0 { c = barkD }
                im.set(x, y, c)
            }
        }
        // Hollow / glowing heart
        im.ellipse(85, 130, 8, 12) { dx, dy in
            let d = dx * dx + dy * dy
            if healed { return d < 0.4 ? hexC(0xFFF2B0) : hexC(0xE8C060) }
            return d < 0.4 ? hexC(0xFFB050) : hexC(0xC04A1E)
        }
        if !healed {
            for (x0, y0, x1, y1) in [(76, 100, 70, 150), (94, 96, 100, 156), (85, 80, 82, 110)] { im.line(x0, y0, x1, y1, hexC(0xE0682A)) }
        }
        // Canopy
        let P: [UInt32] = healed ? [hexC(0x1E5A3A), hexC(0x2E7E48), hexC(0x52A858), hexC(0x9ED872)]
                                 : [hexC(0x2A2624), hexC(0x3E3632), hexC(0x5A4E46), hexC(0x7E6E60)]
        var rng = SeededRNG(4242)
        var clumps: [(Double, Double, Double)] = []
        for _ in 0..<22 {
            let a = Double.random(in: 0..<(2 * .pi), using: &rng), d = Double.random(in: 0...52, using: &rng)
            clumps.append((85 + cos(a) * d * 1.35, 58 + sin(a) * d * 0.75, Double.random(in: 18...28, using: &rng)))
        }
        clumps.sort { $0.1 > $1.1 }
        for (i, cl) in clumps.enumerated() {
            im.ellipse(cl.0, cl.1, cl.2, cl.2 * 0.85) { dx, dy in
                var l = 0.55 - dx * 0.4 - dy * 0.6 - (dx * dx + dy * dy) * 0.2
                l += (Noise.white(Int(cl.0 + dx * 30), Int(cl.1 + dy * 30), i) - 0.5) * 0.3
                return l > 0.7 ? P[3] : (l > 0.4 ? P[2] : (l > 0.1 ? P[1] : P[0]))
            }
        }
        if healed {
            for _ in 0..<40 {
                let x = Int.random(in: 20...150, using: &rng), y = Int.random(in: 10...100, using: &rng)
                if im.get(x, y) != 0 { im.set(x, y, hexC(0xFFF0A0)) }
            }
        } else {
            for _ in 0..<30 {
                let x = Int.random(in: 20...150, using: &rng), y = Int.random(in: 10...100, using: &rng)
                if im.get(x, y) != 0 { im.set(x, y, hexC(0xE0682A)) }
            }
        }
        im.outline(0.5)
        return im
    }

    // MARK: Interior furniture

    static func bed() -> Img {
        var im = Img(28, 40)
        im.fill(1, 1, 26, 38, hexC(0x6A4428)); im.fill(3, 3, 22, 34, hexC(0xD8D0C0))
        im.fill(5, 4, 18, 8, hexC(0xF4F0E8)); im.fill(3, 14, 22, 23, hexC(0x3E6A8A))
        for y in stride(from: 16, to: 36, by: 4) { im.fill(3, y, 22, 1, hexC(0x34587A)) }
        im.fill(3, 14, 22, 2, hexC(0x5A8AAA))
        im.outline(0.5)
        return im
    }

    static func desk(radio: Bool) -> Img {
        var im = Img(40, 30)
        im.fill(0, 10, 40, 6, hexC(0xA87A4A)); im.fill(0, 10, 40, 2, hexC(0xC89A62))
        im.fill(0, 16, 40, 12, hexC(0x7A5232)); im.fill(18, 18, 4, 2, hexC(0xE8C860))
        if radio {
            im.fill(6, 0, 18, 11, hexC(0x3E4A40)); im.fill(8, 2, 8, 4, hexC(0x8FD18A)); im.fill(18, 2, 4, 4, hexC(0x2A2A2E))
            im.fill(8, 7, 12, 2, hexC(0x2A322C)); im.fill(22, -2 + 2, 1, 2, hexC(0x2A2A2E))
            im.fill(28, 4, 8, 6, hexC(0xF4ECD8)); im.fill(29, 5, 6, 1, hexC(0x8A8070)); im.fill(29, 7, 5, 1, hexC(0x8A8070))
        } else {
            im.fill(6, 4, 12, 7, hexC(0xF4ECD8)); im.fill(22, 2, 6, 9, hexC(0x6A8A4A))
        }
        im.outline(0.5)
        return im
    }

    static func locker(open: Bool) -> Img {
        var im = Img(22, 36)
        im.fill(1, 1, 20, 34, hexC(0x5E7A64)); im.fill(1, 1, 20, 2, hexC(0x7E9A84))
        if open {
            im.fill(3, 4, 16, 29, hexC(0x2A3A30))
        } else {
            im.fill(10, 3, 1, 31, hexC(0x3E5A44))
            for y in stride(from: 6, to: 14, by: 2) { im.fill(4, y, 4, 1, hexC(0x3E5A44)); im.fill(13, y, 4, 1, hexC(0x3E5A44)) }
            im.fill(8, 18, 2, 3, hexC(0xC8C8C8))
        }
        im.outline(0.5)
        return im
    }

    static func stove() -> Img {
        var im = Img(22, 26)
        im.fill(2, 6, 18, 18, hexC(0x2E2E32)); im.fill(2, 6, 18, 2, hexC(0x4A4A50))
        im.fill(6, 12, 10, 7, hexC(0x1A1A1E)); im.fill(7, 15, 8, 3, hexC(0xE0682A))
        im.fill(13, 0, 4, 7, hexC(0x3A3A3E))
        im.outline(0.5)
        return im
    }

    static func fireFinder() -> Img {
        var im = Img(34, 30)
        im.fill(14, 14, 6, 16, hexC(0x6A4428))
        im.ellipse(17, 12, 16, 11) { dx, dy in dx * dx + dy * dy > 0.82 ? hexC(0xB0A070) : hexC(0xE8DCB8) }
        im.line(6, 12, 28, 12, hexC(0x8A7A5A)); im.line(17, 3, 17, 21, hexC(0x8A7A5A))
        im.ellipse(17, 12, 6, 4) { _, _ in nil }
        im.ring(17, 12, 7)
        im.fill(10, 8, 3, 2, hexC(0x5A8A50)); im.fill(22, 14, 4, 2, hexC(0x5A8A50)); im.fill(19, 6, 2, 2, hexC(0x4A7AA8))
        im.outline(0.5)
        return im
    }

    static func shelf(goods: Bool) -> Img {
        var im = Img(44, 34)
        im.fill(0, 0, 44, 34, hexC(0x7A5232)); im.fill(2, 2, 40, 30, hexC(0x5A3A22))
        var rng = SeededRNG(goods ? 9 : 3)
        for row in 0..<3 {
            let y = 2 + row * 10
            im.fill(2, y + 8, 40, 2, hexC(0xA87A4A))
            var x = 3
            while x < 40 {
                let w = Int.random(in: 3...6, using: &rng), hh = Int.random(in: 4...7, using: &rng)
                let c = goods ? [hexC(0xC04A3A), hexC(0xE8C860), hexC(0x4A8AC0), hexC(0x6AA050), hexC(0xE8E0D0)].randomElement(using: &rng)!
                              : [hexC(0x8A3A2A), hexC(0x3A5A8A), hexC(0x6A7A3A), hexC(0xB8A070)].randomElement(using: &rng)!
                im.fill(x, y + 8 - hh, w, hh, c); im.fill(x, y + 8 - hh, 1, hh, lerpC(c, hexC(0xFFFFFF), 70))
                x += w + 1
            }
        }
        im.outline(0.5)
        return im
    }

    static func counter(w: Int) -> Img {
        var im = Img(w, 20)
        im.fill(0, 0, w, 6, hexC(0xC89A62)); im.fill(0, 0, w, 2, hexC(0xE0B880))
        im.fill(0, 6, w, 14, hexC(0x8A5E36))
        for x in stride(from: 4, to: w, by: 10) { im.fill(x, 8, 6, 9, hexC(0x7A5232)) }
        im.outline(0.5)
        return im
    }

    static func table() -> Img {
        var im = Img(30, 22)
        im.fill(2, 2, 26, 12, hexC(0xB08050)); im.fill(2, 2, 26, 2, hexC(0xD0A070))
        im.fill(4, 14, 3, 8, hexC(0x6A4428)); im.fill(23, 14, 3, 8, hexC(0x6A4428))
        im.fill(10, 5, 6, 4, hexC(0xF4F0E8)); im.fill(19, 6, 4, 4, hexC(0xC04A3A))
        im.outline(0.5)
        return im
    }

    static func plant() -> Img {
        var im = Img(16, 22)
        im.fill(4, 14, 8, 8, hexC(0xB0603A)); im.fill(4, 14, 8, 2, hexC(0xD08050))
        im.ball(8, 9, 7, 7, light: hexC(0x8AC060), mid: hexC(0x5A9A48), dark: hexC(0x3A6A34), seed: 3, speckle: 0.6)
        im.outline(0.5)
        return im
    }

    static func rug(w: Int, h: Int, color: UInt32) -> Img {
        var im = Img(w, h)
        im.fill(0, 0, w, h, color)
        im.fill(2, 2, w - 4, h - 4, lerpC(color, hexC(0xE8D8B0), 60))
        im.fill(4, 4, w - 8, h - 8, color)
        for x in stride(from: 6, to: w - 6, by: 6) { im.fill(x, h / 2 - 1, 3, 3, lerpC(color, hexC(0xF0C860), 140)) }
        return im
    }
}

extension Img {
    mutating func rectOutline(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32) {
        fill(x, y, w, 1, c); fill(x, y + h - 1, w, 1, c); fill(x, y, 1, h, c); fill(x + w - 1, y, 1, h, c)
    }

    mutating func ring(_ cx: Int, _ cy: Int, _ r: Int) {
        let c = hexC(0x8A7A5A)
        for a in stride(from: 0.0, to: 2 * Double.pi, by: 0.05) { set(cx + Int(cos(a) * Double(r)), cy + Int(sin(a) * Double(r) * 0.68), c) }
    }
}
