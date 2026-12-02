import Foundation

/// Terrain kinds, stored per pixel.
enum Ter: UInt8 {
    case grass = 0, meadow, forest, path, sand, shallow, water, deep, cliff, plateau, ash, thorn, bridge, stairs, fall
    case floor, wall, caveFloor, caveWall, mouth, rug, void

    var solid: Bool {
        switch self {
        case .water, .deep, .cliff, .thorn, .fall, .wall, .caveWall, .void: return true
        default: return false
        }
    }
    var isWater: Bool { self == .water || self == .deep || self == .shallow || self == .fall }
}

/// Something placed in a map: trees, props, buildings, doors, interactables.
final class CRObj {
    enum Kind: Equatable {
        case tree, deadTree, bush, rock, tuft, prop, building, tower, sign, door, chest, bramble, gate, thicket
        case berry, campfire, heartwood, bed, radio, locker, floorboard, spring, lamp, wheel, flag, page, seed, mushroom, fern, waterfall, stove, finder, shelf, desk, mailbox
        case gateBar, lockDoor, plate, crate, brazier, crystal, blockO, blockB, target, boards, smallFire, telescope, locket, drawbridge, mineLamp
    }
    let id: String
    let kind: Kind
    var x: Double, y: Double
    var img: Img?
    /// Solid footprint half-extents; the rectangle sits with its bottom edge at y.
    var solid: (hw: Double, hh: Double)?
    var alive = true
    var flip = false
    /// Sway for plants (amount in pixels).
    var sway = 0.0
    var text = ""
    var target: (map: String, x: Double, y: Double)?
    /// Window rectangles (relative to the sprite's top-left) that glow at night.
    var windows: [(x: Int, y: Int, w: Int, h: Int)] = []
    var light: (r: Int, color: UInt32)?
    var tag = 0
    var hp = 0
    /// Current see-through amount when the player walks behind (eased toward its target).
    var fadeA = 256

    init(_ id: String, _ kind: Kind, _ x: Double, _ y: Double, img: Img? = nil, solid: (Double, Double)? = nil) {
        self.id = id; self.kind = kind; self.x = x; self.y = y; self.img = img
        if let s = solid { self.solid = (s.0, s.1) }
    }

    var drawX: Int { Int(x) - (img?.w ?? 0) / 2 }
    var drawY: Int { Int(y) - (img?.h ?? 0) }
}

/// One playable area: the overworld, an interior or the cave.
final class CRMap {
    let id: String
    let name: String
    let w: Int, h: Int
    var ground: [UInt32]
    var ter: [UInt8]
    var objects: [CRObj] = []
    private(set) var buckets: [[Int]] = []
    let bucketSize = 128
    var bw = 1, bh = 1
    var dark = false
    var interior = false
    var outside: UInt32 = hexC(0x0A0A0E)
    /// Named areas for the "you entered" banner: (name, center, radius).
    var regions: [(name: String, x: Double, y: Double, r: Double)] = []

    init(id: String, name: String, w: Int, h: Int) {
        self.id = id; self.name = name; self.w = w; self.h = h
        ground = [UInt32](repeating: hexC(0x000000), count: w * h)
        ter = [UInt8](repeating: Ter.void.rawValue, count: w * h)
    }

    @inline(__always) func terAt(_ x: Int, _ y: Int) -> Ter {
        guard x >= 0, y >= 0, x < w, y < h else { return .void }
        return Ter(rawValue: ter[y * w + x]) ?? .void
    }

    func rebuildBuckets() {
        bw = (w + bucketSize - 1) / bucketSize; bh = (h + bucketSize - 1) / bucketSize
        buckets = Array(repeating: [], count: bw * bh)
        for (i, o) in objects.enumerated() {
            let bx = (Int(o.x) / bucketSize).clamped(0, bw - 1), by = (Int(o.y) / bucketSize).clamped(0, bh - 1)
            buckets[by * bw + bx].append(i)
        }
    }

    /// Indices of objects whose anchor lies near the rectangle (with margin for tall sprites).
    func objects(inX x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, margin: Int = 0) -> [Int] {
        let bx0 = max(0, (x0 - margin) / bucketSize), by0 = max(0, (y0 - margin) / bucketSize)
        let bx1 = min(bw - 1, (x1 + margin) / bucketSize), by1 = min(bh - 1, (y1 + margin) / bucketSize)
        guard bx0 <= bx1, by0 <= by1 else { return [] }
        var out: [Int] = []
        for by in by0...by1 { for bx in bx0...bx1 { out.append(contentsOf: buckets[by * bw + bx]) } }
        return out
    }

    func object(_ id: String) -> CRObj? { objects.first { $0.id == id } }

    /// True if a box (center cx, cy; half sizes) overlaps solid terrain or a solid object.
    func blocked(_ cx: Double, _ cy: Double, _ hw: Double, _ hh: Double, ignoreObjects: Bool = false) -> Bool {
        let x0 = Int(cx - hw), x1 = Int(cx + hw), y0 = Int(cy - hh), y1 = Int(cy + hh)
        for (x, y) in [(x0, y0), (x1, y0), (x0, y1), (x1, y1), (Int(cx), y0), (Int(cx), y1), (x0, Int(cy)), (x1, Int(cy))] {
            if terAt(x, y).solid { return true }
        }
        if ignoreObjects { return false }
        for i in objects(inX: x0, y0, x1, y1, margin: 64) {
            let o = objects[i]
            guard o.alive, let s = o.solid else { continue }
            let ox0 = o.x - s.hw, ox1 = o.x + s.hw, oy0 = o.y - s.hh * 2, oy1 = o.y
            if cx + hw > ox0 && cx - hw < ox1 && cy + hh > oy0 && cy - hh < oy1 { return true }
        }
        return false
    }

    func region(at x: Double, _ y: Double) -> String? {
        var best: (String, Double)?
        for r in regions {
            let d = hypot(x - r.x, y - r.y)
            if d < r.r, best == nil || d / r.r < best!.1 { best = (r.name, d / r.r) }
        }
        return best?.0
    }
}

// MARK: - Sprite library

final class CRSprites {
    static let shared = CRSprites()

    let pines: [Img], leafy: [Img], autumn: [Img], birch: [Img], dead: [Img]
    let bushes: [Img], berryFull: Img, berryEmpty: Img
    let rocks: [[Img]], tufts: [Img], ashTufts: [Img], stump: Img, log: Img, mush: Img, glowMush: Img, fern: Img
    let tower: Img, smallTower: Img
    let tent: Img, ridgelineTruck: Img, rangerTruck: Img
    let sign: Img, wideSign: Img, fenceH: Img, fenceV: Img, gateClosed: Img, gateOpen: Img
    let barrel: Img, crate: Img, well: Img, lamp: Img, bench: Img, campfire: Img, flagpole: Img
    let chestClosed: Img, chestOpen: Img, bramble: Img, thicket: Img
    let heartSick: Img, heartHealed: Img
    let bed: Img, radioDesk: Img, desk: Img, lockerShut: Img, lockerOpen: Img, stove: Img, finder: Img
    let shelfGoods: Img, shelfBooks: Img, counter: Img, table: Img, plant: Img
    let page: Img, seed: Img, smallHeart: Img
    let hearts: [Img]
    var people: [String: [[Img]]] = [:]
    var portraits: [String: [Img]] = [:]
    var rollCache: [String: [[Img]]] = [:]

