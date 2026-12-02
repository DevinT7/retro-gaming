import Foundation

/// Cinder Ridge: an original top-down adventure. You are Wren, the new fire lookout at Tower Nine.
/// Hal, the lookout at Tower Four, keeps you company over the radio while something stirs in the forest.
///
/// Files in this folder:
/// - CinderRidge.swift: state, simulation, combat and input
/// - CRStory.swift: characters, dialogue, quests and story triggers
/// - CRRender.swift: world drawing and lighting
/// - CRUI.swift: HUD, dialogue box, menus, title and cards
/// - CRWorld.swift: maps and world generation
/// - CRArt*.swift: procedural art
/// - CRAudio.swift: music and sound
final class CinderRidge: NativeGame {
    static let W = 640, H = 360

    enum Mode { case title, prologue, card, play, ending, credits }

    struct Player {
        var x = 0.0, y = 0.0, dir = 0, anim = 0.0, moving = false
        var swing = 0, swingID = 0, roll = 0, rollCD = 0, rdx = 0.0, rdy = 0.0
        var inv = 0, kx = 0.0, ky = 0.0
    }

    enum EKind: Int { case ashling, cinderfly, boar, warden, golem }

    struct Enemy {
        var kind: EKind
        var x, y: Double
        var vx = 0.0, vy = 0.0
        var hp: Int
        var hurt = 0, t = 0, state = 0, timer = 0
        var spawn = -1
        var lastHit = -1
        var dead = false
        var face = 1.0
        var tx = 0.0, ty = 0.0
    }

    struct Proj { var x, y, vx, vy: Double; var life: Int; var r: Double; var friendly = false }
    /// kind: 0 pixel, 1 ember glow, 2 leaf, 3 ripple, 4 smoke, 5 sparkle, 6 firefly, 7 ash flake, 8 slash
    struct Part { var x, y, vx, vy: Double; var life: Int; var max: Int; var color: UInt32; var kind: Int; var g = 0.0 }
    struct Drop { var x, y: Double; var t = 0 }
    struct Rain { var x, y: Double; var t: Int; var hit = false }

    struct NPC {
        var id: String
        var x, y: Double
        var dir = 0
        var home: V2
        var wander = 0.0
        var tx = 0.0, ty = 0.0
        var anim = 0.0
        var moving = false
        var pause = 0
        var dog = false
        var follow = false
        var sit = false
    }

    struct Spawn { let x, y: Double; let kind: EKind; let minDay: Int; let night: Bool; var cooldown = 0; var active = false }

    struct Line {
        var who: String
        var text: String
        var choices: [(String, [Line])] = []
        var act: (() -> Void)? = nil
    }

    struct Dialog {
        var lines: [Line]
        var idx = 0
        var shown = 0.0
        var sel = 0
        var radio = false
        var then: (() -> Void)?
        var started = false
    }

    struct Fade { var t = 0; let dur: Int; var action: (() -> Void)?; var acted = false; var color: UInt32 = hexC(0x000000) }

    struct Save: Codable {
        var day = 1
        var minutes = 480.0
        var flags: [String] = []
        var items: [String] = []
        var pages: [Int] = []
        var hp = 6, maxHp = 6
        var map = "world"
        var x = CRLayout.start.x, y = CRLayout.start.y
        var removed: [String] = []
        var berries: [String: Int] = [:]
        var radioSeen: [String] = []
        var playFrames = 0
        var extra: CRExtra?
        var place: String?
        var savedAt: Double?
    }

    // MARK: State

    let ctx: GameContext
    var mode: Mode = .title
    var t = 0
    var modeT = 0
    var maps: [String: CRMap] = [:]
    var map: CRMap!
    var player = Player()
    var enemies: [Enemy] = []
    var newEnemies: [Enemy] = []
    var projs: [Proj] = []
    var parts: [Part] = []
    var drops: [Drop] = []
    var rains: [Rain] = []
    var npcs: [NPC] = []
    var spawns: [String: [Spawn]] = [:]
    var camX = 0.0, camY = 0.0, shake = 0.0
    var dialog: Dialog?
    var fade: Fade?
    var menuOpen = false, menuTab = 0, menuSel = 0
    var banner = "", bannerT = 0, lastRegion = ""
    var toast = "", toastT = 0
    var pendingCall: (id: String, lines: [Line])?
    var callT = 0
    var lanternOn = false
    var hurtFlash = 0
    var returnPoint: V2?
    var checkpoint = (map: "world", x: CRLayout.towerDoor.x, y: CRLayout.towerDoor.y + 20)
    var bossActive = false
    var raining = false
    var cardTitle = "", cardSub = ""
    var cardThen: (() -> Void)?
    var prologueIdx = 0, prologueSel = 0
    var titleSel = 0
    var creditsY = 0.0
    var pageView: Int? = nil
    var prevHeld: Pad = []
    var hasController = false
    var usingPad = false
    var glyphs: [String: String] = [:]
    var stepT = 0
    var wheelFrames: [Img] = []
    var musicKey = ""
    /// The song that should be playing; `tickMusic` crossfades to it.
    var wantMusic = ""
    var musicGain = 0.0
    /// Frames left in "danger" music after enemies stop chasing.
    var dangerT = 0
    var interactHint: (label: String, x: Double, y: Double)?
    var objLast = "", objFlash = 0
    var minimapCache: Img?

    // Newer systems
    var ex = CRExtra()
    var slot = 0
    var activity: Activity?
    var saveIconT = 0, moneyFlash = 0, itemFlash = 0
    var shopSel = 0
    var titleMenu = 0, slotSel = 0, confirmSel = 1
    var animals: [Animal] = []
    var weatherFlash = 0, thunderT = 0
    var fogA = 0.0
    var lastHour = -1
    var fish = FishState()
    var finder = FinderState()
    var stars = StarState()
    var photoT = 0, pendingPhoto: String? = nil, photoFlash = 0
    var pushT = 0, pushDir = -1
    var slides: [(obj: CRObj, dx: Double, dy: Double, left: Int)] = []
    var heldPad: Pad = []
    var slingCD = 0, crystalCD = 0
    var squatch: (x: Double, y: Double, t: Int)?
    var photoThumbs: [String: [UInt16]] = [:]
    var endingCache: [String] = []
    var pendingDefeat: EKind?
    /// Calls waiting behind the one that's ringing. Story calls jump the line.
    var callQueue: [(id: String, lines: [Line])] = []

    // Persistent progress (mirrors Save)
    var day = 1
    var minutes = 480.0
    var flags = Set<String>()
    var items = Set<String>()
    var pages = Set<Int>()
    var hp = 6, maxHp = 6
    var removed = Set<String>()
    var berries: [String: Int] = [:]
    var radioSeen = Set<String>()
    var playFrames = 0

    let titleArt: Img
    let music: CRMusic

    init(ctx: GameContext) {
        self.ctx = ctx
        music = CRMusic(sampleRate: ctx.synth.sampleRate)
        let m = music
        ctx.synth.musicSource = { out, n in m.render(out, n) }
        titleArt = CRRender.titleVista()
        wheelFrames = (0..<8).map { CRArt.waterWheel(angle: Double($0) * .pi / 16) }
        titleSel = CinderRidge.hasSave ? 0 : 1
    }

    // MARK: Persistence

    static let saveKey = "cr.save.v1"
    static var hasSave: Bool { migrateOldSave(); return anySave }

    func save() {
        var s = Save()
        s.day = day; s.minutes = minutes; s.flags = Array(flags); s.items = Array(items); s.pages = Array(pages)
        s.hp = hp; s.maxHp = maxHp; s.map = map?.id ?? "world"; s.x = player.x; s.y = player.y
        s.removed = Array(removed); s.berries = berries; s.radioSeen = Array(radioSeen); s.playFrames = playFrames
        if map?.id != "world", let rp = returnPoint, map?.id != "tower" { s.map = "world"; s.x = rp.x; s.y = rp.y }
        s.extra = ex
        s.place = map?.interior == true ? (map?.name ?? "") : (lastRegion.isEmpty ? "Cinder Ridge" : lastRegion)
        s.savedAt = Date().timeIntervalSince1970
        if let d = try? JSONEncoder().encode(s) { UserDefaults.standard.set(d, forKey: CinderRidge.slotKey(slot)) }
        saveIconT = 90
    }

