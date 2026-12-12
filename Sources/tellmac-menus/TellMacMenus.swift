// tellmac-menus: list every menu item of a running app, with its menu path and
// keyboard shortcut, read through the macOS Accessibility API.
// Part 1 of TellMac (DECISIONS.md D-004): measures how big the free action catalog is.

import AppKit
import ApplicationServices

// MARK: - Entry point

@main
@MainActor
struct TellMacMenus {
    static let usage = """
        Usage: tellmac-menus [--app <name | bundle id>]

        Lists every menu item of a running app: its menu path, keyboard shortcut,
        and whether it is disabled right now, followed by a summary.
        Without --app it reads the app in front.

        Needs the Accessibility permission for the app you run it from
        (System Settings > Privacy & Security > Accessibility).
        """

    static func main() {
        let query = parseArguments(Array(CommandLine.arguments.dropFirst()))

        let promptOption = "AXTrustedCheckOptionPrompt" as CFString
        guard AXIsProcessTrustedWithOptions([promptOption: true] as CFDictionary) else {
            fail("""
                No Accessibility permission. Allow the app you are running this from \
                (Terminal, VS Code, ...) in System Settings > Privacy & Security > \
                Accessibility, then run this again.
                """, code: 2)
        }

        guard let app = findApp(query) else {
            let running = NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular }
                .compactMap(\.localizedName).sorted().joined(separator: ", ")
            fail("No running app matches \"\(query ?? "")\". Running apps: \(running)")
        }

        let appElement = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(appElement, 3.0)

        let reader = MenuReader()
        let clock = ContinuousClock()
        var readError: AXError?
        let elapsed = clock.measure { readError = reader.read(app: appElement) }
        if let readError {
            fail("Could not read the menu bar of \(app.localizedName ?? "the app"): AXError \(readError.rawValue) (\(describe(readError))).")
        }

        Report(app: app, reader: reader, elapsed: elapsed).print()
    }

    static func parseArguments(_ args: [String]) -> String? {
        var query: String?
        var i = 0
        while i < args.count {
            switch args[i] {
            case "-h", "--help":
                Swift.print(usage)
                exit(0)
            case "--app":
                guard i + 1 < args.count else { fail("--app needs an app name or bundle id.") }
                query = args[i + 1]
                i += 1
            default:
                fail("Unknown argument: \(args[i])\n\n\(usage)")
            }
            i += 1
        }
        return query
    }

    /// The app in front, or the running app whose bundle id, name or .app file name matches.
    static func findApp(_ query: String?) -> NSRunningApplication? {
        guard let query else { return NSWorkspace.shared.frontmostApplication }
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        func same(_ s: String?) -> Bool { s?.caseInsensitiveCompare(query) == .orderedSame }
        return apps.first { same($0.bundleIdentifier) }
            ?? apps.first { same($0.localizedName) }
            ?? apps.first { same($0.bundleURL?.deletingPathExtension().lastPathComponent) }
    }

    static func describe(_ error: AXError) -> String {
        switch error {
        case .apiDisabled: return "Accessibility permission missing"
        case .cannotComplete: return "the app did not answer in time"
        case .noValue: return "the app has no menu bar"
        case .invalidUIElement: return "the app has quit"
        default: return "see AXError.h"
        }
    }

    static func fail(_ message: String, code: Int32 = 1) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(code)
    }
}

// MARK: - Reading the menu tree

struct MenuItem {
    let path: [String]
    let shortcut: String?
    let enabled: Bool
    let inAppleMenu: Bool
}

/// Values of several attributes of one element, fetched in one Accessibility call.
struct Attributes {
    let values: [String: AnyObject]

    func string(_ name: String) -> String? { values[name] as? String }
    func bool(_ name: String) -> Bool? { values[name] as? Bool }
    func int(_ name: String) -> Int? { (values[name] as? NSNumber)?.intValue }
    func elements(_ name: String) -> [AXUIElement] {
        guard let list = values[name] as? [AnyObject] else { return [] }
        return list.compactMap { CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil }
    }
}

final class MenuReader {
    private(set) var items: [MenuItem] = []
    private(set) var submenuCount = 0
    private(set) var emptySubmenus: [String] = []
    private(set) var separatorCount = 0
    private(set) var accessibilityCalls = 0
    private(set) var failedReads = 0

    private static let itemAttributes = [
        kAXTitleAttribute, kAXEnabledAttribute, kAXChildrenAttribute,
        kAXMenuItemCmdCharAttribute, kAXMenuItemCmdModifiersAttribute, kAXMenuItemCmdGlyphAttribute,
        kAXMenuItemCmdVirtualKeyAttribute,
    ]

