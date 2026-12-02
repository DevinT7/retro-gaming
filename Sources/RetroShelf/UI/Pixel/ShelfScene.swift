import Foundation

/// "Cartridge Shelf" theme: a cozy bedroom wall with a wooden CRT TV and a bookcase of cartridges.
extension ConsoleMenu {
    static let headerH = 22, footerH = 18

    func renderShelf() -> ScreenRenderer.Overlay? {
        let W = fb.width, H = fb.height
        let pal = p
        fb.copy(from: background("shelf") { self.drawShelfWall($0) })

        let leftW = max(176, min(252, W * 42 / 100))
        let entry = model.selectedEntry
        updatePreview(for: entry)

        // TV on a little wooden stand.
        let avail = H - ConsoleMenu.headerH - ConsoleMenu.footerH
        var sw = leftW - 50, sh = sw * 3 / 4
        let maxSh = max(60, avail * 44 / 100)
        if sh > maxSh { sh = maxSh; sw = sh * 4 / 3 }
        let tvW = sw + 36
        let tvX = 6 + (leftW - tvW) / 2, tvY = ConsoleMenu.headerH + 24
        let screen = Props.tv(fb, tvX, tvY, screenW: sw, screenH: sh, led: true)
        let standY = tvY + sh + 18
        fb.fill(4, standY, leftW + 6, 3, Wood.hi)
        fb.fill(4, standY + 3, leftW + 6, 5, Wood.base)
        fb.fill(4, standY + 8, leftW + 6, 1, Wood.deep)
        fb.ditherOverlay(4, standY + 9, leftW + 6, 2, Wood.deep, 0.5)

        infoBox(entry, x: 6, y: standY + 14, w: leftW + 2, h: H - ConsoleMenu.footerH - 6 - (standY + 14))
        bookcase(x0: leftW + 18, y0: ConsoleMenu.headerH + 6, x1: W - 6, y1: H - ConsoleMenu.footerH - 3)
        header(pal)

        let items: [(NavAction, String)] = model.searchActive
            ? [(.confirm, "DONE"), (.back, "CLEAR")]
            : [(.confirm, model.selectedID == AppModel.addSlotID ? "ADD" : "PLAY"), (.favorite, "FAVORITE"), (.prevTab, "SHELF"), (.search, "FIND"), (.menu, "OPTIONS")]
        promptBar(items, y: H - 13, fg: pal.text, dimC: C(0x5A4A66), bg: C(0x150E1A))
        fb.fill(0, H - ConsoleMenu.footerH, W, 1, Wood.dark)

        return ScreenRenderer.Overlay(exchange: preview, x: Double(screen.x), y: Double(screen.y), w: Double(screen.w), h: Double(screen.h),
                                      crt: model.displayOptions.crt || theme == .shelf)
    }

    func drawShelfWall(_ b: Framebuffer) {
        b.ditherGradient(0, 0, b.width, b.height, p.bg)
        // Wallpaper: little diamonds on a dithered stripe.
        for y in stride(from: 30, to: b.height, by: 14) {
            for x in stride(from: (y / 14) % 2 * 7, to: b.width, by: 14) {
                let c = C(0x3A2A46)
                b.set(x, y - 1, c); b.set(x - 1, y, c); b.set(x + 1, y, c); b.set(x, y + 1, c)
            }
        }
        for x in stride(from: 0, to: b.width, by: 28) { b.ditherFill(x, 22, 2, b.height, C(0x2A1D33), C(0x32233D), 0.5) }
        // Header band
        b.ditherGradient(0, 0, b.width, ConsoleMenu.headerH, [C(0x1A1120), C(0x22172A)])
        b.fill(0, ConsoleMenu.headerH, b.width, 1, Wood.deep)
        b.fill(0, ConsoleMenu.headerH + 1, b.width, 1, Wood.mid)
        b.ditherOverlay(0, ConsoleMenu.headerH + 2, b.width, 3, C(0x140C18), 0.5)
    }

    func header(_ pal: MenuPalette) {
        let W = fb.width
        let lx = 8 + headerInset
        fb.text("RETROSHELF", lx + 1, 5, pal.accent, scale: 2)
        fb.text("RETROSHELF", lx, 4, pal.text, scale: 2)

        // Right: clock + input device
        let clock = clockText
        fb.textRight(clock, W - 8, 8, pal.textDim)
        let icon = InputManager.shared.lastInputWasController ? Props.pad : Props.keyboard
        fb.sprite(icon, W - 22 - PixelFont.width(clock), 7, tint: model.controllersConnected > 0 ? C(0x8FD18F) : pal.textDim)

        let x0 = 136 + headerInset, x1 = W - 40 - PixelFont.width(clock)
        if model.searchActive || !model.search.isEmpty {
            let bw = min(220, x1 - x0)
            fb.cutRect(x0, 4, bw, 14, pal.text, cut: 1)
            fb.fill(x0 + 1, 5, bw - 2, 12, C(0x1A1120))
            let caret = model.searchActive && Int(t * 2) % 2 == 0 ? "_" : ""
            fb.textFit("FIND: " + model.search + caret, x0 + 5, 8, pal.text, maxWidth: bw - 10)
            addHit(x0, 4, bw, 14, .search)
            return
        }
        tabs(x0: x0, x1: x1, y: 4, pal: pal, selectedFill: pal.text, selectedText: pal.boxText, idleFill: C(0x3A2A46), idleText: pal.textDim)
    }

