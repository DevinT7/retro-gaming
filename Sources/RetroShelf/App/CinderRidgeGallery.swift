import Foundation
import AppKit

// Dev tool: `RetroShelf --crgallery <outdir>` renders Cinder Ridge screens to PNGs, times frames,
// and checks that every story location can be reached on foot.
enum CinderRidgeGallery {
    static func run(args: [String]) -> Never {
        setvbuf(stdout, nil, _IONBF, 0)
        let out = URL(fileURLWithPath: args.count > 2 ? args[2] : ".")
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let keys = [CinderRidge.saveKey] + (0..<CinderRidge.slotCount).flatMap { [CinderRidge.slotKey($0), CinderRidge.photoKey($0)] }
        let backup = keys.map { UserDefaults.standard.data(forKey: $0) }
        func finish() -> Never {
            for (k, v) in zip(keys, backup) { if let v { UserDefaults.standard.set(v, forKey: k) } else { UserDefaults.standard.removeObject(forKey: k) } }
            exit(0)
        }
        let ctx = GameContext(gameID: "crtest", synth: ChipSynth(sampleRate: 48000))
        var t0 = Date()
        let g = CinderRidge(ctx: ctx)
        print(String(format: "init %.0f ms", Date().timeIntervalSince(t0) * 1000))
        let fb = Framebuffer(width: 640, height: 360)
        if args.count > 3 && args[3] == "story" { story(g, ctx, fb, out); finish() }
        if args.count > 3 && args[3] == "features" { features(g, ctx, fb, out); finish() }
        if args.count > 3 && args[3] == "menus" { menus(g, ctx, fb, out); finish() }
        if args.count > 3 && args[3] == "roll" {
            let look = CRStory.looks["wren"]!
            let r = CRSprites.shared.rolls("wren", look)
            let walk = CRSprites.shared.person("wren", look)
            let sc = 5
            let sheet = Framebuffer(width: 10 * 22 * sc, height: 4 * 28 * sc)
            sheet.clear(hexC(0x5E8E48))
            for d in 0..<4 {
                let cells: [Img] = [walk[d][0]] + r[d] + [walk[d][1]]
                for (i, im) in cells.enumerated() {
                    for yy in 0..<im.h { for xx in 0..<im.w where im.px[yy * im.w + xx] != 0 {
                        sheet.fill((i * 22 + xx) * sc, (d * 28 + yy + (im.h == 20 ? 6 : 0)) * sc, sc, sc, im.px[yy * im.w + xx])
                    } }
                }
            }
            try? sheet.makeCGImage()?.pngData()?.write(to: out.appendingPathComponent("roll-sheet.png"))
            g.setMode(.play); g.enterMap("world", x: 1200, y: 990, dir: 2)
            step(20)
            for k in 0..<4 {
                g.update(PadInput(held: [.right, .b], pressed: [.b]), PadInput()); ctx.frame += 1
                for _ in 0..<(3 + k * 3) { g.update(PadInput(held: [.right], pressed: []), PadInput()); ctx.frame += 1 }
                g.camX = g.player.x; g.camY = g.player.y
                shot("roll-\(k)")
                for _ in 0..<40 { g.update(PadInput(), PadInput()); ctx.frame += 1 }
            }
            finish()
        }
        if args.count > 3 && args[3] == "music" { renderMusic(out, seconds: Double(args.count > 4 ? args[4] : "30") ?? 30); finish() }
        func shot(_ name: String) {
            g.draw(fb)
            try? fb.makeCGImage()?.pngData()?.write(to: out.appendingPathComponent("\(name).png"))
        }
        func step(_ n: Int, _ held: Pad = []) {
            for _ in 0..<n { g.update(PadInput(held: held, pressed: []), PadInput()); ctx.frame += 1 }
        }
        func press(_ b: Pad) {
            g.update(PadInput(held: b, pressed: b), PadInput()); ctx.frame += 1
            step(2)
        }
        step(80); shot("01-title")
        g.newGame()
        g.setMode(.prologue); g.prologueIdx = 2; step(70); shot("02-prologue")
        g.showCard("DAY ONE", "Tower Nine") {}; step(80); shot("03-card")
        t0 = Date()
        g.setMode(.play); g.enterMap("world", x: CRLayout.start.x, y: CRLayout.start.y, dir: 1)
        print(String(format: "world gen %.0f ms", Date().timeIntervalSince(t0) * 1000))
        step(40); shot("04-trailhead")

        func at(_ name: String, _ x: Double, _ y: Double, minutes: Double = 10 * 60, map: String = "world", frames: Int = 40) {
            g.minutes = minutes
            g.enterMap(map, x: x, y: y, dir: 0)
            g.camX = x; g.camY = y
            g.dialog = nil
            step(frames)
            shot(name)
        }
        at("05-tower", 1200, 960)
        at("06-lake", 760, 1010, minutes: 17.8 * 60)
        at("07-town", 360, 1500)
        at("08-mill", 250, 700)
        at("09-cave-mouth", 430, 430)
        at("10-waterfall", 740, 380)
        at("11-scorch", 1900, 900)
        at("12-ridge", 1390, 260)
        at("13-heartwood", 2060, 290)
        at("14-night", 1200, 960, minutes: 22 * 60)
        g.give("lantern"); g.lanternOn = true
        at("15-night-lantern", 760, 1010, minutes: 22 * 60)
        at("16-tower-room", 112, 120, map: "tower")
        at("17-store", 128, 110, map: "store")
        at("18-cave", 456, 464, map: "cave")
        at("19-cave2", 300, 180, map: "cave")
        g.flags.insert("fire")
        at("20-fire", 1600, 240, minutes: 19 * 60)
        g.flags.remove("fire")

        // Timing in a busy spot
        g.enterMap("world", x: 1200, y: 960, dir: 0)
        g.minutes = 20 * 60
        g.spawnAmbush([.ashling, .ashling, .cinderfly, .boar], around: V2(1200, 960), radius: 80)
        t0 = Date()
        for _ in 0..<120 { g.update(PadInput(), PadInput()); ctx.frame += 1; g.draw(fb) }
        print(String(format: "frame (update+draw) %.2f ms", Date().timeIntervalSince(t0) * 1000 / 120))
        shot("21-combat")
        g.enemies.removeAll()

        // Dialogue and menus
        g.minutes = 10 * 60
        g.enterMap("store", x: 128, y: 100, dir: 1)
        g.day = 2
        step(5)
        g.talkTo("marge")
        step(120)
        shot("22-dialog")
        press(.a); step(140); press(.a); step(140); press(.a); step(140)
        shot("23-dialog-choice")
        g.dialog = nil
        g.enterMap("world", x: 1200, y: 960, dir: 0)
        g.pages = [1, 2, 3]
        for tab in 0..<4 { g.menuOpen = true; g.menuTab = tab; g.menuSel = 1; step(2); shot("24-menu-\(tab)") }
        g.menuOpen = false
        g.pageView = 3; step(2); shot("25-page"); g.pageView = nil
        g.radioCall("test", g.hal1()); step(30); shot("26-radio-ring")
        g.useRadio(); step(200); shot("27-radio-talk")
        g.dialog = nil
        g.bossActive = true
        g.enterMap("world", x: 2000, y: 280, dir: 2)
        g.bossActive = true
        g.startBoss()
        g.minutes = 19 * 60; g.flags.insert("fire")
        step(150); shot("28-boss")
        g.bossActive = false; g.enemies.removeAll(); g.flags.remove("fire")
        g.setMode(.credits); step(300); shot("29-credits")

        let cave = g.getMap("cave")
        var cimg = [UInt32](repeating: 0, count: cave.w * cave.h)
        for i in 0..<cimg.count { cimg[i] = Ter(rawValue: cave.ter[i])!.solid ? hexC(0x202020) : cave.ground[i] | 0xFF00_0000 }
        try? Framebuffer.makeCGImage(pixels: cimg, width: cave.w, height: cave.h)?.pngData()?.write(to: out.appendingPathComponent("90-cave-map.png"))
        // Real input: walk north from the trailhead holding up
        g.setMode(.play); g.dialog = nil; g.fade = nil; g.menuOpen = false; g.pageView = nil; g.bossActive = false; g.enemies.removeAll(); g.toastT = 0
        g.enterMap("world", x: CRLayout.start.x, y: CRLayout.start.y, dir: 1)
        let y0 = g.player.y
        for _ in 0..<300 { g.update(PadInput(held: .up, pressed: []), PadInput()) }
        print(String(format: "walked north %.0f px in 300 frames (from y %.0f to %.0f)", y0 - g.player.y, y0, g.player.y))
        // Music ducks under dialogue and returns afterwards
        g.enterMap("world", x: 1200, y: 960, dir: 0)
        g.dangerT = 0
        for _ in 0..<200 { g.update(PadInput(), PadInput()) }
        let before = g.music.volume
        g.say([g.ln("hal", "Testing, testing.")])
        for _ in 0..<60 { g.update(PadInput(), PadInput()) }
        let during = g.music.volume
        g.dialog = nil
        for _ in 0..<160 { g.update(PadInput(), PadInput()) }
        print(String(format: "music volume: before %.2f, in dialogue %.2f, after %.2f (song %@)", before, during, g.music.volume, g.musicKey))
        g.spawnAmbush([.ashling, .ashling], around: V2(1200, 1060), radius: 30)
        for _ in 0..<90 { g.update(PadInput(), PadInput()) }
        print("music with enemies chasing:", g.musicKey)
        reachability(g)
        print("gallery written to \(out.path)")
        finish()
    }

