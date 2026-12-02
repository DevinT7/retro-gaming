import Foundation

/// HUD, dialogue, menus and full-screen cards.
extension CinderRidge {
    static let cream = hexC(0xF2E6CC), dimText = hexC(0xA8987C), accent = hexC(0xF0A050), border = hexC(0xB89868), ink = hexC(0x17120F)

    func panel(_ cv: CRCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int, alpha: Int = 225, fill: UInt32 = CinderRidge.ink, edge: UInt32 = CinderRidge.border) {
        cv.roundRect(x, y, w, h, 5, edge, alpha)
        cv.roundRect(x + 1, y + 1, w - 2, h - 2, 4, fill, alpha)
        cv.fillA(x + 4, y + 2, w - 8, 1, hexC(0xFFFFFF), 16)
    }

    func button(_ cv: CRCanvas, _ x: Int, _ y: Int, _ label: String) {
        let colors: [String: UInt32] = ["A": hexC(0x7AC070), "B": hexC(0xE06A5A), "X": hexC(0x6AA0E0), "Y": hexC(0xE8C860)]
        let c = colors[label] ?? CinderRidge.cream
        cv.circle(x + 6, y + 6, 6, shade(c, 0.55))
        cv.circle(x + 6, y + 5, 6, c)
        cv.text(label, x + 6 - CRCanvas.textWidth(label) / 2, y + 1, hexC(0x1A1410))
    }

    // MARK: Overlay root

    func drawOverlay(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        if mode == .ending {
            drawEndingText(cv)
            drawFade(cv)
            return
        }
        drawPhotoFlash(cv)
        if activity == .finder { drawFinder(cv); drawFade(cv); return }
        if activity == .stars { drawStars(cv); drawFade(cv); return }
        if activity == .photo { drawViewfinder(cv); return }
        if hurtFlash > 0 {
            let a = hurtFlash * 9
            for i in 0..<14 {
                let k = a * (14 - i) / 14
                cv.fillA(0, i, W, 1, hexC(0xC02020), k); cv.fillA(0, H - 1 - i, W, 1, hexC(0xC02020), k)
                cv.fillA(i, 0, 1, H, hexC(0xC02020), k); cv.fillA(W - 1 - i, 0, 1, H, hexC(0xC02020), k)
            }
        }
        if hp <= 2 && maxHp > 0 && dialog == nil && (t / 30) % 2 == 0 {
            for i in 0..<8 { cv.fillA(0, i, W, 1, hexC(0x801010), (8 - i) * 6); cv.fillA(0, H - 1 - i, W, 1, hexC(0x801010), (8 - i) * 6) }
        }
        if pageView == nil && !menuOpen {
            drawHUD(cv)
            if dialog == nil && fade == nil && activity == nil { drawPrompt(cv) }
            drawBanner(cv)
            if activity == .fishing { drawFishingUI(cv) }
            if activity == .shop { drawShop(cv) }
            if let _ = dialog { drawDialog(cv) }
        }
        drawSaveIndicator(cv)
        if menuOpen { drawMenu(cv) }
        if let n = pageView { drawPage(cv, n) }
        drawFade(cv)
    }

    func drawFade(_ cv: CRCanvas) {
        guard let f = fade else { return }
        let half = Double(f.dur) / 2
        let k = Double(f.t) < half ? Double(f.t) / half : (Double(f.dur) - Double(f.t)) / half
        cv.fillA(0, 0, CinderRidge.W, CinderRidge.H, f.color, Int(max(0, min(1, k * 1.15)) * 256))
    }

    // MARK: HUD

