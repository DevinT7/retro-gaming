import Foundation

/// Maze chase on a procedurally generated "circuit board" that changes every level.
final class GlitchMaze: NativeGame {
    enum Dir: Int { case none, up, down, left, right
        var dx: Int { self == .left ? -1 : self == .right ? 1 : 0 }
        var dy: Int { self == .up ? -1 : self == .down ? 1 : 0 }
        var opposite: Dir { switch self { case .up: .down; case .down: .up; case .left: .right; case .right: .left; case .none: .none } }
    }
    enum State { case title, ready, playing, dying, clear, over }
    enum GhostState { case house, leaving, active, eyes, entering }

    struct Ghost {
        var x: Int, y: Int
        var dir: Dir = .left
        var state: GhostState = .house
        var release: Int
        var frightened = false
        var acc = 0.0
        let color: UInt32
        let homeX: Int
    }

    static let W = 21, H = 21, T = 10, ox = 8, oy = 15
    let ctx: GameContext
    var wall = [Bool](repeating: false, count: W * H)
    var house = [Bool](repeating: false, count: W * H)
    var pellet = [UInt8](repeating: 0, count: W * H)   // 1 dot, 2 power
    var pelletsLeft = 0
    var eaten = 0
    var state: State = .title
    var timer = 0
    var level = 1
    var score = 0
    var lives = 3
    var nextLife = 10000
    var px = 100, py = 150
    var pdir: Dir = .left
    var want: Dir = .left
    var pacc = 0.0
    var ghosts: [Ghost] = []
    var frightTimer = 0
    var ghostChain = 0
    var modeTimer = 0
    var chase = false
    var bonusTimer = 0
    var popups: [(x: Int, y: Int, text: String, life: Int)] = []
    var wallColor: UInt32 = Pal.cyan
    var chompToggle = false
    var particles = Particles()

    init(ctx: GameContext) {
        self.ctx = ctx
        buildMaze(seed: 7)
    }

    // MARK: Maze

    @inline(__always) func idx(_ c: Int, _ r: Int) -> Int { r * GlitchMaze.W + c }

    func buildMaze(seed: UInt64) {
        let W = GlitchMaze.W, H = GlitchMaze.H
        var rng = SeededRNG(seed)
        wall = [Bool](repeating: false, count: W * H)
        house = [Bool](repeating: false, count: W * H)
        for r in 0..<H { for c in 0..<W {
            if r == 0 || c == 0 || r == H - 1 || c == W - 1 || (r % 2 == 0 && c % 2 == 0) { wall[idx(c, r)] = true }
        } }
        for r in 8...12 { for c in 8...12 {
            let edge = r == 8 || r == 12 || c == 8 || c == 12
            wall[idx(c, r)] = edge
            if !edge { house[idx(c, r)] = true }
        } }
        wall[idx(10, 8)] = false; house[idx(10, 8)] = true   // door
        wall[idx(0, 9)] = false; wall[idx(W - 1, 9)] = false  // tunnel

        var candidates: [(Int, Int)] = []
        for r in 1..<(H - 1) { for c in 1...10 {
            let isConnector = (r % 2 == 0) != (c % 2 == 0)
            guard isConnector, !(r >= 7 && r <= 13 && c >= 7 && c <= 13) else { continue }
            if (r == 15 && c == 10) || (r == 9) { continue }
            candidates.append((c, r))
        } }
        candidates.shuffle(using: &rng)
        let target = Int(Double(candidates.count) * Double.random(in: 0.36...0.44, using: &rng))
        var placed = 0
        for (c, r) in candidates where placed < target {
            let m = W - 1 - c
            wall[idx(c, r)] = true; wall[idx(m, r)] = true
            if mazeValid() { placed += 1 } else { wall[idx(c, r)] = false; wall[idx(m, r)] = false }
        }
        pellet = [UInt8](repeating: 0, count: W * H)
        pelletsLeft = 0
        for r in 0..<H { for c in 0..<W where !wall[idx(c, r)] && !house[idx(c, r)] && c > 0 && c < W - 1 {
            if r == 15 && c == 10 { continue }
            pellet[idx(c, r)] = 1; pelletsLeft += 1
        } }
        for (c, r) in [(1, 1), (W - 2, 1), (1, H - 2), (W - 2, H - 2)] { pellet[idx(c, r)] = 2 }
        eaten = 0
    }