    /// Collection tabs; scrolls horizontally to keep the current one visible.
    func tabs(x0: Int, x1: Int, y: Int, pal: MenuPalette, selectedFill: UInt32, selectedText: UInt32, idleFill: UInt32, idleText: UInt32) {
        let cols = model.collections
        let widths = cols.map { PixelFont.width(PixelFont.sanitize($0.title)) + 12 }
        var positions: [Int] = []
        var x = 0
        for w in widths { positions.append(x); x += w + 3 }
        let sel = cols.firstIndex(of: model.collection) ?? 0
        let room = x1 - x0
        var offset = 0
        if x > room {
            let selEnd = positions[sel] + widths[sel]
            offset = max(0, min(x - room, selEnd - room + 20))
            if positions[sel] - offset < 0 { offset = positions[sel] }
        }
        for (i, c) in cols.enumerated() {
            let tx = x0 + positions[i] - offset
            guard tx + widths[i] > x0 - 2, tx < x1 else { continue }
            let selected = i == sel
            let hovered = hover == .tab(c)
            let ty = selected ? y : y + 1
            fb.cutRect(tx, ty, widths[i], selected ? 15 : 13, selected ? selectedFill : (hovered ? mix(idleFill, selectedFill, 0.25) : idleFill), cut: 1)
            fb.text(PixelFont.sanitize(c.title), tx + 6, ty + 4, selected ? selectedText : idleText)
            addHit(tx, y, widths[i], 15, .tab(c))
        }
        if offset > 0 { fb.sprite(Props.arrowRight, x0 - 6, y + 4, flipX: true, tint: pal.textDim) }
        if x - offset > room { fb.sprite(Props.arrowRight, x1 + 2, y + 4, tint: pal.textDim) }
    }