    func drawHUD(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        drawStatus(cv)
        // Clock and day
        let hour = Int(minutes / 60) % 24, minute = Int(minutes) % 60
        let ampm = hour >= 12 ? "PM" : "AM"
        let h12 = hour % 12 == 0 ? 12 : hour % 12
        let clock = String(format: "%d:%02d %@", h12, minute, ampm)
        let dayLabel = flag("epilogue") ? "SUMMER" : "DAY \(min(day, 99))"
        let label = "\(dayLabel)   \(clock)" + (map.interior ? "" : "   \(weatherName)")
        let lw = CRCanvas.textWidth(label) + 34
        panel(cv, W - lw - 8, 6, lw, 20, alpha: 190)
        let night = isNight
        if night {
            cv.circle(W - lw + 6, 16, 5, hexC(0xE8E4D0)); cv.circle(W - lw + 8, 14, 4, CinderRidge.ink)
        } else {
            cv.glow(W - lw + 6, 16, 9, hexC(0xFFC860), 120); cv.circle(W - lw + 6, 16, 4, hexC(0xFFD870))
        }
        cv.text(label, W - lw + 16, 11, CinderRidge.cream)
        // Objective
        let obj = objective()
        if obj.text != objLast { objLast = obj.text; objFlash = 180 }
        if objFlash > 0 { objFlash -= 1 }
        if !obj.text.isEmpty {
            let lines = CRCanvas.wrap(obj.text, 214)
            let ph = lines.count * 13 + 10
            let pw = 236
            let px = W - pw - 8, py = 30
            let alpha = objFlash > 0 ? 235 : 170
            panel(cv, px, py, pw, ph, alpha: alpha, edge: objFlash > 0 && (objFlash / 10) % 2 == 0 ? CinderRidge.accent : CinderRidge.border)
            let dy = py + 7
            cv.fill(px + 8, dy + 3, 3, 3, CinderRidge.accent); cv.set(px + 9, dy + 2, CinderRidge.accent); cv.set(px + 9, dy + 6, CinderRidge.accent)
            cv.set(px + 7, dy + 4, CinderRidge.accent); cv.set(px + 11, dy + 4, CinderRidge.accent)
            for (i, l) in lines.enumerated() { cv.text(l, px + 16, dy + i * 13, i == 0 && objFlash > 0 ? hexC(0xFFFFFF) : CinderRidge.cream) }
        }
        if map.id == "world", let target = obj.target, dialog == nil { drawMarker(cv, target) }
        // Bottom-left: radio and button hints
        if let _ = pendingCall {
            let pulse = (t / 12) % 2 == 0
            panel(cv, 8, H - 34, 160, 26, alpha: 230, edge: pulse ? CinderRidge.accent : CinderRidge.border)
            cv.blit(CRArtFX.icon(.radio), 14 + (pulse ? 1 : 0), H - 29)
            for r in 0..<3 where (t / 8 + r) % 3 == 0 { cv.ring(24, H - 26, 10 + r * 4, hexC(0xF0D080), 150) }
            let kw = drawKey(cv, 36, H - 27, .y)
            cv.text("Hal is calling", 42 + kw, H - 26, CinderRidge.cream)
        } else if dialog == nil && activity == nil {
            var x = 10
            func hint(_ b: Pad, _ s: String) {
                let kw = drawKey(cv, x, H - 20, b)
                cv.text(s, x + kw + 4, H - 18, CinderRidge.cream, shadow: hexC(0x000000), alpha: 200)
                x += kw + 10 + CRCanvas.textWidth(s)
            }
            if has("axe") { hint(.a, "Axe") }
            hint(.b, "Roll")
            hint(.y, "Radio")
            hint(.start, "Menu")
        }
        if dialog == nil && activity == nil && !bossActive { drawCornerMinimap(cv) }
        // Boss health
        if bossActive, let w = enemies.first(where: { ($0.kind == .warden || $0.kind == .golem) && !$0.dead }) {
            let bw = 260, bx = W / 2 - bw / 2, by = H - 30
            panel(cv, bx - 8, by - 16, bw + 16, 30, alpha: 220)
            cv.textCentered(w.kind == .golem ? "THE SLAG GOLEM" : "THE CINDER WARDEN", W / 2, by - 11, hexC(0xF0A060))
            cv.fill(bx, by + 2, bw, 6, hexC(0x2A1410))
            let k = max(0, w.hp) * bw / (w.kind == .golem ? 6 : 26)
            cv.fill(bx, by + 2, k, 6, hexC(0xE0602A)); cv.fill(bx, by + 2, k, 2, hexC(0xFFB060))
        }
        // Toast
        if toastT > 0 && dialog == nil {
            let a = min(256, toastT * 12)
            let lines = CRCanvas.wrap(toast, 320)
            let w = (lines.map { CRCanvas.textWidth($0) }.max() ?? 0) + 24, h = lines.count * 13 + 10
            let y = H - 64 - h
            panel(cv, W / 2 - w / 2, y, w, h, alpha: a * 230 / 256)
            for (i, l) in lines.enumerated() { cv.textCentered(l, W / 2, y + 6 + i * 13, CinderRidge.cream, alpha: a) }
        }
    }

    func drawMarker(_ cv: CRCanvas, _ target: V2) {
        let W = CinderRidge.W, H = CinderRidge.H
        let sx = target.x - (camX - Double(W) / 2), sy = target.y - (camY - Double(H) / 2)
        let bob = sin(Double(t) * 0.1) * 3
        if sx > 20 && sx < Double(W - 20) && sy > 60 && sy < Double(H - 20) {
            if hypot(target.x - player.x, target.y - player.y) < 40 { return }
            drawDiamond(cv, Int(sx), Int(sy - 34 + bob))
            return
        }
        let cx = Double(W) / 2, cy = Double(H) / 2
        let dx = sx - cx, dy = sy - cy
        let scale = min((Double(W) / 2 - 26) / max(0.001, abs(dx)), (Double(H) / 2 - 30) / max(0.001, abs(dy)))
        let ex = cx + dx * scale, ey = cy + dy * scale
        let a = atan2(dy, dx)
        drawDiamond(cv, Int(ex - cos(a) * 10), Int(ey - sin(a) * 10))
        for i in 0..<6 {
            let r = Double(6 - i)
            let px = ex + cos(a) * Double(i), py = ey + sin(a) * Double(i)
            cv.line(Int(px - sin(a) * r * 0.6), Int(py + cos(a) * r * 0.6), Int(px + sin(a) * r * 0.6), Int(py - cos(a) * r * 0.6), CinderRidge.accent)
        }
    }