    /// Every junction keeps at least two exits and everything stays connected.
    func mazeValid() -> Bool {
        let W = GlitchMaze.W, H = GlitchMaze.H
        func open(_ c: Int, _ r: Int) -> Bool { c >= 0 && r >= 0 && c < W && r < H && !wall[idx(c, r)] && !house[idx(c, r)] }
        var total = 0
        for r in 1..<(H - 1) { for c in 1..<(W - 1) where open(c, r) {
            total += 1
            let n = [open(c, r - 1), open(c, r + 1), open(c - 1, r), open(c + 1, r)].filter { $0 }.count
            if n < 2 && !(r == 9 && (c == 1 || c == W - 2)) { return false }
        } }
        var seen = Set<Int>([idx(10, 15)])
        var stack = [(10, 15)]
        while let (c, r) = stack.popLast() {
            for (dc, dr) in [(0, -1), (0, 1), (-1, 0), (1, 0)] {
                let nc = c + dc, nr = r + dr
                if nc > 0, nc < W - 1, open(nc, nr), !seen.contains(idx(nc, nr)) { seen.insert(idx(nc, nr)); stack.append((nc, nr)) }
            }
        }
        return seen.count == total
    }

    func canMove(_ c: Int, _ r: Int, _ d: Dir, ghost: Bool = false) -> Bool {
        var nc = c + d.dx
        let nr = r + d.dy
        if nc < 0 { nc = GlitchMaze.W - 1 } else if nc >= GlitchMaze.W { nc = 0 }
        guard nr >= 0, nr < GlitchMaze.H else { return false }
        let i = idx(nc, nr)
        return !wall[i] && !house[i]
    }

    // MARK: Flow

    func startLevel(fresh: Bool) {
        if fresh { buildMaze(seed: UInt64(level * 7919 + 13)) }
        wallColor = [Pal.cyan, Pal.pink, Pal.lime, Pal.orange, C(0xA78BFA), Pal.yellow][(level - 1) % 6]
        resetPositions()
        state = .ready
        timer = 120
        ctx.sfx([.init(.square(0.5), 523, nil, 0.1, vol: 0.12), .init(.square(0.5), 659, nil, 0.1, vol: 0.12),
                 .init(.square(0.5), 784, nil, 0.1, vol: 0.12), .init(.square(0.25), 1046, nil, 0.3, vol: 0.12)])
    }

    func resetPositions() {
        px = 100; py = 150; pdir = .left; want = .left; pacc = 0
        let colors = [Pal.red, Pal.pink, Pal.cyan, Pal.orange]
        ghosts = (0..<4).map { i in
            let hx = [100, 90, 100, 110][i]
            var g = Ghost(x: hx, y: i == 0 ? 70 : 100, release: [0, 60, 240, 420][i] / max(1, level / 2 + 1), color: colors[i], homeX: hx)
            if i == 0 { g.state = .active; g.dir = .left }
            return g
        }
        frightTimer = 0; modeTimer = 0; chase = false; bonusTimer = 0
    }

