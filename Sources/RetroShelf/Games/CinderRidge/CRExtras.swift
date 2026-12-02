import Foundation

/// Progress added after the first release: money, consumables, collections, lookout duty, weather.
/// Decodes missing keys as defaults so older saves keep loading.
struct CRExtra: Codable {
    struct Smoke: Codable {
        var spot: Int
        var start: Double
        /// 0 waiting, 1 burning, 2 reported (still burning), 3 out, 4 handled by crews
        var state: Int
        var lightning = false
    }

    var money = 0
    var counts: [String: Int] = [:]
    var fishBag: [String: Int] = [:]
    var fishLog: [String: Int] = [:]
    var photos: [String] = []
    var photoPaid = 0
    var sats: [String: String] = [:]
    var bond = 0
    var weather = 0
    var equipped = 0
    var smokes: [Smoke] = []
    var fishCaught = 0
    var reports = 0

    init() {}

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        money = try c.decodeIfPresent(Int.self, forKey: .money) ?? 0
        counts = try c.decodeIfPresent([String: Int].self, forKey: .counts) ?? [:]
        fishBag = try c.decodeIfPresent([String: Int].self, forKey: .fishBag) ?? [:]
        fishLog = try c.decodeIfPresent([String: Int].self, forKey: .fishLog) ?? [:]
        photos = try c.decodeIfPresent([String].self, forKey: .photos) ?? []
        photoPaid = try c.decodeIfPresent(Int.self, forKey: .photoPaid) ?? 0
        sats = try c.decodeIfPresent([String: String].self, forKey: .sats) ?? [:]
        bond = try c.decodeIfPresent(Int.self, forKey: .bond) ?? 0
        weather = try c.decodeIfPresent(Int.self, forKey: .weather) ?? 0
        equipped = try c.decodeIfPresent(Int.self, forKey: .equipped) ?? 0
        smokes = try c.decodeIfPresent([Smoke].self, forKey: .smokes) ?? []
        fishCaught = try c.decodeIfPresent(Int.self, forKey: .fishCaught) ?? 0
        reports = try c.decodeIfPresent(Int.self, forKey: .reports) ?? 0
    }
}

extension CinderRidge {
    enum Activity { case finder, fishing, stars, shop, photo }

    // MARK: Save slots

    static let slotCount = 3
    static func slotKey(_ i: Int) -> String { "cr.save.slot\(i)" }
    static func photoKey(_ i: Int) -> String { "cr.photos.slot\(i)" }

    struct SlotInfo { let day: Int; let place: String; let played: Int; let hearts: Int; let money: Int; let savedAt: Double; let done: Bool }

    static func migrateOldSave() {
        let d = UserDefaults.standard
        if let old = d.data(forKey: saveKey), d.data(forKey: slotKey(0)) == nil {
            d.set(old, forKey: slotKey(0))
            d.removeObject(forKey: saveKey)
        }
    }

    static func slotInfo(_ i: Int) -> SlotInfo? {
        guard let data = UserDefaults.standard.data(forKey: slotKey(i)), let s = try? JSONDecoder().decode(Save.self, from: data) else { return nil }
        return SlotInfo(day: s.day, place: s.place ?? "Cinder Ridge", played: s.playFrames / 60, hearts: s.maxHp / 2,
                        money: s.extra?.money ?? 0, savedAt: s.savedAt ?? 0, done: s.flags.contains("postgame"))
    }

    static var anySave: Bool { (0..<slotCount).contains { slotInfo($0) != nil } }

    static var latestSlot: Int? {
        var best: (Int, Double)?
        for i in 0..<slotCount { if let info = slotInfo(i), best == nil || info.savedAt > best!.1 { best = (i, info.savedAt) } }
        return best?.0
    }

    // MARK: Money and items

    func addMoney(_ n: Int, _ why: String? = nil) {
        ex.money += n
        moneyFlash = 60
        if let why { showToast("+$\(n)  \(why)") }
        sfx(CRSound.coin)
    }

    func count(_ k: String) -> Int { ex.counts[k] ?? 0 }
    func addCount(_ k: String, _ n: Int) { ex.counts[k] = max(0, count(k) + n) }

