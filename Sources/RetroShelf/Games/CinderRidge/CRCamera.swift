import Foundation

/// The disposable camera and photo album, plus stargazing from the tower.
extension CinderRidge {
    struct PhotoSubject { let id: String; let name: String; let comment: String }

    static let photoSubjects: [PhotoSubject] = [
        PhotoSubject(id: "deer", name: "Mule Deer", comment: "Look at those ears. Hal: 'She's judging you. Deer are always judging.'"),
        PhotoSubject(id: "rabbit", name: "Snowshoe Hare", comment: "Hal: 'In winter they go white. In summer they go fast.'"),
        PhotoSubject(id: "bird", name: "Steller's Jays", comment: "Hal: 'Loudest birds in the forest. They'll steal your sandwich and then yell about it.'"),
        PhotoSubject(id: "fox", name: "Red Fox", comment: "Hal: 'That's the one that keeps digging under my tower. I call him Gary.'"),
        PhotoSubject(id: "bear", name: "Black Bear", comment: "Hal: 'You got close enough to photograph a BEAR? Never do that again. Also, nice shot.'"),
        PhotoSubject(id: "ashling", name: "Ashling", comment: "Hal: 'I've looked at this photo twelve times and I still don't believe it.'"),
        PhotoSubject(id: "tower9", name: "Tower Nine", comment: "Home. Hal: 'Your windows need washing. So do mine. So do everyone's.'"),
        PhotoSubject(id: "tower4", name: "Tower Four", comment: "Hal's tower. Hal: 'Hey! You can see my laundry in this one.'"),
        PhotoSubject(id: "lake", name: "Mirror Lake", comment: "The ridge, upside down in still water."),
        PhotoSubject(id: "waterfall", name: "Moonspring Falls", comment: "Hal: 'Elena called it the forest's faucet. She was a poet like that.'"),
        PhotoSubject(id: "wheel", name: "The Old Mill Wheel", comment: "Still turning, still working for somebody."),
        PhotoSubject(id: "spring", name: "The Moonspring", comment: "It really does glow. Hal: 'Okay. Okay. I believe you now.'"),
        PhotoSubject(id: "heartwood", name: "The Heartwood", comment: "Older than the mountains have names."),
        PhotoSubject(id: "abe", name: "Old Abe", comment: "Abe at the lake. Hal: 'He's been sitting in that exact spot since 1949.'"),
        PhotoSubject(id: "biscuit", name: "Biscuit", comment: "The bravest dog in Pinecrest. Scared of vacuums."),
        PhotoSubject(id: "squatch", name: "???", comment: "Blurry. Tall. Hairy. Hal: 'That's a guy in a coat. ...Right? Wren? That's a guy in a coat.'"),
    ]

    // MARK: Taking photos

    func startPhoto() {
        guard count("film") > 0 else { showToast("Out of film. Marge sells more."); sfx(CRSound.error); return }
        activity = .photo
        photoT = 0
        sfx(CRSound.camera)
    }

    func updatePhoto(_ p: PadInput) {
        photoT += 1
        if p.p(.b) { activity = nil; return }
        guard photoT > 4, p.p(.a) || p.p(.x) else { return }
        addCount("film", -1)
        photoFlash = 14
        sfx(CRSound.shutter)
        let subject = photoSubject()
        pendingPhoto = subject ?? "_none"
        activity = nil
    }

