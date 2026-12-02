import Foundation
import CRetro

/// libretro environment command numbers.
private enum Env {
    static let experimental: UInt32 = 0x10000
    static let setRotation: UInt32 = 1
    static let getOverscan: UInt32 = 2
    static let getCanDupe: UInt32 = 3
    static let setMessage: UInt32 = 6
    static let shutdown: UInt32 = 7
    static let setPerformanceLevel: UInt32 = 8
    static let getSystemDirectory: UInt32 = 9
    static let setPixelFormat: UInt32 = 10
    static let setInputDescriptors: UInt32 = 11
    static let setHWRender: UInt32 = 14
    static let getVariable: UInt32 = 15
    static let setVariables: UInt32 = 16
    static let getVariableUpdate: UInt32 = 17
    static let setSupportNoGame: UInt32 = 18
    static let getLibretroPath: UInt32 = 19
    static let setFrameTimeCallback: UInt32 = 21
    static let getRumbleInterface: UInt32 = 23
    static let getInputDeviceCapabilities: UInt32 = 24
    static let getLogInterface: UInt32 = 27
    static let getPerfInterface: UInt32 = 28
    static let getCoreAssetsDirectory: UInt32 = 30
    static let getSaveDirectory: UInt32 = 31
    static let setSystemAVInfo: UInt32 = 32
    static let setSubsystemInfo: UInt32 = 34
    static let setControllerInfo: UInt32 = 35
    static let setMemoryMaps: UInt32 = 36 | experimental
    static let setGeometry: UInt32 = 37
    static let getUsername: UInt32 = 38
    static let getLanguage: UInt32 = 39
    static let setSupportAchievements: UInt32 = 42 | experimental
    static let setSerializationQuirks: UInt32 = 44
    static let getAudioVideoEnable: UInt32 = 47 | experimental
    static let getFastForwarding: UInt32 = 49 | experimental
    static let getTargetRefreshRate: UInt32 = 50 | experimental
    static let getInputBitmasks: UInt32 = 51 | experimental
    static let getCoreOptionsVersion: UInt32 = 52
    static let getPreferredHWRender: UInt32 = 56
    static let getMessageInterfaceVersion: UInt32 = 59
    static let getInputMaxUsers: UInt32 = 61
    static let setVariable: UInt32 = 70
}

enum CoreError: LocalizedError {
    case cannotOpen(String)
    case missingSymbol(String)
    case loadFailed(String)
    case fileMissing(String)

    var errorDescription: String? {
        switch self {
        case .cannotOpen(let s): "Couldn't open the emulator core. \(s)"
        case .missingSymbol(let s): "This doesn't look like a libretro core (missing \(s))."
        case .loadFailed(let s): s
        case .fileMissing(let s): "The game file is missing: \(s)"
        }
    }
}

/// Hosts a libretro core (a .dylib) and adapts it to EmulatorCore.
final class LibretroCore: EmulatorCore {
    /// libretro callbacks are plain C functions, so they reach the active instance through this.
    fileprivate static var active: LibretroCore?

    private let handle: UnsafeMutableRawPointer
    private let corePath: String
    private let romPath: String
    private let output: FrameExchange
    private weak var session: GameSession?
    private let system: SystemInfo

    // Entry points
    private let fnRun: rd_fn_void
    private let fnReset: rd_fn_void
    private let fnDeinit: rd_fn_void
    private let fnUnload: rd_fn_void
    private let fnSerializeSize: rd_fn_serialize_size
    private let fnSerialize: rd_fn_serialize
    private let fnUnserialize: rd_fn_unserialize
    private let fnMemData: rd_fn_get_memory_data
    private let fnMemSize: rd_fn_get_memory_size

    private(set) var fps: Double = 60
    private(set) var sampleRate: Double = 44100
    private(set) var aspectRatio: Double = 4.0 / 3.0
    private(set) var rotation = 0
    var supportsSaveStates: Bool { fnSerializeSize() > 0 }