    /// Items that go in the item slot, in cycle order.
    var equippables: [String] {
        var list: [String] = []
        if has("lantern") { list.append("lantern") }
        if has("slingshot") { list.append("slingshot") }
        if has("camera") { list.append("camera") }
        if count("trailmix") > 0 { list.append("trailmix") }
        return list
    }

    var equippedItem: String? {
        let list = equippables
        guard !list.isEmpty else { return nil }
        return list[min(ex.equipped, list.count - 1)]
    }

    func cycleItem() {
        let list = equippables
        guard list.count > 1 else { if list.isEmpty { showToast("No items to switch between yet.") }; return }
        ex.equipped = (min(ex.equipped, list.count - 1) + 1) % list.count
        itemFlash = 40
        sfx(CRSound.move)
    }

    func useItem() {
        guard let item = equippedItem else { showToast("Nothing to use yet."); return }
        switch item {
        case "lantern":
            lanternOn.toggle(); sfx(lanternOn ? CRSound.lanternOn : CRSound.lanternOff)
        case "slingshot":
            fireSlingshot()
        case "camera":
            startPhoto()
        case "trailmix":
            guard hp < maxHp else { showToast("You're not hungry right now."); return }
            addCount("trailmix", -1)
            hp = min(maxHp, hp + 6)
            sfx(CRSound.heart)
            showToast("Trail mix. Peanuts, raisins, mostly M&Ms. (+3 hearts)")
            if count("trailmix") == 0 { ex.equipped = 0 }
        default: break
        }
    }

    func itemIcon(_ item: String) -> Img {
        switch item {
        case "lantern": return CRArtFX.icon(.lantern, full: lanternOn)
        case "slingshot": return CRExtraArt.slingshotIcon
        case "camera": return CRExtraArt.cameraIcon
        case "trailmix": return CRExtraArt.trailMixIcon
        default: return CRArtFX.icon(.radio)
        }
    }

    // MARK: Shop

    struct ShopItem { let id: String; let name: String; let desc: String; let price: Int; let amount: Int; let max: Int; let once: Bool }

    static let shopItems: [ShopItem] = [
        ShopItem(id: "trailmix", name: "Trail Mix", desc: "Use from your item slot to heal 3 hearts.", price: 8, amount: 1, max: 9, once: false),
        ShopItem(id: "bait", name: "Worm Bait (5)", desc: "Fish bite sooner, and rare fish show up more often.", price: 5, amount: 5, max: 40, once: false),
        ShopItem(id: "film", name: "Camera Film (12)", desc: "Twelve more exposures for your camera.", price: 6, amount: 12, max: 60, once: false),
        ShopItem(id: "firstaid", name: "First-Aid Kit", desc: "If you're knocked out, it patches you up on the spot.", price: 25, amount: 1, max: 2, once: false),
        ShopItem(id: "upPie", name: "Marge's Famous Pie", desc: "Rhubarb. Restorative. Permanently adds a heart.", price: 60, amount: 1, max: 1, once: true),
        ShopItem(id: "upBoots", name: "Trail Boots", desc: "Walk a little faster and roll a little farther.", price: 45, amount: 1, max: 1, once: true),
        ShopItem(id: "upAxe", name: "Whetstone", desc: "Sharpen the axe: it does double damage.", price: 55, amount: 1, max: 1, once: true),
    ]

    var shopOpenNow: Bool { minutes >= 8 * 60 && minutes < 18 * 60 }

    func openShop() {
        activity = .shop
        shopSel = 0
        sfx(CRSound.menuOpen)
    }

    func shopRows() -> [(label: String, price: Int?, desc: String, available: Bool)] {
        var rows: [(String, Int?, String, Bool)] = []
        let fishN = ex.fishBag.values.reduce(0, +)
        rows.append(("Sell your catch (\(fishN) fish)", nil, fishN == 0 ? "Bring Marge fish from the lake and river and she'll buy them." : "Marge pays fair. Total: $\(fishValue())", fishN > 0))
        for it in CinderRidge.shopItems {
            let owned = it.once ? flag(it.id) : count(it.id) >= it.max
            rows.append((it.name + (owned ? (it.once ? "  (owned)" : "  (full)") : ""), it.price, it.desc, !owned))
        }
        rows.append(("Leave", nil, "Come back anytime, hon.", true))
        return rows
    }

