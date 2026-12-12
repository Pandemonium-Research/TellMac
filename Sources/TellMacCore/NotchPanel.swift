// A small Dynamic-Island-style panel at the top centre of the screen (DECISIONS.md D-014): shows when
// TellMac is listening, what it heard and what it did, and asks before confirm-level commands.
// It never takes keyboard focus, so typing keeps going to the app in front. It shows on every desktop,
// including full-screen apps. Confirming is a click on Run, or ⌥Return; ⌥Esc or Cancel cancels; voice
// never confirms (D-007). The ⌥Return / ⌥Esc keys are taken only while a question is open.

import AppKit
import Carbon.HIToolbox

public enum PanelState: Sendable {
    case listening
    /// Conversation mode is on (D-015): shown as a lasting pill with a Stop button.
    case conversation(String)
    /// Listening with your own words, e.g. after a wake word.
    case prompt(title: String, detail: String)
    case working(String)
    case done(heard: String, did: String)
    case nothing(heard: String, why: String)
    case error(String)
}

/// A window that never becomes key or main, so it can't take focus from the app in front.
final class NoFocusPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Buttons that act on the first click, without the panel having to be focused first.
final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@MainActor
public final class NotchPanel: NSObject {
    public static let shared = NotchPanel()

    let panel: NoFocusPanel
    let island = NSView()
    let dot = NSView()
    let title = NSTextField(labelWithString: "")
    let detail = NSTextField(labelWithString: "")
    let runButton = FirstClickButton(title: "Run  ⌥↩", target: nil, action: nil)
    let cancelButton = FirstClickButton(title: "Cancel  ⌥⎋", target: nil, action: nil)
    let stopButton = FirstClickButton(title: "Stop", target: nil, action: nil)
    /// Called when Stop is clicked on the conversation pill.
    public var onStop: (@MainActor () -> Void)?
    /// While conversation mode is on, the pill the panel returns to instead of hiding.
    var conversationDetail: String?
    var hideWork: DispatchWorkItem?
    var decision: Bool?
    /// How the last question was answered: "Run button", "⌥Return", "Cancel button", "⌥Esc" or "timeout".
    public private(set) var lastAnswer = ""
    var hotKeys: [EventHotKeyRef] = []
    var handlerInstalled = false

    /// Whether the panel can be shown (there is a screen).
    public var isAvailable: Bool { NSScreen.screens.first != nil }

    override init() {
        panel = NoFocusPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        super.init()
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovable = false

        island.wantsLayer = true
        island.layer?.backgroundColor = NSColor.black.cgColor
        island.layer?.cornerCurve = .continuous
        panel.contentView = island

        dot.wantsLayer = true
        dot.layer?.cornerRadius = 5
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        title.textColor = .white
        title.lineBreakMode = .byTruncatingTail
        detail.font = .systemFont(ofSize: 11.5)
        detail.textColor = NSColor(white: 0.72, alpha: 1)
        detail.lineBreakMode = .byTruncatingTail
        for b in [runButton, cancelButton] {
            b.bezelStyle = .rounded
            b.controlSize = .small
            b.target = self
        }
        runButton.action = #selector(runClicked)
        cancelButton.action = #selector(cancelClicked)
        stopButton.bezelStyle = .rounded
        stopButton.controlSize = .small
        stopButton.target = self
        stopButton.action = #selector(stopClicked)
        stopButton.isHidden = true
        runButton.keyEquivalent = ""
        for v in [dot, title, detail, runButton, cancelButton, stopButton] as [NSView] { island.addSubview(v) }
    }

    // MARK: Layout

    struct Geometry { let screen: NSRect; let notchHeight: CGFloat; let notchWidth: CGFloat }

