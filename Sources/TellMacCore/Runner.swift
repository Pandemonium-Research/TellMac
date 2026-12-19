// Runs one command from the catalog, with its safety level enforced (DECISIONS.md D-007).

import AppKit
import ApplicationServices

public enum RunError: Error, CustomStringConvertible {
    case notConfirmed(String)
    case badSlot(String)
    case notFound(String)
    case failed(String)
    case notBuilt(String)
    case needsAccessibility

    public var description: String {
        switch self {
        case .notConfirmed(let id): return "\(id) was not confirmed, so nothing was done"
        case .badSlot(let m), .notFound(let m), .failed(let m): return m
        case .notBuilt(let m): return "not built yet: \(m)"
        case .needsAccessibility:
            return "needs the Accessibility permission (System Settings > Privacy & Security > Accessibility)"
        }
    }
}

@MainActor
public final class Runner {
    public let catalog: Catalog
    /// Describe only; change nothing.
    public var dryRun: Bool
    /// Where messages for the user go.
    public var say: (String) -> Void
    /// Asked before every confirm-level command. Only a real key press or click can produce a
    /// `Confirmation` (see Safety.swift); returning nil cancels.
    public var confirm: (Command, String) -> Confirmation?
    /// When set, commands that act on the app in front run only if this app (by process id)
    /// is still in front at that moment; otherwise nothing is done.
    public var expectFront: pid_t?

    public init(catalog: Catalog, dryRun: Bool = false,
                say: @escaping (String) -> Void = { print($0) },
                confirm: @escaping (Command, String) -> Confirmation?) {
        self.catalog = catalog
        self.dryRun = dryRun
        self.say = say
        self.confirm = confirm
    }

    /// Runs a command. Confirm-level commands run only with a confirmation for this command;
    /// hands-only commands only ever run their safe fallback (open a place, or explain).
    public func run(_ command: Command, slots rawSlots: [String: String]) throws {
        var slots = try checkSlots(command, rawSlots)
        // Sites and searches open in the browser you're using, if one is in front and none was named (T-023).
        if Matcher.browserCommands.contains(command.id), slots["browser"] == nil, let front = AX.frontApp()?.localizedName,
           Matcher.browsers.contains(front) {
            slots["browser"] = front
        }
        let plan = try describe(command, slots: slots)
        if dryRun {
            say("[dry run] \(command.id) (\(command.safety.rawValue)): \(plan)")
            return
        }
        switch command.safety {
        case .run:
            break
        case .confirm:
            // The question says what will happen in plain words, not how (T-047).
            guard let ok = confirm(command, command.confirm ?? plan), ok.commandID == command.id else {
                throw RunError.notConfirmed(command.id)
            }
        case .handsOnly:
            say("\(command.title) is hands-only: TellMac won't do it for you.")
        }
        if needsAccessibility(command.run), !AX.isTrusted(prompt: true) { throw RunError.needsAccessibility }
        if let pid = expectFront, actsOnFrontApp(command.run), AX.frontApp()?.processIdentifier != pid {
            throw RunError.failed("the app in front changed before \(command.id) ran, so nothing was done")
        }
        try execute(command, slots: slots)
        if command.id != "repeat" { State.update { $0.last = State.LastCommand(id: command.id, slots: slots) } }
    }

    /// Commands whose effect lands on whichever app is in front.
    func actsOnFrontApp(_ action: Action) -> Bool {
        switch action.kind {
        case .keys: return action.frontApp == nil
        case .menu: return action.app == nil
        case .window: return true
        case .builtin: return ["quit-front", "hide-front", "restart-front", "next-app", "previous-app",
                               "type-text", "type-in-field", "click-named", "click-position", "show-numbers", "click-number",
                               "press-key", "scroll-down", "scroll-up", "scroll-top", "scroll-bottom"].contains(action.op ?? "")
        default: return false
        }
    }

    func needsAccessibility(_ action: Action) -> Bool {
        switch action.kind {
        case .keys, .media, .menu, .menuExtra, .controlCenter, .window: return true
        case .builtin: return Builtins.needsAccessibility.contains(action.op ?? "")
        case .open, .exec, .osa: return false
        }
    }

    // MARK: Slots

