import AppKit

/// The whole front-end UI, drawn as real low-resolution pixels into a framebuffer and
/// shown through the same Metal renderer the games use (so it can get the CRT look too).
final class ConsoleMenu {
    enum Target: Equatable {
        case tab(LibraryCollection), entry(String), prompt(NavAction), dialogButton(Int), option(Int), pause(Int), search, tabArrow(Int)
    }
    struct Hit { let x, y, w, h: Int; let target: Target }

    unowned let model: AppModel
    let output = FrameExchange()
    let preview = FrameExchange()
    let toastExchange = FrameExchange()
    var fb = Framebuffer(width: 480, height: 300)
    var hits: [Hit] = []
    var hover: Target?

    // Device-pixel mapping from the last frame.
    private(set) var scale = 6
    private(set) var originX = 0
    private(set) var originY = 0
    /// Room kept clear for the window's traffic-light buttons (0 in full screen).
    var headerInset = 0

    let start = CACurrentMediaTime()
    var t: Double = 0
    var shelfScroll = 0.0
    var listScroll = 0.0
    var thumbs: [String: [UInt32]] = [:]
    var thumbRevision = -1
    var previewKey = ""
    var bgCache: Framebuffer?
    var bgKey = ""
    var shelfLayer: Framebuffer?

    // Boot animation bookkeeping
    var seenLaunch = 0
    var bootStart = 0.0
    var bootStage = 0
    var bootReported = false

    init(model: AppModel) { self.model = model }

    var p: MenuPalette { MenuPalette.of(theme) }
    /// Set for offscreen previews (Settings, tests): draws a theme without touching app state.
    var themeOverride: Theme?
    var isSnapshot = false
    var theme: Theme { themeOverride ?? model.theme }

    // MARK: Frame

    /// Called by the renderer once per display frame.
    func frame(drawable: CGSize, renderer: ScreenRenderer) {
        t = CACurrentMediaTime() - start
        let dw = Int(drawable.width), dh = Int(drawable.height)
        guard dw > 16, dh > 16 else { return }

        if model.screen == .playing, !model.pauseOpen, let session = model.session {
            renderer.exchange = session.frames
            var opts = model.displayOptions
            opts.exactScale = 0
            renderer.options = opts
            renderer.overlay = gameToast(session)
            return
        }

        let s = max(2, Int((Double(dw) / 500).rounded()))
        let w = dw / s, h = dh / s
        if fb.width != w || fb.height != h {
            fb = Framebuffer(width: w, height: h)
            bgCache = nil
            shelfLayer = nil
        }
        scale = s
        let window = InputManager.shared.mainWindow
        let fullScreen = window?.styleMask.contains(.fullScreen) ?? false
        headerInset = (fullScreen || isSnapshot) ? 0 : Int((66 * (window?.backingScaleFactor ?? 2) / Double(s)).rounded(.up))
        originX = (dw - w * s) / 2
        originY = (dh - h * s) / 2

        let overlay = render()
        output.publish(fb)
        renderer.exchange = output
        var opts = model.displayOptions
        opts.aspect = Double(w) / Double(h)
        opts.rotation = 0
        opts.exactScale = s
        opts.curvature = min(opts.curvature, 0.025)
        renderer.options = opts
        renderer.overlay = overlay
    }

    /// Draws the current scene. Returns the picture-in-picture preview, if any.
    func render() -> ScreenRenderer.Overlay? {
        hits.removeAll(keepingCapacity: true)
        refreshThumbsIfNeeded()
        var overlay: ScreenRenderer.Overlay?
        switch model.screen {
        case .booting:
            overlay = renderBoot()
        case .playing:
            overlay = renderPause()
        case .library:
            overlay = theme == .shelf ? renderShelf() : renderArcade()
        }
        let modal = model.optionsOpen || model.dialog != nil
        if modal, let o = overlay, o.exchange === preview {
            // Bake a small copy of the preview into the frame so the TV isn't blank behind the window.
            if let img = currentPreviewImage {
                let thumb = img.thumbnail(Int(o.w), Int(o.h))
                fb.blit(thumb, Int(o.w), Int(o.h), Int(o.x), Int(o.y))
            }
            overlay = nil
        }
        if model.optionsOpen { renderOptions() }
        if let d = model.dialog { renderDialog(d) }
        if model.screen == .library { renderBanner() }
        if model.dropTargeted { renderDropTarget() }
        return overlay
    }

    // MARK: Background caching

    /// Returns a cached static background for the given key, drawing it with `draw` if needed.
    func background(_ key: String, _ draw: (Framebuffer) -> Void) -> Framebuffer {
        let fullKey = "\(key)-\(fb.width)x\(fb.height)"
        if let bg = bgCache, bgKey == fullKey { return bg }
        let bg = Framebuffer(width: fb.width, height: fb.height)
        draw(bg)
        bgCache = bg; bgKey = fullKey
        return bg
    }

