// Between the steps of a plan (DECISIONS.md D-021): instead of a fixed pause, wait until what a step started is
// ready for the next one (the app in front with a window, the page loaded), and say which app the next steps
// are meant for, so they never act on whatever else happens to be in front.

import AppKit
import ApplicationServices

public enum Readiness {
    public enum Outcome {
        /// Ready. `app`: the app the following steps should act on (nil: unchanged).
        case ready(app: NSRunningApplication?)
        /// It didn't happen in time; the rest of the plan shouldn't run.
        case notReady(String)
    }

    static let appCommands: Set<String> = ["open-app", "switch-to-app", "activate"]
    static let folderCommands: Set<String> = ["open-downloads", "open-documents", "open-desktop-folder", "open-home",
                                              "open-applications", "open-icloud", "open-folder"]

    /// Whether a running app is the one a command named: its name, or its bundle's file name
    /// (Visual Studio Code runs as "Code").
    public static func isApp(_ app: NSRunningApplication, named name: String) -> Bool {
        let n = name.lowercased()
        if app.localizedName?.lowercased() == n { return true }
        return app.bundleURL?.deletingPathExtension().lastPathComponent.lowercased() == n
    }

    /// The browser that opens web links when none is named.
    static func defaultBrowser() -> String? {
        guard let url = URL(string: "https://example.com"), let app = NSWorkspace.shared.urlForApplication(toOpen: url) else { return nil }
        return app.deletingPathExtension().lastPathComponent
    }

    /// After a step, waits until what it started is ready for the next step (at most `timeout` seconds).
    @MainActor
    public static func wait(after command: Command, slots: [String: String], timeout: TimeInterval = 12) -> Outcome {
        let id = command.id
        if appCommands.contains(id), let name = slots["app"] {
            return waitForApp(timeout: timeout, what: name) { isApp($0, named: name) }
        }
        if Matcher.browserCommands.contains(id) {
            let front = AX.frontApp()
            let browser = slots["browser"] ?? (front.flatMap { $0.localizedName }.flatMap { Matcher.browsers.contains($0) ? $0 : nil }) ?? defaultBrowser()
            guard let browser else { settle(); return .ready(app: nil) }
            let outcome = waitForApp(timeout: timeout, what: browser) { isApp($0, named: browser) }
            if case .ready(let app) = outcome, let app { waitForPage(in: app, timeout: timeout) }
            return outcome
        }
        if folderCommands.contains(id) {
            return waitForApp(timeout: timeout, what: "Finder") { $0.bundleIdentifier == "com.apple.finder" }
        }
        settle()
        return .ready(app: nil)
    }

    /// A short pause for steps that change things inside the app in front (a new tab, a key, a click).
    static func settle() { RunLoop.current.run(until: Date().addingTimeInterval(0.3)) }

    /// Until that app is in front with a window.
    @MainActor
    static func waitForApp(timeout: TimeInterval, what: String, _ matches: (NSRunningApplication) -> Bool) -> Outcome {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let front = AX.frontApp(), matches(front), AX.frontWindow(AX.application(front)) != nil {
                RunLoop.current.run(until: Date().addingTimeInterval(0.15))  // let its window settle
                return .ready(app: front)
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }
        return .notReady("\(what) didn't come to the front within \(Int(timeout)) s")
    }

    /// Until the front window's page says it has loaded, or its title stops changing (browsers that don't say).
    @MainActor
    static func waitForPage(in app: NSRunningApplication, timeout: TimeInterval) {
        let deadline = Date().addingTimeInterval(timeout)
        var lastTitle = "", sameSince = Date()
        while Date() < deadline {
            guard let window = AX.frontWindow(AX.application(app)) else { break }
            if let web = webArea(in: window) {
                if (AX.value(web, "AXLoaded") as? Bool) == true { return }
            } else {
                let title = AX.string(window, kAXTitleAttribute) ?? ""
                if title != lastTitle { lastTitle = title; sameSince = Date() } else if Date().timeIntervalSince(sameSince) > 0.8 { return }
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.15))
        }
    }

    static func webArea(in window: AXUIElement) -> AXUIElement? {
        var queue = [window], seen = 0
        while !queue.isEmpty, seen < 400 {
            let e = queue.removeFirst()
            seen += 1
            if AX.string(e, kAXRoleAttribute) == "AXWebArea" { return e }
            queue += AX.children(e)
        }
        return nil
    }
}