    private init() {
        pines = (0..<9).map { CRArt.pine(size: $0 % 3, seed: $0 * 17 + 3) }
        leafy = (0..<3).map { CRArt.leafy(seed: $0 * 31 + 5, palette: 0) }
        autumn = [CRArt.leafy(seed: 7, palette: 1), CRArt.leafy(seed: 11, palette: 2), CRArt.leafy(seed: 13, palette: 1)]
        birch = [CRArt.leafy(seed: 21, palette: 3), CRArt.leafy(seed: 23, palette: 3)]
        dead = (0..<3).map { CRArt.deadTree(seed: $0 * 13 + 1) }
        bushes = (0..<3).map { CRArt.bush(seed: $0 * 9 + 2) }
        berryFull = CRArt.bush(seed: 40, berries: hexC(0x3A4AC8))
        berryEmpty = CRArt.bush(seed: 40)
        rocks = (0..<3).map { s in (0..<3).map { CRArt.rock(size: s, seed: $0 * 7 + s) } }
        tufts = (0..<4).map { CRArt.tuft(seed: $0 + 1) }
        ashTufts = (0..<2).map { CRArt.tuft(seed: $0 + 9, color: hexC(0x6A6250)) }
        stump = CRArt.stump(); log = CRArt.log(); mush = CRArt.mushrooms(glow: false); glowMush = CRArt.mushrooms(glow: true); fern = CRArt.fern()
        tower = CRArt.tower(); smallTower = CRArt.tower(small: true)
        tent = CRArt.tent(color: hexC(0xE07A2E)); ridgelineTruck = CRArt.truck(color: hexC(0xE8E4DA), text: nil); rangerTruck = CRArt.truck(color: hexC(0x4A6A44), text: nil)
        sign = CRArt.signpost(); wideSign = CRArt.signpost(true); fenceH = CRArt.fence(vertical: false); fenceV = CRArt.fence(vertical: true)
        gateClosed = CRArt.gate(open: false); gateOpen = CRArt.gate(open: true)
        barrel = CRArt.barrel(); crate = CRArt.crate(); well = CRArt.well(); lamp = CRArt.lamppost(); bench = CRArt.bench()
        campfire = CRArt.campfire(); flagpole = CRArt.flagpole()
        chestClosed = CRArt.chest(open: false); chestOpen = CRArt.chest(open: true)
        bramble = CRArt.bramble(ember: false); thicket = CRArt.bramble(ember: true)
        heartSick = CRArt.heartwood(healed: false); heartHealed = CRArt.heartwood(healed: true)
        bed = CRArt.bed(); radioDesk = CRArt.desk(radio: true); desk = CRArt.desk(radio: false)
        lockerShut = CRArt.locker(open: false); lockerOpen = CRArt.locker(open: true); stove = CRArt.stove(); finder = CRArt.fireFinder()
        shelfGoods = CRArt.shelf(goods: true); shelfBooks = CRArt.shelf(goods: false); counter = CRArt.counter(w: 70); table = CRArt.table(); plant = CRArt.plant()
        page = CRArtFX.page(); seed = CRArtFX.heartseed(); smallHeart = CRArtFX.smallHeart()
        hearts = [CRArtFX.heart(0), CRArtFX.heart(1), CRArtFX.heart(2)]
    }

    /// Walking frames [dir][frame] for a person, cached by key.
    func person(_ key: String, _ look: CRLook) -> [[Img]] {
        if let p = people[key] { return p }
        let frames = (0..<4).map { d in (0..<4).map { CRPeople.sprite(look, dir: d, frame: $0) } }
        people[key] = frames
        return frames
    }

    /// Roll frames [dir][phase] (8 phases per full tumble).
    func rolls(_ key: String, _ look: CRLook) -> [[Img]] {
        if let r = rollCache[key] { return r }
        let r = (0..<4).map { d in (0..<8).map { CRPeople.rollBall(look, dir: d, phase: $0) } }
        rollCache[key] = r
        return r
    }

    /// Portrait frames: [neutral, blink, talk].
    func portrait(_ key: String, _ look: CRLook) -> [Img] {
        if let p = portraits[key] { return p }
        let p = [CRPeople.portrait(look, blink: false, talk: false), CRPeople.portrait(look, blink: true, talk: false), CRPeople.portrait(look, blink: false, talk: true)]
        portraits[key] = p
        return p
    }
}

// MARK: - World layout

enum CRLayout {
    static let W = 2400, H = 1800
    static let faceH = 46.0

    static let start = V2(1180, 1735)
    static let towerDoor = V2(1200, 908)
    static let towerPos = V2(1200, 900)
    static let gatePos = V2(1250, 360)
    static let cabinPos = V2(1390, 190)
    static let springPos = V2(780, 205)
    static let grovePos = V2(2085, 190)
    static let thicketPos = V2(1858, 200)
    static let campPos = V2(560, 985)
    static let millPos = V2(232, 650)
    static let cavePos = V2(430, 0)   // y comes from the cliff line
    static let silasPos = V2(1765, 835)
    static let halTowerPos = V2(2262, 1470)
    static let townPos = V2(360, 1455)
    static let storePos = V2(270, 1385)
    static let stationPos = V2(470, 1380)
    static let theoHousePos = V2(290, 1575)
    static let biscuitPos = V2(1660, 1310)
    static let secretPos = V2(1965, 1640)
    static let island = (x: 790.0, y: 792.0, rx: 38.0, ry: 22.0)
    static let islandBridge = (minX: 782.0, minY: 712.0, maxX: 799.0, maxY: 776.0)
    static let nicheX = 600.0
    static let mouths: [Double] = [430, 1560]

    static func cliffY(_ x: Double) -> Double {
        330 + 26 * sin(x / 170) + 14 * sin(x / 61 + 1) + (Noise.value(x / 40, 3, 11) - 0.5) * 10
    }

    static let paths: [[V2]] = [
        [V2(1180, 1800), V2(1180, 1620), V2(1230, 1420), V2(1190, 1200), V2(1200, 930)],
        [V2(1200, 930), V2(1080, 925), V2(950, 910)],
        [V2(950, 910), V2(880, 990), V2(760, 1025), V2(640, 1012), V2(560, 990)],
        [V2(560, 990), V2(470, 1120), V2(400, 1260), V2(360, 1400)],
        [V2(380, 1480), V2(520, 1565), V2(700, 1600), V2(950, 1680), V2(1180, 1735)],
        [V2(560, 990), V2(430, 920), V2(330, 820), V2(290, 715), V2(250, 668)],
        [V2(300, 712), V2(335, 600), V2(390, 480), V2(430, 418)],
        [V2(1200, 880), V2(1230, 700), V2(1250, 520), V2(1250, 400), V2(1252, 330), V2(1300, 250), V2(1390, 200)],
        [V2(1390, 200), V2(1150, 240), V2(950, 236), V2(850, 240)],
        [V2(1390, 200), V2(1600, 172), V2(1780, 192), V2(1900, 200), V2(2050, 192)],
        [V2(1210, 935), V2(1400, 980), V2(1580, 900), V2(1745, 845)],
        [V2(1580, 900), V2(1800, 1100), V2(2050, 1300), V2(2250, 1462)],
        [V2(1400, 980), V2(1470, 800), V2(1530, 600), V2(1560, 425)],
        // Town lanes
        [V2(240, 1440), V2(360, 1450), V2(480, 1440)], [V2(360, 1400), V2(360, 1560), V2(300, 1595)],
    ].map { chaikin($0, 3) }

