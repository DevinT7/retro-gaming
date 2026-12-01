import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        ConsoleView(menu: model.menu)
            .ignoresSafeArea()
            .background(Color.black)
            .background(WindowAccessor { window in
                InputManager.shared.mainWindow = window
                window.titlebarAppearsTransparent = true
                window.backgroundColor = .black
            })
            .preferredColorScheme(.dark)
            .dropDestination(for: URL.self) { urls, _ in
                model.importURLs(urls)
                return true
            } isTargeted: { model.dropTargeted = $0 }
            .onChange(of: model.session?.phase) { _, _ in model.advanceFromBoot() }
            .onAppear {
                model.openSettingsAction = { openSettings() }
                let input = InputManager.shared
                input.onNav = { [weak model] action in model?.handleNav(action) }
                input.onMenuRequest = { [weak model] in model?.openPause() }
                input.textEntryActive = { [weak model] in model?.searchActive == true }
                input.onText = { [weak model] text in model?.typeText(text) }
                input.onControllersChanged = { [weak model] in
                    model?.controllersConnected = InputManager.shared.controllers.count
                    AudioOutput.shared.uiSound(SFXLib.blip)
                }
                input.start()
                model.controllersConnected = input.controllers.count
                AudioOutput.shared.start()
                model.updateMenuMusic(force: true)
            }
    }
}

/// Captures the hosting NSWindow.
struct WindowAccessor: NSViewRepresentable {
    let onWindow: (NSWindow) -> Void
    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        DispatchQueue.main.async { if let w = v.window { onWindow(w) } }
        return v
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}
