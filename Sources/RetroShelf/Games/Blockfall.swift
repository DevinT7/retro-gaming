import Foundation

/// Falling-block line clearer with hold, ghost piece and gem bonuses.
final class Blockfall: NativeGame {
    enum State { case title, playing, clearing, over }
    struct Piece { var kind: Int; var cells: [(Int, Int)]; var x: Int; var y: Int; var gem: Int }

    static let cols = 10, rows = 20, cell = 11
    static let bx = 105, by = 10
    static let shapes: [[(Int, Int)]] = [
        [(0, 1), (1, 1), (2, 1), (3, 1)],   // I
        [(0, 0), (1, 0), (0, 1), (1, 1)],   // O
        [(1, 0), (0, 1), (1, 1), (2, 1)],   // T
        [(1, 0), (2, 0), (0, 1), (1, 1)],   // S
        [(0, 0), (1, 0), (1, 1), (2, 1)],   // Z
        [(0, 0), (0, 1), (1, 1), (2, 1)],   // J
        [(2, 0), (0, 1), (1, 1), (2, 1)],   // L
    ]
    static let sizes = [4, 2, 3, 3, 3, 3, 3]
    static let colors: [UInt32] = [C(0x2CE8F5), C(0xFEE761), C(0xB55088), C(0x63C74D), C(0xE43B44), C(0x0099DB), C(0xF77622)]

    let ctx: GameContext
    var board = [Int](repeating: -1, count: cols * rows)   // color index, -1 empty, +100 = gem
    var state: State = .title
    var piece: Piece?
    var queue: [Int] = []
    var hold: Int?
    var holdUsed = false
    var gravityTimer = 0
    var lockTimer = 0
    var lockResets = 0
    var das = 0
    var score = 0, lines = 0, level = 1
    var clearingRows: [Int] = []
    var clearTimer = 0
    var shake = 0
    var particles = Particles()
    var overTimer = 0
    var bag: [Int] = []

    static let song = ChipSynth.Song(bpm: 140, tracks: [
        .init(wave: .square(0.25), vol: 0.10, notes: [76, 0, 71, 72, 74, 0, 72, 71, 69, 0, 69, 72, 76, 0, 74, 72,
                                                    71, 0, 71, 72, 74, 0, 76, 0, 72, 0, 69, 0, 69, 0, 0, 0,
                                                    74, 0, 74, 77, 81, 0, 79, 77, 76, 0, 0, 72, 76, 0, 74, 72,
                                                    71, 0, 71, 72, 74, 0, 76, 0, 72, 0, 69, 0, 69, 0, 0, 0]),
        .init(wave: .triangle, vol: 0.22, notes: [45, 0, 57, 0, 45, 0, 57, 0, 44, 0, 56, 0, 45, 0, 57, 0,
                                                 44, 0, 56, 0, 45, 0, 57, 0, 45, 0, 52, 0, 45, 0, 52, 0,
                                                 50, 0, 62, 0, 50, 0, 62, 0, 48, 0, 60, 0, 48, 0, 60, 0,
                                                 44, 0, 56, 0, 45, 0, 57, 0, 45, 0, 52, 0, 45, 0, 0, 0]),
        .init(wave: .noise, vol: 0.05, notes: [90, 0, 0, 0, 96, 0, 0, 0, 90, 0, 90, 0, 96, 0, 0, 0], decay: 0.2),
    ])

    init(ctx: GameContext) { self.ctx = ctx }

    func nextKind() -> Int {
        if bag.isEmpty { bag = Array(0..<7).shuffled() }
        return bag.removeLast()
    }

    func spawn(_ kind: Int? = nil) {
        let k = kind ?? queue.removeFirst()
        while queue.count < 3 { queue.append(nextKind()) }
        let gem = Int.random(in: 0..<6) == 0 ? Int.random(in: 0..<4) : -1
        piece = Piece(kind: k, cells: Blockfall.shapes[k], x: 3, y: -1, gem: gem)
        lockTimer = 0; lockResets = 0; gravityTimer = 0
        if collides(piece!) { state = .over; overTimer = 0; ctx.highScore = score; ctx.music(nil)
            ctx.sfx([.init(.square(0.5), 440, 110, 1.0, vol: 0.2)]) }
    }