    /// What's inside the viewfinder (the middle of the screen), most interesting first.
    func photoSubject() -> String? {
        let x0 = camX - 150, x1 = camX + 150, y0 = camY - 85, y1 = camY + 85
        func inside(_ x: Double, _ y: Double) -> Bool { x > x0 && x < x1 && y > y0 && y < y1 }
        if let s = squatch, inside(s.x, s.y - 20) { return "squatch" }
        for kind in [AnimalKind.bear, .fox, .deer, .rabbit, .bird] {
            if animals.contains(where: { $0.kind == kind && inside($0.x, $0.y - 8) }) {
                return ["rabbit", "deer", "bird", "fox", "bear"][kind.rawValue]
            }
        }
        if enemies.contains(where: { $0.kind == .ashling && !$0.dead && inside($0.x, $0.y) }) { return "ashling" }
        if map.id == "world" {
            for (id, objID) in [("heartwood", "heartwood"), ("tower4", "tower4"), ("tower9", "tower9"), ("wheel", "wheel"), ("spring", "spring")] {
                if let o = map.object(objID), inside(o.x, o.y - 20) { return id }
            }
            let fy = CRLayout.cliffY(762) + CRLayout.faceH
            if inside(762, fy - 20) { return "waterfall" }
            for n in npcs where inside(n.x, n.y - 10) {
                if n.id == "abe" { return "abe" }
                if n.id == "biscuit" { return "biscuit" }
            }
            // Mostly lake water in frame?
            var water = 0, total = 0
            for yy in stride(from: Int(y0), to: Int(y1), by: 16) { for xx in stride(from: Int(x0), to: Int(x1), by: 16) {
                total += 1
                let tr = map.terAt(xx, yy)
                if tr == .water || tr == .deep { water += 1 }
            } }
            if total > 0 && water * 10 >= total * 4 && waterType(camX, camY) == 0 { return "lake" }
        }
        return nil
    }

    /// Called right after the world is drawn: saves a thumbnail of the viewfinder.
    func capturePhoto(_ cv: CRCanvas) {
        guard let subject = pendingPhoto else { return }
        pendingPhoto = nil
        guard subject != "_none" else {
            showToast("Click. Nothing much in that one.")
            return
        }
        let tw = 96, th = 54
        var thumb = [UInt16](repeating: 0, count: tw * th)
        let rx = CinderRidge.W / 2 - 150, ry = CinderRidge.H / 2 - 85
        for y in 0..<th {
            for x in 0..<tw {
                let c = cv.get(rx + x * 300 / tw, ry + y * 170 / th)
                thumb[y * tw + x] = UInt16((cr(c) >> 3) << 11 | (cg(c) >> 2) << 5 | (cb(c) >> 3))
            }
        }
        let first = !ex.photos.contains(subject)
        photoThumbs[subject] = thumb
        if first { ex.photos.append(subject) }
        savePhotos()
        let name = CinderRidge.photoSubjects.first { $0.id == subject }?.name ?? subject
        showToast(first ? "New photo: \(name)! (\(ex.photos.count)/\(CinderRidge.photoSubjects.count))" : "Retook: \(name)")
        if first {
            if subject == "squatch" { radioCall("photo.squatch", [ln("wren", "Hal. I need you to stay calm."), ln("hal", "Why? What did you... no. No. Is that a... I'm not looking at this. I'm going to bed.")]) }
            if ex.photos.count == 8 { radioCall("photo8", [ln("hal", "Diaz says your survey photos are the best the station's ever had. He wants to frame one. I said only if it's the one of me. You don't have one of me.")]) }
            if ex.photos.count == CinderRidge.photoSubjects.count { radioCall("photoAll", [ln("hal", "Every single one? Wren, that's the whole forest in a shoebox. Elena's going to cry. I'm not crying. You're crying.")]) }
        }
        save()
    }

    func savePhotos() {
        var d: [String: Data] = [:]
        for (k, v) in photoThumbs { d[k] = v.withUnsafeBufferPointer { Data(buffer: $0) } }
        if let data = try? JSONEncoder().encode(d) { UserDefaults.standard.set(data, forKey: CinderRidge.photoKey(slot)) }
    }

    func loadPhotos() {
        photoThumbs = [:]
        guard let data = UserDefaults.standard.data(forKey: CinderRidge.photoKey(slot)),
              let d = try? JSONDecoder().decode([String: Data].self, from: data) else { return }
        for (k, v) in d {
            photoThumbs[k] = v.withUnsafeBytes { Array($0.bindMemory(to: UInt16.self)) }
        }
    }

