import SwiftUI

enum ShelfColors {
    static let cream = Color(hex: 0xF4E6C8), red = Color(hex: 0xCF4A3C)
    static let wood = Color(hex: 0xA8693A), woodLight = Color(hex: 0xD69A5C), woodDark = Color(hex: 0x4D2C18)
}

/// Stable string hash (Swift's hashValue changes every launch).
func stableHash(_ s: String) -> UInt64 {
    var h: UInt64 = 0xcbf2_9ce4_8422_2325
    for b in s.utf8 { h = (h ^ UInt64(b)) &* 0x100_0000_01b3 }
    return h
}

func formatPlayTime(_ seconds: Double) -> String? {
    guard seconds >= 60 else { return nil }
    let m = Int(seconds / 60)
    return m < 60 ? "\(m) MIN" : "\(m / 60)H \(m % 60)M"
}

/// A plain block of BGRA pixels (label art, screenshots, thumbnails).
struct PixelImage {
    let w: Int
    let h: Int
    let px: [UInt32]

    init(w: Int, h: Int, px: [UInt32]) { self.w = w; self.h = h; self.px = px }
    init(_ fb: Framebuffer) { w = fb.width; h = fb.height; px = fb.pixels }

    init?(cgImage: CGImage) {
        let w = cgImage.width, h = cgImage.height
        guard w > 0, h > 0, w * h < 4_000_000 else { return nil }
        var buf = [UInt32](repeating: 0, count: w * h)
        let info = CGBitmapInfo(rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue)
        let ok = buf.withUnsafeMutableBytes { raw -> Bool in
            guard let ctx = CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info.rawValue) else { return false }
            ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard ok else { return nil }
        self.w = w; self.h = h; px = buf.map { $0 | 0xFF00_0000 }
    }

    init?(contentsOf url: URL) {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(src, 0, nil) else { return nil }
        self.init(cgImage: cg)
    }

    /// Box-filtered downscale that crops to fill (w x h).
    func thumbnail(_ tw: Int, _ th: Int) -> [UInt32] {
        guard tw > 0, th > 0 else { return [] }
        let srcAspect = Double(w) / Double(h), dstAspect = Double(tw) / Double(th)
        var cw = Double(w), ch = Double(h)
        if srcAspect > dstAspect { cw = Double(h) * dstAspect } else { ch = Double(w) / dstAspect }
        let ox = (Double(w) - cw) / 2, oy = (Double(h) - ch) / 2
        var out = [UInt32](repeating: 0, count: tw * th)
        for ty in 0..<th {
            let y0 = Int(oy + ch * Double(ty) / Double(th)), y1 = max(y0 + 1, Int(oy + ch * Double(ty + 1) / Double(th)))
            for tx in 0..<tw {
                let x0 = Int(ox + cw * Double(tx) / Double(tw)), x1 = max(x0 + 1, Int(ox + cw * Double(tx + 1) / Double(tw)))
                var r = 0, g = 0, b = 0, n = 0
                for y in y0..<min(y1, h) { for x in x0..<min(x1, w) {
                    let p = px[y * w + x]
                    r += Int((p >> 16) & 0xFF); g += Int((p >> 8) & 0xFF); b += Int(p & 0xFF); n += 1
                } }
                n = max(1, n)
                out[ty * tw + tx] = rgb(r / n, g / n, b / n)
            }
        }
        return out
    }
}

extension Color {
    func lighter(_ amount: Double) -> Color { adjust(amount) }
    func darker(_ amount: Double) -> Color { adjust(-amount) }
    private func adjust(_ amount: Double) -> Color {
        let ns = NSColor(self).usingColorSpace(.sRGB) ?? .gray
        func f(_ v: CGFloat) -> Double { amount > 0 ? Double(v) + (1 - Double(v)) * amount : Double(v) * (1 + amount) }
        return Color(.sRGB, red: f(ns.redComponent), green: f(ns.greenComponent), blue: f(ns.blueComponent), opacity: Double(ns.alphaComponent))
    }
}
