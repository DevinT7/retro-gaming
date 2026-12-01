import Foundation
import CoreGraphics
import AppKit
import os

/// Packs an RGB hex value (0xRRGGBB) into an opaque BGRA8 pixel.
@inline(__always) func C(_ hex: UInt32) -> UInt32 { 0xFF00_0000 | hex }
@inline(__always) func rgb(_ r: Int, _ g: Int, _ b: Int) -> UInt32 {
    0xFF00_0000 | UInt32(max(0, min(255, r))) << 16 | UInt32(max(0, min(255, g))) << 8 | UInt32(max(0, min(255, b)))
}
/// Linear mix of two pixels, t in 0...1.
@inline(__always) func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    let t = max(0, min(1, t))
    let ar = Double((a >> 16) & 0xFF), ag = Double((a >> 8) & 0xFF), ab = Double(a & 0xFF)
    let br = Double((b >> 16) & 0xFF), bg = Double((b >> 8) & 0xFF), bb = Double(b & 0xFF)
    return rgb(Int(ar + (br - ar) * t), Int(ag + (bg - ag) * t), Int(ab + (bb - ab) * t))
}
@inline(__always) func dim(_ c: UInt32, _ f: Double) -> UInt32 { mix(C(0x000000), c, f) }

/// HSV helper for rainbow effects. h in 0..1.
func hsv(_ h: Double, _ s: Double, _ v: Double) -> UInt32 {
    let h6 = (h - floor(h)) * 6
    let i = Int(h6) % 6, f = h6 - floor(h6)
    let p = v * (1 - s), q = v * (1 - s * f), t = v * (1 - s * (1 - f))
    let (r, g, b): (Double, Double, Double)
    switch i {
    case 0: (r, g, b) = (v, t, p)
    case 1: (r, g, b) = (q, v, p)
    case 2: (r, g, b) = (p, v, t)
    case 3: (r, g, b) = (p, q, v)
    case 4: (r, g, b) = (t, p, v)
    default: (r, g, b) = (v, p, q)
    }
    return rgb(Int(r * 255), Int(g * 255), Int(b * 255))
}

/// A pixel sprite built from string art. '.' or ' ' is transparent.
struct Sprite {
    let w: Int, h: Int
    let data: [UInt32]   // 0 = transparent

    init(_ rows: [String], _ palette: [Character: UInt32]) {
        h = rows.count
        w = rows.map(\.count).max() ?? 0
        var d = [UInt32](repeating: 0, count: w * h)
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() {
                if let c = palette[ch] { d[y * w + x] = c }
            }
        }
        data = d
    }

    func recolored(_ map: [UInt32: UInt32]) -> Sprite {
        var copy = self
        copy = Sprite(w: w, h: h, data: data.map { map[$0] ?? $0 })
        return copy
    }

    private init(w: Int, h: Int, data: [UInt32]) { self.w = w; self.h = h; self.data = data }
}

