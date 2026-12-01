import Foundation
import AppKit

/// Headless checks run with `RetroShelf --selftest <outdir> [corePath]`.
/// Renders every built-in game after scripted input, and drives a libretro core if given.
enum SelfTest {
    static func run(args: [String]) -> Never {
        let out = URL(fileURLWithPath: args.count > 2 ? args[2] : FileManager.default.currentDirectoryPath)
        try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        var failures = 0

        for info in NativeGames.all {
            let core = NativeCore(info: info, output: nil)
            let fb = Framebuffer(width: 320, height: 240)
            let exchange = FrameExchange()
            let probe = NativeCore(info: info, output: exchange)
            // Title, then press start, then mash a scripted input pattern.
            var frames = 0
            let started = Date()
            for f in 0..<1500 {
                var pad: Pad = []
                if f == 60 || f == 62 { pad.insert(.start) }
                if f > 200 {
                    let dirs: [Pad] = [.left, .up, .right, .down]
                    pad.insert(dirs[(f / 45) % 4])
                    if f % 9 < 3 { pad.insert(.a) }
                }
                probe.runFrame(pads: [pad, []])
                frames += 1
                if f == 30 || f == 400 || f == 1499 {
                    exchange.read { px, w, h, _ in
                        let img = Framebuffer.makeCGImage(pixels: Array(UnsafeBufferPointer(start: px, count: w * h)), width: w, height: h)
                        try? img?.pngData()?.write(to: out.appendingPathComponent("\(info.id)-\(f).png"))
                    }
                }
            }
            let ms = Date().timeIntervalSince(started) * 1000 / Double(frames)
            _ = core; _ = fb
            print(String(format: "game %-13@ ok  %.3f ms/frame", info.id as NSString, ms))
            AudioOutput.shared.clear()
        }

        // Glitch Maze generator validity across many seeds.
        let maze = GlitchMaze(ctx: GameContext(gameID: "test", synth: ChipSynth(sampleRate: 48000)))
        for seed in 1...60 {
            maze.buildMaze(seed: UInt64(seed * 7919 + 13))
            if !maze.mazeValid() { print("maze seed \(seed) INVALID"); failures += 1 }
        }
        print("maze generator checked 60 seeds")

        if args.count > 3 && args[3] != "-" {
            failures += testCore(path: args[3], out: out)
        }
        menuShots(out: out)
        print(failures == 0 ? "SELFTEST PASS" : "SELFTEST FAIL (\(failures))")
        exit(failures == 0 ? 0 : 1)
    }

    /// Renders each menu scene to PNG so the pixel UI can be reviewed headlessly.
    static func menuShots(out: URL) {
        let model = AppModel()
        func save(_ name: String, _ theme: Theme, w: Int = 480, h: Int = 300, setup: (ConsoleMenu) -> Void = { _ in }) {
            let m = ConsoleMenu(model: model)
            m.themeOverride = theme
            m.isSnapshot = true
            setup(m)
            if let img = m.renderSnapshot(width: w, height: h, scale: 3), let png = img.pngData() {
                try? png.write(to: out.appendingPathComponent("menu-\(name).png"))
            }
        }
        for theme in Theme.allCases {
            save("\(theme.rawValue)-library", theme)
            save("\(theme.rawValue)-wide", theme, w: 560, h: 300)
            model.optionsOpen = true
            save("\(theme.rawValue)-options", theme)
            model.optionsOpen = false
            model.dialog = MenuDialog(title: "EMULATOR NEEDED", message: "Super Nintendo games need the free Snes9x core. Download it from the libretro buildbot (usually 1-10 MB)?", buttons: ["DOWNLOAD & PLAY", "CANCEL"]) { _ in }
            save("\(theme.rawValue)-dialog", theme)
            model.dialog = nil
        }
        model.selectedID = AppModel.addSlotID
        save("shelf-addslot", .shelf)
        print("menu shots written")
    }

    static func testCore(path: String, out: URL) -> Int {
        let rom = out.appendingPathComponent("test.rstest")
        try? Data([1, 2, 3, 4]).write(to: rom)
        let entry = GameEntry(id: "test", title: "Test", system: .nes, path: rom.path)
        let session = GameSession(entry: entry) { s in
            try LibretroCore(corePath: path, romPath: rom.path, system: Systems.info(.nes), session: s)
        }
        do {
            let core = try LibretroCore(corePath: path, romPath: rom.path, system: Systems.info(.nes), session: session)
            for i in 0..<120 { core.runFrame(pads: [i > 30 ? [.right, .down, .a] : [], []]) }
            guard let state = core.saveState() else { print("core: no save state"); return 1 }
            for _ in 0..<30 { core.runFrame(pads: [[.left], []]) }
            guard core.loadState(state) else { print("core: load state failed"); return 1 }
            core.runFrame(pads: [[], []])
            session.frames.read { px, w, h, serial in
                print("core frame \(w)x\(h) serial \(serial) fps \(core.fps) rate \(core.sampleRate)")
                let img = Framebuffer.makeCGImage(pixels: Array(UnsafeBufferPointer(start: px, count: w * h)), width: w, height: h)
                try? img?.pngData()?.write(to: out.appendingPathComponent("core.png"))
            }
            core.flushSaveData()
            core.shutdown()
            print("core: ok (save state \(state.count) bytes)")
            return 0
        } catch {
            print("core: FAILED \(error)")
            return 1
        }
    }
}
