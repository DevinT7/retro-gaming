import Foundation

/// Westbound: an original frontier wagon-journey game. Outfit a wagon, keep a party of five fed and healthy,
/// meet the people of the trail, hunt, cross rivers, choose your route and reach Juniper Valley before winter.
///
/// The game is split across files in this folder:
/// - Westbound.swift: types, state, simulation and input handling
/// - WestboundData.swift: landmarks, people, text, items, music
/// - WestboundArt.swift: portraits, figures, wagon, scenery and icons
/// - WestboundScreens.swift: every screen's drawing
/// - WestboundMinigames.swift: hunting and river rafting
final class Westbound: NativeGame {
    enum Mode {
        case title, learn, fame, profession, names, month, intro, store, travel, arrive, stopMenu, pace, rations, rest, camp
        case supplies, map, journal, talkList, talk, trade, river, crossing, choice, epitaph, hunt, raft, gameOver, victory
    }
    enum Kind { case town, river, fort, rock, springs, basin, pass, valley, toll }

    struct Landmark {
        let name: String
        let kind: Kind
        let blurb: String
        let mapX: Int
        let mapY: Int
        var depth = 0.0
        var ferry = 0
        var width = 0
    }

    struct Look: Equatable {
        var skin = 0, hair = 0, style = 0, hat = 0, shirt = 0
        var beard = false, female = false
    }

    struct Member {
        var name: String
        var look: Look
        var health = 100
        var illness: Int? = nil
        var sickDays = 0
        var alive = true
    }

    struct NPC { let name: String; let title: String; let look: Look; let lines: [String] }

    enum Icon {
        case none, face(Int), look(Look), wheel, ox, thief, snake, food, berries, storm, snow, grave, river, fire
        case gift, water, fog, bison, signpost, medicine, spring, wagon, money, book, sun
    }

    struct Msg { let text: String; let icon: Icon }
    struct Grave: Codable { var mile: Int; var name: String; var epitaph: String; var date: String }
    struct FameEntry: Codable { var name: String; var score: Int; var rank: String }
    struct Choice { let prompt: String; let icon: Icon; let options: [String]; let action: (Int) -> Void }
    struct StoreItem { let g: Int; let name: String; let step: Int; let price: Int; let max: Int; let unit: String; let info: String }
    enum G { static let ox = 0, food = 1, clothes = 2, ammo = 3, wheel = 4, axle = 5, tongue = 6, meds = 7 }

    /// A clickable region recorded while drawing.
    struct Hot { let x, y, w, h: Int; let action: HotAction }
    enum HotAction {
        case select(Int)        // hover highlights row i; click chooses it
        case left(Int), right(Int)  // click steps row i down/up
        case press(Pad)         // click sends a button
    }

    struct Animal { var x, y, vx, vy: Double; let kind: Int; var hp: Int; var turn: Int; var dead = false }
    struct Shot { var x, y, vx, vy: Double }
    struct Obst { var x, y: Double; let log: Bool }

    // Colors
    let ink = C(0x3A2418), inkSoft = C(0x8A6A48), inkRed = C(0xA0302A), inkGreen = C(0x3E6B2E)
    let panelBG = C(0x2A1A12), panelLab = C(0xC9A877), panelVal = C(0xF4E4C0), gold = C(0xFEE761)

    // MARK: State

    let ctx: GameContext
    var mode: Mode = .title
    var t = 0
    var sel = 0
    var stopSel = 0
    var returnMode: Mode = .stopMenu
    var profession = 0
    var party: [Member] = []
    var nameIdx: [Int] = []
    var startMonth = 3
    var day = 0
    var money = 0
    var inv = [Int](repeating: 0, count: 8)
    var miles = 0
    var prevMiles = 0
    var path: [Int] = []
    var cumMiles: [Int] = [0]
    var pathPos = 1
    var forksDone = Set<Int>()
    var atLandmark: Int? = 0
    var pace = 0, ration = 0
    var temp = 60, precip = 0
    var dayTimer = 0
    var scroll = 0.0
    var msgQueue: [Msg] = []
    var deferred: [Msg] = []
    var deferring = false
    var afterMsgs: (() -> Void)?
    var msgAge = 0
    var journal: [(date: String, text: String)] = []
    var journalTop = 0
    var graves: [Grave] = []
    var pendingEpitaphs: [Int] = []
    var pendingChoice: Choice?
    var activeChoice: Choice?
    var resumeMode: Mode = .travel
    var resumeThen: (() -> Void)?
    var particles = Particles()
    var floats: [(x: Double, y: Double, text: String, life: Int)] = []
    var repeatFrames = 0
    var song = -1
    var learnPage = 0
    // store
    var storeFactor = 1.0
    var storeFloor = [Int](repeating: 0, count: 8)
    var storeTitle = ""
    var storeFirst = true
    var storeKeeper: NPC?
    // rest, trade, talk, rivers
    var restDays = 1, campDay = 0, campTimer = 0
    var traderName = "", traderLook = Look()
    var tradeGive = 0, tradeGiveAmt = 0, tradeGet = 0, tradeGetAmt = 0
    var talkNPC = 0, talkPage = 0
    var riverDepth = 0.0
    var crossKind = 0, crossBad = false, crossTimer = 0
    // hunting
    var hx = 160.0, hy = 130.0, hfx = 0, hfy = -1
    /// Free aim direction (unit vector) used when hunting with the mouse.
    var aimX = 0.0, aimY = -1.0
    var mouseAim = false
    var animals: [Animal] = []
    var shots: [Shot] = []
    var trees: [(x: Int, y: Int, r: Int, kind: Int)] = []
    var huntTimer = 0, huntMeat = 0, shotCooldown = 0, huntSpawn = 0
    // rafting
    var rx = 160.0, ry = 180.0, rHits = 0, rTimer = 0, rInv = 0, rScroll = 0.0
    var obst: [Obst] = []
    // endings
    var finalScore = 0, survivorPts = 0, goodsPts = 0
    var finalRank = ""
    var fameRank: Int?
    var gameOverText = ""
    // display and pointer
    var textStyle = TextStyle.saved
    /// Clickable regions from the most recent draw (logical coordinates).
    var hots: [Hot] = []
    /// True while the player is using the mouse (hover highlights and click hints).
    var mouseMode = false
    var styleToast = 0
    /// The canvas from the most recent draw, used to measure text when laying out.
    var canvas: WCanvas?

    init(ctx: GameContext) {
        self.ctx = ctx
        newGame()
    }

    func newGame() {
        party = []; nameIdx = []; day = 0; money = 0; inv = [Int](repeating: 0, count: 8)
        miles = 0; prevMiles = 0
        path = Self.defaultPath; recomputePath(); pathPos = 1; forksDone = []
        atLandmark = 0; pace = 0; ration = 0; temp = 60; precip = 0
        dayTimer = 0; scroll = 0; msgQueue = []; deferred = []; deferring = false; afterMsgs = nil
        journal = []; graves = Self.strangerGraves + Self.loadGraves()
        pendingEpitaphs = []; pendingChoice = nil; activeChoice = nil; resumeThen = nil; stopSel = 0
    }

    func recomputePath() {
        cumMiles = [0]
        for i in 1..<path.count { cumMiles.append(cumMiles[i - 1] + Self.leg(path[i - 1], path[i])) }
    }