    func drawViewfinder(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        let rx = W / 2 - 150, ry = H / 2 - 85
        cv.fillA(0, 0, W, ry, hexC(0x000000), 150); cv.fillA(0, ry + 170, W, H - ry - 170, hexC(0x000000), 150)
        cv.fillA(0, ry, rx, 170, hexC(0x000000), 150); cv.fillA(rx + 300, ry, W - rx - 300, 170, hexC(0x000000), 150)
        for (cx, cy, sx, sy) in [(rx, ry, 1, 1), (rx + 299, ry, -1, 1), (rx, ry + 169, 1, -1), (rx + 299, ry + 169, -1, -1)] {
            cv.fill(min(cx, cx + sx * 14), cy, 15, 2, hexC(0xFFFFFF)); cv.fill(cx, min(cy, cy + sy * 14), 2, 15, hexC(0xFFFFFF))
        }
        cv.ring(W / 2, H / 2, 6, hexC(0xFFFFFF), 160)
        if (t / 20) % 2 == 0 { cv.circle(rx + 12, ry + 12, 3, hexC(0xE03A3A)) }
        cv.text("\(count("film")) shots left", rx + 20, ry + 8, hexC(0xFFFFFF), shadow: hexC(0x000000))
        if let s = photoSubject(), let name = CinderRidge.photoSubjects.first(where: { $0.id == s })?.name {
            cv.textCentered(name, W / 2, ry + 150, hexC(0xFFF0A0), shadow: hexC(0x000000))
        }
        hintBar(cv, "Frame your shot", [(.a, "Snap"), (.b, "Cancel")])
    }

    func drawPhotoFlash(_ cv: CRCanvas) {
        guard photoFlash > 0 else { return }
        cv.fillA(0, 0, CinderRidge.W, CinderRidge.H, hexC(0xFFFFFF), photoFlash * 18)
    }

    // MARK: The secret

    func squatchTick() {
        guard map.id == "world" else { squatch = nil; return }
        let h = minutes / 60
        if var s = squatch {
            s.t += 1
            let d = hypot(s.x - player.x, s.y - player.y)
            if d < 95 || s.t > 700 {
                burst(s.x, s.y - 20, 8, [hexC(0x3A3028)], kind: 0)
                squatch = nil
                set("squatchGone.\(day)")
                return
            }
            if s.t % 120 == 60 { s.x += 6 }
            squatch = s
            return
        }
        guard h >= 18 && h < 20.5, !flag("squatchGone.\(day)"), player.x < 420, player.y > 950 && player.y < 1350, t % 120 == 0 else { return }
        if Double.random(in: 0..<1) < 0.35 {
            let a = Double.random(in: -0.8...0.8)
            squatch = (player.x - cos(a) * 150, player.y + sin(a) * 60, 0)
        }
    }

    func drawSquatch(_ cv: CRCanvas, _ sx: Int, _ sy: Int) {
        guard let s = squatch else { return }
        let x = Int(s.x) - sx, y = Int(s.y) - sy
        let a = min(200, s.t * 4)
        cv.shadow(x, y, 8, 2, 50)
        cv.ellipseA(x, y - 22, 7, 14, hexC(0x2A2018), a)
        cv.ellipseA(x, y - 38, 5, 5, hexC(0x2A2018), a)
        cv.fillA(x - 9, y - 30, 3, 14, hexC(0x2A2018), a); cv.fillA(x + 7, y - 30, 3, 14, hexC(0x2A2018), a)
        cv.fillA(x - 5, y - 10, 4, 10, hexC(0x2A2018), a); cv.fillA(x + 2, y - 10, 4, 10, hexC(0x2A2018), a)
        if (s.t / 40) % 5 != 0 { cv.set(x - 2, y - 39, hexC(0xE8C070)); cv.set(x + 2, y - 39, hexC(0xE8C070)) }
    }

    // MARK: Stargazing

