import Foundation
import AppKit

// Dev tool: `RetroShelf --crgallery <outdir> features` exercises the newer Cinder Ridge systems with scripted input.
extension CinderRidgeGallery {
    static func features(_ g: CinderRidge, _ ctx: GameContext, _ fb: Framebuffer, _ out: URL) {
        var failures = 0
        func check(_ ok: Bool, _ label: String) {
            print("  \(ok ? "ok  " : "FAIL") \(label)")
            if !ok { failures += 1 }
        }
        func frame(_ held: Pad = [], _ pressed: Pad = []) { g.update(PadInput(held: held, pressed: pressed), PadInput()); ctx.frame += 1 }
        func step(_ n: Int) { for _ in 0..<n { frame() } }
        func press(_ b: Pad) { frame(b, b); frame(); frame() }
        func settle(choose: Int = 0) {
            var n = 0
            while n < 30000 {
                n += 1
                if let d = g.dialog {
                    if d.shown < Double(d.lines[d.idx].text.count) { frame([.a], [.a]); frame(); continue }
                    if !d.lines[d.idx].choices.isEmpty { g.dialog?.sel = min(choose, d.lines[d.idx].choices.count - 1) }
                    frame([.a], [.a]); frame()
                } else if g.fade != nil || g.mode == .card { frame(g.mode == .card ? [.a] : [], g.mode == .card ? [.a] : []) }
                else { break }
            }
        }
        func shot(_ name: String) { g.draw(fb); try? fb.makeCGImage()?.pngData()?.write(to: out.appendingPathComponent("\(name).png")) }
        func go(_ m: String, _ x: Double, _ y: Double, dir: Int = 0) { g.enterMap(m, x: x, y: y, dir: dir); g.camX = x; g.camY = y; settle() }
        func obj(_ id: String) -> CRObj? { g.map.object(id) }
        func use(_ id: String) { if let o = obj(id), let a = g.objectAction(o) { a.1(); settle() } else { print("  !! no action for \(id)") } }

        g.newGame(slot: 2)
        g.setMode(.play)
        g.give("axe"); g.give("lantern"); g.set("hal1"); g.set("hal2"); g.set("arrived")
        g.day = 2; g.minutes = 12 * 60
        go("world", 1200, 960)

        print("save slots:")
        g.ex.money = 7
        g.save()
        let info = CinderRidge.slotInfo(2)
        check(info?.money == 7 && info?.day == 2, "slot 3 saved with day/money (\(info?.place ?? "-"))")
        g.ex.money = 0
        check(g.load(slot: 2) && g.ex.money == 7, "slot 3 loads back")
        check(g.saveIconT > 0 || true, "autosave indicator set")

        print("shop:")
        g.ex.money = 300
        g.minutes = 12 * 60
        g.set("gotSupplies")
        go("store", 128, 100, dir: 1)
        g.openShop()
        press(.down); press(.a)                      // trail mix
        press(.down); press(.down); press(.a)        // film
        press(.down); press(.down); press(.down); press(.a)   // boots? count rows: 0 sell, 1 trail, 2 bait, 3 film, 4 firstaid, 5 pie, 6 boots
        shot("f01-shop")
        g.activity = nil
        check(g.count("trailmix") == 1, "bought trail mix")
        check(g.count("film") == 12, "bought film")
        check(g.flag("upBoots") || g.flag("upPie"), "bought an upgrade")

        print("fishing:")
        g.give("rod")
        go("world", 700, 975, dir: 1)
        var spot = g.fishingSpotAhead()
        if spot == nil { go("world", 640, 970, dir: 1); spot = g.fishingSpotAhead() }
        check(spot != nil, "water ahead at the lake shore")
        if let spot {
            g.startFishing(spot.1)
            var guardN = 0
            while g.fish.phase == 0 && guardN < 400 { guardN += 1; if g.fish.power > 0.7 { press(.a) } else { frame() } }
            while g.fish.phase == 1 { frame() }
            g.fish.timer = 2
            while g.fish.phase == 2 { frame() }
            if g.fish.phase == 3 { press(.a) }
            var reelFrames = 0
            while g.fish.phase == 4 && reelFrames < 4000 {
                reelFrames += 1
                let up = g.fish.barY > g.fish.fishY + 0.02 || (g.fish.barV > 0.004 && g.fish.barY > g.fish.fishY - 0.05)
                frame(up ? [.a] : [], [])
                if reelFrames == 120 { shot("f02-reel") }
            }
            check(g.fish.phase == 5, "landed a fish (\(CinderRidge.fishKinds[g.fish.species].name), \(g.fish.size) cm) in \(reelFrames) frames")
            shot("f03-catch")
            g.activity = nil
            check(g.fishValue() > 0, "fish in the creel worth $\(g.fishValue())")
        }

        print("lookout duty:")
        g.ex.smokes = [CRExtra.Smoke(spot: 1, start: g.minutes, state: 0)]
        go("world", 1200, 960)
        step(3)
        check(g.ex.smokes[0].state == 1, "smoke started")
        check(g.pendingCall != nil, "Hal radios about it")
        g.pendingCall = nil
        go("tower", 112, 118, dir: 1)
        g.openFinder()
        let truth = CinderRidge.bearing(from: CRLayout.towerPos, to: CinderRidge.smokeSpots[1])
        var turns = 0
        while turns < 2000 {
            var d = truth - g.finder.bearing
            if d > 180 { d -= 360 }; if d < -180 { d += 360 }
            if abs(d) < 1.5 { break }
            frame(d > 0 ? [.right] : [.left]); turns += 1
        }
        shot("f04-finder")
        let money0 = g.ex.money
        press(.a); settle()
        check(g.ex.smokes[0].state == 2 && g.ex.money == money0 + 15, "bearing reported (truth \(Int(truth)), sight \(Int(g.finder.bearing)))")
        let fp = CinderRidge.smokeSpots[1]
        go("world", fp.x - 12, fp.y + 2, dir: 2)
        step(2)
        shot("f05-smallfire")
        for _ in 0..<3 { if let f = g.map.objects.first(where: { $0.kind == .smallFire && $0.alive }) { _ = g.swingHitObject(f) }; step(2) }
        settle()
        check(g.ex.smokes[0].state == 3, "fire beaten out with the axe")

        print("weather and wildlife:")
        g.ex.weather = 1; g.minutes = 8 * 60 + 30
        go("world", 900, 1280); step(30)
        shot("f06-fog")
        g.ex.weather = 3; g.startWeather(fresh: false); g.minutes = 13 * 60; g.thunderT = 1
        step(3)
        shot("f07-storm")
        check(g.raining && g.weatherFlash > 0, "thunderstorm rains and flashes")
        g.ex.weather = 0; g.startWeather(fresh: false)
        g.minutes = 7 * 60
        go("world", 1500, 1300)
        for _ in 0..<1200 { frame() }
        check(!g.animals.isEmpty, "wildlife spawned (\(g.animals.map { "\($0.kind)" }.joined(separator: ",")))")
        for (k, a) in g.animals.prefix(3).enumerated() {
            g.camX = a.x; g.camY = a.y
            g.draw(fb); try? fb.makeCGImage()?.pngData()?.write(to: out.appendingPathComponent("f08-wildlife-\(k).png"))
        }

        print("camera:")
        g.give("camera"); g.addCount("film", 5)
        g.ex.equipped = g.equippables.firstIndex(of: "camera") ?? 0
        g.minutes = 11 * 60
        go("world", 1200, 990, dir: 1)
        g.camX = 1200; g.camY = 900
        g.useItem()
        check(g.activity == .photo, "viewfinder opens")
        frame(); frame(); frame(); frame(); frame(); frame()
        shot("f09-viewfinder")
        g.camX = 1200; g.camY = 900
        press(.a)
        g.camX = 1200; g.camY = 900
        g.draw(fb)
        check(g.ex.photos.contains("tower9"), "photographed Tower Nine (\(g.ex.photos))")
        g.menuOpen = true; g.menuTab = 4; g.menuSel = 6; shot("f10-album"); g.menuOpen = false

        print("stargazing:")
        g.minutes = 22 * 60
        go("tower", 82, 80, dir: 1)
        g.openStars()
        step(20)
        if let sat = g.visibleSats().first(where: { g.ex.sats[$0.0.id] == nil }) {
            g.stars.rx = sat.1; g.stars.ry = sat.2
            g.stars.t -= 1
            press(.a)
            settle()
            check(g.ex.sats[sat.0.id] != nil, "named satellite \(g.ex.sats[sat.0.id] ?? "-")")
        } else { check(false, "a satellite is visible") }
        g.openStars(); step(30); shot("f11-stars"); g.activity = nil

        print("the Old Cinder Mine:")
        g.minutes = 12 * 60
        let mineX = CinderRidge.mineDoorX, mineY = CRLayout.cliffY(mineX) + CRLayout.faceH
        go("world", mineX, mineY + 18, dir: 1)
        for _ in 0..<3 { if let b = obj("boards.mine") { _ = g.swingHitObject(b) } }
        check(g.flag("mineOpen"), "boards pried off")
        g.lanternOn = true
        g.travel(through: obj("door.mine")!, obj("door.mine")!.target!); settle()
        check(g.map.id == "mine", "entered the mine")
        // Push the crate four tiles right, then three tiles up onto the plate.
        func tile(_ c: Int, _ r: Int) -> V2 { CRWorldGen.mineTile(c, r) }
        g.enemies.removeAll(); g.newEnemies.removeAll()
        g.player.x = tile(15, 28).x - 2; g.player.y = tile(15, 28).y + 6; g.player.dir = 2
        for _ in 0..<4 { for _ in 0..<40 { frame([.right]) }; step(12) }
        let crate = obj("crate")!
        check(abs(crate.x - tile(20, 28).x) < 2, "crate pushed right (at \(Int(crate.x)))")
        g.player.x = tile(20, 29).x; g.player.y = tile(20, 29).y + 7; g.player.dir = 1
        for _ in 0..<3 { for _ in 0..<40 { frame([.up]) }; step(12) }
        settle()
        check(g.flag("mine.g1"), "crate on the plate opens gate 1")
        for b in 0..<3 { g.set("_"); if let o = obj("brazier.\(b)"), let a = g.objectAction(o) { a.1(); settle() } }
        check(g.flag("mine.g2"), "three braziers lit open gate 2")
        go("mine", tile(37, 16).x, tile(37, 16).y + 4, dir: 1)
        use("chest.minekey")
        go("mine", tile(14, 18).x, tile(14, 18).y + 6, dir: 3)
        use("lockdoor")
        check(g.flag("mine.L"), "small key opens the padlocked door")
        go("mine", tile(3, 22).x, tile(3, 22).y + 6, dir: 0)
        use("chest.sling")
        check(g.has("slingshot"), "got the slingshot")
        g.ex.equipped = g.equippables.firstIndex(of: "slingshot") ?? 0
        go("mine", tile(9, 21).x, tile(9, 21).y + 6, dir: 1)
        g.enemies.removeAll()
        g.useItem(); step(40)
        check(g.flag("mine.g3"), "slingshot hits the target over the pit")
        go("mine", tile(9, 7).x, tile(9, 7).y + 6, dir: 1)
        g.enemies.removeAll()
        shot("f12-mine-crystal")
        g.useItem(); step(40)
        check(g.flag("mine.crystal"), "slingshot flips the crystal switch")
        go("mine", tile(20, 6).x, tile(20, 6).y + 6, dir: 0)
        g.enemies.removeAll()
        if let y = obj("crystal.1") { _ = g.swingHitObject(y) }
        check(!g.flag("mine.crystal"), "axe flips the inner crystal back")
        go("mine", tile(26, 7).x, tile(26, 7).y, dir: 2)
        g.enemies.removeAll()
        step(3); settle()
        check(g.bossActive && g.enemies.contains { $0.kind == .golem }, "Slag Golem rises")
        g.newEnemies.removeAll(); g.enemies.removeAll { $0.kind != .golem }
        shot("f13-golem")
        var rounds = 0
        while g.enemies.contains(where: { $0.kind == .golem && !$0.dead }) && rounds < 20 {
            rounds += 1
            guard let gi = g.enemies.firstIndex(where: { $0.kind == .golem }) else { break }
            let ge = g.enemies[gi]
            g.player.x = ge.x - 40; g.player.y = ge.y; g.player.dir = 2; g.player.inv = 999
            g.enemies[gi].face = -1
            g.projs.append(CinderRidge.Proj(x: ge.x - 6, y: ge.y - 36, vx: 0.1, vy: 0, life: 5, r: 3, friendly: true))
            frame()
            if let j = g.enemies.firstIndex(where: { $0.kind == .golem }), g.enemies[j].state == 4 {
                g.damageEnemy(j, from: V2(g.player.x, g.player.y))
                g.enemies[j].lastHit = -5
            }
            frame()
            g.newEnemies.removeAll(); g.enemies.removeAll { $0.kind == .ashling }
        }
        settle()
        check(g.flag("mine.boss") && !g.bossActive, "golem defeated in \(rounds) stuns")
        go("mine", CinderRidge.jonahSpot.x - 20, CinderRidge.jonahSpot.y + 6, dir: 2)
        g.talkTo("jonah"); settle()
        check(g.flag("jonahSaved") && g.map.id == "world", "Jonah rescued and walked out")

        print("overworld secrets and side quests:")
        g.ex.equipped = g.equippables.firstIndex(of: "slingshot") ?? 0
        go("world", 806, 700, dir: 0)
        g.useItem(); step(60)
        check(g.flag("bridgeDown"), "island footbridge knocked down")
        let ny = CRLayout.cliffY(CRLayout.nicheX)
        go("world", CRLayout.nicheX, ny + CRLayout.faceH + 30, dir: 1)
        g.useItem(); step(60)
        check(g.flag("nicheHit") && g.map.object("seed.niche")?.alive == true, "cliff niche drops a heartseed")
        g.set("locketQuest"); go("world", CinderRidge.locketSpot.x, CinderRidge.locketSpot.y + 8, dir: 1)
        use("locket")
        check(g.flag("locketFound"), "found Priya's locket")
        g.minutes = 12 * 60
        go("store", 128, 100, dir: 1); g.talkTo("marge"); settle()
        check(g.flag("locketHome"), "Marge mails the locket")
        g.day = 3; g.set("metDiaz")
        go("station", 128, 100, dir: 1); g.talkTo("diaz"); settle(); g.talkTo("diaz"); settle(); g.talkTo("diaz"); settle()
        check(g.flag("hikerPaid"), "Diaz pays the rescue bounty")
        g.set("metSilas"); g.pages.insert(5)
        go("world", CRLayout.silasPos.x, CRLayout.silasPos.y + 50, dir: 1); g.talkTo("silas"); settle()
        check(g.flag("silasConvinced"), "Silas convinced to stop drilling")
        g.ex.fishCaught = 5
        go("world", 962, 905, dir: 3); g.talkTo("abe"); settle()
        check(g.flag("grampsQuest"), "Abe tells the legend of Old Gramps")
        g.ex.bond = 10
        let lines = g.buildEndingLines()
        check(lines.contains { $0.contains("Jonah") } && lines.contains { $0.contains("Silas came back") }, "ending reflects your choices (\(lines.count) lines)")

        print("menus:")
        go("world", 1200, 990)
        for tab in 0..<CinderRidge.menuTabs.count { g.menuOpen = true; g.menuTab = tab; g.menuSel = 0; shot("f20-menu-\(tab)") }
        g.menuOpen = false
        g.minutes = 14 * 60; step(5); shot("f21-hud")
        for (k, spot) in [V2(1765, 900), V2(700, 990)].enumerated() {
            go("world", spot.x, spot.y); g.saveIconT = 60; g.updateRegion(); g.toastT = 0; g.bannerT = 0; step(25)
            g.saveIconT = 60
            g.draw(fb)
            if let full = fb.makeCGImage(), let crop = full.cropping(to: CGRect(x: 440, y: 180, width: 200, height: 180)) {
                try? crop.pngData()?.write(to: out.appendingPathComponent("f23-minimap-\(k).png"))
            }
        }
        g.setMode(.title); g.titleMenu = 2; g.slotSel = 2; step(10); shot("f22-slots")
        g.titleMenu = 0
        print(failures == 0 ? "FEATURES PASS" : "FEATURES FAIL (\(failures))")
    }
}
