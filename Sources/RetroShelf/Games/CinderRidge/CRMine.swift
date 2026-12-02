import Foundation

/// The Old Cinder Mine: a puzzle dungeon with the slingshot, and the Slag Golem at the bottom.
/// Also the slingshot targets out in the world.
extension CRWorldGen {
    static let mineLayout: [String] = [
        "########################################",
        "########################################",
        "##.....~~X~~....########..........#....#",
        "##.....~~~~~....##.....#.g........#....#",
        "##.....~~~~~.s..##.....U..........#..J.#",
        "##.....~~~~~....##.....#..........#....#",
        "##...............O.....#..........4.$..#",
        "##..............##.....#.....m....#....#",
        "##..s...........##..Y..#..........#..H.#",
        "##..............##.....#..........#....#",
        "##...###################........g.#....#",
        "##...###################..........######",
        "##...###################################",
        "###3####################################",
        "##...........#.............#...........#",
        "##....~~~~~~.#.B.........B.#.........k.#",
        "##....~~~~~~.#.............#...........#",
        "##....~~~T~~.#........s....#....s......#",
        "##....~~~~~~.L.............2...........#",
        "##....~~~~~~.#...s.........#...........#",
        "##...........#.............#.......s...#",
        "##...........#...........B.#..g........#",
        "##........s..#.............#...........#",
        "##.S.........#######1###################",
        "##...........#.............#############",
        "##############......P......#############",
        "##############..........s..#############",
        "##############.............#############",
        "##############..C..........#############",
        "##############.............#############",
        "##############.g.........g.#############",
        "##############.............#############",
        "##################..E..#################",
        "########################################",
    ]

    static func mineTile(_ c: Int, _ r: Int) -> V2 { V2(Double(c * 16 + 8), Double(r * 16 + 8)) }

