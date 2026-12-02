import Foundation

/// Creatures, items and HUD icons.
enum CRArtFX {
    // MARK: Creatures

    /// A soot spirit with glowing cracks. frame 0...3.
    static func ashling(frame: Int) -> Img {
        var im = Img(20, 20)
        let squash = [0.0, 0.6, 1.0, 0.6][frame % 4]
        let ry = 6.0 - squash, rx = 6.6 + squash * 0.6
        let cy = 13.0 + squash * 0.6
        im.ellipse(10, cy, rx, ry) { dx, dy in
            let l = -dx * 0.4 - dy * 0.6
            if dy > 0.55 { return hexC(0x1A1412) }
            return l > 0.35 ? hexC(0x4E443E) : (l > -0.1 ? hexC(0x352D29) : hexC(0x241E1B))
        }
        // Flame wisps on top
        let flick = frame % 2
        for (x, hgt) in [(7, 3 + flick), (10, 5 - flick), (13, 3 + flick)] {
            let top = Int(cy - ry) - hgt
            for y in top..<(Int(cy - ry) + 1) { im.set(x, y, y == top ? hexC(0xFFE08A) : hexC(0xF0782A)) }
        }
        // Cracks
        im.set(6, Int(cy) + 1, hexC(0xE06A2A)); im.set(7, Int(cy) + 2, hexC(0xE06A2A)); im.set(14, Int(cy), hexC(0xC8501E))
        // Eyes
        let ey = Int(cy) - 1
        im.fill(7, ey, 2, 2, hexC(0xFFD460)); im.fill(11, ey, 2, 2, hexC(0xFFD460))
        im.set(7, ey, hexC(0xFFFFFF)); im.set(11, ey, hexC(0xFFFFFF))
        im.outline(0.5, fixed: hexC(0x120C0A))
        return im
    }

    static func cinderfly(frame: Int) -> Img {
        var im = Img(26, 18)
        let up = frame % 2 == 0
        let wingY = up ? 3.0 : 9.0
        for side in [-1.0, 1.0] {
            im.ellipse(13 + side * 7, wingY + 2, 6, up ? 4.5 : 3.5) { dx, dy in
                let d = dx * dx + dy * dy
                return d > 0.6 ? hexC(0xF0782A) : (d > 0.3 ? hexC(0xA8401E) : hexC(0x5A2418))
            }
        }
        im.ellipse(13, 10, 3, 5) { dx, _ in dx < 0 ? hexC(0x3A2E2A) : hexC(0x241C1A) }
        im.set(12, 7, hexC(0xFFE070)); im.set(14, 7, hexC(0xFFE070))
        im.set(13, 15, hexC(0xF0782A))
        im.outline(0.5, fixed: hexC(0x120C0A))
        return im
    }

    static func boar(frame: Int) -> Img {
        var im = Img(34, 24)
        let k = frame % 2
        // Legs
        for (x, off) in [(8, k), (12, 1 - k), (22, k), (26, 1 - k)] { im.fill(x, 15 + off, 3, 7 - off, hexC(0x1E1816)) }
        im.ellipse(16, 12, 13, 8) { dx, dy in
            let l = -dx * 0.3 - dy * 0.6
            return l > 0.3 ? hexC(0x4A403A) : (l > -0.2 ? hexC(0x332B27) : hexC(0x221C19))
        }
        im.ellipse(28, 13, 5.5, 5) { dx, _ in dx < 0 ? hexC(0x3A312C) : hexC(0x2A2320) }
        im.fill(32, 13, 2, 3, hexC(0x5A4A44))
        im.fill(30, 16, 3, 2, hexC(0xF0E8D8)); im.set(32, 15, hexC(0xF0E8D8))
        im.set(28, 10, hexC(0xFFB040)); im.set(29, 10, hexC(0xFFE080))
        // Ember mane and cracks
        for x in stride(from: 6, to: 26, by: 3) { im.set(x, 4 + (x + k) % 2, hexC(0xF07A2A)); im.set(x + 1, 3, hexC(0xFFC060)) }
        im.line(10, 10, 14, 14, hexC(0xD0581E)); im.line(19, 9, 22, 13, hexC(0xD0581E))
        im.outline(0.5, fixed: hexC(0x120C0A))
        return im
    }

