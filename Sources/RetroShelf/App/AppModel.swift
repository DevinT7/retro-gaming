import SwiftUI
import Observation

enum Theme: String, CaseIterable, Identifiable {
    case shelf, arcade
    var id: String { rawValue }
    var name: String { self == .shelf ? "Cartridge Shelf" : "Neon Arcade" }
    var blurb: String { self == .shelf ? "A cozy wall of cartridges next to a wooden CRT TV." : "Synthwave sunset, an arcade cabinet and a game-select list." }
}

enum DisplayFilter: String, CaseIterable, Identifiable {
    case auto, sharp, crt
    var id: String { rawValue }
    var name: String { switch self { case .auto: "Match Theme"; case .sharp: "Sharp Pixels"; case .crt: "CRT Scanlines" } }
    var short: String { switch self { case .auto: "MATCH THEME"; case .sharp: "SHARP"; case .crt: "CRT" } }
}

enum Screen: Equatable { case library, booting, playing }

struct PauseItem: Identifiable, Equatable {
    enum Action { case resume, saveState, loadState, reset, toggleFilter, quit }
    let id: String
    let title: String
    let action: Action
    var enabled = true
}

/// A pixel-styled modal message with buttons.
struct MenuDialog {
    var title: String
    var message: String
    var buttons: [String]
    var selected = 0
    var progressCoreID: String?
    var onChoose: (Int) -> Void
}

struct OptionRow {
    enum Kind { case theme, filter, menuMusic, sounds, gameMusic, volume, addGames, settings, close }
    let kind: Kind
    let label: String
    var value: String?
    var level: Int?
    var cycles = false
}

@Observable
final class AppModel {
    static let addSlotID = "__add__"

    let library = Library()
    let cores = CoreManager.shared
    @ObservationIgnored lazy var menu = ConsoleMenu(model: self)

