import CoreGraphics

struct ShortcutKey {
    let keyCode: CGKeyCode
    let modifierFlag: CGEventFlags?

    /// Function keys and navigation keys are sent on the hardware Fn layer.
    /// macOS app shortcut matching expects `.maskSecondaryFn` on those events.
    var implicitFlags: CGEventFlags {
        guard modifierFlag == nil else { return [] }
        return Self.functionLayerKeyCodes.contains(keyCode) ? .maskSecondaryFn : []
    }

    /// The Fn modifier only contributes its flag. Posting the Fn key itself is
    /// dropped by macOS, so `fn` never produces its own key event.
    var postsKeyEvent: Bool {
        !(keyCode == Self.fnKeyCode && modifierFlag == .maskSecondaryFn)
    }

    static func parse(_ token: String) -> ShortcutKey? {
        let name = token.lowercased()
        if let modifier = modifiers[name] {
            return ShortcutKey(keyCode: modifier.keyCode, modifierFlag: modifier.flag)
        }
        guard let keyCode = keyCodes[name] else { return nil }
        return ShortcutKey(keyCode: keyCode, modifierFlag: nil)
    }

    private static let fnKeyCode: CGKeyCode = 63

    private static let modifiers: [String: (keyCode: CGKeyCode, flag: CGEventFlags)] = [
        "command": (55, .maskCommand), "cmd": (55, .maskCommand), "⌘": (55, .maskCommand),
        "shift": (56, .maskShift), "⇧": (56, .maskShift),
        "option": (58, .maskAlternate), "alt": (58, .maskAlternate), "⌥": (58, .maskAlternate),
        "control": (59, .maskControl), "ctrl": (59, .maskControl), "⌃": (59, .maskControl),
        "fn": (fnKeyCode, .maskSecondaryFn), "function": (fnKeyCode, .maskSecondaryFn)
    ]

    private static let functionLayerKeyCodes: Set<CGKeyCode> = {
        let functionKeys: [CGKeyCode] = [
            122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, // F1-F12
            105, 107, 113, 106, 64, 79, 80, 90                     // F13-F20
        ]
        let navigationKeys: [CGKeyCode] = [
            123, 124, 125, 126, // arrows
            115, 119, 116, 121, // home, end, page up, page down
            117, 114            // forward delete, help
        ]
        return Set(functionKeys + navigationKeys)
    }()

    private static let keyCodes: [String: CGKeyCode] = {
        var keys: [String: CGKeyCode] = [
            "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7,
            "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16,
            "t": 17, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40,
            "n": 45, "m": 46,
            "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "9": 25,
            "7": 26, "8": 28, "0": 29,
            "return": 36, "enter": 36, "tab": 48, "space": 49, "spacebar": 49,
            "delete": 51, "backspace": 51, "escape": 53, "esc": 53,
            "minus": 27, "-": 27, "equals": 24, "=": 24,
            "leftbracket": 33, "[": 33, "rightbracket": 30, "]": 30,
            "backslash": 42, "\\": 42, "semicolon": 41, ";": 41,
            "quote": 39, "comma": 43, ",": 43, "period": 47, ".": 47,
            "slash": 44, "/": 44, "grave": 50,
            "left": 123, "leftarrow": 123, "right": 124, "rightarrow": 124,
            "down": 125, "downarrow": 125, "up": 126, "uparrow": 126,
            "capslock": 57, "help": 114, "home": 115, "pageup": 116,
            "forwarddelete": 117, "end": 119, "pagedown": 121
        ]
        let functionKeys: [String: CGKeyCode] = [
            "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97,
            "f7": 98, "f8": 100, "f9": 101, "f10": 109, "f11": 103, "f12": 111,
            "f13": 105, "f14": 107, "f15": 113, "f16": 106, "f17": 64, "f18": 79,
            "f19": 80, "f20": 90
        ]
        keys.merge(functionKeys) { current, _ in current }
        return keys
    }()
}
