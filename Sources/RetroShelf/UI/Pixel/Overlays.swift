import Foundation

extension ConsoleMenu {
    func drawThemeBackdrop() {
        if theme == .shelf {
            fb.copy(from: background("shelf") { self.drawShelfWall($0) })
        } else {
            fb.copy(from: background("arcade") { self.drawSynthwave($0) })
            drawGridFloor()
        }
    }

    // MARK: Pause

    func renderPause() -> ScreenRenderer.Overlay? {
        guard let session = model.session else { return nil }
        let W = fb.width, H = fb.height, pal = p
        drawThemeBackdrop()
        fb.darken(0, 0, W, H, 0.5)

        // Paused game on the TV / cabinet
        let rotated = session.rotation % 2 == 1
        let aspect = rotated ? 1 / session.aspect : session.aspect
        var sw = W * 52 / 100, sh = Int(Double(sw) / aspect)
        let maxH = H - (theme == .shelf ? 64 : 92)
        if sh > maxH { sh = maxH; sw = Int(Double(sh) * aspect) }
        let screen: Props.Rect
        if theme == .shelf {
            screen = Props.tv(fb, 12, (H - sh - 14) / 2 + 6, screenW: sw, screenH: sh, led: true)
        } else {
            screen = Props.cabinet(fb, 12, (H - sh - 60) / 2, screenW: sw, screenH: sh, title: session.entry.title, p: pal, t: t)
        }

        // Menu window
        let bx = screen.x + sw + (theme == .shelf ? 40 : 30), bw = W - bx - 10
        let items = model.pauseItems
        let big = bw - 40 >= 15 * 12
        let rowH = big ? 20 : 13
        let bh = 40 + items.count * rowH + 16
        let by = (H - bh) / 2
        fb.box(bx, by, bw, bh, pal)
        fb.text("PAUSED", bx + 10, by + 9, pal.accent, scale: 2)
        fb.textFit(session.entry.title, bx + 10, by + 27, pal.boxTextDim, maxWidth: bw - 20)
        for (i, item) in items.enumerated() {
            let ry = by + 40 + i * rowH
            let selected = i == model.pauseIndex
            let color = !item.enabled ? mix(pal.boxFill, pal.boxTextDim, 0.5) : (selected ? pal.boxText : pal.boxTextDim)
            if selected {
                fb.fill(bx + 6, ry - 2, bw - 12, rowH - 2, pal.boxInner)
                if Int(t * 4) % 2 == 0 || true { fb.sprite(Props.arrowRight, bx + 10, ry + (big ? 3 : 1), tint: pal.cursor) }
            }
            fb.text(PixelFont.sanitize(item.title), bx + 20, ry + (big ? 1 : 1), color, scale: big ? 2 : 1)
            addHit(bx + 4, ry - 2, bw - 8, rowH, .pause(i))
        }
        promptBar([(.confirm, "SELECT"), (.back, "RESUME")], y: H - 13, fg: pal.text, dimC: C(0x4A3A5A), bg: C(0x0B070F))
        return ScreenRenderer.Overlay(exchange: session.frames, x: Double(screen.x), y: Double(screen.y), w: Double(screen.w), h: Double(screen.h),
                                      crt: model.displayOptions.crt, rotation: session.rotation)
    }

    // MARK: Options

    func renderOptions() {
        let W = fb.width, H = fb.height, pal = p
        fb.darken(0, 0, W, H, 0.55)
        let rows = model.optionRows
        let bw = min(W - 30, 300), rowH = 14
        let bh = 34 + rows.count * rowH + 8
        let bx = (W - bw) / 2, by = max(4, (H - bh) / 2)
        fb.box(bx, by, bw, bh, pal)
        fb.text("OPTIONS", bx + 10, by + 9, pal.accent, scale: 2)
        for (i, row) in rows.enumerated() {
            let ry = by + 32 + i * rowH
            let selected = i == model.optionsIndex
            if selected {
                fb.fill(bx + 6, ry - 3, bw - 12, rowH - 1, pal.boxInner)
                fb.sprite(Props.arrowRight, bx + 9, ry, tint: pal.cursor)
            }
            fb.text(row.label, bx + 18, ry, selected ? pal.boxText : pal.boxTextDim)
            if let value = row.value {
                let vx = bx + bw - 12
                if let level = row.level {
                    let segs = 10, segW = 5
                    let x0 = vx - segs * (segW + 1)
                    for k in 0..<segs { fb.fill(x0 + k * (segW + 1), ry, segW, 7, k < level ? pal.accent : pal.boxInner) }
                } else {
                    let text = selected && row.cycles ? "< \(value) >" : value
                    fb.textRight(text, vx, ry, selected ? pal.accent : pal.boxText)
                }
            }
            addHit(bx + 4, ry - 3, bw - 8, rowH, .option(i))
        }
    }

