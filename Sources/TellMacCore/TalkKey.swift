// The talk key (DECISIONS.md D-027): held while speaking a command. Conversation mode is the same key
// with ⇧ added. ⌥Space unless the user picks another in the setup window or with `tellmac settings`.
//
// The rules (the user, 18 Dec 2026: "Modifier + key"): ⌃ or ⌥ must be held, ⌘ may be added, ⇧ is
// kept for conversation mode, and keys that would take typing, text editing, TellMac's own question keys or
// a macOS shortcut are refused with a reason. A key another app has registered is found when it's tried.

import AppKit
import Carbon.HIToolbox

public struct TalkKey: Codable, Equatable, Sendable {
    /// The key's position on the keyboard (kVK_…).
    public var keyCode: UInt32
    /// Carbon modifier flags: controlKey, optionKey, cmdKey. Never shiftKey.
    public var modifiers: UInt32
    /// The key as it's printed on the keyboard: "Space", "T", "F5", "→".
    public var keyLabel: String

    public init(keyCode: UInt32, modifiers: UInt32, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers & (Self.control | Self.option | Self.command | Self.shift)
        self.keyLabel = keyLabel
    }

    public static let standard = TalkKey(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey), keyLabel: "Space")

    static let control = UInt32(controlKey), option = UInt32(optionKey), command = UInt32(cmdKey), shift = UInt32(shiftKey)

    /// Conversation mode's key: the talk key with ⇧.
    public var conversationModifiers: UInt32 { modifiers | Self.shift }

    /// "⌥Space", "⌃⌥T": Apple's order, ⌃ ⌥ ⇧ ⌘.
    public var text: String { Self.symbols(modifiers) + keyLabel }
    /// "⌥⇧Space".
    public var conversationText: String { Self.symbols(conversationModifiers) + keyLabel }

    public static func symbols(_ m: UInt32) -> String {
        (m & control != 0 ? "⌃" : "") + (m & option != 0 ? "⌥" : "") + (m & shift != 0 ? "⇧" : "") + (m & command != 0 ? "⌘" : "")
    }

    /// The setup's keycaps, one per key: "⌃ control", "⌥ option", "⌘ command", then "space" or "T".
    public var keycaps: [String] {
        Self.modifierCaps(modifiers) + [keyLabel.count > 1 && !keyLabel.hasPrefix("F") ? keyLabel.lowercased() : keyLabel]
    }

    /// Keycaps for modifiers alone, in Apple's order (the recorder shows the ones being held).
    public static func modifierCaps(_ m: UInt32) -> [String] {
        (m & control != 0 ? ["⌃ control"] : []) + (m & option != 0 ? ["⌥ option"] : [])
            + (m & shift != 0 ? ["⇧ shift"] : []) + (m & command != 0 ? ["⌘ command"] : [])
    }

    // MARK: AppKit

    /// The key pressed in a key-down event, as the setup's recorder takes it.
    public init(event: NSEvent) {
        let code = UInt32(event.keyCode)
        self.init(keyCode: code, modifiers: Self.carbonModifiers(event.modifierFlags),
                  keyLabel: Self.label(keyCode: code, typed: event.characters(byApplyingModifiers: [])))
    }

    public static func carbonModifiers(_ flags: NSEvent.ModifierFlags) -> UInt32 {
        (flags.contains(.control) ? control : 0) | (flags.contains(.option) ? option : 0)
            | (flags.contains(.shift) ? shift : 0) | (flags.contains(.command) ? command : 0)
    }

    public static func cocoaModifiers(_ m: UInt32) -> NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if m & control != 0 { flags.insert(.control) }
        if m & option != 0 { flags.insert(.option) }
        if m & shift != 0 { flags.insert(.shift) }
        if m & command != 0 { flags.insert(.command) }
        return flags
    }

    /// Conversation mode's key as a menu item's key equivalent, or nil for a key a menu can't show.
    public var conversationMenuKey: (key: String, modifiers: NSEvent.ModifierFlags)? {
        let fKey = keyLabel.hasPrefix("F") ? Int(keyLabel.dropFirst()) : nil
        let special: [String: Int] = ["←": NSLeftArrowFunctionKey, "→": NSRightArrowFunctionKey, "↑": NSUpArrowFunctionKey,
                                      "↓": NSDownArrowFunctionKey, "Home": NSHomeFunctionKey, "End": NSEndFunctionKey,
                                      "Page Up": NSPageUpFunctionKey, "Page Down": NSPageDownFunctionKey, "⌦": NSDeleteFunctionKey]
        let key: String?
        switch keyLabel {
        case "Space": key = " "
        case "Return", "Enter": key = "\r"
        case "Tab": key = "\t"
        case "Esc": key = "\u{1b}"
        case "Delete": key = "\u{8}"
        default:
            if let fKey, (1...20).contains(fKey) { key = UnicodeScalar(NSF1FunctionKey + fKey - 1).map { String(Character($0)) } }
            else if let code = special[keyLabel] { key = UnicodeScalar(code).map { String(Character($0)) } }
            else if keyLabel.count == 1 { key = keyLabel.lowercased() }
            else { key = nil }
        }
        guard let key else { return nil }
        return (key, Self.cocoaModifiers(conversationModifiers))
    }

    // MARK: Which keys are allowed

    /// Why this key can't be the talk key, or nil if it can (macOS's shortcuts included; another app's
    /// keys are found only by trying to register it).
    public var problem: String? {
        if let rule = ruleProblem { return rule }
        if let used = SystemShortcuts.use(of: self) { return "macOS uses \(text) for \(used). Pick another." }
        return nil
    }

    /// The fixed rules alone, without reading macOS's shortcut settings (for tests).
    public var ruleProblem: String? {
        let hasControl = modifiers & Self.control != 0, hasOption = modifiers & Self.option != 0
        let hasCommand = modifiers & Self.command != 0
        if Self.modifierKeyCodes.contains(keyCode) { return "Hold ⌃ or ⌥, then press another key with it." }
        if modifiers & Self.shift != 0 { return "⇧ is kept for conversation mode (your key plus ⇧). Try it without ⇧." }
        if !hasControl, !hasOption {
            return hasCommand ? "⌘ alone would take \(text) from every app. Add ⌃ or ⌥."
                              : "Hold ⌃ or ⌥ with the key."
        }
        if hasOption, !hasControl, !hasCommand {
            if [UInt32(kVK_Return), UInt32(kVK_Escape), UInt32(kVK_ANSI_KeypadEnter)].contains(keyCode) {
                return "⌥↩ and ⌥⎋ answer TellMac's questions. Pick another key."
            }
            if Self.textEditingKeyCodes.contains(keyCode) {
                return "⌥ with \(keyLabel) moves or deletes by word while typing. Add ⌃ or ⌘."
            }
            if Self.typesCharacter(keyCode) {
                return "⌥ with \(keyLabel) types a character (like é or ß). Add ⌃ or ⌘, or use Space."
            }
        }
        return nil
    }

    static let modifierKeyCodes: Set<UInt32> = Set([kVK_Command, kVK_RightCommand, kVK_Shift, kVK_RightShift, kVK_Option,
                                                    kVK_RightOption, kVK_Control, kVK_RightControl, kVK_CapsLock, kVK_Function].map(UInt32.init))
    static let textEditingKeyCodes: Set<UInt32> = Set([kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow, kVK_Delete,
                                                       kVK_ForwardDelete].map(UInt32.init))

    /// Keys that type something: letters, digits and punctuation (anything without a name of its own).
    static func typesCharacter(_ code: UInt32) -> Bool { namedKeys[code] == nil && !modifierKeyCodes.contains(code) }

    /// Keys with a printed name rather than a character, by key code.
    public static let namedKeys: [UInt32: String] = {
        var names: [Int: String] = [
            kVK_Space: "Space", kVK_Return: "Return", kVK_Tab: "Tab", kVK_Delete: "Delete", kVK_Escape: "Esc",
            kVK_ForwardDelete: "⌦", kVK_Home: "Home", kVK_End: "End", kVK_PageUp: "Page Up", kVK_PageDown: "Page Down",
            kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓", kVK_ANSI_KeypadEnter: "Enter",
        ]
        let fKeys = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
                     kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20]
        for (i, code) in fKeys.enumerated() { names[code] = "F\(i + 1)" }
        return Dictionary(uniqueKeysWithValues: names.map { (UInt32($0.key), $0.value) })
    }()

    /// The label for a recorded key: its name, or the character the keyboard types for it, upper-cased.
    public static func label(keyCode: UInt32, typed: String?) -> String {
        if let name = namedKeys[keyCode] { return name }
        if let typed, let c = typed.first, !c.isWhitespace, !c.isNewline { return String(c).uppercased() }
        return "Key \(keyCode)"
    }

    // MARK: Text, for `tellmac settings`

    /// "ctrl+opt+space", "cmd+opt+t", "opt+f5": names from `Keys` (US key positions).
    public static func parse(_ text: String) -> TalkKey? {
        var modifiers: UInt32 = 0
        var key: (code: UInt32, label: String)?
        for part in text.lowercased().split(separator: "+").map({ $0.trimmingCharacters(in: .whitespaces) }) {
            switch part {
            case "ctrl", "control", "⌃": modifiers |= control
            case "opt", "option", "alt", "⌥": modifiers |= option
            case "cmd", "command", "⌘": modifiers |= command
            case "shift", "⇧": modifiers |= shift
            default:
                guard key == nil, let code = Keys.codes[part] else { return nil }
                let c = UInt32(code)
                key = (c, namedKeys[c] ?? (Self.punctuation[part] ?? part.uppercased()))
            }
        }
        guard let key else { return nil }
        return TalkKey(keyCode: key.code, modifiers: modifiers, keyLabel: key.label)
    }

    static let punctuation: [String: String] = [
        "equal": "=", "minus": "-", "rightbracket": "]", "leftbracket": "[", "quote": "'", "semicolon": ";",
        "backslash": "\\", "comma": ",", "slash": "/", "period": ".", "grave": "`",
    ]
}