    func geometry() -> Geometry? {
        guard let screen = NSScreen.screens.first else { return nil }
        let top = screen.safeAreaInsets.top
        var notchWidth: CGFloat = 0
        if top > 0, let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            notchWidth = screen.frame.width - left.width - right.width
        }
        return Geometry(screen: screen.frame, notchHeight: top, notchWidth: notchWidth)
    }

    /// The panel hangs from the notch, as wide as its content; on a Mac without a notch it floats below the menu bar.
    func layout(contentHeight: CGFloat, width: CGFloat) {
        guard let g = geometry() else { return }
        let hasNotch = g.notchHeight > 0
        let w = max(width, g.notchWidth + 40)
        let h = (hasNotch ? g.notchHeight : 0) + contentHeight
        let y = hasNotch ? g.screen.maxY - h : g.screen.maxY - 30 - h
        panel.setFrame(NSRect(x: g.screen.midX - w / 2, y: y, width: w, height: h), display: true)
        island.frame = NSRect(x: 0, y: 0, width: w, height: h)
        island.layer?.cornerRadius = 18
        island.layer?.maskedCorners = hasNotch ? [.layerMinXMinYCorner, .layerMaxXMinYCorner] : [.layerMinXMinYCorner, .layerMaxXMinYCorner, .layerMinXMaxYCorner, .layerMaxXMaxYCorner]

        // Content sits below the notch.
        let pad: CGFloat = 16
        let textX = pad + 20
        let buttons = !runButton.isHidden
        let rowTop = contentHeight - 8
        dot.frame = NSRect(x: pad, y: rowTop - 15, width: 10, height: 10)
        title.frame = NSRect(x: textX, y: rowTop - 20, width: w - textX - pad, height: 18)
        detail.frame = NSRect(x: textX, y: rowTop - 38, width: w - textX - pad, height: 16)
        if !stopButton.isHidden {
            stopButton.sizeToFit()
            stopButton.frame.origin = NSPoint(x: w - pad - stopButton.frame.width, y: (contentHeight - stopButton.frame.height) / 2 - 2)
            title.frame.size.width = stopButton.frame.minX - textX - 8
            detail.frame.size.width = stopButton.frame.minX - textX - 8
        }
        if buttons {
            cancelButton.sizeToFit(); runButton.sizeToFit()
            let by: CGFloat = 8
            runButton.frame.origin = NSPoint(x: w - pad - runButton.frame.width, y: by)
            cancelButton.frame.origin = NSPoint(x: runButton.frame.minX - 8 - cancelButton.frame.width, y: by)
        }
    }

    // MARK: States

    public func show(_ state: PanelState) {
        hideWork?.cancel()
        runButton.isHidden = true
        cancelButton.isHidden = true
        stopButton.isHidden = true
        dot.layer?.removeAllAnimations()
        var autoHide: Double? = nil
        switch state {
        case .conversation(let d):
            set(dot: .systemPurple, title: conversationTitle, detail: d)
            pulse()
            stopButton.isHidden = false
        case .listening:
            set(dot: .systemOrange, title: "Listening…", detail: "Let go of ⌥Space when you're done")
            pulse()
        case .prompt(let t, let d):
            set(dot: .systemOrange, title: t, detail: d)
            pulse()
            autoHide = 7
        case .working(let text):
            set(dot: .systemBlue, title: text.isEmpty ? "…" : "“\(text)”", detail: "Working it out…")
        case .done(let heard, let did):
            set(dot: .systemGreen, title: heard.isEmpty ? "TellMac" : "“\(heard)”", detail: did)
            // Longer for an answer to read (a sentence), shorter for "Opened Safari."-style confirmations.
            autoHide = did.count > 40 || did.contains("%") ? 7 : 3
        case .nothing(let heard, let why):
            set(dot: .systemGray, title: heard.isEmpty ? "Didn't catch that" : "“\(heard)”", detail: why)
            autoHide = 3
        case .error(let text):
            set(dot: .systemRed, title: "Something went wrong", detail: text)
            autoHide = 4
        }
        layout(contentHeight: 50, width: width(for: [title.stringValue, detail.stringValue]))
        present()
        if let seconds = autoHide { scheduleHide(after: seconds) }
    }

    var conversationTitle = "Listening to everything"

    /// Turns the lasting pill on (with its text) or off: conversation mode, or typing mode with its own title.
    public func setConversation(_ detail: String?, title: String = "Listening to everything") {
        conversationDetail = detail
        conversationTitle = title
        if let detail { show(.conversation(detail)) } else { hide() }
    }

    public func hide() {
        hideWork?.cancel()
        if let detail = conversationDetail { show(.conversation(detail)); return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.18
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            MainActor.assumeIsolated { self?.panel.orderOut(nil) }
        })
    }

    func set(dot color: NSColor, title t: String, detail d: String) {
        dot.layer?.backgroundColor = color.cgColor
        title.stringValue = t
        detail.stringValue = d
    }

    func width(for lines: [String]) -> CGFloat {
        let widest = lines.map { ($0 as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold)]).width }.max() ?? 0
        return min(560, max(320, widest + 70))
    }

    func present() {
        if !panel.isVisible {
            panel.alphaValue = 0
            panel.orderFrontRegardless()
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            panel.animator().alphaValue = 1
        }
    }

    func pulse() {
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = 1
        a.toValue = 0.3
        a.duration = 0.6
        a.autoreverses = true
        a.repeatCount = .infinity
        dot.layer?.add(a, forKey: "pulse")
    }

    func scheduleHide(after seconds: Double) {
        let work = DispatchWorkItem { [weak self] in MainActor.assumeIsolated { self?.hide() } }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    // MARK: Confirming (only Confirmation.askOnPanel calls this)

    /// Shows the question and waits for a click on Run / Cancel, ⌥Return / ⌥Esc, or the timeout.
    /// True only for a click on Run or ⌥Return.
    func askToConfirm(_ question: String, _ what: String, timeout: TimeInterval) -> Bool {
        hideWork?.cancel()
        dot.layer?.removeAllAnimations()
        decision = nil
        lastAnswer = "timeout"
        stopButton.isHidden = true
        runButton.isHidden = false
        cancelButton.isHidden = false
        let deadline = Date().addingTimeInterval(timeout)
        func refresh() {
            let left = max(0, Int(deadline.timeIntervalSinceNow.rounded(.up)))
            set(dot: .systemYellow, title: question, detail: "\(what) · cancels in \(left) s")
        }
        refresh()
        layout(contentHeight: 84, width: max(400, width(for: [title.stringValue, detail.stringValue])))
        present()
        registerConfirmKeys()
        defer { unregisterConfirmKeys() }
        var lastShown = -1
        while decision == nil, Date() < deadline {
            if let event = NSApp.nextEvent(matching: .any, until: Date().addingTimeInterval(0.05), inMode: .default, dequeue: true) {
                NSApp.sendEvent(event)
            }
            let left = Int(deadline.timeIntervalSinceNow.rounded(.up))
            if left != lastShown { lastShown = left; refresh() }
        }
        let confirmed = decision == true
        runButton.isHidden = true
        cancelButton.isHidden = true
        return confirmed
    }

    @objc func stopClicked() { onStop?() }
    @objc func runClicked() { lastAnswer = "Run button"; decision = true }
    @objc func cancelClicked() { lastAnswer = "Cancel button"; decision = false }

    static let signature = OSType(0x544D_4350)  // "TMCP": TellMac confirm panel

    func registerConfirmKeys() {
        if !handlerInstalled {
            var types = [EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))]
            let handler: EventHandlerUPP = { _, event, _ in
                guard let event else { return OSStatus(eventNotHandledErr) }
                var id = EventHotKeyID()
                GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                  MemoryLayout<EventHotKeyID>.size, nil, &id)
                guard id.signature == NotchPanel.signature else { return OSStatus(eventNotHandledErr) }
                MainActor.assumeIsolated {
                    NotchPanel.shared.lastAnswer = id.id == 1 ? "⌥Return" : "⌥Esc"
                    NotchPanel.shared.decision = id.id == 1
                }
                return noErr
            }
            InstallEventHandler(GetApplicationEventTarget(), handler, 1, &types, nil, nil)
            handlerInstalled = true
        }
        for (n, key) in [(UInt32(1), kVK_Return), (UInt32(2), kVK_Escape)] {
            var ref: EventHotKeyRef?
            if RegisterEventHotKey(UInt32(key), UInt32(optionKey), EventHotKeyID(signature: Self.signature, id: n),
                                   GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
                hotKeys.append(ref)
            }
        }
    }

    func unregisterConfirmKeys() {
        for ref in hotKeys { UnregisterEventHotKey(ref) }
        hotKeys = []
    }
}

extension Confirmation {
    /// Asks on TellMac's panel. A click on Run or ⌥Return confirms; Cancel, ⌥Esc or `timeout` seconds
    /// of nothing cancels. Speech can't reach this (D-007).
    @MainActor
    public static func askOnPanel(commandID: String, question: String, what: String, timeout: TimeInterval = 10) -> Confirmation? {
        guard NotchPanel.shared.isAvailable, NotchPanel.shared.askToConfirm(question, what, timeout: timeout) else { return nil }
        return Confirmation(panelAnswerFor: commandID)
    }
}