    /// Trims values, checks number ranges, and refuses values that could act as program options.
    func checkSlots(_ command: Command, _ raw: [String: String]) throws -> [String: String] {
        var out: [String: String] = [:]
        for (name, value) in raw {
            // "browser" is added by the matcher for "… in Safari" on website and search commands.
            let allowed = command.slots.contains(name) || (name == "browser" && Matcher.browserCommands.contains(command.id))
            guard allowed else { throw RunError.badSlot("\(command.id) has no {\(name)}") }
            let v = value.trimmingCharacters(in: .whitespacesAndNewlines)
            if v.isEmpty { continue }
            if let range = command.ranges?[name] {
                guard let n = Numbers.parse(v), n >= range[0], n <= range[1] else {
                    throw RunError.badSlot("{\(name)} must be a number from \(range[0]) to \(range[1]), not \"\(v)\"")
                }
                out[name] = String(n)
            } else {
                out[name] = v
            }
        }
        // A spoken value must never be taken as an option ("-rf", "--help") by the program it is passed to.
        if [.exec, .osa, .open].contains(command.run.kind) {
            for (name, v) in out where v.hasPrefix("-") {
                throw RunError.badSlot("{\(name)} can't start with \"-\"")
            }
        }
        return out
    }

    func fill(_ template: String?, _ slots: [String: String], url: Bool = false) throws -> String? {
        guard let template else { return nil }
        var values = slots
        if url {
            var allowed = CharacterSet.urlQueryAllowed
            allowed.remove(charactersIn: "&+=?#/")
            values = slots.mapValues { $0.addingPercentEncoding(withAllowedCharacters: allowed) ?? $0 }
        }
        do { return try Slots.fill(template, values) } catch { throw RunError.badSlot("\(error)") }
    }

    // MARK: Describe

    /// One line saying what running the command would do. Shown for dry runs and before confirming.
    public func describe(_ command: Command, slots: [String: String]) throws -> String {
        let a = command.run
        switch a.kind {
        case .open:
            if let u = try fill(a.url, slots, url: true) { return "open \(u)" + (slots["browser"].map { " in \($0)" } ?? "") }
            if let p = try fill(a.path, slots) { return "open \(p)" }
            let extra = (a.args ?? []).isEmpty ? "" : " with \((a.args ?? []).joined(separator: " "))"
            if let b = a.bundle { return "open the app \(b)\(extra)" }
            return "open the app \(try fill(a.app, slots) ?? "?")\(extra)"
        case .exec:
            let args = try (a.args ?? []).map { try fill($0, slots) ?? "" }
            return "run \(([a.program ?? "?"] + args).joined(separator: " "))"
        case .osa:
            let args = try (a.args ?? []).map { try fill($0, slots) ?? "" }
            let script = (a.script ?? "").replacingOccurrences(of: "\n", with: "; ")
            return "AppleScript: \(script)" + (args.isEmpty ? "" : " (with \(args.joined(separator: ", ")))")
        case .keys:
            let keys = try (a.keys ?? []).map { Keys.symbol(try fill($0, slots) ?? "") }.joined(separator: " then ")
            var s = (a.frontApp.map { "bring \($0) to the front, then " } ?? "") + "press \(keys)"
            if let t = try fill(a.text, slots) { s += ", then type \"\(t)\"" }
            return s
        case .media:
            return "press the \(a.key ?? "?") key"
        case .menu:
            let item = a.identifier.map { "the menu item \($0)" } ?? "the menu item \((a.menu ?? []).joined(separator: " > "))"
            return "press \(item) in \(a.app ?? "the app in front")"
        case .menuExtra:
            return "press the menu-bar item \(a.identifier ?? "?")"
        case .controlCenter:
            return "switch Control Center's \(a.identifier ?? "?") \(a.to ?? "?")"
        case .window:
            return "\(a.op ?? "?") the front window"
        case .builtin:
            return try Builtins.describe(a.op ?? "", command: command, slots: slots, runner: self)
        }
    }

    // MARK: Execute

