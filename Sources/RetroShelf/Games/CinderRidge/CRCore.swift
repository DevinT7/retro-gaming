import Foundation
import CoreText
import AppKit

// Cinder Ridge rendering foundation: sprite images, fast canvas drawing, noise and text.

// MARK: - Color helpers

@inline(__always) func cr(_ c: UInt32) -> Int { Int((c >> 16) & 0xFF) }
@inline(__always) func cg(_ c: UInt32) -> Int { Int((c >> 8) & 0xFF) }
@inline(__always) func cb(_ c: UInt32) -> Int { Int(c & 0xFF) }

/// Fast integer mix: t in 0...256.
@inline(__always) func lerpC(_ a: UInt32, _ b: UInt32, _ t: Int) -> UInt32 {
    let t = t < 0 ? 0 : (t > 256 ? 256 : t), u = 256 - t
    let r = (cr(a) * u + cr(b) * t) >> 8, g = (cg(a) * u + cg(b) * t) >> 8, bl = (cb(a) * u + cb(b) * t) >> 8
    return 0xFF00_0000 | UInt32(r) << 16 | UInt32(g) << 8 | UInt32(bl)
}

/// Multiplies brightness; f 1.0 = unchanged.
@inline(__always) func shade(_ c: UInt32, _ f: Double) -> UInt32 {
    rgb(Int(Double(cr(c)) * f), Int(Double(cg(c)) * f), Int(Double(cb(c)) * f))
}

func hexC(_ h: UInt32) -> UInt32 { 0xFF00_0000 | h }

// MARK: - Noise

enum Noise {
    @inline(__always) static func hash(_ x: Int, _ y: Int, _ seed: Int) -> UInt32 {
        var h = UInt32(truncatingIfNeeded: x &* 374_761_393 &+ y &* 668_265_263 &+ seed &* 2_147_483_647)
        h = (h ^ (h >> 13)) &* 1_274_126_177
        return h ^ (h >> 16)
    }

    /// White noise in 0..<1.
    @inline(__always) static func white(_ x: Int, _ y: Int, _ seed: Int) -> Double {
        Double(hash(x, y, seed) & 0xFFFF) / 65536.0
    }

    /// Smooth value noise in 0..1.
    static func value(_ x: Double, _ y: Double, _ seed: Int) -> Double {
        let xf = x.rounded(.down), yf = y.rounded(.down)
        let xi = Int(xf), yi = Int(yf)
        var tx = x - xf, ty = y - yf
        tx = tx * tx * (3 - 2 * tx); ty = ty * ty * (3 - 2 * ty)
        let a = white(xi, yi, seed), b = white(xi + 1, yi, seed)
        let c = white(xi, yi + 1, seed), d = white(xi + 1, yi + 1, seed)
        return (a + (b - a) * tx) + ((c + (d - c) * tx) - (a + (b - a) * tx)) * ty
    }

    static func fbm(_ x: Double, _ y: Double, _ seed: Int, octaves: Int = 3) -> Double {
        var sum = 0.0, amp = 0.5, f = 1.0, norm = 0.0
        for o in 0..<octaves {
            sum += value(x * f, y * f, seed &+ o &* 131) * amp
            norm += amp; amp *= 0.5; f *= 2.03
        }
        return sum / norm
    }
}

// MARK: - Image (sprite) with transparency

/// An RGBA-less sprite: 0 means transparent, anything else is an opaque pixel.
struct Img {
    let w: Int, h: Int
    var px: [UInt32]

    init(_ w: Int, _ h: Int) {
        self.w = max(1, w); self.h = max(1, h)
        px = [UInt32](repeating: 0, count: self.w * self.h)
    }

    @inline(__always) func get(_ x: Int, _ y: Int) -> UInt32 {
        (x >= 0 && y >= 0 && x < w && y < h) ? px[y * w + x] : 0
    }

    @inline(__always) mutating func set(_ x: Int, _ y: Int, _ c: UInt32) {
        if x >= 0, y >= 0, x < w, y < h { px[y * w + x] = c }
    }

