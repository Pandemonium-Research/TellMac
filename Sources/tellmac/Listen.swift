// tellmac listen: hold ⌥Space, speak a command, let go (DECISIONS.md D-009). What it hears and does also
// shows on TellMac's panel at the top of the screen, where confirm-level commands are confirmed (D-014).
// The key is a Carbon global hotkey, which reports both press and release and needs no extra permission.

import AppKit
import Carbon.HIToolbox
import TellMacCore

@available(macOS 26.0, *)
@MainActor
final class ListenSession {
    static var current: ListenSession?

    let catalog: Catalog
    let matcher: Matcher
    let values: SlotValues
    let listener = Listener()
    let runner: Runner
    var hotKey: EventHotKeyRef?
    var held = false
    var busy = false
    /// Key events queued while a confirmation was waiting are ignored.
    var ignoreBefore: EventTime = 0

    struct Entry { let heard: String; let commandID: String?; let toStartMs: Double; let transcribeMs: Double }
    var entries: [Entry] = []
    let logURL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches/TellMac/listen-log.tsv")

    let usePanel: Bool
    /// What the command said last, for the panel.
    var lastSaid = ""

    init(catalog: Catalog, dryRun: Bool, usePanel: Bool) {
        self.catalog = catalog
        self.usePanel = usePanel
        matcher = Matcher(catalog: catalog)
        values = SlotValues.onThisMac(catalog: catalog)
        runner = Runner(catalog: catalog, dryRun: dryRun, say: { text in
            print("  " + text)
            MainActor.assumeIsolated { ListenSession.current?.lastSaid = text }
        }, confirm: { command, plan in
            if usePanel {
                return MainActor.assumeIsolated {
                    Confirmation.askOnPanel(commandID: command.id, question: "\(command.title)?", what: "It will \(plan)")
                }
            }
            return Confirmation.askOnTerminal(commandID: command.id, prompt: "  TellMac is about to: \(command.title). It will \(plan).")
        })
    }

    func panel(_ state: PanelState) {
        if usePanel { NotchPanel.shared.show(state) }
    }

    static func now() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e6 }

    // MARK: Hotkey

    func registerHotKey() throws {
        var types = [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
                     EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))]
        let handler: EventHandlerUPP = { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            // Only the talk key; the panel's ⌥Return / ⌥Esc have their own handler.
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            guard id.signature == OSType(0x544D_4143) else { return OSStatus(eventNotHandledErr) }
            let kind = GetEventKind(event)
            let time = GetEventTime(event)
            MainActor.assumeIsolated {
                guard let session = ListenSession.current, time >= session.ignoreBefore else { return }
                if kind == UInt32(kEventHotKeyPressed) { session.pressed() } else { session.released() }
            }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), handler, 2, &types, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x544D_4143), id: 1)  // "TMAC"
        let status = RegisterEventHotKey(UInt32(kVK_Space), UInt32(optionKey), id, GetApplicationEventTarget(), 0, &hotKey)
        guard status == noErr else { throw RunError.failed("couldn't register ⌥Space (\(status)); another app may be using it") }
    }

    var pressedAt = 0.0

    func pressed() {
        guard !busy, !held else { return }
        do {
            try listener.begin()
            held = true
            pressedAt = Self.now()
            print("● Listening… (let go of ⌥Space when done)")
            panel(.listening)
        } catch {
            print("  Couldn't start listening: \(error)")
        }
    }

    func released() {
        guard held else { return }
        held = false
        busy = true
        let releasedAt = Self.now()
        let heldSeconds = (releasedAt - pressedAt) / 1000
        panel(.working(""))
        Task { @MainActor in
            let heard = (try? await self.listener.end())?.0 ?? Heard(candidates: [])
            guard heldSeconds >= 0.15 else {
                print("  Too short (\(String(format: "%.1f", heldSeconds)) s); hold ⌥Space while you speak.")
                self.panel(.nothing(heard: "", why: "Too short: hold ⌥Space while you speak"))
                self.finish()
                return
            }
            self.handle(heard, releasedAt: releasedAt)
        }
    }

    func finish() {
        busy = false
        ignoreBefore = GetCurrentEventTime()
    }

    // MARK: Commands

    /// Matches what was heard and runs it: the recognizer's best guess first, then its alternatives.
    @discardableResult
    func handle(_ heard: Heard, releasedAt: Double) -> Bool {
        defer { finish() }
        let transcribed = Self.now()
        guard !heard.best.isEmpty else {
            print("  Heard nothing.")
            panel(.nothing(heard: "", why: "Nothing was heard"))
            record("", nil, releasedAt, transcribed)
            return true
        }
        var found: (Match, String)?
        for candidate in heard.candidates {
            if let m = matcher.match(candidate, values: values) { found = (m, candidate); break }
        }
        guard let (match, used) = found else {
            print("  Heard \"\(heard.best)\": no command matches, so nothing was done.")
            panel(.nothing(heard: heard.best, why: "No command matches, so nothing was done"))
            record(heard.best, nil, releasedAt, transcribed)
            return true
        }
        if used != heard.best { print("  Heard \"\(heard.best)\", understood as \"\(used)\"") }
        let heardText = used
        let slots = match.slots.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
        print("  Heard \"\(heardText)\" → \(match.command.id)\(slots.isEmpty ? "" : " (\(slots))")")
        record(heardText, match.command.id, releasedAt, transcribed)
        switch match.command.id {
        case "stop-listening":
            summary()
            panel(.done(heard: heardText, did: "Stopped listening"))
            RunLoop.current.run(until: Date().addingTimeInterval(1.2))
            exit(0)
        case "start-listening":
            print("  Already listening: hold ⌥Space and speak.")
            return true
        case "cancel":
            print("  Nothing to cancel.")
            return true
        default:
            break
        }
        panel(.working(heardText))
        lastSaid = ""
        do {
            try runner.run(match.command, slots: match.slots)
            panel(.done(heard: heardText, did: lastSaid.isEmpty ? match.command.title : lastSaid.components(separatedBy: "\n")[0]))
        } catch RunError.notConfirmed(_) {
            print("  Not confirmed, so nothing was done.")
            panel(.nothing(heard: heardText, why: "Not confirmed, so nothing was done"))
        } catch {
            print("  \(match.command.id): \(error)")
            panel(.error("\(match.command.title): \(error)"))
        }
        return true
    }

    func record(_ heard: String, _ id: String?, _ releasedAt: Double, _ transcribed: Double) {
        let toStart = Self.now() - releasedAt
        entries.append(Entry(heard: heard, commandID: id, toStartMs: toStart, transcribeMs: transcribed - releasedAt))
        print(String(format: "  (%.0f ms from letting go: %.0f ms to text)", toStart, transcribed - releasedAt))
        let line = [ISO8601DateFormatter().string(from: Date()), id ?? "-", String(format: "%.0f", transcribed - releasedAt),
                    String(format: "%.0f", toStart), heard.replacingOccurrences(of: "\t", with: " ")].joined(separator: "\t") + "\n"
        if let handle = try? FileHandle(forWritingTo: logURL) {
            handle.seekToEndOfFile(); handle.write(Data(line.utf8)); try? handle.close()
        } else {
            try? FileManager.default.createDirectory(at: logURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? ("time\tcommand\ttext_ms\tto_start_ms\theard\n" + line).write(to: logURL, atomically: true, encoding: .utf8)
        }
    }

    func summary() {
        let matched = entries.filter { $0.commandID != nil }
        let times = entries.map(\.toStartMs).sorted()
        let median = times.isEmpty ? 0 : times[times.count / 2]
        print(String(format: "\n%d heard, %d matched a command, %d didn't. Median from letting go to the command starting: %.0f ms.",
                     entries.count, matched.count, entries.count - matched.count, median))
    }
}