    // MARK: Preview (picture-in-picture)

    var currentPreviewImage: PixelImage?

    /// Publishes the label art for `entry` into the preview exchange when the selection changes.
    func updatePreview(for entry: GameEntry?) {
        let key = (entry?.id ?? "none") + "#\(model.artRevision)"
        guard key != previewKey else { return }
        previewKey = key
        let img: PixelImage
        if let entry, let art = model.labelArt[entry.id] { img = art }
        else { img = titleCard(entry) }
        currentPreviewImage = img
        img.px.withUnsafeBufferPointer { preview.publish($0.baseAddress!, width: img.w, height: img.h) }
    }

    /// "No screenshot yet" card shown on the TV for games that haven't been played.
    func titleCard(_ entry: GameEntry?) -> PixelImage {
        let card = Framebuffer(width: 256, height: 192)
        guard let entry else {
            card.ditherGradient(0, 0, 256, 192, [C(0x1B1F3B), C(0x0B0B14)])
            card.textCentered("ADD YOUR GAMES", 128, 80, C(0xFFFFFF), scale: 2)
            card.textCentered("DRAG FILES ONTO THE WINDOW", 128, 108, C(0x8B9BB4))
            return PixelImage(card)
        }
        let system = Systems.info(entry.system)
        let hue = Double(stableHash(entry.title) % 360) / 360
        card.ditherGradient(0, 0, 256, 192, [hsv(hue, 0.5, 0.55), hsv(hue + 0.05, 0.6, 0.3), hsv(hue + 0.1, 0.7, 0.14)])
        let bars: [UInt32] = [C(0xC0C0C0), C(0xC0C000), C(0x00C0C0), C(0x00C000), C(0xC000C0), C(0xC00000), C(0x0000C0)]
        for (i, c) in bars.enumerated() { card.fill(i * 37, 160, 37, 10, c) }
        card.fill(0, 170, 256, 22, C(0x101018))
        card.text(PixelFont.fit(system.name, maxWidth: 240), 8, 177, C(0xC0CBDC))
        let lines = PixelFont.wrap(entry.title, maxWidth: 230, scale: 2, maxLines: 3)
        for (i, l) in lines.enumerated() {
            card.textCentered(l, 129, 56 + i * 22 - lines.count * 8, C(0x000000), scale: 2)
            card.textCentered(l, 128, 55 + i * 22 - lines.count * 8, C(0xFFFFFF), scale: 2)
        }
        card.textCentered("PRESS START", 128, 128, C(0xFFE08A))
        return PixelImage(card)
    }

    // MARK: Thumbnails

    func refreshThumbsIfNeeded() {
        if thumbRevision != model.artRevision { thumbs.removeAll(); thumbRevision = model.artRevision }
    }

    func thumb(_ entry: GameEntry) -> [UInt32]? {
        let l = CartArt.label(Systems.info(entry.system).style)
        let key = "\(entry.id)-\(l.w)x\(l.h)"
        if let t = thumbs[key] { return t }
        guard let art = model.labelArt[entry.id] else { return nil }
        let t = art.thumbnail(l.w, l.h)
        thumbs[key] = t
        return t
    }

    // MARK: Hit testing

    func addHit(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ target: Target) {
        hits.append(Hit(x: x, y: y, w: w, h: h, target: target))
    }

    func target(atDevice point: CGPoint) -> Target? {
        let x = (Int(point.x) - originX) / max(1, scale), y = (Int(point.y) - originY) / max(1, scale)
        return hits.last { x >= $0.x && y >= $0.y && x < $0.x + $0.w && y < $0.y + $0.h }?.target
    }

    func mouseMoved(_ point: CGPoint) { hover = target(atDevice: point) }

    func click(_ point: CGPoint, count: Int) {
        guard let target = target(atDevice: point) else { return }
        switch target {
        case .tab(let c):
            if model.collection != c { model.collection = c; AudioOutput.shared.uiSound(SFXLib.blip) }
        case .tabArrow(let d): model.cycleCollection(d)
        case .entry(let id):
            if count >= 2 { model.activate(id) } else { model.select(id) }
        case .prompt(let action): model.handleNav(action)
        case .dialogButton(let i):
            model.dialog?.selected = i
            model.handleNav(.confirm)
        case .option(let i):
            model.optionsIndex = i
            model.handleNav(.confirm)
        case .pause(let i):
            model.pauseIndex = i
            model.handleNav(.confirm)
        case .search:
            model.searchActive = true
        }
    }

    func scroll(_ dy: CGFloat) {
        guard model.screen == .library, model.dialog == nil, !model.optionsOpen else { return }
        let step = theme == .shelf ? model.gridColumns : 1
        if dy > 2 { model.moveSelection(-step) } else if dy < -2 { model.moveSelection(step) }
    }