    struct StarState {
        var rx = 320.0, ry = 140.0
        var t = 0
        var msg = "", msgT = 0
    }

    struct Satellite { let id: String; let elena: String?; let x0, y0, vx, vy: Double; let nights: Int }

    static let satellites: [Satellite] = [
        Satellite(id: "s0", elena: "Gus", x0: 40, y0: 260, vx: 0.55, vy: -0.32, nights: 1),
        Satellite(id: "s1", elena: "Big Marla", x0: 600, y0: 60, vx: -0.4, vy: 0.22, nights: 2),
        Satellite(id: "s2", elena: "The Wobbler", x0: 120, y0: 30, vx: 0.32, vy: 0.3, nights: 3),
        Satellite(id: "s3", elena: nil, x0: 600, y0: 240, vx: -0.6, vy: -0.18, nights: 1),
        Satellite(id: "s4", elena: nil, x0: 20, y0: 120, vx: 0.7, vy: 0.05, nights: 2),
        Satellite(id: "s5", elena: nil, x0: 330, y0: 10, vx: 0.08, vy: 0.45, nights: 3),
        Satellite(id: "s6", elena: nil, x0: 620, y0: 160, vx: -0.5, vy: -0.25, nights: 1),
        Satellite(id: "s7", elena: nil, x0: 200, y0: 280, vx: 0.45, vy: -0.4, nights: 2),
    ]

    static let satNames = ["Pocket Moon", "Sir Blinks-a-Lot", "Carl", "The Night Owl", "Little Dipper Jr.", "Biscuit II", "Marge's Pie", "The Lookout",
                           "Hal's Hat", "Tumbleweed", "Ol' Reliable", "Wanda", "Firefly", "The Comma", "Second Breakfast", "Nova Scotia"]

    var stargazingOK: Bool { isNight && ex.weather < 2 }

    func openStars() {
        activity = .stars
        stars = StarState()
        sfx(CRSound.menuOpen)
    }

    /// Satellites visible tonight with their current screen position.
    func visibleSats() -> [(Satellite, Double, Double)] {
        CinderRidge.satellites.compactMap { s in
            guard (day + s.nights) % 3 != 0 else { return nil }
            let k = Double(stars.t)
            var x = s.x0 + s.vx * k, y = s.y0 + s.vy * k
            let W = Double(CinderRidge.W), H = 300.0
            x = (x.truncatingRemainder(dividingBy: W + 60) + W + 60).truncatingRemainder(dividingBy: W + 60) - 30
            y = (y.truncatingRemainder(dividingBy: H + 40) + H + 40).truncatingRemainder(dividingBy: H + 40) - 20
            return (s, x, y)
        }
    }

