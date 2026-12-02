import Foundation

/// Identifies which console a disc image belongs to by peeking at its headers.
enum DiscProbe {
    static func system(for url: URL, ext: String) -> SystemID? {
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        switch ext {
        case "bin":
            if let id = fromDisc(head(url, 2 << 20), size: size) { return id }
            return size > 16 * 1024 * 1024 ? .psx : .genesis
        case "cue", "ccd", "mds":
            if let track = firstTrack(of: url, ext: ext), let id = fromDisc(head(track, 2 << 20), size: fileSize(track)) { return id }
            return .psx
        case "img":
            return fromDisc(head(url, 2 << 20), size: size) ?? .psx
        case "iso":
            let data = head(url, 2 << 20)
            if let id = nintendo(data) { return id }
            if isXbox(url, data) { return .xbox }
            if let id = fromDisc(data, size: size) { return id }
            return size > 900 * 1024 * 1024 ? .ps2 : .psx
        case "rvz":
            return nintendo(head(url, 4096), scan: true) ?? .gamecube
        case "pbp":
            let data = head(url, 1 << 20)
            return contains(data, "PSISOIMG") || contains(data, "PSTITLEIMG") ? .psx : .psp
        case "cso":
            return .psp
        case "xiso":
            return .xbox
        case "chd":
            return chd(url)
        default:
            return nil
        }
    }

    // MARK: Signatures

    /// Xbox discs carry "MICROSOFT*XBOX*MEDIA" at sector 32 of the game partition. Trimmed XISOs start
    /// with the game partition; full Redump images have it 0x18300000 bytes in.
    static func isXbox(_ url: URL, _ d: Data) -> Bool {
        let magic = Array("MICROSOFT*XBOX*MEDIA".utf8)
        if d.count >= 0x10000 + magic.count, Array(d[(d.startIndex + 0x10000)..<(d.startIndex + 0x10000 + magic.count)]) == magic { return true }
        guard let fh = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? fh.close() }
        for offset in [UInt64(0x18310000), UInt64(0x0FD90000 + 0x10000)] {
            try? fh.seek(toOffset: offset)
            if let h = try? fh.read(upToCount: magic.count), Array(h) == magic { return true }
        }
        return false
    }

    /// GameCube and Wii discs carry a magic word in the disc header.
    static func nintendo(_ d: Data, scan: Bool = false) -> SystemID? {
        let gc: [UInt8] = [0xC2, 0x33, 0x9F, 0x3D], wii: [UInt8] = [0x5D, 0x1C, 0x9E, 0xA3]
        if !scan {
            if d.count >= 0x20, Array(d[0x1C..<0x20]) == gc { return .gamecube }
            if d.count >= 0x1C, Array(d[0x18..<0x1C]) == wii { return .wii }
            return nil
        }
        if find(d, wii) != nil { return .wii }
        if find(d, gc) != nil { return .gamecube }
        return nil
    }

    /// Sega and Sony discs, raw (2352-byte) or cooked (2048-byte) sectors.
    static func fromDisc(_ d: Data, size: Int) -> SystemID? {
        if d.isEmpty { return nil }
        let first = d.prefix(64)
        if contains(first, "SEGA SEGASATURN") { return .saturn }
        if contains(first, "SEGA SEGAKATANA") { return .dreamcast }
        if contains(d, "PSP GAME") || contains(d, "UMD_DATA") { return .psp }
        if contains(d, "BOOT2") { return .ps2 }
        if contains(d, "PLAYSTATION") { return size > 900 * 1024 * 1024 ? .ps2 : .psx }
        return nil
    }

    /// CHD files describe their track type in metadata: GD-ROM means Dreamcast, DVD means PS2.
    static func chd(_ url: URL) -> SystemID {
        let d = head(url, 64 << 10)
        guard d.count > 0x38, contains(d.prefix(8), "MComprHD") else { return .psx }
        var meta = Int(be64(d, 0x30))
        guard let fh = try? FileHandle(forReadingFrom: url) else { return .psx }
        defer { try? fh.close() }
        var hops = 0
        while meta > 0 && hops < 64 {
            hops += 1
            try? fh.seek(toOffset: UInt64(meta))
            guard let h = try? fh.read(upToCount: 16), h.count == 16 else { break }
            let tag = String(decoding: h.prefix(4), as: UTF8.self)
            if tag == "CHGD" { return .dreamcast }
            if tag == "DVD " { return .ps2 }
            meta = Int(be64(h, 8))
        }
        return .psx
    }

    // MARK: Helpers

    static func firstTrack(of sheet: URL, ext: String) -> URL? {
        let dir = sheet.deletingLastPathComponent()
        if ext == "ccd" { return [dir.appendingPathComponent(sheet.deletingPathExtension().lastPathComponent + ".img")].first { FileManager.default.fileExists(atPath: $0.path) } }
        if ext == "mds" { return [dir.appendingPathComponent(sheet.deletingPathExtension().lastPathComponent + ".mdf")].first { FileManager.default.fileExists(atPath: $0.path) } }
        guard let text = try? String(contentsOf: sheet, encoding: .utf8) else { return nil }
        for line in text.split(whereSeparator: \.isNewline) where line.trimmingCharacters(in: .whitespaces).uppercased().hasPrefix("FILE") {
            let parts = line.split(separator: "\"")
            if parts.count >= 2 { return dir.appendingPathComponent(String(parts[1])) }
        }
        return nil
    }

    static func head(_ url: URL, _ n: Int) -> Data {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return Data() }
        defer { try? fh.close() }
        return (try? fh.read(upToCount: n)) ?? Data()
    }

    static func fileSize(_ url: URL) -> Int { (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0 }

    static func contains<D: DataProtocol>(_ d: D, _ s: String) -> Bool { find(Data(d), Array(s.utf8)) != nil }

    static func find(_ d: Data, _ pattern: [UInt8]) -> Int? {
        guard !pattern.isEmpty, d.count >= pattern.count else { return nil }
        return d.withUnsafeBytes { raw -> Int? in
            let b = raw.bindMemory(to: UInt8.self)
            let first = pattern[0], n = pattern.count
            var i = 0
            while i <= b.count - n {
                if b[i] == first {
                    var j = 1
                    while j < n && b[i + j] == pattern[j] { j += 1 }
                    if j == n { return i }
                }
                i += 1
            }
            return nil
        }
    }

    static func be64(_ d: Data, _ o: Int) -> UInt64 {
        var v: UInt64 = 0
        for i in 0..<8 { v = v << 8 | UInt64(d[d.startIndex + o + i]) }
        return v
    }
}
