// Numbered badges over everything clickable in the front window (DECISIONS.md D-018), like Voice Control's
// "show numbers". A see-through panel that never takes clicks or focus. The badges belong to the app they
// were made for: they go away as soon as another app comes in front or that app quits, after any click,
// on "hide numbers", when conversation mode ends, or after a minute.

import AppKit

/// One numbered badge. It draws its own number, so a wide number ("128") is never cut short.
final class BadgeView: NSView {
    let text: NSAttributedString

    init(number: Int, at topLeft: NSPoint) {
        text = NSAttributedString(string: "\(number)", attributes: [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.white,
        ])
        let size = text.size()
        let w = max(18, ceil(size.width) + 10), h: CGFloat = 16
        super.init(frame: NSRect(x: topLeft.x, y: topLeft.y - h, width: w, height: h))
    }

    required init?(coder: NSCoder) { nil }

    override func draw(_ dirtyRect: NSRect) {
        let shape = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 4, yRadius: 4)
        NSColor.systemBlue.withAlphaComponent(0.94).setFill()
        shape.fill()
        NSColor.white.withAlphaComponent(0.85).setStroke()
        shape.lineWidth = 1
        shape.stroke()
        let s = text.size()
        text.draw(at: NSPoint(x: (bounds.width - s.width) / 2, y: (bounds.height - s.height) / 2))
    }
}

@MainActor
public final class NumberOverlay {
    public static let shared = NumberOverlay()
    /// Set by `tellmac listen`: only a running TellMac can keep badges on screen. `tellmac run` lists them instead.
    public static var enabled = false

    var panel: NSPanel?
    var timer: Timer?
    /// The app the badges were made for, and the watch for another app coming in front or it quitting.
    var owner: pid_t = 0
    var watchers: [NSObjectProtocol] = []
    public var isShowing: Bool { panel != nil }

    public func show(_ targets: [Clicking.Target], for app: pid_t, seconds: TimeInterval = 60) {
        removeBadges()  // not hide(): that also forgets the numbers, which were just made (T-019)
        guard let main = NSScreen.screens.first else { return }
        let mainHeight = main.frame.height
        let area = NSScreen.screens.reduce(NSRect.null) { $0.union($1.frame) }
        let p = NSPanel(contentRect: area, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.ignoresMouseEvents = true
        p.level = .statusBar
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        let view = NSView(frame: NSRect(origin: .zero, size: area.size))
        for (i, t) in targets.enumerated() {
            // Accessibility frames start at the top left of the main screen, going down; AppKit's at the bottom left, going up.
            let top = mainHeight - t.frame.minY - area.minY
            view.addSubview(BadgeView(number: i + 1, at: NSPoint(x: t.frame.minX - area.minX, y: top)))
        }
        p.contentView = view
        p.orderFrontRegardless()
        panel = p
        owner = app
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in
            MainActor.assumeIsolated { NumberOverlay.shared.hide() }
        }
        // Numbers for one app mean nothing over another: hide them when another app comes in front or this one quits.
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            watchers.append(center.addObserver(forName: name, object: nil, queue: .main) { note in
                let pid = (note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
                let activated = note.name == NSWorkspace.didActivateApplicationNotification
                MainActor.assumeIsolated {
                    let overlay = NumberOverlay.shared
                    if activated ? pid != overlay.owner : pid == overlay.owner { overlay.hide() }
                }
            })
        }
    }

    /// Takes the badges away and forgets what the numbers pointed at.
    public func hide() {
        removeBadges()
        Clicking.numbered = []
    }

    func removeBadges() {
        timer?.invalidate()
        timer = nil
        for w in watchers { NSWorkspace.shared.notificationCenter.removeObserver(w) }
        watchers = []
        panel?.orderOut(nil)
        panel = nil
    }
}