    // MARK: Derived

    var aliveCount: Int { party.filter(\.alive).count }
    var leaderName: String { party.first?.name ?? "You" }
    var atFort: Bool { atLandmark.map { Self.landmarks[$0].kind == .fort } ?? false }
    var nextID: Int { path[min(pathPos, path.count - 1)] }
    var totalMiles: Int { cumMiles.last ?? 1800 }
    var distToNext: Int { max(0, cumMiles[min(pathPos, cumMiles.count - 1)] - miles) }
    var onCutoff: Bool { nextID == 7 && pathPos > 0 && path[pathPos - 1] == 5 }
    var onTollRoad: Bool { nextID == 12 && pathPos > 0 && path[pathPos - 1] == 13 }
    var region: Int {
        if nextID == 12 { return distToNext < 90 ? 4 : 3 }
        return Self.regionOf[nextID]
    }
    /// Miles traveled, smoothed across the current day for scenery motion.
    var vMiles: Double {
        guard mode == .travel else { return Double(miles) }
        return Double(prevMiles) + Double(miles - prevMiles) * min(1, Double(dayTimer) / 40)
    }

    static func startDOY(_ m: Int) -> Int { monthDays.prefix(m).reduce(0, +) }

    var dateParts: (m: Int, d: Int, y: Int) {
        var doy = Self.startDOY(startMonth) + day
        var y = 1848
        while doy >= 365 { doy -= 365; y += 1 }
        var m = 0
        while m < 11 && doy >= Self.monthDays[m] { doy -= Self.monthDays[m]; m += 1 }
        return (m, doy + 1, y)
    }
    var dateText: String { let p = dateParts; return "\(Self.monthNames[p.m]) \(p.d), \(p.y)" }
    var isAutumn: Bool { (8...10).contains(dateParts.m) }
    var snowCover: Bool {
        let m = dateParts.m
        return ((m >= 10 || m <= 2) && temp < 36) || (region == 3 && temp < 28)
    }

    var weatherText: String {
        let tw = temp > 90 ? "Very hot" : temp > 75 ? "Hot" : temp > 55 ? "Warm" : temp > 40 ? "Cool" : temp > 20 ? "Cold" : "Very cold"
        if precip == 0 { return tw }
        return tw + ", " + (precip == 2 ? "heavy " : "") + (temp < 33 ? "snow" : "rain")
    }

    var avgHealth: Int {
        let alive = party.filter(\.alive)
        return alive.isEmpty ? 0 : alive.map(\.health).reduce(0, +) / alive.count
    }
    static func healthWord(_ h: Int) -> String { h >= 70 ? "Good" : h >= 45 ? "Fair" : h >= 20 ? "Poor" : "Very poor" }
    var healthText: String { Self.healthWord(avgHealth) }

    /// 0 happy, 1 neutral, 2 unwell, 3 sick, 4 dead
    func mood(_ m: Member) -> Int {
        if !m.alive { return 4 }
        if m.illness != nil { return 3 }
        return m.health >= 70 ? 0 : m.health >= 45 ? 1 : 2
    }

    static func amountText(_ g: Int, _ n: Int) -> String {
        switch g {
        case G.ox: return n == 1 ? "1 ox" : "\(n) oxen"
        case G.food: return "\(n) lbs of food"
        case G.clothes: return n == 1 ? "1 set of clothing" : "\(n) sets of clothing"
        case G.ammo: return "\(n) bullets"
        case G.wheel: return n == 1 ? "1 wagon wheel" : "\(n) wagon wheels"
        case G.axle: return n == 1 ? "1 wagon axle" : "\(n) wagon axles"
        case G.tongue: return n == 1 ? "1 wagon tongue" : "\(n) wagon tongues"
        default: return n == 1 ? "1 medicine kit" : "\(n) medicine kits"
        }
    }

    func addGood(_ g: Int, _ n: Int) {
        let cap = Self.storeItems.first { $0.g == g }?.max ?? 9999
        inv[g] = min(cap, inv[g] + n)
    }

    // MARK: Flow helpers

    func go(_ m: Mode) {
        mode = m; t = 0; sel = 0
        switch m {
        case .title, .profession: setSong(1)
        case .travel: setSong(2)
        case .camp: setSong(4)
        case .hunt, .raft, .gameOver, .crossing, .epitaph: setSong(0)
        case .victory: setSong(3)
        default: break
        }
    }

    func setSong(_ id: Int) {
        guard id != song else { return }
        song = id
        switch id {
        case 1: ctx.music(Self.titleSong)
        case 2: ctx.music(Self.travelSong)
        case 3: ctx.music(Self.victorySong)
        case 4: ctx.music(Self.campSong)
        default: ctx.music(nil)
        }
    }

    func say(_ s: String, _ icon: Icon = .none, log: Bool = true) {
        let m = Msg(text: s, icon: icon)
        if deferring { deferred.append(m) } else { msgQueue.append(m) }
        if log { journal.append((date: dateText, text: m.text)) }
    }

    func note(_ s: String) { journal.append((date: dateText, text: s)) }

    /// Runs `then` once queued messages are dismissed, unless the journey has ended or a
    /// player decision (an epitaph or a choice) must be made first.
    func proceed(_ then: @escaping () -> Void) {
        let check: () -> Void = { [unowned self] in
            if self.aliveCount == 0 {
                self.enterGameOver("Everyone in your party has died. The trail has claimed another wagon.")
                return
            }
            if self.inv[G.ox] == 0 && !self.atFort {
                self.enterGameOver("With no oxen left to pull the wagon, your party is stranded far from help.")
                return
            }
            if !self.pendingEpitaphs.isEmpty || self.pendingChoice != nil {
                if self.mode != .epitaph && self.mode != .choice {
                    self.resumeMode = self.mode
                    self.resumeThen = then
                }
                if !self.pendingEpitaphs.isEmpty {
                    self.go(.epitaph)
                } else {
                    self.activeChoice = self.pendingChoice
                    self.pendingChoice = nil
                    self.go(.choice)
                }
                return
            }
            then()
        }
        if msgQueue.isEmpty { check() } else { afterMsgs = check }
    }

    /// Returns from an epitaph or choice screen to whatever was interrupted.
    func resume() {
        proceed { [unowned self] in
            let m = self.resumeMode, f = self.resumeThen
            self.resumeThen = nil
            self.go(m)
            if m == .stopMenu { self.sel = self.stopSel }
            f?()
        }
    }

    func confirm(_ p: PadInput) -> Bool { p.p(.a) || p.p(.start) }

    func navMenu(_ p: PadInput, count: Int) {
        guard count > 0 else { return }
        if p.p(.up) { sel = (sel + count - 1) % count; ctx.sfx(SFXLib.move) }
        if p.p(.down) { sel = (sel + 1) % count; ctx.sfx(SFXLib.move) }
    }

    /// Left/right with key repeat.
    func horiz(_ p: PadInput) -> Int {
        let d = p.dx
        if d == 0 { repeatFrames = 0; return 0 }
        repeatFrames += 1
        if repeatFrames == 1 || (repeatFrames > 18 && repeatFrames % 4 == 0) { return d }
        return 0
    }

