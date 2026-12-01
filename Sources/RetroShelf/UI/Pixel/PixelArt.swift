import Foundation

/// Pixel-art cartridges, one silhouette per console family.
enum CartArt {
    struct Rect { var x, y, w, h: Int }

    static func size(_ style: CartStyle) -> (w: Int, h: Int) {
        switch style {
        case .shelfOriginal, .tallGray: (32, 42)
        case .wideGray: (40, 34)
        case .blackCart: (32, 40)
        case .smallSquare: (28, 31)
        case .smallWide: (36, 24)
        case .ridgedWide: (38, 34)
        case .discCase: (36, 36)
        case .pcb: (40, 30)
        case .hucard: (28, 34)
        case .woodgrain: (30, 36)
        }
    }

    static func label(_ style: CartStyle) -> Rect {
        switch style {
        case .shelfOriginal: Rect(x: 4, y: 8, w: 24, h: 22)
        case .tallGray: Rect(x: 4, y: 9, w: 24, h: 22)
        case .wideGray: Rect(x: 7, y: 11, w: 26, h: 18)
        case .blackCart: Rect(x: 4, y: 3, w: 24, h: 22)
        case .smallSquare: Rect(x: 4, y: 7, w: 20, h: 16)
        case .smallWide: Rect(x: 6, y: 3, w: 24, h: 15)
        case .ridgedWide: Rect(x: 8, y: 11, w: 22, h: 17)
        case .discCase: Rect(x: 5, y: 2, w: 29, h: 32)
        case .pcb: Rect(x: 7, y: 2, w: 26, h: 15)
        case .hucard: Rect(x: 4, y: 3, w: 20, h: 20)
        case .woodgrain: Rect(x: 4, y: 4, w: 22, h: 18)
        }
    }

    static func bodyColor(_ entry: GameEntry) -> UInt32 {
        if entry.isNative {
            let hues: [Double] = [0.0, 0.58, 0.33, 0.78, 0.08, 0.5, 0.14, 0.92, 0.66, 0.42, 0.25]
            let i = NativeGames.all.firstIndex { $0.id == entry.nativeID } ?? Int(stableHash(entry.id) % 10)
            return hsv(hues[i % hues.count], 0.48, 0.82)
        }
        return C(Systems.info(entry.system).colorHex)
    }

