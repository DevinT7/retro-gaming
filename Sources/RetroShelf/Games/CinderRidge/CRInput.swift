import Foundation

/// Cinder Ridge's controls. The keyboard uses a modern layout (WASD or arrows, Space/E/Enter to act,
/// Shift to roll, F lantern, R radio, M menu) and the mouse can click to act. Controllers use the bottom
/// face button to act. On-screen prompts follow whichever device was used last.
///
/// Game actions keep their pad names internally: .a act, .b roll/back, .x lantern, .y radio,
/// .start menu, .l/.r switch menu tabs.
extension CinderRidge {
    enum KeyMap {
        static let up: [UInt16] = [13, 126], down: [UInt16] = [1, 125], left: [UInt16] = [0, 123], right: [UInt16] = [2, 124]
        static let act: [UInt16] = [49, 14, 36, 76]          // Space, E, Return, Enter
        static let roll: [UInt16] = [56, 60]                  // Shift
        static let lantern: [UInt16] = [3]                    // F
        static let radio: [UInt16] = [15]                     // R
        static let menu: [UInt16] = [46]                      // M
        static let tabLeft: [UInt16] = [12, 8], tabRight: [UInt16] = [14]   // Q or C / E
    }

    static func keyboardPad(_ keys: Set<UInt16>) -> Pad {
        var p: Pad = []
        func any(_ codes: [UInt16]) -> Bool { codes.contains(where: keys.contains) }
        if any(KeyMap.up) { p.insert(.up) }
        if any(KeyMap.down) { p.insert(.down) }
        if any(KeyMap.left) { p.insert(.left) }
        if any(KeyMap.right) { p.insert(.right) }
        if any(KeyMap.act) { p.insert(.a) }
        if any(KeyMap.roll) { p.insert(.b) }
        if any(KeyMap.lantern) { p.insert(.x) }
        if any(KeyMap.radio) { p.insert(.y) }
        if any(KeyMap.menu) { p.insert(.start) }
        if any(KeyMap.tabLeft) { p.insert(.l) }
        if any(KeyMap.tabRight) { p.insert(.r) }
        return p
    }

    /// Controllers act with the bottom face button (pad .b in the console's positional mapping),
    /// so swap it with .a for this game.
    static func swapFace(_ p: Pad) -> Pad {
        var o = p.subtracting([.a, .b])
        if p.contains(.a) { o.insert(.b) }
        if p.contains(.b) { o.insert(.a) }
        return o
    }

    /// Turns the console's pad state into this game's actions.
    func translate(_ p1: PadInput) -> PadInput {
        let im = InputManager.shared
        if t % 60 == 0 { refreshDevice() }
        let keys = im.keyboardKeys()
        var held: Pad
        if keys.isEmpty {
            // No keys down: the pad holds only controller input (or scripted input in tests).
            held = hasController ? CinderRidge.swapFace(p1.held) : p1.held
        } else {
            held = CinderRidge.keyboardPad(keys)
            if hasController { held.formUnion(CinderRidge.swapFace(im.controllerPad())) }
        }
        var pressed = held.subtracting(prevHeld)
        prevHeld = held
        if ctx.pointer.leftPressed && ctx.pointer.inside { pressed.insert(.a); usingPad = false }
        if !pressed.isEmpty { usingPad = im.usingController }
        return PadInput(held: held, pressed: pressed)
    }

    func refreshDevice() {
        let im = InputManager.shared
        hasController = !im.controllers.isEmpty
        usingPad = im.usingController
        if hasController {
            glyphs = [
                "a": im.controllerGlyph(.bottom), "b": im.controllerGlyph(.right), "x": im.controllerGlyph(.top),
                "y": im.controllerGlyph(.left), "start": im.controllerGlyph(.menu),
                "l": im.controllerGlyph(.leftShoulder), "r": im.controllerGlyph(.rightShoulder),
            ]
        }
    }

    private func key(_ b: Pad) -> String {
        switch b {
        case .a: return "a"; case .b: return "b"; case .x: return "x"; case .y: return "y"
        case .start: return "start"; case .l: return "l"; case .r: return "r"
        default: return "?"
        }
    }