    static func mine() -> CRMap {
        let T = 16
        let grid = mineLayout.map { Array($0) }
        let rows = grid.count, cols = grid[0].count
        let m = CRMap(id: "mine", name: "Old Cinder Mine", w: cols * T, h: rows * T)
        m.dark = true
        m.interior = true
        m.outside = hexC(0x07060A)
        func cell(_ c: Int, _ r: Int) -> Character { (c < 0 || r < 0 || c >= cols || r >= rows) ? "#" : grid[r][c] }
        for y in 0..<m.h {
            for x in 0..<m.w {
                let c = x / T, r = y / T
                let ch = cell(c, r)
                let n = Noise.white(x, y, 21)
                var t: Ter, col: UInt32
                if ch == "#" {
                    t = .caveWall
                    if cell(c, r + 1) != "#" {
                        // Wall face with timber supports
                        let k = Double(y % T) / Double(T)
                        col = lerpC(hexC(0x6A5A4C), hexC(0x3A302A), Int(k * 256))
                        if (y + Int(Noise.value(Double(x) / 5, 0, 3) * 3)) % 5 == 0 { col = shade(col, 0.82) }
                        if c % 4 == 0 && x % T < 4 { col = x % T == 0 ? hexC(0x4A3220) : hexC(0x7A5432) }
                        if y % T < 3 && (c % 4 == 0 || c % 4 == 3) { col = hexC(0x6A4628) }
                    } else {
                        col = lerpC(hexC(0x231D1A), hexC(0x2C2520), Int(Noise.value(Double(x) / 7, Double(y) / 7, 5) * 256))
                    }
                    if n > 0.975 { col = shade(col, 1.25) }
                } else if ch == "~" {
                    t = .void
                    let depth = cell(c, r - 1) == "~" ? 1.0 : Double(y % T) / Double(T)
                    col = lerpC(hexC(0x2A2420), hexC(0x050404), Int(min(1, depth * 1.4) * 256))
                } else {
                    t = .caveFloor
                    col = lerpC(hexC(0x5A4A3C), hexC(0x4A3C30), Int(Noise.value(Double(x) / 9, Double(y) / 9, 6) * 256))
                    if n > 0.95 { col = hexC(0x3A2E24) } else if n < 0.03 { col = hexC(0x7A6A5A) }
                    // Old cart rails along some floors
                    if (r == 6 || r == 18) && (y % T == 5 || y % T == 10) { col = hexC(0x6A6A70) }
                    if (r == 6 || r == 18) && x % 6 < 2 && y % T > 4 && y % T < 11 { col = hexC(0x5A4028) }
                }
                m.ground[y * m.w + x] = col
                m.ter[y * m.w + x] = t.rawValue
            }
        }
        let S = CRSprites.shared
        var n = 0
        var brazier = 0, crystal = 0
        for (r, row) in grid.enumerated() {
            for (c, ch) in row.enumerated() {
                let p = mineTile(c, r)
                n += 1
                switch ch {
                case "1", "2", "3", "4":
                    let o = CRObj("gate.\(ch)", .gateBar, p.x, p.y + 8, solid: (8, 8))
                    o.tag = Int(String(ch))!
                    m.objects.append(o)
                case "L": m.objects.append(CRObj("lockdoor", .lockDoor, p.x, p.y + 8, solid: (8, 8)))
                case "P": m.objects.append(CRObj("plate", .plate, p.x, p.y + 8))
                case "C":
                    let o = CRObj("crate", .crate, p.x, p.y + 8, img: S.crate, solid: (7, 7))
                    o.tag = c * 100 + r
                    m.objects.append(o)
                case "B":
                    let o = CRObj("brazier.\(brazier)", .brazier, p.x, p.y + 8, solid: (6, 5))
                    o.tag = brazier; brazier += 1
                    m.objects.append(o)
                case "X", "Y":
                    let o = CRObj("crystal.\(crystal)", .crystal, p.x, p.y + 8, solid: ch == "Y" ? (5, 5) : nil)
                    o.light = (44, hexC(0xFFC080))
                    crystal += 1
                    m.objects.append(o)
                case "O": m.objects.append(CRObj("blockO.\(n)", .blockO, p.x, p.y + 8, solid: (8, 8)))
                case "U": m.objects.append(CRObj("blockB.\(n)", .blockB, p.x, p.y + 8, solid: (8, 8)))
                case "T":
                    let o = CRObj("target.mine", .target, p.x, p.y + 8)
                    o.light = (36, hexC(0xFFE0C0))
                    o.tag = 3
                    m.objects.append(o)
                case "k": m.objects.append(CRObj("chest.minekey", .chest, p.x, p.y + 8, img: S.chestClosed, solid: (9, 4)))
                case "S": m.objects.append(CRObj("chest.sling", .chest, p.x, p.y + 8, img: S.chestClosed, solid: (9, 4)))
                case "H": m.objects.append(CRObj("chest.mineseed", .chest, p.x, p.y + 8, img: S.chestClosed, solid: (9, 4)))
                case "$": m.objects.append(CRObj("chest.minecash", .chest, p.x, p.y + 8, img: S.chestClosed, solid: (9, 4)))
                case "g":
                    let o = CRObj("minelamp.\(n)", .mineLamp, p.x, p.y)
                    o.light = (52, hexC(0xFFB060))
                    m.objects.append(o)
                case "E":
                    let d = CRObj("door.out", .door, p.x, p.y + 8)
                    d.target = ("world", -1, -1)
                    m.objects.append(d)
                default: break
                }
            }
        }
        m.rebuildBuckets()
        return m
    }

    static func mineSpawns() -> [V2] {
        var out: [V2] = []
        for (r, row) in mineLayout.enumerated() { for (c, ch) in row.enumerated() where ch == "s" { out.append(mineTile(c, r)) } }
        return out
    }
}

extension CinderRidge {
    static let mineEntrance = V2(Double(20 * 16 + 8), Double(31 * 16 + 4))
    static let golemSpawn = CRWorldGen.mineTile(29, 7)
    static let mineDoorX = 1560.0

    // MARK: State helpers

    var crystalFlipped: Bool { flag("mine.crystal") }

    func gateOpen(_ id: Int) -> Bool {
        switch id {
        case 1: return flag("mine.g1")
        case 2: return flag("mine.g2")
        case 3: return flag("mine.g3")
        default: return flag("mine.boss")
        }
    }

