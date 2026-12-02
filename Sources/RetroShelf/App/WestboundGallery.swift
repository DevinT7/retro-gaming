import Foundation
import AppKit

// TEMPORARY dev tool: `RetroShelf --wbgallery <outdir> [style 0-3|all]` renders Westbound screens to PNGs.
// Remove before shipping.
enum WestboundGallery {
    static func run(args: [String]) -> Never {
        let out = URL(fileURLWithPath: args.count > 2 ? args[2] : ".")
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let styles: [TextStyle] = args.count > 3 && args[3] != "all" ? [TextStyle(rawValue: Int(args[3]) ?? 0) ?? .clear] : TextStyle.allCases
        if args.count > 3 && args[3] == "test" { inputTest(); exit(0) }
        if args.count > 3 && args[3] == "detect" {
            for path in args.dropFirst(4) { print(URL(fileURLWithPath: path).lastPathComponent, "->", Systems.detect(url: URL(fileURLWithPath: path))?.rawValue ?? "none") }
            exit(0)
        }
        if args.count > 3 && args[3] == "bot" { bot(games: args.count > 4 ? Int(args[4]) ?? 20 : 20); exit(0) }
        for st in styles { render(out, st) }
        print("gallery written to \(out.path)")
        exit(0)
    }

    /// Plays whole games with a simple bot, mixing keyboard and mouse input, and reports outcomes.
    static func bot(games: Int) {
        setvbuf(stdout, nil, _IONBF, 0)
        let G = Westbound.G.self
        var results: [String: Int] = [:]
        var stuck = 0, wins = 0, days = 0, worstMs = 0.0
        let fb = Framebuffer(width: 640, height: 480)
        let savedGraves = UserDefaults.standard.data(forKey: "wb.graves"), savedFame = UserDefaults.standard.data(forKey: "wb.fame")
        for gi in 0..<games {
            let ctx = GameContext(gameID: "bot", synth: ChipSynth(sampleRate: 48000))
            let g = Westbound(ctx: ctx)
            g.textStyle = TextStyle.allCases[gi % 4]
            var plan: [Int: Int] = [:]
            var shopped = Set<Int>(), talked = Set<Int>()
            var frame = 0
            while frame < 200_000 {
                frame += 1; ctx.frame += 1
                var pad = PadInput()
                var ptr = PointerState()
                func press(_ b: Pad) { pad.held.insert(b); pad.pressed.insert(b) }
                let even = frame % 2 == 0
                let useMouse = gi % 2 == 1
                func choose(_ i: Int) {
                    if useMouse, let h = g.hots.first(where: { if case .select(i) = $0.action { return true }; return false }) {
                        if even { ptr.x = Double(h.x * 2 + 6); ptr.y = Double(h.y * 2 + 6); ptr.inside = true; ptr.moved = true; ptr.leftPressed = true }
                    } else { g.sel = i; if even { press(.a) } }
                }
                if !g.msgQueue.isEmpty { if even { if useMouse { ptr.inside = true; ptr.leftPressed = true } else { press(.a) } } }
                else {
                    switch g.mode {
                    case .title: if g.t > 3 { choose(0) }
                    case .profession: if g.t > 3 { choose(gi % 3) }
                    case .names: if g.t > 3 { choose(5) }
                    case .month: if g.t > 3 { choose(1) }
                    case .intro, .arrive, .learn, .fame, .supplies, .map, .journal, .talk, .crossing:
                        if even && g.t > 52 { press(.a) }
                    case .store:
                        if plan.isEmpty { plan = g.storeFirst ? [G.ox: 6, G.food: 750, G.clothes: 10, G.ammo: 200, G.wheel: 1, G.axle: 1, G.tongue: 1, G.meds: 2]
                                                              : [G.food: max(g.inv[G.food], 700), G.ox: max(5, g.inv[G.ox]), G.ammo: 120, G.clothes: 10] }
                        if let row = Westbound.storeItems.firstIndex(where: { (plan[$0.g] ?? 0) > g.inv[$0.g] && g.money >= g.price($0) && g.inv[$0.g] < $0.max }) {
                            g.sel = row; if even { press(.a) }
                        } else { plan = [:]; choose(Westbound.storeItems.count) }
                    case .travel:
                        if g.avgHealth < 40 || (g.inv[G.food] < 120 && g.inv[G.ammo] > 0) || g.atFort { if even { press(.a) } }
                    case .stopMenu:
                        let items = g.stopItems
                        var want = "Continue on the trail"
                        if let a = g.atLandmark, !talked.contains(a), items.contains("Talk to people") { talked.insert(a); want = "Talk to people" }
                        else if g.atFort, let a = g.atLandmark, g.money > 30, !shopped.contains(a) { shopped.insert(a); want = "Buy supplies" }
                        else if g.avgHealth < 55 && g.inv[G.food] > 60 { want = "Stop to rest" }
                        else if g.inv[G.food] < 250 && g.inv[G.ammo] > 0 { want = "Go hunting" }
                        else if Int.random(in: 0..<200) == 0 { want = ["Check supplies", "Look at the map", "Read your journal", "Attempt to trade", "Change pace"].randomElement()! }
                        if g.t > 3 { choose(items.firstIndex(of: want) ?? 0) }
                    case .talkList: if g.t > 3 { choose(g.t < 30 ? 0 : g.talkPeople.count) }
                    case .pace, .rations: if g.t > 3 { choose(0) }
                    case .rest: if even && g.t > 5 { press(.a) }
                    case .trade, .choice, .epitaph: if g.t > 12 { choose(0) }
                    case .river:
                        let items = g.riverItems
                        var i = 0
                        if g.riverDepth > 2.5 {
                            if let f = items.firstIndex(where: { $0.hasPrefix("Take") }), g.money >= Westbound.landmarks[g.atLandmark!].ferry { i = f } else if g.riverDepth > 3.3 { i = 1 }
                        }
                        if g.t > 3 { choose(i) }
                    case .hunt:
                        if let a = g.animals.filter({ !$0.dead }).first {
                            if useMouse { ptr.x = a.x * 2; ptr.y = a.y * 2; ptr.inside = true; ptr.moved = true; if frame % 15 == 0 { ptr.leftPressed = true } }
                            else { let dy = a.y - g.hy; if abs(dy) > 3 { pad.held.insert(dy > 0 ? .down : .up) } else { pad.held.insert(a.x > g.hx ? .right : .left); if frame % 15 == 0 { press(.a) } } }
                        }
                        if g.huntTimer > 1500 { press(.start) }
                    case .raft:
                        var target = g.riverCenter(g.ry)
                        if let o = g.obst.filter({ $0.y < g.ry + 10 && $0.y > g.ry - 70 }).min(by: { abs($0.x - g.rx) < abs($1.x - g.rx) }), abs(o.x - g.rx) < 30 { target = o.x > g.rx ? o.x - 40 : o.x + 40 }
                        if useMouse { ptr.x = target * 2; ptr.y = g.ry * 2; ptr.inside = true; ptr.moved = true }
                        else if target > g.rx + 2 { pad.held.insert(.right) } else if target < g.rx - 2 { pad.held.insert(.left) }
                    case .camp, .gameOver, .victory: break
                    }
                }
                ctx.pointer = ptr
                g.update(pad, PadInput())
                if frame % 7 == 0 || useMouse {
                    let t0 = Date(); g.draw(fb); worstMs = max(worstMs, Date().timeIntervalSince(t0) * 1000)
                }
                if g.mode == .gameOver || g.mode == .victory {
                    results[g.mode == .victory ? "win" : String(g.gameOverText.prefix(24)), default: 0] += 1
                    days += g.day; if g.mode == .victory { wins += 1 }
                    break
                }
            }
            if frame >= 200_000 { stuck += 1; print("STUCK game \(gi) mouse=\(gi % 2 == 1) in \(g.mode) t=\(g.t) msgs=\(g.msgQueue.count) sel=\(g.sel) day=\(g.day) miles=\(g.miles)") } else { print("game \(gi) done day \(g.day) \(g.mode)") }
        }
        UserDefaults.standard.set(savedGraves, forKey: "wb.graves"); UserDefaults.standard.set(savedFame, forKey: "wb.fame")
        print(results, "stuck", stuck, "avg days", days / max(1, games), String(format: "worst draw %.2f ms", worstMs))
    }