    static let rivers: [(pts: [V2], hw: Double)] = [
        (chaikin([V2(780, 230), V2(765, 300), V2(760, 380), V2(735, 520), V2(718, 700)], 3), 14),
        (chaikin([V2(700, 930), V2(690, 1100), V2(632, 1300), V2(598, 1500), V2(582, 1700), V2(570, 1830)], 3), 17),
        (chaikin([V2(120, 405), V2(150, 560), V2(168, 690), V2(300, 760), V2(400, 772), V2(520, 790)], 3), 10),
    ]

    static let lakes: [(x: Double, y: Double, rx: Double, ry: Double)] = [
        (700, 830, 205, 120), (600, 770, 120, 85), (830, 875, 115, 75), (780, 210, 52, 34), (162, 690, 30, 20),
    ]

    static let clearings: [(x: Double, y: Double, r: Double)] = [
        (1200, 905, 115), (1180, 1715, 95), (360, 1460, 235), (560, 985, 75), (225, 630, 95), (1765, 835, 95),
        (2085, 205, 150), (1390, 185, 95), (780, 210, 95), (2262, 1460, 85), (1660, 1310, 45), (1965, 1640, 55),
        (1250, 360, 70), (430, 400, 55), (950, 910, 50), (790, 700, 42), (1560, 430, 55), (600, 372, 40), (512, 1048, 20),
    ]
}

// MARK: - World building

enum CRWorldGen {
    static func overworld() -> CRMap {
        let W = CRLayout.W, H = CRLayout.H
        let m = CRMap(id: "world", name: "Cinder Ridge", w: W, h: H)
        m.outside = hexC(0x1E3A24)
        let G = 8, gw = W / G + 2, gh = H / G + 2
        var waterF = [Float](repeating: -99, count: gw * gh)
        var pathF = [Float](repeating: -99, count: gw * gh)
        var ashF = [Float](repeating: -99, count: gw * gh)
        var thornF = [Float](repeating: -99, count: gw * gh)
        let cliff = (0..<W).map { CRLayout.cliffY(Double($0)) }

        for gy in 0..<gh {
            for gx in 0..<gw {
                let x = Double(gx * G), y = Double(gy * G)
                let n = (Noise.value(x / 37, y / 37, 5) - 0.5) * 10
                var wv = -99.0
                for l in CRLayout.lakes {
                    let dx = (x - l.x) / l.rx, dy = (y - l.y) / l.ry
                    wv = max(wv, (1 - (dx * dx + dy * dy).squareRoot()) * min(l.rx, l.ry))
                }
                for r in CRLayout.rivers { wv = max(wv, r.hw - polyDist(x, y, r.pts)) }
                let isl = CRLayout.island
                let di = ((x - isl.x) / isl.rx) * ((x - isl.x) / isl.rx) + ((y - isl.y) / isl.ry) * ((y - isl.y) / isl.ry)
                if di < 1.6 { wv = min(wv, (di.squareRoot() - 1) * 22 - 2) }
                waterF[gy * gw + gx] = Float(wv + n * 0.6)
                var pv = -99.0
                for p in CRLayout.paths { pv = max(pv, 10.5 - polyDist(x, y, p)) }
                pathF[gy * gw + gx] = Float(pv + (Noise.value(x / 19, y / 19, 8) - 0.5) * 4)
                let sc = hypot((x - 1990) / 1.15, y - 870)
                var av = 470 - sc + n * 4
                let gd = hypot(x - CRLayout.grovePos.x, y - CRLayout.grovePos.y)
                av = max(av, 170 - gd + n * 3)
                ashF[gy * gw + gx] = Float(av)
                thornF[gy * gw + gx] = Float(24 - abs(gd - 228) + n)
            }
        }

        @inline(__always) func bil(_ f: [Float], _ x: Int, _ y: Int) -> Double {
            let gx = x / G, gy = y / G
            let tx = Float(x - gx * G) / Float(G), ty = Float(y - gy * G) / Float(G)
            let i = gy * gw + gx
            let a = f[i] + (f[i + 1] - f[i]) * tx
            let b = f[i + gw] + (f[i + gw + 1] - f[i + gw]) * tx
            return Double(a + (b - a) * ty)
        }

        m.ground.withUnsafeMutableBufferPointer { gp in
            m.ter.withUnsafeMutableBufferPointer { tp in
                for y in 0..<H {
                    for x in 0..<W {
                        let i = y * W + x
                        let cy = cliff[x]
                        let wv = bil(waterF, x, y), pv = bil(pathF, x, y)
                        let hsh = Noise.hash(x, y, 77)
                        let r1 = Double(hsh & 0xFFFF) / 65536, r2 = Double((hsh >> 16) & 0xFFFF) / 65536
                        let fy = Double(y)
                        var t: Ter
                        var c: UInt32
                        let high = fy < cy
                        let face = !high && fy < cy + CRLayout.faceH
                        if face {
                            let k = (fy - cy) / CRLayout.faceH
                            if wv > -2 {
                                t = .fall
                                c = lerpC(hexC(0x8ACCE0), hexC(0x4A9AB8), Int(k * 200 + r1 * 40))
                            } else if let mx = CRLayout.mouths.first(where: { abs(Double(x) - $0) < 17 }), k > 0.3 {
                                let dx = (Double(x) - mx) / 17
                                let arch = 0.3 + (dx * dx) * 0.55
                                if k > arch { t = .mouth; c = lerpC(hexC(0x0E0A0A), hexC(0x2A221E), Int((1 - k) * 200)) }
                                else { t = .cliff; c = hexC(0x5E544A) }
                            } else if pv > 0 {
                                t = .stairs
                                let step = Int(fy - cy) % 6
                                c = step == 0 ? hexC(0x5E584E) : (step == 1 ? hexC(0xC0B8A8) : hexC(0x9A9284))
                                if pv < 2 { c = hexC(0x4E483E) }
                            } else {
                                t = .cliff
                                let col = Noise.value(Double(x) / 6, 0, 4)
                                var base = lerpC(hexC(0xA09280), hexC(0x3A322C), Int(pow(k, 0.85) * 256))
                                base = shade(base, 0.82 + col * 0.32)
                                let strata = Int(fy - cy + Noise.value(Double(x) / 11, 0, 4) * 6) % 9
                                if strata == 0 { base = shade(base, 0.74) } else if strata == 1 { base = lerpC(base, hexC(0xFFFFFF), 22) }
                                if Noise.hash(x, 0, 12) % 100 < 7 && k > 0.12 { base = shade(base, 0.68) }
                                if r1 > 0.94 { base = shade(base, 0.85) } else if r1 < 0.04 { base = lerpC(base, hexC(0xFFFFFF), 30) }
                                if k > 0.9 { base = lerpC(base, hexC(0x221C18), 150) }
                                if k < 0.07 { base = hexC(0xB8AA94) }
                                if k < 0.12 && Noise.white(x / 2, 1, 9) > 0.35 { base = r2 > 0.5 ? hexC(0x5A8A40) : hexC(0x4A7A36) }
                                c = base
                            }
                        } else if wv > 0 && pv > 0 {
                            t = .bridge
                            let rowp = (y / 4) % 2
                            c = (y % 4 == 0) ? hexC(0x5A3C24) : (rowp == 0 ? hexC(0xA87A4A) : hexC(0x96683E))
                            if pv < 2.2 { c = hexC(0x5E3C24) }
                            if r1 > 0.92 { c = shade(c, 0.88) }
                        } else if wv > 0 {
                            let depth = wv
                            if depth < 5 { t = .shallow } else if depth > 15 { t = .deep } else { t = .water }
                            let dk = min(1, depth / 28)
                            c = lerpC(hexC(0x62B0C0), hexC(0x22597A), Int(dk * 256))
                            if depth < 2 { c = lerpC(c, hexC(0xD8F0F0), 120) }
                            if r1 > 0.985 { c = lerpC(c, hexC(0xFFFFFF), 60) }
                        } else {
                            let ash = bil(ashF, x, y) > 0
                            let thorn = high && bil(thornF, x, y) > 0 && pv <= 1
                            let meadowN = Noise.fbm(Double(x) / 140, Double(y) / 140, 21, octaves: 2)
                            let forestN = Noise.fbm(Double(x) / 260, Double(y) / 260, 31, octaves: 2)
                            if thorn {
                                t = .thorn
                                c = r1 > 0.6 ? hexC(0x3A2420) : (r1 > 0.2 ? hexC(0x2A1C1A) : hexC(0x4E2A22))
                                if r2 > 0.985 { c = hexC(0xE0682A) } else if r2 > 0.97 { c = hexC(0x8E2E22) }
                            } else if pv > 0 {
                                t = .path
                                let inTown = hypot(Double(x) - CRLayout.townPos.x, fy - CRLayout.townPos.y) < 200
                                var base = lerpC(hexC(0xA8865A), hexC(0x977650), Int(Noise.value(Double(x) / 7, fy / 7, 3) * 256))
                                if inTown { base = lerpC(base, hexC(0xB89A70), 70) }
                                if ash { base = lerpC(base, hexC(0x6A625A), 150) }
                                if pv < 1.6 { base = shade(base, 0.86) }
                                if r1 > 0.975 { base = hexC(0xC8B494) } else if r1 < 0.02 { base = hexC(0x7A6448) }
                                if pv < 1.2 && r2 > 0.55 { base = high ? hexC(0x5E9046) : hexC(0x5A9242) }
                                c = base
                            } else if wv > -5 {
                                t = .sand
                                c = lerpC(hexC(0xC8B48A), hexC(0x9E9070), Int((wv + 5) / 5 * 220))
                                if r1 > 0.95 { c = shade(c, 0.9) }
                            } else if ash {
                                t = .ash
                                let av = Noise.value(Double(x) / 11, fy / 11, 41)
                                c = lerpC(hexC(0x6A645C), hexC(0x46403A), Int(av * 256))
                                if r1 > 0.94 { c = hexC(0x2E2A28) } else if r1 < 0.03 { c = hexC(0x9A948A) }
                                if r2 > 0.9985 { c = hexC(0xE0682A) }
                                let edge = bil(ashF, x, y)
                                if edge < 14 && r2 < 0.5 { c = lerpC(c, hexC(0x5E7A3E), 120) }
                            } else {
                                // Grass, meadow or forest floor
                                let fk = (forestN - 0.45) * 4
                                var base: UInt32
                                if high {
                                    base = lerpC(hexC(0x5C8E48), hexC(0x6E9C50), Int(meadowN * 256))
                                } else {
                                    base = lerpC(hexC(0x4E8A3A), hexC(0x66A046), Int(meadowN * 256))
                                }
                                if fk > 0 { base = lerpC(base, hexC(0x3A6430), Int(min(1, fk) * 200)) }
                                t = fk > 0.5 ? .forest : .grass
                                if meadowN > 0.62 && fk < 0.2 {
                                    t = .meadow
                                    base = lerpC(base, hexC(0x8CB654), Int((meadowN - 0.62) * 900))
                                    if r2 > 0.994 {
                                        let fl: [UInt32] = [hexC(0xF4F0E0), hexC(0xF8D850), hexC(0xB890E8), hexC(0xF08AA8), hexC(0xF0A040)]
                                        base = fl[Int(r1 * 5) % 5]
                                    }
                                }
                                if r1 > 0.9 { base = shade(base, 0.86) } else if r1 < 0.06 { base = lerpC(base, hexC(0xC8E890), 60) }
                                if t == .forest && r2 > 0.97 { base = hexC(0x6A5A34) }
                                c = base
                            }
                            if t != .thorn && !face && wv <= 0 {
                                // Shadow cast by the cliff onto the lowland just below it.
                                let below = fy - (cy + CRLayout.faceH)
                                if below >= 0 && below < 12 { c = shade(c, 0.55 + below * 0.0375) }
                            }
                        }
                        if high && t == .grass { t = .plateau }
                        tp[i] = t.rawValue
                        gp[i] = c
                    }
                }
            }
        }

        m.regions = [
            ("Lookout Tower Nine", 1200, 900, 160), ("Mirror Lake", 700, 840, 280), ("Pinecrest", 360, 1460, 240),
            ("Cinder Ridge Trailhead", 1180, 1700, 140), ("The Old Sawmill", 225, 640, 130), ("Fernhollow Bluffs", 430, 440, 110),
            ("The Scorch", 1990, 870, 420), ("Ridgeline Survey Camp", 1765, 835, 110), ("Moonspring", 780, 210, 120),
            ("The High Ridge", 1300, 220, 260), ("The Heartwood", 2085, 190, 200), ("Tower Four", 2262, 1470, 120),
        ]
        placeObjects(m, cliff: cliff, waterF: waterF, pathF: pathF, ashF: ashF, thornF: thornF, gw: gw, G: G)
        m.rebuildBuckets()
        return m
    }

