import Foundation
import CoreGraphics

extension ConsoleMenu {
    /// Renders the current scene offscreen and composites the TV preview, upscaled by `scale`.
    func renderSnapshot(width: Int, height: Int, scale: Int) -> CGImage? {
        fb = Framebuffer(width: width, height: height)
        bgCache = nil
        shelfLayer = nil
        t = 1.0
        shelfScroll = 0; listScroll = 0
        let overlay = render()
        let out = Framebuffer(width: width * scale, height: height * scale)
        out.blitScaled(fb, 0, 0, width, height, 0, 0, scale: scale)
        if let ov = overlay {
            var img: PixelImage?
            ov.exchange.read { px, w, h, _ in img = PixelImage(w: w, h: h, px: Array(UnsafeBufferPointer(start: px, count: w * h))) }
            if let img {
                let tw = Int(ov.w) * scale, th = Int(ov.h) * scale
                let thumb = img.thumbnail(tw, th)
                out.blit(thumb, tw, th, Int(ov.x) * scale, Int(ov.y) * scale)
            }
        }
        return out.makeCGImage()
    }

    static func snapshot(model: AppModel, theme: Theme, width: Int = 480, height: Int = 300, scale: Int = 2) -> CGImage? {
        let m = ConsoleMenu(model: model)
        m.themeOverride = theme
        m.isSnapshot = true
        return m.renderSnapshot(width: width, height: height, scale: scale)
    }
}