    private var pixelFormat: UInt32 = 0     // 0RGB1555
    private var scratch: [UInt32] = []
    private var pads: [Pad] = [[], []]
    /// Mouse state this frame, for touch screens (pointer device) and mouse-aware cores.
    private var pointer = PointerState()
    private var mouseDelta = (x: 0.0, y: 0.0)
    private var lastFrameSize = (w: 1, h: 1)
    private var analogs: [AnalogState] = [AnalogState(), AnalogState()]
    private var variables: [String: String] = [:]
    private var cStrings: [UnsafeMutablePointer<CChar>] = []
    private var cache: [String: UnsafePointer<CChar>] = [:]
    private var gameData: Data?
    private var hw: retro_hw_render_callback?
    private var hwActive = false
    private var maxSize = (w: 640, h: 480)
    private var frameTime: retro_frame_time_callback?
    private var lastSRAM: Data?
    private var gameLoaded = false
    private var pendingAudio: [Int16] = []

    static let lut565: [UInt32] = (0..<65536).map { p in
        let r = (p >> 11) & 31, g = (p >> 5) & 63, b = p & 31
        return 0xFF00_0000 | UInt32((r << 3) | (r >> 2)) << 16 | UInt32((g << 2) | (g >> 4)) << 8 | UInt32((b << 3) | (b >> 2))
    }
    static let lut1555: [UInt32] = (0..<65536).map { p in
        let r = (p >> 10) & 31, g = (p >> 5) & 31, b = p & 31
        return 0xFF00_0000 | UInt32((r << 3) | (r >> 2)) << 16 | UInt32((g << 3) | (g >> 2)) << 8 | UInt32((b << 3) | (b >> 2))
    }

    init(corePath: String, romPath: String, system: SystemInfo, session: GameSession) throws {
        guard FileManager.default.fileExists(atPath: romPath) else { throw CoreError.fileMissing(romPath) }
        guard let h = dlopen(corePath, RTLD_LAZY | RTLD_LOCAL) else {
            throw CoreError.cannotOpen(String(cString: dlerror()))
        }
        handle = h
        self.corePath = corePath
        self.romPath = romPath
        self.system = system
        self.output = session.frames
        self.session = session

        func sym<T>(_ name: String, _ type: T.Type) throws -> T {
            guard let p = dlsym(h, name) else { throw CoreError.missingSymbol(name) }
            return unsafeBitCast(p, to: type)
        }
        let setEnv: rd_fn_set_environment, setVideo: rd_fn_set_video_refresh, setSample: rd_fn_set_audio_sample
        let setBatch: rd_fn_set_audio_sample_batch, setPoll: rd_fn_set_input_poll, setState: rd_fn_set_input_state
        let initFn: rd_fn_void, sysInfo: rd_fn_get_system_info, avInfo: rd_fn_get_system_av_info, loadGame: rd_fn_load_game
        let setPort: rd_fn_set_controller_port_device?
        do {
            setEnv = try sym("retro_set_environment", rd_fn_set_environment.self)
            setVideo = try sym("retro_set_video_refresh", rd_fn_set_video_refresh.self)
            setSample = try sym("retro_set_audio_sample", rd_fn_set_audio_sample.self)
            setBatch = try sym("retro_set_audio_sample_batch", rd_fn_set_audio_sample_batch.self)
            setPoll = try sym("retro_set_input_poll", rd_fn_set_input_poll.self)
            setState = try sym("retro_set_input_state", rd_fn_set_input_state.self)
            initFn = try sym("retro_init", rd_fn_void.self)
            sysInfo = try sym("retro_get_system_info", rd_fn_get_system_info.self)
            avInfo = try sym("retro_get_system_av_info", rd_fn_get_system_av_info.self)
            loadGame = try sym("retro_load_game", rd_fn_load_game.self)
            setPort = try? sym("retro_set_controller_port_device", rd_fn_set_controller_port_device.self)
            fnRun = try sym("retro_run", rd_fn_void.self)
            fnReset = try sym("retro_reset", rd_fn_void.self)
            fnDeinit = try sym("retro_deinit", rd_fn_void.self)
            fnUnload = try sym("retro_unload_game", rd_fn_void.self)
            fnSerializeSize = try sym("retro_serialize_size", rd_fn_serialize_size.self)
            fnSerialize = try sym("retro_serialize", rd_fn_serialize.self)
            fnUnserialize = try sym("retro_unserialize", rd_fn_unserialize.self)
            fnMemData = try sym("retro_get_memory_data", rd_fn_get_memory_data.self)
            fnMemSize = try sym("retro_get_memory_size", rd_fn_get_memory_size.self)
        } catch {
            dlclose(h)
            throw error
        }

        do {
            LibretroCore.active = self
            rd_set_log_sink { level, msg in
                guard let msg, level >= 2 else { return }
                NSLog("[core] %@", String(cString: msg).trimmingCharacters(in: .newlines))
            }
            setEnv(envCallback)
            initFn()
            setVideo(videoCallback)
            setSample(sampleCallback)
            setBatch(batchCallback)
            setPoll(pollCallback)
            setState(stateCallback)

            var info = retro_system_info()
            sysInfo(&info)
            let needFullPath = info.need_fullpath

            // Load the game.
            let pathC = strdup(romPath)!
            cStrings.append(pathC)
            var game = retro_game_info()
            game.path = UnsafePointer(pathC)
            if !needFullPath {
                let data = try Data(contentsOf: URL(fileURLWithPath: romPath))
                gameData = data
            }
            let ok: Bool = gameData.map { data in
                data.withUnsafeBytes { raw in
                    game.data = raw.baseAddress
                    game.size = data.count
                    return loadGame(&game)
                }
            } ?? loadGame(&game)
            guard ok else {
                fnDeinit()
                throw CoreError.loadFailed("The emulator couldn't start this game. It may be a bad dump, need a BIOS file, or need a different core.")
            }
            gameLoaded = true

            var av = retro_system_av_info()
            avInfo(&av)
            applyAV(av)
            setPort?(0, 1)
            setPort?(1, 1)

            if var cb = hw {
                let core = cb.context_type == 3 || cb.version_major >= 3
                guard rd_gl_create(Int32(maxSize.w), Int32(maxSize.h), core, cb.depth, cb.stencil) else {
                    fnUnload(); fnDeinit()
                    throw CoreError.loadFailed("This core needs OpenGL hardware rendering, which couldn't be set up.")
                }
                hwActive = true
                cb.context_reset?()
                hw = cb
            }
            loadSRAM()
        } catch {
            if LibretroCore.active === self { LibretroCore.active = nil }
            dlclose(h)
            throw error
        }
    }