    func execute(_ command: Command, slots: [String: String]) throws {
        let a = command.run
        switch a.kind {
        case .open:
            var args: [String]
            if let u = try fill(a.url, slots, url: true) {
                args = slots["browser"].map { ["-a", $0, u] } ?? [u]
            } else if let p = try fill(a.path, slots) {
                args = [(p as NSString).expandingTildeInPath]
            } else if let b = a.bundle {
                args = ["-b", b]
            } else {
                args = ["-a", try fill(a.app, slots) ?? ""]
            }
            if let extra = a.args, !extra.isEmpty { args += ["--args"] + (try extra.map { try fill($0, slots) ?? "" }) }
            let r = try Proc.run("/usr/bin/open", args)
            guard r.status == 0 else { throw RunError.failed("couldn't open it: \(r.err.trimmingCharacters(in: .whitespacesAndNewlines))") }
            say("Opened \(args.first == "-a" || args.first == "-b" ? args[1] : args.last ?? "").")

        case .exec:
            let args = try (a.args ?? []).map { try fill($0, slots) ?? "" }
            let r = try Proc.run(a.program ?? "", args)
            let out = r.out.trimmingCharacters(in: .whitespacesAndNewlines)
            if !out.isEmpty { say(out) }
            guard r.status == 0 else { throw RunError.failed("\(a.program ?? "") failed: \(r.err.trimmingCharacters(in: .whitespacesAndNewlines))") }

        case .osa:
            let args = try (a.args ?? []).map { try fill($0, slots) ?? "" }
            let r = try Proc.run("/usr/bin/osascript", ["-e", a.script ?? ""] + args)
            let out = r.out.trimmingCharacters(in: .whitespacesAndNewlines)
            if !out.isEmpty { say(out) }
            guard r.status == 0 else {
                let err = r.err.trimmingCharacters(in: .whitespacesAndNewlines)
                if err.contains("-1743") {
                    throw RunError.failed("macOS hasn't allowed this app to control System Events (System Settings > Privacy & Security > Automation)")
                }
                throw RunError.failed("AppleScript failed: \(err)")
            }

        case .keys:
            if let bundle = a.frontApp { try Apps.bringToFront(bundle: bundle) }
            for (i, k) in (a.keys ?? []).enumerated() {
                if i > 0 { AX.pause(0.08) }
                let text = try fill(k, slots) ?? ""
                do { Keys.post(try Keys.parse(text)) } catch { throw RunError.badSlot("\(error)") }
            }
            if let t = try fill(a.text, slots) {
                AX.pause(0.8)  // let a search field appear and fill in first
                Keys.type(t)
            }

        case .media:
            do { try Keys.postMedia(a.key ?? "") } catch { throw RunError.failed("\(error)") }

        case .menu:
            let app: NSRunningApplication
            if let bundle = a.app {
                guard let running = AX.running(bundle: bundle) else { throw RunError.notFound("\(bundle) isn't running") }
                app = running
            } else {
                guard let front = AX.frontApp() else { throw RunError.notFound("no app is in front") }
                app = front
            }
            do {
                let title = try AX.pressMenuItem(in: app, identifier: a.identifier, path: a.menu)
                say("Pressed \(title) in \(app.localizedName ?? "the app").")
            } catch { throw RunError.failed("\(error)") }

        case .menuExtra:
            guard let item = AX.menuExtra(a.identifier ?? "") else { throw RunError.notFound("no menu-bar item \(a.identifier ?? "")") }
            let e = AX.press(item)
            guard e == .success else { throw RunError.failed("pressing it failed (AXError \(e.rawValue))") }

        case .controlCenter:
            try ControlCenter.set(a.identifier ?? "", to: a.to ?? "toggle", state: a.state ?? "checkbox", title: command.title, say: say)

        case .window:
            try WindowOps.run(a.op ?? "", say: say)

        case .builtin:
            try Builtins.run(a.op ?? "", command: command, slots: slots, runner: self)
        }
    }
}

/// Switching Control Center controls on and off, with the result read back.
@MainActor
enum ControlCenter {
    static func set(_ idPart: String, to target: String, state: String, title: String, say: (String) -> Void) throws {
        guard let control = AX.openControlCenter(findingControl: idPart) else {
            AX.closeControlCenter()
            throw RunError.notFound("Control Center has no control \(idPart) on this Mac")
        }
        func current() -> Bool? {
            if state == "dark-mode" { return Appearance.isDark }
            guard let c = AX.controlCenterControl(idPart) ?? Optional(control) else { return nil }
            return (AX.value(c, kAXValueAttribute) as? NSNumber).map { $0.intValue != 0 }
        }
        let before = current()
        let want: Bool? = target == "on" ? true : target == "off" ? false : before.map { !$0 }
        if let before, before == want {
            AX.closeControlCenter()
            say("\(title): already \(before ? "on" : "off").")
            return
        }
        let e = AX.press(control)
        guard e == .success else {
            AX.closeControlCenter()
            throw RunError.failed("pressing \(idPart) failed (AXError \(e.rawValue))")
        }
        // Read the result back; some switches take a moment, and some close Control Center.
        let after = AX.wait(3.0) { () -> Bool? in
            guard let now = current(), now != before else { return nil }
            return now
        }
        AX.closeControlCenter()
        if let after {
            say("\(title): now \(after ? "on" : "off").")
        } else {
            throw RunError.failed("\(title): pressed, but the change could not be read back")
        }
    }
}

