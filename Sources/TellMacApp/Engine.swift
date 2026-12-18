// TellMac.app's one listening session, and everything the menu and the setup window show about it
// (DECISIONS.md D-023, D-019). The menu bar and the setup window both read this, so they never disagree.

import AppKit
import ApplicationServices
import AVFoundation
import Observation
import ServiceManagement
import TellMacCore
import TellMacListen
import TellMacModel

@available(macOS 26.0, *)
@MainActor
@Observable
final class Engine {
    // MARK: What's shown

    var microphone = SetupState.Permission.notAllowed
    var appControl = SetupState.Permission.notAllowed
    var menuBarIcon = true
    var speech = SetupState.Download.checking
    var commandModel = SetupState.Download.checking
    var modelSize = ""
    var modelBuiltIn = true
    var micName = "Microphone"
    /// The microphone, the talk keys and (if chosen) "Hey Mac" are on.
    var listening = false
    var paused = false
    /// Why listening couldn't start, if it couldn't.
    var failure: String?
    /// The talk keys are wanted, but another app holds the talk key.
    var talkKeyTaken = false
    /// The key held to speak (D-027).
    var talkKey: TalkKey
    /// The setup window is waiting for a new talk key to be pressed.
    var recordingKey = false
    /// Why the last key pressed while recording can't be the talk key.
    var keyProblem: String?
    /// The modifiers held so far while recording (Carbon flags), shown as they're pressed.
    var heldModifiers: UInt32 = 0
    var wakeWord: Bool
    /// The microphone's recent loudness, for the setup's live wave (kept only while it's on screen).
    var levels: [Float] = []
    var micTest = SetupState.MicTest.waiting
    var talkKeyDown = false
    var talkKeyWorks = false
    var tried: Set<String> = []
    var lastDid: String?

    // MARK: Inside

    @ObservationIgnored var settings = Settings.load()
    @ObservationIgnored let session: ListenSession?
    @ObservationIgnored var micOn = false
    @ObservationIgnored var keysOn = false
    @ObservationIgnored var keysWanted = false
    @ObservationIgnored var speechPrepared = false
    @ObservationIgnored var speechTask: Task<Void, Never>?
    @ObservationIgnored var startWhenPrepared = false
    /// Listen as soon as both permissions are allowed: set after setup, or at launch once setup was done.
    @ObservationIgnored var wantsListening = false
    @ObservationIgnored var collectLevels = false
    @ObservationIgnored var askedForAppControl = false
    @ObservationIgnored var timers: [Timer] = []
    /// Whether TellMac's icon shows in the menu bar (asked of the menu bar).
    @ObservationIgnored var menuBarIconShowing: () -> Bool = { true }
    /// Called twice a second, so the menu-bar icon can follow the state.
    @ObservationIgnored var onTick: () -> Void = {}
    /// A permission was just allowed, or every try-it command ran: the setup window comes back to the front.
    @ObservationIgnored var wantsAttention: () -> Void = {}

    init() {
        wakeWord = settings.wakeWord
        talkKey = settings.talkKey
        if let catalog = try? Catalog.bundled() {
            session = ListenSession(catalog: catalog, dryRun: false, usePanel: true)
            ListenSession.current = session
        } else {
            session = nil
            failure = "TellMac's commands couldn't be loaded"
        }
    }

    /// Starts the checks, the pill's wave, and the session's hooks.
    func start() {
        session?.onStopListening = { [weak self] in self?.pause() }
        session?.onTalkKey = { [weak self] down in
            self?.talkKeyDown = down
            if down { self?.talkKeyWorks = true }
        }
        session?.onRan = { [weak self] ids, did in self?.ran(ids, did: did) }
        checkPermissions()
        // The pill's wave follows the microphone (D-017), and the setup's wave while it's showing.
        timers.append(Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { _ in
            MainActor.assumeIsolated { Engine.current?.levelTick() }
        })
        timers.append(Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { _ in
            MainActor.assumeIsolated { Engine.current?.tick() }
        })
        NotificationCenter.default.addObserver(forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { Engine.current?.checkPermissions() }
        }
    }

    static var current: Engine?

    func levelTick() {
        guard let session, micOn else { return }
        let level = session.listener.loudness
        NotchPanel.shared.setLevel(level)
        if collectLevels {
            levels.append(level)
            if levels.count > 48 { levels.removeFirst(levels.count - 48) }
        }
    }

    func tick() {
        checkPermissions()
        if collectLevels {  // the microphone test shows its name
            let name = AVCaptureDevice.default(for: .audio)?.localizedName ?? "Microphone"
            if micName != name { micName = name }
        }
        if commandModel == .loading, let session {
            if session.modelReady { commandModel = .ready } else if let why = session.commandModelError { commandModel = .failed(why) }
        }
        if keysWanted, !keysOn, !recordingKey { setTalkKeys(true) }  // another app may have let go of the key
        if wantsListening, !listening, !paused, failure == nil, microphone == .allowed, appControl == .allowed { startListening() }
        onTick()
    }

    // MARK: Permissions (D-019)