    static func wrap(_ s: String, _ maxChars: Int) -> [String] {
        var lines: [String] = []
        for para in s.split(separator: "\n", omittingEmptySubsequences: false) {
            var line = ""
            for word in para.split(separator: " ") {
                if line.isEmpty { line = String(word) }
                else if line.count + 1 + word.count <= maxChars { line += " " + word }
                else { lines.append(line); line = String(word) }
            }
            lines.append(line)
        }
        return lines
    }

    func backToStop() { ctx.sfx(SFXLib.back); go(.stopMenu); sel = stopSel }

    // MARK: - Update

    func update(_ input: PadInput, _ p2: PadInput) {
        var p1 = input
        if !p1.pressed.isEmpty { mouseMode = false }
        applyPointer(&p1)
        if p1.p(.select) { cycleTextStyle() }
        styleToast = max(0, styleToast - 1)
        t += 1
        particles.update()
        for i in floats.indices { floats[i].y -= 0.4; floats[i].life -= 1 }
        floats.removeAll { $0.life <= 0 }

        if !msgQueue.isEmpty {
            msgAge += 1
            if msgAge > 12 && (confirm(p1) || p1.p(.b)) {
                msgQueue.removeFirst(); msgAge = 0
                ctx.sfx(SFXLib.blip)
                if msgQueue.isEmpty, let f = afterMsgs { afterMsgs = nil; f() }
            }
            return
        }

        switch mode {
        case .title: updateTitle(p1)
        case .learn:
            let d = horiz(p1) + (p1.p(.down) ? 1 : 0) - (p1.p(.up) ? 1 : 0)
            if d != 0 { learnPage = (learnPage + d).clamped(0, Self.guidePages.count - 1); ctx.sfx(SFXLib.move) }
            if p1.p(.b) || (confirm(p1) && learnPage == Self.guidePages.count - 1) { ctx.sfx(SFXLib.back); go(.title); sel = 1 }
            else if confirm(p1) { learnPage += 1; ctx.sfx(SFXLib.move) }
        case .fame:
            if t > 6 && (confirm(p1) || p1.p(.b)) { ctx.sfx(SFXLib.back); go(.title); sel = 2 }
        case .profession: updateProfession(p1)
        case .names: updateNames(p1)
        case .month:
            navMenu(p1, count: Self.departMonths.count)
            if p1.p(.b) { go(.names) }
            if confirm(p1) { startMonth = Self.departMonths[sel]; ctx.sfx(SFXLib.select); go(.intro) }
        case .intro:
            if t > 20 && confirm(p1) { ctx.sfx(SFXLib.select); openStore(at: 0) }
        case .store: updateStore(p1)
        case .travel: updateTravel(p1)
        case .arrive:
            if t > 20 && confirm(p1) {
                ctx.sfx(SFXLib.select)
                if let a = atLandmark, Self.landmarks[a].kind == .river { go(.river) } else { stopSel = 0; go(.stopMenu) }
            }
        case .stopMenu: updateStopMenu(p1)
        case .pace:
            navMenu(p1, count: 3)
            if p1.p(.b) { backToStop() }
            if confirm(p1) { pace = sel; note("Changed pace to \(Self.paces[sel].name)."); ctx.sfx(SFXLib.select); backToStop() }
        case .rations:
            navMenu(p1, count: 3)
            if p1.p(.b) { backToStop() }
            if confirm(p1) { ration = sel; note("Changed rations to \(Self.rationList[sel].name)."); ctx.sfx(SFXLib.select); backToStop() }
        case .rest: updateRest(p1)
        case .camp: updateCamp(p1)
        case .supplies, .map:
            if t > 6 && (confirm(p1) || p1.p(.b)) {
                ctx.sfx(SFXLib.back)
                let r = returnMode
                go(r)
                if r == .stopMenu { sel = stopSel }
            }
        case .journal: updateJournal(p1)
        case .talkList: updateTalkList(p1)
        case .talk: updateTalk(p1)
        case .trade: updateTrade(p1)
        case .river: updateRiver(p1)
        case .crossing: updateCrossing(p1)
        case .choice: updateChoice(p1)
        case .epitaph: updateEpitaph(p1)
        case .hunt: updateHunt(p1)
        case .raft: updateRaft(p1)
        case .gameOver, .victory:
            if t > 90 && confirm(p1) { go(.title) }
        }
    }

    // MARK: Mouse

    /// Modes whose menus follow the pointer when it hovers over a row.
    var hoverModes: Set<Mode> { [.title, .profession, .names, .month, .store, .stopMenu, .pace, .rations, .talkList, .trade, .river, .choice, .epitaph] }
    /// Modes where a click anywhere (outside any button) means "continue".
    var clickAnywhereModes: Set<Mode> { [.intro, .travel, .arrive, .supplies, .map, .journal, .fame, .learn, .talk, .gameOver, .victory] }

    /// Turns mouse movement and clicks into menu selection and button presses, so every screen
    /// works with the same logic for keyboard, controller and mouse.
    func applyPointer(_ p1: inout PadInput) {
        let ptr = ctx.pointer
        // The minigames read the mouse themselves, except to dismiss their end-of-game messages.
        guard (mode != .hunt && mode != .raft) || !msgQueue.isEmpty else { return }
        func press(_ b: Pad) { p1.pressed.insert(b); p1.held.insert(b) }
        let lx = Int(ptr.x / 2), ly = Int(ptr.y / 2)
        let hit = ptr.inside ? hots.last(where: { lx >= $0.x && ly >= $0.y && lx < $0.x + $0.w && ly < $0.y + $0.h }) : nil
        if ptr.moved && ptr.inside { mouseMode = true }
        if ptr.moved, msgQueue.isEmpty, hoverModes.contains(mode), let hit, case .select(let i) = hit.action, sel != i {
            sel = i
            if mode == .stopMenu { stopSel = i }
            ctx.sfx(SFXLib.move)
        }
        if ptr.leftPressed && ptr.inside {
            mouseMode = true
            if !msgQueue.isEmpty {
                press(.a)
            } else if let hit {
                switch hit.action {
                case .select(let i): sel = i; if mode == .stopMenu { stopSel = i }; press(.a)
                case .left(let i): sel = i; press(.left)
                case .right(let i): sel = i; press(.right)
                case .press(let b): press(b)
                }
            } else if clickAnywhereModes.contains(mode) {
                press(.a)
            }
        }
        if ptr.rightPressed { press(.b) }
        if ptr.scroll != 0 { press(ptr.scroll > 0 ? .down : .up) }
    }

    func cycleTextStyle() {
        let all = TextStyle.allCases
        textStyle = all[(all.firstIndex(of: textStyle)! + 1) % all.count]
        TextStyle.saved = textStyle
        styleToast = 120
        ctx.sfx(SFXLib.blip)
    }

    // MARK: Key names for on-screen hints

    var usingController: Bool { !mouseMode && !InputManager.shared.controllers.isEmpty }
    func keyName(_ b: PadButton) -> String {
        if usingController { return b.label }
        if b == .a || b == .start { return mouseMode ? "Click" : "Enter" }
        if b == .b { return mouseMode ? "Right-click" : (InputManager.shared.bindings[0][.b]?.first.map(KeyCode.name) ?? "Z") }
        return InputManager.shared.bindings[0][b]?.first.map(KeyCode.name) ?? b.label
    }
    var kOK: String { keyName(.a) }
    var kBack: String { keyName(.b) }