    /// Checks that keyboard and mouse input do what the hints say.
    static func inputTest() {
        let ctx = GameContext(gameID: "gallery", synth: ChipSynth(sampleRate: 48000))
        let g = Westbound(ctx: ctx)
        let fb = Framebuffer(width: 640, height: 480)
        func frame(_ pad: PadInput = PadInput(), _ ptr: PointerState = PointerState()) { ctx.pointer = ptr; g.update(pad, PadInput()); g.draw(fb) }
        func key(_ b: Pad) { frame(PadInput(held: b, pressed: b)); frame() }
        func click(_ match: (Westbound.HotAction) -> Bool, right: Bool = false) -> Bool {
            guard let h = g.hots.first(where: { match($0.action) }) else { return false }
            var p = PointerState(); p.x = Double(h.x * 2 + h.w); p.y = Double(h.y * 2 + h.h); p.inside = true; p.moved = true
            if right { p.rightPressed = true } else { p.leftPressed = true }
            frame(PadInput(), p); frame()
            return true
        }
        var fails = 0
        func check(_ ok: Bool, _ what: String) { print((ok ? "PASS " : "FAIL ") + what); if !ok { fails += 1 } }
        g.money = 1000; g.party = [Westbound.Member(name: "Ada", look: Westbound.Look())]
        g.openStore(at: 0); frame()
        g.sel = 1; let food0 = g.inv[Westbound.G.food]
        key(.a); check(g.inv[Westbound.G.food] == food0 + 50, "Enter buys food in the store")
        key(.start); check(g.inv[Westbound.G.food] == food0 + 100, "Return (Start) buys food too")
        key(.left); check(g.inv[Westbound.G.food] == food0 + 50, "Left arrow returns food")
        check(click { if case .right(0) = $0 { return true }; return false }, "found + button for oxen")
        check(g.inv[Westbound.G.ox] == 1, "clicking + buys an ox")
        check(click { if case .left(0) = $0 { return true }; return false } && g.inv[Westbound.G.ox] == 0, "clicking − returns the ox")
        // Hover selects a row.
        if let h = g.hots.first(where: { if case .select(3) = $0.action { return true }; return false }) {
            var p = PointerState(); p.x = Double(h.x * 2 + 4); p.y = Double(h.y * 2 + 4); p.inside = true; p.moved = true
            frame(PadInput(), p); check(g.sel == 3, "hovering a store row selects it")
        }
        key(.b); check(g.sel == Westbound.storeItems.count, "Z jumps to the leave button")
        _ = click(right: true) { _ in true }; check(g.mode == .store, "right-click in store stays in store")
        // Title menu by mouse.
        g.go(.title); frame()
        check(click { if case .select(2) = $0 { return true }; return false } && g.mode == .fame, "clicking Hall of Fame opens it")
        for _ in 0..<10 { frame() }
        frame(PadInput(), { var p = PointerState(); p.inside = true; p.leftPressed = true; p.x = 100; p.y = 100; return p }())
        for _ in 0..<8 { frame() }
        check(g.mode == .title, "clicking anywhere leaves the Hall of Fame")
        let before = g.textStyle; key(.select); check(g.textStyle != before, "Select (Right Shift) changes text style")
        TextStyle.saved = before
        print(fails == 0 ? "INPUT TEST PASS" : "INPUT TEST FAIL (\(fails))")
    }