    func load(slot i: Int) -> Bool {
        CinderRidge.migrateOldSave()
        guard let d = UserDefaults.standard.data(forKey: CinderRidge.slotKey(i)), let s = try? JSONDecoder().decode(Save.self, from: d) else { return false }
        slot = i
        day = s.day; minutes = s.minutes; flags = Set(s.flags); items = Set(s.items); pages = Set(s.pages)
        hp = max(2, s.hp); maxHp = s.maxHp; removed = Set(s.removed); berries = s.berries; radioSeen = Set(s.radioSeen); playFrames = s.playFrames
        ex = s.extra ?? CRExtra()
        loadPhotos()
        pendingCall = nil; callQueue = []; activity = nil; dialog = nil; menuOpen = false
        enterMap(s.map, x: s.x, y: s.y, dir: 0)
        startWeather(fresh: false)
        return true
    }

    func newGame(slot i: Int = 0) {
        slot = i
        day = 1; minutes = 8 * 60 + 10; flags = []; items = []; pages = []; hp = 6; maxHp = 6
        removed = []; berries = [:]; radioSeen = []; playFrames = 0
        ex = CRExtra()
        photoThumbs = [:]
        pendingCall = nil; activity = nil; dialog = nil; menuOpen = false
        items.insert("radio")
        UserDefaults.standard.removeObject(forKey: CinderRidge.slotKey(i))
        UserDefaults.standard.removeObject(forKey: CinderRidge.photoKey(i))
    }

    // MARK: Helpers used by the story

    func flag(_ f: String) -> Bool { flags.contains(f) }
    func set(_ f: String) { flags.insert(f) }
    func has(_ i: String) -> Bool { items.contains(i) }
    func give(_ i: String) { items.insert(i) }
    var isNight: Bool { minutes >= 20.5 * 60 || minutes < 5.5 * 60 }

    func getMap(_ id: String) -> CRMap {
        if let m = maps[id] { return m }
        let m: CRMap
        switch id {
        case "tower": m = CRWorldGen.towerRoom()
        case "store": m = CRWorldGen.storeRoom()
        case "station": m = CRWorldGen.stationRoom()
        case "cabin": m = CRWorldGen.cabinRoom()
        case "cave": m = CRWorldGen.cave()
        case "mine": m = CRWorldGen.mine()
        default: m = CRWorldGen.overworld()
        }
        maps[id] = m
        spawns[id] = makeSpawns(id)
        return m
    }

    func enterMap(_ id: String, x: Double, y: Double, dir: Int) {
        map = getMap(id)
        player.x = x; player.y = y; player.dir = dir
        player.swing = 0; player.roll = 0; player.kx = 0; player.ky = 0
        enemies = []; projs = []; drops = []; rains = []
        parts.removeAll { $0.kind != 8 }
        if var sp = spawns[id] { for i in sp.indices { sp[i].active = false }; spawns[id] = sp }
        refreshObjects()
        refreshNPCs()
        lastRegion = map.interior ? map.name : (map.region(at: x, y) ?? "")
        if map.interior { showBanner(map.name) }
        camX = player.x; camY = player.y
        clampCamera()
        onMapLoaded()
        if !bossActive { checkpointIfSafe() }
        updateMusic(force: true)
    }

    func checkpointIfSafe() {
        guard !bossActive else { return }
        checkpoint = (map.id, player.x, player.y)
    }

    /// Applies saved progress to the current map's objects.
    func refreshObjects() {
        let S = CRSprites.shared
        for o in map.objects {
            if removed.contains(o.id) {
                switch o.kind {
                case .chest: o.img = S.chestOpen; o.tag = 1
                default: o.alive = false
                }
            }
            switch o.kind {
            case .gate:
                if flag("gateOpen") { o.img = S.gateOpen; o.solid = nil }
            case .thicket:
                if flag("thicketGone") { o.alive = false }
            case .heartwood:
                o.img = flag("healed") ? S.heartHealed : S.heartSick
                o.light = flag("healed") ? (120, hexC(0xFFE8A0)) : (110, hexC(0xFF8040))
            case .locker:
                o.img = has("axe") ? S.lockerOpen : S.lockerShut
            case .berry:
                o.img = berries[o.id] == day ? S.berryEmpty : S.berryFull
            case .floorboard:
                o.alive = !pages.contains(1)
            default: break
            }
        }
        refreshExtraObjects()
    }

    func showBanner(_ s: String) { banner = s; bannerT = 200 }
    func showToast(_ s: String) { toast = s; toastT = 150 }

    func sfx(_ s: ChipSynth.SFX) { ctx.sfx(s) }

    // MARK: Spawns

    func makeSpawns(_ id: String) -> [Spawn] {
        var out: [Spawn] = []
        if id == "world" {
            let forest: [(Double, Double)] = [(1500, 1150), (1650, 1450), (1400, 1300), (900, 1250), (1000, 1450), (860, 640), (1050, 560),
                                              (520, 560), (640, 1200), (1500, 650), (1650, 520), (1880, 1500), (2100, 1650), (180, 950), (300, 1180)]
            for (x, y) in forest { out.append(Spawn(x: x, y: y, kind: .ashling, minDay: 2, night: false)) }
            let nightOnly: [(Double, Double)] = [(1050, 1100), (800, 1150), (1350, 760), (950, 700), (1350, 1500), (300, 760)]
            for (x, y) in nightOnly { out.append(Spawn(x: x, y: y, kind: .ashling, minDay: 1, night: true)) }
            let scorch: [(Double, Double, EKind)] = [(1900, 700, .boar), (2150, 900, .boar), (2000, 1100, .boar), (1850, 1000, .cinderfly),
                                                     (2200, 650, .cinderfly), (2050, 820, .ashling), (1700, 1050, .ashling), (2250, 1100, .cinderfly)]
            for (x, y, k) in scorch { out.append(Spawn(x: x, y: y, kind: k, minDay: k == .ashling ? 2 : 3, night: false)) }
            let ridge: [(Double, Double, EKind)] = [(1600, 230, .ashling), (1700, 120, .cinderfly), (1000, 150, .ashling)]
            for (x, y, k) in ridge { out.append(Spawn(x: x, y: y, kind: k, minDay: 3, night: false)) }
        } else if id == "mine" {
            for (i, p) in CRWorldGen.mineSpawns().enumerated() {
                out.append(Spawn(x: p.x, y: p.y, kind: i % 3 == 2 ? .cinderfly : .ashling, minDay: 1, night: false))
            }
        } else if id == "cave" {
            for (i, p) in CRWorldGen.caveSpawns().enumerated() {
                out.append(Spawn(x: p.x, y: p.y, kind: i % 3 == 1 ? .cinderfly : .ashling, minDay: 1, night: false))
            }
        }
        return out
    }

    func makeEnemy(_ k: EKind, _ x: Double, _ y: Double) -> Enemy {
        let hpv: Int
        switch k { case .ashling: hpv = 2; case .cinderfly: hpv = 2; case .boar: hpv = 4; case .warden: hpv = 26; case .golem: hpv = 6 }
        var e = Enemy(kind: k, x: x, y: y, hp: hpv)
        e.timer = Int.random(in: 0..<60)
        e.tx = x; e.ty = y
        return e
    }

    func updateSpawns() {
        guard var sp = spawns[map.id], !sp.isEmpty, !bossActive else { return }
        let peaceful = map.id == "world" && (hypot(player.x - CRLayout.townPos.x, player.y - CRLayout.townPos.y) < 330
            || hypot(player.x - CRLayout.towerPos.x, player.y - CRLayout.towerPos.y) < 230
            || hypot(player.x - CRLayout.start.x, player.y - CRLayout.start.y) < 200)
        let fireNight = flag("fire") && !flag("healed")
        for i in sp.indices {
            if sp[i].cooldown > 0 { sp[i].cooldown -= 1 }
            let d = hypot(sp[i].x - player.x, sp[i].y - player.y)
            if sp[i].active {
                if d > 560 {
                    enemies.removeAll { $0.spawn == i }
                    sp[i].active = false
                }
                continue
            }
            let allowed = (day >= sp[i].minDay || fireNight) && (!sp[i].night || isNight || fireNight) && !flag("healed")
            if allowed && !peaceful && sp[i].cooldown == 0 && d < 300 && d > 170 && map.id != "tower" {
                var e = makeEnemy(sp[i].kind, sp[i].x, sp[i].y)
                if map.blocked(e.x, e.y - 3, 5, 3) { continue }
                e.spawn = i
                enemies.append(e)
                sp[i].active = true
                burst(e.x, e.y - 6, 10, [hexC(0x3A3230), hexC(0xF07A2A)], kind: 7)
            }
        }
        spawns[map.id] = sp
    }