enum Appearance {
    static var isDark: Bool {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        let style = CFPreferencesCopyAppValue("AppleInterfaceStyle" as CFString, kCFPreferencesAnyApplication) as? String
        return style == "Dark"
    }
}

/// Spoken numbers: "7", "seven", "twenty five".
public enum Numbers {
    static let words: [String: Int] = [
        "zero": 0, "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8,
        "nine": 9, "ten": 10, "eleven": 11, "twelve": 12, "thirteen": 13, "fourteen": 14, "fifteen": 15,
        "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19, "twenty": 20, "thirty": 30,
        "forty": 40, "fifty": 50, "sixty": 60, "seventy": 70, "eighty": 80, "ninety": 90, "hundred": 100,
        "a hundred": 100, "one hundred": 100,
    ]

    public static func parse(_ text: String) -> Int? {
        let t = text.lowercased().trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "%", with: "").replacingOccurrences(of: "-", with: " ")
        if let n = Int(t) { return n }
        if let n = words[t] { return n }
        let parts = t.split(separator: " ").map(String.init)
        if parts.count == 2, let tens = words[parts[0]], tens >= 20, tens % 10 == 0, let ones = words[parts[1]], ones < 10 {
            return tens + ones
        }
        return nil
    }
}

/// Running a program directly, never through a shell.
enum Proc {
    struct Result { let status: Int32; let out: String; let err: String }

    /// Collects a pipe's output on a background queue, so a full pipe can't stall the program.
    final class Collector: @unchecked Sendable {
        private var data = Data()
        private let lock = NSLock()
        func add(_ chunk: Data) { lock.lock(); data.append(chunk); lock.unlock() }
        var text: String { lock.lock(); defer { lock.unlock() }; return String(decoding: data, as: UTF8.self) }
    }

    static func run(_ program: String, _ args: [String], timeout: TimeInterval = 20) throws -> Result {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: program)
        p.arguments = args
        let out = Pipe(), err = Pipe()
        let outText = Collector(), errText = Collector()
        out.fileHandleForReading.readabilityHandler = { outText.add($0.availableData) }
        err.fileHandleForReading.readabilityHandler = { errText.add($0.availableData) }
        p.standardOutput = out
        p.standardError = err
        let done = DispatchSemaphore(value: 0)
        p.terminationHandler = { _ in done.signal() }
        do { try p.run() } catch { throw RunError.failed("couldn't start \(program): \(error.localizedDescription)") }
        if done.wait(timeout: .now() + timeout) == .timedOut {
            p.terminate()
            throw RunError.failed("\(program) took longer than \(Int(timeout)) s, so TellMac stopped it")
        }
        out.fileHandleForReading.readabilityHandler = nil
        err.fileHandleForReading.readabilityHandler = nil
        outText.add(out.fileHandleForReading.readDataToEndOfFile())
        errText.add(err.fileHandleForReading.readDataToEndOfFile())
        return Result(status: p.terminationStatus, out: outText.text, err: errText.text)
    }

    /// Starts a program that keeps running after TellMac exits (caffeinate). Returns its process id.
    static func start(_ program: String, _ args: [String]) throws -> pid_t {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: program)
        p.arguments = args
        p.standardOutput = FileHandle.nullDevice
        p.standardError = FileHandle.nullDevice
        do { try p.run() } catch { throw RunError.failed("couldn't start \(program): \(error.localizedDescription)") }
        return p.processIdentifier
    }
}

/// What TellMac remembers between runs: the last command, and things it started.
/// Kept in ~/Library/Application Support/TellMac/state.json.
struct State: Codable {
    struct LastCommand: Codable { var id: String; var slots: [String: String] }
    var last: LastCommand?
    var caffeinatePID: Int32?
    var micVolume: Int?

    static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/TellMac/state.json")
    }

    static func load() -> State {
        guard let data = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(State.self, from: data) else { return State() }
        return s
    }

    static func update(_ change: (inout State) -> Void) {
        var s = load()
        change(&s)
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(s).write(to: url, options: .atomic)
    }
}