    // MARK: Dialog

    func renderDialog(_ d: MenuDialog) {
        let W = fb.width, H = fb.height, pal = p
        fb.darken(0, 0, W, H, 0.5)
        let bw = min(W - 30, 320)
        let lines = PixelFont.wrap(d.message, maxWidth: bw - 24, maxLines: 8)
        var progress: Double?
        var failed: String?
        if let coreID = d.progressCoreID {
            switch model.cores.states[coreID] {
            case .downloading(let v)?: progress = v
            case .failed(let msg)?: failed = msg
            case nil: break
            }
        }
        let bh = 36 + lines.count * 9 + (progress != nil || failed != nil ? 16 : 0) + 28
        let bx = (W - bw) / 2, by = (H - bh) / 2
        fb.box(bx, by, bw, bh, pal)
        fb.textFit(d.title, bx + 12, by + 10, pal.accent, maxWidth: bw - 24, scale: 2)
        for (i, l) in lines.enumerated() { fb.text(l, bx + 12, by + 30 + i * 9, pal.boxText) }
        var y = by + 32 + lines.count * 9
        if let progress {
            fb.rect(bx + 12, y, bw - 24, 8, pal.boxText)
            fb.fill(bx + 14, y + 2, Int(Double(bw - 28) * progress), 4, pal.accent)
            y += 16
        } else if let failed {
            fb.textFit("FAILED: " + failed, bx + 12, y, pal.accent, maxWidth: bw - 24)
            y += 16
        }
        // Buttons, right aligned
        var x = bx + bw - 12
        for (i, label) in d.buttons.enumerated().reversed() {
            let text = PixelFont.sanitize(label)
            let w = PixelFont.width(text) + 16
            x -= w
            let selected = i == d.selected
            fb.cutRect(x, y + 2, w, 15, selected ? pal.accent : pal.boxInner, cut: 1)
            fb.text(text, x + 8, y + 6, selected ? C(0xFFFFFF) : pal.boxText)
            addHit(x, y + 2, w, 15, .dialogButton(i))
            x -= 6
        }
    }

    // MARK: Boot

