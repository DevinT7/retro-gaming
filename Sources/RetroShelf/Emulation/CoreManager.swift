import Foundation
import Observation

/// Finds, downloads and removes libretro cores. Cores come from the official
/// libretro buildbot and are only downloaded when the user asks.
@Observable
final class CoreManager {
    static let shared = CoreManager()

    enum InstallState: Equatable { case downloading(Double), failed(String) }
    private(set) var states: [String: InstallState] = [:]
    private(set) var revision = 0   // bumps when installed set changes

    static var arch: String {
        #if arch(arm64)
        "arm64"
        #else
        "x86_64"
        #endif
    }

    static func downloadURL(_ core: CoreInfo) -> URL {
        URL(string: "https://buildbot.libretro.com/nightly/apple/osx/\(arch)/latest/\(core.file).zip")!
    }

    /// Other places a core might already live (e.g. an existing RetroArch install).
    private var searchDirs: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [Paths.cores,
                home.appendingPathComponent("Library/Application Support/RetroArch/cores"),
                URL(fileURLWithPath: "/Applications/RetroArch.app/Contents/Resources/cores")]
    }

    func path(for core: CoreInfo) -> URL? {
        _ = revision
        for dir in searchDirs {
            let p = dir.appendingPathComponent(core.file)
            if FileManager.default.fileExists(atPath: p.path) { return p }
        }
        return nil
    }

    func isInstalled(_ core: CoreInfo) -> Bool { path(for: core) != nil }
    func isManaged(_ core: CoreInfo) -> Bool { path(for: core)?.deletingLastPathComponent().standardizedFileURL == Paths.cores.standardizedFileURL }

    /// The core to use for a game: the entry's override, the user's per-system pick, or the first installed.
    func preferredCore(for system: SystemInfo, override: String? = nil) -> CoreInfo? {
        if let override, let c = system.cores.first(where: { $0.id == override }), isInstalled(c) { return c }
        if let pick = UserDefaults.standard.string(forKey: "core.\(system.id.rawValue)"),
           let c = system.cores.first(where: { $0.id == pick }), isInstalled(c) { return c }
        return system.cores.first(where: isInstalled)
    }

    func setDefault(_ core: CoreInfo, for system: SystemID) {
        UserDefaults.standard.set(core.id, forKey: "core.\(system.rawValue)")
        revision += 1
    }

    func defaultCoreID(for system: SystemInfo) -> String? { preferredCore(for: system)?.id }

    @MainActor
    func install(_ core: CoreInfo) async throws {
        states[core.id] = .downloading(0)
        do {
            let (tmp, response) = try await URLSession.shared.download(from: Self.downloadURL(core), delegate: ProgressDelegate { [weak self] p in
                Task { @MainActor in self?.states[core.id] = .downloading(p) }
            })
            if let http = response as? HTTPURLResponse, http.statusCode != 200 {
                throw CoreError.loadFailed("The download server returned \(http.statusCode).")
            }
            let work = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: work) }
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
            p.arguments = ["-x", "-k", tmp.path, work.path]
            try p.run(); p.waitUntilExit()
            let extracted = work.appendingPathComponent(core.file)
            guard p.terminationStatus == 0, FileManager.default.fileExists(atPath: extracted.path) else {
                throw CoreError.loadFailed("The downloaded archive didn't contain \(core.file).")
            }
            Paths.ensure()
            let dest = Paths.cores.appendingPathComponent(core.file)
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.moveItem(at: extracted, to: dest)
            states[core.id] = nil
            revision += 1
        } catch {
            states[core.id] = .failed((error as? LocalizedError)?.errorDescription ?? error.localizedDescription)
            throw error
        }
    }

    func remove(_ core: CoreInfo) {
        try? FileManager.default.removeItem(at: Paths.cores.appendingPathComponent(core.file))
        revision += 1
    }
}

private final class ProgressDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let onProgress: (Double) -> Void
    init(_ onProgress: @escaping (Double) -> Void) { self.onProgress = onProgress }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData bytesWritten: Int64,
                    totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        if totalBytesExpectedToWrite > 0 { onProgress(Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)) }
    }
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {}
}