    func update(_ p1: PadInput, _ p2: PadInput) {
        timer -= 1
        particles.update()
        popups = popups.compactMap { p in p.life > 1 ? (p.x, p.y - (p.life % 3 == 0 ? 1 : 0), p.text, p.life - 1) : nil }
        switch state {
        case .title:
            if p1.startPressed || p1.firePressed {
                score = 0; lives = 3; level = 1; nextLife = 10000
                startLevel(fresh: true)
            }
        case .ready:
            if timer <= 0 { state = .playing }
        case .playing:
            if p1.up { want = .up } else if p1.down { want = .down } else if p1.left { want = .left } else if p1.right { want = .right }
            movePlayer()
            moveGhosts()
            checkCollisions()
            if bonusTimer > 0 { bonusTimer -= 1 }
            if pelletsLeft <= 0 {
                state = .clear; timer = 150
                ctx.sfx([.init(.square(0.5), 784, nil, 0.08), .init(.square(0.5), 988, nil, 0.08), .init(.square(0.5), 1175, nil, 0.08), .init(.square(0.5), 1568, nil, 0.25, vol: 0.25)])
            }
        case .dying:
            if timer <= 0 {
                lives -= 1
                if lives <= 0 { state = .over; timer = 240; ctx.highScore = score }
                else { resetPositions(); state = .ready; timer = 90 }
            }
        case .clear:
            if timer <= 0 { level += 1; startLevel(fresh: true) }
        case .over:
            if timer <= 0 || (timer < 180 && (p1.startPressed || p1.firePressed)) { state = .title }
        }
    }

    func addScore(_ n: Int) {
        score += n
        if score >= nextLife { lives += 1; nextLife += 10000; ctx.sfx(SFXLib.coin) }
    }

    func movePlayer() {
        pacc += min(1.6, 1.2 + Double(level) * 0.04)
        while pacc >= 1 {
            pacc -= 1
            if want == pdir.opposite { pdir = want }
            if px % 10 == 0 && py % 10 == 0 {
                let c = px / 10, r = py / 10
                eat(c, r)
                if want != pdir && canMove(c, r, want) { pdir = want }
                if !canMove(c, r, pdir) { pacc = 0; return }
            }
            px += pdir.dx; py += pdir.dy
            if px <= -10 { px = 200 } else if px >= 210 { px = 0 }
        }
    }

    func eat(_ c: Int, _ r: Int) {
        guard c >= 0, c < GlitchMaze.W else { return }
        let i = idx(c, r)
        if pellet[i] == 1 {
            pellet[i] = 0; pelletsLeft -= 1; eaten += 1; addScore(10)
            chompToggle.toggle()
            ctx.sfx([.init(.triangle, chompToggle ? 520 : 390, chompToggle ? 390 : 520, 0.05, vol: 0.28, volEnd: 0.1)])
            if eaten == 70 || eaten == 150 { bonusTimer = 540 }
        } else if pellet[i] == 2 {
            pellet[i] = 0; pelletsLeft -= 1; addScore(50)
            frightTimer = max(120, 420 - level * 30)
            ghostChain = 0
            for g in ghosts.indices where ghosts[g].state == .active {
                ghosts[g].frightened = true
                ghosts[g].dir = ghosts[g].dir.opposite
            }
            ctx.sfx([.init(.square(0.5), 200, 800, 0.2, vol: 0.18), .init(.square(0.5), 800, 400, 0.15, vol: 0.12)])
        }
        if bonusTimer > 0 && c == 10 && r == 15 {
            let pts = 200 + level * 100
            bonusTimer = 0; addScore(pts)
            popups.append((px + 5, py, "\(pts)", 60))
            ctx.sfx(SFXLib.coin)
        }
    }

    func target(for i: Int) -> (Int, Int) {
        let pc = (px + 5) / 10, pr = (py + 5) / 10
        if !chase {
            return [(GlitchMaze.W + 1, -2), (-2, -2), (GlitchMaze.W + 1, GlitchMaze.H + 1), (-2, GlitchMaze.H + 1)][i]
        }
        switch i {
        case 0: return (pc, pr)
        case 1: return (pc + pdir.dx * 4, pr + pdir.dy * 4)
        case 2:
            let ax = pc + pdir.dx * 2, ay = pr + pdir.dy * 2
            let rx = ghosts[0].x / 10, ry = ghosts[0].y / 10
            return (ax * 2 - rx, ay * 2 - ry)
        default:
            let gx = ghosts[3].x / 10, gy = ghosts[3].y / 10
            let d = (gx - pc) * (gx - pc) + (gy - pr) * (gy - pr)
            return d > 36 ? (pc, pr) : (-2, GlitchMaze.H + 1)
        }
    }