    /// Walks the whole menu bar. Returns the error if the menu bar itself can't be read.
    func read(app: AXUIElement) -> AXError? {
        var value: CFTypeRef?
        accessibilityCalls += 1
        let error = AXUIElementCopyAttributeValue(app, kAXMenuBarAttribute as CFString, &value)
        guard error == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return error == .success ? .noValue : error
        }
        let menuBar = value as! AXUIElement

        // Menu bar items: the Apple menu first, then the app's menus.
        for (index, barItem) in children(of: menuBar).enumerated() {
            let attrs = attributes(of: barItem, [kAXTitleAttribute, kAXChildrenAttribute])
            let title = attrs.string(kAXTitleAttribute) ?? "?"
            for menu in attrs.elements(kAXChildrenAttribute) {
                readMenu(menu, path: [title], inAppleMenu: index == 0)
            }
        }
        return nil
    }

    /// Reads one menu; returns how many entries it had.
    @discardableResult
    private func readMenu(_ menu: AXUIElement, path: [String], inAppleMenu: Bool) -> Int {
        let entries = children(of: menu)
        for entry in entries {
            let attrs = attributes(of: entry, Self.itemAttributes)
            let title = attrs.string(kAXTitleAttribute) ?? ""
            let submenus = attrs.elements(kAXChildrenAttribute)

            if !submenus.isEmpty {
                submenuCount += 1
                let subPath = path + [title]
                let count = submenus.reduce(0) { $0 + readMenu($1, path: subPath, inAppleMenu: inAppleMenu) }
                if count == 0 { emptySubmenus.append(subPath.joined(separator: " > ")) }
            } else if title.isEmpty {
                separatorCount += 1
            } else {
                items.append(MenuItem(
                    path: path + [title],
                    shortcut: Shortcut.format(
                        char: attrs.string(kAXMenuItemCmdCharAttribute),
                        glyph: attrs.int(kAXMenuItemCmdGlyphAttribute),
                        virtualKey: attrs.int(kAXMenuItemCmdVirtualKeyAttribute),
                        modifiers: attrs.int(kAXMenuItemCmdModifiersAttribute)),
                    enabled: attrs.bool(kAXEnabledAttribute) ?? true,
                    inAppleMenu: inAppleMenu))
            }
        }
        return entries.count
    }

    private func children(of element: AXUIElement) -> [AXUIElement] {
        attributes(of: element, [kAXChildrenAttribute]).elements(kAXChildrenAttribute)
    }

    private func attributes(of element: AXUIElement, _ names: [String]) -> Attributes {
        accessibilityCalls += 1
        var raw: CFArray?
        let error = AXUIElementCopyMultipleAttributeValues(element, names as CFArray, [], &raw)
        guard error == .success, let list = raw as? [AnyObject] else {
            failedReads += 1
            return Attributes(values: [:])
        }
        var values: [String: AnyObject] = [:]
        for (name, value) in zip(names, list) {
            // A missing attribute comes back as an AXValue wrapping an error.
            if CFGetTypeID(value) == AXValueGetTypeID(), AXValueGetType(value as! AXValue) == .axError { continue }
            values[name] = value
        }
        return Attributes(values: values)
    }
}

// MARK: - Keyboard shortcuts

enum Shortcut {
    // kAXMenuItemModifier* bits. With no bits set the shortcut is Command + key.
    // Bit 16 (Globe/fn) is not in AXAttributeConstants.h; found by probing Finder's
    // window-tiling items (e.g. Window > Centre = 🌐⌃C, modifiers 0x1C), 12 Dec 2026.
    static let shift = 1, option = 2, control = 4, noCommand = 8, function = 16

    /// Builds e.g. "⇧⌘N" from the Accessibility attributes, or nil when the item has no shortcut.
    /// The key comes from the glyph if there is one, else the key character, else the
    /// virtual key code (some items, e.g. Window > Move & Resize > Left, only have that).
    static func format(char: String?, glyph: Int?, virtualKey: Int?, modifiers: Int?) -> String? {
        let key: String
        if let glyph, glyph != 0 {
            key = glyphNames[glyph] ?? String(format: "glyph 0x%02X", glyph)
        } else if let char, !char.isEmpty {
            key = keyName(char)
        } else if let virtualKey {
            key = virtualKeyNames[virtualKey] ?? "key code \(virtualKey)"
        } else {
            return nil
        }
        let mods = modifiers ?? 0
        var text = ""
        if mods & function != 0 { text += "🌐" }
        if mods & control != 0 { text += "⌃" }
        if mods & option != 0 { text += "⌥" }
        if mods & shift != 0 { text += "⇧" }
        if mods & noCommand == 0 { text += "⌘" }
        return text + key
    }