    mutating func fill(_ x: Int, _ y: Int, _ fw: Int, _ fh: Int, _ c: UInt32) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(w, x + fw), y1 = min(h, y + fh)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 { for xx in x0..<x1 { px[yy * w + xx] = c } }
    }

    /// Filled ellipse. `color` gets the normalized offset (dx, dy in -1...1) so callers can shade.
    mutating func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ color: (Double, Double) -> UInt32?) {
        let x0 = max(0, Int((cx - rx).rounded(.down))), x1 = min(w - 1, Int((cx + rx).rounded(.up)))
        let y0 = max(0, Int((cy - ry).rounded(.down))), y1 = min(h - 1, Int((cy + ry).rounded(.up)))
        guard x0 <= x1, y0 <= y1 else { return }
        for y in y0...y1 {
            for x in x0...x1 {
                let dx = (Double(x) + 0.5 - cx) / rx, dy = (Double(y) + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1, let c = color(dx, dy) { px[y * w + x] = c }
            }
        }
    }

    mutating func ellipse(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, _ c: UInt32) {
        ellipse(cx, cy, rx, ry) { _, _ in c }
    }

    /// Lit sphere-like shading from the upper left.
    mutating func ball(_ cx: Double, _ cy: Double, _ rx: Double, _ ry: Double, light: UInt32, mid: UInt32, dark: UInt32, seed: Int = 0, speckle: Double = 0) {
        ellipse(cx, cy, rx, ry) { dx, dy in
            var l = 0.55 - dx * 0.35 - dy * 0.45 - (dx * dx + dy * dy) * 0.25
            if speckle > 0 { l += (Noise.white(Int(cx * 7 + dx * rx), Int(cy * 7 + dy * ry), seed) - 0.5) * speckle }
            if l > 0.62 { return light }
            if l > 0.25 { return mid }
            return dark
        }
    }

    mutating func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: UInt32, thick: Int = 1) {
        var x0 = x0, y0 = y0
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var err = dx + dy, n = 0
        while n < 2000 {
            n += 1
            if thick <= 1 { set(x0, y0, c) } else { fill(x0 - thick / 2, y0 - thick / 2, thick, thick, c) }
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x0 += sx }
            if e2 <= dx { err += dx; y0 += sy }
        }
    }

    /// Adds a 1 px outline around opaque pixels, colored by darkening the neighbor.
    mutating func outline(_ factor: Double = 0.38, fixed: UInt32? = nil) {
        var out = px
        for y in 0..<h {
            for x in 0..<w where px[y * w + x] == 0 {
                var n: UInt32 = 0
                if x > 0, px[y * w + x - 1] != 0 { n = px[y * w + x - 1] }
                else if x < w - 1, px[y * w + x + 1] != 0 { n = px[y * w + x + 1] }
                else if y > 0, px[(y - 1) * w + x] != 0 { n = px[(y - 1) * w + x] }
                else if y < h - 1, px[(y + 1) * w + x] != 0 { n = px[(y + 1) * w + x] }
                if n != 0 { out[y * w + x] = fixed ?? lerpC(shade(n, factor), hexC(0x1A1420), 90) }
            }
        }
        px = out
    }

    func flippedX() -> Img {
        var o = Img(w, h)
        for y in 0..<h { for x in 0..<w { o.px[y * w + x] = px[y * w + (w - 1 - x)] } }
        return o
    }

    /// Copies another image on top (opaque pixels only).
    mutating func stamp(_ s: Img, _ x: Int, _ y: Int, flip: Bool = false) {
        for sy in 0..<s.h {
            for sx in 0..<s.w {
                let c = s.px[sy * s.w + (flip ? s.w - 1 - sx : sx)]
                if c != 0 { set(x + sx, y + sy, c) }
            }
        }
    }

    /// Replaces colors.
    func recolor(_ map: [UInt32: UInt32]) -> Img {
        var o = self
        for i in 0..<o.px.count { if let r = map[o.px[i]] { o.px[i] = r } }
        return o
    }
}

// MARK: - CRCanvas (fast drawing into the framebuffer)

struct CRCanvas {
    let p: UnsafeMutablePointer<UInt32>
    let w: Int, h: Int

    @inline(__always) func set(_ x: Int, _ y: Int, _ c: UInt32) {
        if x >= 0, y >= 0, x < w, y < h { p[y * w + x] = c }
    }

