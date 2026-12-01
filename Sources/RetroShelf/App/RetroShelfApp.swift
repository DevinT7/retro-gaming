import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

struct RetroShelfApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup("RetroShelf") {
            ContentView()
                .environment(model)
                .frame(minWidth: 1080, minHeight: 680)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1440, height: 900)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Add Games…") { model.openImportPanel() }.keyboardShortcut("o")
            }
            CommandMenu("Game") {
                Button(model.pauseOpen ? "Resume" : "Pause") { model.pauseOpen ? model.closePause() : model.openPause() }
                    .disabled(model.screen != .playing)
                Divider()
                Button("Save State") { model.saveState() }.keyboardShortcut("s")
                    .disabled(model.screen != .playing || !(model.session?.supportsSaveStates ?? false))
                Button("Load State") { model.loadState() }.keyboardShortcut("l")
                    .disabled(model.screen != .playing || !(model.session?.supportsSaveStates ?? false))
                Button("Restart Game") { model.perform(.reset) }.keyboardShortcut("r")
                    .disabled(model.screen != .playing)
                Divider()
                Button("Back to Library") { model.quitGame() }.keyboardShortcut(.delete)
                    .disabled(model.screen != .playing)
            }
            CommandGroup(after: .toolbar) {
                Picker("Theme", selection: Binding(get: { model.theme }, set: { model.theme = $0 })) {
                    Text("Cartridge Shelf").tag(Theme.shelf)
                    Text("Neon Arcade").tag(Theme.arcade)
                }
                Button("Toggle CRT Filter") { model.filter = model.displayOptions.crt ? .sharp : .crt }
                    .keyboardShortcut("k")
                Divider()
            }
        }

        Settings {
            SettingsView().environment(model)
        }
    }
}
