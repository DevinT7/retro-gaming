import Foundation

/// "Neon Arcade" theme: synthwave sunset, an arcade cabinet preview and a game-select list.
extension ConsoleMenu {
    static func badge(_ id: SystemID) -> String {
        switch id {
        case .original: "RS"; case .nes: "NES"; case .snes: "SNES"; case .genesis: "GEN"; case .sms: "SMS"
        case .gamegear: "GG"; case .pce: "PCE"; case .gb: "GB"; case .gbc: "GBC"; case .gba: "GBA"; case .n64: "N64"
        case .psx: "PS1"; case .arcade: "ARC"; case .atari2600: "2600"; case .atari7800: "7800"
        case .saturn: "SAT"; case .ps2: "PS2"; case .dreamcast: "DC"; case .gamecube: "GCN"; case .wii: "WII"
        case .nds: "DS"; case .psp: "PSP"; case .xbox: "XBOX"
        }
    }

    func renderArcade() -> ScreenRenderer.Overlay? {
        let W = fb.width, H = fb.height
        let pal = p
        fb.copy(from: background("arcade") { self.drawSynthwave($0) })
        drawGridFloor()
        if !isSnapshot && !model.navIsList { model.navIsList = true }
        if !isSnapshot && model.gridColumns != 1 { model.gridColumns = 1 }

        let entry = model.selectedEntry
        updatePreview(for: entry)

        // Header
        fb.textOutlined("RETROSHELF", 10 + headerInset, 6, pal.accent, outline: C(0x2A0A30), scale: 2)
        fb.text("ARCADE", 136 + headerInset, 12, Int(t * 7) % 37 == 0 ? pal.textDim : pal.accent2)
        let clock = clockText
        fb.textRight(clock, W - 8, 9, pal.textDim)
        let credits = "CREDIT \(String(format: "%02d", min(99, model.launchCount)))"
        fb.textRight(credits, W - 18 - PixelFont.width(clock), 9, pal.highlight)

        // Cabinet
        let avail = H - 30 - ConsoleMenu.footerH
        var sw = max(130, min(240, W * 38 / 100)), sh = sw * 3 / 4
        if sh + 64 > avail { sh = avail - 64; sw = sh * 4 / 3 }
        let screen = Props.cabinet(fb, 10, 30, screenW: sw, screenH: sh, title: entry?.title ?? "ADD GAMES", p: pal, t: t)
        let listX = 10 + sw + 24 + 14

        // Collection selector / search above the list
        let listW = W - listX - 8
        let selY = 30
        if model.searchActive || !model.search.isEmpty {
            fb.cutRect(listX, selY, listW, 14, pal.accent2, cut: 1)
            fb.fill(listX + 1, selY + 1, listW - 2, 12, C(0x0B0614))
            let caret = model.searchActive && Int(t * 2) % 2 == 0 ? "_" : ""
            fb.textFit("FIND: " + model.search + caret, listX + 6, selY + 4, pal.text, maxWidth: listW - 12)
            addHit(listX, selY, listW, 14, .search)
        } else {
            let title = PixelFont.sanitize(model.collection.title)
            let blink = Int(t * 2) % 2 == 0
            fb.textCentered(title, listX + listW / 2, selY + 4, pal.highlight)
            fb.text("<", listX + 4, selY + 4, blink ? pal.accent : pal.textDim)
            fb.text(">", listX + listW - 9, selY + 4, blink ? pal.accent : pal.textDim)
            addHit(listX, selY, 20, 14, .tabArrow(-1))
            addHit(listX + listW - 20, selY, 20, 14, .tabArrow(1))
            fb.fill(listX, selY + 14, listW, 1, pal.accent)
        }

        // List
        let infoH = 24
        let ly = selY + 20, lh = H - ConsoleMenu.footerH - infoH - 8 - ly
        fb.darken(listX, ly, listW, lh, 0.45)
        fb.ditherOverlay(listX, ly, listW, lh, C(0x0B0614), 0.6)
        fb.cutOutline(listX, ly, listW, lh, dim(pal.accent2, 0.6), cut: 2)
        let rowH = 12
        let visible = max(1, (lh - 6) / rowH)
        let ids = model.navIDs
        let sel = ids.firstIndex(of: model.selectedID ?? "") ?? 0
        let target = Double(max(0, min(sel - visible / 2, ids.count - visible)))
        listScroll += (target - listScroll) * 0.3
        if abs(listScroll - target) < 0.02 { listScroll = target }
        let first = Int(listScroll.rounded(.down))
        let frac = Int(((listScroll - Double(first)) * Double(rowH)).rounded())
        for k in 0...(visible) {
            let i = first + k
            guard i >= 0, i < ids.count else { continue }
            let ry = ly + 3 + k * rowH - frac
            guard ry >= ly + 2, ry + rowH <= ly + lh - 1 else { continue }
            let id = ids[i]
            let selected = id == model.selectedID
            let hovered = hover == .entry(id)
            if selected {
                fb.fill(listX + 3, ry, listW - 6, rowH - 1, pal.accent)
                fb.fill(listX + 3, ry - 1, listW - 6, 1, pal.accent2)
                fb.fill(listX + 3, ry + rowH - 1, listW - 6, 1, pal.accent2)
            } else if hovered {
                fb.fill(listX + 3, ry, listW - 6, rowH - 1, C(0x2A1248))
            }
            let textC = selected ? C(0x140A2A) : pal.text
            if id == AppModel.addSlotID {
                fb.text("+ ADD GAMES...", listX + 12, ry + 2, selected ? textC : pal.highlight)
            } else if let e = model.library.entry(id: id) {
                if selected && Int(t * 4) % 2 == 0 { fb.sprite(Props.arrowRight, listX + 5, ry + 2, tint: C(0xFFFFFF)) }
                let b = ConsoleMenu.badge(e.system)
                let bc = e.isNative ? pal.accent2 : C(Systems.info(e.system).accentHex)
                fb.text(b, listX + 12, ry + 2, selected ? textC : mix(bc, C(0xFFFFFF), 0.3))
                let tx = listX + 42
                fb.textFit(e.title, tx, ry + 2, textC, maxWidth: listW - 42 - (e.favorite ? 16 : 6))
                if e.favorite { fb.sprite(Props.star, listX + listW - 13, ry + 2) }
            }
            addHit(listX + 2, ry, listW - 4, rowH, .entry(id))
        }
        if ids.isEmpty {
            fb.textCentered(model.collection == .favorites ? "NO FAVORITES YET" : "NO GAMES FOUND", listX + listW / 2, ly + 16, pal.accent)
            fb.textCentered(model.collection == .favorites ? "PRESS F ON A GAME" : "TRY ANOTHER LIST", listX + listW / 2, ly + 28, pal.textDim)
        }
        // Scrollbar
        if ids.count > visible {
            let barH = max(8, (lh - 8) * visible / ids.count)
            let barY = ly + 4 + Int(Double(lh - 8 - barH) * listScroll / Double(max(1, ids.count - visible)))
            fb.fill(listX + listW - 3, barY, 1, barH, pal.accent2)
        }

        // Info strip
        let iy = ly + lh + 4
        fb.cutRect(listX, iy, listW, infoH, C(0x140A2A), cut: 2)
        fb.cutOutline(listX, iy, listW, infoH, dim(pal.accent, 0.7), cut: 2)
        if let e = entry {
            let native = e.nativeID.flatMap(NativeGames.info)
            let hs = native.map { UserDefaults.standard.integer(forKey: "hs.\($0.id)") } ?? 0
            let line1 = native.map { "\($0.genre)  \($0.players == "1" ? "1P" : "1-2P")" } ?? Systems.info(e.system).name
            fb.textFit(line1, listX + 6, iy + 4, pal.accent2, maxWidth: listW - 12)
            var line2 = hs > 0 ? "HI-SCORE \(String(format: "%06d", hs))" : (formatPlayTime(e.playSeconds).map { "PLAYED \($0)" } ?? "NEW CHALLENGER")
            if e.hasAutoState { line2 += "  - CONTINUE AVAILABLE" }
            fb.textFit(line2, listX + 6, iy + 14, pal.highlight, maxWidth: listW - 12)
        } else {
            fb.textFit("DRAG GAME FILES ONTO THE WINDOW", listX + 6, iy + 9, pal.highlight, maxWidth: listW - 12)
        }

        let items: [(NavAction, String)] = model.searchActive
            ? [(.confirm, "DONE"), (.back, "CLEAR")]
            : [(.confirm, model.selectedID == AppModel.addSlotID ? "ADD" : "START"), (.favorite, "FAVORITE"), (.prevTab, "LIST"), (.search, "FIND"), (.menu, "OPTIONS")]
        promptBar(items, y: H - 13, fg: pal.accent2, dimC: C(0x3A2A5A), bg: C(0x07030E))
        fb.fill(0, H - ConsoleMenu.footerH, W, 1, pal.accent)

        return ScreenRenderer.Overlay(exchange: preview, x: Double(screen.x), y: Double(screen.y), w: Double(screen.w), h: Double(screen.h), crt: true)
    }

