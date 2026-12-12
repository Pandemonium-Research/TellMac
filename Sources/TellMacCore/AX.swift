// Small helpers over the Accessibility API, and finding things on screen:
// apps by bundle id, menu items, menu-bar items and Control Center controls.
//
// Nothing here depends on one Mac: processes are looked up by bundle id each time
// (their process ids change at every launch), menu items by their language-independent
// identifier, and Control Center controls by the stable part of their identifier.

import AppKit
import ApplicationServices

public enum AX {
    public static func isTrusted(prompt: Bool) -> Bool {
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt" as CFString: prompt] as CFDictionary)
    }

    static func value(_ element: AXUIElement, _ attribute: String) -> AnyObject? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value as AnyObject?
    }

    static func string(_ element: AXUIElement, _ attribute: String) -> String? { value(element, attribute) as? String }

    static func element(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let v = value(element, attribute), CFGetTypeID(v) == AXUIElementGetTypeID() else { return nil }
        return (v as! AXUIElement)
    }

    static func children(_ element: AXUIElement) -> [AXUIElement] {
        guard let list = value(element, kAXChildrenAttribute) as? [AnyObject] else { return [] }
        return list.compactMap { CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil }
    }

    /// The window the user sees in front. The focused window, unless that's an invisible helper window
    /// (Chrome keeps some, with no subrole and nothing inside): then the frontmost standard window.
    static func frontWindow(_ app: AXUIElement) -> AXUIElement? {
        let focused = element(app, kAXFocusedWindowAttribute) ?? element(app, kAXMainWindowAttribute)
        if let focused, string(focused, kAXSubroleAttribute) != "AXUnknown" { return focused }
        let windows = (value(app, kAXWindowsAttribute) as? [AnyObject] ?? []).compactMap {
            CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil
        }
        return windows.first { string($0, kAXSubroleAttribute) == "AXStandardWindow" && (value($0, kAXMinimizedAttribute) as? Bool) != true }
            ?? focused
    }

    /// Asks an app built on Chrome's engine (Chrome, Spotify, Electron apps) to show its window's contents to
    /// Accessibility: AXManualAccessibility (Electron) and AXEnhancedUserInterface (Chromium, as VoiceOver does).
    /// Returns whether anything was switched on, so the caller can wait a moment and look again (F-025).
    @discardableResult
    static func wakeTree(_ app: NSRunningApplication) -> Bool {
        let root = application(app)
        AXUIElementSetAttributeValue(root, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        if (value(root, "AXEnhancedUserInterface") as? Bool) == true { return false }
        AXUIElementSetAttributeValue(root, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue)
        return true
    }

    /// Runs `body` with AXEnhancedUserInterface off, if it was on: with it on, Chrome-based apps animate and
    /// fight window moves (as Rectangle found).
    static func withoutEnhancedUI<T>(_ window: AXUIElement, _ body: () throws -> T) rethrows -> T {
        var pid: pid_t = 0
        AXUIElementGetPid(window, &pid)
        let root = AXUIElementCreateApplication(pid)
        let wasOn = (value(root, "AXEnhancedUserInterface") as? Bool) == true
        if wasOn { AXUIElementSetAttributeValue(root, "AXEnhancedUserInterface" as CFString, kCFBooleanFalse) }
        defer { if wasOn { AXUIElementSetAttributeValue(root, "AXEnhancedUserInterface" as CFString, kCFBooleanTrue) } }
        return try body()
    }

    @discardableResult
    static func press(_ element: AXUIElement) -> AXError {
        AXUIElementPerformAction(element, kAXPressAction as CFString)
    }

    static func application(_ app: NSRunningApplication) -> AXUIElement {
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 3.0)
        return element
    }

    static func running(bundle: String) -> NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first
    }

    /// The app that has keyboard focus, asked live (NSWorkspace's answer can lag in a command-line tool).
    public static func frontApp() -> NSRunningApplication? {
        let system = AXUIElementCreateSystemWide()
        if let app = element(system, kAXFocusedApplicationAttribute) {
            var pid: pid_t = 0
            if AXUIElementGetPid(app, &pid) == .success, let running = NSRunningApplication(processIdentifier: pid) {
                return running
            }
        }
        return NSWorkspace.shared.frontmostApplication
    }

    /// Depth-first search below `root`.
    static func find(in root: AXUIElement, maxDepth: Int = 16, _ match: (AXUIElement) -> Bool) -> AXUIElement? {
        if match(root) { return root }
        guard maxDepth > 0 else { return nil }
        for child in children(root) {
            if let found = find(in: child, maxDepth: maxDepth - 1, match) { return found }
        }
        return nil
    }

    static func windows(bundle: String) -> [AXUIElement] {
        guard let app = running(bundle: bundle) else { return [] }
        guard let list = value(application(app), kAXWindowsAttribute) as? [AnyObject] else { return [] }
        return list.compactMap { CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil }
    }

    /// Waits while letting the run loop turn, so app activation and similar updates arrive.
    static func pause(_ seconds: TimeInterval) {
        RunLoop.current.run(until: Date().addingTimeInterval(seconds))
    }

    /// Polls `check` every 50 ms until it returns a value or `timeout` passes.
    static func wait<T>(_ timeout: TimeInterval, _ check: () -> T?) -> T? {
        let deadline = Date().addingTimeInterval(timeout)
        repeat {
            if let value = check() { return value }
            pause(0.05)
        } while Date() < deadline
        return nil
    }

    // MARK: Menu bar items (the right-hand side: Control Center, clock, Wi-Fi…)

    /// A menu-bar item by identifier, e.g. "com.apple.menuextra.controlcenter".
    /// On macOS 27 these belong to MenuBarAgent (FINDINGS.md F-009); older systems kept them in
    /// ControlCenter or SystemUIServer, which are tried next.
    static func menuExtra(_ identifier: String) -> AXUIElement? {
        for host in ["com.apple.MenuBarAgent", "com.apple.controlcenter", "com.apple.systemuiserver"] {
            guard let app = running(bundle: host), let bar = element(application(app), "AXExtrasMenuBar") else { continue }
            if let item = find(in: bar, maxDepth: 3, { string($0, kAXIdentifierAttribute) == identifier }) { return item }
        }
        return nil
    }

    // MARK: App menus

    public enum MenuError: Error, CustomStringConvertible {
        case noMenuBar(String)
        case notFound(String, String)
        case disabled(String, String)
        case pressFailed(String, AXError)

        public var description: String {
            switch self {
            case .noMenuBar(let app): return "\(app) has no menu bar TellMac can read"
            case .notFound(let item, let app): return "\(app) has no menu item \(item)"
            case .disabled(let item, let app): return "\(item) is greyed out in \(app) right now"
            case .pressFailed(let item, let error): return "pressing \(item) failed (AXError \(error.rawValue))"
            }
        }
    }

    /// Finds a menu item by identifier (preferred: the same in every language) or by a title path
    /// whose parts may list alternatives, e.g. ["Window", "Centre|Center"]. Then presses it.
    static func pressMenuItem(in app: NSRunningApplication, identifier: String?, path: [String]?) throws -> String {
        let appName = app.localizedName ?? app.bundleIdentifier ?? "the app"
        guard let bar = element(application(app), kAXMenuBarAttribute) else { throw MenuError.noMenuBar(appName) }
        var item: AXUIElement?
        if let identifier {
            item = find(in: bar, maxDepth: 12) { string($0, kAXIdentifierAttribute) == identifier }
        }
        if item == nil, let path {
            item = follow(path, from: bar)
        }
        let label = identifier ?? path?.joined(separator: " > ") ?? "?"
        guard let item else { throw MenuError.notFound(label, appName) }
        let title = string(item, kAXTitleAttribute) ?? label
        if let enabled = value(item, kAXEnabledAttribute) as? Bool, !enabled { throw MenuError.disabled(title, appName) }
        let error = press(item)
        guard error == .success else { throw MenuError.pressFailed(title, error) }
        return title
    }

    /// Walks a title path: menu-bar item, then items, then submenu items.
    static func follow(_ path: [String], from bar: AXUIElement) -> AXUIElement? {
        func matches(_ element: AXUIElement, _ part: String) -> Bool {
            guard let title = string(element, kAXTitleAttribute) else { return false }
            return part.split(separator: "|").contains { title.caseInsensitiveCompare(String($0)) == .orderedSame }
        }
        var level = children(bar)
        var current: AXUIElement?
        for part in path {
            guard let hit = level.first(where: { matches($0, part) }) else { return nil }
            current = hit
            // A menu-bar item or submenu item has one child: the menu, whose children are the items.
            level = children(hit).flatMap { children($0) }
        }
        return current
    }

    // MARK: Control Center

    /// Opens Control Center and returns its window's control whose identifier contains `idPart`.
    /// The caller closes Control Center with `closeControlCenter()`.
    static func openControlCenter(findingControl idPart: String) -> AXUIElement? {
        guard let extra = menuExtra("com.apple.menuextra.controlcenter") else { return nil }
        if windows(bundle: "com.apple.controlcenter").isEmpty { press(extra) }
        return wait(2.0) { controlCenterControl(idPart) }
    }

    static func controlCenterControl(_ idPart: String) -> AXUIElement? {
        for window in windows(bundle: "com.apple.controlcenter") {
            if let control = find(in: window, { element in
                guard let id = string(element, kAXIdentifierAttribute), id.contains(idPart) else { return false }
                let role = string(element, kAXRoleAttribute)
                return role == kAXCheckBoxRole || role == kAXButtonRole || role == kAXSliderRole
            }) { return control }
        }
        return nil
    }

    /// Closes Control Center if it is still open (some switches close it by themselves), and waits
    /// until it has gone, so a command straight after doesn't find it half-closed.
    static func closeControlCenter() {
        if !windows(bundle: "com.apple.controlcenter").isEmpty, let extra = menuExtra("com.apple.menuextra.controlcenter") {
            press(extra)
        }
        _ = wait(1.5) { windows(bundle: "com.apple.controlcenter").isEmpty ? true : nil }
    }
}
