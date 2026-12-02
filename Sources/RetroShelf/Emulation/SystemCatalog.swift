import SwiftUI
import AppKit

enum SystemID: String, Codable, CaseIterable, Identifiable {
    case original, nes, snes, genesis, sms, gamegear, pce, gb, gbc, gba, n64, psx, arcade, atari2600, atari7800
    case saturn, ps2, dreamcast, gamecube, wii, nds, psp, xbox
    var id: String { rawValue }
}

/// How a system's games are drawn on the shelf.
enum CartStyle { case shelfOriginal, tallGray, wideGray, blackCart, smallSquare, smallWide, ridgedWide, discCase, pcb, hucard, woodgrain }

struct CoreInfo: Identifiable, Hashable {
    let id: String          // e.g. "snes9x"
    let name: String
    var file: String { "\(id)_libretro.dylib" }
    var note: String? = nil
}

/// A standalone emulator app used for systems that have no libretro core.
struct ExternalApp {
    let name: String
    /// App bundle names to look for in /Applications and ~/Applications.
    let bundleNames: [String]
    let bundleIDs: [String]
    let website: String
    /// Command-line arguments that open a game file.
    let arguments: (String) -> [String]

    func appURL() -> URL? {
        let fm = FileManager.default
        let dirs = [URL(fileURLWithPath: "/Applications"), fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
        for dir in dirs {
            for name in bundleNames {
                let u = dir.appendingPathComponent(name)
                if fm.fileExists(atPath: u.path) { return u }
            }
        }
        for id in bundleIDs {
            if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) { return u }
        }
        return nil
    }

    var isInstalled: Bool { appURL() != nil }
}

struct SystemInfo: Identifiable {
    let id: SystemID
    let name: String
    let short: String
    let maker: String
    let year: Int
    let extensions: [String]
    let cores: [CoreInfo]
    let style: CartStyle
    let colorHex: UInt32
    let accentHex: UInt32
    var color: Color { Color(hex: colorHex) }
    var accent: Color { Color(hex: accentHex) }
    var biosNote: String? = nil
    /// Use the d-pad as an analog stick for keyboard players (3D systems).
    var dpadAsAnalog = false
    /// Set for systems played through a separate emulator app instead of a libretro core.
    var external: ExternalApp? = nil
}

