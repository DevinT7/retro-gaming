import AppKit
import GameController

/// Pad buttons. Raw values match libretro's RETRO_DEVICE_ID_JOYPAD_* so a Pad
/// bitmask can be handed straight to cores.
enum PadButton: Int, CaseIterable, Codable, Identifiable {
    case b = 0, y, select, start, up, down, left, right, a, x, l, r, l2, r2, l3, r3
    var id: Int { rawValue }

    var label: String {
        switch self {
        case .b: "B"; case .y: "Y"; case .select: "Select"; case .start: "Start"
        case .up: "Up"; case .down: "Down"; case .left: "Left"; case .right: "Right"
        case .a: "A"; case .x: "X"; case .l: "L"; case .r: "R"
        case .l2: "L2"; case .r2: "R2"; case .l3: "L3"; case .r3: "R3"
        }
    }

    static let remappable: [PadButton] = [.up, .down, .left, .right, .a, .b, .x, .y, .l, .r, .l2, .r2, .start, .select]
}

struct Pad: OptionSet, Hashable {
    let rawValue: UInt32
    init(rawValue: UInt32) { self.rawValue = rawValue }
    init(_ b: PadButton) { rawValue = 1 << UInt32(b.rawValue) }

    static let b = Pad(.b), y = Pad(.y), select = Pad(.select), start = Pad(.start)
    static let up = Pad(.up), down = Pad(.down), left = Pad(.left), right = Pad(.right)
    static let a = Pad(.a), x = Pad(.x), l = Pad(.l), r = Pad(.r), l2 = Pad(.l2), r2 = Pad(.r2)

    func has(_ b: PadButton) -> Bool { rawValue & (1 << UInt32(b.rawValue)) != 0 }
}

/// Library / menu navigation actions produced from keyboard or controller.
enum NavAction { case up, down, left, right, confirm, back, prevTab, nextTab, menu, favorite, search }

struct AnalogState { var lx: Int16 = 0, ly: Int16 = 0, rx: Int16 = 0, ry: Int16 = 0 }

/// Central input hub: keyboard (with remappable bindings) and game controllers.
final class InputManager {
    static let shared = InputManager()

    enum Mode { case library, game, menu }

    private let lock = UnfairLock()
    private var keysDown = Set<UInt16>()
    private var monitor: Any?
    private var navTimer: Timer?
    private var lastNavPad: Pad = []
    private var navRepeatAt: [UInt32: CFTimeInterval] = [:]

    var mode: Mode = .library
    /// Only key events for the main window (with no sheet open) are intercepted.
    weak var mainWindow: NSWindow?
    var onNav: ((NavAction) -> Void)?
    var onMenuRequest: (() -> Void)?
    var onControllersChanged: (() -> Void)?
    /// When this returns true, typed characters go to `onText` (search box).
    var textEntryActive: (() -> Bool)?
    var onText: ((String) -> Void)?
    private(set) var lastInputWasController = false

    /// keyboard bindings per player: button -> key codes
    private(set) var bindings: [[PadButton: [UInt16]]]

    var fastForwardHeld: Bool { lock.with { keysDown.contains(KeyCode.tab) } }

    private init() {
        if let data = UserDefaults.standard.data(forKey: "keyBindings.v1"),
           let decoded = try? JSONDecoder().decode([[Int: [UInt16]]].self, from: data), decoded.count == 2 {
            bindings = decoded.map { dict in
                Dictionary(uniqueKeysWithValues: dict.compactMap { k, v in PadButton(rawValue: k).map { ($0, v) } })
            }
        } else {
            bindings = InputManager.defaultBindings
        }
    }

    static let defaultBindings: [[PadButton: [UInt16]]] = [
        [
            .up: [KeyCode.up], .down: [KeyCode.down], .left: [KeyCode.left], .right: [KeyCode.right],
            .a: [KeyCode.x, KeyCode.space], .b: [KeyCode.z], .x: [KeyCode.s], .y: [KeyCode.a],
            .l: [KeyCode.q], .r: [KeyCode.w], .l2: [KeyCode.one], .r2: [KeyCode.two],
            .start: [KeyCode.returnKey], .select: [KeyCode.rightShift],
        ],
        [
            .up: [KeyCode.i], .down: [KeyCode.k], .left: [KeyCode.j], .right: [KeyCode.l],
            .a: [KeyCode.o], .b: [KeyCode.u], .start: [KeyCode.seven], .select: [KeyCode.eight],
        ],
    ]

    func setBinding(player: Int, button: PadButton, key: UInt16) {
        // A key can only drive one button for that player.
        for b in PadButton.allCases { bindings[player][b]?.removeAll { $0 == key } }
        bindings[player][button] = [key]
        saveBindings()
    }

    func resetBindings() {
        bindings = InputManager.defaultBindings
        saveBindings()
    }