    func collides(_ p: Piece) -> Bool {
        for (cx, cy) in p.cells {
            let x = p.x + cx, y = p.y + cy
            if x < 0 || x >= Blockfall.cols || y >= Blockfall.rows { return true }
            if y >= 0 && board[y * Blockfall.cols + x] >= 0 { return true }
        }
        return false
    }

    func rotate(_ dir: Int) {
        guard var p = piece, p.kind != 1 else { return }
        let n = Blockfall.sizes[p.kind]
        p.cells = p.cells.map { (x, y) in dir > 0 ? (n - 1 - y, x) : (y, n - 1 - x) }
        for (kx, ky) in [(0, 0), (-1, 0), (1, 0), (0, -1), (-2, 0), (2, 0), (0, 1)] {
            var t = p; t.x += kx; t.y += ky
            if !collides(t) {
                piece = t
                if lockResets < 15 { lockTimer = 0; lockResets += 1 }
                ctx.sfx([.init(.square(0.5), 700, 900, 0.03, vol: 0.08)])
                return
            }
        }
    }

    func shift(_ dx: Int) -> Bool {
        guard var p = piece else { return false }
        p.x += dx
        if collides(p) { return false }
        piece = p
        if lockResets < 15 { lockTimer = 0; lockResets += 1 }
        ctx.sfx([.init(.triangle, 300, nil, 0.02, vol: 0.12)])
        return true
    }

    func ghostY() -> Int {
        guard var p = piece else { return 0 }
        while !collides(p) { p.y += 1 }
        return p.y - 1
    }

    func lock() {
        guard let p = piece else { return }
        for (i, (cx, cy)) in p.cells.enumerated() {
            let x = p.x + cx, y = p.y + cy
            if y >= 0 { board[y * Blockfall.cols + x] = p.kind + (i == p.gem ? 100 : 0) }
            else { state = .over; ctx.highScore = score; ctx.music(nil); return }
        }
        piece = nil
        holdUsed = false
        ctx.sfx([.init(.noise, 2000, 800, 0.06, vol: 0.15)])
        clearingRows = (0..<Blockfall.rows).filter { r in (0..<Blockfall.cols).allSatisfy { board[r * Blockfall.cols + $0] >= 0 } }
        if clearingRows.isEmpty { spawn() }
        else {
            state = .clearing; clearTimer = 22
            let gems = clearingRows.reduce(0) { acc, r in acc + (0..<Blockfall.cols).filter { board[r * Blockfall.cols + $0] >= 100 }.count }
            let base = [0, 100, 300, 500, 800][min(4, clearingRows.count)] * level
            score += base + gems * 250 * level
            if gems > 0 { shake = 10 }
            lines += clearingRows.count
            let newLevel = lines / 10 + 1
            if newLevel > level { level = newLevel; ctx.sfx([.init(.square(0.25), 523, nil, 0.08), .init(.square(0.25), 784, nil, 0.08), .init(.square(0.25), 1046, nil, 0.2)]) }
            ctx.sfx(clearingRows.count >= 4
                    ? [.init(.square(0.5), 523, 1046, 0.3, vol: 0.2), .init(.square(0.25), 1046, 2093, 0.3, vol: 0.2, volEnd: 0)]
                    : [.init(.square(0.5), 660, 1320, 0.15, vol: 0.18)])
            for r in clearingRows {
                for c in 0..<Blockfall.cols {
                    let v = board[r * Blockfall.cols + c]
                    particles.burst(Double(Blockfall.bx + c * Blockfall.cell + 5), Double(Blockfall.by + r * Blockfall.cell + 5), count: v >= 100 ? 10 : 3,
                                    colors: [Blockfall.colors[v % 100], Pal.white], speed: 2.5, life: 35, gravity: 0.08)
                }
            }
        }
    }