    private static func placeObjects(_ m: CRMap, cliff: [Double], waterF: [Float], pathF: [Float], ashF: [Float], thornF: [Float], gw: Int, G: Int) {
        let S = CRSprites.shared
        func field(_ f: [Float], _ x: Double, _ y: Double) -> Double {
            let gx = Int(x) / G, gy = Int(y) / G
            guard gx >= 0, gy >= 0, gx < gw, (gy + 1) * gw + gx + 1 < f.count else { return -99 }
            return Double(f[gy * gw + gx])
        }
        func clear(_ x: Double, _ y: Double, _ pad: Double = 0) -> Bool {
            for c in CRLayout.clearings where hypot(x - c.x, y - c.y) < c.r + pad { return false }
            return true
        }
        var n = 0
        func add(_ o: CRObj) { m.objects.append(o); n += 1 }

        // Buildings and landmarks
        let L = CRLayout.self
        let tw = CRObj("tower9", .tower, L.towerPos.x, L.towerPos.y + 8, img: S.tower, solid: (32, 7))
        tw.windows = [(12, 17, 52, 18)]
        tw.light = (70, hexC(0xFFD890))
        add(tw)
        let td = CRObj("door.tower", .door, L.towerDoor.x, L.towerDoor.y + 6)
        td.target = ("tower", 112, 132)
        add(td)

        let store = CRArt.cabin(w: 116, roof: hexC(0x8E3A2C), doorX: 52, windows: [14, 88], seed: 2, sign: "GENERAL STORE", porch: true)
        addBuilding(m, "store", store, L.storePos, target: ("store", 128, 118))
        let station = CRArt.cabin(w: 104, roof: hexC(0x3E5E44), wall: hexC(0x8A6A48), doorX: 46, windows: [12, 78], seed: 3, sign: "RANGERS")
        addBuilding(m, "station", station, L.stationPos, target: ("station", 128, 118))
        let theo = CRArt.cabin(w: 84, roof: hexC(0x4A5A7A), doorX: 36, windows: [10, 60], seed: 4)
        addBuilding(m, "theohouse", theo, L.theoHousePos, target: nil)
        addBuilding(m, "house2", CRArt.cabin(w: 78, roof: hexC(0x7A5A3A), doorX: 30, windows: [8, 56], seed: 5), V2(170, 1500), target: nil)
        addBuilding(m, "house3", CRArt.cabin(w: 80, roof: hexC(0x6A3A4A), doorX: 34, windows: [8, 58], chimney: false, seed: 6), V2(510, 1540), target: nil)
        let mill = CRArt.cabin(w: 120, wallH: 40, roofH: 44, roof: hexC(0x5A4A3E), wall: hexC(0x8A6440), doorX: 56, windows: [16, 92], chimney: false, seed: 7, sign: "SAWMILL")
        addBuilding(m, "mill", mill, L.millPos, target: nil)
        let wheel = CRObj("wheel", .wheel, L.millPos.x - 70, L.millPos.y + 2, solid: (16, 6))
        add(wheel)
        let elena = CRArt.cabin(w: 90, roof: hexC(0x4A6A3A), wall: hexC(0x7A5A3A), doorX: 40, windows: [12, 66], seed: 8)
        addBuilding(m, "elena", elena, L.cabinPos, target: ("cabin", 112, 104))
        let halT = CRObj("tower4", .tower, L.halTowerPos.x, L.halTowerPos.y, img: S.smallTower, solid: (22, 6))
        halT.windows = [(9, 12, 32, 10)]
        add(halT)

        // Trailhead
        add(CRObj("truck.ranger", .prop, 1120, 1760, img: S.rangerTruck, solid: (28, 8)))
        let th = CRObj("sign.trail", .sign, 1232, 1730, img: S.wideSign, solid: (12, 3))
        th.text = "CINDER RIDGE NATIONAL FOREST\nLookout Tower Nine: 1.2 mi north\nPinecrest: 2 mi west  ·  Pack it in, pack it out."
        add(th)

        // Tower clearing details
        add(CRObj("woodpile", .prop, 1268, 915, img: S.log, solid: (20, 5)))
        let sgT = CRObj("sign.tower", .sign, 1150, 965, img: S.sign, solid: (6, 3))
        sgT.text = "LOOKOUT TOWER NINE\nElev. 6,212 ft. Staffed June to October."
        add(sgT)
        let br = CRObj("bramble.tower", .bramble, 1095, 927, img: S.bramble, solid: (13, 8))
        br.hp = 1
        add(br)
        let br2 = CRObj("bramble.tower2", .bramble, 1073, 922, img: S.bramble, solid: (13, 8)); br2.hp = 1; add(br2)

        // Campsite
        add(CRObj("tent.camp", .prop, L.campPos.x - 34, L.campPos.y - 14, img: S.tent, solid: (20, 7)))
        let cf = CRObj("fire.camp", .campfire, L.campPos.x + 12, L.campPos.y + 10, img: S.campfire, solid: (9, 3))
        cf.light = (60, hexC(0xFFA040))
        add(cf)
        add(CRObj("log.camp", .prop, L.campPos.x + 40, L.campPos.y + 22, img: S.log, solid: (20, 5)))

        // Lake dock area / Abe
        add(CRObj("bench.lake", .prop, 985, 870, img: S.bench, solid: (14, 3)))

        // Town details
        let well = CRObj("well", .prop, 398, 1482, img: S.well, solid: (13, 6))
        well.text = "An old stone well. A coin glints far below."
        add(well)
        for (i, p) in [V2(300, 1430), V2(430, 1430), V2(330, 1525), V2(430, 1505)].enumerated() {
            let l = CRObj("lamp.\(i)", .lamp, p.x, p.y, img: S.lamp, solid: (3, 2))
            l.light = (54, hexC(0xFFD080))
            add(l)
        }
        add(CRObj("barrel.1", .prop, 215, 1400, img: S.barrel, solid: (6, 4)))
        add(CRObj("barrel.2", .prop, 330, 1398, img: S.barrel, solid: (6, 4)))
        add(CRObj("crate.1", .prop, 345, 1404, img: S.crate, solid: (7, 4)))
        add(CRObj("bench.town", .prop, 448, 1478, img: S.bench, solid: (14, 3)))
        let flag = CRObj("flag", .flag, 535, 1392, img: S.flagpole, solid: (3, 2))
        add(flag)
        let sgTown = CRObj("sign.town", .sign, 470, 1290, img: S.sign, solid: (6, 3))
        sgTown.text = "PINECREST  ·  Pop. 212\nHome of the Fourth of July Pie Social."
        add(sgTown)
        for i in 0..<9 { add(CRObj("fence.t\(i)", .prop, 150 + Double(i) * 17, 1620, img: S.fenceH, solid: (9, 3))) }

        // Mill area
        add(CRObj("crate.mill", .prop, 310, 690, img: S.crate, solid: (7, 4)))
        add(CRObj("log.mill1", .prop, 330, 655, img: S.log, solid: (20, 5)))
        add(CRObj("log.mill2", .prop, 336, 667, img: S.log, solid: (20, 5)))

        // Cave sign and mouth
        let caveY = CRLayout.cliffY(430) + CRLayout.faceH
        let cd = CRObj("door.cave", .door, 430, caveY + 4)
        cd.target = ("cave", 456, 464)
        add(cd)
        let sgC = CRObj("sign.cave", .sign, 470, caveY + 22, img: S.sign, solid: (6, 3))
        sgC.text = "FERNHOLLOW CAVE\nUnstable passages. Enter at your own risk."
        add(sgC)

        // Gate to the ridge
        let gate = CRObj("gate", .gate, L.gatePos.x, CRLayout.cliffY(L.gatePos.x) + 4, img: S.gateClosed, solid: (28, 6))
        add(gate)

        // Moonspring
        let sp = CRObj("spring", .spring, L.springPos.x, L.springPos.y + 46)
        sp.light = (70, hexC(0x90E0FF))
        add(sp)

        // Heartwood and the ember thicket
        let hw = CRObj("heartwood", .heartwood, L.grovePos.x, L.grovePos.y + 60, img: S.heartSick, solid: (34, 12))
        hw.light = (110, hexC(0xFF8040))
        add(hw)
        let tk = CRObj("thicket", .thicket, L.thicketPos.x, L.thicketPos.y + 14, img: S.thicket, solid: (16, 20))
        tk.light = (40, hexC(0xFF7030))
        add(tk)
        for dy in [-24.0, 24.0] {
            let t2 = CRObj("thicket.\(Int(dy))", .thicket, L.thicketPos.x + 4, L.thicketPos.y + 14 + dy, img: S.thicket, solid: (16, 14))
            add(t2)
        }

        // Silas's survey camp
        add(CRObj("tent.silas", .prop, L.silasPos.x - 40, L.silasPos.y - 10, img: CRArt.tent(color: hexC(0xE8D070)), solid: (20, 7)))
        add(CRObj("truck.silas", .prop, L.silasPos.x + 50, L.silasPos.y + 10, img: S.ridgelineTruck, solid: (28, 8)))
        add(CRObj("crate.silas", .prop, L.silasPos.x + 5, L.silasPos.y - 20, img: S.crate, solid: (7, 4)))
        let sgS = CRObj("sign.silas", .sign, L.silasPos.x - 60, L.silasPos.y + 40, img: S.sign, solid: (6, 3))
        sgS.text = "RIDGELINE TIMBER CO.\nSurvey in progress. Authorized personnel only."
        add(sgS)

        // The Old Cinder Mine, boarded up
        let mineY = CRLayout.cliffY(1560) + CRLayout.faceH
        let md = CRObj("door.mine", .door, 1560, mineY + 4)
        md.target = ("mine", CinderRidge.mineEntrance.x, CinderRidge.mineEntrance.y - 6)
        add(md)
        let boards = CRObj("boards.mine", .boards, 1560, mineY + 2, solid: (16, 5))
        add(boards)
        let sgM = CRObj("sign.mine", .sign, 1600, mineY + 24, img: S.sign, solid: (6, 3))
        sgM.text = "OLD CINDER MINE\nClosed 1961. Danger: unstable shafts."
        add(sgM)
        // Mirror Lake island: a raised footbridge and a target to knock it down
        add(CRObj("drawbridge", .drawbridge, 790, 778))
        let tb = CRObj("target.bridge", .target, 806, 786)
        add(tb)
        add(CRObj("chest.island", .chest, 780, 798, img: S.chestClosed, solid: (9, 4)))
        // A crack high in the cliff west of the falls
        let nicheY = CRLayout.cliffY(CRLayout.nicheX)
        add(CRObj("target.niche", .target, CRLayout.nicheX, nicheY + 26))
        let ns = CRObj("seed.niche", .seed, CRLayout.nicheX, nicheY + CRLayout.faceH + 14, img: S.seed)
        ns.alive = false
        add(ns)
        // Priya's lost locket
        add(CRObj("locket", .locket, CinderRidge.locketSpot.x, CinderRidge.locketSpot.y))

        // Waterfall overlay object (for mist particles and sound)
        let wf = CRObj("waterfall", .waterfall, 762, CRLayout.cliffY(762) + CRLayout.faceH)
        add(wf)

        // Berry bushes (heal)
        for (i, p) in [V2(1290, 860), V2(880, 1060), V2(455, 1035), V2(330, 610), V2(1460, 250), V2(1640, 960), V2(910, 270), V2(560, 1380)].enumerated() {
            add(CRObj("berry.\(i)", .berry, p.x, p.y, img: S.berryFull, solid: (9, 4)))
        }

        // Signs around the world
        let sgL = CRObj("sign.lake", .sign, 1000, 960, img: S.sign, solid: (6, 3))
        sgL.text = "MIRROR LAKE\nNo swimming after dark. (Seriously.)"
        add(sgL)
        let sgR = CRObj("sign.ridge", .sign, 1290, 420, img: S.sign, solid: (6, 3))
        sgR.text = "HIGH RIDGE TRAIL\nGate locked by order of the Forest Service."
        add(sgR)
        let sgH = CRObj("sign.hal", .sign, 2200, 1440, img: S.sign, solid: (6, 3))
        sgH.text = "LOOKOUT TOWER FOUR\nStaffed by H. Okafor. Knock loud, he's usually got headphones on."
        add(sgH)

        // Secret grove: a heartseed behind brambles
        for (i, off) in [(-30.0, -10.0), (-30.0, 12.0), (30.0, -10.0), (30.0, 12.0), (0.0, -36.0), (0.0, 34.0), (-16.0, 30.0), (16.0, 30.0), (-16.0, -32.0), (16.0, -32.0)].enumerated() {
            let b = CRObj("bramble.secret\(i)", .bramble, L.secretPos.x + off.0, L.secretPos.y + off.1, img: S.bramble, solid: (13, 8))
            b.hp = 1
            add(b)
        }
        add(CRObj("seed.secret", .seed, L.secretPos.x, L.secretPos.y + 4, img: S.seed))

        // Nature: trees on a jittered grid
        var rng = SeededRNG(2024)
        let cell = 22.0
        var gy = 0.0
        while gy < Double(CRLayout.H) + cell {
            var gx = 0.0
            while gx < Double(CRLayout.W) + cell {
                let x = gx + Double.random(in: 0..<cell, using: &rng), y = gy + Double.random(in: 0..<cell, using: &rng)
                gx += cell
                guard x > 4, y > 8, x < Double(CRLayout.W - 4), y < Double(CRLayout.H - 2) else { continue }
                let xi = Int(x)
                let cy = cliff[min(CRLayout.W - 1, xi)]
                let high = y < cy
                if !high && y < cy + CRLayout.faceH + 10 { continue }
                if high && y > cy - 6 { continue }
                let wv = field(waterF, x, y), pv = field(pathF, x, y)
                if wv > -12 || pv > -9 { continue }
                if high && field(thornF, x, y) > -8 { continue }
                guard clear(x, y) else { continue }
                let ash = field(ashF, x, y) > 0
                let dens = Noise.fbm(x / 260, y / 260, 31, octaves: 2)
                let edge = min(x, y, Double(CRLayout.W) - x, Double(CRLayout.H) - y)
                var p = (dens - 0.30) * 2.4
                if edge < 90 { p = 1 }
                if ash { p *= 0.55 }
                let r = Double.random(in: 0..<1, using: &rng)
                if r > p {
                    // Undergrowth in the gaps
                    let u = Double.random(in: 0..<1, using: &rng)
                    if u < 0.05 && !ash {
                        let b = CRObj("bush.\(n)", .bush, x, y, img: S.bushes[n % 3], solid: (9, 4))
                        add(b)
                    } else if u < 0.08 {
                        let s = Int.random(in: 0..<3, using: &rng)
                        add(CRObj("rock.\(n)", .rock, x, y, img: S.rocks[s][n % 3], solid: s == 0 ? nil : (Double(s == 1 ? 9 : 14), Double(s == 1 ? 4 : 6))))
                    } else if u < 0.2 {
                        let t = CRObj("tuft.\(n)", .tuft, x, y, img: ash ? S.ashTufts[n % 2] : S.tufts[n % 4])
                        t.sway = 1
                        add(t)
                    } else if u < 0.24 && dens > 0.45 && !ash {
                        add(CRObj("fern.\(n)", .fern, x, y, img: S.fern))
                    } else if u < 0.25 && !ash {
                        add(CRObj("mush.\(n)", .mushroom, x, y, img: S.mush))
                    } else if u < 0.262 {
                        add(CRObj("stump.\(n)", .prop, x, y, img: S.stump, solid: (8, 4)))
                    }
                    continue
                }
                if ash {
                    let t = CRObj("dead.\(n)", .deadTree, x, y, img: S.dead[n % 3], solid: (4, 3))
                    add(t)
                    continue
                }
                var img: Img
                let kind = Double.random(in: 0..<1, using: &rng)
                if high || kind < 0.66 { img = S.pines[Int.random(in: 0..<9, using: &rng)] }
                else if kind < 0.88 { img = S.leafy[Int.random(in: 0..<3, using: &rng)] }
                else if kind < 0.95 { img = S.autumn[Int.random(in: 0..<3, using: &rng)] }
                else { img = S.birch[Int.random(in: 0..<2, using: &rng)] }
                let t = CRObj("tree.\(n)", .tree, x, y, img: img, solid: (5, 3))
                t.flip = Bool.random(using: &rng)
                t.sway = 1
                add(t)
            }
            gy += cell
        }
        // Extra tufts in meadows for cutting
        for _ in 0..<500 {
            let x = Double.random(in: 40..<Double(CRLayout.W - 40), using: &rng), y = Double.random(in: 40..<Double(CRLayout.H - 40), using: &rng)
            let t = m.terAt(Int(x), Int(y))
            guard t == .meadow || t == .grass || t == .plateau else { continue }
            if field(pathF, x, y) > -6 { continue }
            let o = CRObj("tuft.m\(n)", .tuft, x, y, img: S.tufts[n % 4])
            o.sway = 1
            add(o)
        }
    }