    func bookcase(x0: Int, y0: Int, x1: Int, y1: Int) {
        let w = x1 - x0, h = y1 - y0
        guard w > 60, h > 60 else { return }
        // Frame
        fb.fill(x0 - 1, y0 + 2, w + 4, h, Wood.deep)  // shadow
        fb.fill(x0, y0, w, h, Wood.mid)
        fb.fill(x0, y0, w, 1, Wood.hi)
        fb.fill(x0, y0, 1, h, Wood.base)
        fb.fill(x0 + w - 1, y0, 1, h, Wood.dark)
        let ix = x0 + 6, iy = y0 + 6, iw = w - 12, ih = h - 12
        if shelfLayer == nil || shelfLayer!.width != iw || shelfLayer!.height != ih { shelfLayer = Framebuffer(width: iw, height: ih) }
        let layer = shelfLayer!

        // Back panel
        layer.fill(0, 0, iw, ih, Wood.back)
        for x in stride(from: 21, to: iw, by: 22) { layer.fill(x, 0, 1, ih, Wood.backLine) }
        layer.ditherOverlay(0, 0, iw, 6, Wood.deep, 0.5)

        let rowH = 58, slotW = 44
        let cols = max(1, (iw - 6) / slotW)
        if !isSnapshot && model.gridColumns != cols { model.gridColumns = cols }
        if !isSnapshot && model.navIsList { model.navIsList = false }
        let ids = model.navIDs
        let offsetX = (iw - cols * slotW) / 2
        let selIndex = ids.firstIndex(of: model.selectedID ?? "") ?? 0
        let selRow = selIndex / cols
        let target = Double(min(max(0, selRow * rowH - (ih - rowH) / 2), max(0, ((ids.count + cols - 1) / cols) * rowH - ih + 16)))
        shelfScroll += (target - shelfScroll) * 0.25
        if abs(target - shelfScroll) < 0.5 { shelfScroll = target }
        let scroll = Int(shelfScroll.rounded())
        let totalRows = max((ids.count + cols - 1) / cols, (ih + scroll) / rowH + 1)

        for r in 0..<totalRows {
            let plankY = r * rowH - scroll + rowH + 6
            guard plankY > -10, plankY - rowH < ih else { continue }
            layer.fill(0, plankY, iw, 2, Wood.hi)
            layer.fill(0, plankY + 2, iw, 4, Wood.base)
            layer.fill(0, plankY + 6, iw, 1, Wood.dark)
            layer.ditherOverlay(0, plankY + 7, iw, 3, Wood.deep, 0.55)
            for c in 0..<cols {
                let i = r * cols + c
                guard i < ids.count else { break }
                let id = ids[i]
                let slotX = offsetX + c * slotW
                let selected = id == model.selectedID
                let hovered = hover == .entry(id)
                if id == AppModel.addSlotID {
                    let cx = slotX + 6, cy = plankY - 42 - (selected ? 4 : 0)
                    for k in stride(from: 0, to: 32, by: 4) { layer.fill(cx + k, cy, 2, 1, p.textDim); layer.fill(cx + k, cy + 41, 2, 1, p.textDim) }
                    for k in stride(from: 0, to: 42, by: 4) { layer.fill(cx, cy + k, 1, 2, p.textDim); layer.fill(cx + 31, cy + k, 1, 2, p.textDim) }
                    layer.textCentered("+", cx + 16, cy + 12, selected ? p.text : p.textDim, scale: 2)
                    layer.textCentered("ADD", cx + 17, cy + 30, selected ? p.text : p.textDim)
                    if selected { selectionMarks(layer, cx, cy, 32, 42) }
                    addVisibleHit(ix + slotX, iy + plankY - 50, slotW, 50, .entry(id), clipY: iy, clipH: ih)
                    continue
                }
                guard let e = model.library.entry(id: id) else { continue }
                let (cw, ch) = CartArt.size(Systems.info(e.system).style)
                let cx = slotX + (slotW - cw) / 2
                let cy = plankY - ch - (selected ? 4 : (hovered ? 2 : 0))
                layer.ditherOverlay(cx + 2, plankY - 1, cw, 1, Wood.deep, 0.6)
                CartArt.draw(layer, e, cx, cy, thumb: thumb(e))
                if e.favorite { layer.sprite(Props.star, cx + cw - 5, cy - 3) }
                if selected { selectionMarks(layer, cx, cy, cw, ch) }
                addVisibleHit(ix + slotX, iy + plankY - 50, slotW, 50, .entry(id), clipY: iy, clipH: ih)
            }
        }
        if ids.isEmpty {
            let bw = min(iw - 20, 220), bx = (iw - bw) / 2
            layer.box(bx, 20, bw, 54, p)
            layer.textCentered(model.collection == .favorites ? "NO FAVORITES YET" : "NOTHING HERE", bx + bw / 2, 30, p.boxText)
            layer.textWrapped(model.collection == .favorites ? "PRESS F ON A GAME TO PIN IT HERE." : (model.search.isEmpty ? "PLAY SOMETHING AND IT WILL SHOW UP HERE." : "NO GAMES MATCH THAT SEARCH."),
                              bx + 10, 44, p.boxTextDim, maxWidth: bw - 20, maxLines: 2)
        }
        fb.blit(layer.pixels, iw, ih, ix, iy)
        // Scroll hints on the frame
        if scroll > 2 { fb.sprite(Props.arrowDown, x0 + w / 2 - 3, y0 + 1, flipY: true, tint: Wood.hi) }
        if scroll < Int(target) || (ids.count + cols - 1) / cols * rowH - scroll > ih + 4 { fb.sprite(Props.arrowDown, x0 + w / 2 - 3, y1 - 5, tint: Wood.hi) }
    }

    private func addVisibleHit(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ t: Target, clipY: Int, clipH: Int) {
        let top = max(y, clipY), bottom = min(y + h, clipY + clipH)
        if bottom > top { addHit(x, top, w, bottom - top, t) }
    }

    /// Bouncing cursor and blinking outline around the selected item.
    func selectionMarks(_ layer: Framebuffer, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        let blink = Int(t * 3) % 2 == 0
        layer.cutOutline(x - 2, y - 2, w + 4, h + 4, blink ? p.cursor : p.highlight, cut: 2)
        let bounce = Int((sin(t * 6) + 1) * 1.5)
        layer.sprite(Props.arrowDown, x + w / 2 - 3, y - 9 - bounce, tint: p.cursor)
    }