    private func saveBindings() {
        let encodable = bindings.map { Dictionary(uniqueKeysWithValues: $0.map { ($0.key.rawValue, $0.value) }) }
        if let data = try? JSONEncoder().encode(encodable) { UserDefaults.standard.set(data, forKey: "keyBindings.v1") }
    }

    // MARK: Setup

    func start() {
        GCController.shouldMonitorBackgroundEvents = false
        NotificationCenter.default.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] _ in
            self?.onControllersChanged?()
        }
        NotificationCenter.default.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            self?.onControllersChanged?()
        }
        GCController.startWirelessControllerDiscovery {}

        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
            // Returning nil swallows the key so macOS doesn't play its "unhandled key" beep.
            guard let self else { return event }
            return self.handle(event)
        }
        // Controller polling for library/menu navigation (games poll directly).
        navTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.pollControllerNav()
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            self?.lock.with { self?.keysDown.removeAll() }
        }
    }

    // MARK: Pointer (mouse) input for built-in games

    private var pointer = PointerState()

    /// Updates the pointer position, in game framebuffer pixels.
    func pointerMoved(x: Double, y: Double, inside: Bool) {
        lock.with {
            if x != pointer.x || y != pointer.y { pointer.moved = true }
            pointer.x = x; pointer.y = y; pointer.inside = inside
        }
    }

    func pointerButton(left: Bool, down: Bool) {
        if down { lastInputWasController = false }
        lock.with {
            if left {
                if down { pointer.leftPressed = true }
                pointer.leftHeld = down
            } else if down {
                pointer.rightPressed = true
            }
        }
    }

    func pointerScroll(_ steps: Int) { lock.with { pointer.scroll += steps } }

    /// Returns the pointer state for this frame and clears its one-shot flags.
    func takePointer() -> PointerState {
        lock.with {
            let p = pointer
            pointer.moved = false; pointer.leftPressed = false; pointer.rightPressed = false; pointer.scroll = 0
            return p
        }
    }

    /// Set while a key-capture UI (rebinding) wants raw key presses.
    var captureHandler: ((UInt16) -> Void)?

    private func handle(_ event: NSEvent) -> NSEvent? {
        let code = event.keyCode
        if event.type == .flagsChanged {
            // Track shift keys (used for Select by default).
            if code == KeyCode.rightShift || code == KeyCode.leftShift {
                let down = event.modifierFlags.contains(.shift)
                lock.with { if down { keysDown.insert(code) } else { keysDown.remove(code) } }
            }
            return event
        }
        let isDown = event.type == .keyDown
        if isDown { lastInputWasController = false }
        if isDown, let capture = captureHandler {
            capture(code)
            return nil
        }
        if let w = mainWindow, event.window !== w || w.attachedSheet != nil {
            if !isDown { lock.with { _ = keysDown.remove(code) } }
            return event
        }
        // Leave command shortcuts to the menu bar.
        if event.modifierFlags.contains(.command) {
            if !isDown { lock.with { _ = keysDown.remove(code) } }
            return event
        }
        let textFocused = (NSApp.keyWindow?.firstResponder as? NSTextView) != nil
        switch mode {
        case .game:
            if textFocused { return event }
            if code == KeyCode.escape {
                if isDown && !event.isARepeat { onMenuRequest?() }
                return nil
            }
            lock.with { if isDown { keysDown.insert(code) } else { keysDown.remove(code) } }
            return nil
        case .menu, .library:
            lock.with { if isDown { keysDown.insert(code) } else { keysDown.remove(code) } }
            if isDown { lastInputWasController = false }
            if isDown, mode == .library, textEntryActive?() == true {
                switch code {
                case KeyCode.escape: onNav?(.back)
                case KeyCode.returnKey, KeyCode.enter: onNav?(.confirm)
                case KeyCode.delete: onText?("\u{8}")
                case KeyCode.up: onNav?(.up)
                case KeyCode.down: onNav?(.down)
                case KeyCode.left: onNav?(.left)
                case KeyCode.right: onNav?(.right)
                default:
                    if let chars = event.charactersIgnoringModifiers, let ch = chars.first,
                       ch.isLetter || ch.isNumber || ch == " " || ch == "-" || ch == "'" || ch == "." || ch == "&" {
                        onText?(String(ch))
                    }
                }
                return nil
            }
            if textFocused {
                if isDown && (code == KeyCode.escape || code == KeyCode.down) && mode == .library {
                    NSApp.keyWindow?.makeFirstResponder(nil)
                    return nil
                }
                return event
            }
            guard isDown else { return event }
            if let action = navAction(for: code) {
                onNav?(action)
                return nil
            }
            return event
        }
    }

    private func navAction(for code: UInt16) -> NavAction? {
        switch code {
        case KeyCode.up: return .up
        case KeyCode.down: return .down
        case KeyCode.left: return .left
        case KeyCode.right: return .right
        case KeyCode.returnKey, KeyCode.enter, KeyCode.space: return .confirm
        case KeyCode.escape, KeyCode.delete: return .back
        case KeyCode.q: return .prevTab
        case KeyCode.w: return .nextTab
        case KeyCode.f: return .favorite
        case KeyCode.o, KeyCode.tab: return .menu
        case KeyCode.slash: return .search
        default:
            if bindings[0][.a]?.contains(code) == true || bindings[0][.start]?.contains(code) == true { return .confirm }
            if bindings[0][.b]?.contains(code) == true { return .back }
            return nil
        }
    }

    // MARK: Polling

    /// Raw keys currently held (built-in games with their own keyboard scheme read this).
    func keyboardKeys() -> Set<UInt16> { lock.with { keysDown } }

    /// The first controller's buttons, using the same positional mapping as `pads()`.
    func controllerPad() -> Pad {
        guard let c = controllers.first else { return [] }
        return Self.read(c)
    }

    /// True when a controller is connected and it was the last thing the player used.
    var usingController: Bool { lastInputWasController && !controllers.isEmpty }

    enum PhysicalButton { case bottom, right, left, top, menu, leftShoulder, rightShoulder }

    /// What the connected controller prints on a button: "A", "B", "L1", or a PlayStation shape
    /// ("cross", "circle", "square", "triangle"). Falls back to Xbox-style names.
    func controllerGlyph(_ b: PhysicalButton) -> String {
        let fallback: String
        switch b {
        case .bottom: fallback = "A"; case .right: fallback = "B"; case .left: fallback = "X"; case .top: fallback = "Y"
        case .menu: fallback = "Menu"; case .leftShoulder: fallback = "LB"; case .rightShoulder: fallback = "RB"
        }
        guard let g = controllers.first?.extendedGamepad else { return fallback }
        let input: GCControllerButtonInput?
        switch b {
        case .bottom: input = g.buttonA; case .right: input = g.buttonB; case .left: input = g.buttonX; case .top: input = g.buttonY
        case .menu: input = g.buttonMenu; case .leftShoulder: input = g.leftShoulder; case .rightShoulder: input = g.rightShoulder
        }
        guard let sym = input?.sfSymbolsName, let first = sym.split(separator: ".").first else { return fallback }
        switch first {
        case "xmark": return "cross"
        case "circle", "square", "triangle": return String(first)
        case "line": return "Menu"
        default:
            let s = first.uppercased()
            return s.count <= 3 ? s : fallback
        }
    }

    var controllers: [GCController] {
        GCController.controllers().filter { $0.extendedGamepad != nil || $0.microGamepad != nil }
    }

    /// Current state for players 1 and 2 (keyboard merged with controllers).
    func pads() -> [Pad] {
        var result: [Pad] = [[], []]
        let keys = lock.with { keysDown }
        for p in 0..<2 {
            for (button, codes) in bindings[p] where codes.contains(where: keys.contains) {
                result[p].insert(Pad(button))
            }
        }
        let pads = controllers
        for (i, c) in pads.prefix(2).enumerated() {
            result[i].formUnion(Self.read(c))
        }
        return result
    }

    func analog(player: Int) -> AnalogState {
        let list = controllers
        guard player < list.count, let g = list[player].extendedGamepad else { return AnalogState() }
        func v(_ f: Float) -> Int16 { Int16(max(-32767, min(32767, f * 32767))) }
        return AnalogState(lx: v(g.leftThumbstick.xAxis.value), ly: v(-g.leftThumbstick.yAxis.value),
                           rx: v(g.rightThumbstick.xAxis.value), ry: v(-g.rightThumbstick.yAxis.value))
    }

    /// Positional mapping: the bottom face button is libretro B, right is A, left is Y, top is X.
    static func read(_ c: GCController) -> Pad {
        var p: Pad = []
        if let g = c.extendedGamepad {
            if g.dpad.up.isPressed || g.leftThumbstick.yAxis.value > 0.5 { p.insert(.up) }
            if g.dpad.down.isPressed || g.leftThumbstick.yAxis.value < -0.5 { p.insert(.down) }
            if g.dpad.left.isPressed || g.leftThumbstick.xAxis.value < -0.5 { p.insert(.left) }
            if g.dpad.right.isPressed || g.leftThumbstick.xAxis.value > 0.5 { p.insert(.right) }
            if g.buttonA.isPressed { p.insert(.b) }
            if g.buttonB.isPressed { p.insert(.a) }
            if g.buttonX.isPressed { p.insert(.y) }
            if g.buttonY.isPressed { p.insert(.x) }
            if g.leftShoulder.isPressed { p.insert(.l) }
            if g.rightShoulder.isPressed { p.insert(.r) }
            if g.leftTrigger.isPressed { p.insert(.l2) }
            if g.rightTrigger.isPressed { p.insert(.r2) }
            if g.buttonMenu.isPressed { p.insert(.start) }
            if g.buttonOptions?.isPressed == true { p.insert(.select) }
            if g.leftThumbstickButton?.isPressed == true { p.insert(Pad(.l3)) }
            if g.rightThumbstickButton?.isPressed == true { p.insert(Pad(.r3)) }
        } else if let m = c.microGamepad {
            if m.dpad.up.isPressed { p.insert(.up) }
            if m.dpad.down.isPressed { p.insert(.down) }
            if m.dpad.left.isPressed { p.insert(.left) }
            if m.dpad.right.isPressed { p.insert(.right) }
            if m.buttonA.isPressed { p.insert(.b) }
            if m.buttonX.isPressed { p.insert(.a) }
            if m.buttonMenu.isPressed { p.insert(.start) }
        }
        return p
    }

    private func homePressed() -> Bool {
        controllers.contains { $0.extendedGamepad?.buttonHome?.isPressed == true }
    }

    private var homeWasDown = false
    private var comboWasDown = false

    private func pollControllerNav() {
        let list = controllers
        guard !list.isEmpty else { return }
        var pad: Pad = []
        for c in list { pad.formUnion(Self.read(c)) }

        // In-game: Home, or Start+Select together, opens the pause menu.
        let home = homePressed()
        let combo = pad.contains(.start) && pad.contains(.select)
        if mode == .game {
            if !pad.subtracting(lastNavPad).isEmpty { lastInputWasController = true }
            if (home && !homeWasDown) || (combo && !comboWasDown) { onMenuRequest?() }
            homeWasDown = home; comboWasDown = combo
            lastNavPad = pad
            return
        }
        homeWasDown = home; comboWasDown = combo

        let now = CACurrentMediaTime()
        let mapping: [(Pad, NavAction, Bool)] = [
            (.up, .up, true), (.down, .down, true), (.left, .left, true), (.right, .right, true),
            (.b, .confirm, false), (.start, .menu, false), (.a, .back, false),
            (.l, .prevTab, false), (.r, .nextTab, false), (.x, .favorite, false),
        ]
        for (bit, action, repeats) in mapping {
            let down = pad.contains(bit), was = lastNavPad.contains(bit)
            if down && !was {
                lastInputWasController = true
                onNav?(action)
                navRepeatAt[bit.rawValue] = now + 0.35
            } else if down && repeats, let t = navRepeatAt[bit.rawValue], now >= t {
                onNav?(action)
                navRepeatAt[bit.rawValue] = now + 0.09
            }
        }
        if home && mode == .menu { }
        lastNavPad = pad
    }
}