    deinit {
        for p in cStrings { free(p) }
    }

    private func applyAV(_ av: retro_system_av_info) {
        if av.timing.fps > 1 { fps = av.timing.fps }
        if av.timing.sample_rate > 1000 { sampleRate = av.timing.sample_rate }
        applyGeometry(av.geometry)
        maxSize = (Int(max(av.geometry.max_width, av.geometry.base_width, 64)), Int(max(av.geometry.max_height, av.geometry.base_height, 64)))
    }

    private func applyGeometry(_ g: retro_game_geometry) {
        if g.aspect_ratio > 0.1 {
            aspectRatio = Double(g.aspect_ratio)
        } else if g.base_height > 0 {
            aspectRatio = Double(g.base_width) / Double(g.base_height)
        }
    }

    // MARK: EmulatorCore

    func runFrame(pads: [Pad]) {
        self.pads = pads
        let input = InputManager.shared
        analogs = [input.analog(player: 0), input.analog(player: 1)]
        let p = input.takePointer()
        mouseDelta = p.inside && pointer.inside ? (p.x - pointer.x, p.y - pointer.y) : (0, 0)
        pointer = p
        if hwActive { rd_gl_make_current() }
        if let ft = frameTime, let cb = ft.callback { cb(ft.reference) }
        fnRun()
        if !pendingAudio.isEmpty {
            pendingAudio.withUnsafeBufferPointer { AudioOutput.shared.push(int16: $0.baseAddress!, frames: $0.count / 2) }
            pendingAudio.removeAll(keepingCapacity: true)
        }
    }

    func reset() { fnReset() }

    func saveState() -> Data? {
        let size = fnSerializeSize()
        guard size > 0 else { return nil }
        var data = Data(count: size)
        let ok = data.withUnsafeMutableBytes { fnSerialize($0.baseAddress, size) }
        return ok ? data : nil
    }

    func loadState(_ data: Data) -> Bool {
        data.withUnsafeBytes { fnUnserialize($0.baseAddress, data.count) }
    }

    private var sramURL: URL {
        Paths.saves.appendingPathComponent(system.id.rawValue, isDirectory: true)
            .appendingPathComponent(URL(fileURLWithPath: romPath).deletingPathExtension().lastPathComponent + ".srm")
    }

