import Foundation
import AppKit

// Dev tool: `RetroShelf --crgallery <outdir> menus` renders every menu with as much content as possible.
extension CinderRidgeGallery {
    static func menus(_ g: CinderRidge, _ ctx: GameContext, _ fb: Framebuffer, _ out: URL) {
        func shot(_ name: String) { g.draw(fb); try? fb.makeCGImage()?.pngData()?.write(to: out.appendingPathComponent("\(name).png")) }
        g.newGame(slot: 2)
        g.setMode(.play)
        for i in ["axe", "lantern", "radio", "rod", "camera", "slingshot", "canteen", "key", "lure"] { g.give(i) }
        for (k, v) in ["minekey": 1, "trailmix": 9, "bait": 40, "firstaid": 2, "film": 60] { g.ex.counts[k] = v }
        for f in ["upBoots", "upAxe", "upPie", "canteenFull", "biscuitQuest", "lureQuest", "hikerQuest", "locketQuest", "grampsQuest", "metSilas", "jonahSaved", "gotSupplies"] { g.set(f) }
        g.pages = Set(1...6)
        g.maxHp = 20; g.hp = 13
        g.ex.money = 99999
        for k in CinderRidge.fishKinds { g.ex.fishLog[k.id] = k.size.upperBound; g.ex.fishBag[k.id] = 9 }
        for s in CinderRidge.photoSubjects { g.ex.photos.append(s.id) }
        for (i, s) in CinderRidge.satellites.enumerated() { g.ex.sats[s.id] = s.elena ?? ["Second Breakfast", "Sir Blinks-a-Lot", "Little Dipper Jr.", "Ol' Reliable", "Nova Scotia"][i % 5] }
        g.day = 12; g.minutes = 23 * 60 + 59
        g.enterMap("world", x: 1765, y: 900, dir: 0)
        g.updateRegion()
        g.ex.weather = 3
        for pad in [false, true] {
            g.refreshDevice()
            g.usingPad = pad
            if pad { g.glyphs = ["a": "cross", "b": "circle", "x": "triangle", "y": "square", "start": "Menu", "l": "L1", "r": "R1"] }
            let tag = pad ? "pad" : "kb"
            for tab in 0..<CinderRidge.menuTabs.count {
                for sel in [0, 5, 11, 15] {
                    g.menuOpen = true; g.menuTab = tab; g.menuSel = min(sel, tab == 1 ? 5 : 15)
                    if tab == 3 { g.menuSel = min(sel, CinderRidge.fishKinds.count - 1) }
                    if tab == 5 { g.menuSel = sel % 2 }
                    shot("m-\(tag)-tab\(tab)-sel\(sel)")
                    if tab == 0 || tab == 2 || tab == 5 { break }
                }
            }
            g.menuOpen = false
            g.openShop(); g.shopSel = 7; shot("m-\(tag)-shop"); g.activity = nil
            g.pageView = 4; shot("m-\(tag)-page4"); g.pageView = 6; shot("m-\(tag)-page6"); g.pageView = nil
            g.say([g.ln("hal", "Nine, I've got smoke. A thin gray column, somewhere out east-southeast of your tower, maybe past the survey camp. Can you get a bearing on it?"),
                   g.ask("wren", "", [("Tower Four, Tower Nine. Smoke report, bearing 127.", []), ("I'm heading straight there to beat it out with the axe right now.", []), ("Not now.", [])])])
            g.dialog?.shown = 999
            shot("m-\(tag)-dialog")
            g.dialog?.idx = 1; g.dialog?.shown = 0
            shot("m-\(tag)-choices")
            g.dialog = nil
            g.showToast("You found a Heartseed! It hums with warmth. Your heart grows stronger, and you feel ready for whatever the ridge throws at you next.")
            shot("m-\(tag)-hud")
            g.toastT = 0
            g.openFinder(); shot("m-\(tag)-finder"); g.activity = nil
            g.openStars(); for _ in 0..<5 { g.stars.t += 1 }; shot("m-\(tag)-stars"); g.activity = nil
            g.startFishing(0); shot("m-\(tag)-fishing"); g.activity = nil
        }
        g.setMode(.title)
        for (m, name) in [(0, "title"), (1, "load"), (3, "confirm")] { g.titleMenu = m; g.modeT = 200; shot("m-\(name)") }
        print("menu shots written")
    }
}
