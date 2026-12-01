import Foundation

/// Per-theme colors for the pixel menus. Every color the menu draws comes from here.
struct MenuPalette {
    let bg: [UInt32]          // background gradient stops (top → bottom)
    let text, textDim, accent, accent2, highlight, shadow: UInt32
    let boxFill, boxBorder, boxInner, boxText, boxTextDim: UInt32
    let cursor: UInt32

    static let shelf = MenuPalette(
        bg: [C(0x2E2038), C(0x271B30), C(0x1C1324)],
        text: C(0xF4E6C8), textDim: C(0xB9A383), accent: C(0xCF4A3C), accent2: C(0xE9B44C), highlight: C(0xFFF8E8), shadow: C(0x120B16),
        boxFill: C(0xF4E6C8), boxBorder: C(0x3D2418), boxInner: C(0xD9C29C), boxText: C(0x3D2418), boxTextDim: C(0x8A6A4E),
        cursor: C(0xCF4A3C))

    static let arcade = MenuPalette(
        bg: [C(0x0B0614), C(0x1D0B38), C(0x3C0F5C), C(0x6A1468)],
        text: C(0xFFFFFF), textDim: C(0xB39DDB), accent: C(0xFF4FA3), accent2: C(0x38E8FF), highlight: C(0xFFD23F), shadow: C(0x05020A),
        boxFill: C(0x140A2A), boxBorder: C(0xFF4FA3), boxInner: C(0x4A1E6E), boxText: C(0xFFFFFF), boxTextDim: C(0xB39DDB),
        cursor: C(0xFFD23F))

    static func of(_ theme: Theme) -> MenuPalette { theme == .shelf ? .shelf : .arcade }
}

/// Cozy wood + paper colors for shelf art.
enum Wood {
    static let hi = C(0xD69A5C), base = C(0xA8693A), mid = C(0x7D4A28), dark = C(0x4D2C18), deep = C(0x2B170D)
    static let back = C(0x3A2216), backLine = C(0x2F1B11)
}