    static func render(_ out: URL, _ st: TextStyle) {
        let ctx = GameContext(gameID: "gallery", synth: ChipSynth(sampleRate: 48000))
        let g = Westbound(ctx: ctx)
        g.textStyle = st
        let fb = Framebuffer(width: 640, height: 480)
        func snap(_ name: String) {
            ctx.frame += 120
            if g.t < 200 { g.t = 200 }
            g.draw(fb)
            try? fb.makeCGImage()?.pngData()?.write(to: out.appendingPathComponent("\(st.label.lowercased())-\(name).png"))
        }
        g.go(.title); g.sel = 0; snap("title")
        g.learnPage = 2; g.go(.learn); snap("learn")
        g.go(.profession); g.sel = 1; snap("profession")
        g.profession = 1; g.money = 340
        g.party = ["Cora", "Amos", "June", "Otis", "Mae"].enumerated().map { i, n in
            var l = Westbound.randomLook(female: ["Cora", "June", "Mae"].contains(n))
            l.skin = i % 5; l.hair = (i * 2) % 6; l.shirt = i % 6
            return Westbound.Member(name: n, look: l)
        }
        g.party[0].look.hat = 2; g.party[1].look.hat = 1; g.party[1].look.beard = true
        g.go(.names); g.sel = 0; snap("names")
        g.party[1].illness = 0; g.party[1].health = 52; g.party[3].health = 38; g.party[4].alive = false; g.party[4].health = 0
        g.inv = [6, 520, 9, 140, 1, 0, 1, 2]
        g.startMonth = 3; g.day = 31; g.miles = 260; g.pathPos = 3; g.atLandmark = 2; g.temp = 66; g.precip = 0
        for t in ["Left Cedar Landing with 5 travelers, bound for Juniper Valley.", "You ford the river without trouble.",
                  "Amos has a fever. You use a medicine kit.", "Spoke with Silas Reed, ferryman.",
                  "A thief crept into camp during the night and stole 40 lbs of food.", "Arrived at Fort Ashby."] { g.note(t) }
        g.go(.stopMenu); g.sel = 2; snap("stop")
        g.go(.talkList); g.sel = 1; snap("talklist")
        g.talkNPC = 0; g.talkPage = 0; g.go(.talk); snap("talk")
        g.returnMode = .stopMenu; g.go(.supplies); snap("supplies")
        g.go(.map); snap("map")
        g.journalTop = 0; g.go(.journal); snap("journal")
        g.openStore(at: 2); g.sel = 1; snap("store")
        g.go(.arrive); snap("arrive-fort")
        g.say("Amos has a bad cough. You use a medicine kit.", .face(1), log: false); g.go(.stopMenu); snap("dialog"); g.msgQueue = []
        g.atLandmark = 4; g.riverDepth = 3.2; g.go(.river); g.sel = 1; snap("river")
        g.crossKind = 0; g.crossTimer = 140; g.go(.crossing); g.crossTimer = 140; snap("crossing")
        g.atLandmark = 5; g.miles = 690; g.pathPos = 6; g.activeChoice = g.forkChoice(at: 5); g.go(.choice); snap("choice")
        g.pendingEpitaphs = [4]; g.go(.epitaph); g.sel = 3; snap("epitaph"); g.pendingEpitaphs = []
        g.restDays = 3; g.campDay = 1; g.go(.camp); snap("camp")
        // Travel scenes across regions and seasons.
        g.atLandmark = nil
        let scenes: [(String, Int, Int, Int, Int)] = [("prairie", 180, 2, 3, 0), ("basin", 960, 8, 6, 0), ("foothills", 1250, 9, 7, 1),
                                                      ("mountains", 1440, 10, 9, 0), ("snow", 1500, 11, 10, 2), ("valley", 1760, 12, 8, 0)]
        for (name, mi, pos, day, wet) in scenes {
            g.miles = mi; g.prevMiles = mi; g.pathPos = pos; g.day = day * 15; g.precip = wet
            g.temp = name == "snow" ? 20 : 70
            g.go(.travel); g.dayTimer = 20; g.scroll = Double(mi * 3)
            snap("travel-\(name)")
        }
        g.miles = 180; g.pathPos = 2
        g.startHunt(); for _ in 0..<240 { ctx.frame += 1; g.updateHunt(PadInput()) }; snap("hunt")
        g.atLandmark = 4; g.riverDepth = 3.4; g.startRaft(); for _ in 0..<200 { ctx.frame += 1; g.updateRaft(PadInput()) }; snap("raft")
        g.finalScore = 4380; g.survivorPts = 1700; g.goodsPts = 490; g.finalRank = "Trail Guide"; g.fameRank = 2; g.go(.victory); snap("victory")
        g.gameOverText = "Everyone in your party has died."; g.go(.gameOver); snap("gameover")
    }
}