    func updateShop(_ p: PadInput) {
        let rows = shopRows()
        if p.p(.up) { shopSel = (shopSel + rows.count - 1) % rows.count; sfx(CRSound.move) }
        if p.p(.down) { shopSel = (shopSel + 1) % rows.count; sfx(CRSound.move) }
        if p.p(.b) || (p.p(.a) && shopSel == rows.count - 1) { activity = nil; sfx(CRSound.menuClose); return }
        guard p.p(.a) else { return }
        if shopSel == 0 {
            let v = fishValue()
            guard v > 0 else { sfx(CRSound.error); return }
            ex.fishBag = [:]
            addMoney(v, "for your catch")
            return
        }
        let it = CinderRidge.shopItems[shopSel - 1]
        guard rows[shopSel].available else { sfx(CRSound.error); return }
        guard ex.money >= it.price else { showToast("Not enough money. ($\(it.price))"); sfx(CRSound.error); return }
        ex.money -= it.price
        if it.once {
            set(it.id)
            if it.id == "upPie" { maxHp += 2; hp = maxHp }
        } else {
            addCount(it.id, it.amount)
        }
        sfx(CRSound.buy)
        showToast("Bought \(it.name).")
        save()
    }

    func drawShop(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        cv.fillA(0, 0, W, H, hexC(0x08060A), 150)
        let px = 70, py = 40, pw = W - 140, ph = H - 80
        panel(cv, px, py, pw, ph, alpha: 245)
        cv.bigText("Marge's General Store", px + 16, baseline: py + 26, size: 18, font: CRFont.serif, CinderRidge.cream)
        cv.textRight("$\(ex.money)", px + pw - 16, py + 14, hexC(0xF0D070))
        let rows = shopRows()
        for (i, r) in rows.enumerated() {
            let y = py + 44 + i * 20
            if i == shopSel { cv.roundRect(px + 10, y - 4, pw - 20, 18, 3, hexC(0x4A3424), 255) }
            cv.text(r.label, px + 22, y, r.available ? (i == shopSel ? hexC(0xFFFFFF) : CinderRidge.cream) : CinderRidge.dimText)
            if let price = r.price { cv.textRight("$\(price)", px + pw - 22, y, ex.money >= price ? hexC(0xF0D070) : hexC(0xA06050)) }
        }
        cv.fillA(px + 14, py + ph - 44, pw - 28, 1, CinderRidge.border, 120)
        for (i, l) in CRCanvas.wrap(rows[min(shopSel, rows.count - 1)].desc, pw - 40).prefix(2).enumerated() {
            cv.text(l, px + 20, py + ph - 36 + i * 13, CinderRidge.dimText)
        }
    }

    // MARK: Autosave indicator and corner minimap

    func drawSaveIndicator(_ cv: CRCanvas) {
        guard saveIconT > 0 else { return }
        let W = CinderRidge.W, H = CinderRidge.H
        let a = min(256, saveIconT * 8)
        let x = CinderRidge.miniCenter.x - 32, y = CinderRidge.miniCenter.y - CinderRidge.miniR - 52
        cv.roundRect(x, y, 64, 16, 4, CinderRidge.ink, a * 200 / 256)
        for i in 0..<6 {
            let ang = Double(t) * 0.15 + Double(i) * 1.047
            let k = (i + t / 4) % 6
            cv.blend(x + 9 + Int(cos(ang) * 4), y + 8 + Int(sin(ang) * 4), CinderRidge.accent, a * (90 + k * 30) / 256)
        }
        cv.text("Saving", x + 18, y + 3, CinderRidge.cream, alpha: a)
    }

    /// Where the round minimap sits: its center and radius.
    static let miniR = 44
    static var miniCenter: (x: Int, y: Int) { (W - 82, H - miniR - 12) }