    /// Applies puzzle and secret state to objects after a map loads or something changes.
    func refreshExtraObjects() {
        for o in map.objects {
            switch o.kind {
            case .gateBar: o.solid = gateOpen(o.tag) ? nil : (8, 8)
            case .lockDoor: o.solid = flag("mine.L") ? nil : (8, 8)
            case .blockO: o.solid = crystalFlipped ? nil : (8, 8)
            case .blockB: o.solid = crystalFlipped ? (8, 8) : nil
            case .crate:
                if flag("mine.g1"), let plate = map.object("plate") { o.x = plate.x; o.y = plate.y }
            case .boards: o.alive = !flag("mineOpen")
            case .seed where o.id == "seed.niche": o.alive = flag("nicheHit") && !removed.contains(o.id)
            case .drawbridge: o.tag = flag("bridgeDown") ? 1 : 0
            case .locket: o.alive = flag("locketQuest") && !flag("locketFound")
            case .telescope, .smallFire: break
            default: break
            }
        }
        if map.id == "world" && flag("bridgeDown") { layIslandBridge() }
        if map.id == "mine" { map.rebuildBuckets() }
    }

    // MARK: Per-frame features

    func featureTick() {
        lookoutTick()
        weatherTick()
        wildlifeTick()
        routineTick()
        squatchTick()
        if slingCD > 0 { slingCD -= 1 }
        if crystalCD > 0 { crystalCD -= 1 }
        if map.id == "mine" { mineTick() }
        sideQuestTick()
    }

    func onMapLoaded() {
        animals.removeAll()
        squatch = nil
        slides.removeAll()
        pushT = 0
        if map.id == "world" { syncFireObjects() }
    }

    // MARK: Mine puzzles

    func mineTick() {
        // Slide crates
        for i in slides.indices {
            slides[i].obj.x += slides[i].dx; slides[i].obj.y += slides[i].dy
            slides[i].left -= 1
        }
        if slides.contains(where: { $0.left <= 0 }) { slides.removeAll { $0.left <= 0 }; map.rebuildBuckets(); checkPlate() }
        // Pushing: walking into a crate for a moment shoves it one tile.
        let d = dirVec
        let pushing = heldPad.contains(player.dir == 0 ? .down : (player.dir == 1 ? .up : (player.dir == 2 ? .right : .left))) && !player.moving
        if pushing, slides.isEmpty, let crate = map.objects.first(where: { $0.kind == .crate && $0.alive && abs($0.x - (player.x + d.x * 12)) < 9 && abs(($0.y - 7) - (player.y - 3 + d.y * 12)) < 9 }) {
            pushT += 1
            if pushT > 14 {
                pushT = 0
                let nx = crate.x + d.x * 16, ny = crate.y + d.y * 16
                let free = !map.terAt(Int(nx), Int(ny - 8)).solid && map.terAt(Int(nx), Int(ny - 8)) != .void
                    && !map.objects.contains { $0 !== crate && $0.alive && $0.solid != nil && abs($0.x - nx) < 12 && abs($0.y - ny) < 12 }
                if free && !flag("mine.g1") {
                    slides.append((crate, d.x * 2, d.y * 2, 8))
                    sfx(CRSound.push)
                } else { sfx(CRSound.bump) }
            }
        } else { pushT = 0 }
        // Boss trigger
        if !flag("mine.boss") && !bossActive && player.x > 24 * 16 && player.x < 34 * 16 && player.y < 11 * 16 + 4 {
            startGolem()
        }
    }

    func checkPlate() {
        guard let plate = map.object("plate"), !flag("mine.g1") else { return }
        if map.objects.contains(where: { $0.kind == .crate && abs($0.x - plate.x) < 4 && abs($0.y - plate.y) < 4 }) {
            set("mine.g1")
            sfx(CRSound.unlock)
            showToast("Click. Somewhere ahead, a gate grinds open.")
            refreshExtraObjects()
            save()
        }
    }

    func hitCrystal(_ o: CRObj) {
        guard crystalCD == 0 else { return }
        crystalCD = 24
        if crystalFlipped { flags.remove("mine.crystal") } else { set("mine.crystal") }
        sfx(CRSound.crystal)
        burst(o.x, o.y - 10, 12, [crystalFlipped ? hexC(0x60A0FF) : hexC(0xFFA040), hexC(0xFFFFFF)], kind: 5)
        refreshExtraObjects()
    }