    /// The name of a control for use inside sentences ("Press Space to swing").
    func btn(_ b: Pad) -> String {
        if usingPad {
            let g = glyphs[key(b)] ?? "?"
            switch g {
            case "cross": return "Cross"; case "circle": return "Circle"; case "square": return "Square"; case "triangle": return "Triangle"
            default: return g
            }
        }
        switch b {
        case .a: return "Space"
        case .b: return "Shift"
        case .x: return "F"
        case .y: return "R"
        case .start: return "M"
        case .l: return "C"
        case .r: return "E"
        default: return "?"
        }
    }

    var moveName: String { usingPad ? "Left stick" : "WASD" }

    /// Draws a keycap (keyboard) or a button glyph (controller). Returns the width used.
    @discardableResult
    func drawKey(_ cv: CRCanvas, _ x: Int, _ y: Int, _ b: Pad) -> Int {
        if usingPad {
            let g = glyphs[key(b)] ?? "?"
            let shapeColors: [String: UInt32] = ["cross": hexC(0x7AA8E8), "circle": hexC(0xE87070), "square": hexC(0xE890C8), "triangle": hexC(0x60C8A0)]
            let letterColors: [String: UInt32] = ["A": hexC(0x7AC070), "B": hexC(0xE06A5A), "X": hexC(0x6AA0E0), "Y": hexC(0xE8C860)]
            if g.count > 1 && shapeColors[g] == nil {
                // Shoulder or menu buttons: a small pill
                let w = CRCanvas.textWidth(g) + 8
                cv.roundRect(x, y + 1, w, 12, 5, hexC(0x4A4048), 255)
                cv.roundRect(x, y, w, 12, 5, hexC(0xD8D0C8), 255)
                cv.text(g, x + 4, y + 1, hexC(0x1A1410))
                return w
            }
            let c = shapeColors[g] ?? letterColors[g] ?? CinderRidge.cream
            cv.circle(x + 6, y + 7, 6, hexC(0x1A1410))
            cv.circle(x + 6, y + 6, 6, hexC(0x2E2A30))
            let cx = x + 6, cy = y + 6
            switch g {
            case "cross":
                for i in -3...3 { cv.set(cx + i, cy + i, c); cv.set(cx + i, cy - i, c); cv.set(cx + i + 1, cy + i, c); cv.set(cx + i + 1, cy - i, c) }
            case "circle": cv.ring(cx, cy, 3, c); cv.ring(cx, cy, 4, c)
            case "square": cv.rect(cx - 3, cy - 3, 7, 7, c)
            case "triangle": for i in 0..<6 { cv.set(cx - i / 2 - 1, cy - 3 + i, c); cv.set(cx + i / 2 + 1, cy - 3 + i, c) }; cv.fill(cx - 3, cy + 2, 8, 1, c)
            default: cv.text(g, cx - CRCanvas.textWidth(g) / 2, y + 1, c)
            }
            return 13
        }
        let label = btn(b)
        let w = max(13, CRCanvas.textWidth(label) + 8)
        cv.roundRect(x, y + 1, w, 13, 3, hexC(0x6A5A48), 255)
        cv.roundRect(x, y, w, 12, 3, hexC(0xEDE3CF), 255)
        cv.fill(x + 2, y + 10, w - 4, 1, hexC(0xC8BCA4))
        cv.text(label, x + (w - CRCanvas.textWidth(label)) / 2, y + 1, hexC(0x2A1E14))
        return w
    }

    /// Lines for the controls list in the menu and the title screen.
    var controlsList: [(Pad?, String, String)] {
        [
            (nil, moveName + (usingPad ? "" : " / Arrows"), "Walk"),
            (.a, usingPad ? btn(.a) : "Space / E / Enter", "Talk, interact, swing the axe"),
            (.b, btn(.b), "Roll (while moving), back"),
            (.x, btn(.x), "Use your equipped item"),
            (.l, btn(.l), "Switch item"),
            (.y, btn(.y), "Radio Hal"),
            (.start, btn(.start), "Map, journal, items"),
            (nil, usingPad ? "\(btn(.l)) / \(btn(.r))" : "Q / E", "Switch menu tabs"),
        ]
    }
}