enum Systems {
    static let all: [SystemInfo] = [
        SystemInfo(id: .original, name: "RetroShelf Originals", short: "Originals", maker: "RetroShelf", year: 2026,
                   extensions: [], cores: [], style: .shelfOriginal, colorHex: (0xE43B44), accentHex: (0xFEE761)),
        SystemInfo(id: .nes, name: "Nintendo Entertainment System", short: "NES", maker: "Nintendo", year: 1985,
                   extensions: ["nes", "fds", "unf", "unif"],
                   cores: [CoreInfo(id: "fceumm", name: "FCEUmm"), CoreInfo(id: "nestopia", name: "Nestopia UE"), CoreInfo(id: "mesen", name: "Mesen")],
                   style: .tallGray, colorHex: (0x9A9AA0), accentHex: (0xC4262E)),
        SystemInfo(id: .snes, name: "Super Nintendo", short: "SNES", maker: "Nintendo", year: 1991,
                   extensions: ["sfc", "smc", "swc", "fig", "bs"],
                   cores: [CoreInfo(id: "snes9x", name: "Snes9x"), CoreInfo(id: "bsnes", name: "bsnes", note: "Most accurate, uses more CPU")],
                   style: .wideGray, colorHex: (0xB8B8C2), accentHex: (0x5B4FA8)),
        SystemInfo(id: .genesis, name: "Sega Genesis / Mega Drive", short: "Genesis", maker: "Sega", year: 1989,
                   extensions: ["md", "gen", "smd", "68k", "sgd"],
                   cores: [CoreInfo(id: "genesis_plus_gx", name: "Genesis Plus GX"), CoreInfo(id: "picodrive", name: "PicoDrive", note: "Also plays 32X")],
                   style: .blackCart, colorHex: (0x1E1E22), accentHex: (0x2F6FDB)),
        SystemInfo(id: .sms, name: "Sega Master System", short: "Master Sys", maker: "Sega", year: 1986,
                   extensions: ["sms"], cores: [CoreInfo(id: "genesis_plus_gx", name: "Genesis Plus GX")],
                   style: .blackCart, colorHex: (0x262626), accentHex: (0xD6252B)),
        SystemInfo(id: .gamegear, name: "Sega Game Gear", short: "Game Gear", maker: "Sega", year: 1990,
                   extensions: ["gg"], cores: [CoreInfo(id: "genesis_plus_gx", name: "Genesis Plus GX")],
                   style: .smallWide, colorHex: (0x2A2A2E), accentHex: (0x37B3E6)),
        SystemInfo(id: .pce, name: "PC Engine / TurboGrafx-16", short: "PC Engine", maker: "NEC", year: 1987,
                   extensions: ["pce", "sgx"], cores: [CoreInfo(id: "mednafen_pce_fast", name: "Beetle PCE Fast")],
                   style: .hucard, colorHex: (0xE9E3D2), accentHex: (0xE06A1B)),
        SystemInfo(id: .gb, name: "Game Boy", short: "Game Boy", maker: "Nintendo", year: 1989,
                   extensions: ["gb"],
                   cores: [CoreInfo(id: "gambatte", name: "Gambatte"), CoreInfo(id: "sameboy", name: "SameBoy"), CoreInfo(id: "mgba", name: "mGBA")],
                   style: .smallSquare, colorHex: (0xA7A7AD), accentHex: (0x8BAC0F)),
        SystemInfo(id: .gbc, name: "Game Boy Color", short: "GB Color", maker: "Nintendo", year: 1998,
                   extensions: ["gbc", "cgb"],
                   cores: [CoreInfo(id: "gambatte", name: "Gambatte"), CoreInfo(id: "sameboy", name: "SameBoy"), CoreInfo(id: "mgba", name: "mGBA")],
                   style: .smallSquare, colorHex: (0x3C3C44), accentHex: (0xF2B632)),
        SystemInfo(id: .gba, name: "Game Boy Advance", short: "GBA", maker: "Nintendo", year: 2001,
                   extensions: ["gba"], cores: [CoreInfo(id: "mgba", name: "mGBA")],
                   style: .smallWide, colorHex: (0x55555E), accentHex: (0x6A5ACD),
                   biosNote: "Optional: gba_bios.bin"),
        SystemInfo(id: .n64, name: "Nintendo 64", short: "N64", maker: "Nintendo", year: 1996,
                   extensions: ["n64", "z64", "v64", "ndd"],
                   cores: [CoreInfo(id: "mupen64plus_next", name: "Mupen64Plus-Next", note: "Uses OpenGL"), CoreInfo(id: "parallel_n64", name: "ParaLLEl N64")],
                   style: .ridgedWide, colorHex: (0x3A3A40), accentHex: (0x2E9E4F), dpadAsAnalog: true),
        SystemInfo(id: .psx, name: "PlayStation", short: "PS1", maker: "Sony", year: 1995,
                   extensions: ["cue", "chd", "pbp", "m3u", "ccd", "iso", "img"],
                   cores: [CoreInfo(id: "pcsx_rearmed", name: "PCSX ReARMed", note: "Works without a BIOS"),
                           CoreInfo(id: "swanstation", name: "SwanStation"), CoreInfo(id: "mednafen_psx", name: "Beetle PSX", note: "Needs BIOS")],
                   style: .discCase, colorHex: (0x1A1A1E), accentHex: (0xC9C9D1),
                   biosNote: "Recommended: scph5501.bin (US), scph5500.bin (JP), scph5502.bin (EU)"),
        SystemInfo(id: .arcade, name: "Arcade", short: "Arcade", maker: "Various", year: 1980,
                   extensions: ["zip", "7z"],
                   cores: [CoreInfo(id: "fbneo", name: "FinalBurn Neo"), CoreInfo(id: "mame2003_plus", name: "MAME 2003-Plus"),
                           CoreInfo(id: "mame2000", name: "MAME 2000", note: "For MAME 0.37b5-0.37b11 romsets")],
                   style: .pcb, colorHex: (0x1F6B3A), accentHex: (0xF2C14E),
                   biosNote: "Arcade sets must match the core's ROM set version (e.g. FBNeo). Games imported from a \"MAME 037b11\" folder use MAME 2000 automatically. BIOS zips like neogeo.zip go next to the game or here."),
        SystemInfo(id: .atari2600, name: "Atari 2600", short: "2600", maker: "Atari", year: 1977,
                   extensions: ["a26"], cores: [CoreInfo(id: "stella", name: "Stella")],
                   style: .woodgrain, colorHex: (0x231A14), accentHex: (0xD9762B)),
        SystemInfo(id: .atari7800, name: "Atari 7800", short: "7800", maker: "Atari", year: 1986,
                   extensions: ["a78"], cores: [CoreInfo(id: "prosystem", name: "ProSystem")],
                   style: .blackCart, colorHex: (0x16161A), accentHex: (0xC0392B)),
        SystemInfo(id: .saturn, name: "Sega Saturn", short: "Saturn", maker: "Sega", year: 1994,
                   extensions: ["cue", "chd", "ccd", "mds", "iso"],
                   cores: [CoreInfo(id: "yabause", name: "Yabause", note: "Works without a BIOS"),
                           CoreInfo(id: "mednafen_saturn", name: "Beetle Saturn", note: "Most accurate, needs BIOS"),
                           CoreInfo(id: "yabasanshiro", name: "YabaSanshiro", note: "Uses OpenGL")],
                   style: .discCase, colorHex: (0x2A2A2E), accentHex: (0x4F7FD0),
                   biosNote: "Beetle Saturn needs sega_101.bin (JP) or mpr-17933.bin (US/EU)"),
        SystemInfo(id: .ps2, name: "PlayStation 2", short: "PS2", maker: "Sony", year: 2000,
                   extensions: ["iso", "chd", "cso", "gz"],
                   cores: [CoreInfo(id: "pcsx2", name: "PCSX2", note: "Needs a PS2 BIOS, very demanding"),
                           CoreInfo(id: "play", name: "Play!", note: "No BIOS needed")],
                   style: .discCase, colorHex: (0x15151C), accentHex: (0x3A62C8),
                   biosNote: "PCSX2 needs a PS2 BIOS file in System/pcsx2/bios", dpadAsAnalog: true),
        SystemInfo(id: .dreamcast, name: "Sega Dreamcast", short: "Dreamcast", maker: "Sega", year: 1999,
                   extensions: ["gdi", "cdi", "chd"],
                   cores: [CoreInfo(id: "flycast", name: "Flycast", note: "Uses OpenGL")],
                   style: .discCase, colorHex: (0xE6E6E0), accentHex: (0xF07820),
                   biosNote: "Optional: dc/dc_boot.bin and dc/dc_flash.bin in System", dpadAsAnalog: true),
        SystemInfo(id: .gamecube, name: "Nintendo GameCube", short: "GameCube", maker: "Nintendo", year: 2001,
                   extensions: ["gcm", "gcz", "rvz", "ciso", "iso"],
                   cores: [CoreInfo(id: "dolphin", name: "Dolphin", note: "Uses OpenGL, demanding")],
                   style: .discCase, colorHex: (0x4B3D8F), accentHex: (0xC0B8E8), dpadAsAnalog: true),
        SystemInfo(id: .wii, name: "Nintendo Wii", short: "Wii", maker: "Nintendo", year: 2006,
                   extensions: ["wbfs", "wad", "rvz", "iso"],
                   cores: [CoreInfo(id: "dolphin", name: "Dolphin", note: "Uses OpenGL, demanding")],
                   style: .discCase, colorHex: (0xE8E8EC), accentHex: (0x2AA0E0), dpadAsAnalog: true),
        SystemInfo(id: .nds, name: "Nintendo DS", short: "DS", maker: "Nintendo", year: 2004,
                   extensions: ["nds", "dsi"],
                   cores: [CoreInfo(id: "melonds", name: "melonDS"), CoreInfo(id: "melondsds", name: "melonDS DS"),
                           CoreInfo(id: "desmume", name: "DeSmuME")],
                   style: .smallSquare, colorHex: (0x2A2A30), accentHex: (0x3AA0E6),
                   biosNote: "Optional: bios7.bin, bios9.bin, firmware.bin. Use the mouse for the touch screen."),
        SystemInfo(id: .psp, name: "PlayStation Portable", short: "PSP", maker: "Sony", year: 2004,
                   extensions: ["cso", "pbp", "iso", "chd"],
                   cores: [CoreInfo(id: "ppsspp", name: "PPSSPP", note: "Uses OpenGL")],
                   style: .discCase, colorHex: (0x18181E), accentHex: (0x6A7BE0), dpadAsAnalog: true),
        SystemInfo(id: .xbox, name: "Microsoft Xbox", short: "Xbox", maker: "Microsoft", year: 2001,
                   extensions: ["xiso", "iso"], cores: [],
                   style: .discCase, colorHex: (0x101410), accentHex: (0x6CC24A),
                   biosNote: "Xbox games run in the free xemu app (xemu.app). Set up its MCPX boot ROM, flash BIOS and hard disk image in xemu once, then games launch from here.",
                   dpadAsAnalog: true,
                   external: ExternalApp(name: "xemu", bundleNames: ["xemu.app", "Xemu.app"], bundleIDs: ["app.xemu.xemu", "com.xemu.xemu"],
                                         website: "https://xemu.app", arguments: { ["-dvd_path", $0] })),
    ]