    /// Draws a cartridge with its top-left at (x, y). `thumb` must match the label size.
    static func draw(_ fb: Framebuffer, _ entry: GameEntry, _ x: Int, _ y: Int, thumb: [UInt32]?) {
        let system = Systems.info(entry.system)
        let style = system.style
        let (w, h) = size(style)
        let body = bodyColor(entry)
        let light = mix(body, C(0xFFFFFF), 0.35), dark = dim(body, 0.6), line = dim(body, 0.35)
        let accent = C(system.accentHex)

        switch style {
        case .shelfOriginal:
            fb.cutRect(x, y, w, h, line, cut: 2)
            fb.cutRect(x + 1, y + 1, w - 2, h - 2, body, cut: 1)
            fb.fill(x + 2, y + 1, w - 4, 1, light); fb.fill(x + 1, y + 2, 1, h - 5, light)
            fb.fill(x + 2, y + h - 2, w - 4, 1, dark)
            for k in 0..<4 { fb.fill(x + 5 + k * 6, y + 3, 4, 2, dark) }
            fb.fill(x + 6, y + 33, w - 12, 1, dark); fb.fill(x + 6, y + 35, w - 12, 1, dark); fb.fill(x + 6, y + 37, w - 12, 1, dark)
        case .tallGray:
            fb.bevel(x, y, w, h, body, light, line)
            for k in 0..<3 { fb.fill(x + 3, y + 2 + k * 2, w - 6, 1, dark) }
            for k in 0..<5 { fb.fill(x + 7 + k * 4, y + 34, 1, 6, dark) }
        case .wideGray:
            fb.cutRect(x, y, w, h, line, cut: 5)
            fb.cutRect(x + 1, y + 1, w - 2, h - 2, body, cut: 4)
            fb.fill(x + 5, y + 1, w - 10, 1, light)
            fb.fill(x + 3, y + 7, 1, 8, dark); fb.fill(x + w - 4, y + 7, 1, 8, dark)
        case .blackCart:
            fb.bevel(x, y, w, h, body, mix(body, C(0xFFFFFF), 0.18), C(0x000000), cut: 1)
            for k in 0..<5 { fb.fill(x + 4, y + 28 + k * 2, w - 8, 1, mix(body, C(0xFFFFFF), 0.1)) }
            fb.fill(x + 10, y + h - 3, w - 20, 1, accent)
        case .smallSquare:
            for row in 0..<h {
                let notch = max(0, 5 - row)
                fb.fill(x, y + row, w - notch, 1, line)
                if row > 0 && row < h - 1 { fb.fill(x + 1, y + row, w - notch - 2, 1, body) }
            }
            fb.fill(x + 1, y + 1, w - 7, 1, light)
            fb.fill(x + 3, y + 2, w - 9, 1, dark); fb.fill(x + 3, y + 4, w - 9, 1, dark)
            fb.fill(x + w / 2 - 2, y + h - 5, 5, 1, dark); fb.fill(x + w / 2 - 1, y + h - 4, 3, 1, dark); fb.set(x + w / 2, y + h - 3, dark)
        case .smallWide:
            fb.bevel(x, y, w, h, body, light, line, cut: 2)
            fb.fill(x + 4, y + h - 3, 6, 2, dark); fb.fill(x + w - 10, y + h - 3, 6, 2, dark)
        case .ridgedWide:
            for row in 0..<h {
                let inset = row < 5 ? 5 - row : 0
                fb.fill(x + inset, y + row, w - inset * 2, 1, row == 0 ? line : body)
                fb.set(x + inset, y + row, line); fb.set(x + w - 1 - inset, y + row, line)
            }
            fb.fill(x, y + h - 1, w, 1, line)
            fb.fill(x + 6, y + 1, w - 12, 1, light)
            for k in 0..<6 { fb.fill(x + 2, y + 8 + k * 3, 3, 1, dark); fb.fill(x + w - 5, y + 8 + k * 3, 3, 1, dark) }
        case .discCase:
            fb.fill(x, y, w, h, C(0x0E0E12))
            fb.rect(x, y, w, h, C(0x9A9AA8))
            fb.fill(x + 1, y + 1, 3, h - 2, C(0x26262E))
        case .pcb:
            fb.bevel(x, y, w, h, body, mix(body, C(0xFFFFFF), 0.25), dim(body, 0.4))
            for k in 0..<3 { fb.fill(x + 6 + k * 10, y + 19, 7, 4, C(0x141414)); fb.set(x + 7 + k * 10, y + 19, C(0x8A8A8A)) }
            for k in 0..<5 { fb.fill(x + 3 + k * 7, y + 24, 5, 1, dim(body, 0.75)) }
            for k in 0..<9 { fb.fill(x + 3 + k * 4, y + h - 3, 2, 3, C(0xE9B44C)) }
        case .hucard:
            fb.bevel(x, y, w, h, body, C(0xFFFFFF), dim(body, 0.7), cut: 2)
            for k in 0..<6 { fb.fill(x + 4 + k * 3, y + h - 7, 2, 4, C(0xC9A43A)) }
        case .woodgrain:
            fb.bevel(x, y, w, h, body, mix(body, C(0xFFFFFF), 0.2), C(0x000000), cut: 1)
            fb.rect(x + 3, y + 3, w - 6, 20, accent)
            for k in 0..<4 { fb.fill(x + 4, y + 26 + k * 2, w - 8, 1, mix(body, C(0xFFFFFF), 0.12)) }
        }

        // Label
        let l = label(style)
        if let thumb, thumb.count == l.w * l.h {
            fb.blit(thumb, l.w, l.h, x + l.x, y + l.y)
        } else {
            generatedLabel(fb, entry, x + l.x, y + l.y, l.w, l.h)
        }
        if style != .discCase {
            fb.rect(x + l.x - 1, y + l.y - 1, l.w + 2, l.h + 2, dim(body, 0.45))
            fb.fill(x + l.x, y + l.y, l.w, 1, mix(fb.get(x + l.x, y + l.y), C(0xFFFFFF), 0.4))
        } else {
            // Jewel-case shine
            for k in 0..<8 { fb.blend(x + w - 10 + k, y + 2 + k, C(0xFFFFFF), 0.35) }
        }
    }

    /// Procedural label art for games we have no screenshot for yet.
    static func generatedLabel(_ fb: Framebuffer, _ entry: GameEntry, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        let hash = stableHash(entry.title)
        let hue = Double(hash % 360) / 360
        let a = hsv(hue, 0.55, 0.75), b = hsv(hue + 0.08, 0.7, 0.38)
        fb.ditherGradient(x, y, w, h, [a, mix(a, b, 0.5), b])
        var rng = SeededRNG(hash)
        for k in 0..<(w / 3) {
            let hh = Int.random(in: 1...max(2, h / 3), using: &rng)
            fb.fill(x + k * 3, y + h - hh, 3, hh, dim(b, 0.6))
        }
        let initial = String(PixelFont.sanitize(entry.title).trimmingCharacters(in: .whitespaces).prefix(1))
        fb.textCentered(initial.isEmpty ? "?" : initial, x + w / 2 + 1, y + h / 2 - 5, C(0x000000))
        fb.textCentered(initial.isEmpty ? "?" : initial, x + w / 2, y + h / 2 - 6, C(0xFFFFFF))
    }
}

