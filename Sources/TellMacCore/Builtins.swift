// Commands written in Swift because no single program or key press does them well.

import AppKit
import CoreAudio
import ObjectiveC

@MainActor
enum Builtins {
    nonisolated static let all = [
        // apps
        "activate", "quit", "quit-front", "hide", "hide-front", "unhide-all", "next-app", "previous-app",
        "restart-app", "restart-front", "force-quit", "quit-all", "quit-all-except-front", "side-by-side",
        // desktops
        "next-desktop", "previous-desktop", "go-to-desktop",
        // web, settings, shortcuts
        "open-site", "search", "open-settings", "run-shortcut",
        // files
        "open-last-download", "open-file", "eject-all", "close-mission-control",
        // screenshots
        "screenshot-screen", "screenshot-clipboard", "screenshot-selection", "screenshot-window", "copy-last-screenshot",
        // display, sound, network, power
        "night-shift-on", "night-shift-off", "sound-output", "mic-mute", "mic-unmute",
        "type-text", "type-in-field", "ask-ai",
        // clicking inside a window (D-018)
        "click-named", "click-position", "show-numbers", "hide-numbers", "click-number", "press-key",
        "scroll-down", "scroll-up", "scroll-top", "scroll-bottom",
        "wifi-on", "wifi-off", "network-info", "battery", "vpn-connect", "vpn-disconnect", "keep-awake", "stop-keep-awake",
        // editing, TellMac
        "clear-clipboard", "help", "are-you-there", "repeat", "note",
        // planned; they say so when run
        "not-built",
    ]

    nonisolated static let needsAccessibility: Set<String> = ["side-by-side", "next-desktop", "previous-desktop", "go-to-desktop", "close-mission-control",
                                                              "type-text", "type-in-field", "click-named", "click-position", "show-numbers", "click-number",
                                                              "press-key", "scroll-down", "scroll-up", "scroll-top", "scroll-bottom"]
    /// Files that can run code: shown in Finder, never opened by voice.
    nonisolated static let runsCode: Set<String> = ["app", "pkg", "mpkg", "command", "sh", "tool", "terminal", "workflow", "scpt", "applescript", "dmg"]

    /// Clicks a button, link or item found by name, position or number, with the menu rules (D-007): a risky
    /// label ("Delete", "Send", "Erase…") is asked about on the panel first; a hands-only one is refused.
    static func clickSafely(_ t: Clicking.Target, command: Command, app: NSRunningApplication, runner: Runner) throws {
        let what = Clicking.name(t)
        switch MenuSafety.classify(t.label) {
        case .handsOnly:
            throw RunError.failed("\(what) is hands-only: TellMac won't click it; click it yourself")
        case .confirm:
            guard let ok = runner.confirm(command, "click \(what) in \(Apps.name(app))"), ok.commandID == command.id else {
                throw RunError.notConfirmed(command.id)
            }
        case .run:
            break
        }
        // Numbers on screen go stale once anything is clicked.
        NumberOverlay.shared.hide()
        Clicking.click(t)
        runner.say("Clicked \(what).")
    }