    // MARK: Title and setup

    var titleItems: [String] {
        ["Travel the trail", "Learn about the trail", "Hall of Fame", "Music: " + (ctx.synth.musicEnabled ? "on" : "off"), "Text style: " + textStyle.label]
    }

    func updateTitle(_ p1: PadInput) {
        navMenu(p1, count: titleItems.count)
        guard confirm(p1) else { return }
        ctx.sfx(SFXLib.select)
        switch sel {
        case 0: newGame(); go(.profession)
        case 1: learnPage = 0; go(.learn)
        case 2: go(.fame)
        case 3: ctx.synth.musicEnabled.toggle()
        default: cycleTextStyle()
        }
    }

    func updateProfession(_ p1: PadInput) {
        navMenu(p1, count: Self.professions.count)
        if p1.p(.b) { go(.title); return }
        if confirm(p1) {
            profession = sel
            money = Self.professions[sel].money
            nameIdx = Array(Array(0..<Self.namePool.count).shuffled().prefix(5))
            party = nameIdx.map { Member(name: Self.namePool[$0].n, look: Self.randomLook(female: Self.namePool[$0].f)) }
            party[0].look.hat = profession == 2 ? 3 : (party[0].look.female ? 2 : 1)
            ctx.sfx(SFXLib.select); go(.names)
        }
    }

    func updateNames(_ p1: PadInput) {
        navMenu(p1, count: 6)
        if p1.p(.b) { go(.profession); return }
        let d = horiz(p1)
        if d != 0 && sel < 5 {
            var i = nameIdx[sel]
            repeat { i = (i + d + Self.namePool.count) % Self.namePool.count }
            while nameIdx.enumerated().contains(where: { $0.offset != sel && $0.element == i })
            let wasFemale = Self.namePool[nameIdx[sel]].f
            nameIdx[sel] = i
            party[sel].name = Self.namePool[i].n
            if Self.namePool[i].f != wasFemale { party[sel].look = Self.randomLook(female: Self.namePool[i].f) }
            ctx.sfx(SFXLib.move)
        }
        if p1.altPressed && sel < 5 {
            party[sel].look = Self.randomLook(female: Self.namePool[nameIdx[sel]].f)
            ctx.sfx(SFXLib.blip)
        }
        if confirm(p1) {
            if sel < 5 { sel += 1; ctx.sfx(SFXLib.move) } else { ctx.sfx(SFXLib.select); go(.month); sel = 1 }
        }
    }

    // MARK: Store

    func openStore(at idx: Int) {
        let forts = path.prefix(while: { $0 != idx }).filter { Self.landmarks[$0].kind == .fort }.count
        storeFactor = 1.0 + 0.25 * Double(forts + (Self.landmarks[idx].kind == .fort ? 1 : 0))
        storeFloor = inv
        storeTitle = Self.landmarks[idx].name + (idx == 0 ? " General Store" : " Trading Post")
        storeFirst = idx == 0
        storeKeeper = Self.storekeepers[idx].map { Self.npcs[idx][$0] }
        go(.store)
    }

    func price(_ item: StoreItem) -> Int { Int((Double(item.price) * storeFactor).rounded()) }

    func updateStore(_ p1: PadInput) {
        let rows = Self.storeItems.count + 1
        navMenu(p1, count: rows)
        if sel < Self.storeItems.count {
            let item = Self.storeItems[sel]
            let cost = price(item)
            let d = horiz(p1)
            if d > 0 {
                if money >= cost && inv[item.g] + item.step <= item.max {
                    inv[item.g] += item.step; money -= cost; ctx.sfx(Self.sBuy)
                } else { ctx.sfx(SFXLib.error) }
            } else if d < 0 {
                if inv[item.g] - item.step >= storeFloor[item.g] {
                    inv[item.g] -= item.step; money += cost; ctx.sfx(SFXLib.move)
                } else { ctx.sfx(SFXLib.error) }
            }
            if confirm(p1) {
                if money >= cost && inv[item.g] + item.step <= item.max {
                    inv[item.g] += item.step; money -= cost; ctx.sfx(Self.sBuy)
                } else { ctx.sfx(SFXLib.error) }
            }
            if p1.p(.b) { sel = rows - 1; ctx.sfx(SFXLib.move) }
        } else if confirm(p1) || p1.p(.b) {
            leaveStore()
        }
    }

    func leaveStore() {
        let spent = zip(inv, storeFloor).enumerated().filter { $0.element.0 > $0.element.1 }
            .map { Self.amountText($0.offset, $0.element.0 - $0.element.1) }
        if storeFirst {
            if inv[G.ox] < 2 { ctx.sfx(SFXLib.error); say("You need at least 2 oxen to pull your wagon.", .ox, log: false); return }
            ctx.sfx(SFXLib.select)
            atLandmark = nil
            rollWeather()
            note("Left Cedar Landing with \(party.count) travelers, bound for Juniper Valley.")
            if !spent.isEmpty { note("Bought " + spent.joined(separator: ", ") + ".") }
            if inv[G.food] < 300 {
                say("Mattie Cole frowns at your wagon: 'That's not much food for the road, friend.'", .look(Self.npcs[0][0].look), log: false)
            }
            say("Your journey west begins! Press A at any time to stop, check supplies, hunt or rest.", .wagon, log: false)
            proceed { [unowned self] in self.dayTimer = 0; self.go(.travel) }
        } else {
            if !spent.isEmpty { note("Bought " + spent.joined(separator: ", ") + ".") }
            ctx.sfx(SFXLib.select)
            go(.stopMenu); sel = stopSel
        }
    }

    // MARK: Travel and the daily simulation

    func updateTravel(_ p1: PadInput) {
        if confirm(p1) || p1.p(.b) {
            ctx.sfx(SFXLib.select); stopSel = 0; go(.stopMenu); return
        }
        scroll += 1
        dayTimer += 1
        if dayTimer >= 40 {
            dayTimer = 0
            passDay(moving: true, resting: false, events: true)
            if miles >= cumMiles[pathPos] {
                proceed { [unowned self] in self.arrive() }
            } else {
                proceed {}
            }
        }
    }

    func startTravel() { atLandmark = nil; dayTimer = 0; go(.travel) }

    var oxenFactor: Double { inv[G.ox] == 0 ? 0 : 0.45 + 0.55 * min(1, Double(inv[G.ox]) / 6) }
    var weatherFactor: Double {
        if precip == 0 { return 1 }
        if temp < 33 { return precip == 2 ? 0.3 : 0.6 }
        return precip == 2 ? 0.65 : 0.85
    }
    var terrainFactor: Double { region == 3 ? 0.75 : (nextID == 7 || onCutoff) ? 0.9 : 1 }

    func rollWeather() {
        let m = dateParts.m
        var base = Self.monthTemp[m]
        if region == 3 { base -= 14 } else if region == 2 { base -= 4 }
        if region == 1 { base += 6 }
        temp = base + Int.random(in: -12...12)
        var wet = Self.wetChance[m]
        if region == 1 { wet *= 0.4 }
        precip = Double.random(in: 0..<1) < wet ? (Double.random(in: 0..<1) < 0.3 ? 2 : 1) : 0
    }

