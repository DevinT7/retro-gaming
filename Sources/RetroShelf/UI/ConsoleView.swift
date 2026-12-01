import SwiftUI
import MetalKit

/// The single Metal view that shows either the pixel menu or the running game.
final class ConsoleMTKView: MTKView {
    weak var console: ConsoleMenu?
    var renderer: ScreenRenderer?
    private var tracking: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let t = NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect, .mouseEnteredAndExited], owner: self)
        addTrackingArea(t)
        tracking = t
    }

    /// Converts a window event location to drawable (device) pixels, top-left origin.
    private func devicePoint(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        let sx = drawableSize.width / max(1, bounds.width), sy = drawableSize.height / max(1, bounds.height)
        return CGPoint(x: p.x * sx, y: (bounds.height - p.y) * sy)
    }

    private var menuActive: Bool {
        guard let m = console else { return false }
        return !(m.model.screen == .playing && !m.model.pauseOpen)
    }

    override func mouseDown(with event: NSEvent) {
        guard menuActive else { return }
        console?.click(devicePoint(event), count: event.clickCount)
    }

    override func mouseMoved(with event: NSEvent) {
        guard menuActive else { return }
        console?.mouseMoved(devicePoint(event))
    }

    override func mouseExited(with event: NSEvent) { console?.hover = nil }

    private var scrollAccum: CGFloat = 0
    override func scrollWheel(with event: NSEvent) {
        guard menuActive else { return }
        scrollAccum += event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.15 : 1)
        if abs(scrollAccum) >= 3 {
            console?.scroll(scrollAccum)
            scrollAccum = 0
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        guard menuActive, let console, let id = console.entry(atDevice: devicePoint(event)) else { return }
        console.model.select(id)
        let ns = console.model.contextMenu(for: id)
        NSMenu.popUpContextMenu(ns, with: event, for: self)
    }
}

struct ConsoleView: NSViewRepresentable {
    let menu: ConsoleMenu

    func makeNSView(context: Context) -> ConsoleMTKView {
        let v = ConsoleMTKView()
        v.device = MTLCreateSystemDefaultDevice()
        v.colorPixelFormat = .bgra8Unorm
        v.preferredFramesPerSecond = 60
        v.framebufferOnly = true
        v.console = menu
        if let device = v.device, let r = ScreenRenderer(device: device) {
            r.onFrame = { [weak menu] size, renderer in menu?.frame(drawable: size, renderer: renderer) }
            v.renderer = r
            v.delegate = r
        }
        return v
    }

    func updateNSView(_ nsView: ConsoleMTKView, context: Context) {}
}