    func hitTarget(_ o: CRObj) {
        switch o.id {
        case "target.mine":
            guard !flag("mine.g3") else { return }
            set("mine.g3")
            sfx(CRSound.unlock)
            showToast("Bullseye! A gate rumbles open to the north.")
            refreshExtraObjects(); save()
        case "target.bridge":
            guard !flag("bridgeDown") else { return }
            set("bridgeDown")
            sfx(CRSound.crash)
            shake = 4
            layIslandBridge()
            showToast("Bullseye! The old footbridge to the island crashes down.")
            save()
        case "target.niche":
            guard !flag("nicheHit") else { return }
            set("nicheHit")
            sfx(CRSound.crystal)
            if let seed = map.object("seed.niche") {
                seed.alive = true
                burst(seed.x, seed.y - 40, 20, [hexC(0xC8F0A0), hexC(0xFFFFFF)], kind: 5)
            }
            showToast("Something tumbles down from a crack in the cliff!")
            save()
        default: break
        }
        o.hp = 1
    }

    func startGolem() {
        bossActive = true
        var e = makeEnemy(.golem, CinderRidge.golemSpawn.x, CinderRidge.golemSpawn.y)
        e.timer = 80
        enemies.append(e)
        shake = 6
        sfx(CRSound.bossRoar)
        burst(e.x, e.y - 20, 40, [hexC(0x8A7A6A), hexC(0xF07A2A)], kind: 7)
        say([ln("", "The rubble shifts. A hulking shape of slag and old iron drags itself upright, one furnace-bright eye glaring at you."),
             ln("wren", "Its hide looks like solid iron... but that eye is glowing.")])
        musicKey = ""; updateMusic(force: true)
    }

    func updateGolem(_ e: inout Enemy, toP: V2, dist: Double) {
        e.timer -= 1
        switch e.state {
        case 0:
            let v = toP.norm * 0.5
            if !enemyBlocked(e, e.x + v.x, e.y) { e.x += v.x }
            if !enemyBlocked(e, e.x, e.y + v.y) { e.y += v.y }
            e.face = toP.x >= 0 ? 1 : -1
            if e.timer <= 0 {
                if Double.random(in: 0..<1) < 0.7 { e.state = 1; e.timer = 45 } else { e.state = 3; e.timer = 30 }
            }
        case 1:   // raise fists
            if e.timer <= 0 { e.state = 2; e.timer = 34; shake = 5; sfx(CRSound.crash); e.tx = 0 }
        case 2:   // shockwave
            e.tx += 3.4
            let ring = e.tx
            if abs(dist - ring) < 9 && player.roll == 0 { hurtPlayer(2, from: V2(e.x, e.y)) }
            if e.timer <= 0 { e.state = 0; e.timer = Int.random(in: 90...150) }
        case 3:   // summon embers
            if e.timer == 10 {
                let alive = enemies.filter { !$0.dead && $0.kind != .golem }.count
                if alive < 3 { spawnAmbush([.ashling, .ashling], around: V2(e.x, e.y), radius: 50) }
            }
            if e.timer <= 0 { e.state = 0; e.timer = 120 }
        case 4:   // stunned, core exposed
            if e.timer <= 0 { e.state = 0; e.timer = 80 }
        default: e.state = 0
        }
        if dist < 22 && e.state != 4 { hurtPlayer(2, from: V2(e.x, e.y)) }
    }

    func golemDefeated() {
        bossActive = false
        set("mine.boss")
        enemies.removeAll()
        newEnemies.removeAll()
        refreshExtraObjects()
        musicKey = ""; updateMusic(force: true)
        save()
        say([ln("", "The Slag Golem cracks down the middle and collapses into a heap of cooling iron. The gate to the east groans open."),
             ln("", "Faintly, from beyond it: \"Hello? Is someone there? Please...\"")])
    }

    // MARK: Slingshot

    func fireSlingshot() {
        guard slingCD == 0 else { return }
        slingCD = 18
        let d = dirVec
        projs.append(Proj(x: player.x + d.x * 8, y: player.y - 10 + d.y * 6, vx: d.x * 4.4, vy: d.y * 4.4, life: 60, r: 3, friendly: true))
        sfx(CRSound.sling)
    }