    func clothingPenalty() -> Int {
        guard temp < 45 else { return 0 }
        let need = temp < 25 ? 2 * aliveCount : aliveCount
        if inv[G.clothes] >= need { return 0 }
        return temp < 25 ? 4 : 2
    }

    /// Advances the calendar one day: weather, travel, food, health, sickness and (optionally) trail events.
    func passDay(moving: Bool, resting: Bool, events: Bool) {
        day += 1
        rollWeather()
        prevMiles = miles
        if moving {
            let target = cumMiles[pathPos]
            let m = 18.0 * Self.paces[pace].factor * oxenFactor * weatherFactor * terrainFactor * Double.random(in: 0.85...1.15)
            miles = min(target, miles + max(1, Int(m.rounded())))
            for g in graves where g.mile > prevMiles && g.mile <= miles {
                say("You pass a lonely grave beside the trail. It reads: Here lies \(g.name), \(g.date). '\(g.epitaph)'", .grave)
            }
        }
        let thirsty = moving && onCutoff && precip == 0
        let need = Self.rationList[ration].lbs * aliveCount
        let starving = inv[G.food] < need
        inv[G.food] = max(0, inv[G.food] - need)
        let cold = clothingPenalty()

        for i in party.indices where party[i].alive {
            var d = resting ? 8 : 3
            if profession == 2 { d += 1 }
            if moving { d -= Self.paces[pace].cost }
            d -= starving ? 6 : Self.rationList[ration].cost
            d -= cold
            if thirsty { d -= 2 }
            if temp > 92 { d -= 2 }
            if let ill = party[i].illness {
                d -= resting ? 2 : 5
                party[i].sickDays -= resting ? 2 : 1
                if party[i].sickDays <= 0 {
                    party[i].illness = nil
                    say("\(party[i].name) has recovered from \(Self.illnesses[ill].has).", .face(i))
                }
            } else {
                var chance = 0.005 + Double(100 - party[i].health) * 0.0004
                if starving || ration == 2 { chance += 0.01 }
                if cold > 0 { chance += 0.01 }
                if Double.random(in: 0..<1) < chance { makeSick(i, nil) }
            }
            party[i].health = (party[i].health + d).clamped(0, 100)
            if party[i].health == 0 {
                let cause = party[i].illness.map { Self.illnesses[$0].death } ?? (starving ? "starvation" : thirsty ? "thirst" : cold > 0 ? "exposure" : "exhaustion")
                kill(i, "\(party[i].name) has died of \(cause).")
            } else if let ill = party[i].illness, party[i].health < 30,
                      Double.random(in: 0..<1) < (profession == 2 ? 0.02 : 0.045) {
                kill(i, "\(party[i].name) has died of \(Self.illnesses[ill].death).")
            }
        }
        if starving && aliveCount > 0 && day % 3 == 0 { say("You have run out of food. Your party is starving.", .food) }
        if thirsty && inv[G.ox] > 0 && Double.random(in: 0..<1) < 0.04 {
            inv[G.ox] -= 1
            say("An ox collapses from thirst on the dry trail.", .ox)
        }

        if moving && events && region == 3 && temp < 32 && precip == 2 {
            let n = Int.random(in: 2...5)
            say("Heavy snow buries the trail. You lose \(n) days digging out.", .snow)
            loseDays(n)
        } else if moving && events && Double.random(in: 0..<1) < 0.085 {
            randomEvent()
        }
    }

    func loseDays(_ n: Int) {
        for _ in 0..<n where aliveCount > 0 { passDay(moving: false, resting: false, events: false) }
    }

    func makeSick(_ i: Int, _ kind: Int?) {
        guard party[i].alive else { return }
        let k = kind ?? Int.random(in: 0..<4)
        party[i].illness = k
        party[i].sickDays = profession == 2 ? Int.random(in: 4...7) : Int.random(in: 6...12)
        var text = "\(party[i].name) has \(Self.illnesses[k].has)."
        if inv[G.meds] > 0 {
            inv[G.meds] -= 1
            party[i].sickDays = max(1, party[i].sickDays / 2)
            party[i].health = min(100, party[i].health + 10)
            text += " You use a medicine kit."
        }
        say(text, .face(i))
    }

    func kill(_ i: Int, _ message: String) {
        guard party[i].alive else { return }
        party[i].alive = false
        party[i].health = 0
        party[i].illness = nil
        pendingEpitaphs.append(i)
        say(message, .face(i))
        ctx.sfx(Self.sDeath)
    }

    func loseSupplies(_ severity: Double) -> String {
        var lost: [String] = []
        for g in [G.food, G.clothes, G.ammo, G.wheel, G.axle, G.tongue, G.meds] {
            guard inv[g] > 0, Double.random(in: 0..<1) < 0.4 + severity * 0.4 else { continue }
            let frac = Double.random(in: 0.1...(0.25 + severity * 0.4))
            let amt = min(inv[g], max(1, Int(Double(inv[g]) * frac)))
            inv[g] -= amt
            lost.append(Self.amountText(g, amt))
        }
        return lost.isEmpty ? "Luckily, nothing was lost." : "You lost " + lost.joined(separator: ", ") + "."
    }