    func updateStars(_ p: PadInput) {
        stars.t += 1
        if stars.msgT > 0 { stars.msgT -= 1 }
        if p.p(.b) || p.startPressed { activity = nil; sfx(CRSound.menuClose); return }
        let sp = 2.2
        if p.h(.left) { stars.rx -= sp }; if p.h(.right) { stars.rx += sp }
        if p.h(.up) { stars.ry -= sp }; if p.h(.down) { stars.ry += sp }
        stars.rx = stars.rx.clamped(10, Double(CinderRidge.W - 10)); stars.ry = stars.ry.clamped(10, 290)
        guard p.p(.a) else { return }
        guard let hit = visibleSats().first(where: { hypot($0.1 - stars.rx, $0.2 - stars.ry) < 14 }) else {
            stars.msg = "Just a star. Keep looking for one that moves."; stars.msgT = 120
            return
        }
        let s = hit.0
        if let name = ex.sats[s.id] {
            stars.msg = "That's \(name). Right on schedule."; stars.msgT = 150
            sfx(CRSound.select)
            return
        }
        if let elena = s.elena {
            ex.sats[s.id] = elena
            sfx(CRSound.pageFound)
            activity = nil
            say([ln("wren", "Hal. There's one going \(s.vx > 0 ? "east" : "west"), low and steady."),
                 ln("hal", "...That's \(elena). Elena named that one. Huh. I haven't looked for \(elena) in a long time."),
                 ln("", "Logged \"\(elena)\" in your sky log. (\(ex.sats.count)/\(CinderRidge.satellites.count))", { [self] in ex.bond += 1 })], radio: true) { [self] in satDone() }
            return
        }
        var pool = CinderRidge.satNames.filter { n in !ex.sats.values.contains(n) }
        pool.shuffle()
        let opts = Array(pool.prefix(3))
        activity = nil
        sfx(CRSound.radioOn)
        say([
            ln("wren", "Hal, I've got a satellite nobody's named. Moving \(s.vx > 0 ? "east" : "west")."),
            ln("hal", "A new one? Elena would've lost her mind. It's yours, Nine. What are we calling it?"),
            ask("wren", "", opts.map { n in (n, [ln("hal", ["\"\(n)\". I love it. Logged.", "\"\(n)\"? Bold. I respect it.", "\"\(n)\". Elena would approve. She'd pretend not to, but she would."][n.count % 3], { [self] in
                ex.sats[s.id] = n; ex.bond += 1; sfx(CRSound.pageFound)
            })]) }),
        ], radio: true) { [self] in satDone() }
    }

    func satDone() {
        if ex.sats.count == CinderRidge.satellites.count && !flag("allSats") {
            set("allSats")
            ex.bond += 2
            radioCall("allSats", [ln("hal", "That's all eight. Every satellite over Cinder Ridge has a name now. I'm going to tell Elena. Actually... no. You tell her.")])
        }
        save()
    }

    func drawStars(_ cv: CRCanvas) {
        let W = CinderRidge.W, H = CinderRidge.H
        for y in 0..<H { cv.fill(0, y, W, 1, lerpC(hexC(0x05060F), hexC(0x1A1E3A), y * 256 / H)) }
        // Milky way
        for i in 0..<900 {
            let hsh = Noise.hash(i, 7, 3)
            let u = Double(hsh % 1000) / 1000, v = Double((hsh >> 10) % 1000) / 1000
            let x = Int(u * Double(W)), y = Int(60 + u * 160 + (v - 0.5) * 70)
            cv.blend(x, y, hexC(0xB8C0E8), 30 + Int(v * 40))
        }
        for i in 0..<380 {
            let hsh = Noise.hash(i, 1, 9)
            let x = Int(hsh % UInt32(W)), y = Int((hsh >> 12) % 300)
            let tw = (sin(Double(stars.t) * 0.05 + Double(i)) + 1) / 2
            let b = Int(80 + Double(hsh >> 24 & 0x7F) * 1.3 * (0.6 + tw * 0.4))
            cv.blend(x, y, hexC(0xFFFFFF), min(256, b))
            if hsh & 0x1F == 0 { cv.glow(x, y, 3, hexC(0xC8D8FF), 60) }
        }
        // Treeline silhouette
        for x in 0..<W {
            let hgt = 300 + Int(Noise.fbm(Double(x) / 60, 0, 12, octaves: 3) * 26) - (x % 11 < 5 ? (x % 11) * 2 : (10 - x % 11) * 2)
            cv.fill(x, hgt, 1, H - hgt, hexC(0x05070A))
        }
        for (s, x, y) in visibleSats() {
            let blink = (stars.t / 25) % 4 == 0
            cv.glow(Int(x), Int(y), 5, hexC(0xFFFFFF), blink ? 160 : 90)
            cv.set(Int(x), Int(y), hexC(0xFFFFFF))
            if let name = ex.sats[s.id] { cv.text(name, Int(x) + 6, Int(y) - 4, hexC(0xA8B8E8), alpha: 170) }
        }
        let rx = Int(stars.rx), ry = Int(stars.ry)
        cv.ring(rx, ry, 12, hexC(0xF0D070), 220); cv.ring(rx, ry, 13, hexC(0xF0D070), 120)
        cv.fill(rx - 18, ry, 6, 1, hexC(0xF0D070)); cv.fill(rx + 13, ry, 6, 1, hexC(0xF0D070))
        cv.fill(rx, ry - 18, 1, 6, hexC(0xF0D070)); cv.fill(rx, ry + 13, 1, 6, hexC(0xF0D070))
        cv.text("SKY LOG  \(ex.sats.count)/\(CinderRidge.satellites.count)", 14, 12, CinderRidge.accent)
        cv.text("Find the stars that move. Those are satellites.", 14, 26, CinderRidge.dimText)
        if stars.msgT > 0 { cv.textCentered(stars.msg, W / 2, 320, CinderRidge.cream, shadow: hexC(0x000000)) }
        hintBar(cv, "Telescope", [(.a, "Track"), (.b, "Step away")])
    }