    var theme: Theme { didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme"); updateMenuMusic(force: true) } }
    var filter: DisplayFilter { didSet { UserDefaults.standard.set(filter.rawValue, forKey: "displayFilter") } }
    var scanlines: Double { didSet { UserDefaults.standard.set(scanlines, forKey: "scanlines") } }
    var curvature: Double { didSet { UserDefaults.standard.set(curvature, forKey: "curvature") } }
    var integerScale: Bool { didSet { UserDefaults.standard.set(integerScale, forKey: "integerScale") } }
    var uiSounds: Bool { didSet { UserDefaults.standard.set(uiSounds, forKey: "uiSounds"); AudioOutput.shared.uiSoundsEnabled = uiSounds } }
    var menuMusic: Bool { didSet { UserDefaults.standard.set(menuMusic, forKey: "menuMusic"); updateMenuMusic(force: true) } }
    var gameMusic: Bool { didSet { UserDefaults.standard.set(gameMusic, forKey: "gameMusic") } }
    var volume: Double { didSet { UserDefaults.standard.set(volume, forKey: "volume"); AudioOutput.shared.gameVolume = Float(volume); AudioOutput.shared.ui.masterVolume = 0.6 * volume } }

    var collection: LibraryCollection = .all { didSet { if oldValue != collection { selectFirstIfNeeded(force: true) } } }
    var search = "" { didSet { selectFirstIfNeeded(force: false) } }
    var searchActive = false
    var selectedID: String?
    var gridColumns = 4
    var navIsList = false
    var screen: Screen = .library { didSet { if oldValue != screen { updateMenuMusic(force: false) } } }
    var session: GameSession?
    var pauseOpen = false
    var pauseIndex = 0
    var optionsOpen = false
    var optionsIndex = 0
    var dialog: MenuDialog?
    var dropTargeted = false
    var banner: String?
    var labelArt: [String: PixelImage] = [:]
    var artRevision = 0
    var controllersConnected = 0
    var launchCount = 0
    @ObservationIgnored var openSettingsAction: (() -> Void)?

    @ObservationIgnored private var bannerTask: Task<Void, Never>?
    @ObservationIgnored private var bootDone = false
    @ObservationIgnored private var playingSong: String?

    init() {
        let d = UserDefaults.standard
        theme = Theme(rawValue: d.string(forKey: "theme") ?? "") ?? .shelf
        filter = DisplayFilter(rawValue: d.string(forKey: "displayFilter") ?? "") ?? .auto
        scanlines = d.object(forKey: "scanlines") as? Double ?? 0.45
        curvature = d.object(forKey: "curvature") as? Double ?? 0.06
        integerScale = d.bool(forKey: "integerScale")
        uiSounds = d.object(forKey: "uiSounds") as? Bool ?? true
        menuMusic = d.object(forKey: "menuMusic") as? Bool ?? true
        gameMusic = d.object(forKey: "gameMusic") as? Bool ?? true
        volume = d.object(forKey: "volume") as? Double ?? 0.9
        AudioOutput.shared.uiSoundsEnabled = uiSounds
        AudioOutput.shared.gameVolume = Float(volume)
        AudioOutput.shared.ui.masterVolume = 0.6 * volume
        buildLabelArt()
        selectedID = navIDs.first
    }

    // MARK: Browsing

    var collections: [LibraryCollection] {
        [.all, .originals, .favorites, .recent] + library.systemsWithGames.map { .system($0) }
    }

    var visibleEntries: [GameEntry] { library.entries(in: collection, search: search) }

    /// Everything the cursor can land on, including the "add games" slot.
    var navIDs: [String] {
        var ids = visibleEntries.map(\.id)
        if collection == .all && search.isEmpty { ids.append(AppModel.addSlotID) }
        return ids
    }

    var selectedEntry: GameEntry? {
        guard let id = selectedID, id != AppModel.addSlotID else { return nil }
        return library.entry(id: id)
    }

    func selectFirstIfNeeded(force: Bool) {
        let ids = navIDs
        if force || !ids.contains(selectedID ?? "") { selectedID = ids.first }
    }

    func select(_ id: String) {
        guard id != selectedID else { return }
        selectedID = id
        AudioOutput.shared.uiSound(SFXLib.move)
    }

    func cycleCollection(_ delta: Int) {
        let list = collections
        let i = list.firstIndex(of: collection) ?? 0
        collection = list[(i + delta + list.count) % list.count]
        AudioOutput.shared.uiSound(SFXLib.blip)
    }

    func moveSelection(_ delta: Int) {
        let ids = navIDs
        guard !ids.isEmpty else { return }
        let i = ids.firstIndex(of: selectedID ?? "") ?? 0
        var n = i + delta
        if !navIsList && abs(delta) > 1 && n >= ids.count && i / gridColumns < (ids.count - 1) / gridColumns { n = ids.count - 1 }
        guard n >= 0 && n < ids.count else {
            AudioOutput.shared.uiSound([.init(.square(0.5), 160, nil, 0.04, vol: 0.06)])
            return
        }
        select(ids[n])
    }

    func activate(_ id: String) {
        if id == AppModel.addSlotID { openImportPanel(); return }
        selectedID = id
        if let e = library.entry(id: id) { launch(e, resume: e.hasAutoState) }
    }

    func handleNav(_ action: NavAction) {
        if dialog != nil { dialogNav(action); return }
        if optionsOpen { optionsNav(action); return }
        if screen == .playing && pauseOpen { pauseNav(action); return }
        guard screen == .library else { return }
        if searchActive && (action == .confirm || action == .back) {
            if action == .back { search = "" }
            searchActive = false
            AudioOutput.shared.uiSound(SFXLib.blip)
            return
        }
        switch action {
        case .left: navIsList ? cycleCollection(-1) : moveSelection(-1)
        case .right: navIsList ? cycleCollection(1) : moveSelection(1)
        case .up: moveSelection(navIsList ? -1 : -gridColumns)
        case .down: moveSelection(navIsList ? 1 : gridColumns)
        case .confirm: if let id = selectedID { activate(id) }
        case .back:
            if !search.isEmpty { search = "" }
            else if collection != .all { collection = .all; AudioOutput.shared.uiSound(SFXLib.back) }
        case .prevTab: cycleCollection(-1)
        case .nextTab: cycleCollection(1)
        case .favorite: if let e = selectedEntry { toggleFavorite(e.id) }
        case .menu: openOptions()
        case .search: searchActive = true; AudioOutput.shared.uiSound(SFXLib.blip)
        }
    }

    func typeText(_ text: String) {
        if text == "\u{8}" { if !search.isEmpty { search.removeLast() } }
        else if search.count < 30 { search += text }
        AudioOutput.shared.uiSound(SFXLib.move)
    }

    func toggleFavorite(_ id: String) {
        library.toggleFavorite(id)
        AudioOutput.shared.uiSound(library.entry(id: id)?.favorite == true ? SFXLib.coin : SFXLib.back)
    }

    func showBanner(_ text: String) {
        banner = text
        bannerTask?.cancel()
        bannerTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if !Task.isCancelled { banner = nil }
        }
    }