    func spawnAmbush(_ kinds: [EKind], around c: V2, radius: Double = 70) {
        for (i, k) in kinds.enumerated() {
            let a = Double(i) / Double(kinds.count) * 2 * .pi + 0.4
            var x = c.x + cos(a) * radius, y = c.y + sin(a) * radius * 0.7
            if map.blocked(x, y - 3, 5, 3) { x = c.x + cos(a) * radius * 0.5; y = c.y + sin(a) * radius * 0.35 }
            var e = makeEnemy(k, x, y)
            e.state = 1
            e.spawn = -2
            newEnemies.append(e)
            burst(x, y - 6, 14, [hexC(0x3A3230), hexC(0xF07A2A), hexC(0xFFD060)], kind: 1)
        }
        sfx(CRSound.ambush)
    }

    // MARK: Update

    func update(_ p1: PadInput, _ p2: PadInput) {
        t += 1; modeT += 1
        let p = translate(p1)
        defer { tickMusic() }
        switch mode {
        case .title: updateTitle(p)
        case .prologue: updatePrologue(p)
        case .card: updateCard(p)
        case .ending: updateEnding(p)
        case .credits: updateCredits(p)
        case .play: updatePlay(p)
        }
    }

    func setMode(_ m: Mode) { mode = m; modeT = 0 }

    func updatePlay(_ p: PadInput) {
        playFrames += 1
        if photoFlash > 0 { photoFlash -= 1 }
        heldPad = p.held
        if let f = fade {
            var f2 = f
            f2.t += 1
            if f2.t >= f2.dur / 2 && !f2.acted { f2.acted = true; fade = f2; f2.action?(); if fade == nil { return }; f2 = fade ?? f2 }
            if f2.t >= f2.dur { fade = nil } else { fade = f2 }
            updateWorldAmbient()
            return
        }
        if pageView != nil {
            if p.p(.a) || p.p(.b) || p.startPressed { pageView = nil; sfx(CRSound.page) }
            return
        }
        if dialog != nil {
            updateDialog(p)
            updateNPCs(frozen: true)
            updateWorldAmbient()
            return
        }
        if activity != nil {
            updateActivity(p)
            updateWorldAmbient()
            if saveIconT > 0 { saveIconT -= 1 }
            return
        }
        if menuOpen { updateMenu(p); return }

        if p.startPressed { menuOpen = true; menuSel = 0; sfx(CRSound.menuOpen); return }
        if p.p(.select) { menuOpen = true; menuTab = 0; sfx(CRSound.menuOpen); return }
        if p.p(.y) { useRadio(); return }
        if p.p(.x) { useItem() }
        if p.p(.l) { cycleItem() }

        updatePlayer(p)
        updateNPCs(frozen: false)
        updateEnemies()
        updateProjectiles()
        if let k = pendingDefeat { pendingDefeat = nil; if k == .warden { wardenDefeated() } else { golemDefeated() } }
        updateDrops()
        updateRainOfEmbers()
        updateSpawns()
        checkTouchPickups()
        featureTick()
        storyTick()
        if t % 20 == 0 { updateRegion() }
        updateWorldAmbient()
        if pendingCall != nil { callT += 1; if callT % 70 == 1 { sfx(CRSound.radioRing) } }
        if dangerT > 0 { dangerT -= 1 }
        if t % 15 == 0 { updateMusic(force: false) }
        if toastT > 0 { toastT -= 1 }
        if bannerT > 0 { bannerT -= 1 }
        if hurtFlash > 0 { hurtFlash -= 1 }
        if saveIconT > 0 { saveIconT -= 1 }
    }

    /// Particles, time and camera keep running under dialogue and fades.
    func updateWorldAmbient() {
        if mode == .play && dialog == nil && fade == nil && !menuOpen {
            let stopAt = 23.5 * 60
            if minutes < stopAt { minutes += 0.012 }
        }
        spawnAmbientParticles()
        for i in parts.indices {
            parts[i].x += parts[i].vx; parts[i].y += parts[i].vy
            parts[i].vy += parts[i].g
            parts[i].life -= 1
            switch parts[i].kind {
            case 2: parts[i].vx = sin(Double(parts[i].life) * 0.05 + parts[i].x * 0.01) * 0.5
            case 6: parts[i].vx += Double.random(in: -0.05...0.05); parts[i].vy += Double.random(in: -0.05...0.05)
                parts[i].vx = parts[i].vx.clamped(-0.5, 0.5); parts[i].vy = parts[i].vy.clamped(-0.4, 0.4)
            case 4: parts[i].vx *= 0.98; parts[i].vy *= 0.99
            default: parts[i].vx *= 0.97; if parts[i].g == 0 { parts[i].vy *= 0.97 }
            }
        }
        parts.removeAll { $0.life <= 0 }
        if parts.count > 900 { parts.removeFirst(parts.count - 900) }
        updateCamera()
    }

    // MARK: Player

    var dirVec: V2 {
        switch player.dir { case 0: return V2(0, 1); case 1: return V2(0, -1); case 2: return V2(1, 0); default: return V2(-1, 0) }
    }

    func playerBlocked(_ x: Double, _ y: Double) -> Bool {
        if map.blocked(x, y - 3, 5, 3) { return true }
        for n in npcs where !n.dog && !n.follow {
            if abs(n.x - x) < 9 && abs(n.y - y) < 6 { return true }
        }
        for e in enemies where (e.kind == .warden || e.kind == .golem) && !e.dead {
            if abs(e.x - x) < (e.kind == .golem ? 18 : 24) && abs(e.y - y) < 10 { return true }
        }
        return false
    }

    func move(_ dx: Double, _ dy: Double) -> Bool {
        var movedAny = false
        if dx != 0 {
            let nx = player.x + dx
            if !playerBlocked(nx, player.y) { player.x = nx; movedAny = true }
            else if dy == 0 {
                for nudge in [1.0, -1.0, 2.0, -2.0] where !playerBlocked(nx, player.y + nudge) && !playerBlocked(player.x, player.y + nudge) {
                    player.y += nudge * 0.5; movedAny = true; break
                }
            }
        }
        if dy != 0 {
            let ny = player.y + dy
            if !playerBlocked(player.x, ny) { player.y = ny; movedAny = true }
            else if dx == 0 {
                for nudge in [1.0, -1.0, 2.0, -2.0] where !playerBlocked(player.x + nudge, ny) && !playerBlocked(player.x + nudge, player.y) {
                    player.x += nudge * 0.5; movedAny = true; break
                }
            }
        }
        player.x = player.x.clamped(6, Double(map.w - 6)); player.y = player.y.clamped(10, Double(map.h - 2))
        return movedAny
    }

    func updatePlayer(_ p: PadInput) {
        if player.inv > 0 { player.inv -= 1 }
        if player.rollCD > 0 { player.rollCD -= 1 }
        // Knockback
        if abs(player.kx) + abs(player.ky) > 0.1 {
            _ = move(player.kx, player.ky)
            player.kx *= 0.8; player.ky *= 0.8
        }
        let ter = map.terAt(Int(player.x), Int(player.y))
        if player.roll > 0 {
            player.roll -= 1
            let k = CinderRidge.rollFrames - player.roll
            let speed = k <= 1 ? 1.2 : (player.roll < 2 ? 0.8 : (flag("upBoots") ? 3.0 : 2.6))
            _ = move(player.rdx * speed, player.rdy * speed)
            if k == 2 || player.roll == 1 { dust(2) }
            else if t % 4 == 0 { dust(0) }
            return
        }
        var dx = Double(p.dx), dy = Double(p.dy)
        if dx != 0 && dy != 0 { dx *= 0.7071; dy *= 0.7071 }
        let interacting = p.p(.a)
        if interacting && player.swing == 0 {
            if !tryInteract() {
                if has("axe") { startSwing() }
            }
        }
        if p.p(.b) && player.rollCD == 0 && player.swing == 0 && (dx != 0 || dy != 0) {
            player.roll = CinderRidge.rollFrames; player.rollCD = 28; player.rdx = dx; player.rdy = dy
            if abs(dx) > abs(dy) + 0.01 { player.dir = dx > 0 ? 2 : 3 } else if dy != 0 { player.dir = dy > 0 ? 0 : 1 }
            player.inv = max(player.inv, 14)
            sfx(CRSound.roll)
            return
        }
        var speed = flag("upBoots") ? 1.45 : 1.3
        if ter == .shallow { speed = 0.8 }
        if player.swing > 0 { speed = 0.25 }
        if dx != 0 || dy != 0 {
            if player.swing == 0 {
                if abs(dx) > abs(dy) + 0.01 { player.dir = dx > 0 ? 2 : 3 }
                else if dy != 0 { player.dir = dy > 0 ? 0 : 1 }
                else if dx != 0 { player.dir = dx > 0 ? 2 : 3 }
            }
            let moved = move(dx * speed, dy * speed)
            player.moving = moved
            if moved {
                player.anim += 0.14 * speed / 1.3
                stepT += 1
                if stepT % 18 == 0 {
                    if ter.isWater { sfx(CRSound.splash); parts.append(Part(x: player.x, y: player.y, vx: 0, vy: 0, life: 30, max: 30, color: hexC(0xD8F0F8), kind: 3)) }
                    else if map.interior && !map.dark { sfx(CRSound.stepWood) }
                }
                if ter == .shallow && t % 12 == 0 { parts.append(Part(x: player.x, y: player.y, vx: 0, vy: 0, life: 26, max: 26, color: hexC(0xD8F0F8), kind: 3)) }
            }
        } else {
            player.moving = false
            player.anim = 0
        }
        if player.swing > 0 { updateSwing() }
        checkDoors()
    }