    // MARK: Collections in the menu (LOG and ALBUM tabs)

    func updateCollectionTab(_ p: PadInput) {
        if menuTab == 3 {
            let n = CinderRidge.fishKinds.count
            if p.p(.up) { menuSel = (menuSel + n - 1) % n; sfx(CRSound.move) }
            if p.p(.down) { menuSel = (menuSel + 1) % n; sfx(CRSound.move) }
            if p.p(.left) { menuTab = 2; menuSel = 0; sfx(CRSound.move) }
            if p.p(.right) { menuTab = 4; menuSel = 0; sfx(CRSound.move) }
        } else {
            let n = CinderRidge.photoSubjects.count, cols = 4
            if p.p(.left) { if menuSel % cols == 0 { menuTab = 3; menuSel = 0 } else { menuSel -= 1 }; sfx(CRSound.move) }
            if p.p(.right) { if menuSel % cols == cols - 1 { menuTab = 5; menuSel = 0 } else { menuSel = min(n - 1, menuSel + 1) }; sfx(CRSound.move) }
            if p.p(.up) { menuSel = (menuSel - cols + n) % n; sfx(CRSound.move) }
            if p.p(.down) { menuSel = (menuSel + cols) % n; sfx(CRSound.move) }
        }
    }

    func drawLogTab(_ cv: CRCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        cv.text("FISH LOG  \(ex.fishLog.count)/\(CinderRidge.fishKinds.count)", x + 4, y + 2, CinderRidge.accent)
        let kinds = CinderRidge.fishKinds
        let first = max(0, min(menuSel - 4, kinds.count - 9))
        for (row, i) in (first..<min(kinds.count, first + 9)).enumerated() {
            let k = kinds[i]
            let ry = y + 20 + row * 21
            let got = ex.fishLog[k.id] != nil
            if i == menuSel { cv.roundRect(x, ry - 3, 236, 20, 3, hexC(0x4A3424), 255) }
            let img = CinderRidge.fishSprite(k)
            if got { cv.blit(img, x + 4, ry) } else { cv.blitTint(img, x + 4, ry, hexC(0x3A2A20), 256) }
            cv.text(got ? CRCanvas.fit(k.name, 150) : "???", x + 34, ry + 2, got ? CinderRidge.cream : CinderRidge.dimText)
            if let best = ex.fishLog[k.id] { cv.textRight("\(best) cm", x + 230, ry + 2, CinderRidge.dimText) }
        }
        let k = kinds[min(menuSel, kinds.count - 1)]
        let dx = x + 250
        cv.roundRect(dx, y, w - 250, 150, 4, hexC(0x241A14), 255)
        if ex.fishLog[k.id] != nil {
            cv.text(k.name, dx + 10, y + 8, hexC(0xFFFFFF))
            for (i, l) in CRCanvas.wrap(k.note, w - 274).enumerated() { cv.text(l, dx + 10, y + 26 + i * 13, CinderRidge.cream) }
            var where_: [String] = []
            if k.waters.contains(0) { where_.append("lake") }; if k.waters.contains(1) { where_.append("river") }; if k.waters.contains(2) { where_.append("cave") }
            cv.text("Found in: " + where_.joined(separator: ", "), dx + 10, y + 100, CinderRidge.dimText)
            cv.text(k.price > 0 ? "Marge pays $\(k.price)" : "Not for sale", dx + 10, y + 114, hexC(0xF0D070))
        } else {
            cv.text("Not caught yet.", dx + 10, y + 8, CinderRidge.dimText)
            if k.night { cv.text("Hint: bites after dark or in the rain.", dx + 10, y + 26, CinderRidge.dimText) }
            if let r = k.hours { cv.text("Hint: around \(Int(r.lowerBound)):00 to \(Int(r.upperBound)):00.", dx + 10, y + 26, CinderRidge.dimText) }
        }
        let bagN = ex.fishBag.values.reduce(0, +)
        cv.text("In your creel: \(bagN) fish ($\(fishValue()))", dx, y + 162, CinderRidge.cream)
        cv.text("SKY LOG  \(ex.sats.count)/\(CinderRidge.satellites.count)", dx, y + 182, CinderRidge.accent)
        let names = CinderRidge.satellites.map { ex.sats[$0.id] ?? "· · ·" }
        for (i, n) in names.enumerated() { cv.text(CRCanvas.fit(n, 140), dx + (i % 2) * 150, y + 198 + (i / 2) * 13, ex.sats.isEmpty ? CinderRidge.dimText : CinderRidge.cream) }
    }