    /// Plays the whole story by calling the game's own interactions, checking each step lands.
    static func story(_ g: CinderRidge, _ ctx: GameContext, _ fb: Framebuffer, _ out: URL) {
        var frames = 0
        func step(_ n: Int = 1, _ pad: Pad = []) {
            for i in 0..<n {
                _ = i
                let pressed: Pad = (frames % 3 == 0) ? pad : []
                g.update(PadInput(held: pressed, pressed: pressed), PadInput()); ctx.frame += 1; frames += 1
                if frames % 7 == 0 { g.draw(fb) }
            }
        }
        func settle() {
            var n = 0
            while n < 20000 {
                n += 1
                if g.dialog != nil { step(1, .a) }
                else if g.fade != nil || g.mode == .card || g.mode == .prologue { step(1, g.mode == .card || g.mode == .prologue ? .a : []) }
                else { break }
            }
        }
        func answer() { if g.pendingCall != nil { g.useRadio(); settle() } }
        func obj(_ id: String) -> CRObj { g.map.objects.first { $0.id == id }! }
        func use(_ id: String) {
            let o = obj(id)
            guard let a = g.objectAction(o) else { print("  !! no action for \(id)"); return }
            a.1(); settle()
        }
        func go(_ map: String, _ x: Double, _ y: Double) { g.enterMap(map, x: x, y: y, dir: 0); g.onEnterMap(); settle() }
        func killAll() {
            var guardN = 0
            while (!g.enemies.isEmpty || !g.newEnemies.isEmpty) && guardN < 4000 {
                guardN += 1
                for i in g.enemies.indices where !g.enemies[i].dead { g.damageEnemy(i, from: V2(g.player.x, g.player.y), amount: 3) }
                step(1)
                if g.dialog != nil { settle() }
            }
        }
        func report(_ label: String) { print(String(format: "%-28@ day %d  obj: %@", label as NSString, g.day, g.objective().text as NSString)) }

        g.newGame()
        g.setMode(.prologue); g.prologueIdx = 0
        settle()
        report("after prologue")
        go("tower", 112, 120); answer(); report("hal1 answered")
        use("locker"); answer(); report("axe + hal2")
        go("world", CRLayout.campPos.x, CRLayout.campPos.y + 30)
        g.talkTo("cal"); settle(); killAll(); settle(); answer(); report("camp cleared")
        go("tower", 166, 112); use("bed"); settle(); answer(); report("day 2 morning")
        use("floorboard"); answer(); report("page 1")
        go("store", 128, 100); g.talkTo("marge"); settle()
        go("station", 128, 100); g.talkTo("diaz"); settle(); report("met diaz")
        go("world", 330, 1630); g.talkTo("theo"); settle()
        go("world", CRLayout.biscuitPos.x, CRLayout.biscuitPos.y + 10); g.talkTo("biscuit"); settle(); answer()
        go("world", 330, 1640); step(5); settle(); report("biscuit home")
        go("tower", 166, 112); use("bed"); settle(); answer(); report("day 3 morning")
        go("world", CRLayout.millPos.x, CRLayout.millPos.y + 120); step(3); settle(); killAll(); step(3); settle(); report("mill cleared")
        print("  lantern:", g.has("lantern"))
        go("world", 430, CRLayout.cliffY(430) + CRLayout.faceH + 14)
        g.player.dir = 1
        g.travel(through: obj("door.cave"), obj("door.cave").target!); settle()
        print("  in map:", g.map.id)
        use("chest.key"); use("chest.lure"); use("chest.page")
        g.travel(through: obj("door.out"), obj("door.out").target!); settle(); answer(); report("out of cave")
        go("world", 962, 905); g.talkAbe(); settle(); print("  maxHp after lure:", g.maxHp)
        go("world", CRLayout.gatePos.x, CRLayout.cliffY(CRLayout.gatePos.x) + 20); use("gate"); report("gate")
        go("cabin", 112, 100); settle(); report("met elena")
        g.flags.insert("dummy")
        go("world", CRLayout.springPos.x, CRLayout.springPos.y + 60); use("spring"); report("canteen")
        go("tower", 166, 112); use("bed"); settle(); answer(); report("day 4 fire")
        go("world", CRLayout.thicketPos.x - 30, CRLayout.thicketPos.y); use("thicket"); report("thicket")
        go("world", CRLayout.grovePos.x - 60, CRLayout.grovePos.y + 90); step(3); settle()
        print("  boss active:", g.bossActive, "enemies:", g.enemies.count)
        killAll(); settle(); report("warden down")
        go("world", CRLayout.grovePos.x, CRLayout.grovePos.y + 80); use("heartwood"); settle(); report("healed")
        print("  mode:", g.mode, "map:", g.map.id, "epilogue:", g.flag("epilogue"))
        g.talkTo("hal"); settle()
        print("  mode after hal:", g.mode, "postgame:", g.flag("postgame"))
        for _ in 0..<2200 { g.update(PadInput(), PadInput()) }
        print("  final mode:", g.mode, " pages:", g.pages.sorted(), " maxHp:", g.maxHp, " frames:", frames)
    }