    static let rollFrames = 18

    /// Kicks up dust (or spray, in water) at the player's feet. big: 0 a wisp, 2 a full puff.
    func dust(_ big: Int) {
        let ter = map.terAt(Int(player.x), Int(player.y))
        let base: UInt32 = ter.isWater ? hexC(0xE0F4FA) : (ter == .ash ? hexC(0x8A847C) : (map.interior ? hexC(0xC8B090) : hexC(0xC8B08A)))
        let n = big == 0 ? 1 : 5
        for _ in 0..<n {
            parts.append(Part(x: player.x + Double.random(in: -5...5), y: player.y - Double.random(in: 0...3),
                              vx: -player.rdx * Double.random(in: 0.2...0.6) + Double.random(in: -0.3...0.3), vy: -Double.random(in: 0.05...0.3),
                              life: big == 0 ? 22 : 34, max: big == 0 ? 22 : 34, color: base, kind: 4))
        }
    }

    func startSwing() {
        player.swing = 18
        player.swingID += 1
        sfx(CRSound.swing)
    }

    func updateSwing() {
        player.swing -= 1
        let f = 18 - player.swing
        guard f >= 3 && f <= 10 else { return }
        let d = dirVec
        let hx = player.x + d.x * 15, hy = player.y - 7 + d.y * 13
        let r = 14.0
        // Enemies
        for i in enemies.indices where !enemies[i].dead && enemies[i].lastHit != player.swingID {
            let er = enemies[i].kind == .warden ? 30.0 : (enemies[i].kind == .boar ? 12.0 : 8.0)
            let ey = enemies[i].y - (enemies[i].kind == .warden ? 30 : 7)
            if hypot(enemies[i].x - hx, ey - hy) < r + er {
                enemies[i].lastHit = player.swingID
                damageEnemy(i, from: V2(player.x, player.y))
            }
        }
        swingAtAnimals(hx, hy)
        // Plants and brambles
        for i in map.objects(inX: Int(hx - 30), Int(hy - 30), Int(hx + 30), Int(hy + 40), margin: 0) {
            let o = map.objects[i]
            guard o.alive else { continue }
            let oy = o.y - 6
            guard hypot(o.x - hx, oy - hy) < r + 10 else { continue }
            switch o.kind {
            case .bramble:
                o.alive = false
                removed.insert(o.id)
                burst(o.x, o.y - 8, 18, [hexC(0x3E4A26), hexC(0x5A6A32), hexC(0x8A9A50)], kind: 2)
                sfx(CRSound.cut)
                if Double.random(in: 0..<1) < 0.3 && hp < maxHp { drops.append(Drop(x: o.x, y: o.y)) }
            case .tuft:
                o.alive = false
                burst(o.x, o.y - 4, 8, [hexC(0x4E8A3C), hexC(0x7AB850)], kind: 2)
                sfx(CRSound.grass)
                if Double.random(in: 0..<1) < 0.08 && hp < maxHp { drops.append(Drop(x: o.x, y: o.y)) }
            case .crystal, .boards, .smallFire:
                _ = swingHitObject(o)
            case .thicket:
                if t % 30 == 0 || !flag("thicketHint") {
                    set("thicketHint")
                    showToast("The thicket is smoldering. The axe just throws sparks.")
                    burst(o.x, o.y - 14, 10, [hexC(0xFFD060), hexC(0xF07A2A)], kind: 1)
                }
            default: break
            }
        }
    }

    func damageEnemy(_ i: Int, from: V2, amount: Int = 1) {
        var e = enemies[i]
        var dmg = amount * (flag("upAxe") ? 2 : 1)
        if e.kind == .warden {
            if e.state == 4 { dmg *= 2 }   // stunned
        }
        if e.kind == .golem && e.state != 4 {
            sfx(CRSound.clank)
            burst(e.x, e.y - 20, 6, [hexC(0xC8C8C8), hexC(0xFFE080)], kind: 0)
            if !flag("golemHint") { set("golemHint"); showToast("Clang! Its armor is too thick. Hit the glowing eye with the slingshot!") }
            return
        }
        e.hp -= dmg
        e.hurt = 12
        let away = V2(e.x - from.x, e.y - from.y).norm
        if e.kind != .warden { e.vx = away.x * 3.2; e.vy = away.y * 3.2 }
        sfx(CRSound.hit)
        shake = max(shake, e.kind == .warden ? 3 : 1.5)
        burst(e.x, e.y - 8, 8, [hexC(0xFFD060), hexC(0xF07A2A), hexC(0x3A3230)], kind: 1)
        if e.hp <= 0 {
            e.dead = true
            sfx(e.kind == .warden ? CRSound.bossDie : CRSound.enemyDie)
            burst(e.x, e.y - 8, e.kind == .warden ? 80 : 22, [hexC(0x3A3230), hexC(0x5A504A), hexC(0xF07A2A), hexC(0xFFD060)], kind: 7)
            if e.kind != .warden && hp < maxHp && Double.random(in: 0..<1) < 0.3 { drops.append(Drop(x: e.x, y: e.y)) }
            if e.spawn >= 0, var sp = spawns[map.id], e.spawn < sp.count {
                sp[e.spawn].cooldown = 60 * 50
                sp[e.spawn].active = false
                spawns[map.id] = sp
            }
            if e.kind == .warden || e.kind == .golem { pendingDefeat = e.kind }
        }
        enemies[i] = e
    }

    func hurtPlayer(_ amount: Int, from: V2) {
        guard player.inv == 0, player.roll == 0, dialog == nil else { return }
        hp -= amount
        player.inv = 70
        let away = V2(player.x - from.x, player.y - from.y).norm
        player.kx = away.x * 3.5; player.ky = away.y * 3.5
        hurtFlash = 14
        shake = max(shake, 3)
        sfx(CRSound.hurt)
        if hp <= 0 { playerDown() }
    }

    func playerDown() {
        if count("firstaid") > 0 {
            addCount("firstaid", -1)
            hp = maxHp / 2 + 1
            player.inv = 120
            sfx(CRSound.heal)
            showToast("Your first-aid kit patches you up! (\(count("firstaid")) left)")
            return
        }
        hp = 0
        sfx(CRSound.down)
        fade = Fade(dur: 120, action: { [self] in
            hp = maxHp
            let wasBoss = bossActive
            bossActive = false
            if wasBoss && map.id == "mine" {
                enemies.removeAll()
                enterMap("mine", x: CinderRidge.mineEntrance.x, y: CinderRidge.mineEntrance.y - 6, dir: 1)
                showToast("You come to at the mine entrance. The golem waits below.")
            } else if wasBoss {
                enterMap("world", x: CRLayout.thicketPos.x - 40, y: CRLayout.thicketPos.y + 10, dir: 2)
                showToast("You come to at the edge of the grove. Try again.")
            } else {
                enterMap(checkpoint.map, x: checkpoint.x, y: checkpoint.y, dir: 0)
                showToast("You stagger back to safety, bruised but breathing.")
            }
        }, color: hexC(0x1A0808))
    }

    // MARK: Doors and maps