    func moveGhosts() {
        if frightTimer > 0 {
            frightTimer -= 1
            if frightTimer == 0 { for g in ghosts.indices { ghosts[g].frightened = false } }
            if frightTimer % 24 == 0 { ctx.sfx([.init(.square(0.5), 180, 260, 0.1, vol: 0.06)]) }
        } else {
            modeTimer += 1
            let limit = chase ? 1200 : max(240, 420 - level * 20)
            if modeTimer >= limit {
                modeTimer = 0; chase.toggle()
                for g in ghosts.indices where ghosts[g].state == .active { ghosts[g].dir = ghosts[g].dir.opposite }
            }
        }
        for i in ghosts.indices {
            var g = ghosts[i]
            switch g.state {
            case .house:
                g.release -= 1
                g.y = 100 + Int(sin(Double(ctx.frame + i * 20) * 0.15) * 2)
                if g.release <= 0 { g.state = .leaving }
            case .leaving:
                if g.x != 100 { g.x += g.x < 100 ? 1 : -1 }
                else if g.y > 70 { g.y -= 1 }
                else { g.state = .active; g.dir = .left; g.acc = 0 }
            case .entering:
                if g.y < 100 { g.y += 2 } else { g.state = .leaving; g.frightened = false }
            case .active, .eyes:
                let inTunnel = g.y == 90 && (g.x < 40 || g.x > 160)
                var speed = min(1.3, 0.95 + Double(level) * 0.04)
                if g.state == .eyes { speed = 2.5 } else if g.frightened { speed = 0.6 } else if inTunnel { speed = 0.55 }
                g.acc += speed
                while g.acc >= 1 {
                    g.acc -= 1
                    if g.x % 10 == 0 && g.y % 10 == 0 {
                        let c = g.x / 10, r = g.y / 10
                        if g.state == .eyes && c == 10 && r == 7 { g.state = .entering; break }
                        let options = [Dir.up, .left, .down, .right].filter { $0 != g.dir.opposite && canMove(c, r, $0, ghost: true) }
                        if options.isEmpty { g.dir = g.dir.opposite }
                        else if g.frightened && g.state == .active { g.dir = options.randomElement()! }
                        else {
                            let (tx, ty) = g.state == .eyes ? (10, 7) : target(for: i)
                            g.dir = options.min { a, b in
                                let da = (c + a.dx - tx) * (c + a.dx - tx) + (r + a.dy - ty) * (r + a.dy - ty)
                                let db = (c + b.dx - tx) * (c + b.dx - tx) + (r + b.dy - ty) * (r + b.dy - ty)
                                return da < db
                            }!
                        }
                    }
                    g.x += g.dir.dx; g.y += g.dir.dy
                    if g.x <= -10 { g.x = 200 } else if g.x >= 210 { g.x = 0 }
                }
            }
            ghosts[i] = g
        }
    }

    func checkCollisions() {
        for i in ghosts.indices where abs(ghosts[i].x - px) < 7 && abs(ghosts[i].y - py) < 7 {
            let g = ghosts[i]
            if g.state == .active && g.frightened {
                ghostChain += 1
                let pts = 200 << (ghostChain - 1)
                addScore(pts)
                popups.append((g.x + 5, g.y, "\(pts)", 60))
                particles.burst(Double(GlitchMaze.ox + g.x + 5), Double(GlitchMaze.oy + g.y + 5), count: 18, colors: [g.color, Pal.white, Pal.blue])
                ghosts[i].state = .eyes
                ghosts[i].frightened = false
                ctx.sfx([.init(.square(0.25), 300, 1400, 0.18, vol: 0.2)])
            } else if g.state == .active {
                state = .dying; timer = 100
                ctx.sfx([.init(.square(0.5), 900, 100, 0.9, vol: 0.2, volEnd: 0.05)])
                particles.burst(Double(GlitchMaze.ox + px + 5), Double(GlitchMaze.oy + py + 5), count: 30, colors: [Pal.light, Pal.cyan, Pal.white], speed: 2.5, life: 50)
                return
            }
        }
    }

    // MARK: Drawing

