import SwiftUI
import GameController

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        TabView {
            GeneralSettings().tabItem { Label("General", systemImage: "paintpalette") }
            DisplaySettings().tabItem { Label("Display", systemImage: "tv") }
            ControlSettings().tabItem { Label("Controls", systemImage: "gamecontroller") }
            EmulatorSettings().tabItem { Label("Emulators", systemImage: "cpu") }
            LibrarySettings().tabItem { Label("Library", systemImage: "books.vertical") }
        }
        .frame(width: 640, height: 560)
    }
}

struct GeneralSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section("Theme") {
                HStack(spacing: 16) {
                    ForEach(Theme.allCases) { t in
                        Button { model.theme = t; AudioOutput.shared.uiSound(SFXLib.select) } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                ThemePreview(theme: t)
                                    .frame(height: 110)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(model.theme == t ? Color.accentColor : .gray.opacity(0.3), lineWidth: model.theme == t ? 3 : 1))
                                Text(t.name).font(.headline)
                                Text(t.blurb).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 6)
            }
            Section("Sound") {
                Toggle("Menu music", isOn: $model.menuMusic)
                Toggle("Menu sound effects", isOn: $model.uiSounds)
                Toggle("Music in built-in games", isOn: $model.gameMusic)
                LabeledContent("Game volume") {
                    Slider(value: $model.volume, in: 0...1) { EmptyView() } minimumValueLabel: { Image(systemName: "speaker.fill") } maximumValueLabel: { Image(systemName: "speaker.wave.3.fill") }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct ThemePreview: View {
    @Environment(AppModel.self) private var model
    let theme: Theme
    var body: some View {
        if let img = ConsoleMenu.snapshot(model: model, theme: theme, width: 400, height: 250, scale: 1) {
            Image(decorative: img, scale: 1).resizable().interpolation(.none).aspectRatio(contentMode: .fill)
        } else {
            Color.black
        }
    }
}

struct DisplaySettings: View {
    @Environment(AppModel.self) private var model
    @State private var preview: FrameExchange = {
        let ex = FrameExchange()
        ex.publish(NativeCore.labelArt(for: NativeGames.all[4], frames: 400))
        return ex
    }()

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                GameScreenView(exchange: preview, options: model.displayOptions)
                    .frame(height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            Section("Game screen") {
                Picker("Filter", selection: $model.filter) {
                    ForEach(DisplayFilter.allCases) { Text($0.name).tag($0) }
                }
                .pickerStyle(.segmented)
                LabeledContent("Scanline strength") { Slider(value: $model.scanlines, in: 0...0.8) }
                LabeledContent("Screen curvature") { Slider(value: $model.curvature, in: 0...0.15) }
                Toggle("Integer scaling (perfectly even pixels, adds borders)", isOn: $model.integerScale)
            }
            Section {
                Text("“Match Theme” uses sharp pixels on the Cartridge Shelf and the CRT look in the Neon Arcade. Press Esc in any game to switch filters on the fly.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

struct ControlSettings: View {
    @State private var player = 0
    @State private var capturing: PadButton?
    @State private var refresh = 0
    @State private var controllers: [String] = []

    var body: some View {
        Form {
            Section {
                Picker("Player", selection: $player) {
                    Text("Player 1").tag(0)
                    Text("Player 2").tag(1)
                }
                .pickerStyle(.segmented)
            }
            Section("Keyboard") {
                let bindings = InputManager.shared.bindings[player]
                ForEach(PadButton.remappable) { b in
                    LabeledContent(b.label) {
                        HStack {
                            Text((bindings[b] ?? []).map(KeyCode.name).joined(separator: ", ").ifEmpty("—"))
                                .font(.system(.body, design: .monospaced))
                                .foregroundStyle(capturing == b ? Color.accentColor : .primary)
                            Button(capturing == b ? "Press a key…" : "Change") { startCapture(b) }
                        }
                    }
                }
                .id(refresh)
                HStack {
                    Spacer()
                    Button("Restore Defaults") { InputManager.shared.resetBindings(); refresh += 1 }
                }
            }
            Section("Game controllers") {
                if controllers.isEmpty {
                    Text("No controllers connected. Pair an Xbox, PlayStation, Switch Pro or 8BitDo controller in System Settings → Bluetooth, or plug one in.")
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(Array(controllers.enumerated()), id: \.offset) { i, name in
                        LabeledContent("Player \(i + 1)", value: name)
                    }
                }
                Text("Buttons are positional: the bottom face button is B, right is A, left is Y, top is X. Home (or Start + Select) opens the pause menu.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear { reloadControllers() }
        .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidConnect)) { _ in reloadControllers() }
        .onReceive(NotificationCenter.default.publisher(for: .GCControllerDidDisconnect)) { _ in reloadControllers() }
        .onDisappear { InputManager.shared.captureHandler = nil }
    }

    private func reloadControllers() {
        controllers = InputManager.shared.controllers.prefix(2).map { $0.vendorName ?? "Controller" }
    }

    private func startCapture(_ b: PadButton) {
        capturing = b
        InputManager.shared.captureHandler = { code in
            if code != KeyCode.escape { InputManager.shared.setBinding(player: player, button: b, key: code) }
            InputManager.shared.captureHandler = nil
            capturing = nil
            refresh += 1
        }
    }
}

extension String {
    func ifEmpty(_ fallback: String) -> String { isEmpty ? fallback : self }
}

struct EmulatorSettings: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let cores = model.cores
        Form {
            Section {
                Text("RetroShelf plays your own game files with open-source libretro emulator cores. Cores download from buildbot.libretro.com only when you ask. Cores from an existing RetroArch install are used automatically.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(Systems.emulated) { system in
                Section(system.name) {
                    if let app = system.external {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name)
                                Text("Standalone emulator app").font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if app.isInstalled {
                                Text("Installed").font(.caption).foregroundStyle(.secondary)
                            } else {
                                Button("Get \(app.name)") { if let u = URL(string: app.website) { NSWorkspace.shared.open(u) } }
                            }
                        }
                    }
                    ForEach(system.cores) { core in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(core.name)
                                    if cores.defaultCoreID(for: system) == core.id {
                                        Text("DEFAULT").font(.caption2.bold()).padding(.horizontal, 5).padding(.vertical, 1)
                                            .background(Capsule().fill(Color.accentColor.opacity(0.25)))
                                    }
                                }
                                if let note = core.note { Text(note).font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer()
                            switch cores.states[core.id] {
                            case .downloading(let p)?:
                                ProgressView(value: p).frame(width: 90)
                            case .failed?:
                                Text("Failed").foregroundStyle(.orange).font(.caption)
                                Button("Retry") { Task { try? await cores.install(core) } }
                            case nil:
                                if cores.isInstalled(core) {
                                    if cores.defaultCoreID(for: system) != core.id {
                                        Button("Make Default") { cores.setDefault(core, for: system.id) }
                                    }
                                    if cores.isManaged(core) {
                                        Button("Remove", role: .destructive) { cores.remove(core) }
                                    } else {
                                        Text("From RetroArch").font(.caption).foregroundStyle(.secondary)
                                    }
                                } else {
                                    Button("Install") { Task { try? await cores.install(core) } }
                                }
                            }
                        }
                    }
                    if let bios = system.biosNote {
                        Text(bios).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            Section("Folders") {
                HStack {
                    Button("Open BIOS Folder") { NSWorkspace.shared.open(Paths.system) }
                    Button("Open Saves") { NSWorkspace.shared.open(Paths.saves) }
                    Button("Open Cores") { NSWorkspace.shared.open(Paths.cores) }
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct LibrarySettings: View {
    @Environment(AppModel.self) private var model
    @State private var confirmRemoveMissing = false

    var body: some View {
        let entries = model.library.entries
        let missing = entries.filter(\.fileMissing)
        Form {
            Section("Library") {
                LabeledContent("Built-in games", value: "\(entries.filter(\.isNative).count)")
                LabeledContent("Your games", value: "\(entries.filter { !$0.isNative }.count)")
                ForEach(model.library.systemsWithGames, id: \.self) { s in
                    LabeledContent(Systems.info(s).name, value: "\(entries.filter { $0.system == s }.count)")
                }
                HStack {
                    Button("Add Games…") { model.openImportPanel() }
                    Spacer()
                    Button("Open Data Folder") { NSWorkspace.shared.open(Paths.root) }
                }
            }
            if !missing.isEmpty {
                Section("Missing files") {
                    Text("\(missing.count) game file\(missing.count == 1 ? " has" : "s have") moved or been deleted.").foregroundStyle(.secondary)
                    Button("Remove Missing Games…", role: .destructive) { confirmRemoveMissing = true }
                }
            }
            Section("Supported files") {
                ForEach(Systems.emulated) { s in
                    LabeledContent(s.short, value: s.extensions.map { "." + $0 }.joined(separator: " "))
                }
                Text("Zipped console games are unpacked automatically. Arcade games stay zipped.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Remove \(missing.count) missing games from the library?", isPresented: $confirmRemoveMissing) {
            Button("Remove", role: .destructive) { for e in missing { model.remove(e) } }
        } message: {
            Text("Only the library entries are removed. Saves and states are kept.")
        }
    }
}