extension Framebuffer {
    static let bayer: [Int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

    @inline(__always) static func ditherOn(_ x: Int, _ y: Int, _ level: Double) -> Bool {
        Double(bayer[(y & 3) * 4 + (x & 3)]) + 0.5 < level * 16
    }

    /// Fills with `a`, sprinkling `b` in an ordered-dither pattern (level 0...1 = amount of b).
    func ditherFill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ a: UInt32, _ b: UInt32, _ level: Double) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 { for xx in x0..<x1 { pixels[yy * width + xx] = Framebuffer.ditherOn(xx, yy, level) ? b : a } }
    }

    /// Vertical gradient through palette stops using ordered dithering (no smooth blends).
    func ditherGradient(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ stops: [UInt32]) {
        guard h > 0, stops.count > 1 else { fill(x, y, w, h, stops.first ?? 0); return }
        let x0 = max(0, x), x1 = min(width, x + w)
        for yy in max(0, y)..<min(height, y + h) {
            let t = Double(yy - y) / Double(max(1, h - 1)) * Double(stops.count - 1)
            let i = min(stops.count - 2, Int(t)), f = t - Double(i)
            for xx in x0..<x1 { pixels[yy * width + xx] = Framebuffer.ditherOn(xx, yy, f) ? stops[i + 1] : stops[i] }
        }
    }

    /// Dissolves toward a color using the dither pattern (0 = untouched, 1 = solid).
    func ditherOverlay(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32, _ level: Double) {
        guard level > 0 else { return }
        let x0 = max(0, x), y0 = max(0, y), x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 { for xx in x0..<x1 where Framebuffer.ditherOn(xx, yy, level) { pixels[yy * width + xx] = c } }
    }

    /// Multiplies a region toward black (used for dimming behind dialogs).
    func darken(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ f: Double) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 { for xx in x0..<x1 { pixels[yy * width + xx] = dim(pixels[yy * width + xx], f) } }
    }

    /// Rectangle with `cut` pixels removed at each corner (pixel-art rounding).
    func cutRect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32, cut: Int = 1) {
        guard w > 0, h > 0 else { return }
        for row in 0..<h {
            let fromTop = row, fromBottom = h - 1 - row
            let inset = max(0, cut - min(fromTop, fromBottom))
            fill(x + inset, y + row, w - inset * 2, 1, c)
        }
    }

    /// Outline of a cut-corner rectangle.
    func cutOutline(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32, cut: Int = 1) {
        fill(x + cut, y, w - cut * 2, 1, c); fill(x + cut, y + h - 1, w - cut * 2, 1, c)
        fill(x, y + cut, 1, h - cut * 2, c); fill(x + w - 1, y + cut, 1, h - cut * 2, c)
        if cut > 1 {
            for k in 1..<cut {
                set(x + cut - k, y + k, c); set(x + w - 1 - cut + k, y + k, c)
                set(x + cut - k, y + h - 1 - k, c); set(x + w - 1 - cut + k, y + h - 1 - k, c)
            }
        }
    }

    /// Filled block with a 1px light top-left and dark bottom-right edge.
    func bevel(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ base: UInt32, _ light: UInt32, _ dark: UInt32, cut: Int = 0) {
        cutRect(x, y, w, h, dark, cut: cut)
        cutRect(x, y, w - 1, h - 1, light, cut: cut)
        cutRect(x + 1, y + 1, w - 2, h - 2, base, cut: max(0, cut - 1))
    }

    /// Classic menu window: border, inner line, filled body.
    func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ p: MenuPalette, shadow: Bool = true) {
        if shadow { cutRect(x + 2, y + 2, w, h, p.shadow, cut: 2) }
        cutRect(x, y, w, h, p.boxBorder, cut: 2)
        cutRect(x + 1, y + 1, w - 2, h - 2, p.boxFill, cut: 1)
        cutOutline(x + 2, y + 2, w - 4, h - 4, p.boxInner, cut: 1)
    }

    func blit(_ src: [UInt32], _ sw: Int, _ sh: Int, _ x: Int, _ y: Int) {
        for sy in 0..<sh {
            let py = y + sy
            guard py >= 0, py < height else { continue }
            for sx in 0..<sw {
                let px = x + sx
                guard px >= 0, px < width else { continue }
                let c = src[sy * sw + sx]
                if c != 0 { pixels[py * width + px] = c }
            }
        }
    }

    /// Nearest-neighbor scaled copy (integer factor).
    func blitScaled(_ src: Framebuffer, _ sx: Int, _ sy: Int, _ sw: Int, _ sh: Int, _ x: Int, _ y: Int, scale: Int, transparent: UInt32? = nil) {
        for yy in 0..<sh { for xx in 0..<sw {
            let c = src.get(sx + xx, sy + yy)
            if c == transparent { continue }
            fill(x + xx * scale, y + yy * scale, scale, scale, c)
        } }
    }

    func copy(from other: Framebuffer) {
        if other.width == width && other.height == height { pixels = other.pixels }
    }

    // MARK: Text

    func textOutlined(_ s: String, _ x: Int, _ y: Int, _ c: UInt32, outline: UInt32, scale: Int = 1) {
        for (dx, dy) in [(-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (1, 1), (-1, 1), (1, -1)] {
            text(s, x + dx, y + dy, outline, scale: scale)
        }
        text(s, x, y, c, scale: scale)
    }

    /// Draws text clipped to `maxWidth` with an ellipsis.
    func textFit(_ s: String, _ x: Int, _ y: Int, _ c: UInt32, maxWidth: Int, scale: Int = 1, shadow: UInt32? = nil) {
        text(PixelFont.fit(s, maxWidth: maxWidth, scale: scale), x, y, c, scale: scale, shadow: shadow)
    }

    /// Word-wrapped text; returns the number of lines drawn.
    @discardableResult
    func textWrapped(_ s: String, _ x: Int, _ y: Int, _ c: UInt32, maxWidth: Int, maxLines: Int, scale: Int = 1, lineHeight: Int? = nil, shadow: UInt32? = nil) -> Int {
        let lines = PixelFont.wrap(s, maxWidth: maxWidth, scale: scale, maxLines: maxLines)
        let lh = lineHeight ?? 9 * scale
        for (i, l) in lines.enumerated() { text(l, x, y + i * lh, c, scale: scale, shadow: shadow) }
        return lines.count
    }
}

extension PixelFont {
    /// Uppercases, strips accents and drops characters the font doesn't have.
    static func sanitize(_ s: String) -> String {
        let folded = s.applyingTransform(.stripDiacritics, reverse: false) ?? s
        return String(folded.uppercased().map { glyphs[$0] != nil ? $0 : ($0 == "\u{2019}" ? "'" : " ") })
    }

    static func fit(_ s: String, maxWidth: Int, scale: Int = 1) -> String {
        let clean = sanitize(s)
        let maxChars = max(1, (maxWidth / scale + 1) / 6)
        if clean.count <= maxChars { return clean }
        return String(clean.prefix(max(1, maxChars - 2))).trimmingCharacters(in: .whitespaces) + ".."
    }

    static func wrap(_ s: String, maxWidth: Int, scale: Int = 1, maxLines: Int) -> [String] {
        let maxChars = max(1, (maxWidth / scale + 1) / 6)
        var lines: [String] = []
        var current = ""
        for word in sanitize(s).split(separator: " ") {
            let w = String(word)
            if current.isEmpty { current = w }
            else if current.count + 1 + w.count <= maxChars { current += " " + w }
            else { lines.append(current); current = w }
        }
        if !current.isEmpty { lines.append(current) }
        if lines.count > maxLines {
            lines = Array(lines.prefix(maxLines))
            lines[maxLines - 1] = fit(lines[maxLines - 1] + " ...", maxWidth: maxWidth, scale: scale)
        }
        return lines.map { $0.count > maxChars ? fit($0, maxWidth: maxWidth, scale: scale) : $0 }
    }
}