    private static func addBuilding(_ m: CRMap, _ id: String, _ b: CRArt.Building, _ pos: V2, target: (String, Double, Double)?) {
        let o = CRObj(id, .building, pos.x, pos.y, img: b.img, solid: (Double(b.img.w) / 2 - 4, Double(b.footH) / 2))
        o.windows = b.windows
        o.light = (60, hexC(0xFFC870))
        m.objects.append(o)
        let doorX = pos.x - Double(b.img.w) / 2 + Double(b.door.x)
        let d = CRObj("door.\(id)", .door, doorX, pos.y + 3)
        if let target { d.target = (target.0, target.1, target.2) } else { d.text = "locked" }
        m.objects.append(d)
    }

    // MARK: Interiors

    /// Builds a room from a layout. '#' wall top, 'W' wall face, 'w' wall face with window, '.' floor, 'D' door gap.
    static func room(id: String, name: String, layout: [String], floor: UInt32, wall: UInt32, sky: UInt32 = hexC(0x8AC0E0)) -> CRMap {
        let T = 16
        let rows = layout.count, cols = layout[0].count
        let m = CRMap(id: id, name: name, w: cols * T, h: rows * T)
        m.interior = true
        m.outside = hexC(0x0C0A0C)
        let grid = layout.map { Array($0) }
        for y in 0..<m.h {
            for x in 0..<m.w {
                let ch = grid[y / T][x / T]
                let r = Noise.white(x, y, 5)
                var c: UInt32, t: Ter
                switch ch {
                case ".", "D":
                    t = .floor
                    let board = (y / 6)
                    let seamX = (x + board * 23) % 48 == 0
                    c = lerpC(floor, shade(floor, 0.85), Int(Noise.white(x / 48 + board * 7, board, 3) * 256))
                    if y % 6 == 0 || seamX { c = shade(floor, 0.62) }
                    if r > 0.96 { c = shade(c, 0.9) }
                    if ch == "D" { c = lerpC(c, hexC(0x000000), 60) }
                case "W", "w":
                    t = .wall
                    let ly = y % T + (y / T) * T
                    let rowp = ly % 6
                    c = rowp == 0 ? shade(wall, 0.6) : (rowp == 1 ? lerpC(wall, hexC(0xFFFFFF), 40) : wall)
                    if ch == "w" {
                        let lx = x % T, wy = y % T
                        if lx >= 2 && lx < 14 && wy >= 3 && wy < 14 && (y / T) == 1 {
                            c = lerpC(sky, hexC(0xFFFFFF), Int(Double(wy) * 6))
                            if wy > 10 { c = hexC(0x3E6A44) }
                            if lx == 2 || lx == 13 || wy == 3 { c = hexC(0xE0C898) }
                        }
                    }
                    // Baseboard where the wall meets the floor
                    let below = (y / T + 1) < rows ? grid[y / T + 1][x / T] : "#"
                    if below == "." && y % T >= T - 3 { c = shade(wall, 0.45) }
                default:
                    t = .wall
                    c = (x + y) % 2 == 0 ? hexC(0x2A1E18) : hexC(0x241A14)
                    if Noise.white(x, y, 9) > 0.9 { c = hexC(0x3A2A20) }
                }
                m.ground[y * m.w + x] = c
                m.ter[y * m.w + x] = t.rawValue
            }
        }
        // Soft shadow along the base of the top wall
        for y in 0..<m.h {
            for x in 0..<m.w where m.terAt(x, y) == .floor {
                if y >= 3 * T && y < 3 * T + 6 { m.ground[y * m.w + x] = shade(m.ground[y * m.w + x], 0.7 + Double(y - 3 * T) * 0.05) }
            }
        }
        return m
    }