    static func describe(_ op: String, command: Command, slots: [String: String], runner: Runner) throws -> String {
        func slot(_ n: String) -> String { slots[n] ?? "?" }
        switch op {
        case "quit-all", "quit-all-except-front":
            let names = quitAllTargets(exceptFront: op == "quit-all-except-front").map(Apps.name)
            return "quit \(names.count) apps: \(names.joined(separator: ", ")). Each app asks about unsaved work."
        case "force-quit":
            return "force-quit \(Apps.running(named: slot("app")).map(Apps.name) ?? slot("app")); unsaved work in it is lost"
        case "repeat":
            guard let last = State.load().last, let c = runner.catalog.command(last.id) else { return "repeat: nothing to repeat yet" }
            return "repeat \(c.id): \(try runner.describe(c, slots: last.slots))"
        case "note":
            return command.note ?? command.title
        case "not-built":
            return "not built yet: \(command.note ?? command.title)"
        default:
            let filled = slots.isEmpty ? "" : " (" + slots.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ") + ")"
            return "\(op)\(filled)"
        }
    }

    static func run(_ op: String, command: Command, slots: [String: String], runner: Runner) throws {
        let say = runner.say
        func slot(_ name: String) throws -> String {
            guard let v = slots[name] else { throw RunError.badSlot("say which \(name)") }
            return v
        }
        func runningApp(_ name: String) throws -> NSRunningApplication {
            guard let app = Apps.running(named: name) else { throw RunError.notFound("\(name) isn't running") }
            return app
        }
        func front() throws -> NSRunningApplication {
            guard let app = AX.frontApp() else { throw RunError.notFound("no app is in front") }
            return app
        }

        switch op {
        // MARK: Apps
        case "activate":
            let name = try slot("app")
            let app = try Apps.running(named: name) ?? Apps.open(named: name)
            try Apps.activate(app)
        case "quit":
            let app = try runningApp(try slot("app"))
            app.terminate()
            say("Asked \(Apps.name(app)) to quit.")
        case "quit-front":
            let app = try front()
            app.terminate()
            say("Asked \(Apps.name(app)) to quit.")
        case "hide":
            let app = try runningApp(try slot("app"))
            app.hide()
        case "hide-front":
            try front().hide()
        case "unhide-all":
            for app in Apps.regular where app.isHidden { app.unhide() }
        case "next-app", "previous-app":
            // Cycle through visible apps in the order they were opened.
            let apps = Apps.regular.filter { !$0.isHidden }
            guard apps.count > 1, let current = AX.frontApp(),
                  let i = apps.firstIndex(where: { $0.processIdentifier == current.processIdentifier }) else {
                throw RunError.notFound("no other app to switch to")
            }
            let next = apps[(i + (op == "next-app" ? 1 : apps.count - 1)) % apps.count]
            try Apps.activate(next)
            say("Switched to \(Apps.name(next)).")
        case "restart-app", "restart-front":
            let app = op == "restart-front" ? try front() : try runningApp(try slot("app"))
            guard let url = app.bundleURL else { throw RunError.failed("can't tell where \(Apps.name(app)) is installed") }
            app.terminate()
            guard AX.wait(15.0, { app.isTerminated ? true : nil }) != nil else {
                throw RunError.failed("\(Apps.name(app)) didn't quit (perhaps it's asking about unsaved work), so it wasn't reopened")
            }
            _ = try Proc.run("/usr/bin/open", [url.path])
            say("Restarted \(Apps.name(app)).")
        case "force-quit":
            let app = try runningApp(try slot("app"))
            _ = app.forceTerminate()
            say("Force-quit \(Apps.name(app)).")
        case "quit-all", "quit-all-except-front":
            let targets = quitAllTargets(exceptFront: op == "quit-all-except-front")
            for app in targets { app.terminate() }
            say("Asked \(targets.count) apps to quit.")
        case "side-by-side":
            // Each app's front window is placed directly. macOS's own "Left & Right" pairs the front
            // window with the one behind it, which may belong to the same app (F-010).
            let a = try slot("app1"), b = try slot("app2")
            // Each opened, or asked for a window, if needed (T-048: "Notes has no window to move" with Notes closed).
            let right = try Apps.withWindow(named: b)
            let left = try Apps.withWindow(named: a)
            try WindowOps.place(right, "right-half")
            try WindowOps.place(left, "left-half")
            try Apps.activate(right)
            try Apps.activate(left)
            say("\(Apps.name(left)) on the left, \(Apps.name(right)) on the right.")

        // MARK: Desktops
        case "next-desktop", "previous-desktop", "go-to-desktop":
            // "go to the main desktop" names no number: Desktop 1 (the user, T-026).
            try Desktops.go(op, n: slots["n"].flatMap { Int($0) } ?? (op == "go-to-desktop" ? 1 : nil), say: say)

        // MARK: Web, Settings, Shortcuts
        case "open-site":
            let name = try slot("site").lowercased()
            var url = runner.catalog.websites[name]
            if url == nil, name.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$"#, options: .regularExpression) != nil {
                url = "https://" + name
            }
            guard let url else { throw RunError.notFound("no website called \(name) in TellMac's list") }
            try openURL(url, say, in: slots["browser"])
        case "search":
            let engine = try slot("engine").lowercased()
            guard let template = runner.catalog.searchEngines[engine] else {
                throw RunError.notFound("TellMac can't search \(engine); it knows \(runner.catalog.searchEngines.keys.sorted().joined(separator: ", "))")
            }
            try openURL(try runner.fill(template, ["text": try slot("text")], url: true) ?? "", say, in: slots["browser"])
        case "open-settings":
            let spoken = try slot("pane")
            guard let pane = Discovery.pane(named: spoken) else { throw RunError.notFound("no Settings pane called \(spoken)") }
            try openURL("x-apple.systempreferences:\(pane.id)", say)
        case "run-shortcut":
            let spoken = try slot("shortcut")
            // The spoken name only picks from the user's own list; it is never passed on as typed.
            guard let name = Discovery.shortcuts().first(where: { $0.caseInsensitiveCompare(spoken) == .orderedSame }) else {
                throw RunError.notFound("you have no Shortcut called \(spoken)")
            }
            let r = try Proc.run("/usr/bin/shortcuts", ["run", name], timeout: 120)
            guard r.status == 0 else { throw RunError.failed("the Shortcut failed: \(r.err)") }
            say("Ran the Shortcut \(name).")

        // MARK: Files
        case "open-last-download":
            let downloads = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
            guard let file = newest(in: downloads, where: { !$0.lastPathComponent.hasSuffix(".download") }) else {
                throw RunError.notFound("Downloads is empty")
            }
            // Never open something that runs code; show it in Finder instead.
            if runsCode.contains(file.pathExtension.lowercased()) {
                _ = try Proc.run("/usr/bin/open", ["-R", file.path])
                say("\(file.lastPathComponent) can run code, so TellMac shows it in Finder instead of opening it.")
            } else {
                _ = try Proc.run("/usr/bin/open", [file.path])
                say("Opened \(file.lastPathComponent).")
            }
        case "open-file":
            let query = try slot("file")
            let folders = slots["folder"].flatMap { FileSearch.folder(named: $0) }.map { [$0] } ?? FileSearch.defaultFolders
            let found = FileSearch.search(query, in: folders)
            let places = folders.map(\.lastPathComponent).map { $0 == "com~apple~CloudDocs" ? "iCloud Drive" : $0 }.joined(separator: ", ")
            guard let best = found.first, best.score >= 0.7 else { throw RunError.notFound("no file named like \"\(query)\" in \(places)") }
            // Two names fitting almost equally well: ask for more of the name rather than guess.
            if found.count > 1, found[1].score >= best.score - 0.05 {
                let names = found.prefix(3).map(\.url.lastPathComponent).joined(separator: "; ")
                say("Several files fit \"\(query)\": \(names). Say more of the name.")
                return
            }
            if runsCode.contains(best.url.pathExtension.lowercased()) {
                _ = try Proc.run("/usr/bin/open", ["-R", best.url.path])
                say("\(best.url.lastPathComponent) can run code, so TellMac shows it in Finder instead of opening it.")
            } else {
                _ = try Proc.run("/usr/bin/open", [best.url.path])
                say("Opened \(best.url.lastPathComponent).")
            }
        case "close-mission-control":
            guard Desktops.missionControlIsOpen else { say("Mission Control isn't open."); return }
            Keys.post(try Keys.parse("ctrl+down"))
            guard AX.wait(2.0, { Desktops.missionControlIsOpen ? nil : true }) != nil else {
                throw RunError.failed("pressed ⌃↓, but Mission Control is still open")
            }
            say("Closed Mission Control.")
        case "eject-all":
            let keys: [URLResourceKey] = [.volumeIsEjectableKey, .volumeIsRemovableKey, .volumeIsInternalKey]
            let volumes = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
            let ejectable = volumes.filter { url in
                guard url.path != "/", let v = try? url.resourceValues(forKeys: Set(keys)) else { return false }
                return v.volumeIsEjectable == true || v.volumeIsRemovable == true || v.volumeIsInternal == false
            }
            guard !ejectable.isEmpty else { say("No disks to eject."); return }
            for url in ejectable {
                do { try NSWorkspace.shared.unmountAndEjectDevice(at: url); say("Ejected \(url.lastPathComponent).") }
                catch { say("Couldn't eject \(url.lastPathComponent): \(error.localizedDescription)") }
            }

        // MARK: Screenshots
        case "screenshot-screen", "screenshot-selection", "screenshot-window":
            let file = screenshotFolder().appendingPathComponent(screenshotName())
            let mode: [String] = op == "screenshot-selection" ? ["-i", "-s"] : op == "screenshot-window" ? ["-i", "-W"] : []
            let r = try Proc.run("/usr/sbin/screencapture", mode + [file.path], timeout: 120)
            guard r.status == 0, FileManager.default.fileExists(atPath: file.path) else {
                if r.status == 0 { say("Screenshot cancelled."); return }
                throw RunError.failed("screencapture failed; does this app have the Screen Recording permission?")
            }
            say("Saved \(file.lastPathComponent).")
        case "screenshot-clipboard":
            let r = try Proc.run("/usr/sbin/screencapture", ["-c"])
            guard r.status == 0 else { throw RunError.failed("screencapture failed; does this app have the Screen Recording permission?") }
            say("Screenshot copied.")
        case "copy-last-screenshot":
            let folder = screenshotFolder()
            guard let file = newest(in: folder, where: { url in
                let n = url.lastPathComponent
                return (n.hasPrefix("Screenshot") || n.hasPrefix("Screen Shot")) && ["png", "jpg", "heic"].contains(url.pathExtension.lowercased())
            }) else { throw RunError.notFound("no screenshots in \(folder.path)") }
            let board = NSPasteboard.general
            board.clearContents()
            var items: [NSPasteboardWriting] = [file as NSURL]
            if let image = NSImage(contentsOf: file) { items.append(image) }
            board.writeObjects(items)
            say("Copied \(file.lastPathComponent).")

        // MARK: Display, sound, network, power
        case "night-shift-on", "night-shift-off":
            try NightShift.set(op == "night-shift-on", say: say)
        case "sound-output":
            try Audio.setOutput(named: try slot("device"), say: say)
        case "mic-mute":
            let r = try Proc.run("/usr/bin/osascript", ["-e", "input volume of (get volume settings)"])
            if let level = Int(r.out.trimmingCharacters(in: .whitespacesAndNewlines)), level > 0 {
                State.update { $0.micVolume = level }
            }
            _ = try Proc.run("/usr/bin/osascript", ["-e", "set volume input volume 0"])
            say("Microphone muted.")
        case "mic-unmute":
            let level = State.load().micVolume ?? 75
            _ = try Proc.run("/usr/bin/osascript", ["-e", "on run argv", "-e", "set volume input volume ((item 1 of argv) as integer)", "-e", "end run", String(level)])
            say("Microphone back to \(level)%.")
        case "wifi-on", "wifi-off":
            let device = try wifiDevice()
            let r = try Proc.run("/usr/sbin/networksetup", ["-setairportpower", device, op == "wifi-on" ? "on" : "off"])
            guard r.status == 0 else { throw RunError.failed("networksetup failed: \(r.err)") }
            let check = try Proc.run("/usr/sbin/networksetup", ["-getairportpower", device])
            say(check.out.trimmingCharacters(in: .whitespacesAndNewlines))
        case "type-text":
            try Typing.typeIntoFocused(try slot("text"), app: AX.frontApp())
            say("Typed it.")
        case "type-in-field":
            guard let app = AX.frontApp() else { throw RunError.failed("no app is in front") }
            try Typing.type(try slot("text"), intoFieldNamed: try slot("field"), app: app)
            say("Typed it in the \(try slot("field")).")
        case "ask-ai":
            try Self.askAssistant(try slot("assistant"), try slot("text"), say: say)
        case "click-named":
            guard let app = AX.frontApp() else { throw RunError.failed("no app is in front") }
            let label = try slot("label")
            guard let t = Clicking.find(named: label, in: app) else {
                throw RunError.notFound("nothing called “\(label)” in \(Apps.name(app))'s window; say “show numbers” to click it by number")
            }
            try Self.clickSafely(t, command: command, app: app, runner: runner)
        case "click-position":
            guard let app = AX.frontApp() else { throw RunError.failed("no app is in front") }
            guard let spoken = slots["ordinal"] ?? slots["index"] else { throw RunError.badSlot("say which one") }
            let n = spoken == "last" ? -1 : spoken == "second last" ? -2 : Int(spoken) ?? 1
            guard let t = Clicking.find(ordinal: n, thing: slots["thing"], area: slots["area"], in: app) else {
                throw RunError.notFound("couldn't find a list\(slots["area"].map { " on the \($0)" } ?? "") with that many items in \(Apps.name(app))")
            }
            try Self.clickSafely(t, command: command, app: app, runner: runner)
        case "show-numbers":
            guard let app = AX.frontApp() else { throw RunError.failed("no app is in front") }
            let list = Clicking.numberable(in: app)
            guard !list.isEmpty else { throw RunError.notFound("found nothing to click in \(Apps.name(app))'s window") }
            Clicking.numbered = list
            Clicking.numberedApp = app.processIdentifier
            if NumberOverlay.enabled {
                NumberOverlay.shared.show(list, for: app.processIdentifier)
                say("Showing \(list.count) numbers. Say “click” and a number, or “hide numbers”.")
            } else {
                for (i, t) in list.enumerated() { say("\(i + 1)  \(Clicking.name(t))  (\(t.role.replacingOccurrences(of: "AX", with: "")))") }
            }
        case "scroll-down", "scroll-up", "scroll-top", "scroll-bottom":
            guard let app = AX.frontApp() else { throw RunError.failed("no app is in front") }
            try Scrolling.scroll(op, app: app)
        case "press-key":
            Keys.post(try Keys.parse(try slot("key")))
            say("Pressed \(try slot("key")).")
        case "hide-numbers":
            NumberOverlay.shared.hide()
            Clicking.numbered = []
            say("Numbers hidden.")
        case "click-number":
            guard let app = AX.frontApp() else { throw RunError.failed("no app is in front") }
            let n = Numbers.parse(try slot("n")) ?? 0
            var list = Clicking.numbered
            if list.isEmpty || Clicking.numberedApp != app.processIdentifier {
                // Badges are only on screen while TellMac listens; without them a number would be a guess.
                if NumberOverlay.enabled { throw RunError.failed("no numbers are showing for \(Apps.name(app)); say “show numbers” first") }
                list = Clicking.numberable(in: app)
            }
            guard list.indices.contains(n - 1) else { throw RunError.notFound("there's no number \(n); the numbers go up to \(list.count)") }
            NumberOverlay.shared.hide()
            Clicking.numbered = []
            try Self.clickSafely(list[n - 1], command: command, app: app, runner: runner)
        case "battery":
            let out = try Proc.run("/usr/bin/pmset", ["-g", "batt"]).out
            say(Self.batterySentence(out))
        case "network-info":
            let device = try wifiDevice()
            let network = try Proc.run("/usr/sbin/networksetup", ["-getairportnetwork", device]).out
            let ip = try Proc.run("/usr/sbin/ipconfig", ["getifaddr", device]).out
            let ipText = ip.trimmingCharacters(in: .whitespacesAndNewlines)
            if network.contains("not associated"), !ipText.isEmpty {
                // macOS 15 and later hide the network name from command-line tools (FINDINGS.md F-009).
                say("Connected to Wi-Fi; macOS hides the network's name until TellMac has the Location permission.")
            } else {
                say(network.trimmingCharacters(in: .whitespacesAndNewlines))
            }
            say("IP address: " + (ipText.isEmpty ? "none on \(device)" : ipText))
        case "vpn-connect", "vpn-disconnect":
            let vpns = vpnNames()
            let chosen: String
            if let spoken = slots["name"] {
                // The spoken name only picks from the VPNs set up on this Mac.
                guard let hit = vpns.first(where: { $0.caseInsensitiveCompare(spoken) == .orderedSame }) else {
                    throw RunError.notFound("no VPN called \(spoken); this Mac has: \(vpns.joined(separator: ", "))")
                }
                chosen = hit
            } else {
                guard vpns.count == 1 else {
                    throw RunError.notFound(vpns.isEmpty ? "no VPN is set up on this Mac" : "say which VPN: \(vpns.joined(separator: ", "))")
                }
                chosen = vpns[0]
            }
            let r = try Proc.run("/usr/sbin/scutil", ["--nc", op == "vpn-connect" ? "start" : "stop", chosen])
            guard r.status == 0 else { throw RunError.failed("scutil failed: \(r.err)") }
            say("\(op == "vpn-connect" ? "Connecting" : "Disconnecting") \(chosen).")
        case "keep-awake":
            stopCaffeinate()
            var args = ["-di"]
            if let minutes = slots["n"] { args += ["-t", String((Int(minutes) ?? 0) * 60)] }
            let pid = try Proc.start("/usr/bin/caffeinate", args)
            State.update { $0.caffeinatePID = pid }
            say("Keeping the Mac awake" + (slots["n"].map { " for \($0) minute\($0 == "1" ? "" : "s")." } ?? " until you say stop."))
        case "stop-keep-awake":
            say(stopCaffeinate() ? "The Mac can sleep again." : "TellMac wasn't keeping the Mac awake.")

        // MARK: Editing, TellMac
        case "clear-clipboard":
            NSPasteboard.general.clearContents()
            say("Clipboard cleared.")
        case "help":
            // The pill shows the first line; the terminal lists every command as a plain example sentence
            // (the user, 17 Dec 2026: "the help question should be written a little better").
            var example: [String: String] = [:]
            for sample in Samples.all(runner.catalog) where example[sample.commandID] == nil { example[sample.commandID] = sample.text }
            var lines = ["Try “open Safari”, “turn it up”, “put it on the left”"]
            for group in runner.catalog.groupOrder {
                let examples = runner.catalog.commands.filter { $0.group == group && $0.status != .later }.compactMap { example[$0.id] }
                if !examples.isEmpty { lines.append(Self.groupTitle(group) + ": " + examples.joined(separator: " · ")) }
            }
            say(lines.joined(separator: "\n  "))
        case "are-you-there":
            say("Yes, I'm listening.")
        case "repeat":
            guard let last = State.load().last, let c = runner.catalog.command(last.id) else { throw RunError.notFound("nothing to repeat yet") }
            try runner.run(c, slots: last.slots)  // the same safety level applies again
        case "note":
            say(command.note ?? command.title)
        case "not-built":
            throw RunError.notBuilt(command.note ?? command.title)
        default:
            throw RunError.notFound("unknown built-in \(op)")
        }
    }

    // MARK: Helpers

    /// A command group's name for people: "Sound", "Settings and Shortcuts".
    static func groupTitle(_ group: String) -> String {
        ["found": "Settings and Shortcuts", "tellmac": "TellMac"][group] ?? group.prefix(1).uppercased() + group.dropFirst()
    }

    static func quitAllTargets(exceptFront: Bool) -> [NSRunningApplication] {
        let front = AX.frontApp()?.processIdentifier
        let me = ProcessInfo.processInfo.processIdentifier
        return Apps.regular.filter {
            $0.bundleIdentifier != "com.apple.finder" && $0.processIdentifier != me
                && !(exceptFront && $0.processIdentifier == front)
        }
    }

    static func openURL(_ url: String, _ say: (String) -> Void, in browser: String? = nil) throws {
        let r = try Proc.run("/usr/bin/open", (browser.map { ["-a", $0] } ?? []) + [url])
        guard r.status == 0 else { throw RunError.failed("couldn't open \(url)") }
        say("Opened \(url)" + (browser.map { " in \($0)." } ?? "."))
    }

    static func newest(in folder: URL, where keep: (URL) -> Bool) -> URL? {
        let keys: [URLResourceKey] = [.addedToDirectoryDateKey, .creationDateKey]
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles])) ?? []
        func date(_ u: URL) -> Date {
            let v = try? u.resourceValues(forKeys: Set(keys))
            return v?.addedToDirectoryDate ?? v?.creationDate ?? .distantPast
        }
        return files.filter(keep).max { date($0) < date($1) }
    }

    static func screenshotFolder() -> URL {
        if let custom = CFPreferencesCopyAppValue("location" as CFString, "com.apple.screencapture" as CFString) as? String {
            return URL(fileURLWithPath: (custom as NSString).expandingTildeInPath)
        }
        return FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Desktop")
    }

    static func screenshotName() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return "Screenshot \(f.string(from: Date())).png"
    }

    /// The Wi-Fi device's name (en0 on most Macs, but not all), looked up each time.
    static func wifiDevice() throws -> String {
        let out = try Proc.run("/usr/sbin/networksetup", ["-listallhardwareports"]).out
        let lines = out.split(separator: "\n").map(String.init)
        for (i, line) in lines.enumerated() where line.hasPrefix("Hardware Port: Wi-Fi") || line.hasPrefix("Hardware Port: AirPort") {
            if i + 1 < lines.count, lines[i + 1].hasPrefix("Device: ") { return String(lines[i + 1].dropFirst(8)) }
        }
        throw RunError.notFound("this Mac has no Wi-Fi device")
    }

    static func vpnNames() -> [String] {
        guard let out = try? Proc.run("/usr/sbin/scutil", ["--nc", "list"]).out else { return [] }
        return out.split(separator: "\n").compactMap { line in
            guard let first = line.firstIndex(of: "\""), let last = line.lastIndex(of: "\""), first < last else { return nil }
            return String(line[line.index(after: first)..<last])
        }
    }

    /// Stops the caffeinate TellMac started, and nothing else. Returns whether one was running.
    @discardableResult
    static func stopCaffeinate() -> Bool {
        guard let pid = State.load().caffeinatePID else { return false }
        State.update { $0.caffeinatePID = nil }
        var name = [CChar](repeating: 0, count: 256)
        guard proc_name(pid, &name, UInt32(name.count)) > 0,
              String(decoding: name.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self) == "caffeinate" else { return false }
        return kill(pid, SIGTERM) == 0
    }
}

