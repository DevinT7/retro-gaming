import Foundation
import CoreGraphics
import CoreText
import AppKit

/// Westbound draws into a 640x480 framebuffer. Layout code works in 320x240 "logical" pixels
/// (each one a 2x2 block, so the chunky pixel look is kept), while the `f…` methods work in
/// 640x480 "fine" pixels for extra detail. Text goes through the selected `TextStyle`.
final class WCanvas {
    let fb: Framebuffer
    var style: TextStyle

    init(_ fb: Framebuffer, style: TextStyle) {
        self.fb = fb
        self.style = style
    }

    // MARK: Logical (320x240) drawing, mirroring Framebuffer's API

    @inline(__always) func set(_ x: Int, _ y: Int, _ c: UInt32) { fb.fill(x * 2, y * 2, 2, 2, c) }
    @inline(__always) func get(_ x: Int, _ y: Int) -> UInt32 { fb.get(x * 2, y * 2) }
    func blend(_ x: Int, _ y: Int, _ c: UInt32, _ a: Double) { fb.fillBlend(x * 2, y * 2, 2, 2, c, a) }
    func clear(_ c: UInt32) { fb.clear(c) }
    func fill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32) { fb.fill(x * 2, y * 2, w * 2, h * 2, c) }
    func fillBlend(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32, _ a: Double) { fb.fillBlend(x * 2, y * 2, w * 2, h * 2, c, a) }
    func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32) {
        fill(x, y, w, 1, c); fill(x, y + h - 1, w, 1, c); fill(x, y, 1, h, c); fill(x + w - 1, y, 1, h, c)
    }
    /// Gradients are drawn at fine resolution, so they come out smoother.
    func gradient(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ top: UInt32, _ bottom: UInt32) {
        fb.gradient(x * 2, y * 2, w * 2, h * 2, top, bottom)
    }
    func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: UInt32) {
        var x0 = x0, y0 = y0
        let dx = abs(x1 - x0), sx = x0 < x1 ? 1 : -1
        let dy = -abs(y1 - y0), sy = y0 < y1 ? 1 : -1
        var err = dx + dy, guardCount = 0
        while guardCount < 4000 {
            guardCount += 1
            set(x0, y0, c)
            if x0 == x1 && y0 == y1 { break }
            let e2 = 2 * err
            if e2 >= dy { err += dy; x0 += sx }
            if e2 <= dx { err += dx; y0 += sy }
        }
    }
    /// Circles are drawn at fine resolution for rounder edges.
    func circle(_ cx: Int, _ cy: Int, _ r: Int, _ c: UInt32, filled: Bool = true) {
        if filled {
            fb.circle(cx * 2 + 1, cy * 2 + 1, r * 2 + 1, c)
        } else {
            fb.circle(cx * 2 + 1, cy * 2 + 1, r * 2 + 1, c, filled: false)
            fb.circle(cx * 2 + 1, cy * 2 + 1, r * 2, c, filled: false)
        }
    }

    // MARK: Fine (640x480) drawing

    @inline(__always) func fset(_ x: Int, _ y: Int, _ c: UInt32) { fb.set(x, y, c) }
    @inline(__always) func fget(_ x: Int, _ y: Int) -> UInt32 { fb.get(x, y) }
    func fblend(_ x: Int, _ y: Int, _ c: UInt32, _ a: Double) { fb.blend(x, y, c, a) }
    func ffill(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32) { fb.fill(x, y, w, h, c) }
    func ffillBlend(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32, _ a: Double) { fb.fillBlend(x, y, w, h, c, a) }
    func frect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ c: UInt32) { fb.rect(x, y, w, h, c) }
    func fline(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: UInt32) { fb.line(x0, y0, x1, y1, c) }
    func fcircle(_ cx: Int, _ cy: Int, _ r: Int, _ c: UInt32, filled: Bool = true) { fb.circle(cx, cy, r, c, filled: filled) }
    func fgradient(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ top: UInt32, _ bottom: UInt32) { fb.gradient(x, y, w, h, top, bottom) }

    /// Ordered 2x2 dither between two colors at fine resolution; t is the share of `b` (0...1).
    func fdither(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ a: UInt32, _ b: UInt32, _ t: Double) {
        let th = [0.125, 0.625, 0.875, 0.375]
        for yy in y..<(y + h) {
            for xx in x..<(x + w) {
                fb.set(xx, yy, t > th[(yy & 1) * 2 + (xx & 1)] ? b : a)
            }
        }
    }

    func drawParticles(_ p: Particles) {
        for q in p.list {
            let c = q.life < 6 ? dim(q.color, 0.5) : q.color
            fb.fill(Int(q.x * 2), Int(q.y * 2), 2, 2, c)
        }
    }

    // MARK: Text (logical coordinates; the top of a line of text is at y, its baseline at y + 7)

    func text(_ s: String, _ x: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil) {
        WText.draw(self, s, fx: x * 2, fy: y * 2, color: c, scale: scale, shadow: shadow)
    }

    func textCentered(_ s: String, _ cx: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil) {
        let w = WText.width(s, style: style, scale: scale)
        WText.draw(self, s, fx: cx * 2 - w / 2, fy: y * 2, color: c, scale: scale, shadow: shadow)
    }

    func textRight(_ s: String, _ rx: Int, _ y: Int, _ c: UInt32, scale: Int = 1, shadow: UInt32? = nil) {
        let w = WText.width(s, style: style, scale: scale)
        WText.draw(self, s, fx: rx * 2 - w, fy: y * 2, color: c, scale: scale, shadow: shadow)
    }

    /// Width of `s` in logical pixels (rounded up).
    func textWidth(_ s: String, scale: Int = 1) -> Int { (WText.width(s, style: style, scale: scale) + 1) / 2 }

    /// Word-wraps `s` to lines no wider than `maxWidth` logical pixels.
    func wrap(_ s: String, _ maxWidth: Int, scale: Int = 1) -> [String] {
        WText.wrap(s, maxFine: maxWidth * 2, style: style, scale: scale)
    }
}