    func drawDiamond(_ cv: CRCanvas, _ x: Int, _ y: Int) {
        cv.glow(x, y, 10, CinderRidge.accent, 90)
        for i in 0...5 {
            cv.fill(x - i, y - 5 + i, i * 2 + 1, 1, hexC(0x3A2010))
            cv.fill(x - i, y + 5 - i, i * 2 + 1, 1, hexC(0x3A2010))
        }
        for i in 0...4 {
            cv.fill(x - i, y - 4 + i, i * 2 + 1, 1, CinderRidge.accent)
            cv.fill(x - i, y + 4 - i, i * 2 + 1, 1, i == 4 ? CinderRidge.accent : hexC(0xFFD080))
        }
    }

    func drawPrompt(_ cv: CRCanvas) {
        guard let it = interactTarget() else {
            if has("axe") { return }
            return
        }
        let sx = Int(it.x - (camX - Double(CinderRidge.W) / 2)), sy = Int(it.y - (camY - Double(CinderRidge.H) / 2))
        let kw = usingPad ? 13 : max(13, CRCanvas.textWidth(btn(.a)) + 8)
        let w = CRCanvas.textWidth(it.label) + kw + 12
        let y = max(4, sy - 10 + Int(sin(Double(t) * 0.12) * 1.5))
        panel(cv, sx - w / 2, y, w, 18, alpha: 220)
        drawKey(cv, sx - w / 2 + 3, y + 3, .a)
        cv.text(it.label, sx - w / 2 + kw + 7, y + 5, CinderRidge.cream)
    }

    func drawBanner(_ cv: CRCanvas) {
        guard bannerT > 0 else { return }
        let a: Int
        if bannerT > 170 { a = (200 - bannerT) * 256 / 30 } else if bannerT < 40 { a = bannerT * 256 / 40 } else { a = 256 }
        let W = CinderRidge.W
        let img = CRFont.image(banner, font: CRFont.serif, size: 24, tracking: 0.5)
        let y = 74
        cv.fillA(W / 2 - img.advance / 2 - 60, y + 6, 40, 1, CinderRidge.cream, a * 200 / 256)
        cv.fillA(W / 2 + img.advance / 2 + 20, y + 6, 40, 1, CinderRidge.cream, a * 200 / 256)
        cv.bigTextCentered(banner, W / 2 + 1, baseline: y + 12 + 1, size: 24, font: CRFont.serif, hexC(0x000000), alpha: a * 160 / 256, tracking: 0.5)
        cv.bigTextCentered(banner, W / 2, baseline: y + 12, size: 24, font: CRFont.serif, CinderRidge.cream, alpha: a, tracking: 0.5)
    }

    // MARK: Dialogue

    func portraitFor(_ who: String, radio: Bool) -> Img? {
        let S = CRSprites.shared
        if who == "hal" && !flag("epilogue") { return CRPeople.radioPortrait(led: (t / 10) % 2 == 0) }
        guard let look = CRStory.looks[who] else { return nil }
        let frames = S.portrait(who, look)
        guard let d = dialog else { return frames[0] }
        let typing = d.shown < Double(d.lines[d.idx].text.count)
        if (t % 200) < 7 { return frames[1] }
        if typing && (t / 5) % 2 == 0 { return frames[2] }
        return frames[0]
    }

