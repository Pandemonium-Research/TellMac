// TellMac.app in the menu bar (DECISIONS.md D-023). It runs the same listening session as `tellmac listen`
// (TellMacListen): hold ⌥Space and speak, or say "Hey Mac, …". The menu shows whether TellMac is ready,
// and turns on "Hey Mac", conversation mode and Pause. Pause turns the microphone off.
//
// The session's progress lines go to standard output, which nothing keeps when the app is opened from
// Finder, so speech that isn't a command is still never written anywhere (D-014).

import AppKit
import TellMacCore
import TellMacListen

@available(macOS 26.0, *)
@MainActor
final class MenuBar: NSObject, NSMenuDelegate {
    enum State: Equatable {
        case starting
        case needsAppControl
        case needsMicrophone
        case ready
        case paused
        case failed(String)
    }

    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()
    var settings = Settings.load()
    var session: ListenSession?
    var state = State.starting { didSet { refresh() } }
    var permissionTimer: Timer?
    var levelTimer: Timer?
    /// macOS's own App control alert is shown once; after that the menu opens System Settings directly.
    var askedForAppControl = false

    override init() {
        super.init()
        if let button = statusItem.button {
            button.image = Self.icon()
            button.setAccessibilityLabel("TellMac")
        }
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        refresh()
    }

    /// The brand's menu-bar mark (docs/brand/MenuBarIconTemplate.png): a template, so macOS tints it.
    static func icon() -> NSImage? {
        let image = Bundle.main.image(forResource: "MenuBarIconTemplate")
            ?? NSImage(systemSymbolName: "quote.opening", accessibilityDescription: "TellMac")
        image?.size = NSSize(width: 18, height: 18)
        image?.isTemplate = true
        return image
    }

    // MARK: Starting

    /// Listens once App control (Accessibility) is allowed; until then the menu says what's missing.
    /// The first time, macOS's alert adds TellMac to the Accessibility list and offers to open System Settings.
    func start() {
        let prompt = !askedForAppControl
        askedForAppControl = true
        guard AX.isTrusted(prompt: prompt) else {
            state = .needsAppControl
            waitForAppControl()
            return
        }
        state = .starting
        Task { await self.startSession() }
    }

