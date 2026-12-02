import Foundation
import Observation
import AppKit

enum Paths {
    static let root: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("RetroShelf", isDirectory: true)
    }()
    static let cores = root.appendingPathComponent("Cores", isDirectory: true)
    static let system = root.appendingPathComponent("System", isDirectory: true)   // BIOS files
    static let saves = root.appendingPathComponent("Saves", isDirectory: true)
    static let states = root.appendingPathComponent("States", isDirectory: true)
    static let shots = root.appendingPathComponent("Screenshots", isDirectory: true)
    static let extracted = root.appendingPathComponent("Extracted", isDirectory: true)
    static let library = root.appendingPathComponent("library.json")

    static func ensure() {
        for dir in [root, cores, system, saves, states, shots, extracted] {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }
}

struct GameEntry: Identifiable, Codable, Hashable {
    var id: String
    var title: String
    var system: SystemID
    var path: String?
    var nativeID: String?
    var favorite = false
    var lastPlayed: Date?
    var playSeconds: Double = 0
    var addedAt = Date()
    var coreID: String?

    var isNative: Bool { nativeID != nil }
    var fileURL: URL? { path.map { URL(fileURLWithPath: $0) } }
    var fileMissing: Bool { path.map { !FileManager.default.fileExists(atPath: $0) } ?? false }

    /// A filesystem-safe base name for saves and states.
    var saveName: String {
        let base = fileURL?.deletingPathExtension().lastPathComponent ?? nativeID ?? id
        return base.replacingOccurrences(of: "/", with: "_")
    }

    var stateDirectory: URL { Paths.states.appendingPathComponent(system.rawValue, isDirectory: true) }
    var autoStateURL: URL { stateDirectory.appendingPathComponent("\(saveName).auto.state") }
    func stateURL(slot: Int) -> URL { stateDirectory.appendingPathComponent("\(saveName).slot\(slot).state") }
    var screenshotURL: URL { Paths.shots.appendingPathComponent("\(id.replacingOccurrences(of: "/", with: "_")).png") }
    var hasAutoState: Bool { !isNative && FileManager.default.fileExists(atPath: autoStateURL.path) }
}

enum LibraryCollection: Hashable {
    case all, originals, favorites, recent, system(SystemID)

    var title: String {
        switch self {
        case .all: "All Games"
        case .originals: "Originals"
        case .favorites: "Favorites"
        case .recent: "Recent"
        case .system(let id): Systems.info(id).short
        }
    }
}

@Observable
final class Library {
    private(set) var entries: [GameEntry] = []
    var lastImportSummary: String?

    init() {
        Paths.ensure()
        load()
        syncNativeGames()
    }

    private func load() {
        guard let data = try? Data(contentsOf: Paths.library) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        entries = (try? decoder.decode([GameEntry].self, from: data)) ?? []
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(entries) { try? data.write(to: Paths.library, options: .atomic) }
    }

    /// Built-in games are always present (favorites and play time persist).
    private func syncNativeGames() {
        let ids = Set(NativeGames.all.map(\.id))
        entries.removeAll { $0.nativeID != nil && !ids.contains($0.nativeID!) }
        for (i, game) in NativeGames.all.enumerated() {
            let entryID = "native:\(game.id)"
            if let idx = entries.firstIndex(where: { $0.id == entryID }) {
                entries[idx].title = game.title
            } else {
                entries.append(GameEntry(id: entryID, title: game.title, system: .original, nativeID: game.id,
                                         addedAt: Date(timeIntervalSince1970: Double(1_000_000 - i))))
            }
        }
        save()
    }

    func entries(in collection: LibraryCollection, search: String) -> [GameEntry] {
        var list: [GameEntry]
        switch collection {
        case .all: list = entries
        case .originals: list = entries.filter(\.isNative)
        case .favorites: list = entries.filter(\.favorite)
        case .recent: list = entries.filter { $0.lastPlayed != nil }.sorted { $0.lastPlayed! > $1.lastPlayed! }
        case .system(let id): list = entries.filter { $0.system == id }
        }
        if collection != .recent {
            list.sort { a, b in
                if a.isNative != b.isNative { return a.isNative }
                if a.isNative { return nativeOrder(a) < nativeOrder(b) }
                return a.title.localizedCaseInsensitiveCompare(b.title) == .orderedAscending
            }
        }
        let q = search.trimmingCharacters(in: .whitespaces)
        if !q.isEmpty {
            list = list.filter { $0.title.localizedCaseInsensitiveContains(q) || Systems.info($0.system).short.localizedCaseInsensitiveContains(q) }
        }
        return list
    }

    private func nativeOrder(_ e: GameEntry) -> Int { NativeGames.all.firstIndex { $0.id == e.nativeID } ?? 0 }

    var systemsWithGames: [SystemID] {
        let present = Set(entries.filter { !$0.isNative }.map(\.system))
        return Systems.emulated.map(\.id).filter(present.contains)
    }

    func entry(id: String) -> GameEntry? { entries.first { $0.id == id } }

    func update(_ id: String, _ change: (inout GameEntry) -> Void) {
        guard let i = entries.firstIndex(where: { $0.id == id }) else { return }
        change(&entries[i])
        save()
    }