/// The text styles players can switch between.
enum TextStyle: Int, CaseIterable {
    case classic, pixel, clear, journal

    var label: String {
        switch self {
        case .clear: return "Clear"
        case .pixel: return "Pixel"
        case .journal: return "Journal"
        case .classic: return "Classic"
        }
    }

    static var saved: TextStyle {
        get { TextStyle(rawValue: UserDefaults.standard.integer(forKey: "wb.textStyle2")) ?? .classic }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "wb.textStyle2") }
    }
}

/// Text rendering for every style. Measurements are in fine (640x480) pixels.
enum WText {
    /// Stand-ins for symbols the pixel fonts don't have.
    static let classicSubs: [Character: Character] = [
        "▶": "|", "▸": "`", "◀": "<", "★": "*", "×": "X", "←": "<", "→": ">", "↑": "^", "↓": "V",
        "·": "-", "−": "-", "—": "-", "–": "-", "’": "'", "‘": "'", "“": "\"", "”": "\"", "♥": "~",
    ]
    static let pixelSubs: [Character: Character] = ["◀": "←", "★": "*", "×": "x", "−": "-"]

    static func prepared(_ s: String, _ style: TextStyle) -> String {
        let subs: [Character: Character]
        switch style {
        case .classic: subs = classicSubs
        case .pixel: subs = pixelSubs
        default: return s
        }
        guard s.contains(where: { subs[$0] != nil }) else { return s }
        return String(s.map { subs[$0] ?? $0 })
    }

    static func draw(_ cv: WCanvas, _ raw: String, fx: Int, fy: Int, color: UInt32, scale: Int, shadow: UInt32?) {
        let s = prepared(raw, cv.style)
        switch cv.style {
        case .classic:
            // Light text (on the dark panels) gets a soft drop shadow so it stands out crisply.
            let shade = shadow ?? (luma(color) > 0.55 ? mix(C(0x000000), color, 0.18) : nil)
            if let shade { drawClassic(cv.fb, s, x: fx + scale, y: fy + scale, color: shade, scale: scale) }
            drawClassic(cv.fb, s, x: fx, y: fy, color: color, scale: scale)
        case .pixel:
            // Baseline sits where the classic font's bottom row is (7 logical pixels down).
            let baseline = fy + 14 * scale
            if let shadow { WPixelFont.draw(cv.fb, s, x: fx + scale, baseline: baseline + scale, color: shadow, scale: scale) }
            WPixelFont.draw(cv.fb, s, x: fx, baseline: baseline, color: color, scale: scale)
        case .clear, .journal:
            let img = SmoothText.image(s, style: cv.style, scale: scale)
            let baseline = fy + 14 * scale
            if let shadow { SmoothText.blit(img, into: cv.fb, x: fx + scale, baseline: baseline + scale, color: shadow) }
            SmoothText.blit(img, into: cv.fb, x: fx, baseline: baseline, color: color)
        }
    }

    static func width(_ raw: String, style: TextStyle, scale: Int) -> Int {
        let s = prepared(raw, style)
        switch style {
        case .classic: return s.isEmpty ? 0 : s.count * classicAdvance(scale) - classicGap(scale)
        case .pixel: return WPixelFont.width(s, scale: scale)
        case .clear, .journal: return SmoothText.image(s, style: style, scale: scale).advance
        }
    }

