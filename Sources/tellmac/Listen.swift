// tellmac listen: hold ⌥Space, speak a command, let go (DECISIONS.md D-009). What it hears and does also
// shows on TellMac's panel at the top of the screen, where confirm-level commands are confirmed (D-014).
// The key is a Carbon global hotkey, which reports both press and release and needs no extra permission.

import AppKit
import Carbon.HIToolbox
import TellMacCore
import TellMacModel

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
    let dryRun: Bool
    /// What the command said last, for the panel.
    var lastSaid = ""

    init(catalog: Catalog, dryRun: Bool, usePanel: Bool) {
        self.catalog = catalog
        self.usePanel = usePanel
        self.dryRun = dryRun
        NumberOverlay.enabled = usePanel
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
        guard usePanel else { return }
        // In conversation mode, speech that isn't a command doesn't flash the panel.
        if conversationOn, case .nothing = state { return }
        NotchPanel.shared.show(state)
    }

    // MARK: Always-on with wake words (D-014)

    static var wakeForms: [[String]] { Matcher.wakeForms }
    var wakeOn = false
    /// How long a pause ends a spoken command (--pause; D-015).
    var pauseSeconds = 0.75
    /// What the pill's caption shows while you speak (`tellmac settings caption`, or `--caption`).
    var captionStyle = Settings.load().caption
    var wakeCount = 0
    /// Recording a command after a wake word: when it started, and whether we're still waiting for speech
    /// (after a wake word said on its own).
    var capturing: (start: Double, waitingForSpeech: Bool)?
    var captureTimer: Timer?
    var wakeHeardAt = 0.0

    /// Where a wake word starts in a stretch of text: at the start, or right after a pause
    /// (punctuation). Returns the index of the word after it, or nil.
    static func wakeWord(in text: String, anywhere: Bool = false) -> Int? {
        let raw = text.split(separator: " ").map(String.init)
        var words: [String] = [], boundary: [Bool] = []
        var afterPunctuation = true
        for token in raw {
            let parts = Matcher.normalize(token)
            for (k, w) in parts.enumerated() { words.append(w); boundary.append(k == 0 && afterPunctuation) }
            afterPunctuation = token.last.map { ".,?!;:".contains($0) } ?? false
        }
        var found: Int?
        for i in words.indices where anywhere || boundary[i] {
            for form in wakeForms where i + form.count <= words.count && Array(words[i..<(i + form.count)]) == form {
                found = i + form.count  // the last one wins
                break
            }
        }
        return found
    }

    /// The words after the last wake word, or nil when there is none.
    static func afterWakeWord(_ text: String) -> [String]? {
        guard let end = wakeWord(in: text, anywhere: true) else { return nil }
        let words = text.split(separator: " ").flatMap { Matcher.normalize(String($0)) }
        return Array(words[min(end, words.count)...])
    }

    func startWake() throws {
        listener.setKeepSeconds(3)
        try listener.startContinuous { text in
            DispatchQueue.main.async { MainActor.assumeIsolated { ListenSession.current?.heardInBackground(text) } }
        }
        wakeOn = true
        print("Always-on: listening for \"TellMac, …\" and \"Hey Mac, …\". Other speech is ignored and not kept.")
    }

    func stopWake() {
        listener.stopContinuous()
        listener.setKeepSeconds(0.5)
        wakeOn = false
    }

    /// The recognizer's running text while always-on. Starts recording a command at a wake word.
    func heardInBackground(_ text: String) {
        guard wakeOn || conversationOn || typingOn, !busy, !held, capturing == nil, listener.isContinuous else { return }
        if conversationOn || typingOn {
            // Conversation mode (D-015): any speech is a possible command.
            guard text.contains(where: \.isLetter) else { return }
        } else {
            guard Self.wakeWord(in: text) != nil else { return }
        }
        wakeCount += 1
        wakeHeardAt = Self.now()
        listener.stopContinuous()
        do {
            // The command may already be under way: start from 3 s back; the wake word is removed later.
            try listener.begin(prerollSeconds: 3, onWords: liveWordsHandler())
        } catch {
            print("  Couldn't start recording: \(error)")
            restartWake()
            return
        }
        if !conversationOn && !typingOn {
            print("● Heard a wake word; listening for the command…")
            panel(.prompt(title: "Listening…", detail: "Say the command"))
        }
        startCapture(waitingForSpeech: false)
    }

    func startCapture(waitingForSpeech: Bool) {
        capturing = (Self.now(), waitingForSpeech)
        captureTimer?.invalidate()
        captureTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { _ in
            MainActor.assumeIsolated { ListenSession.current?.captureTick() }
        }
    }

    /// Ends the recording when the speaker pauses for 0.75 s (or after 9 s); gives up after 5 s of nothing.
    func captureTick() {
        guard let c = capturing else { return }
        let elapsed = (Self.now() - c.start) / 1000
        let quiet = listener.secondsSinceSpeech
        if c.waitingForSpeech {
            if quiet < 0.2 { capturing = (c.start, false); return }
            if elapsed > 5 { endCapture(discard: true) }
            return
        }
        if (quiet >= pauseSeconds && elapsed >= 0.8) || elapsed >= 9 { endCapture(discard: false) }
    }

    func endCapture(discard: Bool) {
        captureTimer?.invalidate()
        captureTimer = nil
        capturing = nil
        busy = true
        let endedAt = Self.now()
        Task { @MainActor in
            let heard = (try? await self.listener.end())?.0 ?? Heard(candidates: [])
            if discard {
                print("  No command followed the wake word.")
                self.panel(.nothing(heard: "", why: "No command followed the wake word"))
                self.busy = false
                self.restartWake()
                return
            }
            if self.typingOn {
                self.typed(heard)
                self.restartWake()
                return
            }
            let rests = heard.candidates.compactMap { Self.afterWakeWord($0) }
            if let rest = rests.first, rest.isEmpty || heard.best.isEmpty {
                // Only the wake word: wait for the command.
                print("  Heard \"\(heard.best)\"; say the command.")
                self.busy = false
                do { try self.listener.begin(prerollSeconds: 0.3, onWords: self.liveWordsHandler()) } catch { self.restartWake(); return }
                self.panel(.prompt(title: "Listening…", detail: "Say the command"))
                self.startCapture(waitingForSpeech: true)
                return
            }
            // The words after the wake word, as said (case and punctuation kept for typing); if the second
            // listen wrote the wake word differently, all of it.
            let commands: [String] = heard.candidates.compactMap { c in
                guard let rest = Self.afterWakeWord(c), !rest.isEmpty else { return nil }
                return Typing.rawText(of: rest.joined(separator: " "), in: c) ?? rest.joined(separator: " ")
            }
            print("● Heard \"\(heard.best)\"")
            self.handle(Heard(candidates: commands.isEmpty ? heard.candidates : commands), releasedAt: endedAt)
            print(String(format: "  (%.0f ms from the wake word to the command starting)", Self.now() - self.wakeHeardAt))
            self.restartWake()
        }
    }

    func restartWake() {
        guard wakeOn || conversationOn || typingOn else { return }
        do {
            try listener.startContinuous { text in
                DispatchQueue.main.async { MainActor.assumeIsolated { ListenSession.current?.heardInBackground(text) } }
            }
        } catch {
            print("  Always-on stopped: \(error)")
            wakeOn = false
        }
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
            let which = id.id
            MainActor.assumeIsolated {
                guard let session = ListenSession.current, time >= session.ignoreBefore else { return }
                if which == 2 {
                    if kind == UInt32(kEventHotKeyPressed) { session.toggleConversation() }
                    return
                }
                if kind == UInt32(kEventHotKeyPressed) { session.pressed() } else { session.released() }
            }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), handler, 2, &types, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x544D_4143), id: 1)  // "TMAC"
        let status = RegisterEventHotKey(UInt32(kVK_Space), UInt32(optionKey), id, GetApplicationEventTarget(), 0, &hotKey)
        guard status == noErr else { throw RunError.failed("couldn't register ⌥Space (\(status)); another app may be using it") }
        let toggle = EventHotKeyID(signature: OSType(0x544D_4143), id: 2)
        if RegisterEventHotKey(UInt32(kVK_Space), UInt32(optionKey | shiftKey), toggle, GetApplicationEventTarget(), 0, &conversationKey) != noErr {
            print("  (⌥⇧Space is taken by another app; turn conversation mode on by voice instead.)")
        }
    }

    var pressedAt = 0.0

    func pressed() {
        guard !busy, !held, capturing == nil else { return }  // not while a wake-word command is being recorded
        do {
            try listener.begin(onWords: liveWordsHandler())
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
        if usePanel { NotchPanel.shared.setLiveWords(nil) }
        shownCaption = nil
        busy = false
        ignoreBefore = GetCurrentEventTime()
    }

    // MARK: Commands

    /// Matches what was heard and runs it: the recognizer's best guess first, then its alternatives.
    @discardableResult
    func handle(_ heard: Heard, releasedAt: Double) -> Bool {
        var finishNow = true  // false when the command model takes over (it finishes by itself)
        defer { if finishNow { finish() } }
        let transcribed = Self.now()
        guard heard.best.contains(where: \.isLetter) else {
            print("  Heard nothing.")
            panel(.nothing(heard: "", why: "Nothing was heard"))
            record("", nil, releasedAt, transcribed)
            return true
        }
        var found: (Match, String)?
        // "Oh, wait. Okay, close Safari.": when the whole thing doesn't match, its last sentence may.
        var candidates = heard.candidates
        let sentences = Self.sentences(of: heard.best)
        if sentences.count > 1, let last = sentences.last { candidates.append(last) }
        // "So, uh, wait, that's it, thank you", "Yeah, my laptop, go to youtube.com": the last part(s) after a comma,
        // longest first (up to three parts). Not when a part starts with "and"/"then": that's several steps.
        candidates += Self.lastParts(of: sentences.last ?? heard.best)
        // While the numbers show (D-018), a number alone clicks it: "seven".
        if NumberOverlay.shared.isShowing,
           let n = Numbers.parse(Matcher.normalize(heard.best).filter { !["please", "number", "the", "click", "on"].contains($0) }.joined(separator: " ")) {
            candidates.insert("click \(n)", at: 0)
        }
        // "Move left twice", "next tab three times": run it again, for commands that make sense twice (T-022).
        let (times, withoutCount) = Self.repeatCount(in: heard.best)
        if times > 1 { candidates.insert(withoutCount, at: 0) }
        for candidate in candidates {
            if let m = matcher.match(candidate, values: values) { found = (m, candidate); break }
        }
        // Several steps in one sentence (D-021 part B): known commands, run in order, without the model.
        let stepText = Self.afterWakeWord(heard.best).map { $0.joined(separator: " ") }.flatMap { $0.isEmpty ? nil : $0 } ?? heard.best
        if let plan = matcher.compoundPlan(stepText, values: values), found == nil || matcher.splitsCleanly(stepText, values: values),
           !plan.contains(where: { Self.handledHere.contains($0.command.id) }) {
            let steps = plan.map { PlanStep(commandID: $0.command.id, slots: Self.asSaid($0.command.id, $0.slots, in: stepText)) }
            print("  Heard \"\(heard.best)\" → steps: \(PlanCommand.describe(steps))")
            record(heard.best, steps.map(\.commandID).joined(separator: ">"), releasedAt, transcribed)
            runPlan(steps, heard: heard.best)
            return true
        }
        guard let (foundMatch, used) = found else {
            // Not a phrase TellMac knows: a sentence learned earlier, or the trained command model (D-013).
            let text = Self.afterWakeWord(heard.best).map { $0.joined(separator: " ") }.flatMap { $0.isEmpty ? nil : $0 } ?? heard.best
            if let steps = Learned.lookup(text) {
                print("  Heard \"\(heard.best)\" → learned: \(PlanCommand.describe(steps))")
                record(heard.best, steps.map(\.commandID).joined(separator: ">"), releasedAt, transcribed)
                runPlan(steps, heard: heard.best)
                return true
            }
            // Listening to everything: a one-word utterance the matcher doesn't know ("What?", "Hmm") is
            // chatter, not a command; real one-word commands ("mute", "battery") are matched directly (D-015).
            if conversationOn && Matcher.normalize(text).count < 2 {
                print("  Heard \"\(heard.best)\": not taken as a command.")
                return true
            }
            // "Open Holiday plans": not an app, site or folder, but something with that name in the window in front.
            if let name = Self.openName(heard.best), let app = AX.frontApp(), Clicking.find(named: name, in: app, strict: true) != nil {
                print("  \"\(name)\" is in \(app.localizedName ?? "the app")'s window: clicking it.")
                return handle(Heard(candidates: ["click " + name]), releasedAt: releasedAt)
            }
            if let model = commandModel {
                finishNow = false
                panel(.working(heard.best))
                Task { @MainActor in
                    await self.planWithModel(model, text: text, heard: heard.best, releasedAt: releasedAt, transcribed: transcribed)
                    self.finish()
                }
                return true
            }
            print("  Heard \"\(heard.best)\": no command matches, so nothing was done.")
            panel(.nothing(heard: heard.best, why: "No command matches, so nothing was done"))
            record(heard.best, nil, releasedAt, transcribed)
            return true
        }
        if used != heard.best { print("  Heard \"\(heard.best)\", understood as \"\(used)\"") }
        let heardText = used
        // "Turn it down" soon after a brightness change means brightness (D-022).
        var match = foundMatch
        let itMeans = Matcher.itMeans(match.command.id, in: heardText, lastChanged: recentlyChanged)
        if itMeans != match.command.id, let other = catalog.command(itMeans) {
            print("  (\"it\" is the brightness, changed \(Int((Self.now() - (lastChanged?.at ?? 0)) / 1000)) s ago)")
            match = match.retargeted(to: other)
        }
        let slots = match.slots.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: ", ")
        print("  Heard \"\(heardText)\" → \(match.command.id)\(slots.isEmpty ? "" : " (\(slots))")")
        record(heardText, match.command.id, releasedAt, transcribed)
        switch match.command.id {
        case "start-typing":
            startTyping(heard: heardText)
            return true
        case "stop-typing":
            print("  Typing mode isn't on.")
            return true
        case "keep-listening":
            startConversation(heard: heardText)
            return true
        case "end-conversation" where conversationOn, "stop-listening" where conversationOn:
            endConversation(why: "Conversation mode off")
            return true
        case "end-conversation":
            print("  Conversation mode isn't on.")
            return true
        case "stop-listening" where wakeOn:
            stopWake()
            print("  Always-on is off; holding ⌥Space still works.")
            panel(.done(heard: heardText, did: "Stopped listening for the wake words; ⌥Space still works"))
            return true
        case "stop-listening":
            summary()
            panel(.done(heard: heardText, did: "Stopped listening"))
            RunLoop.current.run(until: Date().addingTimeInterval(1.2))
            exit(0)
        case "start-listening":
            if wakeOn {
                print("  Already listening for \"TellMac\" and \"Hey Mac\".")
                panel(.done(heard: heardText, did: "Already listening for “TellMac” and “Hey Mac”"))
            } else {
                do {
                    try startWake()
                    panel(.done(heard: heardText, did: "Listening for “TellMac, …” and “Hey Mac, …”"))
                } catch {
                    print("  Couldn't start always-on: \(error)")
                    panel(.error("Couldn't start always-on: \(error)"))
                }
            }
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
            var slots = Self.asSaid(match.command.id, match.slots, in: heardText)
            // "Type github.com and enter": type it, then press Return (T-023).
            var enterAfter = false
            if ["type-text", "type-in-field"].contains(match.command.id), let t = slots["text"],
               let r = t.range(of: #"[,\s]+(and|then)\s+(press\s+|hit\s+)?(enter|return|send( it)?|submit( it)?)[.!]?$"#,
                               options: [.regularExpression, .caseInsensitive]) {
                slots["text"] = String(t[..<r.lowerBound])
                enterAfter = true
            }
            try runner.run(match.command, slots: slots)
            noteChanged(match.command.id)
            if enterAfter, let enter = catalog.command("press-enter") {
                RunLoop.current.run(until: Date().addingTimeInterval(0.15))
                try runner.run(enter, slots: [:])
            }
            if times > 1, Self.repeatable.contains(match.command.id) {
                for _ in 1..<times {
                    RunLoop.current.run(until: Date().addingTimeInterval(0.4))  // let a desktop slide finish
                    try runner.run(match.command, slots: match.slots)
                }
                print("  (\(times) times)")
            }
            panel(.done(heard: heardText, did: lastSaid.isEmpty ? match.command.title : lastSaid.components(separatedBy: "\n")[0],
                        icon: NotchPanel.symbol(commandID: match.command.id, group: match.command.group)))
        } catch RunError.notConfirmed(_) {
            print("  Not confirmed, so nothing was done.")
            panel(.nothing(heard: heardText, why: "Not confirmed, so nothing was done"))
        } catch {
            print("  \(match.command.id): \(error)")
            panel(.error("\(match.command.title): \(error)"))
        }
        return true
    }

    // MARK: Conversation mode (D-015)

    var conversationOn = false
    var conversationLastCommand = 0.0
    /// The last thing a command changed ("volume" or "brightness") and when, for "turn it down" (D-022).
    var lastChanged: (what: String, at: Double)?
    /// What "it" can mean: the last thing changed, if that was within 30 s.
    var recentlyChanged: String? { lastChanged.flatMap { Self.now() - $0.at < 30_000 ? $0.what : nil } }
    func noteChanged(_ id: String) {
        if let what = Matcher.changes(id) { lastChanged = (what, Self.now()) }
    }
    var conversationTimer: Timer?
    var conversationKey: EventHotKeyRef?
    /// Conversation mode turns itself off after this long with no command.
    let conversationTimeout = 60.0

    func toggleConversation() {
        if conversationOn { endConversation(why: "Conversation mode off (⌥⇧Space)") } else { startConversation(heard: "") }
    }

    func startConversation(heard: String) {
        guard !conversationOn else { return }
        if !listener.isContinuous {
            do {
                listener.setKeepSeconds(3)
                try listener.startContinuous { text in
                    DispatchQueue.main.async { MainActor.assumeIsolated { ListenSession.current?.heardInBackground(text) } }
                }
            } catch {
                print("  Couldn't start conversation mode: \(error)")
                return
            }
        }
        conversationOn = true
        conversationLastCommand = Self.now()
        print("● Conversation mode on: everything heard is a command, no \"Hey Mac\" needed. Say \"that's all\", click Stop or press ⌥⇧Space to stop; it stops by itself after a minute with no command.")
        if usePanel {
            NotchPanel.shared.onStop = { ListenSession.current?.endConversation(why: "Conversation mode off (Stop clicked)") }
            NotchPanel.shared.setConversation("Say “that's all” or click Stop")
            // A short acknowledgement first; the panel then returns to the lasting pill.
            // Short, so it stays compact and brief; the purple pill follows (the user, 12 Dec 2026: these stayed too long).
            NotchPanel.shared.show(.done(heard: heard, did: "Sure, I'm listening", icon: "bubble.left.and.bubble.right.fill"))
        }
        conversationTimer?.invalidate()
        conversationTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated {
                guard let s = ListenSession.current, s.conversationOn, !s.busy, s.capturing == nil else { return }
                if (Self.now() - s.conversationLastCommand) / 1000 > s.conversationTimeout {
                    s.endConversation(why: "Conversation mode off after a minute with no command")
                }
            }
        }
    }

    func endConversation(why: String) {
        guard conversationOn else { return }
        conversationOn = false
        if usePanel { NumberOverlay.shared.hide() }
        conversationTimer?.invalidate()
        conversationTimer = nil
        if !wakeOn {
            listener.stopContinuous()
            listener.setKeepSeconds(0.5)
        }
        print("● \(why)." + (wakeOn ? " \"Hey Mac\" still works." : ""))
        if usePanel {
            NotchPanel.shared.setConversation(nil)
            let reply = why.contains("minute") ? "Stopped after a quiet minute" : "Okay, stopped listening"
            NotchPanel.shared.show(.done(heard: "", did: reply, icon: "bubble.left.and.bubble.right.fill"))
        }
    }

    /// Sentences, split at a full stop, question mark or exclamation mark followed by a space, so "youtube.com"
    /// stays whole (T-021).
    static func sentences(of text: String) -> [String] {
        text.replacingOccurrences(of: #"([.?!])\s+"#, with: "$1\u{1F}", options: .regularExpression)
            .split(separator: "\u{1F}").map { $0.trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: ".?!"))) }
            .filter { !$0.isEmpty }
    }

    static let repeatable: Set<String> = ["next-desktop", "previous-desktop", "next-tab", "previous-tab", "volume-up", "volume-down",
                                          "brightness-up", "brightness-down", "scroll-down", "scroll-up", "undo", "redo",
                                          "press-key", "escape", "close-tab", "reopen-tab"]

    /// "… twice", "… three times" at the end: how many times (2–5), and the sentence without it.
    static func repeatCount(in sentence: String) -> (Int, String) {
        let pattern = #"[,\s]+(twice|thrice|(two|three|four|five|2|3|4|5) times)[.!?]*\s*$"#
        guard let r = sentence.range(of: pattern, options: [.regularExpression, .caseInsensitive]) else { return (1, sentence) }
        let said = sentence[r].lowercased()
        let n = said.contains("twice") || said.contains("two") || said.contains("2") ? 2
            : said.contains("thrice") || said.contains("three") || said.contains("3") ? 3
            : said.contains("four") || said.contains("4") ? 4 : 5
        return (n, String(sentence[..<r.lowerBound]))
    }

    /// The last one to three comma-separated parts of a sentence, longest first; none for a sentence of steps.
    static func lastParts(of sentence: String) -> [String] {
        let parts = sentence.split(whereSeparator: { ",;".contains($0) })
            .map { $0.trimmingCharacters(in: CharacterSet.whitespaces.union(.punctuationCharacters)) }
            .filter { !$0.isEmpty }
        guard parts.count > 1 else { return [] }
        if parts.dropFirst().contains(where: { p in ["and", "then", "and then"].contains { p.lowercased().hasPrefix($0 + " ") } }) { return [] }
        return (1...min(3, parts.count - 1)).reversed().map { parts.suffix($0).joined(separator: " ") }
    }

    /// "Open Holiday plans", "go to the Downloads folder": the name after an open-like verb, as said; nil otherwise.
    static func openName(_ sentence: String) -> String? {
        let words = Matcher.normalize(sentence)
        for verb in [["open"], ["go", "to"], ["show"], ["select"], ["choose"], ["switch", "to"]] where words.starts(with: verb) {
            var rest = Array(words.dropFirst(verb.count))
            if rest.first == "the" || rest.first == "my" { rest.removeFirst() }
            guard (1...6).contains(rest.count) else { return nil }
            let joined = rest.joined(separator: " ")
            return Typing.rawText(of: joined, in: sentence) ?? joined
        }
        return nil
    }

    // MARK: Live words in the pill (D-017)

    /// Passes the words heard so far to the pill, on the main thread; nil without a panel.
    func liveWordsHandler() -> (@Sendable (String) -> Void)? {
        guard usePanel else { return nil }
        shownCaption = nil
        return { text in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    guard let session = ListenSession.current, let caption = session.liveCaption(text) else { return }
                    // When the recognizer settles part of a sentence it can briefly report less than before:
                    // a shorter version of the same words is ignored for half a second, so the caption doesn't flicker.
                    if let shown = session.shownCaption, shown.caption.lowercased().hasPrefix(caption.lowercased()),
                       shown.caption.count > caption.count, Self.now() - shown.at < 500 { return }
                    session.shownCaption = (caption, Self.now())
                    NotchPanel.shared.setLiveWords(caption)
                }
            }
        }
    }

    /// The caption on the pill now, and when it went up (ms).
    var shownCaption: (caption: String, at: Double)?

    /// The caption for the words so far, without the wake word: tidied, or the command they match (D-017).
    func liveCaption(_ raw: String) -> String? {
        // The start of a wake word ("Hey", "Tell") isn't shown while the rest is still coming.
        let words = Matcher.normalize(raw)
        if !words.isEmpty, Matcher.wakeForms.contains(where: { $0.count > words.count && Array($0.prefix(words.count)) == words }) { return nil }
        var text = raw
        if let rest = Self.afterWakeWord(raw) {
            text = rest.isEmpty ? "" : (Typing.rawText(of: rest.joined(separator: " "), in: raw) ?? rest.joined(separator: " "))
        }
        return LiveCaption.caption(text, style: captionStyle, matcher: matcher, values: values)
    }

    // MARK: Typing (D-016)

    /// Commands listen handles itself (modes, listening on/off): never part of a plan, which the Runner runs (T-026).
    static let handledHere: Set<String> = ["keep-listening", "end-conversation", "start-listening", "stop-listening", "start-typing",
                                           "stop-typing", "cancel"]

    /// Commands whose {text} is typed or sent: the words keep the case and punctuation they were said with.
    static let typingCommands: Set<String> = ["type-text", "type-in-field", "ask-ai"]

    static func asSaid(_ id: String, _ slots: [String: String], in sentence: String) -> [String: String] {
        guard typingCommands.contains(id), let text = slots["text"], let raw = Typing.rawText(of: text, in: sentence) else { return slots }
        var out = slots
        out["text"] = raw
        return out
    }

    var typingOn = false

    func startTyping(heard: String) {
        guard !typingOn else { return }
        if conversationOn { endConversation(why: "Conversation mode off") }
        if !listener.isContinuous {
            do {
                listener.setKeepSeconds(3)
                try listener.startContinuous { text in
                    DispatchQueue.main.async { MainActor.assumeIsolated { ListenSession.current?.heardInBackground(text) } }
                }
            } catch {
                print("  Couldn't start typing mode: \(error)")
                return
            }
        }
        typingOn = true
        print("● Typing mode on: everything you say is typed where the cursor is. Say \"stop typing\" when you're done; \"press enter\" presses Return.")
        if usePanel {
            NotchPanel.shared.onStop = { ListenSession.current?.stopTyping() }
            NotchPanel.shared.setConversation("Say “stop typing” when you're done", title: "Typing what you say")
            NotchPanel.shared.show(.done(heard: heard, did: "Sure, I'll type what you say", icon: "keyboard"))
        }
    }

    func stopTyping() {
        guard typingOn else { return }
        typingOn = false
        if !wakeOn && !conversationOn {
            listener.stopContinuous()
            listener.setKeepSeconds(0.5)
        }
        print("● Typing mode off.")
        if usePanel {
            NotchPanel.shared.setConversation(nil)
            NotchPanel.shared.show(.done(heard: "", did: "Okay, stopped typing", icon: "keyboard"))
        }
    }

    /// Typing mode: what was said is typed, except "stop typing" / "that's all" and "press enter".
    func typed(_ heard: Heard) {
        defer { busy = false }
        let text = heard.best.trimmingCharacters(in: .whitespaces)
        guard text.contains(where: \.isLetter) else { return }
        if let m = matcher.match(text, values: values) {
            switch m.command.id {
            case "stop-typing", "end-conversation", "stop-listening":
                stopTyping()
                return
            case "press-enter":
                if let key = try? Keys.parse("return") { Keys.post(key) }
                print("  Pressed Return.")
                return
            default:
                break
            }
        }
        if dryRun {
            print("  [dry run] would type \"\(text)\"")
            return
        }
        do {
            try Typing.typeIntoFocused(text + " ", app: AX.frontApp())
            print("  Typed \"\(text)\"")
            if usePanel { NotchPanel.shared.setConversation("Typed: “\(text.prefix(60))”", title: "Typing what you say") }
        } catch {
            print("  Couldn't type: \(error)")
            if usePanel { NotchPanel.shared.show(.error("\(error)")) }
        }
    }

    // MARK: The trained command model (D-013)

    var commandModel: CommandModel?

    func loadCommandModel() {
        let values = self.values, catalog = self.catalog
        Task { @MainActor in
            let start = Self.now()
            do {
                let model = try await CommandModel.load(catalog: catalog, values: values)
                _ = try? await model.ask("open safari")  // warm-up
                self.commandModel = model
                print(String(format: "Command model ready (%.1f s): sentences TellMac doesn't know go to it.", (Self.now() - start) / 1000))
            } catch {
                print("  The command model isn't available (\(error)); only known phrases work.")
            }
        }
    }

    /// Asks the model; runs its plan when it is at least 95% sure, otherwise shows it and waits for a click
    /// or ⌥Return (D-013). A plan that runs without error is learned for next time.
    func planWithModel(_ model: CommandModel, text: String, heard: String, releasedAt: Double, transcribed: Double) async {
        let u: (steps: [PlanStep], confidence: Double, how: String, modelMs: Double)
        do {
            u = try await ModelCommand.understand(text, matcher: matcher, values: values, model: model)
        } catch {
            print("  Command model: \(error)")
            panel(.error("Command model: \(error)"))
            return
        }
        let plan = PlanCommand.describe(u.steps)
        record(heard, u.steps.isEmpty ? nil : u.steps.map(\.commandID).joined(separator: ">"), releasedAt, transcribed)
        guard !u.steps.isEmpty else {
            print(String(format: "  Heard \"%@\": no command fits, so nothing was done (model %.0f ms).", heard, u.modelMs))
            panel(.nothing(heard: heard, why: "No TellMac command does that"))
            return
        }
        let percent = Int((u.confidence * 100).rounded(.down))
        if conversationOn && u.confidence < 0.5 {
            // Listening to everything: a weak guess is most likely chatter, so it isn't asked about (D-015).
            print("  Heard \"\(heard)\": not taken as a command (model only \(percent)% sure).")
            return
        }
        print(String(format: "  Heard \"%@\" → %@ (model, %d%% sure, %.0f ms)", heard, plan, percent, u.modelMs))
        var confirmed = false
        if u.confidence < 0.95 {
            let titles = u.steps.compactMap { catalog.command($0.commandID)?.title }.joined(separator: ", then ")
            let answer = usePanel
                ? Confirmation.askOnPanel(commandID: "model-plan", question: "\(titles)?", what: "TellMac is \(percent)% sure this is what you meant")
                : Confirmation.askOnTerminal(commandID: "model-plan", prompt: "  TellMac is \(percent)% sure you meant: \(titles).")
            guard answer != nil else {
                print("  Not confirmed, so nothing was done.")
                panel(.nothing(heard: heard, why: "Not confirmed, so nothing was done"))
                return
            }
            confirmed = true
            print("  Confirmed (\(usePanel ? NotchPanel.shared.lastAnswer : "Return in the terminal")).")
        }
        let steps = u.steps.map { PlanStep(commandID: $0.commandID, slots: Self.asSaid($0.commandID, $0.slots, in: heard)) }
        // Learned for next time only after a real run (not a dry run).
        if runPlan(steps, heard: heard), u.confidence >= 0.95 || confirmed, !dryRun {
            Learned.save(text, u.steps)
        }
    }

    /// Runs a plan's steps with their safety levels; returns whether all of them ran.
    @discardableResult
    func runPlan(_ steps: [PlanStep], heard: String) -> Bool {
        lastSaid = ""
        // Several steps: the pill shows which one is running (D-021).
        let failure = PlanCommand.run(steps, catalog: catalog, runner: runner, say: { print("  " + $0) },
                                      onStep: steps.count > 1 ? { [weak self] i, n, command in self?.panel(.step(i, n, command.title)) } : nil)
        let ok = failure == nil
        if ok, let last = steps.last { noteChanged(last.commandID) }
        if ok {
            let titles = steps.compactMap { catalog.command($0.commandID)?.title }.joined(separator: ", then ")
            let last = steps.last.flatMap { catalog.command($0.commandID) }
            panel(.done(heard: heard, did: lastSaid.isEmpty ? titles : lastSaid.components(separatedBy: "\n")[0],
                        icon: last.map { NotchPanel.symbol(commandID: $0.id, group: $0.group) }))
        } else if let failure, !failure.hasPrefix("Not confirmed"), !failure.contains("wasn't confirmed") {
            panel(.error(failure))
        } else {
            panel(.nothing(heard: heard, why: "Not confirmed, so nothing more was done"))
        }
        return ok
    }

    func record(_ heard: String, _ id: String?, _ releasedAt: Double, _ transcribed: Double) {
        if conversationOn {
            if id == nil { return }  // other speech while listening to everything: not logged or kept
            conversationLastCommand = Self.now()
        }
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
        if wakeCount > 0 {
            print("Always-on: \(wakeCount) wake word\(wakeCount == 1 ? "" : "s") heard. Other speech was ignored and not kept.")
        }
    }
}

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
                    Ready\(dryRun ? " (dry run: commands are described, not run)" : ""). Hold ⌥Space, say a command, let go.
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