/// macOS's own keyboard shortcuts that a talk key would clash with.
public enum SystemShortcuts {
    /// What macOS uses this key for, or nil. Reads System Settings → Keyboard → Keyboard Shortcuts, plus a few
    /// that apps' Edit and Apple menus share.
    public static func use(of key: TalkKey) -> String? {
        let cocoa = cocoaFlags(key.modifiers)
        let stored = CFPreferencesCopyAppValue("AppleSymbolicHotKeys" as CFString, "com.apple.symbolichotkeys" as CFString) as? [String: Any] ?? [:]
        var seen = Set<Int>()
        for (idText, entry) in stored {
            guard let id = Int(idText), let entry = entry as? [String: Any] else { continue }
            seen.insert(id)
            guard (entry["enabled"] as? Bool) ?? ((entry["enabled"] as? Int) == 1),
                  let value = entry["value"] as? [String: Any], let p = value["parameters"] as? [Int], p.count == 3 else { continue }
            if UInt32(p[1]) == key.keyCode, UInt32(p[2]) & 0x1E0000 == cocoa { return names[id] ?? "one of its shortcuts" }
        }
        // Shortcuts that are on by default but not written to the settings until changed.
        for d in defaults where !seen.contains(d.id) && d.keyCode == key.keyCode && d.modifiers == key.modifiers {
            return names[d.id] ?? "one of its shortcuts"
        }
        if let menu = menuShortcuts.first(where: { $0.keyCode == key.keyCode && $0.modifiers == key.modifiers }) { return menu.name }
        return nil
    }