/// Larger props: CRT TV, arcade cabinet, console, icons.
enum Props {
    struct Rect { var x, y, w, h: Int }

    /// Wooden CRT TV. Returns the screen rectangle (where the preview goes).
    @discardableResult
    static func tv(_ fb: Framebuffer, _ x: Int, _ y: Int, screenW: Int, screenH: Int, led: Bool) -> Rect {
        let w = screenW + 36, h = screenH + 14
        // Antenna
        let ax = x + w / 2
        fb.line(ax, y - 2, ax - 12, y - 18, C(0x9A9AA6)); fb.line(ax + 1, y - 2, ax + 14, y - 16, C(0x9A9AA6))
        fb.fill(ax - 13, y - 20, 3, 3, C(0x5A5A66)); fb.fill(ax + 13, y - 18, 3, 3, C(0x5A5A66))
        fb.cutRect(ax - 6, y - 4, 13, 5, C(0x2A2630), cut: 2)
        // Case
        fb.cutRect(x, y, w, h, Wood.deep, cut: 3)
        fb.cutRect(x + 1, y + 1, w - 2, h - 2, Wood.mid, cut: 2)
        fb.fill(x + 3, y + 1, w - 6, 1, Wood.hi)
        for k in stride(from: 5, to: h - 3, by: 4) { fb.ditherFill(x + 2, y + k, w - 4, 1, Wood.mid, Wood.dark, 0.35) }
        fb.fill(x + 3, y + h - 2, w - 6, 1, Wood.dark)
        // Screen bezel
        let sx = x + 6, sy = y + 6
        fb.cutRect(sx - 3, sy - 3, screenW + 6, screenH + 6, C(0x17141C), cut: 3)
        fb.cutOutline(sx - 3, sy - 3, screenW + 6, screenH + 6, C(0x3A3542), cut: 3)
        fb.fill(sx, sy, screenW, screenH, C(0x050507))
        // Control column
        let cx = x + w - 15
        for (i, ky) in [y + 9, y + 23].enumerated() {
            fb.circle(cx + 4, ky + 4, 5, C(0x1E1B24)); fb.circle(cx + 4, ky + 4, 4, C(0x5A5664))
            fb.set(cx + 3, ky + 2, C(0x9A96A6)); fb.line(cx + 4, ky + 4, cx + 4 + (i == 0 ? 0 : 3), ky + 1, C(0x1E1B24))
        }
        for k in 0..<5 { fb.fill(cx, y + 37 + k * 3, 9, 1, Wood.deep) }
        fb.fill(cx + 3, y + h - 8, 3, 2, led ? C(0xFF4A3A) : C(0x4A1A16))
        // Legs
        fb.fill(x + 8, y + h, 5, 4, Wood.deep); fb.fill(x + w - 13, y + h, 5, 4, Wood.deep)
        return Rect(x: sx, y: sy, w: screenW, h: screenH)
    }

    /// Arcade cabinet front. Returns the screen rectangle.
    @discardableResult
    static func cabinet(_ fb: Framebuffer, _ x: Int, _ y: Int, screenW: Int, screenH: Int, title: String, p: MenuPalette, t: Double) -> Rect {
        let w = screenW + 24
        let marqueeH = 18, panelH = 26
        let h = marqueeH + screenH + 16 + panelH
        // Side glow
        fb.cutRect(x - 2, y - 2, w + 4, h + 4, dim(p.accent, 0.5), cut: 3)
        fb.cutRect(x, y, w, h, C(0x0A0614), cut: 2)
        // Marquee
        fb.ditherGradient(x + 3, y + 3, w - 6, marqueeH - 4, [C(0x2A0A44), C(0x5A1460)])
        let flick = Int(t * 7) % 29 == 0
        let label = PixelFont.fit(title, maxWidth: w - 14)
        fb.textCentered(label, x + w / 2 + 1, y + 6, p.shadow)
        fb.textCentered(label, x + w / 2, y + 5, flick ? p.textDim : p.highlight)
        fb.fill(x + 3, y + marqueeH - 1, w - 6, 1, p.accent)
        // Screen bezel
        let sx = x + 12, sy = y + marqueeH + 8
        fb.cutRect(sx - 4, sy - 4, screenW + 8, screenH + 8, C(0x000000), cut: 3)
        fb.cutOutline(sx - 5, sy - 5, screenW + 10, screenH + 10, p.accent2, cut: 3)
        fb.fill(sx, sy, screenW, screenH, C(0x020203))
        // Control panel
        let py = sy + screenH + 8
        fb.ditherGradient(x + 3, py, w - 6, panelH - 3, [C(0x3A1458), C(0x1E0A33)])
        fb.fill(x + 3, py, w - 6, 1, p.accent2)
        let jx = x + 26, jy = py + 13
        fb.fill(jx - 1, jy - 7, 3, 8, C(0x9A9AA6)); fb.circle(jx, jy - 8, 3, p.accent); fb.set(jx - 1, jy - 9, C(0xFFFFFF))
        fb.cutRect(jx - 6, jy + 1, 13, 4, C(0x000000), cut: 1)
        for (i, c) in [p.accent, p.highlight, p.accent2].enumerated() {
            let bx = x + w / 2 + 4 + i * 14
            fb.circle(bx, jy, 4, dim(c, 0.5)); fb.circle(bx, jy - 1, 4, c); fb.set(bx - 2, jy - 3, C(0xFFFFFF))
        }
        return Rect(x: sx, y: sy, w: screenW, h: screenH)
    }