    /// Moves a friendly pebble; returns true if it hit something.
    func updatePebble(_ p: inout Proj) -> Bool {
        // Enemies
        for i in enemies.indices where !enemies[i].dead {
            let e = enemies[i]
            if e.kind == .golem {
                let eyeX = e.x + e.face * 6, eyeY = e.y - 36
                if hypot(p.x - eyeX, p.y - eyeY) < 9 && e.state != 4 {
                    enemies[i].state = 4; enemies[i].timer = 210; enemies[i].hurt = 10
                    sfx(CRSound.crystal); shake = 3
                    burst(eyeX, eyeY, 14, [hexC(0xFFE08A), hexC(0xFFFFFF)], kind: 1)
                    showToast("Direct hit! Its core is exposed. Now the axe!")
                    return true
                }
                if hypot(p.x - e.x, p.y - (e.y - 20)) < 22 { sfx(CRSound.clank); burst(p.x, p.y, 4, [hexC(0xC8C8C8)], kind: 0); return true }
                continue
            }
            let er: Double = e.kind == .warden ? 30 : (e.kind == .boar ? 12 : 9)
            let ey = e.y - (e.kind == .warden ? 30 : (e.kind == .cinderfly ? 22 : 8))
            if hypot(p.x - e.x, p.y - ey) < er + p.r {
                damageEnemy(i, from: V2(p.x - p.vx * 3, p.y - p.vy * 3))
                return true
            }
        }
        // Targets, crystals
        for i in map.objects(inX: Int(p.x) - 20, Int(p.y) - 20, Int(p.x) + 20, Int(p.y) + 40) {
            let o = map.objects[i]
            guard o.alive else { continue }
            if o.kind == .crystal && hypot(o.x - p.x, o.y - 10 - p.y) < 10 { hitCrystal(o); return true }
            if o.kind == .target && hypot(o.x - p.x, o.y - 12 - p.y) < 10 { hitTarget(o); burst(p.x, p.y, 8, [hexC(0xE03A3A), hexC(0xFFFFFF)], kind: 5); return true }
        }
        let ter = map.terAt(Int(p.x), Int(p.y))
        let nearNiche = map.id == "world" && abs(p.x - CRLayout.nicheX) < 24 && !flag("nicheHit")
        if ter == .caveWall || ter == .wall || (ter == .cliff && !nearNiche) {
            burst(p.x, p.y, 3, [hexC(0xA89A8A)], kind: 0)
            sfx(CRSound.bump)
            return true
        }
        return false
    }

    // MARK: Overworld secrets

    func layIslandBridge() {
        let world = getMap("world")
        let r = CRLayout.islandBridge
        for y in Int(r.minY)..<Int(r.maxY) {
            for x in Int(r.minX)..<Int(r.maxX) {
                let i = y * world.w + x
                let tv = Ter(rawValue: world.ter[i]) ?? .void
                guard tv.isWater || tv == .bridge else { continue }
                world.ter[i] = Ter.bridge.rawValue
                let edge = x - Int(r.minX) < 2 || Int(r.maxX) - x <= 2
                world.ground[i] = edge ? hexC(0x5A3C24) : ((y % 4 == 0) ? hexC(0x5A3C24) : ((y / 4) % 2 == 0 ? hexC(0xA87A4A) : hexC(0x96683E)))
            }
        }
    }

    // MARK: Interactions for the new objects