    func draw(_ fb: Framebuffer) {
        fb.clear(Pal.black)
        let ox = GlitchMaze.ox, oy = GlitchMaze.oy, T = GlitchMaze.T
        // Faint circuit grid behind the maze.
        for y in stride(from: oy, to: oy + 210, by: 5) { for x in stride(from: ox, to: ox + 210, by: 5) where (x + y) % 10 == 0 { fb.set(x, y, C(0x15172A)) } }

        let flashing = state == .clear && (timer / 10) % 2 == 0
        let edge = flashing ? Pal.white : wallColor
        let fillC = dim(wallColor, 0.12)
        for r in 0..<GlitchMaze.H { for c in 0..<GlitchMaze.W {
            let i = idx(c, r)
            let x = ox + c * T, y = oy + r * T
            if wall[i] {
                fb.fill(x, y, T, T, fillC)
                func openAt(_ cc: Int, _ rr: Int) -> Bool { cc < 0 || rr < 0 || cc >= GlitchMaze.W || rr >= GlitchMaze.H ? false : !wall[idx(cc, rr)] }
                if openAt(c, r - 1) { fb.fill(x, y, T, 1, edge) }
                if openAt(c, r + 1) { fb.fill(x, y + T - 1, T, 1, edge) }
                if openAt(c - 1, r) { fb.fill(x, y, 1, T, edge) }
                if openAt(c + 1, r) { fb.fill(x + T - 1, y, 1, T, edge) }
            } else if house[i] && c == 10 && r == 8 {
                fb.fill(x, y + 4, T, 2, Pal.pink)
            } else if pellet[i] == 1 {
                fb.fill(x + 4, y + 4, 2, 2, Pal.peach)
            } else if pellet[i] == 2 && (ctx.frame / 12) % 2 == 0 {
                fb.circle(x + 5, y + 5, 3, Pal.yellow)
                fb.set(x + 4, y + 4, Pal.white)
            }
        } }

        if bonusTimer > 0 && (bonusTimer > 120 || (bonusTimer / 6) % 2 == 0) {
            let bx = ox + 100, by = oy + 150
            fb.fill(bx + 1, by + 2, 8, 6, Pal.lime)
            fb.rect(bx + 1, by + 2, 8, 6, Pal.green)
            for k in 0..<3 { fb.set(bx + 2 + k * 3, by + 1, Pal.light); fb.set(bx + 2 + k * 3, by + 8, Pal.light) }
        }

        if state != .title {
            for g in ghosts { drawGhost(fb, g) }
            if state != .dying || timer > 70 { drawBot(fb) }
        }
        particles.draw(fb)
        for p in popups { fb.textCentered(p.text, ox + p.x, oy + p.y - 4, Pal.cyan) }

        // HUD
        let hx = 232
        fb.text("GLITCH", hx, 18, wallColor, scale: 2)
        fb.text("MAZE", hx, 36, Pal.white, scale: 2)
        fb.text("SCORE", hx, 66, Pal.gray); fb.text("\(score)", hx, 76, Pal.white)
        fb.text("HI", hx, 92, Pal.gray); fb.text("\(max(ctx.highScore, score))", hx, 102, Pal.yellow)
        fb.text("LEVEL", hx, 118, Pal.gray); fb.text("\(level)", hx, 128, Pal.white)
        for l in 0..<min(lives - 1, 5) where state != .title {
            drawBotIcon(fb, hx + 4 + l * 14, 152)
        }
        let names = [("SPIKE", Pal.red), ("BYTE", Pal.pink), ("FLUX", Pal.cyan), ("FUZZ", Pal.orange)]
        for (k, n) in names.enumerated() { fb.text(n.0, hx + 12, 178 + k * 12, n.1); fb.fill(hx + 2, 179 + k * 12, 6, 5, n.1) }

        switch state {
        case .title:
            fb.fillBlend(ox, oy + 70, 210, 80, Pal.black, 0.8)
            fb.textCentered("GLITCH MAZE", ox + 105, oy + 82, wallColor, scale: 2, shadow: Pal.dark)
            fb.textCentered("DEBUG THE CIRCUIT", ox + 105, oy + 104, Pal.light)
            if (ctx.frame / 30) % 2 == 0 { fb.textCentered("PRESS START", ox + 105, oy + 126, Pal.white) }
        case .ready:
            fb.textCentered("READY!", ox + 105, oy + 112, Pal.yellow, shadow: Pal.black)
        case .over:
            fb.fillBlend(ox + 40, oy + 95, 130, 30, Pal.black, 0.8)
            fb.textCentered("GAME OVER", ox + 105, oy + 106, Pal.red, shadow: Pal.black)
        case .clear:
            fb.textCentered("CIRCUIT CLEAR!", ox + 105, oy + 112, Pal.white, shadow: Pal.black)
        default: break
        }
    }