    static func info(_ id: SystemID) -> SystemInfo { all.first { $0.id == id }! }

    /// Systems that can hold imported ROMs.
    static var emulated: [SystemInfo] { all.filter { $0.id != .original } }

    /// Extensions several systems share; these are identified from folder names or the disc itself.
    static let ambiguous: Set<String> = ["bin", "iso", "cue", "chd", "ccd", "img", "mds", "pbp", "rvz", "cso"]

    /// Picks the system for a file.
    static func detect(url: URL) -> SystemID? {
        let ext = url.pathExtension.lowercased()
        guard ambiguous.contains(ext) else { return all.first { $0.extensions.contains(ext) }?.id }
        if let hint = folderHint(url), ext == "bin" || info(hint).extensions.contains(ext) { return hint }
        return DiscProbe.system(for: url, ext: ext)
    }

    /// A system named by one of the file's parent folders, e.g. ".../Saturn/Game.cue".
    static func folderHint(_ url: URL) -> SystemID? {
        for comp in url.deletingLastPathComponent().pathComponents.reversed().prefix(3) {
            let c = comp.lowercased().replacingOccurrences(of: "_", with: " ").replacingOccurrences(of: "-", with: " ")
            for (w, id) in folderWords where c == w || (w.count > 3 && c.contains(w)) { return id }
        }
        return nil
    }

