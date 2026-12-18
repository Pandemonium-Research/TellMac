// TellMac.app's first-run setup window (DECISIONS.md D-019): the six steps from SetupViews, driven live.
// Each step turns on only what it needs: the microphone test listens without the talk keys, the
// shortcut step turns the talk keys and "Hey Mac" on, and Done (or closing the window) starts everything.

import AppKit
import Observation
import SwiftUI
import TellMacCore

/// Where the setup is, and the two choices it holds until Done.
@available(macOS 26.0, *)
@MainActor
@Observable
final class SetupFlow {
    var step = SetupStep.welcome
    var forward = true
    var openAtLogin = true
}

@available(macOS 26.0, *)
@MainActor
final class SetupWindow: NSObject, NSWindowDelegate {
    static var shared: SetupWindow?

    let engine: Engine
    let flow = SetupFlow()
    let window: NSWindow
    var keyMonitor: Any?
    /// First run: "Hey Mac" starts on, as in the approved design; it's saved when the shortcut step is reached.
    var choseWakeDefault = false

    init(engine: Engine) {
        self.engine = engine
        window = Self.makeWindow()
        super.init()
        window.delegate = self
        let hosting = NSHostingView(rootView: SetupRoot(engine: engine, flow: flow, setup: self, buttonsCenter: Self.buttonsCenter(in: window)))
        // The views draw the whole window, title bar included: no safe area, and no sizing from SwiftUI.
        hosting.safeAreaRegions = []
        hosting.sizingOptions = []
        window.contentView = hosting
        window.center()
        engine.wantsAttention = { [weak self] in self?.comeForward() }
    }

    /// The window: only a close button, a see-through title bar, and exactly the views' size. macOS adds a
    /// title bar's height to the size asked for, even when the content runs under it, so the frame is set after.
    static func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: SetupWindowView.size),
                              styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.setFrame(NSRect(origin: .zero, size: SetupWindowView.size), display: false)
        window.title = "Set Up TellMac"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        return window
    }

    /// How far down the close button's middle is: the step dots line up with it, wherever this macOS puts it.
    static func buttonsCenter(in window: NSWindow) -> CGFloat {
        guard let close = window.standardWindowButton(.closeButton) else { return 22 }
        return window.frame.height - close.convert(close.bounds, to: nil).midY
    }

    /// Opens the window (once), at `step` if given.
    static func show(engine: Engine, at step: SetupStep? = nil) {
        let setup = shared ?? SetupWindow(engine: engine)
        shared = setup
        setup.show(at: step)
    }

    func show(at step: SetupStep?) {
        if engine.paused { engine.resume() }
        if !window.isVisible {
            flow.openAtLogin = engine.settings.setupDone ? engine.opensAtLogin : true
            if !engine.settings.setupDone, !choseWakeDefault {
                choseWakeDefault = true
                engine.wakeWord = true
            }
            if let step { flow.step = step }
            entered(flow.step, from: nil)
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
                guard let self, event.window === self.window else { return event }
                if self.engine.recordingKey { return self.record(event) }
                // ⌘W closes the window (TellMac has no menu bar of its own to do it).
                guard event.type == .keyDown, event.modifierFlags.contains(.command),
                      event.charactersIgnoringModifiers == "w" else { return event }
                self.window.performClose(nil)
                return nil
            }
        } else if let step, step != flow.step {
            go(step)
        }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    /// While a new talk key is being recorded (D-027), every key goes to the recorder: the modifiers show as
    /// they're held, Esc alone cancels, and any other key is tried as the new talk key.
    func record(_ event: NSEvent) -> NSEvent? {
        if event.type == .flagsChanged {
            engine.heldModifiers = TalkKey.carbonModifiers(event.modifierFlags)
            return event
        }
        guard !event.isARepeat else { return nil }
        if event.keyCode == 53, TalkKey.carbonModifiers(event.modifierFlags) == 0 {  // kVK_Escape
            engine.cancelRecordingKey()
        } else {
            engine.recordedKey(TalkKey(event: event))
        }
        return nil
    }

    /// Opens the shortcut step, waiting for a new talk key (the menu's Change Talk Key…).
    static func changeTalkKey(engine: Engine) {
        show(engine: engine, at: .shortcut)
        engine.beginRecordingKey()
    }

    /// Back to the front after a permission is allowed in System Settings, or once every try-it command ran.
    func comeForward() {
        guard window.isVisible else { return }
        let after: Double = flow.step == .tryIt ? 1.2 : 0.2
        DispatchQueue.main.asyncAfter(deadline: .now() + after) { [weak self] in
            guard let self, self.window.isVisible else { return }
            NSApp.activate()
            self.window.makeKeyAndOrderFront(nil)
        }
    }

    // MARK: Moving between steps

    func next() {
        guard let next = SetupStep(rawValue: flow.step.rawValue + 1) else { finish(); return }
        go(next)
    }

    func back() {
        if let back = SetupStep(rawValue: flow.step.rawValue - 1) { go(back) }
    }

    func go(_ step: SetupStep) {
        let from = flow.step
        withAnimation(.smooth(duration: 0.32)) {
            flow.forward = step.rawValue >= from.rawValue
            flow.step = step
        }
        entered(step, from: from)
    }

    /// Turns on what the step needs.
    func entered(_ step: SetupStep, from: SetupStep?) {
        if from == .shortcut, step != .shortcut { engine.cancelRecordingKey() }
        if from == .micTest, step != .micTest {
            engine.endMicTest(keep: false)
            engine.collectLevels = false
        }
        switch step {
        case .welcome, .permissions:
            engine.checkPermissions()
        case .models:
            engine.prepareSpeech()
            engine.loadCommandModel()
        case .micTest:
            engine.setTalkKeys(false)  // so pressing the talk key doesn't start a command mid-test
            engine.levels = []
            engine.collectLevels = true
            engine.micTest = .waiting
            engine.startMicTest()
        case .shortcut, .tryIt:
            try? engine.startMicrophone()
            engine.setTalkKeys(true)
            engine.setWakeWord(engine.wakeWord)  // what the switch shows is what runs
        }
    }

    func setWakeWord(_ on: Bool) { engine.setWakeWord(on) }

    /// Done: setup is finished, open at login as chosen, and everything listens.
    func finish() {
        engine.settings.setupDone = true
        try? engine.settings.save()
        engine.setOpenAtLogin(flow.openAtLogin)
        window.performClose(nil)
    }

    func windowWillClose(_ notification: Notification) {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
        engine.endMicTest(keep: false)
        engine.collectLevels = false
        engine.cancelRecordingKey()
        // Closed early too: listen once the permissions allow it; setup can be opened again from the menu.
        engine.wantsListening = true
        if engine.listening { engine.setTalkKeys(true) } else { engine.startListening() }
    }
}