    @inline(__always) func get(_ x: Int, _ y: Int) -> UInt32 {
        (x >= 0 && y >= 0 && x < w && y < h) ? p[y * w + x] : 0
    }

    @inline(__always) func blend(_ x: Int, _ y: Int, _ c: UInt32, _ a: Int) {
        if x >= 0, y >= 0, x < w, y < h { p[y * w + x] = lerpC(p[y * w + x], c, a) }
    }

    func clear(_ c: UInt32) { p.update(repeating: c, count: w * h) }

    func fill(_ x: Int, _ y: Int, _ fw: Int, _ fh: Int, _ c: UInt32) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(w, x + fw), y1 = min(h, y + fh)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 { (p + yy * w + x0).update(repeating: c, count: x1 - x0) }
    }

    /// Alpha fill, a in 0...256.
    func fillA(_ x: Int, _ y: Int, _ fw: Int, _ fh: Int, _ c: UInt32, _ a: Int) {
        if a >= 256 { fill(x, y, fw, fh, c); return }
        if a <= 0 { return }
        let x0 = max(0, x), y0 = max(0, y), x1 = min(w, x + fw), y1 = min(h, y + fh)
        guard x0 < x1, y0 < y1 else { return }
        let u = 256 - a, r = cr(c) * a, g = cg(c) * a, b = cb(c) * a
        for yy in y0..<y1 {
            var i = yy * w + x0
            for _ in x0..<x1 {
                let d = p[i]
                p[i] = 0xFF00_0000 | UInt32((cr(d) * u + r) >> 8) << 16 | UInt32((cg(d) * u + g) >> 8) << 8 | UInt32((cb(d) * u + b) >> 8)
                i += 1
            }
        }
    }

    /// Multiplies a rectangle's brightness, f in 0...256.
    func darken(_ x: Int, _ y: Int, _ fw: Int, _ fh: Int, _ f: Int) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(w, x + fw), y1 = min(h, y + fh)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            var i = yy * w + x0
            for _ in x0..<x1 {
                let d = p[i]
                p[i] = 0xFF00_0000 | UInt32((cr(d) * f) >> 8) << 16 | UInt32((cg(d) * f) >> 8) << 8 | UInt32((cb(d) * f) >> 8)
                i += 1
            }
        }
    }

    /// Soft elliptical shadow. strength 0...256 at the center.
    func shadow(_ cx: Int, _ cy: Int, _ rx: Int, _ ry: Int, _ strength: Int = 90) {
        guard rx > 0, ry > 0 else { return }
        let y0 = max(0, cy - ry), y1 = min(h - 1, cy + ry)
        guard y0 <= y1 else { return }
        for y in y0...y1 {
            let dy = Double(y - cy) / Double(ry)
            let span = (1 - dy * dy)
            if span <= 0 { continue }
            let sx = Int(Double(rx) * span.squareRoot())
            let x0 = max(0, cx - sx), x1 = min(w - 1, cx + sx)
            guard x0 <= x1 else { continue }
            for x in x0...x1 {
                let dx = Double(x - cx) / Double(rx)
                let d = dx * dx + dy * dy
                let k = 256 - Int(Double(strength) * (1 - d) * 1.15).clamped(0, strength)
                let i = y * w + x, c = p[i]
                p[i] = 0xFF00_0000 | UInt32((cr(c) * k) >> 8) << 16 | UInt32((cg(c) * k) >> 8) << 8 | UInt32((cb(c) * k) >> 8)
            }
        }
    }

    func circle(_ cx: Int, _ cy: Int, _ r: Int, _ c: UInt32, _ a: Int = 256) {
        guard r >= 0 else { return }
        for dy in -r...r {
            let span = Int((Double(r * r - dy * dy) + 0.5).squareRoot())
            if a >= 256 { fill(cx - span, cy + dy, span * 2 + 1, 1, c) } else { fillA(cx - span, cy + dy, span * 2 + 1, 1, c, a) }
        }
    }

    func ring(_ cx: Int, _ cy: Int, _ r: Int, _ c: UInt32, _ a: Int = 256) {
        var x = r, y = 0, err = 1 - r
        while x >= y {
            for (px, py) in [(x, y), (y, x), (-y, x), (-x, y), (-x, -y), (-y, -x), (y, -x), (x, -y)] { blend(cx + px, cy + py, c, a) }
            y += 1
            if err < 0 { err += 2 * y + 1 } else { x -= 1; err += 2 * (y - x) + 1 }
        }
    }

    func ellipseA(_ cx: Int, _ cy: Int, _ rx: Int, _ ry: Int, _ c: UInt32, _ a: Int) {
        guard rx > 0, ry > 0 else { return }
        for dy in -ry...ry {
            let t = 1 - Double(dy * dy) / Double(ry * ry)
            let span = Int(Double(rx) * max(0, t).squareRoot())
            fillA(cx - span, cy + dy, span * 2 + 1, 1, c, a)
        }
    }

    /// Soft radial glow (additive-ish), used for embers, fireflies and magic.
    func glow(_ cx: Int, _ cy: Int, _ r: Int, _ c: UInt32, _ a: Int) {
        guard r > 0 else { return }
        let y0 = max(0, cy - r), y1 = min(h - 1, cy + r), x0 = max(0, cx - r), x1 = min(w - 1, cx + r)
        guard y0 <= y1, x0 <= x1 else { return }
        let rr = Double(r * r)
        for y in y0...y1 {
            for x in x0...x1 {
                let d = Double((x - cx) * (x - cx) + (y - cy) * (y - cy)) / rr
                if d >= 1 { continue }
                let k = Int(Double(a) * (1 - d) * (1 - d))
                let i = y * w + x, o = p[i]
                p[i] = 0xFF00_0000 | UInt32(min(255, cr(o) + (cr(c) * k >> 8))) << 16 | UInt32(min(255, cg(o) + (cg(c) * k >> 8))) << 8
                    | UInt32(min(255, cb(o) + (cb(c) * k >> 8)))
            }
        }
    }

    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: UInt32, _ a: Int = 256) {
        var x0 = x0, y0 = y0
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var err = dx + dy, n = 0
        while n < 3000 {
            n += 1
            if a >= 256 { set(x0, y0, c) } else { blend(x0, y0, c, a) }
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x0 += sx }
            if e2 <= dx { err += dx; y0 += sy }
        }
    }

    func rect(_ x: Int, _ y: Int, _ fw: Int, _ fh: Int, _ c: UInt32, _ a: Int = 256) {
        fillA(x, y, fw, 1, c, a); fillA(x, y + fh - 1, fw, 1, c, a)
        fillA(x, y + 1, 1, fh - 2, c, a); fillA(x + fw - 1, y + 1, 1, fh - 2, c, a)
    }

    /// Rounded rectangle panel with alpha.
    func roundRect(_ x: Int, _ y: Int, _ fw: Int, _ fh: Int, _ r: Int, _ c: UInt32, _ a: Int = 256) {
        guard fw > 0, fh > 0 else { return }
        for row in 0..<fh {
            var inset = 0
            let dy = row < r ? r - row : (row >= fh - r ? row - (fh - r - 1) : 0)
            if dy > 0 { inset = r - Int((Double(r * r - dy * dy)).squareRoot().rounded()) }
            fillA(x + inset, y + row, fw - inset * 2, 1, c, a)
        }
    }

    // MARK: Sprites

    func blit(_ s: Img, _ x: Int, _ y: Int, flip: Bool = false) {
        let sy0 = max(0, -y), sy1 = min(s.h, h - y), sx0 = max(0, -x), sx1 = min(s.w, w - x)
        guard sy0 < sy1, sx0 < sx1 else { return }
        s.px.withUnsafeBufferPointer { src in
            for sy in sy0..<sy1 {
                let row = (y + sy) * w + x
                let srow = sy * s.w
                if flip {
                    for sx in sx0..<sx1 { let c = src[srow + s.w - 1 - sx]; if c != 0 { p[row + sx] = c } }
                } else {
                    for sx in sx0..<sx1 { let c = src[srow + sx]; if c != 0 { p[row + sx] = c } }
                }
            }
        }
    }

    /// Draws a sprite at partial opacity (a in 0...256).
    func blitA(_ s: Img, _ x: Int, _ y: Int, _ a: Int, flip: Bool = false) {
        if a >= 256 { blit(s, x, y, flip: flip); return }
        let sy0 = max(0, -y), sy1 = min(s.h, h - y), sx0 = max(0, -x), sx1 = min(s.w, w - x)
        guard sy0 < sy1, sx0 < sx1, a > 0 else { return }
        for sy in sy0..<sy1 {
            let row = (y + sy) * w + x, srow = sy * s.w
            for sx in sx0..<sx1 {
                let c = s.px[srow + (flip ? s.w - 1 - sx : sx)]
                if c != 0 { p[row + sx] = lerpC(p[row + sx], c, a) }
            }
        }
    }

    /// Draws a sprite with every pixel pulled toward `tint` (for hit flashes, silhouettes).
    func blitTint(_ s: Img, _ x: Int, _ y: Int, _ tint: UInt32, _ amount: Int, flip: Bool = false, alpha: Int = 256) {
        let sy0 = max(0, -y), sy1 = min(s.h, h - y), sx0 = max(0, -x), sx1 = min(s.w, w - x)
        guard sy0 < sy1, sx0 < sx1 else { return }
        for sy in sy0..<sy1 {
            let row = (y + sy) * w + x, srow = sy * s.w
            for sx in sx0..<sx1 {
                let c = s.px[srow + (flip ? s.w - 1 - sx : sx)]
                if c != 0 {
                    let t = lerpC(c, tint, amount)
                    p[row + sx] = alpha >= 256 ? t : lerpC(p[row + sx], t, alpha)
                }
            }
        }
    }

    /// Draws a sprite whose rows above `pivotRow` lean sideways (wind sway), up to `amount` px at the top.
    func blitSway(_ s: Img, _ x: Int, _ y: Int, amount: Double, pivotRow: Int, alpha: Int = 256, flip: Bool = false) {
        guard abs(amount) >= 0.5 else { blitA(s, x, y, alpha, flip: flip); return }
        for sy in 0..<s.h {
            let py = y + sy
            if py < 0 || py >= h { continue }
            let k = sy < pivotRow ? Double(pivotRow - sy) / Double(max(1, pivotRow)) : 0
            let off = Int((amount * k).rounded())
            let row = py * w, srow = sy * s.w
            for sx in 0..<s.w {
                let px = x + sx + off
                if px < 0 || px >= w { continue }
                let c = s.px[srow + (flip ? s.w - 1 - sx : sx)]
                if c != 0 { p[row + px] = alpha >= 256 ? c : lerpC(p[row + px], c, alpha) }
            }
        }
    }

    /// Draws a sprite squashed vertically (feet stay on the same baseline). k in 0...1.
    func blitSquash(_ s: Img, _ x: Int, _ bottom: Int, _ k: Double, widen: Int = 0, flip: Bool = false) {
        let nh = max(1, Int(Double(s.h) * k))
        for yy in 0..<nh {
            let sy = min(s.h - 1, Int(Double(yy) / Double(nh) * Double(s.h)))
            let py = bottom - nh + yy
            if py < 0 || py >= h { continue }
            let nw = s.w + widen * 2
            for xx in 0..<nw {
                let sx = min(s.w - 1, max(0, Int(Double(xx) / Double(nw) * Double(s.w))))
                let c = s.px[sy * s.w + (flip ? s.w - 1 - sx : sx)]
                if c != 0 { set(x - widen + xx, py, c) }
            }
        }
    }

    /// Draws a tree: rows above `pivotRow` (the canopy) shift together by `shift` pixels.
    func blitCanopy(_ s: Img, _ x: Int, _ y: Int, shift: Int, pivotRow: Int, alpha: Int = 256, flip: Bool = false) {
        if shift == 0 { blitA(s, x, y, alpha, flip: flip); return }
        for sy in 0..<s.h {
            let py = y + sy
            if py < 0 || py >= h { continue }
            let off = sy < pivotRow ? shift : 0
            let row = py * w, srow = sy * s.w
            for sx in 0..<s.w {
                let px = x + sx + off
                if px < 0 || px >= w { continue }
                let c = s.px[srow + (flip ? s.w - 1 - sx : sx)]
                if c != 0 { p[row + px] = alpha >= 256 ? c : lerpC(p[row + px], c, alpha) }
            }
        }
    }

    /// Copies a rectangle of a big opaque image (map ground) to the screen.
    func copyRegion(from src: UnsafePointer<UInt32>, srcW: Int, srcH: Int, sx: Int, sy: Int, outside: UInt32) {
        for y in 0..<h {
            let yy = sy + y
            let dst = p + y * w
            if yy < 0 || yy >= srcH { dst.update(repeating: outside, count: w); continue }
            var x0 = 0
            if sx < 0 { x0 = min(w, -sx); dst.update(repeating: outside, count: x0) }
            let x1 = min(w, srcW - sx)
            if x1 > x0 { (dst + x0).update(from: src + yy * srcW + sx + x0, count: x1 - x0) }
            if x1 < w { (dst + max(x0, x1)).update(repeating: outside, count: w - max(x0, x1)) }
        }
    }

    // MARK: Text (pixel font; y is the top of capital letters)

    func text(_ s: String, _ x: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil, alpha: Int = 256) {
        if let shadow { textRaw(s, x + scale, y + scale, shadow, scale, alpha) }
        textRaw(s, x, y, c, scale, alpha)
    }

    private func textRaw(_ s: String, _ x: Int, _ y: Int, _ c: UInt32, _ sc: Int, _ alpha: Int) {
        var cx = x
        let baseline = y + 10 * sc
        for ch in s {
            let g = WPixelFont.glyph(ch)
            let originY = baseline + (g.top - 11) * sc
            for (i, bits) in g.rows.enumerated() where bits != 0 {
                for col in 0..<g.width where bits & (1 << UInt16(g.width - 1 - col)) != 0 {
                    if sc == 1 && alpha >= 256 { set(cx + col, originY + i, c) }
                    else { fillA(cx + col * sc, originY + i * sc, sc, sc, c, alpha) }
                }
            }
            cx += (g.width + 1) * sc
        }
    }

    static func textWidth(_ s: String, scale: Int = 1) -> Int { max(0, WPixelFont.width(s, scale: scale) - scale) }

    /// Shortens `s` with a trailing ".." so it fits in `maxW` pixels.
    static func fit(_ s: String, _ maxW: Int, scale: Int = 1) -> String {
        if textWidth(s, scale: scale) <= maxW { return s }
        var t = s
        while !t.isEmpty && textWidth(t + "..", scale: scale) > maxW { t.removeLast() }
        while t.last == " " { t.removeLast() }
        return t + ".."
    }

    func textCentered(_ s: String, _ cx: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil, alpha: Int = 256) {
        text(s, cx - CRCanvas.textWidth(s, scale: scale) / 2, y, c, scale: scale, shadow: shadow, alpha: alpha)
    }

    func textRight(_ s: String, _ rx: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil, alpha: Int = 256) {
        text(s, rx - CRCanvas.textWidth(s, scale: scale), y, c, scale: scale, shadow: shadow, alpha: alpha)
    }

    static func wrap(_ s: String, _ maxWidth: Int) -> [String] {
        var lines: [String] = []
        for para in s.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = ""
            for word in para.split(separator: " ") {
                let cand = line.isEmpty ? String(word) : line + " " + word
                if line.isEmpty || textWidth(cand) <= maxWidth { line = cand } else { lines.append(line); line = String(word) }
            }
            lines.append(line)
        }
        return lines
    }

    // MARK: Smooth display type

    func bigText(_ s: String, _ x: Int, baseline: Int, size: Double, font: String, _ c: UInt32, alpha: Int = 256, tracking: Double = 0) {
        let img = CRFont.image(s, font: font, size: size, tracking: tracking)
        let top = baseline - img.ascent
        for yy in 0..<img.h {
            let py = top + yy
            if py < 0 || py >= h { continue }
            for xx in 0..<img.w {
                let a = Int(img.alpha[yy * img.w + xx])
                if a == 0 { continue }
                let px = x - 1 + xx
                if px < 0 || px >= w { continue }
                blend(px, py, c, a * alpha / 255)
            }
        }
    }

    func bigTextCentered(_ s: String, _ cx: Int, baseline: Int, size: Double, font: String, _ c: UInt32, alpha: Int = 256, tracking: Double = 0) {
        let img = CRFont.image(s, font: font, size: size, tracking: tracking)
        bigText(s, cx - img.advance / 2, baseline: baseline, size: size, font: font, c, alpha: alpha, tracking: tracking)
    }
}

