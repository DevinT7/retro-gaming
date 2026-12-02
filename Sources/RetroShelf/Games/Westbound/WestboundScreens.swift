import Foundation

/// Screen layouts for Westbound. Coordinates are logical (320x240); WCanvas draws them at 640x480.
extension Westbound {

    var inkMid: UInt32 { C(0x6A4A2E) }   // secondary text on parchment (darker than the old inkSoft for contrast)
    var selBar: UInt32 { C(0x6E3E1E) }

    func draw(_ frame: Framebuffer) {
        let fb = WCanvas(frame, style: textStyle)
        canvas = fb
        hots = []
        switch mode {
        case .title: drawTitleScreen(fb)
        case .learn: drawLearn(fb)
        case .fame: drawFame(fb)
        case .profession: drawProfession(fb)
        case .names: drawNames(fb)
        case .month: drawMonth(fb)
        case .intro: drawIntro(fb)
        case .store: drawStore(fb)
        case .travel:
            drawScene(fb, big: nil)
            drawTravelPanel(fb)
        case .arrive: drawArrive(fb)
        case .stopMenu: drawStopMenu(fb)
        case .pace: drawChoiceList(fb, "Change Pace", Self.paces.map { ($0.name, $0.info) }, current: pace)
        case .rations: drawChoiceList(fb, "Change Food Rations", Self.rationList.map { ("\($0.name) (\($0.lbs) lbs each)", $0.info) }, current: ration)
        case .rest: drawRest(fb)
        case .camp: drawCamp(fb)
        case .supplies: drawSupplies(fb)
        case .map: drawMap(fb)
        case .journal: drawJournal(fb)
        case .talkList: drawTalkList(fb)
        case .talk: drawTalk(fb)
        case .trade: drawTrade(fb)
        case .river: drawRiver(fb)
        case .crossing:
            drawCrossingScene(fb)
            drawPartyPanel(fb, title: crossKind == 1 ? "Taking the Ferry" : "Fording the River")
            fb.textRight("\(kOK): skip", 308, 226, C(0x8A7A68))
        case .choice: drawChoice(fb)
        case .epitaph: drawEpitaph(fb)
        case .hunt: drawHunt(fb)
        case .raft: drawRaft(fb)
        case .gameOver: drawGameOver(fb)
        case .victory: drawVictory(fb)
        }
        fb.drawParticles(particles)
        if !msgQueue.isEmpty { drawDialog(fb, msgQueue[0]) }
        if styleToast > 0 {
            let s = "Text style: \(textStyle.label)   (\(keyName(.select)) to change)"
            let w = fb.textWidth(s) + 16
            fb.fillBlend(160 - w / 2, 2, w, 13, C(0x000000), 0.75)
            fb.textCentered(s, 160, 5, gold)
        }
    }

    // MARK: Shared UI

    func hot(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ a: HotAction) { hots.append(Hot(x: x, y: y, w: w, h: h, action: a)) }

    func parchment(_ fb: WCanvas) {
        fb.clear(C(0x2A1A12))
        fb.fill(6, 6, 308, 228, C(0xEBDAB0))
        // Subtle paper fibres at fine resolution.
        for k in 0..<420 {
            let x = 14 + (k * 197) % 594, y = 14 + (k * 113 + k * k) % 438
            fb.ffill(x, y, 1 + k % 3, 1, k % 2 == 0 ? C(0xDFCB9C) : C(0xF2E4C0))
        }
        fb.rect(6, 6, 308, 228, C(0x8A5A34))
        fb.rect(9, 9, 302, 222, C(0xC9A877))
        for (cx, cy) in [(12, 12), (307, 12), (12, 227), (307, 227)] { fb.fill(cx - 1, cy - 1, 3, 3, C(0x8A5A34)) }
    }

    func header(_ fb: WCanvas, _ s: String, y: Int = 15) {
        fb.textCentered(s, 160, y, ink, scale: 1)
        let w = fb.textWidth(s) / 2 + 10
        fb.fill(160 - w, y + 11, w * 2, 1, inkMid)
        fb.fill(160 - w - 4, y + 10, 3, 3, inkMid); fb.fill(160 + w + 1, y + 10, 3, 3, inkMid)
    }

    /// A vertical menu. Rows are clickable and highlight on hover.
    func drawMenu(_ fb: WCanvas, _ items: [String], x: Int, y: Int, sel: Int, spacing: Int = 13, w: Int = 264) {
        for (i, s) in items.enumerated() {
            let yy = y + i * spacing
            hot(x - 4, yy - 2, w, spacing, .select(i))
            if i == sel {
                fb.fill(x - 4, yy - 2, w, 11, selBar)
                fb.text("▶", x, yy, gold)
                fb.text(s, x + 10, yy, panelVal)
            } else {
                fb.text(s, x + 10, yy, ink)
            }
        }
    }

    @discardableResult
    func drawParagraph(_ fb: WCanvas, _ s: String, x: Int, y: Int, width: Int = 276, color: UInt32? = nil, spacing: Int = 10) -> Int {
        let lines = fb.wrap(s, width)
        for (i, l) in lines.enumerated() { fb.text(l, x, y + i * spacing, color ?? ink) }
        return y + lines.count * spacing
    }

    func hint(_ fb: WCanvas, _ s: String, y: Int = 218) { fb.textCentered(s, 160, y, inkMid) }

    /// A small clickable button drawn on parchment.
    func button(_ fb: WCanvas, _ label: String, cx: Int, y: Int, _ action: HotAction, dark: Bool = false) {
        let w = fb.textWidth(label) + 12
        let x = cx - w / 2
        fb.fill(x, y - 3, w, 13, dark ? C(0x4A2E1A) : C(0xD9C08E))
        fb.rect(x, y - 3, w, 13, dark ? C(0x8A5A34) : inkMid)
        fb.textCentered(label, cx, y, dark ? panelVal : ink)
        hot(x, y - 3, w, 13, action)
    }