    static func keyName(_ char: String) -> String {
        guard let scalar = char.unicodeScalars.first else { return char }
        switch scalar.value {
        case 0x03: return "⌤"
        case 0x08, 0x7F: return "⌫"
        case 0x09: return "⇥"
        case 0x0D: return "↩"
        case 0x1B: return "⎋"
        case 0x20: return "Space"
        case 0xF700: return "↑"
        case 0xF701: return "↓"
        case 0xF702: return "←"
        case 0xF703: return "→"
        case 0xF704...0xF726: return "F\(scalar.value - 0xF704 + 1)"
        case 0xF728: return "⌦"
        case 0xF729: return "↖"
        case 0xF72B: return "↘"
        case 0xF72C: return "⇞"
        case 0xF72D: return "⇟"
        case 0xF700...0xF8FF: return String(format: "U+%04X", scalar.value)
        default: return char.uppercased()
        }
    }

    // Menu glyph codes (kMenu*Glyph in Carbon's Menus.h).
    static let glyphNames: [Int: String] = {
        var names: [Int: String] = [
            0x02: "⇥", 0x03: "⇤", 0x04: "⌤", 0x05: "⇧", 0x06: "⌃", 0x07: "⌥", 0x09: "Space",
            0x0A: "⌦", 0x0B: "↩", 0x0C: "↪", 0x0D: "↩", 0x11: "⌘", 0x17: "⌫",
            0x18: "←", 0x19: "↑", 0x1A: "→", 0x1B: "⎋", 0x1C: "⌧",
            0x62: "⇞", 0x63: "⇪", 0x64: "←", 0x65: "→", 0x66: "↖", 0x67: "Help",
            0x68: "↑", 0x69: "↘", 0x6A: "↓", 0x6B: "⇟", 0x6E: "Power", 0x8C: "⏏",
            // Newer glyphs, not in Menus.h; identified from Finder's Edit menu, 12 Dec 2026.
            0x95: "🌐", 0x96: "🎤",
        ]
        for n in 0..<12 { names[0x6F + n] = "F\(n + 1)" }   // F1–F12
        for n in 0..<3 { names[0x87 + n] = "F\(n + 13)" }   // F13–F15
        return names
    }()

    // Layout-independent virtual key codes (kVK_* in Carbon's Events.h). Letter keys
    // depend on the keyboard layout, so they are not mapped here.
    static let virtualKeyNames: [Int: String] = [
        36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "⎋", 76: "⌤", 117: "⌦",
        115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8",
        101: "F9", 109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15",
    ]
}

// MARK: - Output

struct Report {
    let app: NSRunningApplication
    let reader: MenuReader
    let elapsed: Duration

    func print() {
        let name = app.localizedName ?? "?"
        Swift.print("\(name) (\(app.bundleIdentifier ?? "no bundle id"), pid \(app.processIdentifier))\n")

        let items = reader.items
        let paths = items.map { $0.path.joined(separator: " > ") }
        let width = min(paths.map(\.count).max() ?? 0, 72)
        for (item, path) in zip(items, paths) {
            var line = path + String(repeating: " ", count: max(2, width + 2 - path.count))
            line += item.shortcut ?? ""
            if !item.enabled { line += (item.shortcut == nil ? "" : "  ") + "(disabled now)" }
            Swift.print(line.trimmingCharacters(in: .whitespaces))
        }

        let appleMenu = items.filter(\.inAppleMenu).count
        let withShortcut = items.filter { $0.shortcut != nil }.count
        let disabled = items.filter { !$0.enabled }.count
        let duplicates = paths.count - Set(paths).count
        let depth = items.map(\.path.count).max() ?? 0
        let ms = Double(elapsed.components.seconds) * 1000 + Double(elapsed.components.attoseconds) / 1e15
        let calls = reader.accessibilityCalls

        Swift.print("""

            Summary for \(name)
              Menu items:               \(items.count)  (\(items.count - appleMenu) in the app's menus, \(appleMenu) in the Apple menu)
              With a keyboard shortcut: \(withShortcut)
              Disabled right now:       \(disabled)
              Duplicate paths:          \(duplicates)
              Submenus:                 \(reader.submenuCount)  (\(reader.emptySubmenus.count) empty when read; these may fill in only when opened)
              Separators / untitled:    \(reader.separatorCount)
              Deepest path:             \(depth) levels
              Accessibility calls:      \(calls) in \(String(format: "%.1f", ms)) ms (\(String(format: "%.2f", calls > 0 ? ms / Double(calls) : 0)) ms per call)
              Failed reads:             \(reader.failedReads)
            """)
        if !reader.emptySubmenus.isEmpty {
            Swift.print("  Empty submenus: " + reader.emptySubmenus.joined(separator: "; "))
        }
    }
}