/// Anti-aliased display type rendered with Core Text, cached as alpha masks.
enum CRFont {
    struct Mask { let w: Int, h: Int, ascent: Int, advance: Int; let alpha: [UInt8] }
    private static let lock = UnfairLock()
    private static var cache: [String: Mask] = [:]

    static let display = "Futura-CondensedExtraBold"
    static let serif = "Georgia-Italic"
    static let sans = "AvenirNext-DemiBold"

    static func ctFont(_ name: String, _ size: Double) -> CTFont {
        if let f = NSFont(name: name, size: size) { return f as CTFont }
        return NSFont.systemFont(ofSize: size, weight: .heavy) as CTFont
    }

    static func image(_ s: String, font: String, size: Double, tracking: Double) -> Mask {
        let key = "\(font)|\(size)|\(tracking)|\(s)"
        if let hit = lock.with({ cache[key] }) { return hit }
        let f = ctFont(font, size)
        var attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): f,
            NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true,
        ]
        if tracking != 0 { attrs[NSAttributedString.Key(kCTKernAttributeName as String)] = tracking }
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: attrs))
        var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &asc, &desc, &lead)
        let w = max(1, Int(width.rounded(.up)) + 4), a = Int(asc.rounded(.up)) + 1, h = max(1, a + Int(desc.rounded(.up)) + 2)
        var alpha = [UInt8](repeating: 0, count: w * h)
        alpha.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.setShouldAntialias(true)
            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.textPosition = CGPoint(x: 1, y: CGFloat(h - a))
            CTLineDraw(line, ctx)
        }
        let m = Mask(w: w, h: h, ascent: a, advance: Int(width.rounded()), alpha: alpha)
        lock.with {
            if cache.count > 600 { cache.removeAll() }
            cache[key] = m
        }
        return m
    }
}