    func drawAlbumTab(_ cv: CRCanvas, _ x: Int, _ y: Int, _ w: Int, _ h: Int) {
        cv.text("PHOTO ALBUM  \(ex.photos.count)/\(CinderRidge.photoSubjects.count)", x + 4, y + 2, CinderRidge.accent)
        let cols = 4, cw = 104, ch = 62
        for (i, s) in CinderRidge.photoSubjects.enumerated() {
            let cx = x + (i % cols) * (cw + 6), cy = y + 18 + (i / cols) * (ch + 4)
            let sel = i == menuSel
            cv.roundRect(cx, cy, cw, ch, 3, sel ? CinderRidge.accent : hexC(0xE8DCC0), 255)
            if let th = photoThumbs[s.id], th.count == 96 * 54 {
                for yy in 0..<54 { for xx in 0..<96 {
                    let v = th[yy * 96 + xx]
                    cv.set(cx + 4 + xx, cy + 4 + yy, rgb(Int((v >> 11) & 31) * 255 / 31, Int((v >> 5) & 63) * 255 / 63, Int(v & 31) * 255 / 31))
                } }
            } else if ex.photos.contains(s.id) {
                cv.fill(cx + 4, cy + 4, 96, 54, hexC(0x4A3C30))
                for (k, l) in CRCanvas.wrap(s.name, 88).prefix(2).enumerated() { cv.textCentered(l, cx + cw / 2, cy + 18 + k * 13, CinderRidge.cream) }
            } else {
                cv.fill(cx + 4, cy + 4, 96, 54, hexC(0x3A3028))
                cv.textCentered("?", cx + cw / 2, cy + 24, CinderRidge.dimText)
            }
        }
        let s = CinderRidge.photoSubjects[min(menuSel, CinderRidge.photoSubjects.count - 1)]
        let got = ex.photos.contains(s.id)
        let dx = x + 4 * (cw + 6) + 4
        cv.text(got ? s.name : "Not photographed yet", dx, y + 20, got ? hexC(0xFFFFFF) : CinderRidge.dimText)
        if got { for (i, l) in CRCanvas.wrap(s.comment, w - (dx - x) - 4).prefix(9).enumerated() { cv.text(l, dx, y + 38 + i * 13, CinderRidge.cream) } }
        cv.text("Film: \(count("film"))", dx, y + h - 44, CinderRidge.dimText)
        cv.text("Diaz pays $5", dx, y + h - 30 + 14, CinderRidge.dimText)
    }
}
