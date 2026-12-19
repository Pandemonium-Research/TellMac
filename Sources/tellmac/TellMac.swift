// tellmac: list, inspect and run the starter commands (Part 2, DECISIONS.md D-006 and D-007).
// Speech comes in Part 3; for now a command is named by its id.

import AppKit
import TellMacCore
import TellMacListen

@main
@MainActor
struct TellMac {
    static let usage = """
        Usage:
          tellmac list [--group <group>] [--status <status>]   the commands, one per line
          tellmac show <id>                                    one command, with every way to say it
          tellmac run <id> [slot=value ...] [--dry-run] [--in <app>]
          tellmac check                                        check the command list for mistakes
          tellmac discover                                     what this Mac adds: apps, Settings panes, Shortcuts
          tellmac try-confirm [--panel]                        try the confirmation prompt (terminal or panel); runs nothing
          tellmac samples                                      one example sentence per command (for speech tests)
          tellmac match "<text>"                               which command a sentence means, and its slots
          tellmac panel-preview [<folder>]                     pictures of every kind of pill, drawn off screen
          tellmac setup-preview [<folder>]                     pictures of the first-run setup, dark and light, drawn off screen
          tellmac panel-demo                                   every kind of pill, live on screen (45 s; nothing runs)
          tellmac targets <app> ["<click command>"] [--click]  what clicking would find in that app's window (--click: press it)
          tellmac listen [--wake] [--pause <s>] [--caption words|intent] [--dry-run] [--no-panel] [--no-model] [--file <audio>]  hold ⌥Space (or your talk key) and speak; --wake: also "Hey Mac, …"
          tellmac settings [<name> <value>]                    TellMac's settings (caption, wake-word, talk-key)
          tellmac plan "<sentence>" [--run]                    free-form sentence → commands, via Apple's on-device model
          tellmac learned | forget "<sentence>"                sentences learned from the model
          tellmac model "<sentence>" [--run]                           the trained command model (D-013): plan and confidence
          tellmac model-test <file.tsv>                        score it on a test set (tests/planner/)

        run:
          slot=value   fills a {slot}, e.g. tellmac run set-volume n=40
          --dry-run    say what would happen; change nothing
          --in <app>   bring this app to the front first (by name or bundle id), and act only
                       if it is still in front when the command runs

        Confirm-level commands run only after you press Return in this terminal (Esc or 10 s cancels).
        Hands-only commands never run; TellMac opens the place where you do it, or explains.

        Exit codes: 0 done, 1 failed, 2 Accessibility permission missing, 3 not confirmed.
        """

