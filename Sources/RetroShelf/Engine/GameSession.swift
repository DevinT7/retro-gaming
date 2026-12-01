import Foundation
import Observation
import AppKit

/// Anything that can be run frame-by-frame by a GameSession: a built-in game or a libretro core.
protocol EmulatorCore: AnyObject {
    var fps: Double { get }
    var sampleRate: Double { get }
    var aspectRatio: Double { get }
    var rotation: Int { get }
    var supportsSaveStates: Bool { get }
    func runFrame(pads: [Pad])
    func reset()
    func saveState() -> Data?
    func loadState(_ data: Data) -> Bool
    func flushSaveData()
    func shutdown()
}

/// Runs one game on a dedicated thread with a fixed timestep, independent of the display refresh rate.
@Observable
final class GameSession {
    enum Phase: Equatable { case loading, running, failed(String), ended }

    let entry: GameEntry
    let frames = FrameExchange()
    private(set) var phase: Phase = .loading
    var paused = false { didSet { pausedFlag.with { pausedValue = paused } } }
    var toast: String?
    private(set) var aspect: Double = 4.0 / 3.0
    private(set) var rotation = 0
    private(set) var supportsSaveStates = false
    private(set) var startedAt = Date()

    @ObservationIgnored private var core: EmulatorCore?
    @ObservationIgnored private var thread: Thread?
    @ObservationIgnored private let commandLock = UnfairLock()
    @ObservationIgnored private var commands: [(EmulatorCore) -> Void] = []
    @ObservationIgnored private let pausedFlag = UnfairLock()
    @ObservationIgnored private var pausedValue = false
    @ObservationIgnored private var running = true
    @ObservationIgnored private var stopCompletion: (() -> Void)?
    @ObservationIgnored private var toastTask: Task<Void, Never>?
    @ObservationIgnored private let makeCore: (GameSession) throws -> EmulatorCore

    init(entry: GameEntry, makeCore: @escaping (GameSession) throws -> EmulatorCore) {
        self.entry = entry
        self.makeCore = makeCore
    }

    func start() {
        let t = Thread { [weak self] in self?.threadMain() }
        t.name = "RetroShelf.emulation"
        t.qualityOfService = .userInteractive
        t.stackSize = 16 << 20
        thread = t
        t.start()
    }

    /// Queues work to run on the emulation thread between frames.
    func perform(_ work: @escaping (EmulatorCore) -> Void) {
        commandLock.with { commands.append(work) }
    }

    func stop(completion: @escaping () -> Void) {
        commandLock.with {
            stopCompletion = completion
            running = false
        }
    }

    func showToast(_ text: String) {
        DispatchQueue.main.async {
            self.toast = text
            self.toastTask?.cancel()
            self.toastTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(2.2))
                if !Task.isCancelled { self.toast = nil }
            }
        }
    }

    private func threadMain() {
        let core: EmulatorCore
        do {
            core = try makeCore(self)
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "\(error)"
            DispatchQueue.main.async { self.phase = .failed(message) }
            finish()
            return
        }
        self.core = core
        AudioOutput.shared.configure(inputRate: core.sampleRate)
        let fps = core.fps > 1 ? core.fps : 60
        DispatchQueue.main.async {
            self.aspect = core.aspectRatio
            self.rotation = core.rotation
            self.supportsSaveStates = core.supportsSaveStates
            self.phase = .running
            self.startedAt = Date()
        }

        var next = CACurrentMediaTime()
        var lastSaveFlush = next
        let input = InputManager.shared
        while true {
            let (keepRunning, pending) = commandLock.with { () -> (Bool, [(EmulatorCore) -> Void]) in
                let p = commands; commands.removeAll(); return (running, p)
            }
            for work in pending { work(core) }
            if !keepRunning { break }

            let isPaused = pausedFlag.with { pausedValue }
            if isPaused {
                Thread.sleep(forTimeInterval: 0.01)
                next = CACurrentMediaTime()
                continue
            }

            let ff = input.fastForwardHeld
            let frameTime = 1.0 / fps / (ff ? 4.0 : 1.0)
            let now = CACurrentMediaTime()
            if now < next {
                let wait = next - now
                if wait > 0.002 { Thread.sleep(forTimeInterval: wait - 0.001) }
                while CACurrentMediaTime() < next {}
                continue
            }
            // Run one frame; if we fell far behind (e.g. window drag), resync instead of spiralling.
            core.runFrame(pads: input.pads())
            next += frameTime
            if CACurrentMediaTime() - next > 0.25 { next = CACurrentMediaTime() }
            if ff { AudioOutput.shared.clear() }

            if now - lastSaveFlush > 30 {
                core.flushSaveData()
                lastSaveFlush = now
            }

            // Keep the aspect ratio in sync if the core changed geometry.
            if core.aspectRatio != aspectCache || core.rotation != rotationCache {
                aspectCache = core.aspectRatio; rotationCache = core.rotation
                let a = aspectCache, r = rotationCache
                DispatchQueue.main.async { self.aspect = a; self.rotation = r }
            }
        }
        core.flushSaveData()
        core.shutdown()
        self.core = nil
        finish()
    }

    @ObservationIgnored private var aspectCache = 0.0
    @ObservationIgnored private var rotationCache = 0

    private func finish() {
        AudioOutput.shared.clear()
        let completion = commandLock.with { stopCompletion }
        DispatchQueue.main.async {
            if case .failed = self.phase {} else { self.phase = .ended }
            completion?()
        }
    }
}