// MARK: - Small math

struct V2: Equatable {
    var x: Double, y: Double
    init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    static func + (a: V2, b: V2) -> V2 { V2(a.x + b.x, a.y + b.y) }
    static func - (a: V2, b: V2) -> V2 { V2(a.x - b.x, a.y - b.y) }
    static func * (a: V2, k: Double) -> V2 { V2(a.x * k, a.y * k) }
    var len: Double { (x * x + y * y).squareRoot() }
    var norm: V2 { let l = len; return l > 0.0001 ? V2(x / l, y / l) : V2(0, 0) }
    func dist(_ o: V2) -> Double { (self - o).len }
}

/// Distance from point p to segment ab.
@inline(__always) func segDist(_ px: Double, _ py: Double, _ ax: Double, _ ay: Double, _ bx: Double, _ by: Double) -> Double {
    let dx = bx - ax, dy = by - ay
    let l2 = dx * dx + dy * dy
    var t = l2 > 0 ? ((px - ax) * dx + (py - ay) * dy) / l2 : 0
    t = max(0, min(1, t))
    let qx = ax + dx * t - px, qy = ay + dy * t - py
    return (qx * qx + qy * qy).squareRoot()
}

func polyDist(_ px: Double, _ py: Double, _ pts: [V2]) -> Double {
    var best = Double.infinity
    for i in 0..<(pts.count - 1) {
        best = min(best, segDist(px, py, pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y))
    }
    return best
}

/// Smooths a polyline with Chaikin corner cutting.
func chaikin(_ pts: [V2], _ iterations: Int = 3) -> [V2] {
    var p = pts
    for _ in 0..<iterations {
        guard p.count > 2 else { return p }
        var o = [p[0]]
        for i in 0..<(p.count - 1) {
            let a = p[i], b = p[i + 1]
            o.append(a * 0.75 + b * 0.25)
            o.append(a * 0.25 + b * 0.75)
        }
        o.append(p[p.count - 1])
        p = o
    }
    return p
}