/// Night Shift through CoreBrightness's CBBlueLightClient, the private class System Settings uses.
/// Checked on macOS 27 (FINDINGS.md F-009); it may change in a later macOS.
@MainActor
enum NightShift {
    static func set(_ on: Bool, say: (String) -> Void) throws {
        guard dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW) != nil,
              let cls = NSClassFromString("CBBlueLightClient") as? NSObject.Type else {
            throw RunError.notFound("Night Shift isn't available on this Mac")
        }
        let client = cls.init()
        let setSel = NSSelectorFromString("setEnabled:"), statusSel = NSSelectorFromString("getBlueLightStatus:")
        guard client.responds(to: setSel), client.responds(to: statusSel) else {
            throw RunError.notFound("this macOS changed how Night Shift is controlled")
        }
        typealias SetFn = @convention(c) (AnyObject, Selector, Bool) -> Bool
        typealias StatusFn = @convention(c) (AnyObject, Selector, UnsafeMutableRawPointer) -> Bool
        let setFn = unsafeBitCast(class_getMethodImplementation(cls, setSel), to: SetFn.self)
        let statusFn = unsafeBitCast(class_getMethodImplementation(cls, statusSel), to: StatusFn.self)
        func enabled() -> Bool? {
            // The status struct starts { BOOL active; BOOL enabled; … }; 64 bytes is more than it needs.
            let buffer = UnsafeMutableRawPointer.allocate(byteCount: 64, alignment: 8)
            defer { buffer.deallocate() }
            memset(buffer, 0, 64)
            return statusFn(client, statusSel, buffer) ? buffer.load(fromByteOffset: 1, as: UInt8.self) != 0 : nil
        }
        if enabled() == on { say("Night Shift: already \(on ? "on" : "off")."); return }
        guard setFn(client, setSel, on) else { throw RunError.failed("Night Shift didn't accept the change") }
        let now = AX.wait(2.0) { enabled() == on ? true : nil }
        if now == nil { throw RunError.failed("Night Shift: asked, but the change could not be read back") }
        say("Night Shift: now \(on ? "on" : "off").")
    }
}