    func checkPermissions() {
        let wasAllowed = (microphone == .allowed, appControl == .allowed)
        let mic: SetupState.Permission
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: mic = .allowed
        case .notDetermined: mic = .notAllowed
        default: mic = .denied
        }
        let control: SetupState.Permission = Self.appControlWorks() ? .allowed : (askedForAppControl ? .denied : .notAllowed)
        let icon = menuBarIconShowing()
        // Only real changes, so the setup window isn't redrawn twice a second for nothing.
        if microphone != mic { microphone = mic }
        if appControl != control { appControl = control }
        if menuBarIcon != icon { menuBarIcon = icon }
        if (microphone == .allowed && !wasAllowed.0) || (appControl == .allowed && !wasAllowed.1) { wantsAttention() }
    }

    /// The Accessibility flag, and a real call as well: on macOS 27 betas the flag could say yes while
    /// calls failed (FINDINGS F-026).
    static func appControlWorks() -> Bool {
        guard AXIsProcessTrusted() else { return false }
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), kAXFocusedApplicationAttribute as CFString, &value)
        return result != .apiDisabled
    }

    /// macOS's own prompt the first time; System Settings after that.
    func allowMicrophone() {
        if microphone == .notAllowed {
            Task {
                _ = await AVCaptureDevice.requestAccess(for: .audio)
                self.checkPermissions()
            }
        } else {
            Self.openSettings("com.apple.preference.security?Privacy_Microphone")
        }
    }

    /// macOS's own alert the first time; it adds TellMac to the Accessibility list. The alert doesn't come
    /// back, so after that System Settings opens too. Asking again also puts TellMac back in the list if an
    /// older copy was removed from it (an ad-hoc-signed rebuild is a different app to macOS, T-040).
    func allowAppControl() {
        let first = !askedForAppControl
        askedForAppControl = true
        _ = AX.isTrusted(prompt: true)
        if !first { Self.openSettings("com.apple.preference.security?Privacy_Accessibility") }
        checkPermissions()
    }

    static func openSettings(_ page: String) {
        if let url = URL(string: "x-apple.systempreferences:" + page) { NSWorkspace.shared.open(url) }
    }

    // MARK: Models

    /// Apple's speech model (downloaded if needed) and one warm-up recognition.
    func prepareSpeech() {
        guard let session, !speechPrepared, speechTask == nil else { return }
        speech = .checking
        speechTask = Task {
            do {
                try await session.listener.prepare(progress: { fraction in
                    Task { @MainActor in
                        if let engine = Engine.current, !engine.speechPrepared { engine.speech = .downloading(fraction) }
                    }
                })
                self.speechPrepared = true
                self.speech = .ready
                if self.startWhenPrepared { self.startWhenPrepared = false; self.startListening() }
            } catch ListenerError.microphoneNotAllowed {
                self.speech = .failed("The microphone isn't allowed")
            } catch {
                self.speech = .failed("\(error)")
            }
            if case .failed(let why) = self.speech, self.startWhenPrepared {
                self.startWhenPrepared = false
                self.failure = "Speech recognition: \(why)"  // the menu offers Try Again
            }
            self.speechTask = nil
        }
    }

    /// Loads TellMac's command model, which comes with the app (D-024).
    func loadCommandModel() {
        guard let session, ![.loading, .ready].contains(commandModel) else { return }
        let folder = CommandModel.defaultFolder
        guard FileManager.default.fileExists(atPath: folder.path) else { commandModel = .missing; return }
        modelSize = Self.size(of: folder)
        modelBuiltIn = CommandModel.isBuiltIn
        commandModel = .loading
        session.loadCommandModel()
    }

    static func size(of folder: URL) -> String {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: [.fileSizeKey])
        var bytes = 0
        while let file = files?.nextObject() as? URL {
            bytes += (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

    // MARK: Listening

    func startMicrophone() throws {
        guard let session, !micOn else { return }
        try session.listener.startMicrophone()
        micOn = true
    }

    /// The talk keys (⌥Space and ⌥⇧Space, or the user's) on or off. If another app holds the key, it's tried
    /// again twice a second.
    func setTalkKeys(_ on: Bool) {
        keysWanted = on
        if let session {
            if on, !keysOn, (try? session.registerHotKey()) != nil { keysOn = true }
            if !on, keysOn { session.unregisterHotKeys(); keysOn = false }
        }
        talkKeyTaken = keysWanted && !keysOn
    }

    // MARK: Changing the talk key (D-027)

    @ObservationIgnored var keysWantedBeforeRecording = false

    /// Waits for a new key: the current one is let go of, so pressing it doesn't start a command.
    func beginRecordingKey() {
        guard !recordingKey else { return }
        keysWantedBeforeRecording = keysWanted
        setTalkKeys(false)
        keyProblem = nil
        heldModifiers = 0
        recordingKey = true
    }

    func cancelRecordingKey() {
        guard recordingKey else { return }
        recordingKey = false
        keyProblem = nil
        heldModifiers = 0
        setTalkKeys(keysWantedBeforeRecording && !paused)
    }

    /// A key pressed while recording. Kept only if the rules allow it and no other app holds it; otherwise
    /// the reason shows and recording goes on.
    func recordedKey(_ key: TalkKey) {
        guard recordingKey, let session else { return }
        if let problem = key.problem { keyProblem = problem; return }
        let old = session.talkKey
        session.talkKey = key
        do {
            try session.registerHotKey()
        } catch {
            session.unregisterHotKeys()
            session.talkKey = old
            keyProblem = "Another app is using \(key.text). Pick another, or quit that app."
            return
        }
        // It works: keep it on if the keys were on, and save it.
        keysOn = true
        if !keysWantedBeforeRecording || paused { session.unregisterHotKeys(); keysOn = false }
        keysWanted = keysWantedBeforeRecording && !paused
        talkKeyTaken = false
        settings.talkKey = key
        try? settings.save()
        talkKey = key
        talkKeyWorks = false  // press the new one to try it
        recordingKey = false
        keyProblem = nil
        heldModifiers = 0
    }

    func setWakeWord(_ on: Bool) {
        settings.wakeWord = on
        try? settings.save()
        wakeWord = on
        guard let session, micOn, speechPrepared, !paused else { return }
        if on, !session.wakeOn { try? session.startWake() }
        if !on, session.wakeOn { session.stopWake() }
    }

    /// Everything on: the microphone, the talk keys, "Hey Mac" if chosen, and the command model.
    func startListening() {
        guard let session, !listening, !paused, microphone == .allowed, appControl == .allowed else { return }
        guard speechPrepared else { startWhenPrepared = true; prepareSpeech(); return }
        do {
            try startMicrophone()
            setTalkKeys(true)
            if settings.wakeWord, !session.wakeOn { try session.startWake() }
            loadCommandModel()
            listening = true
            failure = nil
        } catch {
            failure = "\(error)"
        }
    }

    /// Pause: no listening of any kind, and the microphone off.
    func pause() {
        guard listening, let session else { return }
        session.pause()
        micOn = false
        keysOn = false
        keysWanted = false
        listening = false
        paused = true
        talkKeyTaken = false
    }

    func resume() {
        guard paused, let session else { return }
        do {
            try session.resume(wake: settings.wakeWord)
            micOn = true
            paused = false
            listening = true
            setTalkKeys(true)
        } catch {
            failure = "\(error)"
        }
    }

    func tryAgain() {
        failure = nil
        startListening()
    }

    // MARK: The setup's microphone test

    @ObservationIgnored var micTestTimer: Timer?
    @ObservationIgnored var micTestStart = 0.0
    @ObservationIgnored var micTestHeardSpeech = false
    @ObservationIgnored var micTestEnding: Task<Void, Never>?

    /// Listens for one sentence and shows its words as they come; ends after a pause or 10 s.
    func startMicTest() {
        guard let session, speechPrepared else { return }
        if case .hearing = micTest { return }
        let ending = micTestEnding
        Task {
            await ending?.value
            do {
                try self.startMicrophone()
                try session.listener.begin(prerollSeconds: 0.2, onWords: { words in
                    Task { @MainActor in
                        if let engine = Engine.current, case .hearing = engine.micTest { engine.micTest = .hearing(words) }
                    }
                })
            } catch {
                self.micTest = .nothing
                return
            }
            self.micTest = .hearing("")
            self.micTestStart = ProcessInfo.processInfo.systemUptime
            self.micTestHeardSpeech = false
            self.micTestTimer?.invalidate()
            self.micTestTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { _ in
                MainActor.assumeIsolated { Engine.current?.micTestTick() }
            }
        }
    }

    func micTestTick() {
        guard let session, case .hearing = micTest else { return }
        let elapsed = ProcessInfo.processInfo.systemUptime - micTestStart
        let quiet = session.listener.secondsSinceSpeech
        if quiet < 0.25 { micTestHeardSpeech = true }
        if (micTestHeardSpeech && quiet >= 1.1 && elapsed > 1) || elapsed >= 10 { endMicTest(keep: true) }
    }

    /// Ends the test: shows what was heard (`keep`), or drops it when leaving the step.
    func endMicTest(keep: Bool) {
        micTestTimer?.invalidate()
        micTestTimer = nil
        guard let session, case .hearing = micTest else { return }
        if !keep { micTest = .waiting }
        micTestEnding = Task {
            let heard = (try? await session.listener.end())?.0
            let words = heard?.best.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if keep { self.micTest = words.isEmpty ? .nothing : .heard(words) }
        }
    }

    func retryMicTest() {
        micTest = .waiting
        startMicTest()
    }

    // MARK: The setup's try-it step

    func ran(_ ids: [String], did: String) {
        let wanted = Set(SetupState.tryIt.map(\.id))
        let before = tried
        tried.formUnion(ids.filter { wanted.contains($0) })
        lastDid = did
        if tried != before, tried == wanted { wantsAttention() }
    }

    // MARK: Open at login

    var opensAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    func setOpenAtLogin(_ on: Bool) {
        do {
            if on, SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
            if !on, SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
        } catch {
            print("Open at login: \(error)")
        }
    }
}