    func update(_ p1: PadInput, _ p2: PadInput) {
        particles.update()
        if shake > 0 { shake -= 1 }
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed {
                board = [Int](repeating: -1, count: Blockfall.cols * Blockfall.rows)
                score = 0; lines = 0; level = 1; hold = nil; queue = []; bag = []
                for _ in 0..<3 { queue.append(nextKind()) }
                state = .playing
                spawn()
                ctx.music(Blockfall.song)
            }
        case .over:
            overTimer += 1
            if overTimer > 60 && (p1.startPressed || p1.firePressed) { state = .title }
        case .clearing:
            clearTimer -= 1
            if clearTimer <= 0 {
                for r in clearingRows.sorted() {
                    board.removeSubrange(r * Blockfall.cols..<(r + 1) * Blockfall.cols)
                    board.insert(contentsOf: [Int](repeating: -1, count: Blockfall.cols), at: 0)
                }
                clearingRows = []
                state = .playing
                spawn()
            }
        case .playing:
            guard piece != nil else { spawn(); return }
            if p1.p(.a) { rotate(1) }
            if p1.p(.b) || p1.p(.y) { rotate(-1) }
            if (p1.p(.x) || p1.p(.l) || p1.p(.r)) && !holdUsed {
                let current = piece!.kind
                holdUsed = true
                if let h = hold { hold = current; spawn(h) } else { hold = current; spawn() }
                holdUsed = true
                ctx.sfx([.init(.square(0.5), 500, 700, 0.06, vol: 0.1)])
                return
            }
            if p1.dx != 0 {
                if p1.p(.left) || p1.p(.right) { _ = shift(p1.dx); das = 0 }
                else { das += 1; if das > 9 && das % 2 == 0 { _ = shift(p1.dx) } }
            }
            if p1.p(.up) {
                let gy = ghostY()
                score += (gy - piece!.y) * 2
                piece!.y = gy
                lock()
                return
            }
            let speed = max(1, 48 - (level - 1) * 5)
            gravityTimer += p1.down ? max(speed / 2, 1) * 8 : 1
            if p1.down && gravityTimer >= speed { score += 1 }
            var p = piece!
            p.y += 1
            if collides(p) {
                lockTimer += 1
                if lockTimer > 30 { lock() }
            } else if gravityTimer >= speed {
                gravityTimer = 0
                piece = p
            }
        }
    }

    func drawBlock(_ fb: Framebuffer, _ x: Int, _ y: Int, _ color: UInt32, gem: Bool = false, size: Int = 11, ghost: Bool = false) {
        if ghost {
            fb.rect(x, y, size - 1, size - 1, dim(color, 0.6))
            return
        }
        fb.fill(x, y, size - 1, size - 1, color)
        fb.fill(x, y, size - 1, 1, mix(color, Pal.white, 0.5))
        fb.fill(x, y, 1, size - 1, mix(color, Pal.white, 0.3))
        fb.fill(x, y + size - 2, size - 1, 1, dim(color, 0.55))
        fb.fill(x + size - 2, y, 1, size - 1, dim(color, 0.55))
        if gem {
            let cx = x + size / 2 - 1, cy = y + size / 2 - 1
            let sparkle = (ctx.frame / 6) % 4
            fb.fill(cx - 1, cy, 3, 1, Pal.white); fb.fill(cx, cy - 1, 1, 3, Pal.white)
            if sparkle == 0 { fb.set(cx - 2, cy - 2, Pal.white); fb.set(cx + 2, cy + 2, Pal.white) }
        }
    }

    func drawMini(_ fb: Framebuffer, kind: Int, x: Int, y: Int) {
        let s = Blockfall.shapes[kind]
        let w = (s.map(\.0).max()! + 1) * 7, h = (s.map(\.1).max()! - s.map(\.1).min()! + 1) * 7
        let minY = s.map(\.1).min()!
        for (cx, cy) in s { drawBlock(fb, x - w / 2 + cx * 7, y - h / 2 + (cy - minY) * 7, Blockfall.colors[kind], size: 7) }
    }

    func draw(_ fb: Framebuffer) {
        // Background: slow diagonal stripes.
        for y in 0..<240 { for x in 0..<320 {
            fb.pixels[y * 320 + x] = ((x + y + ctx.frame / 3) / 12) % 2 == 0 ? C(0x16162C) : C(0x1B1B36)
        } }
        let sx = shake > 0 ? Int.random(in: -2...2) : 0
        let bx = Blockfall.bx + sx, by = Blockfall.by, cs = Blockfall.cell
        fb.fill(bx - 4, by - 4, Blockfall.cols * cs + 7, Blockfall.rows * cs + 7, C(0x3A4466))
        fb.fill(bx - 2, by - 2, Blockfall.cols * cs + 3, Blockfall.rows * cs + 3, Pal.black)
        for c in 1..<Blockfall.cols { for r in 0..<Blockfall.rows { fb.set(bx + c * cs - 1, by + r * cs + 5, C(0x1F2340)) } }

        for r in 0..<Blockfall.rows { for c in 0..<Blockfall.cols {
            let v = board[r * Blockfall.cols + c]
            guard v >= 0 else { continue }
            if state == .clearing && clearingRows.contains(r) {
                let t = Double(clearTimer) / 22
                fb.fill(bx + c * cs, by + r * cs, cs - 1, cs - 1, mix(Pal.white, Blockfall.colors[v % 100], 1 - t))
            } else {
                drawBlock(fb, bx + c * cs, by + r * cs, Blockfall.colors[v % 100], gem: v >= 100)
            }
        } }
        if let p = piece, state == .playing {
            let gy = ghostY()
            for (cx, cy) in p.cells where gy + cy >= 0 { drawBlock(fb, bx + (p.x + cx) * cs, by + (gy + cy) * cs, Blockfall.colors[p.kind], ghost: true) }
            for (i, (cx, cy)) in p.cells.enumerated() where p.y + cy >= 0 {
                drawBlock(fb, bx + (p.x + cx) * cs, by + (p.y + cy) * cs, Blockfall.colors[p.kind], gem: i == p.gem)
            }
        }
        particles.draw(fb)

        // Side panels
        func panel(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ title: String) {
            fb.fill(x, y, w, h, C(0x0F1020)); fb.rect(x, y, w, h, C(0x3A4466))
            fb.text(title, x + 6, y + 5, Pal.gray)
        }
        fb.text("BLOCK", 14, 12, Pal.cyan, scale: 2, shadow: Pal.darkBlue)
        fb.text("FALL", 26, 30, Pal.yellow, scale: 2, shadow: C(0x743F39))
        panel(12, 56, 80, 50, "HOLD")
        if let h = hold { drawMini(fb, kind: h, x: 52, y: 84) }
        panel(12, 116, 80, 108, "SCORE")
        fb.text("\(score)", 18, 130, Pal.white)
        fb.text("LEVEL", 18, 150, Pal.gray); fb.text("\(level)", 18, 160, Pal.white)
        fb.text("LINES", 18, 178, Pal.gray); fb.text("\(lines)", 18, 188, Pal.white)
        fb.text("HI", 18, 204, Pal.gray); fb.text("\(max(ctx.highScore, score))", 32, 204, Pal.yellow)
        panel(228, 10, 80, 130, "NEXT")
        for (i, k) in queue.prefix(3).enumerated() { drawMini(fb, kind: k, x: 268, y: 40 + i * 34) }
        panel(228, 150, 80, 74, "GEMS")
        fb.text("CLEAR A", 236, 168, Pal.light); fb.text("LINE WITH", 236, 178, Pal.light); fb.text("A GEM FOR", 236, 188, Pal.light); fb.text("+250 x LV", 236, 200, Pal.yellow)

        if state == .title {
            fb.fillBlend(bx - 2, 70, Blockfall.cols * cs + 3, 100, Pal.black, 0.85)
            fb.textCentered("BLOCKFALL", bx + 55, 84, Pal.cyan, scale: 2)
            fb.textCentered("STACK. CLEAR.", bx + 55, 108, Pal.light)
            fb.textCentered("SPARKLE.", bx + 55, 118, Pal.light)
            if (ctx.frame / 30) % 2 == 0 { fb.textCentered("PRESS START", bx + 55, 146, Pal.white) }
        } else if state == .over {
            fb.fillBlend(bx - 2, 90, Blockfall.cols * cs + 3, 50, Pal.black, 0.85)
            fb.textCentered("GAME OVER", bx + 55, 102, Pal.red, scale: 1)
            fb.textCentered("\(score)", bx + 55, 118, Pal.white)
        }
    }
}