    func randomEvent() {
        let alive = party.indices.filter { party[$0].alive }
        guard let who = alive.randomElement() else { return }
        let name = party[who].name
        switch Int.random(in: 0..<112) {
        case 0..<14:
            if party[who].illness == nil { makeSick(who, nil) }
        case 14..<26:
            wagonBreak()
        case 26..<32:
            if inv[G.ox] > 0 {
                inv[G.ox] -= 1
                say(Bool.random() ? "One of your oxen wandered off in the night." : "An ox has injured its leg and cannot go on. You leave it behind.", .ox)
            }
        case 32..<38:
            let goods = [G.food, G.clothes, G.ammo, G.meds].filter { inv[$0] > 0 }
            if let g = goods.randomElement() {
                let amt = min(inv[g], max(1, inv[g] * Int.random(in: 10...30) / 100))
                inv[g] -= amt
                say("A thief crept into camp during the night and stole \(Self.amountText(g, amt)).", .thief)
            }
        case 38..<45:
            let n = Int.random(in: 2...4)
            say("You lost the trail and spent \(n) days finding it again.", .signpost)
            loseDays(n)
        case 45..<52:
            let f = Int.random(in: 20...60)
            addGood(G.food, f)
            say(region >= 3 ? "\(name) finds wild huckleberries. You gather \(f) lbs of food." : "\(name) finds wild plums. You gather \(f) lbs of food.", .berries)
        case 52..<58:
            let g = [G.food, G.clothes, G.ammo, G.wheel, G.axle, G.tongue, G.meds].randomElement()!
            let amt = g == G.food ? Int.random(in: 30...90) : g == G.ammo ? Int.random(in: 20...60) : Int.random(in: 1...2)
            addGood(g, amt)
            say("You find an abandoned wagon by the trail. Inside are \(Self.amountText(g, amt)).", .wagon)
        case 58..<64:
            for i in alive { party[i].health = max(1, party[i].health - Int.random(in: 8...18)) }
            say("The water here is bad. Everyone feels ill.", .water)
        case 64..<69:
            say("A fire broke out in the wagon! " + loseSupplies(0.25), .fire)
        case 69..<75:
            let look = Self.randomLook(female: Bool.random())
            if Bool.random() {
                let f = Int.random(in: 30...80)
                addGood(G.food, f)
                say("Friendly travelers share a meal and give you \(f) lbs of food.", .look(look))
            } else {
                addGood(G.meds, 1)
                say("A traveling doctor checks on your party and leaves you a medicine kit.", .look(look))
            }
        case 75..<82:
            if temp < 33 {
                let n = Int.random(in: 2...3)
                say("A blizzard sweeps in. You lose \(n) days waiting for it to pass.", .snow)
                loseDays(n)
            } else if temp > 70 {
                say("A hailstorm batters the wagon. " + loseSupplies(0.1), .storm)
            } else {
                say("A violent thunderstorm. You wait out the day under the wagon.", .storm)
                loseDays(1)
            }
        case 82..<88:
            say("The wagon lurched over a rock and \(name) was thrown to the ground.", .wheel)
            makeSick(who, Bool.random() ? 4 : 5)
        case 88..<93:
            for i in alive { party[i].health = min(100, party[i].health + 12) }
            say("You find a shady spring with good grass. Everyone feels refreshed.", .spring)
        case 93..<97:
            say("\(name) was bitten by a rattlesnake!", .snake)
            makeSick(who, 6)
        case 97..<100:
            if region <= 1 {
                say("A huge herd of bison crosses the trail. You wait a day for it to pass.", .bison)
            } else {
                say("Thick fog rolls in. You wait a day for it to lift.", .fog)
            }
            loseDays(1)
        case 100..<103:
            guard pendingChoice == nil, inv[G.food] >= 50 else { return }
            let look = Self.randomLook(female: true)
            pendingChoice = Choice(prompt: "A stranded family flags you down. Their wagon is broken and their children are hungry. They ask for 50 lbs of food.",
                                   icon: .look(look), options: ["Share 50 lbs of food", "Keep your food"]) { [unowned self] pick in
                if pick == 0 {
                    self.inv[G.food] = max(0, self.inv[G.food] - 50)
                    if Bool.random() {
                        self.addGood(G.meds, 1)
                        self.say("The family thanks you warmly and insists you take a medicine kit in return.", .medicine)
                    } else {
                        for i in self.party.indices where self.party[i].alive { self.party[i].health = min(100, self.party[i].health + 5) }
                        self.say("The family's gratitude lifts everyone's spirits.", .gift)
                    }
                } else {
                    self.say("You wish them luck and move on. No one speaks for a long while.", .wagon)
                }
            }
        case 103..<106:
            guard pendingChoice == nil else { return }
            let look = Self.randomLook(female: false)
            pendingChoice = Choice(prompt: "A rough-looking guide says he knows a shortcut that will save you days. He wants $15.",
                                   icon: .look(look), options: ["Pay the guide $15", "Stay on the trail"]) { [unowned self] pick in
                guard pick == 0 else { self.say("You thank him and stick to the trail.", .signpost); return }
                guard self.money >= 15 else { self.say("You don't have $15.", .money); return }
                self.money -= 15
                if Int.random(in: 0..<4) == 0 {
                    self.say("The 'shortcut' leads into a dead-end ravine. You lose 2 days finding your way back.", .signpost)
                    self.loseDays(2)
                } else {
                    let gain = min(Int.random(in: 15...30), max(0, self.distToNext - 1))
                    self.miles += gain
                    self.prevMiles = self.miles
                    self.say("The guide's shortcut is real! You save \(gain) miles.", .signpost)
                }
            }
        case 106..<109:
            guard pendingChoice == nil else { return }
            let look = Self.randomLook(female: false)
            pendingChoice = Choice(prompt: "A homesteader by the trail offers to sell you a strong young ox for $35. You have \(inv[G.ox]) oxen.",
                                   icon: .look(look), options: ["Buy the ox for $35", "No, thank you"]) { [unowned self] pick in
                guard pick == 0 else { return }
                if self.money >= 35 && self.inv[G.ox] < 12 {
                    self.money -= 35; self.inv[G.ox] += 1
                    self.say("You buy the ox and hitch it to the team.", .ox)
                } else {
                    self.say("You can't buy the ox right now.", .money)
                }
            }
        default:
            guard pendingChoice == nil, inv[G.meds] > 0 else {
                let f = Int.random(in: 20...40)
                addGood(G.food, f)
                say("\(name) catches fish in a creek. You gain \(f) lbs of food.", .food)
                return
            }
            let look = Self.randomLook(female: Bool.random())
            pendingChoice = Choice(prompt: "You meet a traveler burning with fever. Their family begs you for a medicine kit.",
                                   icon: .look(look), options: ["Give a medicine kit", "Keep your medicine"]) { [unowned self] pick in
                if pick == 0 {
                    self.inv[G.meds] -= 1
                    for i in self.party.indices where self.party[i].alive { self.party[i].health = min(100, self.party[i].health + 8) }
                    self.say("The fever breaks by morning. The family's blessings follow you down the trail.", .gift)
                } else {
                    self.say("You keep your medicine. It may be needed later.", .medicine)
                }
            }
        }
    }

    func wagonBreak() {
        let parts: [(Int, String)] = [(G.wheel, "A wagon wheel"), (G.axle, "An axle"), (G.tongue, "The wagon tongue")]
        let (g, pname) = parts.randomElement()!
        if inv[g] > 0 {
            inv[g] -= 1
            say("\(pname) broke. You replace it with a spare.", .wheel)
        } else if Double.random(in: 0..<1) < (profession == 1 ? 0.8 : 0.35) {
            say("\(pname) broke, but you manage to repair it. You lose a day.", .wheel)
            loseDays(1)
        } else {
            let n = Int.random(in: 3...6)
            say("\(pname) broke and you have no spare. It takes \(n) days to fashion a new one.", .wheel)
            loseDays(n)
        }
    }

    func arrive() {
        let id = nextID
        atLandmark = id
        let last = pathPos >= path.count - 1
        if !last { pathPos += 1 }
        note("Arrived at \(Self.landmarks[id].name).")
        if last { victory(); return }
        if Self.landmarks[id].kind == .river { riverDepth = computeDepth(id) }
        ctx.sfx(Self.sArrive)
        go(.arrive)
    }

    // MARK: Stop menu

    var stopItems: [String] {
        var items = ["Continue on the trail", "Check supplies", "Look at the map", "Read your journal", "Change pace",
                     "Change food rations", "Stop to rest", "Attempt to trade", "Go hunting"]
        if let a = atLandmark {
            if !Self.npcs[a].isEmpty { items.append("Talk to people") }
            if Self.landmarks[a].kind == .fort { items.append("Buy supplies") }
        }
        return items
    }