/// Choosing the sound output device through Core Audio.
enum Audio {
    static func setOutput(named spoken: String, say: (String) -> Void) throws {
        let devices = outputDevices()
        guard let device = devices.first(where: { $0.name.caseInsensitiveCompare(spoken) == .orderedSame })
            ?? devices.first(where: { $0.name.lowercased().contains(spoken.lowercased()) }) else {
            throw RunError.notFound("no sound output called \(spoken); there are: \(devices.map(\.name).joined(separator: ", "))")
        }
        var id = device.id
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                                 mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        let status = AudioObjectSetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil,
                                                UInt32(MemoryLayout<AudioDeviceID>.size), &id)
        guard status == noErr else { throw RunError.failed("Core Audio refused (\(status))") }
        say("Sound now plays through \(device.name).")
    }

    static func outputDevices() -> [(id: AudioDeviceID, name: String)] {
        var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDevices,
                                                 mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &ids) == noErr else { return [] }
        return ids.compactMap { id in
            var streams = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams,
                                                     mScope: kAudioDevicePropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
            var streamSize: UInt32 = 0
            guard AudioObjectGetPropertyDataSize(id, &streams, 0, nil, &streamSize) == noErr, streamSize > 0 else { return nil }
            var nameAddress = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertyName,
                                                         mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
            var name: Unmanaged<CFString>?
            var nameSize = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
            guard AudioObjectGetPropertyData(id, &nameAddress, 0, nil, &nameSize, &name) == noErr, let n = name else { return nil }
            return (id, n.takeRetainedValue() as String)
        }
    }

}