    func drawCornerMinimap(_ cv: CRCanvas) {
        guard map.id == "world" else { return }
        let mm = worldMinimap
        let step = 7.0
        let R = CinderRidge.miniR
        let (cx, cy) = CinderRidge.miniCenter
        // Frame: a dark rim, then a warm brass ring
        cv.circle(cx, cy + 1, R + 4, hexC(0x0E0A08), 160)
        cv.circle(cx, cy, R + 4, hexC(0x6A5038))
        cv.circle(cx, cy, R + 2, CinderRidge.border)
        // Map, centered on the player
        let pcx = player.x / step, pcy = player.y / step
        for dy in -R...R {
            let span = Int((Double(R * R - dy * dy)).squareRoot())
            for dx in -span...span {
                let mx = Int(pcx) + dx, my = Int(pcy) + dy
                let c = (mx >= 0 && my >= 0 && mx < mm.w && my < mm.h) ? mm.px[my * mm.w + mx] : hexC(0x2A3A28)
                // Soft darkening toward the rim
                let d2 = dx * dx + dy * dy
                let edge = d2 > (R - 5) * (R - 5) ? 200 : 256
                cv.set(cx + dx, cy + dy, edge < 256 ? shade(c, Double(edge) / 256) : c)
            }
        }
        cv.ring(cx, cy, R, hexC(0x3A2A1C), 200)
        // Markers clamp to the rim when they're off the edge
        func marker(_ wx: Double, _ wy: Double) -> (Int, Int, Bool) {
            var dx = wx / step - pcx, dy = wy / step - pcy
            let d = (dx * dx + dy * dy).squareRoot()
            let lim = Double(R - 4)
            let inside = d <= lim
            if !inside { dx *= lim / d; dy *= lim / d }
            return (cx + Int(dx.rounded()), cy + Int(dy.rounded()), inside)
        }
        for s in ex.smokes where s.state == 1 || s.state == 2 {
            let p = CinderRidge.smokeSpots[s.spot]
            let m = marker(p.x, p.y)
            if s.state == 2 || (t / 20) % 2 == 0 { cv.circle(m.0, m.1, 2, hexC(0xE04A2A)) }
        }
        if let tg = objective().target {
            let m = marker(tg.x, tg.y)
            let c = CinderRidge.accent
            cv.fill(m.0 - 1, m.1 - 2, 3, 5, c); cv.fill(m.0 - 2, m.1 - 1, 5, 3, c)
            if !m.2 { cv.set(m.0, m.1, hexC(0xFFFFFF)) }
        }
        // North marker
        cv.circle(cx, cy - R - 2, 5, hexC(0x3A2A1C))
        cv.textCentered("N", cx + 1, cy - R - 6, CinderRidge.cream)
        // Player arrow
        let d = dirVec
        cv.circle(cx, cy, 3, hexC(0x1A1410))
        cv.circle(cx, cy, 2, hexC(0xFFFFFF))
        cv.set(cx + Int(d.x * 3), cy + Int(d.y * 3), hexC(0xE03A3A))
        cv.set(cx + Int(d.x * 4), cy + Int(d.y * 4), hexC(0xE03A3A))
        // Place name, centered above the dial
        if !lastRegion.isEmpty {
            let lw = CRCanvas.textWidth(lastRegion)
            let lx = min(CinderRidge.W - lw - 8, cx - lw / 2)
            let ly = cy - R - 30
            cv.roundRect(lx - 5, ly - 3, lw + 10, 15, 4, CinderRidge.ink, 210)
            cv.text(lastRegion, lx, ly, CinderRidge.cream)
        }
    }