enum KeyCode {
    static let a: UInt16 = 0, s: UInt16 = 1, d: UInt16 = 2, f: UInt16 = 3, h: UInt16 = 4, g: UInt16 = 5
    static let z: UInt16 = 6, x: UInt16 = 7, c: UInt16 = 8, v: UInt16 = 9, b: UInt16 = 11, q: UInt16 = 12
    static let w: UInt16 = 13, e: UInt16 = 14, r: UInt16 = 15, y: UInt16 = 16, t: UInt16 = 17
    static let one: UInt16 = 18, two: UInt16 = 19, three: UInt16 = 20, four: UInt16 = 21, six: UInt16 = 22, five: UInt16 = 23
    static let nine: UInt16 = 25, seven: UInt16 = 26, eight: UInt16 = 28, zero: UInt16 = 29
    static let o: UInt16 = 31, u: UInt16 = 32, i: UInt16 = 34, p: UInt16 = 35, returnKey: UInt16 = 36
    static let l: UInt16 = 37, j: UInt16 = 38, k: UInt16 = 40, n: UInt16 = 45, m: UInt16 = 46
    static let slash: UInt16 = 44
    static let tab: UInt16 = 48, space: UInt16 = 49, delete: UInt16 = 51, escape: UInt16 = 53, enter: UInt16 = 76
    static let leftShift: UInt16 = 56, rightShift: UInt16 = 60
    static let left: UInt16 = 123, right: UInt16 = 124, down: UInt16 = 125, up: UInt16 = 126

    static func name(_ code: UInt16) -> String {
        let table: [UInt16: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q", 13: "W",
            14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5", 24: "=", 25: "9",
            26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P", 36: "Return",
            37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".",
            48: "Tab", 49: "Space", 50: "`", 51: "Delete", 53: "Esc", 56: "Left Shift", 60: "Right Shift", 76: "Enter",
            123: "←", 124: "→", 125: "↓", 126: "↑",
        ]
        return table[code] ?? "Key \(code)"
    }
}