    func waitForAppControl() {
        permissionTimer?.invalidate()
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            MainActor.assumeIsolated {
                guard let me = MenuBar.shared, AX.isTrusted(prompt: false) else { return }
                me.permissionTimer?.invalidate()
                me.permissionTimer = nil
                me.start()
            }
        }
    }

    func startSession() async {
        do {
            let catalog = try Catalog.bundled()
            let session = ListenSession(catalog: catalog, dryRun: false, usePanel: true)
            ListenSession.current = session
            session.onStopListening = { MenuBar.shared?.pause() }
            self.session = session
            // The pill's wave follows the microphone (D-017).
            levelTimer?.invalidate()
            levelTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 20, repeats: true) { _ in
                MainActor.assumeIsolated { NotchPanel.shared.setLevel(session.listener.loudness) }
            }
            try await session.listener.prepare()  // asks for the microphone the first time
            try session.listener.startMicrophone()
            try session.registerHotKey()
            if settings.wakeWord { try session.startWake() }
            session.loadCommandModel()
            state = .ready
        } catch ListenerError.microphoneNotAllowed {
            state = .needsMicrophone
        } catch {
            state = .failed("\(error)")
        }
    }

    // MARK: Actions

    @objc func allowAppControl() { Self.openSettings("Privacy_Accessibility") }

    @objc func openMicrophoneSettings() { Self.openSettings("Privacy_Microphone") }

    static func openSettings(_ anchor: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc func tryAgain() { start() }

    @objc func toggleWakeWord() {
        settings.wakeWord.toggle()
        try? settings.save()
        guard state == .ready, let session else { refresh(); return }
        if settings.wakeWord {
            do { try session.startWake() } catch { state = .failed("\(error)") }
        } else {
            session.stopWake()
        }
        refresh()
    }

    @objc func toggleConversation() {
        session?.toggleConversation()
        refresh()
    }

    @objc func togglePause() {
        if state == .paused { resume() } else { pause() }
    }

    func pause() {
        guard state == .ready, let session else { return }
        session.pause()
        state = .paused
    }

    func resume() {
        guard state == .paused, let session else { return }
        do {
            try session.resume(wake: settings.wakeWord)
            state = .ready
        } catch {
            state = .failed("\(error)")
        }
    }

    @objc func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)  // the icon, name, version, and the tagline (Info.plist)
    }

    @objc func quit() { NSApp.terminate(nil) }

    // MARK: The menu

    func menuNeedsUpdate(_ menu: NSMenu) { rebuild() }

    /// The menu-bar icon dims while TellMac isn't listening; the menu is rebuilt each time it opens.
    func refresh() {
        statusItem.button?.appearsDisabled = state != .ready
        statusItem.button?.toolTip = "TellMac: " + status.title
        rebuild()
    }

    /// Signal, the brand's one accent (docs/brand): what needs you, and the listening colour.
    static let signal = NSColor(srgbRed: 1, green: 0x9F / 255, blue: 0x0A / 255, alpha: 1)

    /// The status line. Its dot: green when ready, Signal when TellMac needs you or listens to everything.
    var status: (title: String, detail: String, dot: NSColor) {
        switch state {
        case .starting:
            return ("Getting ready…", "Preparing the microphone and speech recognition", .systemGray)
        case .needsAppControl:
            return ("App control is off", "TellMac needs it to press, type and arrange windows", Self.signal)
        case .needsMicrophone:
            return ("The microphone is off", "Allow TellMac in Privacy & Security → Microphone", Self.signal)
        case .ready:
            if session?.conversationOn == true { return ("Listening to everything", "Say “that's all” to stop", Self.signal) }
            let how = settings.wakeWord ? "Hold ⌥Space, or say “Hey Mac, …”" : "Hold ⌥Space and speak"
            let model = session?.modelReady == false ? " · loading the command model" : ""
            return ("Ready", how + model, .systemGreen)
        case .paused:
            return ("Paused", "The microphone is off", .systemGray)
        case .failed(let why):
            return ("Can't listen", why, .systemRed)
        }
    }

    func rebuild() {
        menu.removeAllItems()

        let s = status
        let header = NSMenuItem(title: s.title, action: nil, keyEquivalent: "")
        header.subtitle = s.detail
        header.image = Self.dot(s.dot)
        header.isEnabled = false
        menu.addItem(header)

        switch state {
        case .needsAppControl:
            menu.addItem(item("Allow App Control…", #selector(allowAppControl)))
        case .needsMicrophone:
            menu.addItem(item("Open Microphone Settings…", #selector(openMicrophoneSettings)))
            menu.addItem(item("Try Again", #selector(tryAgain)))
        case .failed:
            menu.addItem(item("Try Again", #selector(tryAgain)))
        default:
            break
        }

        menu.addItem(.separator())
        let listening = state == .ready
        let wake = item("Listen for “Hey Mac”", #selector(toggleWakeWord))
        wake.state = settings.wakeWord ? .on : .off
        wake.isEnabled = listening || state == .paused || state == .needsAppControl
        menu.addItem(wake)
        let conversation = item("Conversation Mode", #selector(toggleConversation), key: " ", modifiers: [.option, .shift])
        conversation.state = session?.conversationOn == true ? .on : .off
        conversation.isEnabled = listening
        menu.addItem(conversation)

        menu.addItem(.separator())
        let pause = item(state == .paused ? "Resume Listening" : "Pause Listening", #selector(togglePause))
        pause.isEnabled = state == .ready || state == .paused
        menu.addItem(pause)

        menu.addItem(.separator())
        menu.addItem(item("About TellMac", #selector(showAbout)))
        menu.addItem(item("Quit TellMac", #selector(quit), key: "q", modifiers: [.command]))
    }

    func item(_ title: String, _ action: Selector, key: String = "", modifiers: NSEvent.ModifierFlags = []) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = self
        return item
    }

    /// A small coloured dot for the status line.
    static func dot(_ color: NSColor) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 8, weight: .regular).applying(.init(paletteColors: [color]))
        return NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)?.withSymbolConfiguration(config)
    }

    static var shared: MenuBar?
}