    /// The home console used in the boot animation.
    static func console(_ fb: Framebuffer, _ cx: Int, _ y: Int, led: Bool) {
        let w = 130, h = 42, x = cx - w / 2
        fb.cutRect(x + 3, y + 3, w, h, C(0x000000), cut: 3)
        fb.bevel(x, y, w, h, C(0xB8B4C2), C(0xE2DEEA), C(0x6E6A7A), cut: 3)
        fb.cutRect(x + 30, y + 4, 70, 7, C(0x1E1B24), cut: 1)
        fb.fill(x + 32, y + 6, 66, 2, C(0x000000))
        fb.fill(x + 4, y + 16, w - 8, 1, C(0x8E8A9A))
        fb.text("RETROSHELF", x + 8, y + 24, C(0x4A4656))
        fb.fill(x + 82, y + 25, 4, 4, led ? C(0xFF3A2A) : C(0x4A1A16))
        if led { fb.blend(x + 81, y + 24, C(0xFF3A2A), 0.5); fb.blend(x + 86, y + 29, C(0xFF3A2A), 0.5) }
        fb.cutRect(x + 92, y + 23, 15, 8, C(0x4A4656), cut: 1); fb.cutRect(x + 110, y + 23, 15, 8, C(0x4A4656), cut: 1)
    }

    // MARK: Glyphs

    enum Face { case bottom, right, left, top }

    /// Controller face-button diamond with one button lit (layout-neutral across pad brands).
    static func faceButton(_ fb: Framebuffer, _ x: Int, _ y: Int, _ which: Face, on: UInt32, off: UInt32) {
        let spots: [(Face, Int, Int)] = [(.top, 3, 0), (.left, 0, 3), (.right, 6, 3), (.bottom, 3, 6)]
        for (f, dx, dy) in spots {
            let c = f == which ? on : off
            fb.fill(x + dx, y + dy + 1, 3, 1, c); fb.fill(x + dx + 1, y + dy, 1, 3, c)
            if f == which { fb.set(x + dx + 1, y + dy + 1, on) }
        }
    }

    /// Keyboard keycap with a label; returns its width.
    @discardableResult
    static func keyCap(_ fb: Framebuffer, _ x: Int, _ y: Int, _ label: String, fg: UInt32, bg: UInt32) -> Int {
        let w = PixelFont.width(label) + 6
        fb.cutRect(x, y, w, 11, fg, cut: 1)
        fb.fill(x + 1, y + 1, w - 2, 8, bg)
        fb.text(label, x + 3, y + 2, fg)
        return w
    }

    static let star = Sprite(["...#...", "..###..", "#######", ".#####.", "..###..", ".##.##.", "##...##"], ["#": C(0xFFD23F)])
    static let heart = Sprite([".##.##.", "#######", "#######", ".#####.", "..###..", "...#..."], ["#": C(0xFF4A5A)])
    static let arrowDown = Sprite(["#######", ".#####.", "..###..", "...#..."], ["#": C(0xFFFFFF)])
    static let arrowRight = Sprite(["#...", "##..", "###.", "####", "###.", "##..", "#..."], ["#": C(0xFFFFFF)])
    static let pad = Sprite([".#########.", "##.#####..#", "#...###.#.#", "##.#####..#", "###########", "##.......##"],
                            ["#": C(0xFFFFFF)])
    static let keyboard = Sprite(["###########", "#.#.#.#.#.#", "###########", "#.#.....#.#", "###########"], ["#": C(0xFFFFFF)])
    static let coin = Sprite(["..####..", ".#YYYY#.", "#YYWYYY#", "#YWYYYY#", "#YYYYYY#", "#YYYYYY#", ".#YYYY#.", "..####.."],
                             ["#": C(0xB8860B), "Y": C(0xFFD23F), "W": C(0xFFFFFF)])
}