    private func loadSRAM() {
        let size = fnMemSize(0)
        guard size > 0, let ptr = fnMemData(0), let data = try? Data(contentsOf: sramURL) else { return }
        data.prefix(size).withUnsafeBytes { ptr.copyMemory(from: $0.baseAddress!, byteCount: min(size, data.count)) }
        lastSRAM = data
    }

    func flushSaveData() {
        let size = fnMemSize(0)
        guard size > 0, let ptr = fnMemData(0) else { return }
        let data = Data(bytes: ptr, count: size)
        guard data != lastSRAM else { return }
        try? FileManager.default.createDirectory(at: sramURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: sramURL, options: .atomic)
        lastSRAM = data
    }

    func shutdown() {
        if hwActive {
            rd_gl_make_current()
            hw?.context_destroy?()
        }
        if gameLoaded { fnUnload() }
        fnDeinit()
        if hwActive { rd_gl_destroy(); hwActive = false }
        if LibretroCore.active === self { LibretroCore.active = nil }
        dlclose(handle)
    }

    // MARK: Callbacks

    private func persistent(_ s: String) -> UnsafePointer<CChar> {
        if let p = cache[s] { return p }
        let p = strdup(s)!
        cStrings.append(p)
        cache[s] = UnsafePointer(p)
        return UnsafePointer(p)
    }

    fileprivate func environment(_ cmd: UInt32, _ data: UnsafeMutableRawPointer?) -> Bool {
        switch cmd {
        case Env.setRotation:
            guard let data else { return false }
            rotation = Int(data.load(as: UInt32.self)) % 4
            return true
        case Env.getOverscan:
            data?.storeBytes(of: false, as: Bool.self); return true
        case Env.getCanDupe:
            data?.storeBytes(of: true, as: Bool.self); return true
        case Env.setMessage:
            if let msg = data?.assumingMemoryBound(to: retro_message.self).pointee.msg {
                session?.showToast(String(cString: msg))
            }
            return true
        case Env.shutdown:
            return false
        case Env.setPerformanceLevel, Env.setInputDescriptors, Env.setSupportNoGame, Env.setControllerInfo,
             Env.setMemoryMaps, Env.setSupportAchievements, Env.setSerializationQuirks, Env.setSubsystemInfo:
            return true
        case Env.getSystemDirectory, Env.getCoreAssetsDirectory:
            data?.assumingMemoryBound(to: UnsafePointer<CChar>?.self).pointee = persistent(Paths.system.path)
            return true
        case Env.getSaveDirectory:
            let dir = Paths.saves.appendingPathComponent(system.id.rawValue, isDirectory: true)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            data?.assumingMemoryBound(to: UnsafePointer<CChar>?.self).pointee = persistent(dir.path)
            return true
        case Env.getLibretroPath:
            data?.assumingMemoryBound(to: UnsafePointer<CChar>?.self).pointee = persistent(corePath)
            return true
        case Env.setPixelFormat:
            guard let fmt = data?.load(as: UInt32.self), fmt <= 2 else { return false }
            pixelFormat = fmt
            return true
        case Env.setHWRender:
            guard let p = data?.assumingMemoryBound(to: retro_hw_render_callback.self) else { return false }
            let type = p.pointee.context_type
            guard type == 1 || type == 3 else { return false }   // OpenGL / OpenGL core
            rd_fill_hw_callbacks(p)
            hw = p.pointee
            return true
        case Env.getPreferredHWRender:
            data?.storeBytes(of: UInt32(3), as: UInt32.self); return true
        case Env.getVariable:
            guard let v = data?.assumingMemoryBound(to: retro_variable.self), let key = v.pointee.key else { return false }
            if let value = variables[String(cString: key)] {
                v.pointee.value = persistent(value)
                return true
            }
            v.pointee.value = nil
            return false
        case Env.setVariables:
            guard var p = data?.assumingMemoryBound(to: retro_variable.self) else { return false }
            while let key = p.pointee.key {
                if let value = p.pointee.value {
                    // "Description; first|second|third" -> default "first"
                    let s = String(cString: value)
                    if let semi = s.firstIndex(of: ";") {
                        let opts = s[s.index(after: semi)...].trimmingCharacters(in: .whitespaces)
                        let first = opts.split(separator: "|").first.map(String.init) ?? ""
                        let k = String(cString: key)
                        if variables[k] == nil { variables[k] = first }
                    }
                }
                p += 1
            }
            applyOverrides()
            return true
        case Env.setVariable:
            guard let v = data?.assumingMemoryBound(to: retro_variable.self), let key = v.pointee.key, let value = v.pointee.value else { return true }
            variables[String(cString: key)] = String(cString: value)
            return true
        case Env.getVariableUpdate:
            data?.storeBytes(of: false, as: Bool.self); return true
        case Env.setFrameTimeCallback:
            guard let p = data?.assumingMemoryBound(to: retro_frame_time_callback.self) else { return false }
            frameTime = p.pointee
            return true
        case Env.getRumbleInterface:
            guard let p = data?.assumingMemoryBound(to: retro_rumble_interface.self) else { return false }
            p.pointee.set_rumble_state = rumbleCallback
            return true
        case Env.getInputDeviceCapabilities:
            data?.storeBytes(of: UInt64((1 << 1) | (1 << 2) | (1 << 5) | (1 << 6)), as: UInt64.self); return true
        case Env.getLogInterface:
            guard let p = data?.assumingMemoryBound(to: retro_log_callback.self) else { return false }
            rd_fill_log_callback(p); return true
        case Env.getPerfInterface:
            guard let p = data?.assumingMemoryBound(to: retro_perf_callback.self) else { return false }
            rd_fill_perf_callback(p); return true
        case Env.setSystemAVInfo:
            guard let p = data?.assumingMemoryBound(to: retro_system_av_info.self) else { return false }
            let oldRate = sampleRate
            applyAV(p.pointee)
            if sampleRate != oldRate { AudioOutput.shared.configure(inputRate: sampleRate) }
            return true
        case Env.setGeometry:
            guard let p = data?.assumingMemoryBound(to: retro_game_geometry.self) else { return false }
            applyGeometry(p.pointee); return true
        case Env.getUsername:
            data?.assumingMemoryBound(to: UnsafePointer<CChar>?.self).pointee = persistent("Player")
            return true
        case Env.getLanguage:
            data?.storeBytes(of: UInt32(0), as: UInt32.self); return true
        case Env.getAudioVideoEnable:
            data?.storeBytes(of: Int32(3), as: Int32.self); return true
        case Env.getFastForwarding:
            data?.storeBytes(of: InputManager.shared.fastForwardHeld, as: Bool.self); return true
        case Env.getTargetRefreshRate:
            data?.storeBytes(of: Float(60), as: Float.self); return true
        case Env.getInputBitmasks:
            return true
        case Env.getCoreOptionsVersion:
            return false   // makes cores fall back to SET_VARIABLES
        case Env.getMessageInterfaceVersion:
            data?.storeBytes(of: UInt32(0), as: UInt32.self); return true
        case Env.getInputMaxUsers:
            data?.storeBytes(of: UInt32(2), as: UInt32.self); return true
        default:
            return false
        }
    }