    func drawDialog(_ cv: CRCanvas) {
        guard let d = dialog, d.idx < d.lines.count else { return }
        let W = CinderRidge.W, H = CinderRidge.H
        let line = d.lines[d.idx]
        let bx = 36, bw = W - 72, bh = 84, by = H - bh - 10
        let isSign = line.who == "sign"
        let narration = line.who.isEmpty
        if line.text.isEmpty && !line.choices.isEmpty {
            drawChoices(cv, d, line, bottom: H - 12)
            return
        }
        if isSign {
            cv.roundRect(bx, by, bw, bh, 6, hexC(0x5A3A22), 240)
            cv.roundRect(bx + 3, by + 3, bw - 6, bh - 6, 4, hexC(0xD8B888), 250)
            for yy in stride(from: by + 10, to: by + bh - 6, by: 9) { cv.fillA(bx + 6, yy, bw - 12, 1, hexC(0xB89868), 120) }
        } else {
            panel(cv, bx, by, bw, bh, alpha: 236)
        }
        var tx = bx + 16
        if !isSign && !narration, let img = portraitFor(line.who, radio: d.radio) {
            let px = bx + 10, py = by + 14
            let radioFrame = line.who == "hal" && !flag("epilogue")
            cv.roundRect(px - 2, py - 2, 60, 60, 4, CinderRidge.border, 255)
            if radioFrame {
                for yy in 0..<56 { for xx in 0..<56 {
                    let n = Noise.white(xx + t, yy, 3)
                    cv.set(px + xx, py + yy, lerpC(hexC(0x1E2A22), hexC(0x3A4A3E), Int(n * 140)))
                } }
            } else {
                cv.fill(px, py, 56, 56, hexC(0x2A3A4A))
                for yy in 0..<56 { cv.fill(px, py + yy, 56, 1, lerpC(hexC(0x4A6A7A), hexC(0x2A2A3A), yy * 4)) }
            }
            cv.blit(img, px + 4, py + 6)
            tx = px + 70
            // Name tag
            let name = (line.who == "hal" && !flag("epilogue") ? "Hal (Radio)" : CRStory.names[line.who] ?? line.who)
            let nw = CRCanvas.textWidth(name) + 16
            panel(cv, tx - 6, by - 11, nw, 18, alpha: 245, fill: hexC(0x2A1E16), edge: CinderRidge.accent)
            cv.text(name, tx + 2, by - 6, hexC(0xFFE0B0))
        }
        let maxW = bx + bw - tx - 18
        let shown = Int(d.shown)
        let full = Canvas_wrap(line.text, maxW)
        var remaining = shown
        let textColor = isSign ? hexC(0x3A2414) : (narration ? hexC(0xE8DCC0) : CinderRidge.cream)
        for (i, l) in full.enumerated() where i < 5 {
            if remaining <= 0 { break }
            let part = String(l.prefix(remaining))
            remaining -= l.count + 1
            cv.text(part, tx, by + 12 + i * 14, textColor, shadow: isSign ? nil : hexC(0x000000))
        }
        let done = d.shown >= Double(line.text.count)
        if done && line.choices.isEmpty && (t / 20) % 2 == 0 {
            let ax = bx + bw - 18, ay = by + bh - 14
            for i in 0..<4 { cv.fill(ax - 3 + i, ay + i, 7 - i * 2, 1, isSign ? hexC(0x5A3A22) : CinderRidge.accent) }
        }
        if done && !line.choices.isEmpty { drawChoices(cv, d, line, bottom: by - 8) }
        if line.text.isEmpty && line.choices.isEmpty { cv.text("...", tx, by + 12, CinderRidge.cream) }
    }

    func drawChoices(_ cv: CRCanvas, _ d: Dialog, _ line: Line, bottom: Int) {
        let W = CinderRidge.W
        let opts = line.choices.map { $0.0 }
        let cw = max(200, (opts.map { CRCanvas.textWidth($0) }.max() ?? 0) + 44)
        let ch = opts.count * 20 + 12
        let cx = W - 36 - cw, cy = bottom - ch
        panel(cv, cx, cy, cw, ch, alpha: 240, edge: CinderRidge.accent)
        if line.who == "wren", let img = portraitFor("wren", radio: false) {
            cv.roundRect(cx - 66, bottom - 60, 60, 60, 4, CinderRidge.border, 255)
            cv.fill(cx - 64, bottom - 58, 56, 56, hexC(0x3A4A3A))
            for yy in 0..<56 { cv.fill(cx - 64, bottom - 58 + yy, 56, 1, lerpC(hexC(0x5A7A5A), hexC(0x2A3A2A), yy * 4)) }
            cv.blit(img, cx - 60, bottom - 52)
            let name = "Wren"
            panel(cv, cx - 66, bottom - 74, CRCanvas.textWidth(name) + 14, 16, alpha: 245, fill: hexC(0x2A1E16), edge: CinderRidge.accent)
            cv.text(name, cx - 59, bottom - 70, hexC(0xFFE0B0))
        }
        for (i, o) in opts.enumerated() {
            let y = cy + 9 + i * 20
            if i == d.sel {
                cv.roundRect(cx + 4, y - 4, cw - 8, 18, 3, hexC(0x4A3424), 255)
                let bump = (t / 8) % 2
                for k in 0..<7 { cv.fill(cx + 10 + bump, y + k, max(1, 4 - abs(k - 3)), 1, CinderRidge.accent) }
            }
            cv.text(o, cx + 22, y, i == d.sel ? hexC(0xFFFFFF) : CinderRidge.dimText)
        }
    }

    func Canvas_wrap(_ s: String, _ w: Int) -> [String] { CRCanvas.wrap(s, w) }

    // MARK: Menu

    var worldMinimap: Img {
        if let m = minimapCache { return m }
        let world = getMap("world")
        let step = 7
        let w = world.w / step, h = world.h / step
        var im = Img(w, h)
        let paper = hexC(0xE8D8B0)
        for y in 0..<h {
            for x in 0..<w {
                let c = world.ground[(y * step + 3) * world.w + x * step + 3]
                let tv = world.terAt(x * step + 3, y * step + 3)
                var m = lerpC(c, paper, 70)
                if tv == .forest { m = shade(m, 0.88) }
                im.px[y * w + x] = m
            }
        }
        // Trees darken the map a little where the forest is thick
        for o in world.objects where o.kind == .tree {
            let x = Int(o.x) / step, y = Int(o.y) / step
            if x > 0, y > 0, x < w, y < h { im.px[y * w + x] = shade(im.px[y * w + x], 0.82) }
        }
        minimapCache = im
        return im
    }

