// tellmac listen: the listening session (TellMacListen) from the terminal, with its options; Ctrl-C quits
// and prints a summary. TellMac.app runs the same session from the menu bar (D-023).

import AppKit
import TellMacCore
import TellMacListen

@available(macOS 26.0, *)
@MainActor
enum Listen {
    static func main(_ catalog: Catalog, _ args: [String]) -> Never {
        setvbuf(stdout, nil, _IOLBF, 0)  // one line at a time, also when the output goes to a file
        var dryRun = false
        var usePanel = true
        var wake = false
        var useModel = true
        var pause = 0.75
        var caption: Settings.Caption?
        var showWords = false  // with --file: the live words the pill would show, then a check that the final text is unchanged
        var file: String?
        var i = 0
        while i < args.count {
            switch args[i] {
            case "--dry-run": dryRun = true
            case "--no-panel": usePanel = false
            case "--wake": wake = true
            case "--no-model": useModel = false
            case "--caption" where i + 1 < args.count:
                guard let c = Settings.Caption(rawValue: args[i + 1]) else { TellMac.fail("--caption is words or intent") }
                caption = c; i += 1
            case "--pause" where i + 1 < args.count:
                guard let p = Double(args[i + 1]), p >= 0.3, p <= 2 else { TellMac.fail("--pause takes seconds from 0.3 to 2, e.g. --pause 0.6") }
                pause = p; i += 1
            case "--file" where i + 1 < args.count: file = args[i + 1]; i += 1
            case "--show-words": showWords = true
            default: TellMac.fail("Unknown option for listen: \(args[i])")
            }
            i += 1
        }
        guard AX.isTrusted(prompt: true) else { TellMac.fail("Needs the Accessibility permission.", code: 2) }
        let session = ListenSession(catalog: catalog, dryRun: dryRun, usePanel: usePanel && file == nil)
        ListenSession.current = session
        session.pauseSeconds = pause
        if let caption { session.captionStyle = caption }
        if session.usePanel {
            // The panel's wave follows the microphone (D-017).
            Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { _ in
                MainActor.assumeIsolated { NotchPanel.shared.setLevel(session.listener.loudness) }
            }
        }

        // Test path: one recording through the same transcription and command code, then exit.
        if let file {
            Task { @MainActor in
                do {
                    try await session.listener.prepare(microphone: false)
                    let audio = try Listener.read(URL(fileURLWithPath: file))
                    let start = ListenSession.now()
                    let heard = try await session.listener.transcribe(audio)
                    if showWords {
                        final class Words: @unchecked Sendable { var list: [String] = []; let lock = NSLock() }
                        let words = Words()
                        let live = try await session.listener.transcribe(audio, onWords: { w in words.lock.lock(); words.list.append(w); words.lock.unlock() })
                        print("Live words (\(words.list.count) updates), as the pill would show them (caption: \(session.captionStyle.rawValue)):")
                        var last: String?
                        for w in words.list {
                            let c = session.liveCaption(w)
                            if c != last, let c { print("  \(c)") }
                            last = c
                        }
                        print(live.candidates == heard.candidates ? "Final text the same with live words on: \"\(heard.best)\""
                              : "Final text DIFFERS: \(live.candidates) vs \(heard.candidates)")
                    }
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
                if wake { try session.startWake() }
                if useModel { session.loadCommandModel() }
                print("""
                    Ready\(dryRun ? " (dry run: commands are described, not run)" : ""). Hold \(session.talkKey.text), say a command, let go.
                    Commands act on the app in front. \(wake ? "Or say \"Hey Mac, …\" or \"TellMac, …\". \"Hey Mac, stop listening\" turns that off." : "Say \"start listening\" for always-on with \"Hey Mac\" / \"TellMac\".") Ctrl-C quits.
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
