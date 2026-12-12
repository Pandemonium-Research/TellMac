// Key presses sent for the user ("ctrl+right", "shift+cmd+3") and media keys.
// Posting events needs the Accessibility permission. Key codes are positions on an ANSI
// (US) keyboard, so letter shortcuts assume a QWERTY-like layout.

import AppKit
import CoreGraphics

public struct KeyCombo: Equatable, Sendable {
    public let code: CGKeyCode
    public let flags: CGEventFlags
}

public enum Keys {
    public struct ParseError: Error, CustomStringConvertible {
        public let text: String
        public var description: String { "unknown key or modifier in \"\(text)\"" }
    }

    static let modifiers: [String: CGEventFlags] = [
        "cmd": .maskCommand, "shift": .maskShift, "alt": .maskAlternate, "opt": .maskAlternate,
        "ctrl": .maskControl, "fn": .maskSecondaryFn,
    ]

    static let codes: [String: CGKeyCode] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12,
        "w": 13, "e": 14, "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23,
        "equal": 24, "9": 25, "7": 26, "minus": 27, "8": 28, "0": 29, "rightbracket": 30, "o": 31, "u": 32,
        "leftbracket": 33, "i": 34, "p": 35, "return": 36, "l": 37, "j": 38, "quote": 39, "k": 40,
        "semicolon": 41, "backslash": 42, "comma": 43, "slash": 44, "n": 45, "m": 46, "period": 47,
        "tab": 48, "space": 49, "grave": 50, "delete": 51, "escape": 53,
        "f1": 122, "f2": 120, "f3": 99, "f4": 118, "f5": 96, "f6": 97, "f7": 98, "f8": 100, "f9": 101,
        "f10": 109, "f11": 103, "f12": 111, "home": 115, "pageup": 116, "forwarddelete": 117, "end": 119,
        "pagedown": 121, "left": 123, "right": 124, "down": 125, "up": 126,
    ]

    /// NX_KEYTYPE_* values for media and brightness keys.
    public static let mediaKeys: [String: Int32] = [
        "volume-up": 0, "volume-down": 1, "brightness-up": 2, "brightness-down": 3, "mute": 7,
        "play": 16, "next": 17, "previous": 18,
    ]

    /// "ctrl+shift+cmd+3" → key code 20 with three modifiers.
    public static func parse(_ text: String) throws -> KeyCombo {
        let parts = text.lowercased().split(separator: "+").map(String.init)
        guard let keyName = parts.last, let code = codes[keyName] else { throw ParseError(text: text) }
        var flags: CGEventFlags = []
        for m in parts.dropLast() {
            guard let f = modifiers[m] else { throw ParseError(text: text) }
            flags.insert(f)
        }
        return KeyCombo(code: code, flags: flags)
    }

    /// Readable form for dry runs: "⌃→", "⇧⌘3".
    public static func symbol(_ text: String) -> String {
        let names: [String: String] = [
            "left": "←", "right": "→", "up": "↑", "down": "↓", "return": "↩", "tab": "⇥", "space": "Space",
            "delete": "⌫", "escape": "⎋", "grave": "`", "period": ".", "leftbracket": "[", "rightbracket": "]",
        ]
        let parts = text.lowercased().split(separator: "+").map(String.init)
        var s = ""
        if parts.contains("fn") { s += "🌐" }
        if parts.contains("ctrl") { s += "⌃" }
        if parts.contains("alt") || parts.contains("opt") { s += "⌥" }
        if parts.contains("shift") { s += "⇧" }
        if parts.contains("cmd") { s += "⌘" }
        let key = parts.last ?? ""
        return s + (names[key] ?? key.uppercased())
    }

    /// Modifier keys in the order they are pressed, with their key codes.
    static let modifierKeys: [(flag: CGEventFlags, code: CGKeyCode)] = [
        (.maskSecondaryFn, 63), (.maskControl, 59), (.maskAlternate, 58), (.maskShift, 56), (.maskCommand, 55),
    ]

    /// Flags a real keyboard always sets on some keys: the arrows carry the function-key and numeric-pad
    /// flags, and Home, End, Page Up/Down, Forward Delete and the F-keys the function-key flag. macOS's
    /// own shortcuts, such as ⌃← / ⌃→ for desktops and ⌃↑ for Mission Control, only match with them
    /// (F-010, corrected 12 Dec 2026; OpenLogi #1653, libvirtualhid #154).
    public static func implicitFlags(_ code: CGKeyCode) -> CGEventFlags {
        switch code {
        case 123, 124, 125, 126: return [.maskSecondaryFn, .maskNumericPad]
        case 115, 116, 117, 119, 121, 122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113:
            return .maskSecondaryFn
        default: return []
        }
    }

    /// Presses a combination the way a keyboard does: each modifier key goes down, then the key with
    /// its implicit flags, then everything comes up. Apps accept a key that only carries modifier flags,
    /// but macOS's own shortcuts need the modifier keys pressed and the implicit flags (F-010).
    public static func post(_ combo: KeyCombo) {
        let source = CGEventSource(stateID: .hidSystemState)
        let used = modifierKeys.filter { combo.flags.contains($0.flag) }
        var held: CGEventFlags = []
        func send(_ code: CGKeyCode, down: Bool) {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
            event.flags = held
            event.post(tap: .cghidEventTap)
            usleep(12_000)
        }
        for m in used { held.insert(m.flag); send(m.code, down: true) }
        let modifiersOnly = held
        held.formUnion(implicitFlags(combo.code))
        send(combo.code, down: true)
        send(combo.code, down: false)
        held = modifiersOnly
        for m in used.reversed() { held.remove(m.flag); send(m.code, down: false) }
    }

    /// Types text as if from the keyboard, whatever the layout.
    public static func type(_ text: String) {
        let source = CGEventSource(stateID: .hidSystemState)
        for ch in text {
            let units = Array(String(ch).utf16)
            for down in [true, false] {
                guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down) else { continue }
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                event.post(tap: .cghidEventTap)
            }
            usleep(8_000)
        }
    }

    public static func postMedia(_ name: String) throws {
        guard let key = mediaKeys[name] else { throw ParseError(text: name) }
        for down in [true, false] {
            let flags = NSEvent.ModifierFlags(rawValue: down ? 0xa00 : 0xb00)
            let data1 = Int((key << 16) | ((down ? 0xa : 0xb) << 8))
            let event = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: flags, timestamp: 0,
                                           windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: -1)
            event?.cgEvent?.post(tap: .cghidEventTap)
            usleep(30_000)
        }
    }
}