    static func towerRoom() -> CRMap {
        let m = room(id: "tower", name: "Tower Nine", layout: [
            "##############",
            "#wwwwwwwwwwww#",
            "#wwwwwwwwwwww#",
            "#............#",
            "#............#",
            "#............#",
            "#............#",
            "#............#",
            "#............#",
            "######DD######",
        ], floor: hexC(0xC49A68), wall: hexC(0xD8C098))
        let S = CRSprites.shared
        m.objects.append(CRObj("finder", .finder, 112, 100, img: S.finder, solid: (14, 6)))
        m.objects.append(CRObj("radio", .radio, 46, 66, img: S.radioDesk, solid: (19, 6)))
        m.objects.append(CRObj("bed", .bed, 190, 112, img: S.bed, solid: (13, 18)))
        m.objects.append(CRObj("locker", .locker, 194, 66, img: S.lockerShut, solid: (10, 5)))
        m.objects.append(CRObj("stove", .stove, 30, 126, img: S.stove, solid: (9, 5)))
        m.objects.append(CRObj("telescope", .telescope, 82, 62, solid: (6, 3)))
        let fb = CRObj("floorboard", .floorboard, 150, 132)
        m.objects.append(fb)
        let d = CRObj("door.out", .door, 112, 156)
        d.target = ("world", -1, -1)
        m.objects.append(d)
        m.rebuildBuckets()
        return m
    }

