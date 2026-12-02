import Foundation

/// Title-screen menus for the three save slots.
extension CinderRidge {
    static let titleOptions = ["Continue", "Load Game", "New Game", "Credits"]

    func updateTitleMenu(_ p: PadInput) {
        let hasAny = CinderRidge.anySave
        switch titleMenu {
        case 0:
            let n = CinderRidge.titleOptions.count
            func valid(_ i: Int) -> Bool { (i == 0 || i == 1) ? hasAny : true }
            if !valid(titleSel) { titleSel = 2 }
            if p.p(.up) { repeat { titleSel = (titleSel + n - 1) % n } while !valid(titleSel); sfx(CRSound.move) }
            if p.p(.down) { repeat { titleSel = (titleSel + 1) % n } while !valid(titleSel); sfx(CRSound.move) }
            guard p.p(.a) || p.startPressed else { return }
            switch titleSel {
            case 0:
                guard let s = CinderRidge.latestSlot else { return }
                sfx(CRSound.select)
                if load(slot: s) { setMode(.play); fade = Fade(t: 18, dur: 36, action: nil) }
            case 1:
                sfx(CRSound.select); titleMenu = 1; slotSel = CinderRidge.latestSlot ?? 0
            case 2:
                sfx(CRSound.select); titleMenu = 2
                slotSel = (0..<CinderRidge.slotCount).first { CinderRidge.slotInfo($0) == nil } ?? 0
            default:
                sfx(CRSound.select); setMode(.credits); creditsY = 0
            }
        case 1, 2:
            if p.p(.up) { slotSel = (slotSel + CinderRidge.slotCount - 1) % CinderRidge.slotCount; sfx(CRSound.move) }
            if p.p(.down) { slotSel = (slotSel + 1) % CinderRidge.slotCount; sfx(CRSound.move) }
            if p.p(.b) { titleMenu = 0; sfx(CRSound.menuClose); return }
            guard p.p(.a) || p.startPressed else { return }
            let occupied = CinderRidge.slotInfo(slotSel) != nil
            if titleMenu == 1 {
                guard occupied else { sfx(CRSound.error); return }
                sfx(CRSound.select)
                if load(slot: slotSel) { titleMenu = 0; setMode(.play); fade = Fade(t: 18, dur: 36, action: nil) }
            } else if occupied {
                titleMenu = 3; confirmSel = 1; sfx(CRSound.select)
            } else {
                beginNewGame(slot: slotSel)
            }
        default:
            if p.p(.left) || p.p(.right) || p.p(.up) || p.p(.down) { confirmSel = 1 - confirmSel; sfx(CRSound.move) }
            if p.p(.b) { titleMenu = 2; sfx(CRSound.menuClose); return }
            if p.p(.a) || p.startPressed {
                if confirmSel == 0 { beginNewGame(slot: slotSel) } else { titleMenu = 2; sfx(CRSound.menuClose) }
            }
        }
    }

    func drawTitleMenu(_ cv: CRCanvas, fade: Int) {
        let W = CinderRidge.W
        if titleMenu == 0 {
            let hasAny = CinderRidge.anySave
            for (i, o) in CinderRidge.titleOptions.enumerated() {
                let y = 206 + i * 24
                let avail = (i == 0 || i == 1) ? hasAny : true
                let sel = i == titleSel
                if sel {
                    let tw = CRFont.image(o, font: CRFont.sans, size: 17, tracking: 1).advance
                    cv.fillA(W / 2 - tw / 2 - 26, y - 15, tw + 52, 22, hexC(0x1A0C18), 120)
                    cv.bigText("›", W / 2 - tw / 2 - 18 - (t / 15) % 2, baseline: y + 1, size: 18, font: CRFont.sans, hexC(0xFFC080))
                    cv.bigText("‹", W / 2 + tw / 2 + 10 + (t / 15) % 2, baseline: y + 1, size: 18, font: CRFont.sans, hexC(0xFFC080))
                }
                cv.bigTextCentered(o, W / 2, baseline: y, size: 17, font: CRFont.sans, avail ? (sel ? hexC(0xFFFFFF) : hexC(0xF0D8C8)) : hexC(0x8A7080), alpha: fade, tracking: 1)
            }
            return
        }
        // Slot cards
        let pw = 340, px = W / 2 - pw / 2, py = titleMenu == 3 ? 156 : 168
        panel(cv, px, py, pw, titleMenu == 3 ? 178 : 150, alpha: 235)
        cv.textCentered(titleMenu == 1 ? "LOAD GAME" : (titleMenu == 3 ? "OVERWRITE THIS SLOT?" : "NEW GAME: PICK A SLOT"), W / 2, py + 8, CinderRidge.accent)
        for i in 0..<CinderRidge.slotCount {
            let y = py + 26 + i * 38
            let sel = i == slotSel
            cv.roundRect(px + 10, y, pw - 20, 34, 4, sel ? hexC(0x4A3424) : hexC(0x241A14), 255)
            if sel { cv.roundRect(px + 10, y, 3, 34, 1, CinderRidge.accent, 255) }
            if let info = CinderRidge.slotInfo(i) {
                let dayText = info.done ? "Season complete" : "Day \(info.day)"
                cv.text(CRCanvas.fit("Slot \(i + 1)   \(dayText)   \(info.place)", pw - 40), px + 20, y + 6, sel ? hexC(0xFFFFFF) : CinderRidge.cream)
                let played = String(format: "%d:%02d", info.played / 3600, (info.played / 60) % 60)
                cv.text("\(info.hearts) hearts   $\(info.money)   played \(played)", px + 20, y + 20, CinderRidge.dimText)
            } else {
                cv.text("Slot \(i + 1)   Empty", px + 20, y + 12, sel ? hexC(0xFFFFFF) : CinderRidge.dimText)
            }
        }
        if titleMenu == 3 {
            let bx = W / 2 - 90, by = py + 146
            cv.roundRect(bx, by, 180, 24, 4, hexC(0x241A14), 255)
            for (k, label) in ["Overwrite", "Cancel"].enumerated() {
                let x = bx + 10 + k * 86
                if k == confirmSel { cv.roundRect(x, by + 4, 76, 16, 3, hexC(0x4A3424), 255) }
                cv.textCentered(label, x + 38, by + 7, k == confirmSel ? hexC(0xFFFFFF) : CinderRidge.dimText)
            }
        }
    }
}
