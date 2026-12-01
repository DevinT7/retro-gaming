import SwiftUI

enum SystemID: String, Codable, CaseIterable, Identifiable {
    case original, nes, snes, genesis, sms, gamegear, pce, gb, gbc, gba, n64, psx, arcade, atari2600, atari7800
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
                   cores: [CoreInfo(id: "fbneo", name: "FinalBurn Neo"), CoreInfo(id: "mame2003_plus", name: "MAME 2003-Plus")],
                   style: .pcb, colorHex: (0x1F6B3A), accentHex: (0xF2C14E),
                   biosNote: "Arcade sets must match the core's ROM set version (e.g. FBNeo). BIOS zips like neogeo.zip go next to the game or here."),
        SystemInfo(id: .atari2600, name: "Atari 2600", short: "2600", maker: "Atari", year: 1977,
                   extensions: ["a26"], cores: [CoreInfo(id: "stella", name: "Stella")],
                   style: .woodgrain, colorHex: (0x231A14), accentHex: (0xD9762B)),
        SystemInfo(id: .atari7800, name: "Atari 7800", short: "7800", maker: "Atari", year: 1986,
                   extensions: ["a78"], cores: [CoreInfo(id: "prosystem", name: "ProSystem")],
                   style: .blackCart, colorHex: (0x16161A), accentHex: (0xC0392B)),
    ]

    static func info(_ id: SystemID) -> SystemInfo { all.first { $0.id == id }! }

    /// Systems that can hold imported ROMs.
    static var emulated: [SystemInfo] { all.filter { $0.id != .original } }

    /// Picks the system for a file. `.bin` is ambiguous (Genesis cart vs PS1 track) so we use size.
    static func detect(url: URL) -> SystemID? {
        let ext = url.pathExtension.lowercased()
        if ext == "bin" {
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            return size > 16 * 1024 * 1024 ? .psx : .genesis
        }
        return all.first { $0.extensions.contains(ext) }?.id
    }
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}