    func extraObjectAction(_ o: CRObj) -> (String, () -> Void)? {
        switch o.kind {
        case .brazier:
            if flag("mine.b\(o.tag)") { return nil }
            return ("Light", { [self] in
                guard has("lantern") && lanternOn else { say([ln("wren", "An old iron brazier, packed with dry tinder. If my lantern were lit, I could light it.")]); return }
                set("mine.b\(o.tag)")
                sfx(CRSound.lanternOn)
                burst(o.x, o.y - 14, 14, [hexC(0xFFD060), hexC(0xF07A2A)], kind: 1)
                let lit = (0..<3).filter { flag("mine.b\($0)") }.count
                if lit == 3 && !flag("mine.g2") {
                    set("mine.g2"); sfx(CRSound.unlock)
                    showToast("All three braziers burn. The east gate rises!")
                    refreshExtraObjects()
                } else { showToast("\(lit) of 3 braziers lit.") }
                save()
            })
        case .lockDoor:
            if flag("mine.L") { return nil }
            return ("Unlock", { [self] in
                guard count("minekey") > 0 else { say([ln("", "A heavy door with a rusted padlock. You'll need a key.")]); return }
                addCount("minekey", -1); set("mine.L")
                sfx(CRSound.unlock)
                refreshExtraObjects(); save()
            })
        case .gateBar:
            if gateOpen(o.tag) { return nil }
            return ("Look", { [self] in say([ln("", ["", "Iron bars. There's a pressure plate in the floor nearby.", "Iron bars. Three cold braziers stand around the room.", "Iron bars. A rusted bullseye hangs over the pit beyond your reach.", "Iron bars, scorched black."][min(4, o.tag)])]) })
        case .crystal:
            return ("Strike", { [self] in hitCrystal(o) })
        case .boards:
            return ("Look", { [self] in say([ln("", "The old mine entrance is boarded up. A few good swings of the axe would pry these loose.")]) })
        case .smallFire:
            if flag("canteenFull") { return ("Douse", { [self] in putOutFire(o, doused: true) }) }
            return nil
        case .telescope:
            return ("Stargaze", { [self] in
                guard isNight else { say([ln("wren", "An old brass telescope. Stars won't be out until well after sunset.")]); return }
                guard ex.weather < 2 else { say([ln("wren", "Too cloudy tonight. Nothing up there but rain.")]); return }
                openStars()
            })
        case .finder:
            return ("Use", { [self] in openFinder() })
        case .locket:
            return ("Pick up", { [self] in
                o.alive = false; set("locketFound")
                sfx(CRSound.pageFound)
                say([ln("", "A silver locket, half-buried in the grass. Inside: a tiny photo of an old woman laughing. This must be Priya's.")])
                save()
            })
        default: return nil
        }
    }

    /// The axe hitting the new kinds of objects. Returns true if it handled the object.
    func swingHitObject(_ o: CRObj) -> Bool {
        switch o.kind {
        case .crystal: hitCrystal(o); return true
        case .boards:
            o.hp += 1
            sfx(CRSound.cut); burst(o.x, o.y - 8, 6, [hexC(0x8A6440), hexC(0xA87A4A)], kind: 0)
            if o.hp >= 3 { o.alive = false; set("mineOpen"); showToast("The boards splinter apart. The old mine is open."); save() }
            return true
        case .smallFire:
            o.hp -= 1
            sfx(CRSound.hit); burst(o.x, o.y - 6, 10, [hexC(0xFFD060), hexC(0xF07A2A), hexC(0x6A6460)], kind: 1)
            if o.hp <= 0 { putOutFire(o, doused: false) }
            return true
        default: return false
        }
    }

    // MARK: Drawing the new objects