    func checkDoors() {
        for i in map.objects(inX: Int(player.x) - 20, Int(player.y) - 20, Int(player.x) + 20, Int(player.y) + 20) {
            let o = map.objects[i]
            guard o.kind == .door, o.alive else { continue }
            guard abs(o.x - player.x) < 11, abs(o.y - player.y) < 9 else { continue }
            let exiting = o.target?.x == -1
            let wantDir = exiting ? 0 : 1
            guard player.dir == wantDir, player.moving || exiting else { continue }
            if o.text == "locked" {
                if t % 40 == 0 { showToast("Locked. Nobody's home.") }
                continue
            }
            guard let tg = o.target else { continue }
            if let reason = doorClosedReason(tg.map) ?? (tg.map == "mine" && !flag("mineOpen") ? "The old mine is boarded up. A few axe swings would pry the boards loose." : nil) {
                if t % 50 == 0 || !flag("doorHint.\(tg.map)") { set("doorHint.\(tg.map)"); showToast(reason) }
                continue
            }
            if (tg.map == "cave" || tg.map == "mine") && !has("lantern") {
                if !flag("caveDarkHint") || t % 90 == 0 {
                    set("caveDarkHint")
                    player.y += 6
                    say([Line(who: "wren", text: "It's pitch black in there. I'm not going in without a light.")])
                }
                continue
            }
            travel(through: o, tg)
            return
        }
    }

    func travel(through o: CRObj, _ tg: (map: String, x: Double, y: Double)) {
        sfx(CRSound.door)
        let fromWorld = map.id == "world"
        let rp = V2(o.x, o.y + 16)
        fade = Fade(dur: 36, action: { [self] in
            if fromWorld { returnPoint = rp }
            if tg.x < 0 {
                let back = returnPoint ?? V2(CRLayout.towerDoor.x, CRLayout.towerDoor.y + 20)
                enterMap(tg.map, x: back.x, y: back.y, dir: 0)
            } else {
                enterMap(tg.map, x: tg.x, y: tg.y, dir: 1)
            }
            onEnterMap()
        })
    }

    // MARK: Interaction

    /// Finds what's in front of the player to interact with.
    func interactTarget() -> (label: String, x: Double, y: Double, run: () -> Void)? {
        let d = dirVec
        let fx = player.x + d.x * 12, fy = player.y - 4 + d.y * 12
        var best: (Double, String, Double, Double, () -> Void)?
        func consider(_ dist: Double, _ label: String, _ x: Double, _ y: Double, _ run: @escaping () -> Void) {
            if best == nil || dist < best!.0 { best = (dist, label, x, y, run) }
        }
        for n in npcs {
            let dist = hypot(n.x - fx, n.y - 6 - fy)
            if dist < 20 {
                let id = n.id
                consider(dist, n.dog ? "Pet" : "Talk", n.x, n.y - 30, { [self] in talkTo(id) })
            }
        }
        for i in map.objects(inX: Int(fx) - 40, Int(fy) - 40, Int(fx) + 40, Int(fy) + 60, margin: 40) {
            let o = map.objects[i]
            guard o.alive else { continue }
            var anchorY = o.y - 6
            var reach = 18.0
            switch o.kind {
            case .building, .tower: continue
            case .radio, .bed, .locker, .finder, .shelf, .desk, .stove: anchorY = o.y - 4; reach = 22
            case .heartwood: anchorY = o.y - 4; reach = 44
            case .gate: anchorY = o.y; reach = 30
            case .thicket: reach = 28
            case .spring: anchorY = o.y - 2; reach = 34
            case .floorboard: anchorY = o.y; reach = 16
            default: break
            }
            let dist = hypot(o.x - fx, anchorY - fy)
            guard dist < reach else { continue }
            if let action = objectAction(o) {
                consider(dist, action.0, o.x, o.y - Double(o.img?.h ?? 16) - 6, action.1)
            }
        }
        if best == nil, activity == nil, let spot = fishingSpotAhead() {
            let water = spot.1
            consider(99, "Fish", spot.0.x, spot.0.y - 20, { [self] in startFishing(water) })
        }
        guard let b = best else { return nil }
        return (b.1, b.2, b.3, b.4)
    }

    func tryInteract() -> Bool {
        guard let target = interactTarget() else { return false }
        target.run()
        return true
    }

    // MARK: NPCs

    func updateNPCs(frozen: Bool) {
        for i in npcs.indices {
            var n = npcs[i]
            if n.follow {
                let d = hypot(player.x - n.x, player.y - n.y)
                if d > 26 && !frozen {
                    let v = V2(player.x - n.x, player.y - n.y).norm
                    let sp = d > 80 ? 2.4 : 1.4
                    n.x += v.x * sp; n.y += v.y * sp
                    n.dir = v.x >= 0 ? 2 : 3
                    n.moving = true; n.anim += 0.2
                    if d > 300 { n.x = player.x - 10; n.y = player.y }
                } else { n.moving = false }
            } else if n.wander > 0 && !frozen && !n.sit {
                if n.pause > 0 { n.pause -= 1; n.moving = false }
                else {
                    let v = V2(n.tx - n.x, n.ty - n.y)
                    if v.len < 1.5 {
                        n.pause = Int.random(in: 60...220)
                        let a = Double.random(in: 0..<(2 * .pi)), r = Double.random(in: 0...n.wander)
                        n.tx = n.home.x + cos(a) * r; n.ty = n.home.y + sin(a) * r * 0.6
                    } else {
                        let s = v.norm * 0.5
                        let nx = n.x + s.x, ny = n.y + s.y
                        if map.blocked(nx, ny - 3, 5, 3) || hypot(nx - player.x, ny - player.y) < 14 { n.pause = 40; n.tx = n.x; n.ty = n.y }
                        else { n.x = nx; n.y = ny; n.moving = true; n.anim += 0.08 }
                        if abs(s.x) > abs(s.y) { n.dir = s.x > 0 ? 2 : 3 } else { n.dir = s.y > 0 ? 0 : 1 }
                    }
                }
            } else { n.moving = false }
            npcs[i] = n
        }
    }

    func faceNPC(_ id: String) {
        guard let i = npcs.firstIndex(where: { $0.id == id }) else { return }
        let dx = player.x - npcs[i].x, dy = player.y - npcs[i].y
        if npcs[i].sit { return }
        if abs(dx) > abs(dy) { npcs[i].dir = dx > 0 ? 2 : 3 } else { npcs[i].dir = dy > 0 ? 0 : 1 }
        npcs[i].pause = 120
        npcs[i].moving = false
    }

    // MARK: Enemies

    func enemyBlocked(_ e: Enemy, _ x: Double, _ y: Double) -> Bool {
        if e.kind == .cinderfly { return map.terAt(Int(x), Int(y)) == .void || map.terAt(Int(x), Int(y)) == .caveWall || map.terAt(Int(x), Int(y)) == .wall }
        if e.kind == .warden { return map.blocked(x, y - 6, 22, 6, ignoreObjects: true) || map.terAt(Int(x), Int(y)) == .thorn }
        if e.kind == .golem { return map.blocked(x, y - 6, 16, 6) }
        return map.blocked(x, y - 3, 6, 3)
    }