    /// Hearts, money and the item slot along the top-left.
    func drawStatus(_ cv: CRCanvas) {
        let S = CRSprites.shared
        let n = maxHp / 2
        for i in 0..<n {
            let kind = hp >= (i + 1) * 2 ? 2 : (hp == i * 2 + 1 ? 1 : 0)
            var y = 8
            if hp <= 2 && kind > 0 && (t / 8) % 4 == 0 { y -= 1 }
            cv.blit(S.hearts[kind], 10 + (i % 10) * 14, y + (i / 10) * 13)
        }
        let rowY = 24 + ((n - 1) / 10) * 13
        // Money
        cv.circle(16, rowY + 5, 5, hexC(0x8A6A20)); cv.circle(16, rowY + 4, 5, hexC(0xE8C048))
        cv.text("$", 14, rowY, hexC(0x6A4A10))
        if moneyFlash > 0 { moneyFlash -= 1 }
        cv.text("\(ex.money)", 25, rowY, moneyFlash > 0 && (moneyFlash / 6) % 2 == 0 ? hexC(0xFFF0A0) : CinderRidge.cream, shadow: hexC(0x000000))
        // Item slot
        guard let item = equippedItem else { return }
        let bx = 10, by = rowY + 16
        panel(cv, bx, by, 26, 26, alpha: 220, edge: itemFlash > 0 ? CinderRidge.accent : CinderRidge.border)
        if itemFlash > 0 { itemFlash -= 1 }
        let icon = itemIcon(item)
        cv.blit(icon, bx + 13 - icon.w / 2, by + 13 - icon.h / 2)
        var label = ""
        switch item {
        case "camera": label = "\(count("film"))"
        case "trailmix": label = "\(count("trailmix"))"
        case "lantern": label = lanternOn ? "on" : "off"
        default: break
        }
        if !label.isEmpty { cv.textRight(label, bx + 25, by + 17, hexC(0xFFFFFF), shadow: hexC(0x000000)) }
        let kw = drawKey(cv, bx + 30, by + 1, .x)
        cv.text(CinderRidge.itemName(item), bx + 34 + kw, by + 3, CinderRidge.cream, shadow: hexC(0x000000), alpha: 220)
        if equippables.count > 1 {
            let kw2 = drawKey(cv, bx + 30, by + 14, .l)
            cv.text("Switch", bx + 34 + kw2, by + 16, CinderRidge.dimText, shadow: hexC(0x000000), alpha: 200)
        }
    }

    static func itemName(_ id: String) -> String {
        switch id {
        case "lantern": return "Lantern"; case "slingshot": return "Slingshot"; case "camera": return "Camera"; case "trailmix": return "Trail Mix"
        default: return id.capitalized
        }
    }
}

/// Icons and sprites for the newer systems.
enum CRExtraArt {
    static let slingshotIcon: Img = {
        var im = Img(16, 16)
        im.line(8, 15, 8, 9, hexC(0x8A5E36), thick: 2)
        im.line(8, 9, 3, 3, hexC(0xA87A4A), thick: 2); im.line(8, 9, 13, 3, hexC(0xA87A4A), thick: 2)
        im.line(3, 3, 8, 7, hexC(0xC8B090)); im.line(13, 3, 8, 7, hexC(0xC8B090))
        im.fill(7, 6, 3, 2, hexC(0x6A4A30))
        im.outline(0.45)
        return im
    }()
    static let cameraIcon: Img = {
        var im = Img(16, 16)
        im.fill(1, 4, 14, 10, hexC(0xE8D040)); im.fill(1, 4, 14, 2, hexC(0xF8E880)); im.fill(1, 11, 14, 3, hexC(0xB89A20))
        im.ellipse(9, 9, 3.5, 3.5) { dx, dy in dx * dx + dy * dy < 0.35 ? hexC(0x5A7A9A) : hexC(0x2A2A2E) }
        im.fill(3, 2, 4, 2, hexC(0x2A2A2E)); im.fill(12, 5, 2, 2, hexC(0xFFFFFF))
        im.outline(0.45)
        return im
    }()
    static let trailMixIcon: Img = {
        var im = Img(16, 16)
        im.fill(3, 3, 10, 12, hexC(0x8A6A4A)); im.fill(3, 3, 10, 2, hexC(0xB08A60))
        for (x, y, c) in [(5, 7, hexC(0xE04040)), (8, 9, hexC(0xF0D040)), (10, 6, hexC(0x5A3A20)), (6, 11, hexC(0x40A0E0)), (10, 12, hexC(0xD8B070))] { im.fill(x, y, 2, 2, c) }
        im.outline(0.45)
        return im
    }()
    static let rodIcon: Img = {
        var im = Img(16, 16)
        im.line(2, 14, 13, 2, hexC(0x8A6A3A), thick: 1); im.line(3, 14, 14, 2, hexC(0xA88A50))
        im.ellipse(5, 11, 2, 2, hexC(0x4A4A50)); im.line(14, 2, 14, 10, hexC(0xD8D8D8)); im.fill(13, 10, 3, 2, hexC(0xE03A3A))
        im.outline(0.45)
        return im
    }()
}
