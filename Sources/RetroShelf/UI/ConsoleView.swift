import SwiftUI
import MetalKit

/// The single Metal view that shows either the pixel menu or the running game.
final class ConsoleMTKView: MTKView {
    weak var console: ConsoleMenu?
    var renderer: ScreenRenderer?
    private var tracking: NSTrackingArea?

    override var acceptsFirstResponder: Bool { true }

    // Keys are read by InputManager; swallow anything that reaches the view so macOS doesn't beep.
    override func keyDown(with event: NSEvent) {}
    override func keyUp(with event: NSEvent) {}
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

    /// Maps a mouse event to game framebuffer pixels and passes it to the input manager.
    private func forwardPointer(_ event: NSEvent) {
        guard let r = renderer, r.lastViewport.width > 0, r.lastSourceSize.width > 0 else { return }
        let p = devicePoint(event), vp = r.lastViewport
        let gx = (p.x - vp.minX) / vp.width * r.lastSourceSize.width
        let gy = (p.y - vp.minY) / vp.height * r.lastSourceSize.height
        InputManager.shared.pointerMoved(x: gx, y: gy, inside: vp.contains(p))
    }

    override func mouseDown(with event: NSEvent) {
        guard menuActive else {
            forwardPointer(event)
            InputManager.shared.pointerButton(left: true, down: true)
            return
        }
        console?.click(devicePoint(event), count: event.clickCount)
    }

    override func mouseUp(with event: NSEvent) {
        if !menuActive { InputManager.shared.pointerButton(left: true, down: false) }
    }

    override func mouseDragged(with event: NSEvent) {
        if !menuActive { forwardPointer(event) }
    }

    override func mouseMoved(with event: NSEvent) {
        guard menuActive else { forwardPointer(event); return }
        console?.mouseMoved(devicePoint(event))
    }

    override func mouseExited(with event: NSEvent) { console?.hover = nil }

    private var scrollAccum: CGFloat = 0
    override func scrollWheel(with event: NSEvent) {
        guard menuActive else {
            scrollAccum += event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.15 : 1)
            if abs(scrollAccum) >= 3 {
                InputManager.shared.pointerScroll(scrollAccum > 0 ? -1 : 1)
                scrollAccum = 0
            }
            return
        }
        scrollAccum += event.scrollingDeltaY * (event.hasPreciseScrollingDeltas ? 0.15 : 1)
        if abs(scrollAccum) >= 3 {
            console?.scroll(scrollAccum)
            scrollAccum = 0
        }
    }

    override func rightMouseDown(with event: NSEvent) {
        if !menuActive {
            forwardPointer(event)
            InputManager.shared.pointerButton(left: false, down: true)
            return
        }
        guard let console, let id = console.entry(atDevice: devicePoint(event)) else { return }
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