    func entry(atDevice point: CGPoint) -> String? {
        if case .entry(let id)? = target(atDevice: point), id != AppModel.addSlotID { return id }
        return nil
    }

    // MARK: In-game toast (drawn at the game's own pixel scale)

    private var lastToastKey = ""

    func gameToast(_ session: GameSession) -> ScreenRenderer.Overlay? {
        let ff = InputManager.shared.fastForwardHeld
        guard let text = session.toast.map(PixelFont.sanitize) ?? (ff ? ">> FAST FORWARD" : nil), session.rotation == 0 else { return nil }
        var srcW = 0, srcH = 0
        session.frames.read { _, w, h, _ in srcW = w; srcH = h }
        guard srcW > 0 else { return nil }
        let unit = max(1, srcH / 240)           // keep toasts legible on high-res cores
        let tw = PixelFont.width(text) + 12, th = 15
        let key = "\(text)-\(theme)"
        if key != lastToastKey {
            let tf = Framebuffer(width: tw, height: th)
            tf.box(0, 0, tw - 2, th - 2, p, shadow: false)
            tf.fill(0, th - 2, tw, 2, p.shadow); tf.fill(tw - 2, 0, 2, th, p.shadow)
            tf.text(text, 5, 3, p.boxText)
            toastExchange.publish(tf)
            lastToastKey = key
        }
        let w = Double(tw * unit), h = Double(th * unit)
        return ScreenRenderer.Overlay(exchange: toastExchange, x: Double(srcW) - w - Double(6 * unit), y: Double(6 * unit), w: w, h: h, crt: false)
    }

    // MARK: Shared chrome

    var clockText: String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: Date())
    }

    /// Bottom row of button prompts. Shows controller or keyboard glyphs depending on what was used last.
    func promptBar(_ items: [(NavAction, String)], y: Int, fg: UInt32, dimC: UInt32, bg: UInt32? = nil) {
        if let bg { fb.fill(0, y - 3, fb.width, fb.height - y + 3, bg) }
        let pad = InputManager.shared.lastInputWasController
        var x = 8
        for (action, label) in items {
            let startX = x
            if pad {
                switch action {
                case .confirm: Props.faceButton(fb, x, y, .bottom, on: p.cursor, off: dimC); x += 12
                case .back: Props.faceButton(fb, x, y, .right, on: p.cursor, off: dimC); x += 12
                case .favorite: Props.faceButton(fb, x, y, .top, on: p.cursor, off: dimC); x += 12
                case .menu: x += Props.keyCap(fb, x, y - 1, "START", fg: fg, bg: bg ?? p.shadow) + 3
                case .prevTab: x += Props.keyCap(fb, x, y - 1, "L", fg: fg, bg: bg ?? p.shadow) + 1; x += Props.keyCap(fb, x, y - 1, "R", fg: fg, bg: bg ?? p.shadow) + 3
                case .search: continue
                default: x += Props.keyCap(fb, x, y - 1, "?", fg: fg, bg: bg ?? p.shadow) + 3
                }
            } else {
                let key: String = switch action {
                case .confirm: "ENTER"
                case .back: "ESC"
                case .favorite: "F"
                case .menu: "O"
                case .prevTab: "Q W"
                case .search: "/"
                case .up, .down: "^ V"
                default: "?"
                }
                x += Props.keyCap(fb, x, y - 1, key, fg: fg, bg: bg ?? p.shadow) + 3
            }
            fb.text(label, x, y + 1, fg)
            x += PixelFont.width(label) + 10
            addHit(startX - 2, y - 3, x - startX - 4, 15, .prompt(action))
            if x > fb.width - 70 { break }
        }
    }

    func renderBanner() {
        guard let banner = model.banner else { return }
        let text = PixelFont.fit(banner, maxWidth: fb.width - 40)
        let w = PixelFont.width(text) + 16, h = 17
        let x = (fb.width - w) / 2, y = fb.height - 42
        fb.box(x, y, w, h, p)
        fb.text(text, x + 8, y + 5, p.boxText)
    }

    func renderDropTarget() {
        fb.darken(0, 0, fb.width, fb.height, 0.4)
        let w = 220, h = 60, x = (fb.width - w) / 2, y = (fb.height - h) / 2
        fb.box(x, y, w, h, p)
        for k in stride(from: 0, to: w - 16, by: 6) { fb.fill(x + 8 + k, y + 7, 3, 1, p.accent); fb.fill(x + 8 + k, y + h - 8, 3, 1, p.accent) }
        fb.textCentered("DROP GAMES HERE", x + w / 2, y + 18, p.boxText, scale: 2)
        fb.textCentered("ROMS, ZIPS OR WHOLE FOLDERS", x + w / 2, y + 38, p.boxTextDim)
    }
}