    // MARK: Classic pixel font, drawn on the fine grid with a little extra letter spacing

    /// Space between letters in fine pixels: the original 1-pixel gap plus half a pixel more.
    static func classicGap(_ scale: Int) -> Int { 3 * scale }
    static func classicAdvance(_ scale: Int) -> Int { 10 * scale + classicGap(scale) }

    static func luma(_ c: UInt32) -> Double {
        (0.299 * Double((c >> 16) & 0xFF) + 0.587 * Double((c >> 8) & 0xFF) + 0.114 * Double(c & 0xFF)) / 255
    }

    static func drawClassic(_ fb: Framebuffer, _ s: String, x: Int, y: Int, color: UInt32, scale: Int) {
        let px = 2 * scale
        var cx = x
        for ch in s.uppercased() {
            if let rows = PixelFont.glyphs[ch] {
                for (ry, bits) in rows.enumerated() where bits != 0 {
                    for rx in 0..<5 where bits & (0x10 >> rx) != 0 {
                        fb.fill(cx + rx * px, y + ry * px, px, px, color)
                    }
                }
            }
            cx += classicAdvance(scale)
        }
    }

    static func wrap(_ s: String, maxFine: Int, style: TextStyle, scale: Int) -> [String] {
        var lines: [String] = []
        for para in s.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = ""
            for word in para.split(separator: " ") {
                let candidate = line.isEmpty ? String(word) : line + " " + word
                if line.isEmpty || width(candidate, style: style, scale: scale) <= maxFine { line = candidate }
                else { lines.append(line); line = String(word) }
            }
            lines.append(line)
        }
        return lines
    }
}

/// Anti-aliased text rendered with Core Text into cached alpha masks.
enum SmoothText {
    struct Image {
        let w: Int, h: Int
        let ascent: Int      // pixels from the top of the mask to the baseline
        let advance: Int
        let alpha: [UInt8]
    }

    private static let lock = UnfairLock()
    private static var cache: [String: Image] = [:]

    static func font(_ style: TextStyle, scale: Int) -> CTFont {
        // Sizes chosen so capitals fill about the same box as the classic 5x7 font.
        let size = (style == .journal ? 15.0 : 16.0) * Double(scale)
        if style == .journal, let f = NSFont(name: "AmericanTypewriter-Semibold", size: size) { return f as CTFont }
        let base = NSFont.systemFont(ofSize: size, weight: .semibold)
        if let d = base.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: d, size: size) { return f as CTFont }
        return base as CTFont
    }

    static func image(_ s: String, style: TextStyle, scale: Int) -> Image {
        let key = "\(style.rawValue)|\(scale)|\(s)"
        if let hit = lock.with({ cache[key] }) { return hit }
        let img = render(s, font: font(style, scale: scale))
        lock.with {
            if cache.count > 4000 { cache.removeAll() }
            cache[key] = img
        }
        return img
    }

    private static func render(_ s: String, font: CTFont) -> Image {
        let attr = NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font,
                                                              NSAttributedString.Key(kCTForegroundColorFromContextAttributeName as String): true])
        let line = CTLineCreateWithAttributedString(attr)
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let width = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
        let w = max(1, Int(width.rounded(.up)) + 2), a = Int(ascent.rounded(.up)) + 1, h = max(1, a + Int(descent.rounded(.up)) + 1)
        var alpha = [UInt8](repeating: 0, count: w * h)
        alpha.withUnsafeMutableBytes { buf in
            guard let ctx = CGContext(data: buf.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                      space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return }
            ctx.setShouldAntialias(true)
            ctx.setShouldSmoothFonts(false)
            ctx.setFillColor(gray: 1, alpha: 1)
            ctx.textPosition = CGPoint(x: 1, y: CGFloat(h - a))
            CTLineDraw(line, ctx)
        }
        return Image(w: w, h: h, ascent: a, advance: Int(width.rounded()), alpha: alpha)
    }

    static func blit(_ img: Image, into fb: Framebuffer, x: Int, baseline: Int, color: UInt32) {
        let top = baseline - img.ascent
        for yy in 0..<img.h {
            let py = top + yy
            if py < 0 || py >= fb.height { continue }
            for xx in 0..<img.w {
                let a = img.alpha[yy * img.w + xx]
                if a == 0 { continue }
                let px = x - 1 + xx
                if px < 0 || px >= fb.width { continue }
                if a > 250 { fb.pixels[py * fb.width + px] = color } else { fb.blend(px, py, color, Double(a) / 255) }
            }
        }
    }
}