    /// Paper card with title, details and the play button.
    func infoBox(_ entry: GameEntry?, x: Int, y: Int, w: Int, h: Int) {
        guard h > 36 else { return }
        let pal = p
        fb.box(x, y, w, h, pal)
        let tx = x + 8, maxW = w - 16
        var ty = y + 8
        guard let entry else {
            fb.text("ADD YOUR GAMES", tx, ty, pal.boxText, scale: 2)
            ty += 20
            fb.textWrapped("PICK GAME FILES YOU OWN, OR DRAG THEM ONTO THIS WINDOW. RETROSHELF FINDS THE RIGHT EMULATOR FOR EACH ONE.",
                           tx, ty, pal.boxTextDim, maxWidth: maxW, maxLines: max(1, (y + h - ty - 24) / 9))
            playButton(x: tx, y: y + h - 21, label: "ADD GAMES", pal: pal)
            return
        }
        let native = entry.nativeID.flatMap(NativeGames.info)
        let system = Systems.info(entry.system)
        let big = PixelFont.wrap(entry.title, maxWidth: maxW, scale: 2, maxLines: 2)
        let useBig = h > 80 && PixelFont.sanitize(entry.title).count <= (maxW / 12) * 2
        if useBig {
            for (i, l) in big.enumerated() { fb.text(l, tx + 1, ty + 1 + i * 16, pal.boxInner, scale: 2); fb.text(l, tx, ty + i * 16, pal.boxText, scale: 2) }
            ty += big.count * 16 + 2
        } else {
            ty += 9 * fb.textWrapped(entry.title, tx, ty, pal.boxText, maxWidth: maxW, maxLines: 2) + 2
        }
        // Meta line with a colored system tag
        let tag = native == nil ? system.short : "ORIGINAL"
        let tagW = PixelFont.width(PixelFont.sanitize(tag)) + 6
        fb.cutRect(tx, ty, tagW, 9, native == nil ? C(system.accentHex) : pal.accent, cut: 1)
        fb.text(PixelFont.sanitize(tag), tx + 3, ty + 1, C(0xFFFFFF))
        let meta = native.map { "\($0.genre) - \($0.players == "1" ? "1P" : "1-2P")" } ?? "\(system.maker) \(system.year)"
        fb.textFit(meta, tx + tagW + 5, ty + 1, pal.boxTextDim, maxWidth: maxW - tagW - 5)
        ty += 13

        let bottomReserve = 26
        let blurbLines = max(0, (y + h - bottomReserve - ty - 9) / 9)
        if blurbLines > 0 {
            if let native {
                ty += 9 * fb.textWrapped(native.blurb, tx, ty, pal.boxText, maxWidth: maxW, maxLines: blurbLines)
            } else {
                let core = model.cores.preferredCore(for: system, override: entry.coreID)
                ty += 9 * fb.textWrapped(entry.fileMissing ? "FILE MISSING - IT MAY HAVE MOVED." : "EMULATOR: \(system.external.map { $0.name.uppercased() } ?? core?.name ?? "NOT INSTALLED YET")",
                                         tx, ty, entry.fileMissing ? pal.accent : pal.boxText, maxWidth: maxW, maxLines: min(2, blurbLines))
            }
        }
        // Stats
        var stats: [String] = []
        if let native, UserDefaults.standard.integer(forKey: "hs.\(native.id)") > 0 { stats.append("HI \(UserDefaults.standard.integer(forKey: "hs.\(native.id)"))") }
        if let played = formatPlayTime(entry.playSeconds) { stats.append("PLAYED \(played)") }
        if stats.isEmpty && entry.lastPlayed == nil { stats.append("NOT PLAYED YET") }
        if y + h - ty > bottomReserve + 8 { fb.textFit(stats.joined(separator: "  "), tx, y + h - bottomReserve - 9, pal.accent, maxWidth: maxW) }

        playButton(x: tx, y: y + h - 21, label: entry.hasAutoState ? "CONTINUE" : "PLAY", pal: pal)
        // Favorite toggle
        let fx = x + w - 24, fy = y + h - 21
        fb.cutRect(fx, fy, 16, 14, pal.boxBorder, cut: 1)
        fb.fill(fx + 1, fy + 1, 14, 11, entry.favorite ? C(0x5A3A1A) : pal.boxInner)
        fb.sprite(Props.star, fx + 4, fy + 3, tint: entry.favorite ? nil : pal.boxTextDim)
        addHit(fx, fy, 16, 14, .prompt(.favorite))
    }

    func playButton(x: Int, y: Int, label: String, pal: MenuPalette) {
        let w = PixelFont.width(label) + 22, h = 14
        let pressedLook = hover == .prompt(.confirm)
        fb.cutRect(x, y + 2, w, h, dim(pal.accent, 0.5), cut: 1)
        fb.cutRect(x, y + (pressedLook ? 1 : 0), w, h, pal.accent, cut: 1)
        fb.fill(x + 1, y + (pressedLook ? 2 : 1), w - 2, 1, mix(pal.accent, C(0xFFFFFF), 0.35))
        fb.sprite(Props.arrowRight, x + 5, y + 3 + (pressedLook ? 1 : 0), tint: C(0xFFFFFF))
        fb.text(label, x + 13, y + 4 + (pressedLook ? 1 : 0), C(0xFFFFFF))
        addHit(x, y, w, h + 2, .prompt(.confirm))
    }
}