    func drawExtraObject(_ cv: CRCanvas, _ o: CRObj, _ sx: Int, _ sy: Int) -> Bool {
        let x = Int(o.x) - sx, y = Int(o.y) - sy
        switch o.kind {
        case .gateBar:
            if gateOpen(o.tag) { cv.fill(x - 8, y - 16, 16, 3, hexC(0x3A3A40)); return true }
            cv.fill(x - 8, y - 22, 16, 22, hexC(0x1A1612))
            for i in 0..<4 { cv.fill(x - 7 + i * 4, y - 22, 2, 22, hexC(0x7A7A84)); cv.fill(x - 7 + i * 4, y - 22, 1, 22, hexC(0xA8A8B0)) }
            cv.fill(x - 8, y - 22, 16, 2, hexC(0x5A5A64)); cv.fill(x - 8, y - 9, 16, 2, hexC(0x5A5A64))
        case .lockDoor:
            if flag("mine.L") { return true }
            cv.fill(x - 8, y - 22, 16, 22, hexC(0x6A4428))
            for i in 0..<4 { cv.fill(x - 8 + i * 4, y - 22, 1, 22, hexC(0x4A2E1C)) }
            cv.fill(x - 3, y - 14, 6, 7, hexC(0x9A9AA0)); cv.fill(x - 2, y - 17, 4, 3, hexC(0x6A6A70)); cv.set(x, y - 11, hexC(0x1A1A1A))
        case .plate:
            let pressed = flag("mine.g1")
            cv.fill(x - 7, y - 15 + (pressed ? 1 : 0), 14, 12, hexC(0x5A5A60)); cv.fill(x - 6, y - 14 + (pressed ? 1 : 0), 12, 2, hexC(0x8A8A90))
            cv.rect(x - 8, y - 16, 16, 14, hexC(0x2A2A2E))
        case .crate:
            guard let img = o.img else { return true }
            cv.shadow(x, y, 8, 2, 60)
            cv.blit(img, x - 8, y - 16)
        case .brazier:
            cv.shadow(x, y, 7, 2, 70)
            cv.fill(x - 6, y - 12, 12, 4, hexC(0x4A4A50)); cv.fill(x - 5, y - 8, 10, 2, hexC(0x3A3A40))
            cv.fill(x - 1, y - 8, 2, 8, hexC(0x3A3A40)); cv.fill(x - 4, y - 1, 8, 1, hexC(0x3A3A40))
            if flag("mine.b\(o.tag)") {
                for i in 0..<5 {
                    let h = 4 + Int((sin(Double(t) * 0.3 + Double(i)) + 1) * 3)
                    for k in 0..<h { cv.set(x - 4 + i * 2, y - 13 - k, k < 2 ? hexC(0xFFF0A0) : (k < h / 2 ? hexC(0xFFC040) : hexC(0xF0602A))) }
                }
                cv.glow(x, y - 16, 22, hexC(0xFF9040), 110)
            } else {
                cv.fill(x - 4, y - 14, 8, 2, hexC(0x8A6A40))
            }
        case .crystal:
            let c = crystalFlipped ? hexC(0x60A0FF) : hexC(0xFFA040)
            cv.glow(x, y - 12, 16, c, 90)
            cv.fill(x - 3, y - 4, 6, 3, hexC(0x4A4A50))
            for k in 0..<12 { let w = k < 6 ? k : 11 - k; cv.fill(x - w / 2 - 1, y - 18 + k, w + 2, 1, k < 5 ? lerpC(c, hexC(0xFFFFFF), 120) : c) }
        case .blockO, .blockB:
            let raised = o.solid != nil
            let c = o.kind == .blockO ? hexC(0xE08A30) : hexC(0x4A80D8)
            if raised {
                cv.fill(x - 8, y - 22, 16, 22, shade(c, 0.7)); cv.fill(x - 8, y - 22, 16, 8, c)
                cv.fill(x - 6, y - 20, 4, 2, lerpC(c, hexC(0xFFFFFF), 120)); cv.rect(x - 8, y - 22, 16, 22, shade(c, 0.45))
            } else {
                cv.fill(x - 8, y - 16, 16, 16, shade(c, 0.35)); cv.rect(x - 8, y - 16, 16, 16, shade(c, 0.6))
            }
        case .target:
            let hit = o.hp > 0 || (o.id == "target.mine" && flag("mine.g3")) || (o.id == "target.bridge" && flag("bridgeDown")) || (o.id == "target.niche" && flag("nicheHit"))
            if o.id != "target.niche" { cv.fill(x - 1, y - 12, 2, 12, hexC(0x5A3C24)) }
            for (r, c) in [(7, hexC(0xF0E8D8)), (5, hexC(0xD03A2A)), (3, hexC(0xF0E8D8)), (1, hexC(0xD03A2A))] { cv.circle(x, y - 14, r, hit ? shade(c, 0.6) : c) }
            if !hit && (t / 30) % 2 == 0 { cv.ring(x, y - 14, 10, hexC(0xFFFFFF), 90) }
        case .boards:
            for i in 0..<4 { cv.fill(x - 16 + (i % 2) * 2, y - 26 + i * 6, 32, 4, i % 2 == 0 ? hexC(0x8A6440) : hexC(0x7A5432)) }
            cv.line(x - 15, y - 26, x + 15, y - 6, hexC(0x5A3C24)); cv.line(x + 15, y - 26, x - 15, y - 6, hexC(0x5A3C24))
            cv.fill(x - 14, y - 4, 4, 4, hexC(0x4A4A50))
        case .mineLamp:
            cv.fill(x - 1, y - 20, 2, 6, hexC(0x3A3A3E))
            cv.fill(x - 3, y - 14, 6, 7, hexC(0x3A3A3E)); cv.fill(x - 2, y - 13, 4, 5, hexC(0xFFD890))
            cv.glow(x, y - 10, 14, hexC(0xFFB060), 90)
        case .telescope:
            cv.line(x - 4, y, x, y - 10, hexC(0x5A4028)); cv.line(x + 4, y, x, y - 10, hexC(0x5A4028))
            cv.line(x - 6, y - 16, x + 8, y - 8, hexC(0xC8A048)); cv.line(x - 6, y - 15, x + 8, y - 7, hexC(0x8A6A28))
            cv.fill(x - 8, y - 18, 3, 4, hexC(0x2A2A2E))
        case .locket:
            if (t / 12) % 3 == 0 { cv.glow(x, y - 4, 8, hexC(0xFFFFFF), 160) }
            cv.set(x, y - 3, hexC(0xE8E8F0))
        case .drawbridge:
            if flag("bridgeDown") { return true }
            // Raised bridge leaning on the island
            cv.fill(x - 8, y - 46, 16, 46, hexC(0x8A6440))
            for k in stride(from: 0, to: 46, by: 4) { cv.fill(x - 8, y - 46 + k, 16, 1, hexC(0x5A3C24)) }
            cv.fill(x - 10, y - 4, 4, 6, hexC(0x5A3C24)); cv.fill(x + 6, y - 4, 4, 6, hexC(0x5A3C24))
        case .smallFire:
            drawSmallFire(cv, o, sx, sy)
        default:
            return false
        }
        return true
    }