    func updateStopMenu(_ p1: PadInput) {
        let items = stopItems
        navMenu(p1, count: items.count)
        stopSel = sel
        if p1.p(.b) && atLandmark == nil { ctx.sfx(SFXLib.select); startTravel(); return }
        guard confirm(p1) else { return }
        ctx.sfx(SFXLib.select)
        returnMode = .stopMenu
        switch items[sel] {
        case "Continue on the trail":
            if inv[G.ox] == 0 { ctx.sfx(SFXLib.error); say("You have no oxen to pull the wagon. Buy some before leaving.", .ox, log: false); return }
            if let a = atLandmark, Self.forkPoints.contains(a), !forksDone.contains(a) {
                forksDone.insert(a)
                pendingChoice = forkChoice(at: a)
                proceed { [unowned self] in self.startTravel() }
                return
            }
            startTravel()
        case "Check supplies": go(.supplies)
        case "Look at the map": go(.map)
        case "Read your journal": journalTop = max(0, journalLines.count - Self.journalRows); go(.journal)
        case "Change pace": go(.pace); sel = pace
        case "Change food rations": go(.rations); sel = ration
        case "Stop to rest": restDays = 1; go(.rest)
        case "Attempt to trade":
            if Int.random(in: 0..<4) == 0 {
                say("You spend the day looking, but no one wants to trade with you.", .money)
                passDay(moving: false, resting: false, events: false)
                proceed { [unowned self] in self.go(.stopMenu); self.sel = self.stopSel }
            } else {
                makeTradeOffer(); go(.trade)
            }
        case "Go hunting":
            if inv[G.ammo] == 0 { ctx.sfx(SFXLib.error); say("You have no bullets to hunt with.", .none, log: false) } else { startHunt() }
        case "Talk to people": go(.talkList)
        case "Buy supplies":
            if let a = atLandmark { openStore(at: a) }
        default: break
        }
    }

    func forkChoice(at a: Int) -> Choice {
        if a == 5 {
            return Choice(prompt: "The trail forks at Lantern Rock. The main road runs 315 miles by way of Fort Calder. The Sandstone Cutoff is only 235 miles, but there is little water and no fort.",
                          icon: .signpost, options: ["Take the Fort Calder road", "Take the Sandstone Cutoff"]) { [unowned self] pick in
                if pick == 1 {
                    self.path.removeAll { $0 == 6 }
                    self.recomputePath()
                    self.say("You turn onto the Sandstone Cutoff. Every barrel is filled to the brim.", .signpost)
                } else {
                    self.note("Took the road to Fort Calder.")
                }
            }
        }
        return Choice(prompt: "The trail forks below Thunder Pass. The river trail runs 330 miles and crosses the Raven River. The Timberline Toll Road is 380 slow miles through the forest, but avoids the river. The toll is $25.",
                      icon: .signpost, options: ["Follow the river trail", "Take the toll road ($25)"]) { [unowned self] pick in
            guard pick == 1 else { self.note("Took the river trail."); return }
            if self.money >= 25 {
                self.money -= 25
                if let i = self.path.firstIndex(of: 11) { self.path[i] = 13 }
                self.recomputePath()
                self.say("You pay the $25 toll and turn onto the Timberline Toll Road.", .money)
            } else {
                self.say("You can't afford the toll. You follow the river trail.", .money)
            }
        }
    }

    func updateRest(_ p1: PadInput) {
        let d = horiz(p1) - (p1.p(.down) ? 1 : 0) + (p1.p(.up) ? 1 : 0)
        if d != 0 { restDays = (restDays + d).clamped(1, 9); ctx.sfx(SFXLib.move) }
        if p1.p(.b) { backToStop(); return }
        if confirm(p1) {
            ctx.sfx(SFXLib.select)
            campDay = 0; campTimer = 0
            go(.camp)
        }
    }

    func updateCamp(_ p1: PadInput) {
        campTimer += 1
        if p1.p(.b) && campDay > 0 { finishCamp(); return }
        if campTimer >= 50 {
            campTimer = 0
            campDay += 1
            passDay(moving: false, resting: true, events: false)
            if campDay >= restDays || aliveCount == 0 { finishCamp() }
        }
    }

    func finishCamp() {
        say(campDay == 1 ? "You rested for a day." : "You rested for \(campDay) days.", .sun)
        proceed { [unowned self] in self.go(.stopMenu); self.sel = self.stopSel }
    }

    // MARK: Journal

    static let journalRows = 17
    var journalLines: [(String, Bool)] {
        var out: [(String, Bool)] = []
        var lastDate = ""
        for e in journal {
            if e.date != lastDate { out.append((e.date, true)); lastDate = e.date }
            for l in WText.wrap(e.text, maxFine: 556, style: textStyle, scale: 1) { out.append((l, false)) }
        }
        return out
    }

    func updateJournal(_ p1: PadInput) {
        let maxTop = max(0, journalLines.count - Self.journalRows)
        if p1.p(.up) || (p1.up && t % 4 == 0) { journalTop = max(0, journalTop - 1) }
        if p1.p(.down) || (p1.down && t % 4 == 0) { journalTop = min(maxTop, journalTop + 1) }
        if t > 6 && (confirm(p1) || p1.p(.b)) { backToStop() }
    }

    // MARK: Talking

    var talkPeople: [NPC] { atLandmark.map { Self.npcs[$0] } ?? [] }

    func updateTalkList(_ p1: PadInput) {
        let people = talkPeople
        navMenu(p1, count: people.count + 1)
        if p1.p(.b) || (confirm(p1) && sel >= people.count) { leaveTalk(); return }
        guard confirm(p1) else { return }
        ctx.sfx(SFXLib.select)
        talkNPC = sel; talkPage = 0
        go(.talk)
    }

    func leaveTalk() {
        if returnMode == .river { ctx.sfx(SFXLib.back); go(.river); sel = riverItems.count - 1 } else { backToStop() }
    }

    func updateTalk(_ p1: PadInput) {
        let people = talkPeople
        guard talkNPC < people.count else { go(.talkList); return }
        if p1.p(.b) { go(.talkList); sel = talkNPC; return }
        if t > 8 && confirm(p1) {
            ctx.sfx(SFXLib.blip)
            talkPage += 1
            if talkPage >= people[talkNPC].lines.count {
                if talkPage == 1 || !journal.contains(where: { $0.text.contains(people[talkNPC].name) }) {
                    note("Spoke with \(people[talkNPC].name), \(people[talkNPC].title.lowercased()).")
                }
                go(.talkList); sel = talkNPC
            } else { t = 0 }
        }
    }

    // MARK: Trade

    func makeTradeOffer() {
        let get = Int.random(in: 0..<8)
        var give = Int.random(in: 0..<8)
        while give == get { give = Int.random(in: 0..<8) }
        tradeGet = get
        tradeGive = give
        tradeGetAmt = Int.random(in: Self.tradeAmounts[get])
        tradeGiveAmt = Int.random(in: Self.tradeAmounts[give])
        if get == G.food || get == G.ammo { tradeGetAmt = tradeGetAmt / 10 * 10 }
        if give == G.food || give == G.ammo { tradeGiveAmt = tradeGiveAmt / 10 * 10 }
        let who = Self.namePool.randomElement()!
        traderName = Self.traderFirst.randomElement()! + " " + who.n
        traderLook = Self.randomLook(female: who.f)
    }