extension Builtins {
    /// pmset's battery report as one sentence for the panel:
    /// "Battery 100%, charged, on the power adapter." / "Battery 54%, about 3:21 left, on battery."
    nonisolated static func batterySentence(_ pmset: String) -> String {
        let source = pmset.contains("'AC Power'") ? "on the power adapter" : (pmset.contains("'Battery Power'") ? "on battery" : nil)
        guard let line = pmset.split(separator: "\n").first(where: { $0.contains("%") }) else { return "No battery found." }
        let fields = line.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
        let percent = fields.first.flatMap { f in f.split(separator: "\t").last ?? f.split(separator: " ").last }.map(String.init) ?? "?"
        var parts = ["Battery \(percent)"]
        if fields.count > 1 {
            let state = fields[1]
            switch state {
            case "charged": parts.append("charged")
            case "charging": parts.append("charging")
            case "discharging": break
            case "finishing charge": parts.append("finishing charging")
            case "AC attached": parts.append("not charging")
            default: parts.append(state)
            }
        }
        if fields.count > 2, let remaining = fields[2].split(separator: " ").first, remaining.contains(":"), remaining != "0:00" {
            parts.append(fields[1] == "charging" ? "full in about \(remaining)" : "about \(remaining) left")
        }
        if let source { parts.append(source) }
        return parts.joined(separator: ", ") + "."
    }
}