    /// Renders every song to a WAV file and reports cost and levels.
    static func renderMusic(_ out: URL, seconds: Double) {
        for key in ["title", "prologue", "day", "town", "night", "home", "cave", "danger", "fire", "boss", "ending"] {
            let m = CRMusic(sampleRate: 48000)
            m.play(key); m.volume = 1
            let frames = Int(48000 * seconds)
            var buf = [Float](repeating: 0, count: frames * 2)
            let t0 = Date()
            buf.withUnsafeMutableBufferPointer { b in
                var i = 0
                while i < frames { let n = min(800, frames - i); m.render(b.baseAddress! + i * 2, n); i += n }
            }
            let ms = Date().timeIntervalSince(t0) * 1000
            var peak: Float = 0, sum: Double = 0
            for v in buf { peak = max(peak, abs(v)); sum += Double(v * v) }
            let rms = (sum / Double(buf.count)).squareRoot()
            print(String(format: "%-9@ %5.1f ms per second of audio   peak %.2f   rms %.3f", key as NSString, ms / seconds, peak, rms))
            var data = Data()
            func u32(_ v: UInt32) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 4)) }
            func u16(_ v: UInt16) { var x = v.littleEndian; data.append(Data(bytes: &x, count: 2)) }
            data.append("RIFF".data(using: .ascii)!); u32(UInt32(36 + buf.count * 2)); data.append("WAVEfmt ".data(using: .ascii)!)
            u32(16); u16(1); u16(2); u32(48000); u32(48000 * 4); u16(4); u16(16)
            data.append("data".data(using: .ascii)!); u32(UInt32(buf.count * 2))
            for v in buf { u16(UInt16(bitPattern: Int16(max(-1, min(1, v)) * 32767))) }
            try? data.write(to: out.appendingPathComponent("music-\(key).wav"))
        }
    }

    /// Flood-fills the overworld on a 4 px grid from the trailhead and reports which story spots are reachable.
    static func reachability(_ g: CinderRidge) {
        func check(_ mapID: String, from start: V2, targets: [(String, V2)], passGate: Bool) {
            let m = g.getMap(mapID)
            let ignore: Set<CRObj.Kind> = passGate ? [.bramble, .gate, .thicket] : [.bramble]
            func blocked(_ x: Double, _ y: Double) -> Bool {
                let cx = x, cy = y - 3, hw = 5.0, hh = 3.0
                if m.blocked(cx, cy, hw, hh, ignoreObjects: true) { return true }
                for i in m.objects(inX: Int(cx - hw), Int(cy - hh), Int(cx + hw), Int(cy + hh), margin: 64) {
                    let o = m.objects[i]
                    guard o.alive, let s = o.solid, !ignore.contains(o.kind) else { continue }
                    if cx + hw > o.x - s.hw && cx - hw < o.x + s.hw && cy + hh > o.y - s.hh * 2 && cy - hh < o.y { return true }
                }
                return false
            }
            let G = 4, gw = m.w / G, gh = m.h / G
            var seen = [Bool](repeating: false, count: gw * gh)
            var q: [Int] = []
            let si = (Int(start.y) / G) * gw + Int(start.x) / G
            seen[si] = true; q.append(si)
            var head = 0
            while head < q.count {
                let i = q[head]; head += 1
                let x = i % gw, y = i / gw
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                    let nx = x + dx, ny = y + dy
                    guard nx > 0, ny > 0, nx < gw - 1, ny < gh - 1 else { continue }
                    let ni = ny * gw + nx
                    if seen[ni] { continue }
                    if blocked(Double(nx * G), Double(ny * G)) { continue }
                    seen[ni] = true; q.append(ni)
                }
            }
            for (name, p) in targets {
                var ok = false
                for dy in -3...3 { for dx in -3...3 {
                    let gx = Int(p.x) / G + dx, gy = Int(p.y) / G + dy
                    if gx >= 0, gy >= 0, gx < gw, gy < gh, seen[gy * gw + gx] { ok = true }
                } }
                print("  \(mapID) \(name): \(ok ? "reachable" : "NOT REACHABLE")")
            }
        }
        let L = CRLayout.self
        print("reachability (gate closed):")
        check("world", from: L.start, targets: [
            ("tower door", V2(L.towerDoor.x, L.towerDoor.y + 10)), ("camp", V2(L.campPos.x, L.campPos.y + 30)),
            ("store door", V2(L.storePos.x - 4, L.storePos.y + 8)), ("station door", V2(L.stationPos.x - 2, L.stationPos.y + 8)),
            ("mill", V2(L.millPos.x, L.millPos.y + 24)), ("cave mouth", V2(430, CRLayout.cliffY(430) + CRLayout.faceH + 6)),
            ("gate (below)", V2(L.gatePos.x, CRLayout.cliffY(L.gatePos.x) + 40)), ("abe", V2(962, 905)), ("theo", V2(330, 1630)),
            ("silas", V2(L.silasPos.x, L.silasPos.y + 40)), ("biscuit", L.biscuitPos), ("hal tower", V2(L.halTowerPos.x, L.halTowerPos.y + 14)),
            ("secret grove edge", V2(L.secretPos.x, L.secretPos.y + 60)), ("cabin (should NOT)", V2(L.cabinPos.x, L.cabinPos.y + 10)),
        ], passGate: false)
        print("reachability (gate and thicket open):")
        check("world", from: L.start, targets: [
            ("cabin door", V2(L.cabinPos.x, L.cabinPos.y + 10)), ("moonspring", V2(L.springPos.x, L.springPos.y + 52)),
            ("thicket west", V2(L.thicketPos.x - 30, L.thicketPos.y)), ("heartwood front", V2(L.grovePos.x, L.grovePos.y + 80)),
            ("secret seed", V2(L.secretPos.x, L.secretPos.y + 4)),
        ], passGate: true)
        print("reachability (new places):")
        g.layIslandBridge()
        do {
            let w = g.getMap("world")
            var col = ""
            for y in stride(from: 690, to: 830, by: 4) { col += "\(y):\(w.terAt(790, y)) " }
            print("  bridge column:", col)
        }
        var newTargets: [(String, V2)] = [
            ("mine door", V2(CinderRidge.mineDoorX, CRLayout.cliffY(CinderRidge.mineDoorX) + CRLayout.faceH + 12)),
            ("island chest (bridge down)", V2(780, 786)), ("island middle", V2(796, 790)), ("island shore (to shoot)", V2(806, 700)),
            ("niche seed", V2(CRLayout.nicheX, CRLayout.cliffY(CRLayout.nicheX) + CRLayout.faceH + 18)),
            ("locket", V2(CinderRidge.locketSpot.x, CinderRidge.locketSpot.y + 8)),
        ]
        for (i, p) in CinderRidge.smokeSpots.enumerated() { newTargets.append(("smoke spot \(i)", p)) }
        check("world", from: L.start, targets: newTargets, passGate: false)
        print("reachability (cave):")
        check("cave", from: V2(456, 464), targets: [
            ("key chest", V2(7 * 16 + 8, 3 * 16 + 8 + 10)), ("lure chest", V2(36 * 16 + 8, 2 * 16 + 8 + 10)),
            ("page chest", V2(38 * 16 + 8, 19 * 16 + 8 + 10)), ("heartseed", V2(37 * 16 + 8, 15 * 16 + 8)),
        ], passGate: true)
    }
}