    func drawMenu(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.fillA(0, 0, W, H, hexC(0x08060A), 170)
        let px = 34, py = 22, pw = W - 68, ph = H - 44
        panel(cv, px, py, pw, ph, alpha: 245)
        let tabs = CinderRidge.menuTabs
        let tw = 88
        let startX = W / 2 - tabs.count * tw / 2
        for (i, tname) in tabs.enumerated() {
            let x = startX + i * tw
            if i == menuTab {
                cv.roundRect(x + 6, py + 8, tw - 12, 18, 4, hexC(0x4A3424), 255)
                cv.fill(x + 16, py + 25, tw - 32, 2, CinderRidge.accent)
            }
            cv.textCentered(tname, x + tw / 2, py + 12, i == menuTab ? hexC(0xFFFFFF) : CinderRidge.dimText)
        }
        cv.text("L", px + 12, py + 12, CinderRidge.dimText); cv.textRight("R", px + pw - 12, py + 12, CinderRidge.dimText)
        cv.fillA(px + 10, py + 32, pw - 20, 1, CinderRidge.border, 120)
        let cx = px + 14, cy = py + 40, cw = pw - 28, ch = ph - 54
        switch menuTab {
        case 0: drawMapTab(cv, cx, cy, cw, ch)
        case 1: drawJournalTab(cv, cx, cy, cw, ch)
        case 2: drawItemsTab(cv, cx, cy, cw, ch)
        case 3: drawLogTab(cv, cx, cy, cw, ch)
        case 4: drawAlbumTab(cv, cx, cy, cw, ch)
        default: drawSystemTab(cv, cx, cy, cw, ch)
        }
    }

    func drawMapTab(_ cv: CRCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        let mm = worldMinimap
        let mx = x + (w - mm.w) / 2 - 60, my = y + (h - mm.h) / 2
        cv.roundRect(mx - 4, my - 4, mm.w + 8, mm.h + 8, 4, hexC(0x8A6A48), 255)
        cv.blit(mm, mx, my)
        let step = 7.0
        func mark(_ p: V2, _ label: String, known: Bool = true) {
            guard known else { return }
            let sx = mx + Int(p.x / step), sy = my + Int(p.y / step)
            cv.fill(sx - 1, sy - 1, 3, 3, hexC(0x3A2414))
            let lw = CRCanvas.textWidth(label)
            var lx = sx + 4
            if lx + lw > mx + mm.w - 3 { lx = sx - 4 - lw }
            let ly = min(max(sy - 5, my + 2), my + mm.h - 12)
            cv.roundRect(lx - 2, ly - 1, lw + 4, 12, 2, hexC(0xF0E6CC), 150)
            cv.text(label, lx, ly, hexC(0x3A2414))
        }
        let L = CRLayout.self
        mark(L.towerPos, "Tower Nine"); mark(V2(700, 830), "Mirror Lake"); mark(L.townPos, "Pinecrest"); mark(L.millPos, "Sawmill")
        mark(V2(430, 390), "Fernhollow"); mark(L.silasPos, "Survey Camp"); mark(L.halTowerPos, "Tower Four"); mark(L.start, "Trailhead")
        mark(L.cabinPos, "Elena's Cabin", known: flag("gateOpen")); mark(L.springPos, "Moonspring", known: flag("metElena"))
        mark(L.grovePos, "Heartwood", known: flag("metElena"))
        // Player
        var pp = V2(player.x, player.y)
        if map.id != "world" { pp = returnPoint ?? L.towerDoor }
        if (t / 15) % 2 == 0 {
            let sx = mx + Int(pp.x / step), sy = my + Int(pp.y / step)
            cv.circle(sx, sy, 3, hexC(0xFFFFFF)); cv.circle(sx, sy, 2, hexC(0xE03A3A))
        }
        if let tg = objective().target { drawDiamond(cv, mx + Int(tg.x / step), my + Int(tg.y / step)) }
        // Legend
        let lx = mx + mm.w + 22
        cv.text("CINDER RIDGE", lx, y + 6, CinderRidge.accent)
        cv.text("National Forest", lx, y + 20, CinderRidge.dimText)
        let obj = CRCanvas.wrap(objective().text, 130)
        cv.text("CURRENT TASK", lx, y + 50, CinderRidge.accent)
        for (i, l) in obj.enumerated() { cv.text(l, lx, y + 64 + i * 13, CinderRidge.cream) }
        cv.circle(lx + 4, y + 140, 3, hexC(0xFFFFFF)); cv.circle(lx + 4, y + 140, 2, hexC(0xE03A3A)); cv.text("You", lx + 14, y + 135, CinderRidge.cream)
        drawDiamond(cv, lx + 4, y + 160); cv.text("Objective", lx + 14, y + 155, CinderRidge.cream)
    }

