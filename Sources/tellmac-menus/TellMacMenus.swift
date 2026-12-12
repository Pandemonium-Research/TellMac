// tellmac-menus: list every menu item of a running app, with its menu path and
// keyboard shortcut, read through the macOS Accessibility API.
// Part 1 of TellMac (DECISIONS.md D-004): measures how big the free action catalog is.

import AppKit
import ApplicationServices
import TellMacCore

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