extension Builtins {
    /// "Ask ChatGPT / Claude / Gemini …" (D-016): the app if it's installed, otherwise the website; then the
    /// question goes into the prompt box and is sent.
    static func askAssistant(_ assistant: String, _ question: String, say: (String) -> Void) throws {
        let targets: [String: (bundle: String?, url: String)] = [
            "ChatGPT": ("com.openai.chat", "https://chatgpt.com/"),
            "Claude": ("com.anthropic.claudefordesktop", "https://claude.ai/new"),
            "Gemini": (nil, "https://gemini.google.com/app"),
        ]
        guard let target = targets[assistant] else { throw RunError.badSlot("no assistant called \(assistant)") }
        var appName: String
        // An app that has to start first can take 20 s or more to show its prompt box (T-015).
        let wasRunning = target.bundle.map { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty } ?? true
        // The only app TellMac will type the question into: the assistant's own, or the browser that opens its page.
        let expected: String?
        if let bundle = target.bundle, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) {
            _ = try Proc.run("/usr/bin/open", [url.path])
            appName = assistant
            expected = bundle
        } else {
            _ = try Proc.run("/usr/bin/open", [target.url])
            appName = "the browser"
            expected = URL(string: target.url).flatMap { NSWorkspace.shared.urlForApplication(toOpen: $0) }
                .flatMap { Bundle(url: $0)?.bundleIdentifier }
        }
        guard let expected else { throw RunError.failed("couldn't tell which app opens \(assistant)") }
        // Wait for the prompt box (an app or page can take a few seconds to be ready).
        let deadline = Date().addingTimeInterval(wasRunning ? 12 : 30)
        var field: AXUIElement?
        var front: NSRunningApplication?
        while Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.4))
            front = AX.frontApp()
            // Never another app's box (an editor's chat box, say): only the one opened for the question.
            guard let f = front, f.bundleIdentifier == expected else { continue }
            if let found = Typing.field(named: "prompt box", in: f) { field = found; break }
        }
        guard let field, let front else { throw RunError.failed("couldn't find \(assistant)'s prompt box in \(appName)") }
        if Typing.isSecure(field) { throw RunError.failed("that's a password field; TellMac never types into those") }
        AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        // Checked again just before typing: the same app in front, and the keyboard focus inside it.
        let nowFront = AX.frontApp()
        guard nowFront?.processIdentifier == front.processIdentifier else {
            throw RunError.failed("\(nowFront?.localizedName ?? "another app") came in front of \(appName) before typing, so nothing was typed")
        }
        var focusPid: pid_t = 0
        guard let focused = Typing.focused(), AXUIElementGetPid(focused, &focusPid) == .success, focusPid == front.processIdentifier else {
            let owner = focusPid == 0 ? "nothing" : NSRunningApplication(processIdentifier: focusPid)?.localizedName ?? "pid \(focusPid)"
            throw RunError.failed("the keyboard focus wasn't in \(appName) (it was in \(owner)), so nothing was typed")
        }
        Keys.type(question)
        RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        Keys.post(try Keys.parse("return"))
        say("Asked \(assistant) in \(front.localizedName ?? appName).")
    }
}