    func drawJournalTab(_ cv: CRCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        cv.text("ELENA'S JOURNAL", x + 4, y + 2, CinderRidge.accent)
        cv.text("\(pages.count) of 6 pages", x + 4, y + 16, CinderRidge.dimText)
        for i in 0..<6 {
            let ry = y + 38 + i * 24
            let got = pages.contains(i + 1)
            if i == menuSel { cv.roundRect(x, ry - 4, 168, 20, 3, hexC(0x4A3424), 255) }
            let title = got ? String(CRStory.journal[i + 1].prefix(while: { $0 != "." })) : "Missing page"
            cv.blit(CRSprites.shared.page, x + 6, ry - 3)
            cv.text("\(i + 1). \(title)", x + 26, ry + 1, got ? (i == menuSel ? hexC(0xFFFFFF) : CinderRidge.cream) : hexC(0x6A5E4E))
        }
        // Preview
        let rx = x + 184, rw = w - 190
        cv.roundRect(rx, y, rw, h, 4, hexC(0xE8DCC0), 245)
        let n = menuSel + 1
        if pages.contains(n) {
            let lines = CRFontWrap(CRStory.journal[n], font: CRFont.serif, size: 14, maxW: rw - 24)
            for (i, l) in lines.enumerated() where i < 10 {
                cv.bigText(l, rx + 12, baseline: y + 24 + i * 19, size: 14, font: CRFont.serif, hexC(0x3A2A1C))
            }
            let label = "Read full page"
            let lw = CRCanvas.textWidth(label)
            cv.text(label, rx + rw - 10 - lw, y + h - 16, hexC(0x8A6A48))
            let kw = usingPad ? 13 : max(13, CRCanvas.textWidth(btn(.a)) + 8)
            drawKey(cv, rx + rw - 16 - lw - kw, y + h - 18, .a)
        } else {
            cv.bigTextCentered("This page is still out there somewhere.", rx + rw / 2, baseline: y + h / 2, size: 14, font: CRFont.serif, hexC(0x8A7A60))
        }
    }

    func drawItemsTab(_ cv: CRCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        var list: [(Img, String)] = []
        func add(_ cond: Bool, _ img: Img, _ name: String) { if cond { list.append((img, name)) } }
        add(has("axe"), CRArtFX.icon(.axe), flag("upAxe") ? "Sharpened Axe" : "Ranger's Axe")
        add(has("lantern"), CRArtFX.icon(.lantern, full: lanternOn), "Elena's Lantern")
        add(has("radio"), CRArtFX.icon(.radio), "Radio")
        add(has("rod"), CRExtraArt.rodIcon, "Abe's Old Rod")
        add(has("camera"), CRExtraArt.cameraIcon, "Camera x\(count("film"))")
        add(has("slingshot"), CRExtraArt.slingshotIcon, "Slingshot")
        add(has("canteen"), CRArtFX.icon(.canteen, full: flag("canteenFull")), flag("canteenFull") ? "Canteen (full)" : "Canteen (empty)")
        add(has("key"), CRArtFX.icon(.key), "Old Iron Key")
        add(has("lure"), CRArtFX.icon(.lure), "Silver Lure")
        add(count("minekey") > 0, CRArtFX.icon(.key), "Small Key x\(count("minekey"))")
        add(count("trailmix") > 0, CRExtraArt.trailMixIcon, "Trail Mix x\(count("trailmix"))")
        add(count("bait") > 0, CRArtFX.icon(.lure), "Bait x\(count("bait"))")
        add(count("firstaid") > 0, CRArtFX.icon(.supplies), "First-Aid Kit x\(count("firstaid"))")
        add(flag("upBoots"), CRArtFX.icon(.supplies), "Trail Boots")
        cv.text("ITEMS", x + 2, y + 2, CinderRidge.accent)
        let colW = 150
        for (i, it) in list.enumerated() {
            let ix = x + (i % 2) * colW, iy = y + 18 + (i / 2) * 22
            cv.roundRect(ix, iy, 20, 20, 3, hexC(0x3A2A1E), 255)
            cv.blit(it.0, ix + 2, iy + 2)
            cv.text(CRCanvas.fit(it.1, colW - 30), ix + 25, iy + 5, CinderRidge.cream)
        }
        let rx = x + 2 * colW + 14, rw = w - 2 * colW - 14
        cv.fillA(rx - 8, y, 1, h - 6, CinderRidge.border, 100)
        cv.text("HEARTSEEDS", rx, y + 2, CinderRidge.accent)
        let seeds = (maxHp - 6 - (flag("upPie") ? 2 : 0)) / 2
        for s in 0..<6 {
            if s < seeds { cv.blit(CRSprites.shared.seed, rx + s * 17, y + 16) }
            else { cv.roundRect(rx + s * 17 + 1, y + 18, 12, 14, 3, hexC(0x3A2A1E), 255) }
        }
        cv.text("SIDE QUESTS", rx, y + 42, CinderRidge.accent)
        for (k, q) in sideQuests.prefix(12).enumerated() {
            let qy = y + 58 + k * 15
            cv.rect(rx, qy, 9, 9, CinderRidge.cream)
            if q.1 { cv.line(rx + 2, qy + 4, rx + 4, qy + 6, hexC(0x7AC070)); cv.line(rx + 4, qy + 6, rx + 8, qy + 1, hexC(0x7AC070)) }
            cv.text(CRCanvas.fit(q.0, rw - 18), rx + 14, qy, q.1 ? CinderRidge.dimText : CinderRidge.cream)
        }
    }