    /// The Cinder Warden: a stag-shaped spirit of charred bark and burning antlers.
    static func warden(frame: Int, hurt: Bool = false) -> Img {
        var im = Img(96, 100)
        let k = frame % 2
        let bark = hexC(0x2E2420), barkL = hexC(0x4A3A32), barkD = hexC(0x1A1412)
        // Legs
        for (x, off) in [(30, k), (40, -k), (58, -k), (68, k)] {
            for y in 60..<96 { im.fill(x + (y > 80 ? 1 : 0), y + off / 2, 6, 1, y > 88 ? barkD : bark) }
            im.fill(x - 1, 94, 8, 4, barkD)
        }
        // Body
        im.ellipse(49, 58, 27, 16) { dx, dy in
            let l = -dx * 0.3 - dy * 0.7
            return l > 0.3 ? barkL : (l > -0.25 ? bark : barkD)
        }
        // Neck and head
        im.ellipse(50, 38, 9, 16) { dx, _ in dx < -0.3 ? barkL : bark }
        im.ellipse(50, 26, 10, 9) { dx, dy in dy > 0.5 ? barkD : (dx < -0.3 ? barkL : bark) }
        im.ellipse(50, 33, 5, 5, barkD)
        // Eyes
        let eye = hurt ? hexC(0xFFFFFF) : hexC(0xFFD060)
        im.fill(44, 24, 3, 2, eye); im.fill(53, 24, 3, 2, eye)
        // Antlers
        func antler(_ side: Double) {
            var x = 50 + side * 6, y = 19.0
            for seg in 0..<5 {
                let nx = x + side * Double(5 + seg), ny = y - 6
                im.line(Int(x), Int(y), Int(nx), Int(ny), barkL, thick: 2)
                let tx = nx + side * 3, ty = ny - 5
                im.line(Int(nx), Int(ny), Int(tx), Int(ty), bark)
                im.set(Int(tx), Int(ty) - 1, seg % 2 == k ? hexC(0xFFE08A) : hexC(0xF07A2A))
                im.set(Int(tx), Int(ty) - 2, hexC(0xF07A2A))
                x = nx; y = ny
            }
        }
        antler(-1); antler(1)
        // Glowing core and cracks
        im.ellipse(49, 56, 7, 6) { dx, dy in dx * dx + dy * dy < 0.4 ? hexC(0xFFE08A) : hexC(0xF07A2A) }
        for (x0, y0, x1, y1) in [(30, 52, 40, 62), (60, 50, 70, 60), (46, 40, 50, 48), (36, 66, 42, 72), (62, 64, 56, 72)] {
            im.line(x0, y0, x1, y1, hexC(0xE0682A))
        }
        im.outline(0.5, fixed: hexC(0x0E0806))
        return im
    }

    static func dog(dir: Int, frame: Int) -> Img {
        var im = Img(22, 16)
        let k = frame % 2
        let fur = hexC(0xC8904E), furD = hexC(0x9A6A36), furL = hexC(0xE8B878)
        for (x, off) in [(5, k), (8, 1 - k), (14, k), (17, 1 - k)] { im.fill(x, 11 + off, 2, 4 - off, furD) }
        im.ellipse(11, 9, 8, 4.5) { dx, dy in dy < -0.3 ? furL : (dx > 0.5 ? furD : fur) }
        im.ellipse(18, 6, 4, 3.6) { dx, _ in dx < 0 ? furL : fur }
        im.fill(21, 7, 1, 1, hexC(0x2A1E1A))
        im.fill(16, 2, 2, 3, furD)
        im.set(19, 5, hexC(0x2A1E1A))
        im.line(3, 7, 1, 3 + k, furD)
        im.fill(13, 7, 3, 1, hexC(0xD04040))
        im.outline(0.5)
        return dir == 3 ? im.flippedX() : im
    }

    // MARK: Items and pickups (16 x 16)

    enum Item: String, CaseIterable, Codable {
        case axe, lantern, canteen, key, lure, supplies, radio
    }