    // MARK: Options overlay

    var optionRows: [OptionRow] {
        [
            OptionRow(kind: .theme, label: "THEME", value: theme == .shelf ? "CARTRIDGE SHELF" : "NEON ARCADE", cycles: true),
            OptionRow(kind: .filter, label: "SCREEN", value: filter.short, cycles: true),
            OptionRow(kind: .menuMusic, label: "MENU MUSIC", value: menuMusic ? "ON" : "OFF", cycles: true),
            OptionRow(kind: .sounds, label: "MENU SOUNDS", value: uiSounds ? "ON" : "OFF", cycles: true),
            OptionRow(kind: .gameMusic, label: "MUSIC IN ORIGINALS", value: gameMusic ? "ON" : "OFF", cycles: true),
            OptionRow(kind: .volume, label: "VOLUME", value: "", level: Int((volume * 10).rounded()), cycles: true),
            OptionRow(kind: .addGames, label: "ADD GAMES..."),
            OptionRow(kind: .settings, label: "CONTROLS, EMULATORS & MORE..."),
            OptionRow(kind: .close, label: "CLOSE"),
        ]
    }

    func openOptions() {
        optionsOpen = true
        optionsIndex = 0
        AudioOutput.shared.uiSound(SFXLib.blip)
    }

    func optionsNav(_ action: NavAction) {
        let rows = optionRows
        switch action {
        case .up: optionsIndex = (optionsIndex - 1 + rows.count) % rows.count; AudioOutput.shared.uiSound(SFXLib.move)
        case .down: optionsIndex = (optionsIndex + 1) % rows.count; AudioOutput.shared.uiSound(SFXLib.move)
        case .left: changeOption(rows[optionsIndex].kind, -1)
        case .right, .confirm:
            let kind = rows[optionsIndex].kind
            if action == .confirm && !rows[optionsIndex].cycles {
                optionsOpen = false
                switch kind {
                case .addGames: openImportPanel()
                case .settings: openSettingsAction?()
                default: AudioOutput.shared.uiSound(SFXLib.back)
                }
            } else { changeOption(kind, 1) }
        case .back, .menu: optionsOpen = false; AudioOutput.shared.uiSound(SFXLib.back)
        default: break
        }
    }

    private func changeOption(_ kind: OptionRow.Kind, _ d: Int) {
        switch kind {
        case .theme: theme = theme == .shelf ? .arcade : .shelf
        case .filter:
            let all = DisplayFilter.allCases
            filter = all[((all.firstIndex(of: filter) ?? 0) + d + all.count) % all.count]
        case .menuMusic: menuMusic.toggle()
        case .sounds: uiSounds.toggle()
        case .gameMusic: gameMusic.toggle()
        case .volume: volume = max(0, min(1, (volume * 10).rounded() / 10 + Double(d) * 0.1))
        default: return
        }
        AudioOutput.shared.uiSound(SFXLib.select)
    }

    // MARK: Dialogs

    func showDialog(_ d: MenuDialog) {
        dialog = d
        AudioOutput.shared.uiSound(SFXLib.error)
    }

    func alert(_ title: String, _ message: String) {
        showDialog(MenuDialog(title: title, message: message, buttons: ["OK"]) { _ in })
    }

    func dialogNav(_ action: NavAction) {
        guard var d = dialog else { return }
        switch action {
        case .left: d.selected = max(0, d.selected - 1); dialog = d; AudioOutput.shared.uiSound(SFXLib.move)
        case .right: d.selected = min(d.buttons.count - 1, d.selected + 1); dialog = d; AudioOutput.shared.uiSound(SFXLib.move)
        case .confirm:
            if let id = d.progressCoreID, case .downloading = cores.states[id] { return }
            dialog = nil
            AudioOutput.shared.uiSound(SFXLib.select)
            d.onChoose(d.selected)
        case .back:
            if let id = d.progressCoreID, case .downloading = cores.states[id] { return }
            dialog = nil
            AudioOutput.shared.uiSound(SFXLib.back)
            d.onChoose(d.buttons.count - 1)
        default: break
        }
    }