    static func main() {
        var args = Array(CommandLine.arguments.dropFirst())
        guard let verb = args.first else { print(usage); exit(0) }
        args.removeFirst()
        let catalog: Catalog
        do { catalog = try Catalog.bundled() } catch { fail("Can't read the command list: \(error)") }

        switch verb {
        case "-h", "--help", "help": print(usage)
        case "list": list(catalog, args)
        case "show": show(catalog, args)
        case "run": run(catalog, args)
        case "check": check(catalog)
        case "discover": discover()
        case "try-confirm":
            if args.contains("--panel") {
                // The panel's question, for testing; nothing runs either way.
                NSApplication.shared.setActivationPolicy(.accessory)
                NSApplication.shared.finishLaunching()  // a full Mac app, so Accessibility (VoiceOver) can read the panel
                let c = Confirmation.askOnPanel(commandID: "try-confirm", question: "Run the test command?", what: "Nothing will happen either way")
                NotchPanel.shared.show(c == nil ? .nothing(heard: "Run the test command?", why: "Not confirmed") : .done(heard: "Run the test command?", did: "Confirmed (nothing was run)"))
                RunLoop.main.run(until: Date().addingTimeInterval(1.5))
                print((c == nil ? "Result: not confirmed" : "Result: confirmed") + " (by \(NotchPanel.shared.lastAnswer)).")
                exit(c == nil ? 3 : 0)
            }
            let c = Confirmation.askOnTerminal(commandID: "try-confirm", prompt: "TellMac would now run a test command (nothing will happen).")
            print(c == nil ? "Result: not confirmed." : "Result: confirmed.")
            exit(c == nil ? 3 : 0)
        case "listen":
            if #available(macOS 26.0, *) { Listen.main(catalog, args) }
            fail("tellmac listen needs macOS 26 or later (Apple's SpeechAnalyzer).")
        case "plan":
            if #available(macOS 26.0, *) { PlanCommand.main(catalog, args) }
            fail("tellmac plan needs macOS 26 or later.")
        case "plan-test":
            if #available(macOS 26.0, *) { PlanCommand.test(catalog, args.first ?? "tests/planner/cases.tsv") }
            fail("needs macOS 26 or later.")
        case "functions", "candidates", "validate", "match-file":
            if #available(macOS 26.0, *) {
                switch verb {
                case "functions": DevTools.functions(catalog)
                case "match-file": DevTools.matchFile(catalog, args.first ?? "", apps: args.dropFirst().first.map { DevTools.lines($0) } ?? [])
                case "candidates": DevTools.candidates(catalog, args.first ?? "")
                default:
                    let apps = args.dropFirst().first.map { DevTools.lines($0) } ?? []
                    DevTools.validate(catalog, args.first ?? "", apps: apps)
                }
            }
        case "model":
            ModelCommand.main(catalog, args)
        case "model-test":
            ModelCommand.test(catalog, args.first ?? "tests/planner/heldout.tsv")
        case "plan-tokens":
            if #available(macOS 26.4, *) { PlanCommand.tokens(catalog) }
            fail("needs macOS 26 or later.")
        case "learned":
            if #available(macOS 26.0, *) {
                let entries = Learned.all()
                for e in entries { print("\"\(e.phrase)\"  →  \(StepPlans.describe(e.steps))") }
                print("\(entries.count) learned sentence\(entries.count == 1 ? "" : "s")")
            }
        case "forget":
            if #available(macOS 26.0, *) {
                let text = args.joined(separator: " ")
                print(Learned.forget(text) ? "Forgot \"\(text)\"." : "Nothing learned for \"\(text)\".")
            }
        case "samples":
            for sample in Samples.all(catalog) { print("\(sample.commandID)\t\(sample.text)") }
        case "settings":
            var s = Settings.load()
            if args.count >= 2 {
                if let problem = s.set(args[0], args[1]) { fail(problem) }
                do { try s.save() } catch { fail("couldn't save the settings: \(error)") }
                if args[0] == "talk-key" {
                    print("talk-key is now \(s.talkKey.text) (conversation mode: \(s.talkKey.conversationText)). TellMac.app and tellmac listen use it the next time they start.")
                } else {
                    print("\(args[0]) is now \(args[1]).")
                }
            } else {
                for d in s.described { print("\(d.name) = \(d.value)   (\(d.choices): \(d.about))") }
                print("Change one with: tellmac settings <name> <value>")
            }
        case "panel-preview":
            // Pictures of every kind of pill, made off screen (D-017).
            let folder = URL(fileURLWithPath: args.first ?? "panel-preview")
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            NSApplication.shared.setActivationPolicy(.prohibited)
            MainActor.assumeIsolated {
                for notch in [true, false] {
                    var images: [NSImage] = []
                    var named: [String: NSImage] = [:]
                    for (name, png) in NotchPanel.shared.previewImages(notch: notch) {
                        let file = folder.appendingPathComponent((notch ? "" : "no-notch-") + name + ".png")
                        try? png.write(to: file)
                        if let image = NSImage(data: png) { images.append(image); named[name] = image }
                        print(file.path)
                    }
                    // A picture for the top of the README: hearing you live, the result, an answer.
                    let heroParts = ["1b-listening-live-words", "5-done-short", "6-done-answer"].compactMap { named[$0] }
                    if notch, heroParts.count == 3 {
                        let w = heroParts[0].size.width, slices: [CGFloat] = [70, 52, 104]
                        let hero = NSImage(size: NSSize(width: w, height: slices.reduce(0, +)), flipped: false) { _ in
                            var y = slices.reduce(0, +)
                            for (image, h) in zip(heroParts, slices) {
                                y -= h
                                image.draw(in: NSRect(x: 0, y: y, width: w, height: h),
                                           from: NSRect(x: 0, y: image.size.height - h, width: w, height: h), operation: .copy, fraction: 1)
                            }
                            return true
                        }
                        if let tiff = hero.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                            try? png.write(to: folder.appendingPathComponent("hero.png"))
                            print(folder.appendingPathComponent("hero.png").path)
                        }
                    }
                    // All of them on one sheet: the top 120 points of each.
                    guard let first = images.first else { continue }
                    let w = first.size.width, slice: CGFloat = 120
                    let sheet = NSImage(size: NSSize(width: w, height: slice * CGFloat(images.count)), flipped: false) { _ in
                        for (i, image) in images.enumerated() {
                            let y = slice * CGFloat(images.count - 1 - i)
                            image.draw(in: NSRect(x: 0, y: y, width: w, height: slice),
                                       from: NSRect(x: 0, y: image.size.height - slice, width: w, height: slice), operation: .copy, fraction: 1)
                        }
                        return true
                    }
                    if let tiff = sheet.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) {
                        let file = folder.appendingPathComponent(notch ? "all.png" : "no-notch-all.png")
                        try? png.write(to: file)
                        print(file.path)
                    }
                }
            }
        case "setup-preview":
            // Pictures of the first-run setup (D-019), drawn off screen in dark and light.
            let folder = URL(fileURLWithPath: args.first ?? "setup-preview")
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            NSApplication.shared.setActivationPolicy(.prohibited)
            MainActor.assumeIsolated {
                for (name, png) in SetupPreview.images() {
                    let file = folder.appendingPathComponent(name + ".png")
                    try? png.write(to: file)
                    print(file.path)
                }
            }
        case "panel-demo":
            // Every kind of pill, live, with a made-up sound level for the wave (D-017). Nothing runs.
            NSApplication.shared.setActivationPolicy(.accessory)
            NSApplication.shared.finishLaunching()
            MainActor.assumeIsolated {
                let p = NotchPanel.shared
                let t0 = Date()
                Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { _ in
                    let t = Date().timeIntervalSince(t0)
                    MainActor.assumeIsolated { p.setLevel(Float(max(0, sin(t * 2.3)) * 0.8 + 0.1 * sin(t * 9))) }
                }
                let steps: [(Double, @MainActor () -> Void)] = [
                    (0.0, { print("listening"); p.show(.listening) }),
                    (3.0, { print("working"); p.show(.working("open safari")) }),
                    (4.5, { print("done (short)"); p.show(.done(heard: "Open Safari", did: "Opened Safari.", icon: NotchPanel.symbol(commandID: "open-app", group: "apps"))) }),
                    (7.0, { print("conversation mode"); p.onStop = { print("Stop clicked") }; p.setConversation("Say “that's all” or click Stop") }),
                    (10.5, { print("an answer"); p.show(.done(heard: "What's the battery percentage?", did: "Battery 100%, charged, on the power adapter.", icon: "battery.100percent")) }),
                    (16.0, { print("conversation off"); p.setConversation(nil) }),
                    (17.0, { print("nothing heard"); p.show(.nothing(heard: "", why: "Nothing was heard")) }),
                    (19.5, { print("no command for what was heard"); p.show(.nothing(heard: "Open the pod bay doors", why: "No command matches, so nothing was done")) }),
                    (24.0, { print("an error"); p.show(.error("type-text: the cursor isn't in a text field; click into one, or say “type … in the search bar”")) }),
                    (30.5, {
                        print("a question: click Run or Cancel, or press ⌥Return / ⌥Esc (nothing runs either way)")
                        let c = Confirmation.askOnPanel(commandID: "panel-demo", question: "Run the demo command?", what: "Nothing will happen either way")
                        print(c == nil ? "  not confirmed (\(p.lastAnswer))" : "  confirmed (\(p.lastAnswer))")
                        p.show(.done(heard: "", did: c == nil ? "Not run" : "Confirmed"))
                    }),
                ]
                let start = Date()
                for (at, step) in steps {
                    DispatchQueue.main.asyncAfter(deadline: .now() + at) { MainActor.assumeIsolated { step() } }
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 45) {
                    print(String(format: "done (%.0f s)", Date().timeIntervalSince(start)))
                    exit(0)
                }
            }
            RunLoop.main.run()
        case "targets":
            if #available(macOS 26.0, *) { DevTools.targets(catalog, args) }
        case "match":
            let text = args.joined(separator: " ")
            let matcher = Matcher(catalog: catalog)
            let values = SlotValues.onThisMac(catalog: catalog)
            let start = Date()
            let found = matcher.match(text, values: values)
            let ms = Date().timeIntervalSince(start) * 1000
            guard let found else { print(String(format: "No command matches \"%@\" (%.0f ms).", text, ms)); exit(1) }
            let slots = found.slots.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
            print(String(format: "%@ %@  (phrase \"%@\", %.0f ms)", found.command.id, slots, found.phrase, ms))
        default: fail("Unknown command: \(verb)\n\n\(usage)")
        }
    }

    static func list(_ catalog: Catalog, _ args: [String]) {
        var group: String?, status: String?
        var i = 0
        while i < args.count {
            switch args[i] {
            case "--group" where i + 1 < args.count: group = args[i + 1]; i += 1
            case "--status" where i + 1 < args.count: status = args[i + 1]; i += 1
            default: fail("Unknown option for list: \(args[i])")
            }
            i += 1
        }
        let commands = catalog.commands.filter {
            (group == nil || $0.group == group) && (status == nil || $0.status.rawValue == status)
        }
        let width = commands.map(\.id.count).max() ?? 10
        for c in commands {
            let id = c.id.padding(toLength: width + 2, withPad: " ", startingAt: 0)
            let safety = c.safety.rawValue.padding(toLength: 12, withPad: " ", startingAt: 0)
            let status = c.status.rawValue.padding(toLength: 18, withPad: " ", startingAt: 0)
            print("\(id)\(safety)\(status)\(c.say.first ?? "")")
        }
        print("\n\(commands.count) commands")
    }

    static func show(_ catalog: Catalog, _ args: [String]) {
        guard let id = args.first, let c = catalog.command(id) else { fail("Usage: tellmac show <id>. See tellmac list.") }
        print("\(c.id): \(c.title)")
        print("  group:   \(c.group)")
        print("  safety:  \(c.safety.rawValue)")
        print("  status:  \(c.status.rawValue)")
        print("  sources: \(c.sources.joined(separator: " "))")
        if !c.slots.isEmpty { print("  slots:   \(c.slots.map { "{\($0)}" }.joined(separator: " "))") }
        if let note = c.note { print("  note:    \(note)") }
        let runner = Runner(catalog: catalog, dryRun: true, say: { _ in }, confirm: { _, _ in nil })
        let example = Dictionary(uniqueKeysWithValues: c.slots.map { ($0, "{\($0)}") })
        if let plan = try? runner.describe(c, slots: example) { print("  does:    \(plan)") }
        if let line = c.confirm { print("  asks:    \(c.title)? It will \(line)") }
        print("  say:")
        for phrase in c.say {
            for variant in (try? Phrase.expand(phrase)) ?? [phrase] { print("    \(variant)") }
        }
    }

    static func run(_ catalog: Catalog, _ args: [String]) {
        guard let id = args.first, !id.hasPrefix("-") else { fail("Usage: tellmac run <id> [slot=value ...] [--dry-run] [--in <app>]") }
        guard let command = catalog.command(id) else { fail("No command \(id). See tellmac list.") }
        var slots: [String: String] = [:]
        var dryRun = false
        var inApp: String?
        var i = 1
        while i < args.count {
            let a = args[i]
            if a == "--dry-run" {
                dryRun = true
            } else if a == "--in", i + 1 < args.count {
                inApp = args[i + 1]; i += 1
            } else if let eq = a.firstIndex(of: "="), eq != a.startIndex {
                slots[String(a[..<eq])] = String(a[a.index(after: eq)...])
            } else {
                fail("Not understood: \(a). Slots are given as name=value.")
            }
            i += 1
        }

        var frontPID: pid_t?
        if let inApp, !dryRun {
            guard AX.isTrusted(prompt: true) else { fail("--in needs the Accessibility permission.", code: 2) }
            guard let app = NSWorkspace.shared.runningApplications.first(where: {
                $0.activationPolicy == .regular && ($0.bundleIdentifier == inApp || $0.localizedName?.caseInsensitiveCompare(inApp) == .orderedSame)
            }) else { fail("\(inApp) isn't running.") }
            do { try Apps.activate(app) } catch { fail("\(inApp) didn't come to the front.") }
            frontPID = app.processIdentifier
        }

        let runner = Runner(catalog: catalog, dryRun: dryRun, say: { print($0) }, confirm: { command, plan in
            Confirmation.askOnTerminal(commandID: command.id, prompt: "TellMac is about to: \(command.title). It will \(plan).")
        })
        runner.expectFront = frontPID
        let start = Date()
        do {
            try runner.run(command, slots: slots)
            if !dryRun { print(String(format: "Done in %.0f ms.", Date().timeIntervalSince(start) * 1000)) }
        } catch RunError.notConfirmed(let id) {
            fail("Not confirmed, so \(id) did nothing.", code: 3)
        } catch RunError.needsAccessibility {
            fail("\(RunError.needsAccessibility)", code: 2)
        } catch {
            fail("\(id): \(error)")
        }
    }

    static func check(_ catalog: Catalog) {
        let problems = catalog.problems()
        let variants = catalog.commands.reduce(0) { sum, c in sum + c.say.reduce(0) { $0 + ((try? Phrase.expand($1).count) ?? 0) } }
        print("\(catalog.commands.count) commands in \(catalog.groupOrder.count) groups, \(variants) ways to say them")
        for s in Safety.allCases { print("  \(s.rawValue): \(catalog.commands.filter { $0.safety == s }.count)") }
        for s in Status.allCases { print("  \(s.rawValue): \(catalog.commands.filter { $0.status == s }.count)") }
        for k in Action.Kind.allCases { print("  kind \(k.rawValue): \(catalog.commands.filter { $0.run.kind == k }.count)") }
        if problems.isEmpty {
            print("No problems found.")
        } else {
            problems.forEach { print("problem: \($0)") }
            exit(1)
        }
    }

    static func discover() {
        let apps = Discovery.apps(), panes = Discovery.settingsPanes(), shortcuts = Discovery.shortcuts()
        print("Apps (\(apps.count)): " + apps.map(\.name).joined(separator: ", "))
        print("\nSettings panes (\(panes.count)): " + panes.map(\.name).joined(separator: ", "))
        print("\nShortcuts (\(shortcuts.count)): " + shortcuts.joined(separator: ", "))
    }

    static func fail(_ message: String, code: Int32 = 1) -> Never {
        FileHandle.standardError.write(Data((message + "\n").utf8))
        exit(code)
    }
}