    func drawSystemTab(_ cv: CRCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        let opts = ["Save Game (Slot \(slot + 1))", "Save and Quit to Title"]
        for (i, o) in opts.enumerated() {
            let oy = y + 10 + i * 24
            if i == menuSel { cv.roundRect(x, oy - 5, 200, 20, 3, hexC(0x4A3424), 255) }
            cv.text(o, x + 12, oy, i == menuSel ? hexC(0xFFFFFF) : CinderRidge.cream)
        }
        let cx = x + 224
        cv.text("CONTROLS", cx, y + 6, CinderRidge.accent)
        for (i, r) in controlsList.enumerated() {
            let ry = y + 26 + i * 20
            if let b = r.0, usingPad { drawKey(cv, cx, ry - 2, b) } else if let b = r.0, r.1.count <= 6 { drawKey(cv, cx, ry - 2, b) } else { cv.text(r.1, cx, ry, CinderRidge.dimText) }
            cv.text(CRCanvas.fit(r.2, x + w - cx - 126), cx + 122, ry, CinderRidge.cream)
        }
        cv.text(usingPad ? "Showing controller buttons." : "Showing keyboard keys. Mouse click also acts.", cx, y + 26 + controlsList.count * 20 + 6, CinderRidge.dimText)
        let played = playFrames / 60
        cv.text(String(format: "Time on the ridge: %d:%02d", played / 3600, (played / 60) % 60), x + 12, y + h - 18, CinderRidge.dimText)
    }

    func CRFontWrap(_ s: String, font: String, size: Double, maxW: Int) -> [String] {
        var lines: [String] = []
        var line = ""
        for word in s.split(separator: " ") {
            let cand = line.isEmpty ? String(word) : line + " " + word
            if line.isEmpty || CRFont.image(cand, font: font, size: size, tracking: 0).advance <= maxW { line = cand } else { lines.append(line); line = String(word) }
        }
        if !line.isEmpty { lines.append(line) }
        return lines
    }