    /// Folder names that identify a system, most specific first (so "Gameboy Advance" wins over "Gameboy").
    static let folderWords: [(String, SystemID)] = [
        ("playstation 2", .ps2), ("playstation portable", .psp), ("ps2", .ps2), ("psp", .psp), ("psx", .psx), ("ps1", .psx),
        ("playstation", .psx), ("sega saturn", .saturn), ("saturn", .saturn), ("dreamcast", .dreamcast),
        ("gamecube", .gamecube), ("game cube", .gamecube), ("ngc", .gamecube), ("nintendo wii", .wii), ("wii", .wii),
        ("microsoft xbox", .xbox), ("xbox", .xbox), ("nintendo ds", .nds), ("nds", .nds),
        ("gameboy advance", .gba), ("game boy advance", .gba), ("gba", .gba),
        ("gameboy color", .gbc), ("game boy color", .gbc), ("gbc", .gbc), ("gameboy", .gb), ("game boy", .gb),
        ("nintendo 64", .n64), ("n64", .n64), ("super nintendo", .snes), ("snes", .snes), ("super famicom", .snes),
        ("sega cd", .genesis), ("sega genesis", .genesis), ("megadrive", .genesis), ("mega drive", .genesis), ("genesis", .genesis),
        ("master system", .sms), ("game gear", .gamegear), ("atari 2600", .atari2600), ("2600", .atari2600),
        ("atari 7800", .atari7800), ("7800", .atari7800), ("turbografx", .pce), ("pc engine", .pce),
        ("mame", .arcade), ("arcade", .arcade), ("fbneo", .arcade),
        ("nintendo entertainment system", .nes), ("famicom", .nes), ("nes", .nes), ("nintendo", .nes),
    ]

    /// The arcade core that matches a romset folder, e.g. "MAME 037b11" -> MAME 2000.
    static func arcadeCoreHint(_ url: URL) -> String? {
        for comp in url.deletingLastPathComponent().pathComponents.reversed().prefix(3) {
            let c = comp.lowercased().replacingOccurrences(of: " ", with: "").replacingOccurrences(of: "_", with: "")
            if c.contains("mame037") || c.contains("mame0.37") || c.contains("mame2000") { return "mame2000" }
            if c.contains("mame078") || c.contains("mame0.78") || c.contains("mame2003") { return "mame2003_plus" }
            if c.contains("fbneo") || c.contains("finalburn") { return "fbneo" }
        }
        return nil
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}
