// TellMac.app in the menu bar (DECISIONS.md D-023). It shows the shared engine's state: hold the talk key
// (⌥Space unless changed, D-027) and speak, or say "Hey Mac, …". The menu turns on "Hey Mac", conversation
// mode and Pause (which turns the microphone off), changes the talk key, and opens the setup window (D-019)
// when something needs you.
//
// The session's progress lines go to standard output, which nothing keeps when the app is opened from
// Finder, so speech that isn't a command is still never written anywhere (D-014).

import AppKit
import TellMacCore
import TellMacListen

@available(macOS 26.0, *)
@MainActor
final class MenuBar: NSObject, NSMenuDelegate {
    let engine: Engine
    let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    let menu = NSMenu()

    init(engine: Engine) {
        self.engine = engine
        super.init()
        if let button = statusItem.button {
            button.image = Self.icon()
            button.setAccessibilityLabel("TellMac")
        }
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
        engine.menuBarIconShowing = { [weak self] in self?.iconShowing ?? false }
        engine.onTick = { [weak self] in self?.refreshIcon() }
        refreshIcon()
    }

    /// The brand's menu-bar mark (docs/brand/MenuBarIconTemplate.png): a template, so macOS tints it.
    static func icon() -> NSImage? {
        let image = Bundle.main.image(forResource: "MenuBarIconTemplate")
            ?? NSImage(systemSymbolName: "quote.opening", accessibilityDescription: "TellMac")
        image?.size = NSSize(width: 18, height: 18)
        image?.isTemplate = true
        return image
    }

    /// Whether the icon is on screen: macOS 26 hides it until it's allowed in System Settings → Menu Bar,
    /// and a notch can hide it when the menu bar is full.
    var iconShowing: Bool {
        guard let window = statusItem.button?.window, window.occlusionState.contains(.visible) else { return false }
        return NSScreen.screens.contains { $0.frame.intersects(window.frame) }
    }

    /// The icon dims while TellMac isn't listening.
    func refreshIcon() {
        let dim = !engine.listening
        if statusItem.button?.appearsDisabled != dim { statusItem.button?.appearsDisabled = dim }
        statusItem.button?.toolTip = "TellMac: " + status.title
    }

    // MARK: Actions

    @objc func openSetup() {
        let needsPermission = engine.microphone != .allowed || engine.appControl != .allowed
        SetupWindow.show(engine: engine, at: needsPermission ? .permissions : (engine.settings.setupDone ? .welcome : nil))
    }

    @objc func tryAgain() { engine.tryAgain() }

    @objc func changeTalkKey() { SetupWindow.changeTalkKey(engine: engine) }

    @objc func toggleWakeWord() { engine.setWakeWord(!engine.settings.wakeWord) }

    @objc func toggleConversation() { engine.session?.toggleConversation() }

    @objc func togglePause() {
        if engine.paused { engine.resume() } else { engine.pause() }
        refreshIcon()
    }

    @objc func showAbout() {
        NSApp.activate()
        NSApp.orderFrontStandardAboutPanel(nil)  // the icon, name, version, and the tagline (Info.plist)
    }

    @objc func quit() { NSApp.terminate(nil) }

    // MARK: The menu

    func menuNeedsUpdate(_ menu: NSMenu) { rebuild() }

    /// Signal, the brand's one accent (docs/brand): what needs you, and the listening colour.
    static let signal = NSColor(srgbRed: 1, green: 0x9F / 255, blue: 0x0A / 255, alpha: 1)

    /// The status line, with a fix when something needs you. Its dot: green when ready, Signal when
    /// TellMac needs you or listens to everything, grey when paused or getting ready, red when it can't listen.
    var status: (title: String, detail: String, dot: NSColor, fix: String?) {
        if let failure = engine.failure { return ("Can't listen", failure, .systemRed, nil) }
        if engine.paused { return ("Paused", "The microphone is off", .systemGray, nil) }
        if engine.microphone != .allowed { return ("The microphone is off", "TellMac can't hear you until it's allowed", Self.signal, "Allow the Microphone…") }
        if engine.appControl != .allowed { return ("App control is off", "TellMac needs it to press, type and arrange windows", Self.signal, "Allow App Control…") }
        if !engine.settings.setupDone, !engine.listening { return ("Finish setting up", "About 2 minutes", Self.signal, "Continue Setup…") }
        if !engine.listening { return ("Getting ready…", "Preparing the microphone and speech recognition", .systemGray, nil) }
        if engine.session?.conversationOn == true { return ("Listening to everything", "Say “that's all” to stop", Self.signal, nil) }
        if engine.talkKeyTaken {
            return ("\(engine.talkKey.text) is taken", engine.settings.wakeWord ? "Another app is using it; “Hey Mac” still works" : "Another app is using it", Self.signal, nil)
        }
        let how = engine.settings.wakeWord ? "Hold \(engine.talkKey.text), or say “Hey Mac, …”" : "Hold \(engine.talkKey.text) and speak"
        let model = engine.commandModel == .loading ? " · loading the command model" : ""
        return ("Ready", how + model, .systemGreen, nil)
    }

    func rebuild() {
        menu.removeAllItems()

        let s = status
        let header = NSMenuItem(title: s.title, action: nil, keyEquivalent: "")
        header.subtitle = s.detail
        header.image = Self.dot(s.dot)
        header.isEnabled = false
        menu.addItem(header)
        if let fix = s.fix { menu.addItem(item(fix, #selector(openSetup))) }
        if engine.failure != nil { menu.addItem(item("Try Again", #selector(tryAgain))) }

        menu.addItem(.separator())
        let wake = item("Listen for “Hey Mac”", #selector(toggleWakeWord))
        wake.state = engine.settings.wakeWord ? .on : .off
        menu.addItem(wake)
        let conversationKey = engine.talkKey.conversationMenuKey
        let conversation = item("Conversation Mode", #selector(toggleConversation), key: conversationKey?.key ?? "",
                                modifiers: conversationKey?.modifiers ?? [])
        conversation.state = engine.session?.conversationOn == true ? .on : .off
        conversation.isEnabled = engine.listening
        menu.addItem(conversation)

        menu.addItem(.separator())
        let pause = item(engine.paused ? "Resume Listening" : "Pause Listening", #selector(togglePause))
        pause.isEnabled = engine.listening || engine.paused
        menu.addItem(pause)

        menu.addItem(.separator())
        menu.addItem(item("Change Talk Key…", #selector(changeTalkKey)))
        menu.addItem(item("Set Up TellMac…", #selector(openSetup)))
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