    func drawPage(_ cv: CRCanvas, _ n: Int) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.fillA(0, 0, W, H, hexC(0x08060A), 190)
        let pw = 400, ph = 300, px = W / 2 - pw / 2, py = H / 2 - ph / 2
        cv.roundRect(px + 4, py + 6, pw, ph, 3, hexC(0x000000), 120)
        for yy in 0..<ph {
            for xx in 0..<pw {
                let edge = min(xx, yy, pw - 1 - xx, ph - 1 - yy)
                var c = lerpC(hexC(0xF0E4C8), hexC(0xE4D2AC), Int(Noise.value(Double(xx) / 30, Double(yy) / 30, 4) * 200))
                if edge < 10 { c = lerpC(hexC(0xC8A878), c, edge * 25) }
                if Noise.white(xx, yy, 2) > 0.985 { c = shade(c, 0.92) }
                cv.set(px + xx, py + yy, c)
            }
        }
        for yy in stride(from: py + 50, to: py + ph - 20, by: 20) { cv.fillA(px + 20, yy + 4, pw - 40, 1, hexC(0x9AB0C8), 90) }
        cv.bigText("Elena's Journal, page \(n)", px + 22, baseline: py + 32, size: 16, font: CRFont.serif, hexC(0x8A3A2A))
        let lines = CRFontWrap(CRStory.journal[n], font: CRFont.serif, size: 15, maxW: pw - 48)
        for (i, l) in lines.enumerated() { cv.bigText(l, px + 24, baseline: py + 70 + i * 20, size: 15, font: CRFont.serif, hexC(0x2A1E14)) }
        cv.textCentered("Press \(btn(.a)) to close", W / 2, py + ph - 18, hexC(0x8A6A48))
    }

    // MARK: Title and cards

    func drawTitle(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.blit(titleArt, 0, 0)
        // Drifting embers and motes
        for i in 0..<40 {
            let seed = Noise.hash(i, 1, 9)
            let speed = 0.2 + Double(seed % 100) / 200
            let x = Int((Double(seed % UInt32(W)) + sin(Double(t) * 0.01 + Double(i)) * 20)) % W
            let y = H - Int(Double(t) * speed + Double((seed >> 8) % UInt32(H))) % (H + 20)
            let c = i % 3 == 0 ? hexC(0xFFD080) : hexC(0xF08040)
            cv.glow(x, y, 4, c, 120)
        }
        let fade = min(256, modeT * 4)
        cv.bigTextCentered("CINDER RIDGE", W / 2 + 3, baseline: 118 + 3, size: 64, font: CRFont.display, hexC(0x1A0C18), alpha: fade * 150 / 256, tracking: 6)
        cv.bigTextCentered("CINDER RIDGE", W / 2, baseline: 118, size: 64, font: CRFont.display, hexC(0xFFF0D8), alpha: fade, tracking: 6)
        cv.bigTextCentered("A summer at Lookout Nine", W / 2, baseline: 146, size: 18, font: CRFont.serif, hexC(0xFFE0C0), alpha: fade * 220 / 256)
        drawTitleMenu(cv, fade: fade)
        cv.fillA(0, H - 22, W, 22, hexC(0x0A0610), 170)
        let parts = usingPad
            ? ["\(moveName): move", "\(btn(.a)): act", "\(btn(.b)): roll", "\(btn(.x)): item", "\(btn(.y)): radio", "\(btn(.start)): menu"]
            : ["WASD: move", "Space/Enter: act", "Shift: roll", "F: use item", "C: switch", "R: radio", "M: menu"]
        cv.textCentered(parts.joined(separator: "    "), W / 2, H - 16, hexC(0xC8B8C0))
    }

    func drawPrologue(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.clear(hexC(0x07060A))
        let card = CRStory.prologue[min(prologueIdx, CRStory.prologue.count - 1)]
        let a = min(256, modeT * 6)
        let lines = card.text.split(separator: "\n").map(String.init)
        let top = H / 2 - lines.count * 13 - (card.choices.isEmpty ? 0 : 30)
        for (i, l) in lines.enumerated() {
            cv.bigTextCentered(l, W / 2, baseline: top + i * 26, size: 19, font: CRFont.serif, hexC(0xF0E6D6), alpha: a)
        }
        if !card.choices.isEmpty && modeT > 50 {
            for (i, c) in card.choices.enumerated() {
                let y = top + lines.count * 26 + 28 + i * 26
                let sel = i == prologueSel
                cv.bigTextCentered(sel ? "›  \(c)  ‹" : c, W / 2, baseline: y, size: 16, font: CRFont.sans, sel ? hexC(0xFFC080) : hexC(0x9A8A80))
            }
        } else if modeT > 60 && (t / 30) % 2 == 0 {
            let kw = usingPad ? 13 : max(13, CRCanvas.textWidth(btn(.a)) + 8)
            drawKey(cv, W / 2 - kw / 2, H - 32, .a)
        }
    }

    func drawCard(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.clear(hexC(0x07060A))
        let a: Int
        if modeT < 40 { a = modeT * 256 / 40 } else if modeT > 160 { a = max(0, (200 - modeT) * 256 / 40) } else { a = 256 }
        cv.bigTextCentered(cardTitle, W / 2, baseline: H / 2 - 4, size: 46, font: CRFont.display, hexC(0xF4E8D8), alpha: a, tracking: 10)
        cv.fillA(W / 2 - 60, H / 2 + 10, 120, 1, CinderRidge.accent, a)
        cv.bigTextCentered(cardSub, W / 2, baseline: H / 2 + 38, size: 20, font: CRFont.serif, hexC(0xE0C8A8), alpha: a)
    }

    func drawEndingText(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.fillA(0, 0, W, H, hexC(0x07060A), min(200, modeT * 2))
        let lines0 = endingCache.isEmpty ? CinderRidge.endingLines : endingCache
        let idx = min(lines0.count - 1, modeT / 300)
        let local = modeT % 300
        let a: Int = local < 50 ? local * 256 / 50 : (local > 250 ? (300 - local) * 256 / 50 : 256)
        let lines = CRFontWrap(lines0[idx], font: CRFont.serif, size: 20, maxW: 480)
        for (i, l) in lines.enumerated() {
            cv.bigTextCentered(l, W / 2, baseline: H / 2 - lines.count * 13 + i * 28 + 10, size: 20, font: CRFont.serif, hexC(0xF4E8D8), alpha: a)
        }
    }

    func drawCredits(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.blit(titleArt, 0, 0)
        cv.fillA(0, 0, W, H, hexC(0x07060A), 170)
        let lines: [(String, Int)] = [
            ("CINDER RIDGE", 0), ("A summer at Lookout Nine", 1), ("", 2),
            ("STORY, ART, MUSIC & CODE", 3), ("Made for RetroShelf", 2), ("", 2),
            ("STARRING", 3), ("Wren, the new lookout", 2), ("Hal Okafor, Tower Four", 2), ("Elena Voss, who stayed", 2),
            ("Marge, who makes the pie", 2), ("Ranger Diaz", 2), ("Theo and Biscuit", 2), ("Old Abe and the lake", 2),
            ("Rosa and her mill", 2), ("Cal and Priya, who left early", 2), ("Silas Crane, who learned", 2), ("", 2),
            ("And the Heartwood", 1), ("", 2), ("", 2), ("Thank you for keeping watch.", 1),
        ]
        var y = Double(H) + 20 - creditsY
        for (s, style) in lines {
            switch style {
            case 0: cv.bigTextCentered(s, W / 2, baseline: Int(y), size: 40, font: CRFont.display, hexC(0xFFF0D8), tracking: 5); y += 34
            case 1: cv.bigTextCentered(s, W / 2, baseline: Int(y), size: 18, font: CRFont.serif, hexC(0xFFD8B0)); y += 30
            case 3: cv.textCentered(s, W / 2, Int(y) - 10, CinderRidge.accent); y += 18
            default: cv.bigTextCentered(s, W / 2, baseline: Int(y), size: 15, font: CRFont.sans, hexC(0xE8DCD0)); y += 22
            }
        }
    }
}