    func drawBot(_ fb: Framebuffer) {
        let cx = GlitchMaze.ox + px + 5, cy = GlitchMaze.oy + py + 5
        let walk = (abs(px) + abs(py)) / 3 % 2
        fb.fill(cx - 4, cy - 3, 9, 7, Pal.light)
        fb.rect(cx - 4, cy - 3, 9, 7, Pal.gray)
        fb.fill(cx - 3, cy - 2, 7, 3, chompToggle && state == .playing ? Pal.darkBlue : Pal.navy)
        fb.fill(cx - 2 + pdir.dx, cy - 1 + max(0, pdir.dy) - (pdir == .up ? 1 : 0), 1, 1, Pal.cyan)
        fb.fill(cx + 2 + pdir.dx, cy - 1 + max(0, pdir.dy) - (pdir == .up ? 1 : 0), 1, 1, Pal.cyan)
        fb.set(cx, cy - 4, Pal.gray)
        fb.set(cx, cy - 5, (ctx.frame / 15) % 2 == 0 ? Pal.red : Pal.orange)
        fb.fill(cx - 3, cy + 4, 2, 1, walk == 0 ? Pal.gray : Pal.light)
        fb.fill(cx + 2, cy + 4, 2, 1, walk == 1 ? Pal.gray : Pal.light)
    }

    func drawBotIcon(_ fb: Framebuffer, _ x: Int, _ y: Int) {
        fb.fill(x - 4, y - 3, 9, 7, Pal.light)
        fb.fill(x - 3, y - 2, 7, 3, Pal.navy)
        fb.set(x - 2, y - 1, Pal.cyan); fb.set(x + 2, y - 1, Pal.cyan)
        fb.set(x, y - 5, Pal.red)
    }

    func drawGhost(_ fb: Framebuffer, _ g: Ghost) {
        let cx = GlitchMaze.ox + g.x + 5, cy = GlitchMaze.oy + g.y + 5
        let flashing = g.frightened && frightTimer < 100 && (frightTimer / 10) % 2 == 0
        if g.state != .eyes && g.state != .entering {
            let body = g.frightened ? (flashing ? Pal.white : Pal.darkBlue) : g.color
            for row in 0..<8 {
                // Glitchy horizontal jitter on random rows.
                let jitter = (!g.frightened && (ctx.frame / 4 + row * 7 + g.homeX) % 23 == 0) ? 1 : 0
                let inset = row == 0 ? 2 : (row == 1 ? 1 : 0)
                fb.fill(cx - 4 + inset + jitter, cy - 4 + row, 9 - inset * 2, 1, body)
            }
            for k in 0..<5 where (k + ctx.frame / 8) % 2 == 0 { fb.fill(cx - 4 + k * 2, cy + 4, 1, 1, body) }
            if g.frightened {
                fb.set(cx - 2, cy - 1, Pal.peach); fb.set(cx + 2, cy - 1, Pal.peach)
                for k in 0..<7 { fb.set(cx - 3 + k, cy + 2 - (k % 2), flashing ? Pal.red : Pal.peach) }
                return
            }
        }
        for ex in [cx - 3, cx + 1] {
            fb.fill(ex, cy - 2, 3, 3, Pal.white)
            fb.set(ex + 1 + g.dir.dx, cy - 1 + g.dir.dy, Pal.darkBlue)
        }
    }
}