    static func storeRoom() -> CRMap {
        let m = room(id: "store", name: "Marge's General Store", layout: [
            "################",
            "#WWWWWWWWWWWWWW#",
            "#WWwWWWWWWWWwWW#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#######DD#######",
        ], floor: hexC(0xB88A58), wall: hexC(0xC09060))
        let S = CRSprites.shared
        m.objects.append(CRObj("shelf.1", .shelf, 40, 66, img: S.shelfGoods, solid: (21, 5)))
        m.objects.append(CRObj("shelf.2", .shelf, 216, 66, img: S.shelfGoods, solid: (21, 5)))
        m.objects.append(CRObj("counter", .prop, 128, 88, img: S.counter, solid: (35, 6)))
        m.objects.append(CRObj("barrel.s", .prop, 30, 120, img: S.barrel, solid: (6, 4)))
        m.objects.append(CRObj("crate.s", .prop, 222, 124, img: S.crate, solid: (7, 4)))
        m.objects.append(CRObj("plant.s", .prop, 236, 96, img: S.plant, solid: (6, 3)))
        let d = CRObj("door.out", .door, 128, 140)
        d.target = ("world", -1, -1)
        m.objects.append(d)
        m.rebuildBuckets()
        return m
    }

    static func stationRoom() -> CRMap {
        let m = room(id: "station", name: "Ranger Station", layout: [
            "################",
            "#WWWWWWWWWWWWWW#",
            "#WwWWWWWWWWWWwW#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#..............#",
            "#######DD#######",
        ], floor: hexC(0xA89070), wall: hexC(0x8E9E7A))
        let S = CRSprites.shared
        m.objects.append(CRObj("desk.st", .desk, 128, 82, img: S.desk, solid: (19, 6)))
        m.objects.append(CRObj("shelf.st", .shelf, 40, 66, img: S.shelfBooks, solid: (21, 5)))
        m.objects.append(CRObj("plant.st", .prop, 228, 70, img: S.plant, solid: (6, 3)))
        m.objects.append(CRObj("table.st", .prop, 210, 120, img: S.table, solid: (13, 5)))
        let d = CRObj("door.out", .door, 128, 140)
        d.target = ("world", -1, -1)
        m.objects.append(d)
        m.rebuildBuckets()
        return m
    }