    func updateEnemies() {
        let pv = V2(player.x, player.y)
        for i in enemies.indices {
            var e = enemies[i]
            if e.dead { continue }
            e.t += 1
            if e.hurt > 0 { e.hurt -= 1 }
            // Knockback velocity
            if abs(e.vx) + abs(e.vy) > 0.05 && e.kind != .warden {
                let nx = e.x + e.vx, ny = e.y + e.vy
                if !enemyBlocked(e, nx, e.y) { e.x = nx }
                if !enemyBlocked(e, e.x, ny) { e.y = ny }
                e.vx *= 0.82; e.vy *= 0.82
            }
            let toP = V2(player.x - e.x, player.y - e.y)
            let dist = toP.len
            let chasing = (e.kind == .ashling && e.state == 1) || (e.kind == .boar && e.state > 0) || e.kind == .cinderfly
            if chasing && dist < 210 { dangerT = 200 }
            switch e.kind {
            case .ashling:
                e.timer -= 1
                if dist < 170 { e.state = 1 }
                if e.timer <= 0 {
                    if e.state == 1 {
                        let dir = (toP.norm + V2(Double.random(in: -0.3...0.3), Double.random(in: -0.3...0.3))).norm
                        e.vx = dir.x * 2.1; e.vy = dir.y * 2.1
                        e.timer = Int.random(in: 34...52)
                    } else {
                        let a = Double.random(in: 0..<(2 * .pi))
                        e.vx = cos(a) * 1.1; e.vy = sin(a) * 1.1
                        e.timer = Int.random(in: 60...120)
                    }
                    e.face = e.vx >= 0 ? 1 : -1
                }
                if dist < 11 { hurtPlayer(1, from: V2(e.x, e.y)) }
                if t % 9 == 0 { parts.append(Part(x: e.x + Double.random(in: -4...4), y: e.y - 12, vx: 0, vy: -0.4, life: 26, max: 26, color: hexC(0xF07A2A), kind: 1)) }
            case .cinderfly:
                e.timer -= 1
                let want = dist > 1 ? (pv - toP.norm * 95) : pv
                let orbit = V2(-toP.y, toP.x).norm * 0.6
                var mv = (want - V2(e.x, e.y)).norm * 0.7 + orbit
                if dist > 240 { mv = V2(sin(Double(e.t) * 0.02), cos(Double(e.t) * 0.03)) * 0.5 }
                let nx = e.x + mv.x, ny = e.y + mv.y
                if !enemyBlocked(e, nx, ny) { e.x = nx; e.y = ny }
                e.face = toP.x >= 0 ? 1 : -1
                if e.timer <= 0 && dist < 200 {
                    e.timer = Int.random(in: 100...150)
                    let v = toP.norm * 1.7
                    projs.append(Proj(x: e.x, y: e.y - 16, vx: v.x, vy: v.y, life: 200, r: 4))
                    sfx(CRSound.spit)
                }
                if dist < 10 { hurtPlayer(1, from: V2(e.x, e.y)) }
            case .boar:
                switch e.state {
                case 0:
                    e.timer -= 1
                    if e.timer <= 0 {
                        let a = Double.random(in: 0..<(2 * .pi))
                        e.tx = cos(a) * 0.6; e.ty = sin(a) * 0.6; e.timer = Int.random(in: 60...140)
                    }
                    let nx = e.x + e.tx, ny = e.y + e.ty
                    if !enemyBlocked(e, nx, ny) { e.x = nx; e.y = ny } else { e.timer = 0 }
                    if e.tx != 0 { e.face = e.tx > 0 ? 1 : -1 }
                    if dist < 150 { e.state = 1; e.timer = 34; sfx(CRSound.snort); e.face = toP.x >= 0 ? 1 : -1 }
                case 1:
                    e.timer -= 1
                    if e.timer <= 0 {
                        e.state = 2; e.timer = 70
                        let v = toP.norm * 3.3
                        e.tx = v.x; e.ty = v.y
                        e.face = v.x >= 0 ? 1 : -1
                    }
                case 2:
                    e.timer -= 1
                    let nx = e.x + e.tx, ny = e.y + e.ty
                    if enemyBlocked(e, nx, ny) || e.timer <= 0 {
                        e.state = 3; e.timer = 60
                        if e.timer > 0 { shake = max(shake, 1.5); burst(e.x, e.y - 6, 8, [hexC(0x6A645C)], kind: 0) }
                    } else { e.x = nx; e.y = ny }
                    if t % 4 == 0 { burst(e.x, e.y, 1, [hexC(0x6A645C)], kind: 0) }
                default:
                    e.timer -= 1
                    if e.timer <= 0 { e.state = 0; e.timer = 30 }
                }
                if dist < 14 { hurtPlayer(2, from: V2(e.x, e.y)) }
            case .warden:
                updateWarden(&e, toP: toP, dist: dist)
            case .golem:
                updateGolem(&e, toP: toP, dist: dist)
            }
            enemies[i] = e
        }
        enemies.removeAll { $0.dead }
        if !newEnemies.isEmpty { enemies.append(contentsOf: newEnemies); newEnemies.removeAll() }
    }

    func updateWarden(_ e: inout Enemy, toP: V2, dist: Double) {
        let phase = e.hp > 17 ? 1 : (e.hp > 8 ? 2 : 3)
        e.timer -= 1
        if t % 4 == 0 { parts.append(Part(x: e.x + Double.random(in: -26...26), y: e.y - Double.random(in: 30...80), vx: 0, vy: -0.6, life: 40, max: 40, color: hexC(0xF07A2A), kind: 1)) }
        switch e.state {
        case 0: // stalk
            let sp = 0.55 + Double(phase) * 0.15
            let v = toP.norm * sp
            if !enemyBlocked(e, e.x + v.x, e.y) { e.x += v.x }
            if !enemyBlocked(e, e.x, e.y + v.y) { e.y += v.y }
            e.face = toP.x >= 0 ? 1 : -1
            if e.timer <= 0 {
                let r = Int.random(in: 0..<10)
                if r < 4 { e.state = 1; e.timer = 50; sfx(CRSound.bossRoar) }
                else if r < 7 || phase == 1 { e.state = 2; e.timer = 50; startEmberRain(count: 4 + phase * 2) }
                else { e.state = 3; e.timer = 40; sfx(CRSound.bossRoar) }
            }
        case 1: // wind up charge
            e.face = toP.x >= 0 ? 1 : -1
            if e.timer <= 0 {
                e.state = 5; e.timer = 80
                let v = toP.norm * (3.6 + Double(phase) * 0.4)
                e.tx = v.x; e.ty = v.y
            }
        case 5: // charging
            let nx = e.x + e.tx, ny = e.y + e.ty
            if enemyBlocked(e, nx, ny) || e.timer <= 0 {
                e.state = 4; e.timer = 110 - phase * 10
                shake = 6
                sfx(CRSound.crash)
                burst(e.x, e.y - 10, 30, [hexC(0x6A645C), hexC(0xF07A2A)], kind: 7)
            } else { e.x = nx; e.y = ny }
            if t % 2 == 0 { burst(e.x, e.y - 4, 2, [hexC(0xF07A2A)], kind: 1) }
        case 2: // ember rain cast
            if e.timer <= 0 { e.state = 0; e.timer = Int.random(in: 120...180) - phase * 20 }
        case 3: // summon
            if e.timer == 20 {
                let n = phase == 1 ? 2 : 3
                let alive = enemies.filter { !$0.dead && $0.kind != .warden }.count + newEnemies.count
                if alive < 5 { spawnAmbush(Array(repeating: .ashling, count: n), around: V2(e.x, e.y), radius: 60) }
            }
            if e.timer <= 0 { e.state = 0; e.timer = Int.random(in: 120...170) }
        case 4: // stunned
            if e.timer <= 0 { e.state = 0; e.timer = 90 }
        default: e.state = 0
        }
        if dist < 26 && e.state != 4 { hurtPlayer(2, from: V2(e.x, e.y)) }
    }

    func startEmberRain(count: Int) {
        for i in 0..<count {
            let a = Double.random(in: 0..<(2 * .pi)), r = i == 0 ? 0 : Double.random(in: 20...90)
            rains.append(Rain(x: player.x + cos(a) * r, y: player.y + sin(a) * r * 0.7, t: 70 + i * 6))
        }
        sfx(CRSound.bossRoar)
    }

    func updateRainOfEmbers() {
        for i in rains.indices {
            rains[i].t -= 1
            if rains[i].t == 0 {
                shake = max(shake, 2)
                burst(rains[i].x, rains[i].y - 2, 14, [hexC(0xFFD060), hexC(0xF07A2A), hexC(0x3A3230)], kind: 1)
                if hypot(player.x - rains[i].x, (player.y - rains[i].y) * 1.4) < 16 { hurtPlayer(2, from: V2(rains[i].x, rains[i].y)) }
                if t % 2 == 0 { sfx(CRSound.impact) }
            }
        }
        rains.removeAll { $0.t <= -10 }
    }

    func updateProjectiles() {
        for i in projs.indices {
            projs[i].x += projs[i].vx; projs[i].y += projs[i].vy
            projs[i].life -= 1
            if projs[i].friendly {
                var pb = projs[i]
                if updatePebble(&pb) { pb.life = 0 }
                projs[i] = pb
                continue
            }
            if t % 3 == 0 { parts.append(Part(x: projs[i].x, y: projs[i].y, vx: 0, vy: -0.2, life: 14, max: 14, color: hexC(0xF07A2A), kind: 1)) }
            if hypot(projs[i].x - player.x, projs[i].y - (player.y - 8)) < projs[i].r + 6 {
                hurtPlayer(1, from: V2(projs[i].x, projs[i].y))
                projs[i].life = 0
            }
            // The axe can bat embers away.
            if player.swing > 8 {
                let d = dirVec
                if hypot(projs[i].x - (player.x + d.x * 14), projs[i].y - (player.y - 7 + d.y * 12)) < 16 { projs[i].life = 0; burst(projs[i].x, projs[i].y, 6, [hexC(0xFFD060)], kind: 1) }
            }
            let ter = map.terAt(Int(projs[i].x), Int(projs[i].y))
            if ter == .caveWall || ter == .wall || ter == .cliff { projs[i].life = 0 }
        }
        projs.removeAll { $0.life <= 0 }
    }

