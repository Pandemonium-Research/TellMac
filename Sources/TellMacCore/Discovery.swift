// Commands found on each Mac (docs/starter-commands.md, layer 1): installed apps,
// System Settings panes, and the user's Shortcuts.

import AppKit

public enum Discovery {
    public struct AppEntry: Sendable { public let name: String; public let bundleID: String?; public let path: String }
    public struct Pane: Sendable { public let name: String; public let id: String }

    /// Apps in the usual folders, by the name Finder shows.
    public static func apps() -> [AppEntry] {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let folders = ["/Applications", "/Applications/Utilities", "/System/Applications",
                       "/System/Applications/Utilities", home + "/Applications"]
        var seen = Set<String>()
        var out: [AppEntry] = []
        for folder in folders {
            for name in (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] where name.hasSuffix(".app") {
                let path = folder + "/" + name
                let bundle = Bundle(path: path)
                let display = FileManager.default.displayName(atPath: path).replacingOccurrences(of: ".app", with: "")
                let key = bundle?.bundleIdentifier ?? path
                if seen.insert(key).inserted { out.append(AppEntry(name: display, bundleID: bundle?.bundleIdentifier, path: path)) }
            }
        }
        return out.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Names some panes give themselves that aren't what the Settings window shows.
    static let paneRenames = [
        "PowerPreferences": "Battery", "HeadphoneSettingsExtension": "Headphones", "FollowUps": "Follow-ups",
    ]

    /// System Settings panes: system extensions at the Settings extension point.
    public static func settingsPanes() -> [Pane] {
        let dir = URL(fileURLWithPath: "/System/Library/ExtensionKit/Extensions")
        var out: [Pane] = []
        for url in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
        where url.pathExtension == "appex" {
            guard let b = Bundle(url: url), let info = b.infoDictionary, let id = b.bundleIdentifier,
                  let ex = info["EXAppExtensionAttributes"] as? [String: Any],
                  ex["EXExtensionPointIdentifier"] as? String == "com.apple.Settings.extension.ui" else { continue }
            let local = b.localizedInfoDictionary ?? [:]
            var name = local["CFBundleDisplayName"] as? String ?? info["CFBundleDisplayName"] as? String
                ?? info["CFBundleName"] as? String ?? id
            name = paneRenames[name] ?? name
            out.append(Pane(name: name.replacingOccurrences(of: "\u{2011}", with: "-"), id: id))
        }
        return out.sorted { $0.name < $1.name }
    }

    /// Lowercase, plain hyphens, no "settings" or "the": how a spoken pane name is compared.
    public static func normalize(_ s: String) -> String {
        var t = s.lowercased().replacingOccurrences(of: "\u{2011}", with: "-")
        for word in [" settings", " preferences", "the "] { t = t.replacingOccurrences(of: word, with: "") }
        return t.replacingOccurrences(of: "wifi", with: "wi-fi").replacingOccurrences(of: " and ", with: " & ")
            .trimmingCharacters(in: .whitespaces)
    }

    public static func pane(named spoken: String) -> Pane? {
        let want = normalize(spoken)
        let panes = settingsPanes()
        return panes.first { normalize($0.name) == want } ?? panes.first { normalize($0.name).hasPrefix(want) }
    }

    /// The user's Shortcuts, from the `shortcuts` tool that comes with macOS.
    public static func shortcuts() -> [String] {
        guard let r = try? Proc.run("/usr/bin/shortcuts", ["list"]), r.status == 0 else { return [] }
        return r.out.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }
}

/// Finding and controlling running apps by what the user calls them.
@MainActor
public enum Apps {
    static var regular: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
    }

    /// A running app by name ("safari"), bundle id or .app file name.
    static func running(named name: String) -> NSRunningApplication? {
        func same(_ s: String?) -> Bool { s?.caseInsensitiveCompare(name) == .orderedSame }
        let apps = regular
        return apps.first { same($0.localizedName) } ?? apps.first { same($0.bundleIdentifier) }
            ?? apps.first { same($0.bundleURL?.deletingPathExtension().lastPathComponent) }
            ?? apps.first { ($0.localizedName ?? "").lowercased().hasPrefix(name.lowercased()) }
    }

    static func name(_ app: NSRunningApplication) -> String { app.localizedName ?? app.bundleIdentifier ?? "the app" }

    /// Activates an app and waits until it really has focus.
    /// Since macOS 14 an app may decline to activate another unless it is active itself, so when
    /// that doesn't work within 0.7 s TellMac asks Launch Services to open the app, which always
    /// brings it to the front (F-010).
    public static func activate(_ app: NSRunningApplication) throws {
        func isFront() -> Bool? { AX.frontApp()?.processIdentifier == app.processIdentifier ? true : nil }
        app.unhide()
        app.activate()
        if AX.wait(0.7, isFront) != nil { return }
        if let url = app.bundleURL { _ = try? Proc.run("/usr/bin/open", [url.path]) }
        guard AX.wait(2.0, isFront) != nil else {
            throw RunError.failed("\(name(app)) didn't come to the front")
        }
    }

    static func bringToFront(bundle: String) throws {
        if let app = AX.running(bundle: bundle) { try activate(app); return }
        let r = try Proc.run("/usr/bin/open", ["-b", bundle])
        guard r.status == 0 else { throw RunError.notFound("\(bundle) isn't installed") }
        guard let app = AX.wait(5.0, { AX.running(bundle: bundle) }) else { throw RunError.failed("\(bundle) didn't start") }
        try activate(app)
    }

    /// Opens an app by name and waits until it's running.
    static func open(named name: String) throws -> NSRunningApplication {
        let r = try Proc.run("/usr/bin/open", ["-a", name])
        guard r.status == 0 else { throw RunError.notFound("no app called \(name)") }
        guard let app = AX.wait(5.0, { running(named: name) }) else { throw RunError.failed("\(name) didn't start") }
        return app
    }

    /// The app, running and showing a window it can arrange (T-048): opened if it isn't running, and asked for a
    /// window if it has none, as clicking its icon in the Dock does. Waits up to 5 s in all.
    static func withWindow(named name: String) throws -> NSRunningApplication {
        let wasRunning = running(named: name)
        let app = try wasRunning ?? open(named: name)
        let element = AX.application(app)
        if AX.frontWindow(element) != nil { return app }
        // Just opened: its window is usually on its way. Already running with none: open it again, which
        // sends the "reopen" event most apps answer with a new window.
        if wasRunning == nil, AX.wait(2.5, { AX.frontWindow(element) }) != nil { return app }
        if let url = app.bundleURL { _ = try? Proc.run("/usr/bin/open", [url.path]) }
        guard AX.wait(wasRunning == nil ? 2.5 : 5.0, { AX.frontWindow(element) }) != nil else {
            throw RunError.notFound("\(Apps.name(app)) didn't open a window to arrange")
        }
        return app
    }
}