    static func cabinRoom() -> CRMap {
        let m = room(id: "cabin", name: "Elena's Cabin", layout: [
            "##############",
            "#WWWWWWWWWWWW#",
            "#WwWWWWWWWWwW#",
            "#............#",
            "#............#",
            "#............#",
            "#............#",
            "######DD######",
        ], floor: hexC(0xA88058), wall: hexC(0x8E6A48))
        let S = CRSprites.shared
        m.objects.append(CRObj("bed.c", .prop, 196, 96, img: S.bed, solid: (13, 18)))
        m.objects.append(CRObj("desk.c", .desk, 50, 66, img: S.desk, solid: (19, 6)))
        m.objects.append(CRObj("stove.c", .prop, 120, 64, img: S.stove, solid: (9, 5)))
        m.objects.append(CRObj("table.c", .prop, 104, 104, img: S.table, solid: (13, 5)))
        m.objects.append(CRObj("plant.c", .prop, 24, 104, img: S.plant, solid: (6, 3)))
        let d = CRObj("door.out", .door, 112, 124)
        d.target = ("world", -1, -1)
        m.objects.append(d)
        m.rebuildBuckets()
        return m
    }

    // MARK: Fernhollow Cave

    static let caveLayout: [String] = [
        "################################################",
        "####.......#######################.......#######",
        "###....k....#####################...c.....######",
        "###.........####.......g.....####.........######",
        "####.......####...............###..s......######",
        "#####..s..####......~~~~......####.......#######",
        "######...####......~~~~~~.....#####.....########",
        "######...###.......~~~~~~......####....#########",
        "#######...#...g.....~~~~.......###....##########",
        "########.......................##....###########",
        "#########.......####.......s........############",
        "##########.....######...............############",
        "###########...########.............#############",
        "###########...#########...g.......bbb###########",
        "##########....##########.........###..##########",
        "#########.....###########.......####.h##########",
        "########..s....##########.......################",
        "#######.........#########...s...################",
        "######....g......#######.........###############",
        "######...........#######.........#....l#########",
        "#######.........########..........b....#########",
        "########.......#########.....s........##########",
        "#########.....##########...............#########",
        "##########...###########.........###...#########",
        "##########...####################.....g#########",
        "##########.........#############......##########",
        "###########..........##########......###########",
        "#############..........#######......############",
        "################.........................#######",
        "##############..............E............#######",
        "################################################",
    ]

    static func cave() -> CRMap {
        let T = 16
        let grid = caveLayout.map { Array($0) }
        let rows = grid.count, cols = grid[0].count
        let m = CRMap(id: "cave", name: "Fernhollow Cave", w: cols * T, h: rows * T)
        m.dark = true
        m.interior = true
        m.outside = hexC(0x08070A)
        func cellAt(_ x: Int, _ y: Int) -> Character {
            let cx = (x / T).clamped(0, cols - 1), cy = (y / T).clamped(0, rows - 1)
            return grid[cy][cx]
        }
        for y in 0..<m.h {
            for x in 0..<m.w {
                // Wobble the lookup so walls come out organic instead of blocky.
                let ox = Int((Noise.value(Double(x) / 9, Double(y) / 9, 61) - 0.5) * 10)
                let oy = Int((Noise.value(Double(x) / 9, Double(y) / 9, 62) - 0.5) * 10)
                let ch = cellAt(x + ox, y + oy)
                let r = Noise.white(x, y, 3)
                var t: Ter, c: UInt32
                if ch == "#" {
                    t = .caveWall
                    // Face shading: walls with floor just below look like a vertical face.
                    let below = cellAt(x + ox, y + oy + 10)
                    if below != "#" {
                        let k = Double((y + oy) % T) / Double(T)
                        c = lerpC(hexC(0x5A4E48), hexC(0x2E2826), Int(k * 256))
                        if (y + Int(Noise.value(Double(x) / 6, 0, 2) * 3)) % 5 == 0 { c = shade(c, 0.8) }
                    } else {
                        c = lerpC(hexC(0x241E1C), hexC(0x2E2724), Int(Noise.value(Double(x) / 8, Double(y) / 8, 4) * 256))
                    }
                    if r > 0.97 { c = shade(c, 1.2) }
                } else if ch == "~" {
                    t = .water
                    c = lerpC(hexC(0x1E4A5A), hexC(0x2E6A7A), Int(Noise.value(Double(x) / 6, Double(y) / 6, 8) * 256))
                } else {
                    t = .caveFloor
                    c = lerpC(hexC(0x4A3E36), hexC(0x5A4C42), Int(Noise.value(Double(x) / 10, Double(y) / 10, 6) * 256))
                    if r > 0.95 { c = hexC(0x3A302A) } else if r < 0.03 { c = hexC(0x6E6056) }
                    if Noise.value(Double(x) / 30, Double(y) / 30, 13) > 0.7 && r > 0.6 { c = lerpC(c, hexC(0x3E5A30), 90) }
                }
                m.ground[y * m.w + x] = c
                m.ter[y * m.w + x] = t.rawValue
            }
        }
        let S = CRSprites.shared
        var n = 0
        for (gy, row) in grid.enumerated() {
            for (gx, ch) in row.enumerated() {
                let x = Double(gx * T + T / 2), y = Double(gy * T + T / 2)
                switch ch {
                case "g":
                    let o = CRObj("glow.\(n)", .mushroom, x, y + 6, img: S.glowMush)
                    o.light = (46, hexC(0x60E0D0))
                    m.objects.append(o)
                case "k":
                    let o = CRObj("chest.key", .chest, x, y + 8, img: S.chestClosed, solid: (9, 4))
                    m.objects.append(o)
                case "c":
                    m.objects.append(CRObj("chest.lure", .chest, x, y + 8, img: S.chestClosed, solid: (9, 4)))
                case "l":
                    m.objects.append(CRObj("chest.page", .chest, x, y + 8, img: S.chestClosed, solid: (9, 4)))
                case "h":
                    m.objects.append(CRObj("seed.cave", .seed, x, y + 6, img: S.seed))
                case "b":
                    let b = CRObj("bramble.cave\(n)", .bramble, x, y + 8, img: S.bramble, solid: (13, 8))
                    b.hp = 1
                    m.objects.append(b)
                case "E":
                    let d = CRObj("door.out", .door, x, y + 8)
                    d.target = ("world", -1, -1)
                    m.objects.append(d)
                default: break
                }
                n += 1
            }
        }
        // Scatter rocks and mushrooms
        var rng = SeededRNG(99)
        for i in 0..<70 {
            let x = Double.random(in: 20..<Double(m.w - 20), using: &rng), y = Double.random(in: 20..<Double(m.h - 20), using: &rng)
            guard m.terAt(Int(x), Int(y)) == .caveFloor, !m.terAt(Int(x), Int(y) - 14).solid else { continue }
            if i % 3 == 0 {
                let o = CRObj("cglow.\(i)", .mushroom, x, y, img: S.glowMush)
                o.light = (34, hexC(0x60E0D0))
                m.objects.append(o)
            } else {
                m.objects.append(CRObj("crock.\(i)", .rock, x, y, img: S.rocks[i % 2][i % 3], solid: i % 2 == 0 ? nil : (9, 4)))
            }
        }
        m.rebuildBuckets()
        return m
    }

    /// Spawn markers in the cave layout ('s').
    static func caveSpawns() -> [V2] {
        var out: [V2] = []
        for (gy, row) in caveLayout.enumerated() {
            for (gx, ch) in row.enumerated() where ch == "s" { out.append(V2(Double(gx * 16 + 8), Double(gy * 16 + 8))) }
        }
        return out
    }
}