    func healthBar(_ fb: WCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        let c = h >= 70 ? C(0x5AAA48) : h >= 45 ? C(0xD8B030) : C(0xC84A3A)
        fb.fill(x, y, w, 3, C(0x4A3A2E))
        fb.fill(x, y, h * w / 100, 3, c)
        fb.ffill(x * 2, y * 2, h * w / 50, 1, mix(c, C(0xFFFFFF), 0.35))
    }

    func drawDialog(_ fb: WCanvas, _ m: Msg) {
        var hasIcon = true
        if case .none = m.icon { hasIcon = false }
        let tx = hasIcon ? 66 : 26
        let lines = fb.wrap(m.text, 296 - tx - 6)
        let h = max(hasIcon ? 56 : 0, lines.count * 11 + 26)
        let y = max(8, 118 - h / 2)
        fb.fillBlend(0, 0, 320, 240, C(0x000000), 0.25)
        fb.fillBlend(18, y + 3, 288, h, C(0x000000), 0.5)
        fb.fill(14, y, 292, h, panelBG)
        fb.rect(14, y, 292, h, C(0xC9A877))
        fb.rect(16, y + 2, 288, h - 4, C(0x7A4A28))
        if hasIcon { drawIcon(fb, m.icon, 26, y + 11) }
        for (i, l) in lines.enumerated() { fb.text(l, tx, y + 10 + i * 11, panelVal) }
        if msgAge > 12 && (ctx.frame / 20) % 2 == 0 { fb.textRight("\(kOK) ▸", 296, y + h - 12, gold) }
    }

    func statusBlock(_ fb: WCanvas, y: Int) {
        fb.text(dateText, 18, y, ink)
        fb.textRight(weatherText, 302, y, ink)
        fb.text("Health:", 18, y + 11, ink)
        fb.text(healthText, 18 + fb.textWidth("Health: "), y + 11, avgHealth < 45 ? inkRed : inkGreen)
        fb.textRight("Food: \(inv[G.food]) lbs", 302, y + 11, inv[G.food] < 100 ? inkRed : ink)
        if pathPos < path.count && miles < totalMiles {
            fb.text("Next: \(Self.landmarks[nextID].name), \(distToNext) mi", 18, y + 22, ink)
        }
        fb.textRight("Mile \(miles)", 302, y + 22, ink)
    }

    /// The bottom panel used under animated scenes: title, date and the party's faces.
    func drawPartyPanel(_ fb: WCanvas, title: String) {
        fb.fill(0, 148, 320, 92, panelBG)
        fb.fill(0, 148, 320, 2, C(0x8A5A34))
        fb.textCentered(title, 160, 155, gold, scale: 2)
        fb.textCentered(dateText + "  ·  " + weatherText, 160, 176, panelLab)
        drawPartyRow(fb, y: 192)
    }

    func faceTile(_ fb: WCanvas, _ m: Member, _ x: Int, _ y: Int) {
        fb.fill(x - 1, y - 1, 18, 18, C(0x5A3A22))
        fb.gradient(x, y, 16, 16, m.alive ? C(0x8CB8D8) : C(0x5A5A68), m.alive ? C(0xD8E8C0) : C(0x3A3A48))
        drawFace(fb, x, y, m.look, scale: 1, mood: mood(m))
    }

    func drawPartyRow(_ fb: WCanvas, y: Int) {
        for (i, m) in party.enumerated() {
            let x = 12 + i * 61
            faceTile(fb, m, x, y)
            fb.text(m.name, x + 20, y + 1, m.alive ? panelVal : C(0x7A6A58))
            if m.alive { healthBar(fb, x + 20, y + 12, 36, m.health) }
            else { fb.text("RIP", x + 20, y + 10, C(0x7A6A58)) }
        }
    }

    // MARK: Title, guide, fame

    func drawTitleScreen(_ fb: WCanvas) {
        fb.gradient(0, 0, 320, 150, C(0x2B1B47), C(0xF7A048))
        fb.circle(160, 150, 34, C(0xFFD27A))
        fb.circle(160, 150, 28, C(0xFFE9A8))
        for k in 0..<3 {
            let bx = (ctx.frame / 3 + k * 120) % 400 - 40, by = 92 + k * 7
            fb.set(bx, by, C(0x4A2B4F)); fb.set(bx - 1, by - 1, C(0x4A2B4F)); fb.set(bx + 1, by - 1, C(0x4A2B4F))
        }
        for x in 0..<640 {
            let d = Double(x) / 2
            let h = Int((30 + 14 * sin(d * 0.03) + 9 * sin(d * 0.09 + 1.2)) * 2)
            fb.ffill(x, 300 - h, 1, h, C(0x4A2B4F))
            let h2 = Int((12 + 6 * sin(d * 0.05 + 2)) * 2)
            fb.ffill(x, 300 - h2, 1, h2, C(0x3A2040))
        }
        fb.fill(0, 150, 320, 90, C(0x2E1E22))
        fb.fill(0, 168, 320, 8, C(0x4A3028))
        for k in 0..<30 { fb.fill((k * 41 + ctx.frame / 3) % 330 - 5, 152 + (k * 17) % 60, 3, 1, C(0x4A3A2E)) }
        let wx = ((225 - ctx.frame / 2) % 420 + 420) % 420 - 60
        let walker = Look(skin: 1, hair: 1, style: 0, hat: 1, shirt: 0, beard: true, female: false)
        drawPerson(fb, wx - 10, 179, walker, step: (ctx.frame / 8) % 2)
        drawWagon(fb, wx, 176, anim: ctx.frame, moving: true)

        fb.textCentered("WESTBOUND", 160, 26, C(0x5A2A1A), scale: 4)
        fb.textCentered("WESTBOUND", 160, 23, gold, scale: 4)
        fb.textCentered("A Frontier Wagon Journey", 160, 58, C(0xFFF0D0))
        let items = titleItems
        let top = 184
        fb.fillBlend(72, top - 4, 176, items.count * 11 + 6, C(0x1A0E0A), 0.72)
        for (i, s) in items.enumerated() {
            let y = top + i * 11
            hot(72, y - 2, 176, 11, .select(i))
            if i == sel { fb.text("▶", 80, y, gold); fb.text(s, 90, y, gold) }
            else { fb.text(s, 90, y, C(0xD9C29A)) }
        }
        fb.textRight("Hi \(ctx.highScore)", 312, 4, C(0xC9A877))
    }