final class Framebuffer {
    let width: Int
    let height: Int
    var pixels: [UInt32]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        pixels = [UInt32](repeating: C(0x000000), count: width * height)
    }

    @inline(__always) func set(_ x: Int, _ y: Int, _ c: UInt32) {
        if x >= 0, y >= 0, x < width, y < height { pixels[y * width + x] = c }
    }

    @inline(__always) func get(_ x: Int, _ y: Int) -> UInt32 {
        (x >= 0 && y >= 0 && x < width && y < height) ? pixels[y * width + x] : 0
    }

    /// Additive-ish blend for glows. a in 0...1.
    @inline(__always) func blend(_ x: Int, _ y: Int, _ c: UInt32, _ a: Double) {
        guard x >= 0, y >= 0, x < width, y < height else { return }
        let i = y * width + x
        pixels[i] = mix(pixels[i], c, a)
    }

    func clear(_ c: UInt32) {
        for i in 0..<pixels.count { pixels[i] = c }
    }

    func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 {
            let row = yy * width
            for xx in x0..<x1 { pixels[row + xx] = c }
        }
    }

    func fillBlend(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32, _ a: Double) {
        let x0 = max(0, x), y0 = max(0, y), x1 = min(width, x + w), y1 = min(height, y + h)
        guard x0 < x1, y0 < y1 else { return }
        for yy in y0..<y1 { for xx in x0..<x1 { blend(xx, yy, c, a) } }
    }

    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32) {
        fill(x, y, w, 1, c); fill(x, y + h - 1, w, 1, c)
        fill(x, y, 1, h, c); fill(x + w - 1, y, 1, h, c)
    }

    /// Vertical gradient fill.
    func gradient(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ top: UInt32, _ bottom: UInt32) {
        guard h > 0 else { return }
        for i in 0..<h { fill(x, y + i, w, 1, mix(top, bottom, Double(i) / Double(max(1, h - 1)))) }
    }

    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: UInt32) {
        var x0 = x0, y0 = y0
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var err = dx + dy
        var guardCount = 0
        while guardCount < 4000 {
            guardCount += 1
            set(x0, y0, c)
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x0 += sx }
            if e2 <= dx { err += dx; y0 += sy }
        }
    }

    /// A line with a soft neon glow around it.
    func glowLine(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ c: UInt32) {
        let a = Int(x0.rounded()), b = Int(y0.rounded()), cx = Int(x1.rounded()), d = Int(y1.rounded())
        let g = dim(c, 0.35)
        line(a + 1, b, cx + 1, d, g); line(a - 1, b, cx - 1, d, g)
        line(a, b + 1, cx, d + 1, g); line(a, b - 1, cx, d - 1, g)
        line(a, b, cx, d, c)
    }

    func circle(_ cx: Int, _ cy: Int, _ r: Int, _ c: UInt32, filled: Bool = true) {
        guard r >= 0 else { return }
        if filled {
            for dy in -r...r {
                let span = Int(Double(r * r - dy * dy).squareRoot())
                fill(cx - span, cy + dy, span * 2 + 1, 1, c)
            }
        } else {
            var x = r, y = 0, err = 1 - r
            while x >= y {
                for (px, py) in [(x, y), (y, x), (-y, x), (-x, y), (-x, -y), (-y, -x), (y, -x), (x, -y)] { set(cx + px, cy + py, c) }
                y += 1
                if err < 0 { err += 2 * y + 1 } else { x -= 1; err += 2 * (y - x) + 1 }
            }
        }
    }

    func sprite(_ s: Sprite, _ x: Int, _ y: Int, flipX: Bool = false, flipY: Bool = false, tint: UInt32? = nil) {
        for sy in 0..<s.h {
            let py = y + sy
            if py < 0 || py >= height { continue }
            for sx in 0..<s.w {
                let c = s.data[(flipY ? s.h - 1 - sy : sy) * s.w + (flipX ? s.w - 1 - sx : sx)]
                if c != 0 { set(x + sx, py, tint ?? c) }
            }
        }
    }

    /// Draws a sprite scaled up by an integer factor.
    func spriteScaled(_ s: Sprite, _ x: Int, _ y: Int, scale: Int, flipX: Bool = false) {
        for sy in 0..<s.h {
            for sx in 0..<s.w {
                let c = s.data[sy * s.w + (flipX ? s.w - 1 - sx : sx)]
                if c != 0 { fill(x + sx * scale, y + sy * scale, scale, scale, c) }
            }
        }
    }

    // MARK: Text

    func text(_ s: String, _ x: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil) {
        if let shadow { text(s, x + scale, y + scale, shadow, scale: scale) }
        var cx = x
        for ch in s.uppercased() {
            if let rows = PixelFont.glyphs[ch] {
                for (ry, bits) in rows.enumerated() {
                    for rx in 0..<5 where bits & (0x10 >> rx) != 0 {
                        if scale == 1 { set(cx + rx, y + ry, c) } else { fill(cx + rx * scale, y + ry * scale, scale, scale, c) }
                    }
                }
            }
            cx += 6 * scale
        }
    }

    func textCentered(_ s: String, _ cx: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil) {
        text(s, cx - PixelFont.width(s, scale: scale) / 2, y, c, scale: scale, shadow: shadow)
    }

    func textRight(_ s: String, _ rx: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil) {
        text(s, rx - PixelFont.width(s, scale: scale), y, c, scale: scale, shadow: shadow)
    }

    // MARK: Export

    func makeCGImage() -> CGImage? {
        Framebuffer.makeCGImage(pixels: pixels, width: width, height: height)
    }

    static func makeCGImage(pixels: [UInt32], width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0, pixels.count >= width * height else { return nil }
        let data = pixels.withUnsafeBufferPointer { Data(buffer: $0) }
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        let info = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue)
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info, provider: provider,
                       decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

/// A lock-protected "latest frame" slot shared between the emulation thread and the renderer.
final class FrameExchange {
    private let lock = UnfairLock()
    private var buffer: [UInt32] = []
    private(set) var width = 0
    private(set) var height = 0
    private(set) var serial: UInt64 = 0

    func publish(_ src: UnsafePointer<UInt32>, width w: Int, height h: Int) {
        lock.with {
            if buffer.count != w * h { buffer = [UInt32](repeating: 0, count: w * h) }
            buffer.withUnsafeMutableBufferPointer { dst in
                dst.baseAddress!.update(from: src, count: w * h)
            }
            width = w; height = h; serial &+= 1
        }
    }

    func publish(_ fb: Framebuffer) {
        fb.pixels.withUnsafeBufferPointer { publish($0.baseAddress!, width: fb.width, height: fb.height) }
    }

    /// Calls `body` with the latest frame while holding the lock.
    func read(_ body: (UnsafePointer<UInt32>, Int, Int, UInt64) -> Void) {
        lock.with {
            guard width > 0, height > 0 else { return }
            buffer.withUnsafeBufferPointer { body($0.baseAddress!, width, height, serial) }
        }
    }

    func snapshot() -> CGImage? {
        lock.with { Framebuffer.makeCGImage(pixels: buffer, width: width, height: height) }
    }
}

final class UnfairLock: @unchecked Sendable {
    private let p: os_unfair_lock_t
    init() { p = .allocate(capacity: 1); p.initialize(to: os_unfair_lock()) }
    deinit { p.deinitialize(count: 1); p.deallocate() }
    @inline(__always) func lock() { os_unfair_lock_lock(p) }
    @inline(__always) func unlock() { os_unfair_lock_unlock(p) }
    @inline(__always) func with<T>(_ f: () throws -> T) rethrows -> T { lock(); defer { unlock() }; return try f() }
}

extension CGImage {
    var nsImage: NSImage { NSImage(cgImage: self, size: NSSize(width: width, height: height)) }

    func pngData() -> Data? {
        let rep = NSBitmapImageRep(cgImage: self)
        return rep.representation(using: .png, properties: [:])
    }
}