/// The live window's content: the setup views with the engine's state and the flow's step.
@available(macOS 26.0, *)
struct SetupRoot: View {
    let engine: Engine
    let flow: SetupFlow
    let setup: SetupWindow
    let buttonsCenter: CGFloat

    var body: some View {
        SetupWindowView(state: state, actions: actions, chrome: false, buttonsCenter: buttonsCenter)
            .ignoresSafeArea()
    }

    var state: SetupState {
        var s = SetupState()
        s.step = flow.step
        s.forward = flow.forward
        s.microphone = engine.microphone
        s.appControl = engine.appControl
        s.menuBarIcon = engine.menuBarIcon
        s.speech = engine.speech
        s.commandModel = engine.commandModel
        s.modelSize = engine.modelSize
        s.modelBuiltIn = engine.modelBuiltIn
        s.levels = engine.levels
        s.micTest = engine.micTest
        s.micName = engine.micName
        s.talkKeyDown = engine.talkKeyDown
        s.talkKeyWorks = engine.talkKeyWorks
        s.talkKeyTaken = engine.talkKeyTaken
        s.talkKey = engine.talkKey
        s.recordingKey = engine.recordingKey
        s.keyProblem = engine.keyProblem
        s.heldModifiers = engine.heldModifiers
        s.wakeWord = engine.wakeWord
        s.tried = engine.tried
        s.lastDid = engine.lastDid
        s.openAtLogin = flow.openAtLogin
        return s
    }

    var actions: SetupActions {
        var a = SetupActions()
        a.next = { setup.next() }
        a.back = { setup.back() }
        a.allowMicrophone = { engine.allowMicrophone() }
        a.allowAppControl = { engine.allowAppControl() }
        a.showMenuBarSettings = { Engine.openSettings("com.apple.ControlCenter-Settings.extension") }
        a.openSoundSettings = { Engine.openSettings("com.apple.Sound-Settings.extension") }
        a.retryMicTest = { engine.retryMicTest() }
        a.setWakeWord = { setup.setWakeWord($0) }
        a.setOpenAtLogin = { flow.openAtLogin = $0 }
        a.changeTalkKey = { engine.beginRecordingKey() }
        a.cancelTalkKeyChange = { engine.cancelRecordingKey() }
        return a
    }
}