    func drawLearn(_ fb: WCanvas) {
        parchment(fb)
        let page = Self.guidePages[learnPage]
        header(fb, "Learn About the Trail")
        drawIcon(fb, page.icon, 26, 42)
        fb.text(page.title, 72, 46, ink, scale: 2)
        fb.text("Page \(learnPage + 1) of \(Self.guidePages.count)", 72, 66, inkMid)
        drawParagraph(fb, page.text, x: 26, y: 92, width: 268, spacing: 12)
        for i in 0..<Self.guidePages.count {
            fb.fill(160 - Self.guidePages.count * 5 + i * 10, 200, 6, 6, i == learnPage ? C(0x7A4A28) : C(0xC9A877))
        }
        if learnPage > 0 { button(fb, "◀ Back", cx: 60, y: 199, .press(.left)) }
        button(fb, learnPage < Self.guidePages.count - 1 ? "Next ▶" : "Done", cx: 260, y: 199, .press(.a))
        hint(fb, "← → turn pages · \(kBack): title screen")
    }

    func drawFame(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "Hall of Fame")
        let fame = Self.loadFame()
        fb.text("Name", 40, 38, inkMid); fb.text("Score", 136, 38, inkMid); fb.text("Rating", 200, 38, inkMid)
        for (i, e) in fame.enumerated() {
            let y = 54 + i * 15
            fb.textRight("\(i + 1).", 34, y, inkMid)
            fb.text(e.name, 40, y, ink)
            fb.textRight("\(e.score)", 170, y, ink)
            fb.text(e.rank, 200, y, i == 0 ? inkRed : inkGreen)
        }
        hint(fb, "\(kOK): return")
    }

    // MARK: Setup

    func drawProfession(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "Many Kinds of People Head West")
        fb.textCentered("What is your trade?", 160, 36, inkMid)
        let icons: [Icon] = [.money, .wheel, .medicine]
        for (i, p) in Self.professions.enumerated() {
            let y = 54 + i * 42
            let on = sel == i
            hot(18, y - 4, 284, 40, .select(i))
            if on { fb.fill(18, y - 4, 284, 40, selBar) }
            drawIcon(fb, icons[i], 26, y)
            fb.text(p.name, 70, y + 1, on ? gold : ink, scale: 2)
            fb.textRight("$\(p.money)", 292, y + 4, on ? panelVal : inkGreen)
            fb.text(p.perk, 70, y + 21, on ? panelVal : inkMid)
        }
        fb.textCentered("Score bonus at journey's end: ×\(Self.professions[sel].mult)", 160, 190, inkGreen)
        hint(fb, "↑ ↓ choose · \(kOK): select · \(kBack): back")
    }

    func drawNames(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "Who Will Make the Journey?")
        let labels = ["Wagon leader", "Traveler 2", "Traveler 3", "Traveler 4", "Traveler 5"]
        for i in 0..<5 where party.indices.contains(i) {
            let y = 40 + i * 24
            let on = sel == i
            hot(16, y - 3, 222, 22, .select(i))
            if on { fb.fill(16, y - 3, 222, 22, selBar) }
            fb.gradient(20, y - 1, 16, 16, C(0x8CB8D8), C(0xD8E8C0))
            drawFace(fb, 20, y - 1, party[i].look, scale: 1, mood: 0)
            fb.text(labels[i], 42, y + 4, on ? C(0xE0C898) : inkMid)
            let nx = 168
            if on {
                fb.text("◀", nx - 22, y + 4, gold); hot(nx - 26, y - 3, 14, 22, .left(i))
                fb.text("▶", nx + 50, y + 4, gold); hot(nx + 46, y - 3, 14, 22, .right(i))
            }
            fb.textCentered(party[i].name, nx + 14, y + 4, on ? panelVal : ink)
        }
        let y = 40 + 5 * 24 + 2
        hot(90, y - 3, 100, 13, .select(5))
        if sel == 5 { fb.fill(90, y - 3, 100, 13, selBar) }
        fb.textCentered("Set out", 140, y, sel == 5 ? gold : ink)
        let show = min(sel, 4)
        if party.indices.contains(show) {
            drawPortrait(fb, 246, 42, party[show].look, mood: 0, scale: 3)
            hot(246, 42, 52, 52, .press(.x))
            fb.textCentered(party[show].name, 272, 100, ink)
            fb.textCentered(show == 0 ? Self.professions[profession].name : "Traveler", 272, 111, inkMid)
            button(fb, "New look", cx: 272, y: 126, .press(.x))
        }
        hint(fb, mouseMode ? "Click ◀ ▶ to rename · click the portrait for a new look"
                           : "←→ name · \(keyName(.x)): look · \(kOK): next · \(kBack): back")
    }

    func drawMonth(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "When Will You Leave Cedar Landing?")
        drawMenu(fb, Self.departMonths.map { Self.monthNames[$0] }, x: 40, y: 50, sel: sel, spacing: 16, w: 110)
        let m = Self.departMonths[sel]
        let bx = 170, by = 44
        fb.fill(bx - 2, by - 2, 124, 84, C(0x3A2418))
        let sky: UInt32 = m == 2 ? C(0x9AA6B8) : m >= 5 ? C(0x5FA8E8) : C(0x7CC0E8)
        fb.gradient(bx, by, 120, 50, sky, C(0xDDEFF4))
        let ground: UInt32 = m == 2 ? C(0x8A9A6A) : m >= 6 ? C(0xB8B060) : C(0x5AB552)
        fb.fill(bx, by + 50, 120, 30, ground)
        if m >= 5 { fb.circle(bx + 96, by + 14, 8, C(0xFFF3B0)) } else { fb.fill(bx + 70, by + 10, 30, 6, C(0xF4FAFF)) }
        if m == 2 { for k in 0..<10 { fb.fill(bx + (k * 23) % 116, by + 52 + (k * 7) % 26, 6, 2, C(0x6A5A3A)) } }
        drawWagon(fb, bx + 30, by + 70, anim: ctx.frame, moving: false)
        drawParagraph(fb, Self.monthHints[sel], x: 26, y: 150)
        drawParagraph(fb, "Thunder Pass usually closes with snow in late fall.", x: 26, y: 176, color: inkMid)
        hint(fb, "↑ ↓ choose · \(kOK): select · \(kBack): back")
    }

    func drawIntro(_ fb: WCanvas) {
        parchment(fb)
        header(fb, Self.monthNames[startMonth] + " 1848")
        var y = drawParagraph(fb, "\(leaderName) and company have sold the old homestead to start over in Juniper Valley, 1,800 miles to the west.", x: 24, y: 38, width: 272, spacing: 11)
        y = drawParagraph(fb, "Ahead lie open prairie, wide rivers, a scorching basin and the high mountains of Thunder Pass.", x: 24, y: y + 6, width: 272, spacing: 11)
        drawParagraph(fb, "You have $\(money) to spend. Outfit your wagon at the Cedar Landing general store before you leave.", x: 24, y: y + 6, width: 272, spacing: 11)
        let gy = 196
        fb.fill(20, gy, 280, 2, C(0xC9A877))
        drawWagon(fb, 176, gy, anim: 0, moving: false)
        for (i, m) in party.enumerated() { drawPerson(fb, 60 + i * 18, gy, m.look, step: 0, left: false) }
        if t > 20 { hint(fb, "\(kOK): visit the store", y: 210) }
    }

    func drawStore(_ fb: WCanvas) {
        parchment(fb)
        header(fb, storeTitle, y: 13)
        if let k = storeKeeper {
            drawPortrait(fb, 16, 28, k.look, mood: 0, scale: 3)
            fb.text(k.name, 72, 30, ink)
            fb.text(k.title, 72, 41, inkMid)
            let greet = storeFirst ? k.lines[0] : "Prices out here run ×\(String(format: "%.2f", storeFactor)) of the river towns."
            drawParagraph(fb, "“" + greet + "”", x: 72, y: 53, width: 230, color: ink, spacing: 10)
        }
        fb.textRight("Cash $\(money)", 302, 30, inkGreen)
        for (i, item) in Self.storeItems.enumerated() {
            let y = 84 + i * 13
            let on = sel == i
            hot(14, y - 2, 292, 13, .select(i))
            if on { fb.fill(14, y - 2, 292, 12, selBar) }
            let c = on ? panelVal : ink
            drawItemGlyph(fb, item.g, 20, y - 1)
            fb.text(item.name, 34, y, c)
            let canSell = inv[item.g] - item.step >= storeFloor[item.g]
            let canBuy = money >= price(item) && inv[item.g] + item.step <= item.max
            storeStepButton(fb, "−", x: 128, y: y - 2, enabled: canSell, on: on, .left(i))
            fb.textCentered("\(inv[item.g])", 156, y, on ? gold : ink)
            storeStepButton(fb, "+", x: 174, y: y - 2, enabled: canBuy, on: on, .right(i))
            fb.text("$\(price(item)) / \(item.unit)", 194, y, on ? C(0xE0C898) : inkMid)
        }
        let ly = 84 + Self.storeItems.count * 13 + 3
        let onLeave = sel == Self.storeItems.count
        hot(100, ly - 3, 120, 13, .select(Self.storeItems.count))
        fb.fill(100, ly - 3, 120, 13, onLeave ? selBar : C(0xD9C08E))
        fb.rect(100, ly - 3, 120, 13, inkMid)
        fb.textCentered(storeFirst ? "Hit the trail ▶" : "Leave store", 160, ly, onLeave ? gold : ink)
        if sel < Self.storeItems.count { fb.textCentered(Self.storeItems[sel].info, 160, 204, inkGreen) }
        else if storeFirst { fb.textCentered("Suggested: 6 oxen, 800 lbs food, 10 clothes", 160, 204, inkMid) }
        hint(fb, mouseMode ? "Click + to buy, − to return" : "\(kOK) or →: buy · ←: return · \(kBack): done", y: 218)
    }

    func storeStepButton(_ fb: WCanvas, _ s: String, x: Int, y: Int, enabled: Bool, on: Bool, _ a: HotAction) {
        let bg = enabled ? (on ? C(0x9A6A38) : C(0xD9C08E)) : (on ? C(0x5A3A22) : C(0xE0D0A8))
        fb.fill(x, y, 12, 11, bg)
        fb.rect(x, y, 12, 11, on ? C(0xC9A877) : inkMid)
        fb.textCentered(s, x + 6, y + 2, enabled ? (on ? C(0xFFF4D8) : ink) : C(0xA89070))
        hot(x, y, 12, 11, a)
    }

    /// Tiny 10x9 glyphs for store rows.
    func drawItemGlyph(_ fb: WCanvas, _ g: Int, _ x: Int, _ y: Int) {
        func p(_ px: Int, _ py: Int, _ w: Int, _ h: Int, _ c: UInt32) { fb.fill(x + px, y + py, w, h, c) }
        switch g {
        case G.ox: p(2, 2, 6, 6, C(0x8A5A34)); p(0, 1, 2, 1, C(0xEAD4AA)); p(8, 1, 2, 1, C(0xEAD4AA)); p(3, 4, 1, 1, C(0x000000)); p(6, 4, 1, 1, C(0x000000))
        case G.food: p(2, 1, 6, 8, C(0xD8C8A0)); p(3, 0, 4, 1, C(0x8A6A48)); p(2, 5, 6, 1, C(0xA0302A))
        case G.clothes: p(1, 1, 8, 3, C(0x2C5AA0)); p(2, 4, 6, 5, C(0x2C5AA0)); p(4, 1, 2, 2, C(0xE8D5A8))
        case G.ammo: p(1, 3, 8, 6, C(0x7A4A28)); for k in 0..<3 { p(2 + k * 2, 0, 1, 4, C(0xD8A830)) }
        case G.wheel: fb.circle(x + 5, y + 4, 4, C(0x5A3A22), filled: false); p(5, 0, 1, 9, C(0x8A6A48)); p(1, 4, 9, 1, C(0x8A6A48))
        case G.axle: p(0, 4, 10, 2, C(0x6A6A6A)); p(0, 2, 2, 6, C(0x5A3A22)); p(8, 2, 2, 6, C(0x5A3A22))
        case G.tongue: p(0, 4, 10, 2, C(0x8A5A34)); p(0, 2, 1, 6, C(0x5A3A22)); fb.line(x + 6, y + 5, x + 9, y + 1, C(0x8A5A34))
        default: p(3, 2, 4, 7, C(0x8CC4EE)); p(4, 0, 2, 2, C(0x8A6A48)); p(4, 4, 2, 3, C(0xC83A3A)); p(3, 5, 4, 1, C(0xC83A3A))
        }
    }

    // MARK: On the trail

    func drawTravelPanel(_ fb: WCanvas) {
        fb.fill(0, 148, 320, 92, panelBG)
        fb.fill(0, 148, 320, 2, C(0x8A5A34))
        fb.text(dateText, 12, 155, panelVal)
        fb.textRight(weatherText + (onCutoff && precip == 0 ? ", dry" : ""), 308, 155, panelLab)
        fb.text("Food \(inv[G.food]) lbs", 12, 166, inv[G.food] < 100 ? C(0xF08A70) : panelVal)
        fb.textRight("Next: \(Self.landmarks[nextID].name), \(distToNext) mi", 308, 166, panelVal)
        func px(_ m: Int) -> Int { 300 - m * 280 / max(1, totalMiles) }
        fb.fill(20, 183, 280, 1, C(0x6A4A30))
        fb.fill(px(miles), 183, 300 - px(miles), 1, panelLab)
        for (i, id) in path.enumerated() {
            let lm = Self.landmarks[id]
            let c: UInt32 = lm.kind == .river ? C(0x5FA8E0) : lm.kind == .fort ? C(0xE8705A) : panelLab
            fb.fill(px(cumMiles[i]), 181, 1, 5, cumMiles[i] <= miles ? c : dim(c, 0.5))
        }
        let wx = px(Int(vMiles))
        fb.fill(wx - 2, 177, 5, 4, C(0xF2EAD8)); fb.fill(wx - 2, 181, 5, 1, C(0x8A5A34))
        drawPartyRow(fb, y: 192)
        fb.text("Pace: \(Self.paces[pace].name) · Rations: \(Self.rationList[ration].name)", 12, 226, panelLab)
        if (ctx.frame / 30) % 2 == 0 { fb.textRight("\(kOK): stop", 308, 226, gold) }
    }

    func drawArrive(_ fb: WCanvas) {
        guard let a = atLandmark else { return }
        drawScene(fb, big: a)
        fb.fill(0, 148, 320, 92, panelBG)
        fb.fill(0, 148, 320, 2, C(0x8A5A34))
        fb.textCentered(Self.landmarks[a].name, 160, 155, gold, scale: 2)
        for (i, l) in fb.wrap(Self.landmarks[a].blurb, 296).enumerated() { fb.text(l, 12, 178 + i * 11, panelVal) }
        fb.text(dateText, 12, 226, panelLab)
        if t > 20 && (ctx.frame / 30) % 2 == 0 { fb.textRight("\(kOK) ▸", 308, 226, gold) }
    }

    func drawStopMenu(_ fb: WCanvas) {
        parchment(fb)
        header(fb, atLandmark.map { Self.landmarks[$0].name } ?? "On the Trail", y: 13)
        statusBlock(fb, y: 29)
        fb.fill(18, 62, 284, 1, inkMid)
        drawMenu(fb, stopItems, x: 30, y: 68, sel: sel, spacing: 12, w: 172)
        for (i, m) in party.enumerated() {
            let y = 68 + i * 27
            faceTile(fb, m, 210, y)
            fb.text(m.name, 232, y + 1, m.alive ? ink : inkMid)
            if m.alive { healthBar(fb, 232, y + 12, 66, m.health) } else { fb.text("RIP", 232, y + 10, inkMid) }
        }
        hint(fb, atLandmark == nil ? "\(kOK): select · \(kBack): back to the trail" : "\(kOK): select", y: 220)
    }

    func drawChoiceList(_ fb: WCanvas, _ title: String, _ options: [(String, String)], current: Int) {
        parchment(fb)
        header(fb, title)
        for (i, o) in options.enumerated() {
            let y = 48 + i * 40
            let on = sel == i
            hot(20, y - 4, 280, 32, .select(i))
            if on { fb.fill(20, y - 4, 280, 32, selBar) }
            fb.text((i == current ? "★ " : "   ") + o.0, 30, y, on ? gold : ink)
            fb.text(o.1, 42, y + 13, on ? panelVal : inkMid)
        }
        hint(fb, "\(kOK): choose · \(kBack): back · ★ current")
    }

    func drawRest(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "Stop to Rest")
        drawIcon(fb, .sun, 144, 36)
        fb.textCentered("How many days will you rest?", 160, 80, ink)
        fb.textCentered("\(restDays)", 160, 98, C(0x7A4A28), scale: 4)
        button(fb, "◀", cx: 118, y: 108, .press(.left))
        button(fb, "▶", cx: 202, y: 108, .press(.right))
        drawParagraph(fb, "Resting restores health and helps the sick recover, but uses \(Self.rationList[ration].lbs * aliveCount) lbs of food each day.", x: 30, y: 140, width: 260)
        button(fb, "Make camp", cx: 160, y: 186, .press(.a), dark: true)
        hint(fb, "← → change · \(kOK): make camp · \(kBack): back")
    }

    func drawCamp(_ fb: WCanvas) {
        drawCampScene(fb)
        fb.fill(0, 148, 320, 92, panelBG)
        fb.fill(0, 148, 320, 2, C(0x8A5A34))
        fb.textCentered("Resting in Camp", 160, 154, gold, scale: 2)
        fb.textCentered("Day \(min(campDay + 1, restDays)) of \(restDays)  ·  \(dateText)", 160, 175, panelLab)
        drawPartyRow(fb, y: 192)
        if campDay > 0 {
            fb.textRight("\(kBack): break camp", 308, 226, C(0x9A8A78))
            hot(200, 222, 120, 14, .press(.b))
        }
    }

    func drawSupplies(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "Supplies and Party", y: 13)
        for (i, item) in Self.storeItems.enumerated() {
            let y = 32 + i * 12
            drawItemGlyph(fb, item.g, 18, y - 1)
            fb.text(item.name, 32, y, ink)
            let v = item.g == G.food ? "\(inv[item.g]) lbs" : "\(inv[item.g])"
            fb.textRight(v, 150, y, ink)
        }
        fb.text("Money", 32, 32 + 8 * 12, ink); fb.textRight("$\(money)", 150, 32 + 8 * 12, inkGreen)
        fb.fill(158, 30, 1, 108, inkMid)
        for (i, m) in party.enumerated() {
            let y = 30 + i * 22
            faceTile(fb, m, 164, y)
            fb.text(m.name, 186, y + 1, m.alive ? ink : inkMid)
            let status: String, c: UInt32
            if !m.alive { status = "Deceased"; c = inkMid }
            else if let ill = m.illness { status = Self.illnesses[ill].short; c = inkRed }
            else { status = Self.healthWord(m.health); c = m.health < 45 ? inkRed : inkGreen }
            fb.textRight(status, 302, y + 1, c)
            if m.alive { healthBar(fb, 186, y + 12, 116, m.health) }
        }
        fb.fill(18, 142, 284, 1, inkMid)
        fb.text("Pace: \(Self.paces[pace].name)", 18, 148, ink)
        fb.textRight("Rations: \(Self.rationList[ration].name)", 302, 148, ink)
        statusBlock(fb, y: 162)
        hint(fb, "\(kOK): return")
    }

    func drawMap(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "Map of the Western Trail", y: 13)
        for k in 0..<7 {
            let mx = 62 + k * 12, my = 52 + (k % 2) * 8
            for r in 0..<8 { fb.fill(mx - r, my - 8 + r, r * 2 + 1, 1, r < 3 ? C(0xF4F4F4) : C(0x9A8A78)) }
        }
        for k in 0..<9 { fb.fill(150 + (k * 13) % 40, 76 + (k * 7) % 16, 2, 1, C(0xB8A060)) }
        for k in 0..<12 { fb.fill(220 + (k * 17) % 70, 90 + (k % 3) * 4, 3, 1, C(0x8FA35B)) }
        for k in 0..<5 { drawPine(fb, 22 + k * 7, 86 + (k % 2) * 3, 8) }
        let edges: [(Int, Int)] = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 7), (5, 7), (7, 8), (8, 9), (9, 10), (10, 11), (11, 12), (10, 13), (13, 12)]
        for (a, b) in edges {
            let pa = Self.landmarks[a], pb = Self.landmarks[b]
            var onPath = false
            if let ia = path.firstIndex(of: a), ia + 1 < path.count, path[ia + 1] == b { onPath = true }
            let traveled = onPath && (path.firstIndex(of: b).map { cumMiles[$0] <= miles } ?? false)
            let steps = max(abs(pb.mapX - pa.mapX), abs(pb.mapY - pa.mapY), 1) * 2
            for s in 0...steps where onPath || s % 6 < 2 {
                let x = pa.mapX * 2 + (pb.mapX - pa.mapX) * 2 * s / steps, y = pa.mapY * 2 + (pb.mapY - pa.mapY) * 2 * s / steps
                if !onPath || traveled || s % 6 < 4 { fb.ffill(x, y, 2, 2, traveled ? ink : onPath ? C(0x6A4A30) : C(0xB8A080)) }
            }
        }
        for (id, lm) in Self.landmarks.enumerated() {
            let (x, y) = (lm.mapX, lm.mapY)
            let off = !path.contains(id)
            switch lm.kind {
            case .river:
                for k in -20...20 { fb.fset(x * 2 + Int(sin(Double(k) * 0.3) * 4), y * 2 + k, off ? C(0x9AB8D8) : C(0x3B7BC0)) }
                fb.circle(x, y, 2, off ? C(0x9AB8D8) : C(0x3B7BC0))
            case .fort, .town, .valley, .toll:
                fb.fill(x - 2, y - 2, 5, 5, off ? C(0xC8A888) : lm.kind == .fort ? inkRed : inkGreen)
            default: fb.circle(x, y, 2, off ? C(0xB8A080) : ink)
            }
        }
        var cx = Self.landmarks[path[0]].mapX, cy = Self.landmarks[path[0]].mapY
        if pathPos > 0 && pathPos < path.count {
            let a = Self.landmarks[path[pathPos - 1]], b = Self.landmarks[path[pathPos]]
            let span = max(1, cumMiles[pathPos] - cumMiles[pathPos - 1])
            let f = Double(miles - cumMiles[pathPos - 1]) / Double(span)
            cx = a.mapX + Int(Double(b.mapX - a.mapX) * f); cy = a.mapY + Int(Double(b.mapY - a.mapY) * f)
        }
        if let a = atLandmark { cx = Self.landmarks[a].mapX; cy = Self.landmarks[a].mapY }
        if (ctx.frame / 15) % 2 == 0 { fb.fill(cx - 3, cy - 7, 7, 4, C(0xF2EAD8)); fb.rect(cx - 3, cy - 7, 7, 4, ink) }
        fb.text("W", 14, 70, inkMid); fb.text("E", 302, 70, inkMid)
        for (i, id) in path.enumerated() {
            let col = i < 7 ? 0 : 1
            let row = i < 7 ? i : i - 7
            let x = 18 + col * 148, y = 104 + row * 12
            let c = i == pathPos ? inkRed : cumMiles[i] <= miles ? inkMid : ink
            fb.text(Self.landmarks[id].name, x, y, c)
            fb.textRight("\(cumMiles[i])", x + 140, y, c)
        }
        hint(fb, "\(kOK): return", y: 220)
    }

    func drawJournal(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "\(leaderName)’s Journal", y: 13)
        let lines = journalLines
        if lines.isEmpty { fb.textCentered("Nothing written yet.", 160, 100, inkMid) }
        for (i, l) in lines.dropFirst(journalTop).prefix(Self.journalRows).enumerated() {
            let y = 32 + i * 10
            if l.1 { fb.text(l.0, 18, y, inkRed) } else { fb.text(l.0, 24, y, ink) }
        }
        if lines.count > Self.journalRows {
            let barH = 170
            let thumb = max(10, barH * Self.journalRows / lines.count)
            let pos = (barH - thumb) * journalTop / max(1, lines.count - Self.journalRows)
            fb.fill(304, 32, 2, barH, C(0xC9A877)); fb.fill(303, 32 + pos, 4, thumb, C(0x7A4A28))
        }
        hint(fb, mouseMode ? "Scroll to read · click to close" : "↑ ↓ scroll · \(kOK): close", y: 220)
    }

    func drawTalkList(_ fb: WCanvas) {
        parchment(fb)
        guard let a = atLandmark else { return }
        header(fb, "People at " + Self.landmarks[a].name)
        let people = talkPeople
        for (i, n) in people.enumerated() {
            let y = 40 + i * 44
            let on = sel == i
            hot(18, y - 4, 284, 40, .select(i))
            if on { fb.fill(18, y - 4, 284, 40, selBar) }
            drawPortrait(fb, 24, y - 2, n.look, mood: 0, scale: 2)
            fb.text(n.name, 66, y + 4, on ? gold : ink)
            fb.text(n.title, 66, y + 16, on ? panelVal : inkMid)
        }
        let y = 40 + people.count * 44 + 4
        hot(110, y - 3, 100, 13, .select(people.count))
        if sel == people.count { fb.fill(110, y - 3, 100, 13, selBar) }
        fb.textCentered("Goodbye", 160, y, sel == people.count ? gold : ink)
        hint(fb, "\(kOK): talk · \(kBack): back")
    }

    func drawTalk(_ fb: WCanvas) {
        let people = talkPeople
        guard talkNPC < people.count, let a = atLandmark else { return }
        let n = people[talkNPC]
        drawScene(fb, big: a)
        fb.fillBlend(0, 0, 320, 148, C(0x1A0E0A), 0.35)
        fb.fill(0, 148, 320, 92, panelBG)
        fb.fill(0, 148, 320, 2, C(0x8A5A34))
        drawPortrait(fb, 12, 96, n.look, mood: 0, scale: 4)
        fb.text(n.name, 84, 155, gold)
        fb.text(n.title, 84, 166, panelLab)
        let page = min(talkPage, n.lines.count - 1)
        let full = n.lines[page]
        let shown = min(full.count, t + 1)
        // Wrap the whole line first so words don't jump as they type out.
        var remaining = shown
        for (i, l) in fb.wrap(full, 220).enumerated() {
            guard remaining > 0 else { break }
            fb.text(String(l.prefix(remaining)), 84, 181 + i * 11, panelVal)
            remaining -= l.count + 1
        }
        fb.text("\(page + 1)/\(n.lines.count)", 12, 226, C(0x8A7A68))
        if shown >= full.count && (ctx.frame / 20) % 2 == 0 { fb.textRight("\(kOK) ▸", 308, 226, gold) }
    }

    func drawTrade(_ fb: WCanvas) {
        parchment(fb)
        header(fb, "Trading")
        drawPortrait(fb, 20, 34, traderLook, mood: 0, scale: 3)
        fb.text(traderName, 76, 38, ink)
        fb.text("A fellow traveler", 76, 49, inkMid)
        var y = drawParagraph(fb, "“I’ll give you \(Self.amountText(tradeGet, tradeGetAmt)) for \(Self.amountText(tradeGive, tradeGiveAmt)).”", x: 76, y: 64, width: 220)
        y = max(y, 92)
        drawParagraph(fb, "You have \(Self.amountText(tradeGive, inv[tradeGive])).", x: 24, y: y + 8, color: inv[tradeGive] >= tradeGiveAmt ? inkGreen : inkRed)
        fb.textCentered("Will you trade?", 160, y + 30, ink)
        drawMenu(fb, ["Yes", "No"], x: 136, y: y + 48, sel: sel, spacing: 14, w: 60)
        hint(fb, "\(kOK): choose")
    }

    func drawRiver(_ fb: WCanvas) {
        guard let a = atLandmark else { return }
        parchment(fb)
        header(fb, Self.landmarks[a].name, y: 13)
        fb.fill(20, 30, 280, 30, C(0x3B7BC0))
        for k in 0..<24 {
            let x = 22 + (k * 37 + ctx.frame / 2) % 274
            fb.fill(x, 34 + (k * 7) % 22, 6, 1, C(0x8CC4EE))
        }
        fb.fill(20, 28, 280, 3, C(0x8FA35B)); fb.fill(20, 60, 280, 3, C(0x8FA35B))
        let lm = Self.landmarks[a]
        fb.text("Width: \(lm.width) feet", 24, 70, ink)
        let dc = riverDepth > 3.5 ? inkRed : riverDepth > 2.5 ? C(0x8A5A10) : inkGreen
        fb.textRight("Depth: \(String(format: "%.1f", riverDepth)) feet", 296, 70, dc)
        let gw = 120
        fb.fill(176, 83, gw, 4, C(0xC9A877))
        fb.fill(176, 83, min(gw, Int(riverDepth / 6 * Double(gw))), 4, dc)
        for mark in [2.5, 3.5] { fb.fill(176 + Int(mark / 6 * Double(gw)), 81, 1, 8, ink) }
        fb.text(weatherText, 24, 82, inkMid)
        drawMenu(fb, riverItems, x: 40, y: 100, sel: sel, spacing: 14, w: 240)
        hint(fb, "Risky to ford over 2.5 ft; deadly over 3.5")
    }

    func drawChoice(_ fb: WCanvas) {
        parchment(fb)
        guard let c = activeChoice else { return }
        header(fb, "A Decision")
        drawIcon(fb, c.icon, 24, 40)
        let y = drawParagraph(fb, c.prompt, x: 68, y: 40, width: 230, spacing: 11)
        drawMenu(fb, c.options, x: 40, y: max(y + 16, 100), sel: sel, spacing: 16, w: 240)
        hint(fb, "\(kOK): choose")
    }

    func drawEpitaph(_ fb: WCanvas) {
        fb.gradient(0, 0, 320, 130, C(0x2B2B48), C(0x7A6A88))
        for x in 0..<320 { let h = Int(14 + 6 * sin(Double(x) * 0.04)); fb.fill(x, 130 - h, 1, h, C(0x3A3048)) }
        fb.fill(0, 130, 320, 110, C(0x3A4A30))
        guard let i = pendingEpitaphs.first, party.indices.contains(i) else { return }
        fb.circle(160, 46, 34, C(0x8A8A92)); fb.fill(126, 46, 69, 74, C(0x8A8A92))
        fb.circle(160, 48, 31, C(0xA8A8B0)); fb.fill(129, 48, 63, 70, C(0xA8A8B0))
        fb.fill(118, 118, 85, 6, C(0x5A4A3A))
        fb.textCentered("Here lies", 160, 32, C(0x4A4A52))
        fb.textCentered(party[i].name, 160, 46, C(0x3A3A42), scale: 2)
        for (k, l) in fb.wrap(Self.epitaphs[sel], 58).enumerated() { fb.textCentered(l, 160, 68 + k * 10, C(0x4A4A52)) }
        fb.textCentered(dateText, 160, 128, C(0xC9C0B0))
        let spots = [70, 90, 110, 212, 232, 252]
        var k = 0
        for (j, m) in party.enumerated() where m.alive && j != i {
            let x = spots[k % spots.count]
            drawPerson(fb, x, 140, m.look, step: 0, left: x > 160)
            k += 1
        }
        fb.fill(0, 146, 320, 94, panelBG)
        fb.fill(0, 146, 320, 2, C(0x8A5A34))
        fb.textCentered("Choose an epitaph for \(party[i].name)", 160, 151, gold)
        for (k, e) in Self.epitaphs.enumerated() {
            let y = 165 + k * 11
            hot(40, y - 2, 240, 11, .select(k))
            if k == sel { fb.fill(40, y - 2, 240, 11, selBar); fb.text("▶", 46, y, gold) }
            fb.text(e, 56, y, k == sel ? panelVal : panelLab)
        }
    }

    // MARK: Endings

    func drawGameOver(_ fb: WCanvas) {
        fb.gradient(0, 0, 320, 150, C(0x1B1F3B), C(0x53306B))
        for k in 0..<40 { fb.set((k * 71) % 320, (k * 37) % 120, k % 3 == 0 ? C(0xFFFFFF) : C(0x8B9BB4)) }
        fb.fill(0, 150, 320, 90, C(0x2A2A22))
        fb.fill(140, 96, 40, 56, C(0x8B8B8B)); fb.circle(160, 98, 20, C(0x8B8B8B))
        fb.fill(144, 100, 32, 50, C(0xA5A5A5)); fb.circle(160, 100, 16, C(0xA5A5A5))
        fb.textCentered("Here", 160, 104, C(0x3A3A3A))
        fb.textCentered("lies", 160, 114, C(0x3A3A3A))
        fb.textCentered(leaderName, 160, 126, C(0x3A3A3A))
        fb.fill(132, 150, 56, 4, C(0x4A3A2A))
        fb.textCentered("Your Journey Has Ended", 160, 18, C(0xF08A70), scale: 2)
        for (i, l) in fb.wrap(gameOverText, 280).enumerated() { fb.textCentered(l, 160, 44 + i * 11, C(0xF4E4C0)) }
        fb.textCentered("\(miles) miles in \(day) days — \(max(0, totalMiles - miles)) miles short.", 160, 160, C(0xC9A877))
        drawPartyRow(fb, y: 178)
        if t > 90 && (ctx.frame / 30) % 2 == 0 { fb.textCentered("\(kOK): title screen", 160, 220, C(0xFFFFFF)) }
    }

    func drawVictory(_ fb: WCanvas) {
        temp = 70; precip = 0
        drawScene(fb, big: 12)
        let welcome = "Welcome to Juniper Valley!"
        fb.textCentered(welcome, 160, 8, gold, scale: fb.textWidth(welcome, scale: 2) > 300 ? 1 : 2, shadow: C(0x2A1A12))
        fb.fill(0, 148, 320, 92, panelBG)
        fb.fill(0, 148, 320, 2, C(0x8A5A34))
        fb.text("Arrived \(dateText), after \(day) days", 12, 154, panelVal)
        fb.text("Survivors: \(aliveCount) of \(party.count)", 12, 165, panelVal)
        fb.textRight("\(survivorPts) pts", 308, 165, panelVal)
        fb.text("Supplies and money", 12, 176, panelVal)
        fb.textRight("\(goodsPts) pts", 308, 176, panelVal)
        fb.text("\(Self.professions[profession].name) bonus ×\(Self.professions[profession].mult)", 12, 187, panelLab)
        fb.text("Rating: \(finalRank)", 12, 198, C(0x8FD36A))
        fb.text("Final score", 12, 212, gold)
        fb.textRight("\(finalScore)", 308, 205, gold, scale: 2)
        if let r = fameRank { fb.text("Hall of Fame #\(r + 1)!", 12, 226, C(0xF08A70)) }
        if t > 90 && (ctx.frame / 30) % 2 == 0 { fb.textRight("\(kOK): title screen", 308, 226, C(0xFFFFFF)) }
    }
}