    func updateTrade(_ p1: PadInput) {
        navMenu(p1, count: 2)
        if p1.p(.b) { sel = 1 }
        guard confirm(p1) || p1.p(.b) else { return }
        ctx.sfx(SFXLib.select)
        if sel == 0 {
            if inv[tradeGive] >= tradeGiveAmt {
                inv[tradeGive] -= tradeGiveAmt
                addGood(tradeGet, tradeGetAmt)
                say("You trade \(Self.amountText(tradeGive, tradeGiveAmt)) for \(Self.amountText(tradeGet, tradeGetAmt)).", .look(traderLook))
            } else {
                say("You don't have \(Self.amountText(tradeGive, tradeGiveAmt)) to trade.", .look(traderLook), log: false)
            }
        } else {
            say("You decline the offer.", .look(traderLook), log: false)
        }
        passDay(moving: false, resting: false, events: false)
        proceed { [unowned self] in self.go(.stopMenu); self.sel = self.stopSel }
    }

    // MARK: Rivers

    func computeDepth(_ idx: Int) -> Double {
        let m = dateParts.m
        var d = Self.landmarks[idx].depth
        if (3...5).contains(m) { d += 0.8 } else if m == 6 { d += 0.3 } else if m == 7 || m == 8 { d -= 0.4 }
        if precip > 0 { d += 0.4 }
        d += Double.random(in: -0.6...0.6)
        return max(1.0, (d * 10).rounded() / 10)
    }

    var riverItems: [String] {
        var items = ["Ford the river", "Caulk the wagon and float it"]
        if let a = atLandmark, Self.landmarks[a].ferry > 0 { items.append("Take the ferry ($\(Self.landmarks[a].ferry))") }
        items += ["Wait a day", "Check supplies", "Talk to people"]
        return items
    }

    func updateRiver(_ p1: PadInput) {
        let items = riverItems
        navMenu(p1, count: items.count)
        guard confirm(p1), let a = atLandmark else { return }
        ctx.sfx(SFXLib.select)
        let item = items[sel]
        if item.hasPrefix("Ford") {
            beginCrossing(kind: 0)
        } else if item.hasPrefix("Caulk") {
            if riverDepth < 1.6 { ctx.sfx(SFXLib.error); say("The river is too shallow to float the wagon. Try fording it.", .river, log: false) }
            else { note("Caulked the wagon and floated it across."); startRaft() }
        } else if item.hasPrefix("Take") {
            if money < Self.landmarks[a].ferry { ctx.sfx(SFXLib.error); say("You can't afford the ferry.", .money, log: false); return }
            beginCrossing(kind: 1)
        } else if item == "Wait a day" {
            say("You camp by the river for a day.", .river)
            passDay(moving: false, resting: true, events: false)
            riverDepth = computeDepth(a)
            proceed { [unowned self] in self.go(.river); self.sel = 3 }
        } else if item == "Check supplies" {
            returnMode = .river
            go(.supplies)
        } else {
            returnMode = .river
            stopSel = 0
            go(.talkList)
        }
    }

    /// Resolves a ford or ferry crossing up front, then plays it out on screen before showing the results.
    func beginCrossing(kind: Int) {
        guard let a = atLandmark else { return }
        deferring = true
        crossBad = false
        if kind == 1 {
            let cost = Self.landmarks[a].ferry
            money -= cost
            let n = Int.random(in: 0...2)
            if n > 0 { loseDays(n) }
            say(n == 0 ? "You pay $\(cost) and the ferry takes you straight across." : "You pay $\(cost) and wait \(n) day\(n == 1 ? "" : "s") for your turn. The ferry carries you safely across.", .river)
        } else {
            let d = riverDepth
            if d <= 2.5 {
                say("You ford the river without trouble.", .river)
            } else if d <= 3.5 {
                if Bool.random() {
                    crossBad = true
                    say("Water sloshes into the wagon. You lose a day drying out your supplies.", .river)
                    passDay(moving: false, resting: false, events: false)
                } else {
                    say("The wagon lurches in the current, but you make it across.", .river)
                }
            } else if Double.random(in: 0..<1) < min(0.85, 0.3 + (d - 3.5) * 0.35) {
                crossBad = true
                capsize()
            } else {
                say("The oxen struggle in the deep water but pull the wagon through.", .river)
            }
        }
        deferring = false
        crossKind = kind
        crossTimer = 0
        go(.crossing)
    }

    func updateCrossing(_ p1: PadInput) {
        crossTimer += 1
        if crossBad && crossTimer == 110 { ctx.sfx(Self.sCrash) }
        if crossTimer % 24 == 0 && crossTimer > 50 && crossTimer < 190 { ctx.sfx(Self.sSplash) }
        if crossTimer >= 250 || (crossTimer > 30 && confirm(p1)) {
            msgQueue += deferred
            deferred = []
            afterCrossing()
        }
    }

    func capsize() {
        say("The wagon tipped over in the current! " + loseSupplies(0.5), .river)
        if inv[G.ox] > 0 && Double.random(in: 0..<1) < 0.3 {
            inv[G.ox] -= 1
            say("One of the oxen was swept away.", .ox)
        }
        if Double.random(in: 0..<1) < 0.35, let i = party.indices.filter({ party[$0].alive }).randomElement() {
            kill(i, "\(party[i].name) was swept away by the river and drowned.")
        }
    }

    func afterCrossing() {
        proceed { [unowned self] in self.startTravel() }
    }

    // MARK: Choices and epitaphs

    func updateChoice(_ p1: PadInput) {
        guard let c = activeChoice else { resume(); return }
        navMenu(p1, count: c.options.count)
        if t > 10 && confirm(p1) {
            ctx.sfx(SFXLib.select)
            activeChoice = nil
            c.action(sel)
            resume()
        }
    }

    func updateEpitaph(_ p1: PadInput) {
        guard let i = pendingEpitaphs.first else { resume(); return }
        navMenu(p1, count: Self.epitaphs.count)
        if t > 20 && confirm(p1) {
            ctx.sfx(SFXLib.select)
            let g = Grave(mile: miles, name: party[i].name, epitaph: Self.epitaphs[sel], date: dateText)
            graves.append(g)
            Self.saveGrave(g)
            note("We buried \(party[i].name) beside the trail. '\(Self.epitaphs[sel])'")
            pendingEpitaphs.removeFirst()
            resume()
        }
    }

    // MARK: Endings

    func enterGameOver(_ text: String) {
        gameOverText = text
        note(text)
        go(.gameOver)
        ctx.sfx(Self.sDeath)
    }

    func victory() {
        survivorPts = 0
        for m in party where m.alive { survivorPts += m.health >= 70 ? 500 : m.health >= 45 ? 400 : m.health >= 20 ? 300 : 200 }
        let parts = inv[G.wheel] + inv[G.axle] + inv[G.tongue]
        goodsPts = inv[G.ox] * 4 + parts * 2 + inv[G.clothes] * 2 + inv[G.ammo] / 10 + inv[G.food] / 25 + inv[G.meds] * 5 + money / 5
        finalScore = (survivorPts + goodsPts) * Self.professions[profession].mult
        finalRank = Self.rankTitle(finalScore)
        ctx.highScore = finalScore
        var fame = Self.loadFame()
        let entry = FameEntry(name: leaderName, score: finalScore, rank: finalRank)
        fame.append(entry)
        fame.sort { $0.score > $1.score }
        fame = Array(fame.prefix(10))
        fameRank = fame.firstIndex { $0.name == entry.name && $0.score == entry.score }
        Self.saveFame(fame)
        go(.victory)
    }
}