    static func icon(_ item: Item, full: Bool = false) -> Img {
        var im = Img(16, 16)
        switch item {
        case .axe:
            im.line(4, 14, 11, 3, hexC(0x8A5E36), thick: 2); im.line(4, 14, 11, 3, hexC(0xA87A4A))
            im.ellipse(12, 4, 4, 3.5) { dx, _ in dx > 0 ? hexC(0xB8BCC4) : hexC(0xE4E8EE) }
            im.fill(9, 2, 3, 5, hexC(0x6A6E78))
        case .lantern:
            im.fill(5, 4, 6, 9, hexC(0x3A3A3E)); im.fill(6, 5, 4, 7, full ? hexC(0xFFE08A) : hexC(0xB8A070))
            im.fill(4, 12, 8, 2, hexC(0x2A2A2E)); im.fill(5, 2, 6, 2, hexC(0x2A2A2E)); im.fill(7, 0, 2, 2, hexC(0x5A5A60))
            if full { im.set(7, 7, hexC(0xFFFFFF)) }
        case .canteen:
            im.ellipse(8, 9, 6, 6) { dx, dy in dx * dx + dy * dy > 0.7 ? hexC(0x5A6A4A) : (full ? hexC(0x8AD8E8) : hexC(0x8A9A7A)) }
            im.fill(7, 1, 3, 3, hexC(0x3A3A3E))
            if full { im.set(6, 7, hexC(0xFFFFFF)) }
        case .key:
            im.ellipse(5, 6, 3.5, 3.5) { dx, dy in dx * dx + dy * dy < 0.3 ? nil : hexC(0xC8A848) }
            im.fill(8, 5, 7, 2, hexC(0xC8A848)); im.fill(12, 7, 2, 3, hexC(0xC8A848)); im.fill(14, 7, 1, 2, hexC(0xA88830))
        case .lure:
            im.ellipse(8, 7, 5, 3) { dx, _ in dx < 0 ? hexC(0xE8E8F0) : hexC(0xB0B8C8) }
            im.set(5, 6, hexC(0x2A2A2A)); im.fill(9, 6, 3, 1, hexC(0xD04040))
            im.line(12, 9, 14, 12, hexC(0x9A9AA0)); im.line(2, 7, 0, 4, hexC(0x9A9AA0))
        case .supplies:
            im.fill(2, 4, 12, 10, hexC(0xB08A5A)); im.fill(2, 4, 12, 2, hexC(0xD0AA78)); im.fill(7, 4, 2, 10, hexC(0x8A6440))
        case .radio:
            im.fill(5, 4, 7, 11, hexC(0x3C4A40)); im.fill(6, 5, 5, 3, hexC(0x8FD18A)); im.fill(10, 0, 1, 4, hexC(0x2A2A2E))
        }
        im.outline(0.45)
        return im
    }

    static func heart(_ kind: Int) -> Img {
        // kind: 0 empty, 1 half, 2 full
        var im = Img(13, 12)
        let rows = ["..XXX.XXX..", ".XXXXXXXXX.", "XXXXXXXXXXX", "XXXXXXXXXXX", "XXXXXXXXXXX", ".XXXXXXXXX.", "..XXXXXXX..", "...XXXXX...", "....XXX....", ".....X....."]
        for (y, r) in rows.enumerated() {
            for (x, ch) in r.enumerated() where ch == "X" {
                let filled = kind == 2 || (kind == 1 && x <= 5)
                var c = filled ? hexC(0xE0383E) : hexC(0x4A2E34)
                if filled && y <= 2 && x >= 1 && x <= 3 { c = hexC(0xFF9A9A) }
                if filled && (y >= 6 || x >= 9) { c = hexC(0xB0242C) }
                im.set(x + 1, y + 1, c)
            }
        }
        im.outline(0.4, fixed: hexC(0x1A0E12))
        return im
    }

    static func page() -> Img {
        var im = Img(14, 16)
        im.fill(1, 1, 12, 14, hexC(0xF0E6CC)); im.fill(1, 1, 12, 1, hexC(0xFFF8E8))
        for y in stride(from: 4, to: 14, by: 2) { im.fill(3, y, 8 - (y % 4 == 0 ? 2 : 0), 1, hexC(0x7A6A58)) }
        im.fill(10, 1, 3, 3, hexC(0xD0C4A8))
        im.outline(0.5)
        return im
    }

    static func heartseed() -> Img {
        var im = Img(14, 16)
        im.ellipse(7, 9, 5, 6) { dx, dy in
            let l = -dx * 0.5 - dy * 0.5
            return l > 0.4 ? hexC(0xC8F0A0) : (l > -0.1 ? hexC(0x6AC060) : hexC(0x3A8040))
        }
        im.line(7, 3, 9, 0, hexC(0x5A9A48)); im.fill(9, 0, 3, 2, hexC(0x8AD070))
        im.set(5, 7, hexC(0xFFFFFF))
        im.outline(0.45)
        return im
    }

    static func smallHeart() -> Img {
        var im = Img(9, 8)
        let rows = [".XX.XX.", "XXXXXXX", "XXXXXXX", ".XXXXX.", "..XXX..", "...X..."]
        for (y, r) in rows.enumerated() { for (x, ch) in r.enumerated() where ch == "X" { im.set(x + 1, y + 1, y == 1 && x == 1 ? hexC(0xFFB0B0) : hexC(0xE0383E)) } }
        im.outline(0.4, fixed: hexC(0x1A0E12))
        return im
    }
}