    // MARK: Music

    func updateMenuMusic(force: Bool) {
        let wanted: String? = (menuMusic && screen == .library) ? theme.rawValue : nil
        guard force || wanted != playingSong else { return }
        if wanted == playingSong && !force { return }
        playingSong = wanted
        AudioOutput.shared.ui.playSong(wanted.map { $0 == Theme.shelf.rawValue ? MenuSongs.shelf : MenuSongs.arcade })
    }

    // MARK: Art

    func buildLabelArt() {
        for info in NativeGames.all {
            labelArt["native:\(info.id)"] = PixelImage(NativeCore.labelArt(for: info))
        }
        for e in library.entries where !e.isNative {
            if let img = PixelImage(contentsOf: e.screenshotURL) { labelArt[e.id] = img }
        }
        artRevision += 1
    }

    // MARK: Importing

    func openImportPanel() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.prompt = "Add Games"
        panel.message = "Choose game files or folders you own. Folders are scanned for anything RetroShelf can play."
        if panel.runModal() == .OK { importURLs(panel.urls) }
    }

    func importURLs(_ urls: [URL]) {
        let before = Set(library.entries.map(\.id))
        library.importItems(urls)
        if let summary = library.lastImportSummary { showBanner(summary) }
        let added = library.entries.filter { !before.contains($0.id) }
        if let first = added.first {
            collection = .system(first.system)
            selectedID = first.id
            AudioOutput.shared.uiSound(SFXLib.coin)
        }
    }

    // MARK: Playing

    var displayOptions: DisplayOptions {
        let crt: Bool = switch filter { case .auto: theme == .arcade; case .sharp: false; case .crt: true }
        return DisplayOptions(crt: crt, scanlines: Float(scanlines), curvature: Float(curvature), integerScale: integerScale,
                              rotation: session?.rotation ?? 0, aspect: session?.aspect ?? 4.0 / 3.0)
    }

    func launch(_ entry: GameEntry, resume: Bool) {
        guard screen == .library else { return }
        if entry.fileMissing {
            alert("FILE NOT FOUND", "\(entry.title) can't be found. It may have been moved or deleted.")
            return
        }
        if let app = Systems.info(entry.system).external {
            launchExternal(entry, app: app)
            return
        }
        let makeCore: (GameSession) throws -> EmulatorCore
        if let nid = entry.nativeID, let info = NativeGames.info(nid) {
            makeCore = { session in NativeCore(info: info, output: session.frames) }
        } else {
            let system = Systems.info(entry.system)
            guard let core = cores.preferredCore(for: system, override: entry.coreID), let corePath = cores.path(for: core) else {
                askToInstallCore(for: entry)
                return
            }
            let romPath = entry.path ?? ""
            let autoState = entry.autoStateURL
            makeCore = { session in
                let c = try LibretroCore(corePath: corePath.path, romPath: romPath, system: system, session: session)
                if resume, let data = try? Data(contentsOf: autoState), c.loadState(data) { session.showToast("Resumed where you left off") }
                return c
            }
        }
        let session = GameSession(entry: entry, makeCore: makeCore)
        self.session = session
        pauseOpen = false
        optionsOpen = false
        searchActive = false
        bootDone = false
        launchCount += 1
        screen = .booting
        InputManager.shared.mode = .menu
        library.update(entry.id) { $0.lastPlayed = Date() }
        session.start()
    }

    /// Opens a game in a standalone emulator app (systems without a libretro core, like the Xbox).
    private func launchExternal(_ entry: GameEntry, app: ExternalApp) {
        let system = Systems.info(entry.system)
        guard let appURL = app.appURL() else {
            showDialog(MenuDialog(
                title: "\(app.name.uppercased()) NEEDED",
                message: "\(system.name) games play in the free \(app.name) emulator, which isn't installed. Get it from \(app.website), move it to Applications, then try again.",
                buttons: ["OPEN WEBSITE", "CANCEL"]) { choice in
                    if choice == 0, let url = URL(string: app.website) { NSWorkspace.shared.open(url) }
                })
            return
        }
        let exe = appURL.appendingPathComponent("Contents/MacOS")
        let binary = (try? FileManager.default.contentsOfDirectory(at: exe, includingPropertiesForKeys: nil))?.first { $0.lastPathComponent.lowercased() == app.name.lowercased() }
            ?? (try? FileManager.default.contentsOfDirectory(at: exe, includingPropertiesForKeys: nil))?.first
        guard let binary, let path = entry.path else {
            alert("CAN'T START GAME", "\(app.name) couldn't be started.")
            return
        }
        let p = Process()
        p.executableURL = binary
        p.arguments = app.arguments(path)
        do {
            try p.run()
            AudioOutput.shared.uiSound(SFXLib.select)
            showBanner("OPENING IN \(app.name.uppercased())")
            library.update(entry.id) { $0.lastPlayed = Date() }
        } catch {
            alert("CAN'T START GAME", "\(app.name) couldn't be started: \(error.localizedDescription)")
        }
    }

    private func askToInstallCore(for entry: GameEntry) {
        let system = Systems.info(entry.system)
        let core = system.cores[0]
        showDialog(MenuDialog(
            title: "EMULATOR NEEDED",
            message: "\(system.name) games need the free \(core.name) core. Download it from the libretro buildbot (usually 1-10 MB)? You can pick other cores in Settings.",
            buttons: ["DOWNLOAD & PLAY", "CANCEL"]) { [weak self] choice in
                guard choice == 0 else { return }
                self?.installAndPlay(entry, core: core)
            })
    }

    func installAndPlay(_ entry: GameEntry, core: CoreInfo) {
        dialog = MenuDialog(title: "DOWNLOADING", message: "Getting \(core.name)...", buttons: ["PLEASE WAIT"], progressCoreID: core.id) { _ in }
        Task { @MainActor in
            do {
                try await cores.install(core)
                dialog = nil
                AudioOutput.shared.uiSound(SFXLib.coin)
                launch(entry, resume: entry.hasAutoState)
            } catch {
                let msg = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
                dialog = nil
                alert("DOWNLOAD FAILED", "\(core.name) couldn't be downloaded: \(msg)")
            }
        }
    }

    func bootFinished() {
        bootDone = true
        advanceFromBoot()
    }

    func advanceFromBoot() {
        guard screen == .booting, bootDone, let session else { return }
        switch session.phase {
        case .running:
            screen = .playing
            InputManager.shared.mode = .game
            NSCursor.setHiddenUntilMouseMoves(true)
        case .failed(let message):
            self.session = nil
            screen = .library
            InputManager.shared.mode = .library
            alert("CAN'T START GAME", message)
        case .loading:
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in self?.advanceFromBoot() }
        case .ended:
            self.session = nil
            screen = .library
            InputManager.shared.mode = .library
        }
    }

    func openPause() {
        guard screen == .playing, let session else { return }
        if pauseOpen { closePause(); return }
        session.paused = true
        pauseOpen = true
        pauseIndex = 0
        InputManager.shared.mode = .menu
        AudioOutput.shared.uiSound(SFXLib.blip)
    }

    func closePause() {
        pauseOpen = false
        session?.paused = false
        InputManager.shared.mode = .game
        AudioOutput.shared.uiSound(SFXLib.back)
    }

    var pauseItems: [PauseItem] {
        let states = session?.supportsSaveStates ?? false
        return [
            PauseItem(id: "resume", title: "Resume", action: .resume),
            PauseItem(id: "save", title: "Save State", action: .saveState, enabled: states),
            PauseItem(id: "load", title: "Load State", action: .loadState, enabled: states && hasSlotState),
            PauseItem(id: "reset", title: "Restart", action: .reset),
            PauseItem(id: "filter", title: displayOptions.crt ? "Screen: CRT" : "Screen: Sharp", action: .toggleFilter),
            PauseItem(id: "quit", title: "Quit to Menu", action: .quit),
        ]
    }

    var hasSlotState: Bool {
        guard let e = session?.entry else { return false }
        return FileManager.default.fileExists(atPath: e.stateURL(slot: 1).path)
    }

    func pauseNav(_ action: NavAction) {
        let items = pauseItems
        switch action {
        case .up: pauseIndex = (pauseIndex - 1 + items.count) % items.count; AudioOutput.shared.uiSound(SFXLib.move)
        case .down: pauseIndex = (pauseIndex + 1) % items.count; AudioOutput.shared.uiSound(SFXLib.move)
        case .confirm:
            let item = items[pauseIndex]
            if item.enabled { perform(item.action) } else { AudioOutput.shared.uiSound(SFXLib.error) }
        case .back, .menu: closePause()
        default: break
        }
    }

    func perform(_ action: PauseItem.Action) {
        guard let session else { return }
        switch action {
        case .resume: closePause()
        case .saveState: saveState(); closePause()
        case .loadState: loadState(); closePause()
        case .reset:
            session.perform { $0.reset() }
            session.showToast("Restarted")
            closePause()
        case .toggleFilter:
            filter = displayOptions.crt ? .sharp : .crt
            AudioOutput.shared.uiSound(SFXLib.blip)
        case .quit: quitGame()
        }
    }

    func saveState() {
        guard let session, session.supportsSaveStates else { return }
        let url = session.entry.stateURL(slot: 1)
        session.perform { core in
            guard let data = core.saveState() else { session.showToast("Couldn't save state"); return }
            try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            do { try data.write(to: url, options: .atomic); session.showToast("State saved") }
            catch { session.showToast("Couldn't save state") }
        }
    }

    func loadState() {
        guard let session, session.supportsSaveStates else { return }
        let url = session.entry.stateURL(slot: 1)
        session.perform { core in
            guard let data = try? Data(contentsOf: url), core.loadState(data) else { session.showToast("No saved state yet"); return }
            session.showToast("State loaded")
        }
    }

    func quitGame() {
        guard let session else { return }
        let entry = session.entry
        let elapsed = Date().timeIntervalSince(session.startedAt)
        // Keep a screenshot for the label, and an automatic resume point for emulated games.
        var shot: PixelImage?
        session.frames.read { px, w, h, _ in shot = PixelImage(w: w, h: h, px: Array(UnsafeBufferPointer(start: px, count: w * h))) }
        if let shot {
            labelArt[entry.id] = shot
            artRevision += 1
            if !entry.isNative, let png = Framebuffer.makeCGImage(pixels: shot.px, width: shot.w, height: shot.h)?.pngData() {
                try? png.write(to: entry.screenshotURL, options: .atomic)
            }
        }
        if session.supportsSaveStates {
            let url = entry.autoStateURL
            session.perform { core in
                if let data = core.saveState() {
                    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                    try? data.write(to: url, options: .atomic)
                }
            }
        }
        pauseOpen = false
        session.paused = false
        InputManager.shared.mode = .library
        session.stop { [weak self] in
            guard let self else { return }
            if self.session === session { self.session = nil }
            self.library.update(entry.id) { _ in }   // refresh "Continue" state
        }
        library.update(entry.id) { $0.playSeconds += elapsed }
        screen = .library
        AudioOutput.shared.uiSound(SFXLib.back)
    }

    func remove(_ entry: GameEntry) {
        library.remove(entry.id)
        labelArt[entry.id] = nil
        artRevision += 1
        selectFirstIfNeeded(force: false)
    }

    func revealInFinder(_ entry: GameEntry) {
        if let url = entry.fileURL { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }

    // MARK: Right-click menu

    func contextMenu(for id: String) -> NSMenu {
        let menu = NSMenu()
        guard let entry = library.entry(id: id) else { return menu }
        func add(_ title: String, _ action: @escaping () -> Void) {
            let item = NSMenuItem(title: title, action: #selector(MenuActionTarget.run(_:)), keyEquivalent: "")
            let target = MenuActionTarget(action)
            item.target = target
            item.representedObject = target
            menu.addItem(item)
        }
        add(entry.hasAutoState ? "Continue" : "Play") { [weak self] in self?.launch(entry, resume: entry.hasAutoState) }
        if entry.hasAutoState { add("Start Over") { [weak self] in self?.launch(entry, resume: false) } }
        add(entry.favorite ? "Remove from Favorites" : "Add to Favorites") { [weak self] in self?.toggleFavorite(id) }
        if !entry.isNative {
            let system = Systems.info(entry.system)
            if system.cores.count > 1 {
                let sub = NSMenu()
                let current = entry.coreID ?? cores.defaultCoreID(for: system)
                for core in system.cores {
                    let item = NSMenuItem(title: core.name + (cores.isInstalled(core) ? "" : " (not installed)"), action: #selector(MenuActionTarget.run(_:)), keyEquivalent: "")
                    let target = MenuActionTarget { [weak self] in self?.library.update(id) { $0.coreID = core.id } }
                    item.target = target; item.representedObject = target
                    item.state = current == core.id ? .on : .off
                    sub.addItem(item)
                }
                let parent = NSMenuItem(title: "Emulator Core", action: nil, keyEquivalent: "")
                parent.submenu = sub
                menu.addItem(parent)
            }
            menu.addItem(.separator())
            add("Show in Finder") { [weak self] in self?.revealInFinder(entry) }
            add("Remove from Library") { [weak self] in self?.remove(entry) }
        }
        return menu
    }
}

final class MenuActionTarget: NSObject {
    let action: () -> Void
    init(_ action: @escaping () -> Void) { self.action = action }
    @objc func run(_ sender: Any?) { action() }
}

/// Original menu tunes for each theme.
enum MenuSongs {
    static let shelf: ChipSynth.Song = {
        let lead: [Int] = [76, 0, 79, 0, 84, 0, 79, 0, 76, 0, 74, 0, 72, 0, 0, 0,
                           72, 0, 76, 0, 81, 0, 76, 0, 72, 0, 71, 0, 69, 0, 0, 0,
                           69, 0, 72, 0, 77, 0, 72, 0, 74, 0, 72, 0, 69, 0, 65, 0,
                           67, 0, 71, 0, 74, 0, 79, 0, 77, 0, 74, 0, 71, 0, 0, 0]
        let bass: [Int] = [48, 0, 0, 0, 55, 0, 0, 0, 52, 0, 0, 0, 55, 0, 0, 0,
                           45, 0, 0, 0, 52, 0, 0, 0, 48, 0, 0, 0, 52, 0, 0, 0,
                           41, 0, 0, 0, 48, 0, 0, 0, 45, 0, 0, 0, 48, 0, 0, 0,
                           43, 0, 0, 0, 50, 0, 0, 0, 47, 0, 0, 0, 50, 0, 0, 0]
        let arp: [Int] = [60, 64, 67, 64, 60, 64, 67, 64, 60, 64, 67, 64, 60, 64, 67, 64,
                          57, 60, 64, 60, 57, 60, 64, 60, 57, 60, 64, 60, 57, 60, 64, 60,
                          53, 57, 60, 57, 53, 57, 60, 57, 53, 57, 60, 57, 53, 57, 60, 57,
                          55, 59, 62, 59, 55, 59, 62, 59, 55, 59, 62, 59, 55, 59, 62, 59]
        return ChipSynth.Song(bpm: 92, tracks: [
            .init(wave: .triangle, vol: 0.10, notes: lead, decay: 0.9),
            .init(wave: .triangle, vol: 0.16, notes: bass, decay: 0.95),
            .init(wave: .square(0.125), vol: 0.018, notes: arp, decay: 0.5),
            .init(wave: .noise, vol: 0.012, notes: [0, 0, 0, 0, 0, 0, 0, 0, 100, 0, 0, 0, 0, 0, 0, 0], decay: 0.15),
        ])
    }()

    static let arcade: ChipSynth.Song = {
        let bass: [Int] = [45, 45, 57, 45, 45, 57, 45, 57, 41, 41, 53, 41, 41, 53, 41, 53,
                           48, 48, 60, 48, 48, 60, 48, 60, 43, 43, 55, 43, 43, 55, 43, 55]
        let arp: [Int] = [69, 72, 76, 81, 76, 72, 69, 72, 65, 69, 72, 77, 72, 69, 65, 69,
                          72, 76, 79, 84, 79, 76, 72, 76, 67, 71, 74, 79, 74, 71, 67, 71]
        let lead: [Int] = [81, 0, 0, 0, 79, 0, 76, 0, 77, 0, 0, 0, 76, 0, 72, 0,
                           76, 0, 0, 0, 74, 0, 72, 0, 74, 0, 0, 0, 71, 0, 0, 0]
        return ChipSynth.Song(bpm: 112, stepsPerBeat: 4, tracks: [
            .init(wave: .saw, vol: 0.05, notes: bass, decay: 0.6),
            .init(wave: .square(0.25), vol: 0.022, notes: arp, decay: 0.4),
            .init(wave: .square(0.5), vol: 0.04, notes: lead, decay: 0.95),
            .init(wave: .noise, vol: 0.02, notes: [100, 0, 0, 0, 0, 0, 0, 0, 90, 0, 0, 0, 0, 0, 100, 0], decay: 0.2),
        ])
    }()
}