    func updateDrops() {
        for i in drops.indices {
            drops[i].t += 1
            if hypot(drops[i].x - player.x, drops[i].y - player.y) < 12 && drops[i].t > 10 {
                hp = min(maxHp, hp + 2)
                sfx(CRSound.heart)
                drops[i].t = 99999
            }
        }
        drops.removeAll { $0.t > 900 }
    }

    func checkTouchPickups() {
        for i in map.objects(inX: Int(player.x) - 16, Int(player.y) - 16, Int(player.x) + 16, Int(player.y) + 16) {
            let o = map.objects[i]
            guard o.alive, o.kind == .seed || o.kind == .page else { continue }
            guard hypot(o.x - player.x, o.y - player.y) < 12 else { continue }
            o.alive = false
            removed.insert(o.id)
            if o.kind == .seed { gainHeartseed() }
            else { collectPage(o.tag) }
        }
    }

    func gainHeartseed() {
        maxHp += 2
        hp = maxHp
        sfx(CRSound.fanfare)
        burst(player.x, player.y - 12, 30, [hexC(0xC8F0A0), hexC(0x6AC060), hexC(0xFFFFFF)], kind: 5)
        let total = (maxHp - 6 - (flag("upPie") ? 2 : 0)) / 2
        say([Line(who: "", text: "You found a Heartseed! It hums with warmth. Your heart grows stronger. (\(total) of 6 found)")])
        save()
    }

    func collectPage(_ n: Int) {
        pages.insert(n)
        sfx(CRSound.pageFound)
        burst(player.x, player.y - 12, 16, [hexC(0xF0E6CC), hexC(0xFFFFFF)], kind: 5)
        showToast("Found Elena's journal: page \(n) of 6. Open the menu to read it.")
        save()
    }

    // MARK: Effects

    func burst(_ x: Double, _ y: Double, _ n: Int, _ colors: [UInt32], kind: Int) {
        for _ in 0..<n {
            let a = Double.random(in: 0..<(2 * .pi)), s = Double.random(in: 0.3...(kind == 7 ? 1.6 : 2.2))
            var p = Part(x: x, y: y, vx: cos(a) * s, vy: sin(a) * s - (kind == 1 ? 0.8 : 0.4), life: Int.random(in: 18...40), max: 40,
                         color: colors.randomElement()!, kind: kind == 2 ? 0 : kind)
            if kind == 2 { p.g = 0.08 }
            if kind == 7 { p.vy -= 0.4 }
            p.max = p.life
            parts.append(p)
        }
    }

    func spawnAmbientParticles() {
        guard mode == .play || mode == .ending, let map else { return }
        let x0 = camX - Double(CinderRidge.W) / 2, y0 = camY - Double(CinderRidge.H) / 2
        let W = Double(CinderRidge.W), H = Double(CinderRidge.H)
        if map.id == "world" {
            let region = lastRegion
            let ashy = region == "The Scorch" || region == "Ridgeline Survey Camp" || region == "The Heartwood"
            let fire = flag("fire") && !flag("healed")
            if fire || ashy {
                if t % (fire ? 2 : 6) == 0 {
                    parts.append(Part(x: x0 + Double.random(in: 0..<W), y: y0 + H + 4, vx: Double.random(in: -0.3...0.6), vy: -Double.random(in: 0.4...1.2),
                                      life: 260, max: 260, color: Bool.random() ? hexC(0xF07A2A) : hexC(0xFFC060), kind: 1))
                }
                if t % 5 == 0 {
                    parts.append(Part(x: x0 + Double.random(in: 0..<W), y: y0 - 4, vx: Double.random(in: 0.1...0.5), vy: Double.random(in: 0.2...0.5),
                                      life: 300, max: 300, color: hexC(0x8A847C), kind: 7))
                }
            }
            if raining {
                // Rain is drawn in screen space; splashes here.
                if t % 2 == 0 {
                    parts.append(Part(x: x0 + Double.random(in: 0..<W), y: y0 + Double.random(in: 0..<H), vx: 0, vy: 0, life: 10, max: 10, color: hexC(0xC8DCEC), kind: 3))
                }
            } else if isNight {
                if t % 14 == 0 && parts.filter({ $0.kind == 6 }).count < 40 {
                    parts.append(Part(x: x0 + Double.random(in: 0..<W), y: y0 + Double.random(in: 0..<H), vx: 0, vy: 0, life: 400, max: 400, color: hexC(0xD8FF80), kind: 6))
                }
            } else if !ashy {
                if t % 26 == 0 {
                    let c: [UInt32] = minutes > 16 * 60 ? [hexC(0xE89040), hexC(0xC0602A), hexC(0xF6C46A)] : [hexC(0x62A048), hexC(0x93C860), hexC(0xE89040)]
                    var p = Part(x: x0 + Double.random(in: 0..<W), y: y0 - 6, vx: 0, vy: Double.random(in: 0.35...0.6), life: 600, max: 600, color: c.randomElement()!, kind: 2)
                    p.g = 0
                    parts.append(p)
                }
                if t % 30 == 0 {
                    parts.append(Part(x: x0 + Double.random(in: 0..<W), y: y0 + Double.random(in: 0..<H), vx: 0.1, vy: -0.05, life: 200, max: 200, color: hexC(0xFFF8D0), kind: 5))
                }
            }
            // Waterfall mist
            let wx = 762.0, wy = CRLayout.cliffY(762) + CRLayout.faceH
            if abs(wx - camX) < W && abs(wy - camY) < H && t % 3 == 0 {
                parts.append(Part(x: wx + Double.random(in: -14...14), y: wy + Double.random(in: -4...6), vx: Double.random(in: -0.4...0.4), vy: -Double.random(in: 0.1...0.5),
                                  life: 50, max: 50, color: hexC(0xE8F8FF), kind: 4))
            }
        } else if map.dark && t % 30 == 0 {
            parts.append(Part(x: x0 + Double.random(in: 0..<W), y: y0 + Double.random(in: 0..<H), vx: 0, vy: 0.05, life: 300, max: 300, color: hexC(0x80F0E0), kind: 6))
        }
    }

    // MARK: Camera

    func updateCamera() {
        guard let map else { return }
        let lead = dirVec * (player.moving ? 18 : 0)
        let tx = player.x + lead.x, ty = player.y - 10 + lead.y
        camX += (tx - camX) * 0.12
        camY += (ty - camY) * 0.12
        clampCamera()
        if shake > 0 { shake = max(0, shake - 0.3) }
    }

    func clampCamera() {
        let hw = Double(CinderRidge.W) / 2, hh = Double(CinderRidge.H) / 2
        if Double(map.w) <= Double(CinderRidge.W) { camX = Double(map.w) / 2 } else { camX = camX.clamped(hw, Double(map.w) - hw) }
        if Double(map.h) <= Double(CinderRidge.H) { camY = Double(map.h) / 2 } else { camY = camY.clamped(hh, Double(map.h) - hh) }
    }

    func updateRegion() {
        guard map.id == "world" else { return }
        let r = map.region(at: player.x, player.y) ?? ""
        if r != lastRegion {
            lastRegion = r
            if !r.isEmpty { showBanner(r); regionEntered(r) }
            updateMusic(force: false)
        }
    }

    // MARK: Dialogue

    func say(_ lines: [Line], radio: Bool = false, then: (() -> Void)? = nil) {
        guard !lines.isEmpty else { then?(); return }
        dialog = Dialog(lines: lines, radio: radio, then: then)
        startLine()
    }

    func startLine() {
        guard var d = dialog, d.idx < d.lines.count else { return }
        d.shown = 0; d.sel = 0
        dialog = d
        if let a = d.lines[d.idx].act { a() }
    }