    func toggleFavorite(_ id: String) { update(id) { $0.favorite.toggle() } }

    func remove(_ id: String) {
        entries.removeAll { $0.id == id && !$0.isNative }
        save()
    }

    // MARK: Importing

    /// Imports files and folders (recursively). Returns how many games were added.
    @discardableResult
    func importItems(_ urls: [URL]) -> Int {
        var added = 0, skipped = 0
        var files: [URL] = []
        for url in urls {
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                let en = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
                while let f = en?.nextObject() as? URL { files.append(f) }
            } else {
                files.append(url)
            }
        }
        // Tracks referenced by .cue/.m3u files shouldn't become separate entries.
        var referenced = Set<String>()
        for f in files where ["cue", "m3u"].contains(f.pathExtension.lowercased()) {
            for r in Library.referencedFiles(in: f) { referenced.insert(r.standardizedFileURL.path) }
        }
        let known = Set(entries.compactMap(\.path))
        for f in files {
            let std = f.standardizedFileURL
            if referenced.contains(std.path) { continue }
            guard var target = Library.resolveImport(std) else { skipped += 1; continue }
            if known.contains(target.url.path) { continue }
            target.title = Library.cleanTitle(target.title)
            entries.append(GameEntry(id: UUID().uuidString, title: target.title, system: target.system, path: target.url.path, coreID: target.coreID))
            added += 1
        }
        save()
        lastImportSummary = added == 0 && skipped > 0 ? "No playable games found in those files." : added == 1 ? "Added 1 game." : "Added \(added) games."
        return added
    }

    struct ImportTarget { var url: URL; var system: SystemID; var title: String; var coreID: String? = nil }

    /// Works out what a file is. Zipped console ROMs are extracted; arcade zips are used as-is.
    /// Folder names like "Atari 2600" or "MAME 037b11" help with files whose extension is shared.
    static func resolveImport(_ url: URL) -> ImportTarget? {
        let ext = url.pathExtension.lowercased()
        let title = url.deletingPathExtension().lastPathComponent
        let hint = Systems.folderHint(url)
        if ext == "zip" || ext == "7z" {
            if hint == .arcade || hint == nil, let core = Systems.arcadeCoreHint(url) {
                return ImportTarget(url: url, system: .arcade, title: title, coreID: core)
            }
            if ext == "zip", hint != .arcade, let inner = zipEntries(url).first(where: { name in
                let e = (name as NSString).pathExtension.lowercased()
                if e == "zip" || name.hasSuffix("/") { return false }
                if let hint, hint != .arcade, e == "bin" || Systems.info(hint).extensions.contains(e) { return true }
                return Systems.emulated.contains { $0.id != .arcade && $0.extensions.contains(e) }
            }) {
                // Console ROM inside a zip: extract it once into our library folder.
                let dest = Paths.extracted.appendingPathComponent(UUID().uuidString, isDirectory: true)
                try? FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
                let p = Process()
                p.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
                p.arguments = ["-o", "-qq", url.path, inner, "-d", dest.path]
                try? p.run(); p.waitUntilExit()
                let out = dest.appendingPathComponent(inner)
                guard FileManager.default.fileExists(atPath: out.path) else { return nil }
                let innerExt = out.pathExtension.lowercased()
                var sys = Systems.detect(url: out)
                if let hint, hint != .arcade, innerExt == "bin" || (Systems.ambiguous.contains(innerExt) && Systems.info(hint).extensions.contains(innerExt)) {
                    sys = hint
                }
                guard let sys else { return nil }
                return ImportTarget(url: out, system: sys, title: title)
            }
            return ImportTarget(url: url, system: .arcade, title: title, coreID: Systems.arcadeCoreHint(url))
        }
        guard let sys = Systems.detect(url: url) else { return nil }
        return ImportTarget(url: url, system: sys, title: title)
    }

    static func zipEntries(_ url: URL) -> [String] {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        p.arguments = ["-Z1", url.path]
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init)
    }

    static func referencedFiles(in sheet: URL) -> [URL] {
        guard let text = try? String(contentsOf: sheet, encoding: .utf8) else { return [] }
        let dir = sheet.deletingLastPathComponent()
        var out: [URL] = []
        for line in text.split(whereSeparator: \.isNewline) {
            let l = line.trimmingCharacters(in: .whitespaces)
            if sheet.pathExtension.lowercased() == "m3u" {
                if !l.isEmpty && !l.hasPrefix("#") { out.append(dir.appendingPathComponent(l)) }
            } else if l.uppercased().hasPrefix("FILE"), let a = l.firstIndex(of: "\""), let b = l.lastIndex(of: "\""), a < b {
                out.append(dir.appendingPathComponent(String(l[l.index(after: a)..<b])))
            }
        }
        return out
    }

    /// "Super Game (USA) (Rev 1) [!]" -> "Super Game"
    static func cleanTitle(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "_", with: " ")
        t = t.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression)
        t = t.trimmingCharacters(in: .whitespaces)
        // "Legend, The" -> "The Legend"
        if let r = t.range(of: #", (The|A|An)$"#, options: .regularExpression) {
            let article = t[r].dropFirst(2)
            t = "\(article) \(t[..<r.lowerBound])"
        }
        return t.isEmpty ? s : t
    }
}