    var horizonY: Int { fb.height * 62 / 100 }

    func drawSynthwave(_ b: Framebuffer) {
        let H = b.height, W = b.width, hy = horizonY
        b.ditherGradient(0, 0, W, hy, p.bg)
        var rng = SeededRNG(9)
        for _ in 0..<(W * hy / 900) {
            let x = Int.random(in: 0..<W, using: &rng), y = Int.random(in: 0..<(hy * 2 / 3), using: &rng)
            b.set(x, y, Bool.random(using: &rng) ? C(0xFFFFFF) : C(0x8A6AC8))
        }
        // Striped sun
        let r = H / 4, cx = W * 70 / 100, cy = hy - r / 3
        let sunStops: [UInt32] = [C(0xFFE45E), C(0xFF9A3C), C(0xFF4FA3), C(0xC2257E)]
        for dy in -r...r {
            let y = cy + dy
            guard y < hy else { continue }
            let span = Int(Double(r * r - dy * dy).squareRoot())
            let f = Double(dy + r) / Double(2 * r) * Double(sunStops.count - 1)
            let i = min(sunStops.count - 2, Int(f))
            if dy > 0 && (dy % 7) < 1 + dy * 3 / max(1, r) { continue }   // horizontal sun stripes
            for x in (cx - span)...(cx + span) { b.set(x, y, Framebuffer.ditherOn(x, y, f - Double(i)) ? sunStops[i + 1] : sunStops[i]) }
        }
        // Mountains
        var mr = SeededRNG(4)
        var heights: [Int] = []
        var hcur = 20
        for _ in 0..<W { hcur = max(6, min(46, hcur + Int.random(in: -2...2, using: &mr))); heights.append(hcur) }
        for x in 0..<W {
            let mh = heights[x]
            b.fill(x, hy - mh, 1, mh, C(0x1A0830))
            b.set(x, hy - mh, C(0xB0307A))
        }
        b.fill(0, hy, W, H - hy, C(0x0A0316))
        b.fill(0, hy, W, 1, C(0xFF4FA3))
    }

    func drawGridFloor() {
        let W = fb.width, H = fb.height, hy = horizonY
        let pink = C(0xD63A8C), faint = C(0x5A1A4A)
        let scrollF = (t * 0.5).truncatingRemainder(dividingBy: 1)
        for i in 0..<12 {
            let pz = (Double(i) + scrollF) / 12
            let y = hy + Int(pow(pz, 2.3) * Double(H - hy))
            guard y > hy, y < H else { continue }
            fb.fill(0, y, W, 1, pz < 0.25 ? faint : pink)
        }
        let vx = W / 2
        for i in -14...14 {
            let bx = vx + i * W / 9
            fb.line(vx + i * 6, hy + 1, bx, H, abs(i) > 9 ? faint : pink)
        }
    }
}