@available(macOS 26.0, *)
@MainActor
enum Listen {
    static func main(_ catalog: Catalog, _ args: [String]) -> Never {
        setvbuf(stdout, nil, _IOLBF, 0)  // one line at a time, also when the output goes to a file
        var dryRun = false
        var usePanel = true
        var file: String?
        var i = 0
        while i < args.count {
            switch args[i] {
            case "--dry-run": dryRun = true
            case "--no-panel": usePanel = false
            case "--file" where i + 1 < args.count: file = args[i + 1]; i += 1
            default: TellMac.fail("Unknown option for listen: \(args[i])")
            }
            i += 1
        }
        guard AX.isTrusted(prompt: true) else { TellMac.fail("Needs the Accessibility permission.", code: 2) }
        let session = ListenSession(catalog: catalog, dryRun: dryRun, usePanel: usePanel && file == nil)
        ListenSession.current = session

        // Test path: one recording through the same transcription and command code, then exit.
        if let file {
            Task { @MainActor in
                do {
                    try await session.listener.prepare(microphone: false)
                    let audio = try Listener.read(URL(fileURLWithPath: file))
                    let start = ListenSession.now()
                    let heard = try await session.listener.transcribe(audio)
                    session.handle(heard, releasedAt: start)
                    exit(0)
                } catch { TellMac.fail("listen --file: \(error)") }
            }
            RunLoop.main.run()
            exit(0)
        }

        signal(SIGINT, SIG_IGN)
        let interrupt = DispatchSource.makeSignalSource(signal: SIGINT, queue: .main)
        interrupt.setEventHandler { MainActor.assumeIsolated { session.summary() }; exit(0) }
        interrupt.resume()

        NSApplication.shared.setActivationPolicy(.accessory)
        Task { @MainActor in
            do {
                print("Getting the microphone and Apple's speech model ready…")
                try await session.listener.prepare()
                try session.listener.startMicrophone()
                try session.registerHotKey()
                print("""
                    Ready\(dryRun ? " (dry run: commands are described, not run)" : ""). Hold ⌥Space, say a command, let go.
                    Commands act on the app in front. Say "stop listening" or press Ctrl-C to quit.
                    The microphone stays on while this runs; only the half-second before each press and the press itself are used.
                    """)
            } catch {
                TellMac.fail("Can't listen: \(error)")
            }
        }
        withExtendedLifetime(interrupt) { NSApplication.shared.run() }
        exit(0)
    }
}