    /// Sensible defaults that differ from a core's first option.
    private func applyOverrides() {
        let overrides: [String: String] = [
            "fbneo-vertical-mode": "disabled",
            "mupen64plus-rdp-plugin": "gliden64",
            "mupen64plus-rsp-plugin": "hle",
            "mupen64plus-43screensize": "640x480",
            "pcsx_rearmed_dynarec": "enabled",
            "desmume_pointer_type": "touch",
        ]
        for (k, v) in overrides where variables[k] != nil { variables[k] = v }
    }

    fileprivate func video(_ data: UnsafeRawPointer?, _ width: UInt32, _ height: UInt32, _ pitch: Int) {
        let w = Int(width), h = Int(height)
        guard w > 0, h > 0 else { return }
        lastFrameSize = (w, h)
        if scratch.count < w * h { scratch = [UInt32](repeating: 0, count: w * h) }
        // RETRO_HW_FRAME_BUFFER_VALID is ((void*)-1)
        if let data, UInt(bitPattern: data) == UInt.max {
            scratch.withUnsafeMutableBufferPointer { rd_gl_read($0.baseAddress, Int32(w), Int32(h), hw?.bottom_left_origin ?? true) }
            scratch.withUnsafeBufferPointer { output.publish($0.baseAddress!, width: w, height: h) }
            return
        }
        guard let data else { return }   // duplicate frame
        scratch.withUnsafeMutableBufferPointer { dstBuf in
            let dst = dstBuf.baseAddress!
            switch pixelFormat {
            case 1:
                for y in 0..<h {
                    let src = (data + y * pitch).assumingMemoryBound(to: UInt32.self)
                    let row = dst + y * w
                    for x in 0..<w { row[x] = src[x] | 0xFF00_0000 }
                }
            case 2:
                LibretroCore.lut565.withUnsafeBufferPointer { lut in
                    for y in 0..<h {
                        let src = (data + y * pitch).assumingMemoryBound(to: UInt16.self)
                        let row = dst + y * w
                        for x in 0..<w { row[x] = lut[Int(src[x])] }
                    }
                }
            default:
                LibretroCore.lut1555.withUnsafeBufferPointer { lut in
                    for y in 0..<h {
                        let src = (data + y * pitch).assumingMemoryBound(to: UInt16.self)
                        let row = dst + y * w
                        for x in 0..<w { row[x] = lut[Int(src[x] & 0x7FFF)] }
                    }
                }
            }
            output.publish(dst, width: w, height: h)
        }
    }

