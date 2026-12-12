// Numbered badges over everything clickable in the front window (DECISIONS.md D-018), like Voice Control's
// "show numbers". A see-through panel that never takes clicks or focus; it goes away after a click by number,
// "hide numbers", or a minute.

import AppKit

@MainActor
public final class NumberOverlay {
    public static let shared = NumberOverlay()
    /// Set by `tellmac listen`: only a running TellMac can keep badges on screen. `tellmac run` lists them instead.
    public static var enabled = false

    var panel: NSPanel?
    var timer: Timer?
    public var isShowing: Bool { panel != nil }

    public func show(_ targets: [Clicking.Target], seconds: TimeInterval = 60) {
        hide()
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
            let text = NSAttributedString(string: "\(i + 1)", attributes: [
                .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .bold), .foregroundColor: NSColor.white,
            ])
            let size = text.size()
            let w = max(18, ceil(size.width) + 8), h: CGFloat = 16
            // Accessibility frames start at the top left of the main screen, going down; AppKit's at the bottom left, going up.
            let top = mainHeight - t.frame.minY - area.minY
            let badge = NSView(frame: NSRect(x: t.frame.minX - area.minX, y: top - h, width: w, height: h))
            badge.wantsLayer = true
            badge.layer?.backgroundColor = NSColor.systemBlue.withAlphaComponent(0.92).cgColor
            badge.layer?.cornerRadius = 4
            badge.layer?.borderColor = NSColor.white.withAlphaComponent(0.8).cgColor
            badge.layer?.borderWidth = 1
            let label = NSTextField(labelWithAttributedString: text)
            label.frame = NSRect(x: (w - ceil(size.width)) / 2, y: (h - ceil(size.height)) / 2, width: ceil(size.width), height: ceil(size.height))
            badge.addSubview(label)
            view.addSubview(badge)
        }
        p.contentView = view
        p.orderFrontRegardless()
        panel = p
        timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: false) { _ in
            MainActor.assumeIsolated { NumberOverlay.shared.hide() }
        }
    }

    public func hide() {
        timer?.invalidate()
        timer = nil
        panel?.orderOut(nil)
        panel = nil
    }
}