    func updateDialog(_ p: PadInput) {
        guard var d = dialog else { return }
        let line = d.lines[d.idx]
        let len = Double(line.text.count)
        if d.shown < len {
            d.shown += (p.h(.a) ? 3.0 : 1.4)
            if Int(d.shown) % 3 == 0 && Int(d.shown) != Int(d.shown - 1.4) { sfx(CRSound.blip(line.who)) }
            if p.p(.a) && d.shown > 2 { d.shown = len }
            dialog = d
            return
        }
        if !line.choices.isEmpty {
            if p.p(.up) { d.sel = (d.sel + line.choices.count - 1) % line.choices.count; sfx(CRSound.move) }
            if p.p(.down) { d.sel = (d.sel + 1) % line.choices.count; sfx(CRSound.move) }
            dialog = d
            if p.p(.a) {
                sfx(CRSound.select)
                let branch = line.choices[d.sel].1
                d.lines.insert(contentsOf: branch, at: d.idx + 1)
                d.lines[d.idx].choices = []
                d.idx += 1
                dialog = d
                if d.idx < d.lines.count { startLine() } else { endDialog() }
            }
            return
        }
        if p.p(.a) || p.p(.b) {
            d.idx += 1
            dialog = d
            if d.idx >= d.lines.count { endDialog() } else { startLine() }
        }
    }

    func endDialog() {
        let then = dialog?.then
        let wasRadio = dialog?.radio ?? false
        dialog = nil
        if wasRadio { sfx(CRSound.radioOff) }
        then?()
    }

    // MARK: Radio

    func radioCall(_ id: String, _ lines: [Line]) {
        guard !radioSeen.contains(id) else { return }
        radioSeen.insert(id)
        let story = id.hasPrefix("hal")
        if let current = pendingCall {
            if story && !current.id.hasPrefix("hal") { callQueue.insert(current, at: 0); pendingCall = (id, lines); callT = 0 }
            else if story { callQueue.insert((id, lines), at: 0) }
            else { callQueue.append((id, lines)) }
            return
        }
        pendingCall = (id, lines)
        callT = 0
    }

    func useRadio() {
        if let call = pendingCall {
            pendingCall = callQueue.isEmpty ? nil : callQueue.removeFirst()
            callT = 0
            sfx(CRSound.radioOn)
            say(call.lines, radio: true)
            return
        }
        guard has("radio") else { showToast("You don't have a radio yet."); return }
        sfx(CRSound.radioOn)
        say(radioChat(), radio: true)
    }

    // MARK: Menu

    func updateMenu(_ p: PadInput) {
        if p.startPressed || p.p(.b) { menuOpen = false; sfx(CRSound.menuClose); return }
        let tabs = CinderRidge.menuTabs.count
        let listTab = menuTab == 1 || menuTab == 3 || menuTab == 4
        if p.p(.l) || (p.p(.left) && !listTab) { menuTab = (menuTab + tabs - 1) % tabs; menuSel = 0; sfx(CRSound.move); return }
        if p.p(.r) || (p.p(.right) && !listTab) { menuTab = (menuTab + 1) % tabs; menuSel = 0; sfx(CRSound.move); return }
        if menuTab == 3 || menuTab == 4 { updateCollectionTab(p); return }
        if menuTab == 1 {
            // Journal: left/right switch tabs only at the ends; up/down pick a page
            if p.p(.left) { menuTab = 0; sfx(CRSound.move); return }
            if p.p(.right) { menuTab = 2; sfx(CRSound.move); return }
            if p.p(.up) { menuSel = (menuSel + 5) % 6; sfx(CRSound.move) }
            if p.p(.down) { menuSel = (menuSel + 1) % 6; sfx(CRSound.move) }
            if p.p(.a) && pages.contains(menuSel + 1) { pageView = menuSel + 1; menuOpen = false; sfx(CRSound.page) }
        }
        if menuTab == 5 {
            if p.p(.up) || p.p(.down) { menuSel = 1 - menuSel; sfx(CRSound.move) }
            if p.p(.a) {
                if menuSel == 0 { save(); showToast("Progress saved."); menuOpen = false; sfx(CRSound.select) }
                else { save(); menuOpen = false; setMode(.title); musicKey = ""; sfx(CRSound.select) }
            }
        }
    }

    // MARK: Activities

    func updateActivity(_ p: PadInput) {
        switch activity {
        case .finder: updateFinder(p)
        case .fishing: updateFishing(p)
        case .stars: updateStars(p)
        case .shop: updateShop(p)
        case .photo: updatePhoto(p)
        case nil: break
        }
    }

    static let menuTabs = ["MAP", "JOURNAL", "ITEMS", "LOG", "ALBUM", "SYSTEM"]

    // MARK: Music

    func updateMusic(force: Bool) {
        var key = "day"
        if mode == .title { key = "title" }
        else if bossActive { key = "boss" }
        else if dangerT > 0 { key = "danger" }
        else if map?.dark == true { key = "cave" }
        else if flag("fire") && !flag("healed") { key = "fire" }
        else if map?.id == "world" && (lastRegion == "Pinecrest") { key = "town" }
        else if isNight { key = "night" }
        else if map?.interior == true { key = "home" }
        wantMusic = key
    }

    /// Runs every frame: crossfades between songs and ducks the music to suit the moment.
    /// Dialogue silences it, menus and incoming calls lower it, cards and fades dip it.
    func tickMusic() {
        var target = 1.0
        switch mode {
        case .play:
            if dialog != nil { target = 0 }
            else if menuOpen || pageView != nil { target = 0.3 }
            else if pendingCall != nil { target = 0.45 }
            if let f = fade {
                let half = Double(f.dur) / 2
                let k = Double(f.t) < half ? Double(f.t) / half : (Double(f.dur) - Double(f.t)) / half
                target *= max(0, 1 - k)
            }
        case .card: target = 0.25
        default: break
        }
        if wantMusic != musicKey {
            musicGain = max(0, musicGain - 0.05)
            if musicGain <= 0 {
                musicKey = wantMusic
                music.play(musicKey)
            }
        } else {
            let rate = target < musicGain ? 0.045 : 0.012
            musicGain += max(-rate, min(rate, target - musicGain))
        }
        music.volume = musicGain
    }

    // MARK: Title, prologue, cards

    func updateTitle(_ p: PadInput) {
        if modeT == 1 { musicKey = ""; updateMusic(force: true); CinderRidge.migrateOldSave() }
        updateTitleMenu(p)
    }

    func beginNewGame(slot i: Int) {
        sfx(CRSound.select)
        newGame(slot: i)
        prologueIdx = 0; prologueSel = 0
        titleMenu = 0
        setMode(.prologue)
        wantMusic = "prologue"
    }

    func updatePrologue(_ p: PadInput) {
        let card = CRStory.prologue[min(prologueIdx, CRStory.prologue.count - 1)]
        if !card.choices.isEmpty && modeT > 50 {
            if p.p(.up) { prologueSel = (prologueSel + card.choices.count - 1) % card.choices.count; sfx(CRSound.move) }
            if p.p(.down) { prologueSel = (prologueSel + 1) % card.choices.count; sfx(CRSound.move) }
        }
        if (p.p(.a) || p.startPressed) && modeT > 40 {
            sfx(CRSound.select)
            if !card.choices.isEmpty { set("why\(prologueSel)") }
            prologueIdx += 1
            modeT = 0
            if prologueIdx >= CRStory.prologue.count {
                showCard("DAY ONE", "Tower Nine") { [self] in
                    enterMap("world", x: CRLayout.start.x, y: CRLayout.start.y, dir: 1)
                    showToast("Use \(moveName) to walk. Follow the trail north to your tower.")
                    startWeather(fresh: true)
                    set("started")
                    save()
                }
            }
        }
    }

    func showCard(_ title: String, _ sub: String, then: @escaping () -> Void) {
        cardTitle = title; cardSub = sub; cardThen = then
        setMode(.card)
        sfx(CRSound.card)
    }

    func updateCard(_ p: PadInput) {
        if modeT == 200 || ((p.p(.a) || p.startPressed) && modeT > 50) {
            cardThen?()
            cardThen = nil
            setMode(.play)
            fade = Fade(t: 18, dur: 36, action: nil)
            musicKey = ""
            updateMusic(force: true)
        }
    }

    func updateCredits(_ p: PadInput) {
        creditsY += 0.45
        if (p.p(.a) || p.startPressed || p.p(.b)) && modeT > 30 || creditsY > 1200 {
            setMode(.title); musicKey = ""
        }
    }

    // MARK: Drawing

    func draw(_ fb: Framebuffer) {
        fb.pixels.withUnsafeMutableBufferPointer { buf in
            let cv = CRCanvas(p: buf.baseAddress!, w: fb.width, h: fb.height)
            switch mode {
            case .title: drawTitle(cv)
            case .prologue: drawPrologue(cv)
            case .card: drawCard(cv)
            case .credits: drawCredits(cv)
            case .play, .ending: drawPlay(cv); drawOverlay(cv)
            }
        }
    }
}