    fileprivate func audioBatch(_ data: UnsafePointer<Int16>, _ frames: Int) -> Int {
        AudioOutput.shared.push(int16: data, frames: frames)
        return frames
    }

    fileprivate func audioSample(_ l: Int16, _ r: Int16) {
        pendingAudio.append(l); pendingAudio.append(r)
    }

    fileprivate func inputState(_ port: UInt32, _ device: UInt32, _ index: UInt32, _ id: UInt32) -> Int16 {
        guard port < 2 else { return 0 }
        let pad = pads[Int(port)]
        switch device & 0xFF {
        case 1: // joypad
            if id == 256 { return Int16(truncatingIfNeeded: pad.rawValue & 0xFFFF) }
            return pad.rawValue & (1 << id) != 0 ? 1 : 0
        case 2: // mouse
            guard port == 0 else { return 0 }
            switch id {
            case 0: return Int16(clamping: Int(mouseDelta.x.rounded()))
            case 1: return Int16(clamping: Int(mouseDelta.y.rounded()))
            case 2: return pointer.leftHeld ? 1 : 0
            case 3: return pointer.rightPressed ? 1 : 0
            case 4: return pointer.scroll < 0 ? 1 : 0
            case 5: return pointer.scroll > 0 ? 1 : 0
            default: return 0
            }
        case 6: // pointer (touch screen): coordinates span -0x7fff...0x7fff across the picture
            guard port == 0, index == 0, pointer.inside else { return id == 3 ? 0 : (id == 2 ? 0 : -0x8000) }
            switch id {
            case 0: return Int16(clamping: Int((pointer.x / Double(lastFrameSize.w) * 65534 - 32767).rounded()))
            case 1: return Int16(clamping: Int((pointer.y / Double(lastFrameSize.h) * 65534 - 32767).rounded()))
            case 2: return pointer.leftHeld ? 1 : 0
            case 3: return 1
            default: return 0
            }
        case 5: // analog
            let a = analogs[Int(port)]
            if index == 0 {
                var x = a.lx, y = a.ly
                if system.dpadAsAnalog && x == 0 && y == 0 {
                    if pad.contains(.left) { x = -32767 } else if pad.contains(.right) { x = 32767 }
                    if pad.contains(.up) { y = -32767 } else if pad.contains(.down) { y = 32767 }
                }
                return id == 0 ? x : y
            }
            if index == 1 { return id == 0 ? a.rx : a.ry }
            if index == 2 { // analog buttons (triggers)
                return pad.rawValue & (1 << id) != 0 ? 32767 : 0
            }
            return 0
        default:
            return 0
        }
    }
}

// MARK: - C callbacks

private let envCallback: retro_environment_t = { cmd, data in
    LibretroCore.active?.environment(cmd, data) ?? false
}
private let videoCallback: retro_video_refresh_t = { data, w, h, pitch in
    LibretroCore.active?.video(data, w, h, pitch)
}
private let sampleCallback: retro_audio_sample_t = { l, r in
    LibretroCore.active?.audioSample(l, r)
}
private let batchCallback: retro_audio_sample_batch_t = { data, frames in
    guard let data else { return frames }
    return LibretroCore.active?.audioBatch(data, frames) ?? frames
}
private let pollCallback: retro_input_poll_t = {}
private let stateCallback: retro_input_state_t = { port, device, index, id in
    LibretroCore.active?.inputState(port, device, index, id) ?? 0
}
private let rumbleCallback: retro_set_rumble_state_t = { _, _, _ in true }