    /// Carbon flags to the NSEvent flags System Settings stores (⇧ 0x20000, ⌃ 0x40000, ⌥ 0x80000, ⌘ 0x100000).
    static func cocoaFlags(_ m: UInt32) -> UInt32 {
        (m & UInt32(shiftKey) != 0 ? 0x20000 : 0) | (m & UInt32(controlKey) != 0 ? 0x40000 : 0)
            | (m & UInt32(optionKey) != 0 ? 0x80000 : 0) | (m & UInt32(cmdKey) != 0 ? 0x100000 : 0)
    }

    static let names: [Int: String] = [
        28: "screenshots", 29: "screenshots", 30: "screenshots", 31: "screenshots", 184: "screenshots",
        32: "Mission Control", 33: "Application windows", 34: "Mission Control", 35: "Application windows",
        36: "Show Desktop", 37: "Show Desktop", 52: "hiding the Dock", 60: "switching input sources",
        61: "switching input sources", 64: "Spotlight", 65: "Finder search", 70: "Look Up",
        79: "moving between desktops", 80: "moving between desktops", 81: "moving between desktops", 82: "moving between desktops",
        118: "switching desktops", 119: "switching desktops", 120: "switching desktops", 121: "switching desktops",
        160: "Launchpad", 162: "accessibility options", 163: "Notification Center", 175: "Do Not Disturb",
    ]

    static let defaults: [(id: Int, keyCode: UInt32, modifiers: UInt32)] = [
        (32, UInt32(kVK_UpArrow), UInt32(controlKey)), (33, UInt32(kVK_DownArrow), UInt32(controlKey)),
        (79, UInt32(kVK_LeftArrow), UInt32(controlKey)), (81, UInt32(kVK_RightArrow), UInt32(controlKey)),
        (60, UInt32(kVK_Space), UInt32(controlKey)), (61, UInt32(kVK_Space), UInt32(controlKey | optionKey)),
        (64, UInt32(kVK_Space), UInt32(cmdKey)), (65, UInt32(kVK_Space), UInt32(cmdKey | optionKey)),
    ]

    static let menuShortcuts: [(keyCode: UInt32, modifiers: UInt32, name: String)] = [
        (UInt32(kVK_Space), UInt32(controlKey | cmdKey), "Emoji & Symbols"),
        (UInt32(kVK_ANSI_F), UInt32(controlKey | cmdKey), "full screen"),
        (UInt32(kVK_ANSI_Q), UInt32(controlKey | cmdKey), "Lock Screen"),
        (UInt32(kVK_Escape), UInt32(optionKey | cmdKey), "Force Quit"),
        (UInt32(kVK_ANSI_D), UInt32(optionKey | cmdKey), "hiding the Dock"),
    ]
}