    func drawGolem(_ cv: CRCanvas, _ e: Enemy, _ sx: Int, _ sy: Int) {
        let x = Int(e.x) - sx, y = Int(e.y) - sy
        let lift = e.state == 1 ? -3 : 0
        let img = CRExtraArt.golem[(e.t / 16) % 2]
        let flash = e.hurt > 0 && (e.hurt / 2) % 2 == 0
        if e.state == 4 { cv.blitTint(img, x - img.w / 2, y - img.h + lift, hexC(0x202030), 110, flip: e.face < 0) }
        else if flash { cv.blitTint(img, x - img.w / 2, y - img.h + lift, hexC(0xFFFFFF), 200, flip: e.face < 0) }
        else { cv.blit(img, x - img.w / 2, y - img.h + lift, flip: e.face < 0) }
        let eyeX = x + Int(e.face * 6), eyeY = y - 36 + lift
        if e.state != 4 { cv.glow(eyeX, eyeY, 10, hexC(0xFFD060), 200); cv.circle(eyeX, eyeY, 2, hexC(0xFFF0B0)) }
        else {
            cv.glow(x, y - 20, 16, hexC(0xFF6030), 200)
            for i in 0..<3 { let a = Double(t) * 0.1 + Double(i) * 2.1; cv.set(x + Int(cos(a) * 12), y - 46 + Int(sin(a) * 4), hexC(0xFFE080)) }
        }
        if e.state == 2 {
            cv.ring(x, y, Int(e.tx), hexC(0xF0A060), 200)
            cv.ring(x, y, Int(e.tx) + 1, hexC(0xFFE0A0), 120)
        }
    }
}

extension CRExtraArt {
    static let golem: [Img] = (0..<2).map { f in
        var im = Img(48, 50)
        let iron = hexC(0x5A5A62), ironL = hexC(0x7E7E88), ironD = hexC(0x34343A), slag = hexC(0x3A2A24)
        for (x, o) in [(14, f), (28, 1 - f)] { im.fill(x, 38 + o, 8, 11 - o, ironD); im.fill(x - 1, 46, 10, 4, slag) }
        im.ellipse(24, 28, 17, 14) { dx, dy in dy < -0.4 ? ironL : (dx > 0.4 ? ironD : iron) }
        im.ellipse(24, 12, 9, 8) { dx, _ in dx > 0.3 ? ironD : iron }
        im.ellipse(6, Double(30 - f), 6, 9) { dx, _ in dx < 0 ? ironL : iron }
        im.ellipse(42, Double(30 + f), 6, 9) { dx, _ in dx < 0 ? iron : ironD }
        for (x0, y0, x1, y1) in [(14, 22, 20, 34), (30, 20, 34, 30), (22, 36, 26, 40)] { im.line(x0, y0, x1, y1, hexC(0xD0581E)) }
        for x in stride(from: 12, to: 38, by: 5) { im.set(x, 18, ironD); im.set(x + 1, 40, ironD) }
        im.fill(18, 4, 12, 2, slag)
        im.outline(0.45, fixed: hexC(0x0E0C0C))
        return im
    }
}