    func renderBoot() -> ScreenRenderer.Overlay? {
        guard let session = model.session else { return nil }
        if seenLaunch != model.launchCount {
            seenLaunch = model.launchCount
            bootStart = t; bootStage = 0; bootReported = false
        }
        let bt = t - bootStart
        let W = fb.width, H = fb.height, pal = p
        let total = theme == .shelf ? 2.6 : 2.3
        func stage(_ n: Int, at time: Double, _ sound: ChipSynth.SFX...) {
            if bootStage < n && bt >= time { bootStage = n; for s in sound { AudioOutput.shared.uiSound(s) } }
        }

        if theme == .shelf {
            stage(1, at: 0, SFXLib.insert)
            stage(2, at: 0.75, [.init(.noise, 1500, 300, 0.07, vol: 0.25)])
            stage(3, at: 1.15, SFXLib.boot, SFXLib.bootBass)
            if bt < 1.05 {
                drawThemeBackdrop()
                fb.darken(0, 0, W, H, 0.6)
                let cy = H / 2 + 10
                // Cart drops into the console, drawn at 2x.
                let (cw, ch) = CartArt.size(Systems.info(session.entry.system).style)
                let cart = Framebuffer(width: cw, height: ch)
                cart.clear(C(0x010203))
                CartArt.draw(cart, session.entry, 0, 0, thumb: thumb(session.entry))
                let drop = min(1, bt / 0.7)
                let eased = drop * drop
                let cartY = Int(Double(cy - ch * 2 - 50) + eased * Double(ch * 2 + 2))
                let visibleH = max(0, min(ch, (cy - cartY) / 2 + 1))
                fb.blitScaled(cart, 0, 0, cw, visibleH, W / 2 - cw, cartY, scale: 2, transparent: C(0x010203))
                Props.console(fb, W / 2, cy - 2, led: bt > 0.75)
                if bt > 0.75 && bt < 0.85 { fb.ditherOverlay(0, 0, W, H, C(0xFFFFFF), 0.25) }
            } else {
                fb.clear(C(0x000000))
                let lt = bt - 1.05
                let landY = H / 2 - 22
                let y = lt < 0.35 ? Int(-30 + (Double(landY + 30)) * pow(lt / 0.35, 2)) : landY - Int(max(0, sin((lt - 0.35) * 18) * 6 * exp(-(lt - 0.35) * 6)))
                fb.textCentered("RETROSHELF", W / 2 + 2, y + 2, C(0x5A1A14), scale: 4)
                fb.textCentered("RETROSHELF", W / 2, y, pal.text, scale: 4)
                if lt > 0.5 {
                    fb.textCentered("HOME GAME SYSTEM", W / 2, landY + 40, pal.textDim)
                    // Sparkle sweep across the logo
                    let sx = W / 2 - 120 + Int((lt - 0.5) * 400)
                    for k in 0..<3 { fb.set(sx + k * 9, landY + 6 + k * 7, C(0xFFFFFF)); fb.set(sx + k * 9 + 1, landY + 6 + k * 7, pal.accent2) }
                }
                if bt > total - 0.35 { fb.ditherOverlay(0, 0, W, H, C(0x000000), (bt - (total - 0.35)) / 0.35) }
            }
        } else {
            stage(1, at: 0.45, SFXLib.coin)
            stage(2, at: 1.0, SFXLib.select)
            stage(3, at: 1.75, SFXLib.powerOn)
            fb.clear(C(0x05020A))
            if bt < 1.75 {
                let blink = Int(bt * 4) % 2 == 0
                if bt < 0.45 {
                    if blink { fb.textCentered("INSERT COIN", W / 2, H / 2 - 30, pal.highlight, scale: 2) }
                    let coinY = Int(-10 + bt / 0.45 * Double(H / 2 + 14))
                    fb.spriteScaled(Props.coin, W / 2 - 8, coinY, scale: 2)
                } else {
                    fb.textCentered("CREDIT 01", W / 2, H / 2 - 40, pal.highlight)
                }
                fb.cutRect(W / 2 - 14, H / 2 + 20, 28, 30, C(0x2A1440), cut: 2)
                fb.fill(W / 2 - 2, H / 2 + 26, 4, 14, C(0x000000))
                fb.textCentered("25C", W / 2, H / 2 + 42, pal.textDim)
                if bt > 1.0 {
                    fb.textOutlined("PLAYER 1", W / 2 - PixelFont.width("PLAYER 1", scale: 3) / 2, H / 2 - 22, pal.accent, outline: C(0x2A0A30), scale: 3)
                    fb.textCentered(PixelFont.fit(session.entry.title, maxWidth: W - 40), W / 2, H / 2 + 6, pal.accent2)
                }
            } else {
                // CRT power-on line
                let pt = min(1, (bt - 1.75) / 0.4)
                let lineH = max(1, Int(Double(H) * pt * pt))
                fb.fill(0, (H - lineH) / 2, W, lineH, mix(C(0xFFFFFF), C(0x05020A), pt))
                fb.fill(W / 2 - Int(Double(W / 2) * min(1, pt * 3)), H / 2, Int(Double(W) * min(1, pt * 3)), 1, C(0xFFFFFF))
            }
            for y in stride(from: 0, to: H, by: 2) { fb.ditherOverlay(0, y, W, 1, C(0x000000), 0.2) }
        }
        if bt >= total && !bootReported {
            bootReported = true
            DispatchQueue.main.async { self.model.bootFinished() }
        }
        return nil
    }
}
