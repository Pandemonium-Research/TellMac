// Moving and resizing the front window through Accessibility, for layouts macOS's own
// Window menu doesn't have (thirds, bigger/smaller, next display). Halves, quarters, fill
// and centre use macOS's menu items instead (commands.json, kind "menu").

import AppKit
import ApplicationServices

public enum WindowOps {
    public static let all = [
        "left-third", "center-third", "right-third", "left-two-thirds", "right-two-thirds",
        "bigger", "smaller", "next-display",
    ]

    /// Where a window goes inside `area` (the screen without menu bar and Dock), in the same coordinates.
    public static func frame(_ op: String, window: CGRect, area: CGRect) -> CGRect? {
        let w = area.width, x = area.minX
        func column(_ start: CGFloat, _ width: CGFloat) -> CGRect {
            CGRect(x: x + (w * start).rounded(), y: area.minY, width: (w * width).rounded(), height: area.height)
        }
        switch op {
        case "left-half": return column(0, 0.5)
        case "right-half": return column(0.5, 0.5)
        case "left-third": return column(0, 1.0 / 3)
        case "center-third": return column(1.0 / 3, 1.0 / 3)
        case "right-third": return column(2.0 / 3, 1.0 / 3)
        case "left-two-thirds": return column(0, 2.0 / 3)
        case "right-two-thirds": return column(1.0 / 3, 2.0 / 3)
        case "bigger", "smaller":
            // 10% of the screen per step, around the window's centre, kept on screen.
            let step = (op == "bigger" ? 1 : -1) * 0.1
            let newW = min(area.width, max(200, window.width + area.width * step))
            let newH = min(area.height, max(150, window.height + area.height * step))
            var r = CGRect(x: window.midX - newW / 2, y: window.midY - newH / 2, width: newW, height: newH)
            r.origin.x = min(max(r.minX, area.minX), area.maxX - r.width)
            r.origin.y = min(max(r.minY, area.minY), area.maxY - r.height)
            return r.integral
        default: return nil
        }
    }

    @MainActor
    static func run(_ op: String, say: (String) -> Void) throws {
        guard let app = AX.frontApp() else { throw RunError.notFound("no app is in front") }
        let appElement = AX.application(app)
        guard let window = AX.element(appElement, kAXFocusedWindowAttribute) ?? AX.element(appElement, kAXMainWindowAttribute) else {
            throw RunError.notFound("\(app.localizedName ?? "the app in front") has no window to move")
        }
        guard let current = frame(of: window) else { throw RunError.failed("couldn't read the window's position") }
        let screens = NSScreen.screens.map { visibleArea(of: $0) }
        guard !screens.isEmpty else { throw RunError.failed("no screen found") }
        let center = CGPoint(x: current.midX, y: current.midY)
        let index = screens.firstIndex { $0.contains(center) } ?? 0

        let target: CGRect
        if op == "next-display" {
            guard screens.count > 1 else { throw RunError.notFound("there's only one display") }
            let from = screens[index], to = screens[(index + 1) % screens.count]
            // Keep the same relative place and size on the next display.
            let rx = (current.minX - from.minX) / from.width, ry = (current.minY - from.minY) / from.height
            let rw = current.width / from.width, rh = current.height / from.height
            target = CGRect(x: to.minX + rx * to.width, y: to.minY + ry * to.height,
                            width: min(to.width, rw * to.width), height: min(to.height, rh * to.height)).integral
        } else {
            guard let t = frame(op, window: current, area: screens[index]) else { throw RunError.notFound("unknown window move \(op)") }
            target = t
        }
        try setFrame(window, target)
        let result = frame(of: window) ?? target
        say("Moved the window to x \(Int(result.minX)), y \(Int(result.minY)), \(Int(result.width)) × \(Int(result.height)).")
    }

    /// Moves an app's front window to a layout on the screen it is on, without bringing it forward.
    @MainActor
    static func place(_ app: NSRunningApplication, _ op: String) throws {
        let element = AX.application(app)
        guard let window = AX.element(element, kAXFocusedWindowAttribute) ?? AX.element(element, kAXMainWindowAttribute),
              let current = frame(of: window) else {
            throw RunError.notFound("\(app.localizedName ?? "the app") has no window to move")
        }
        let screens = NSScreen.screens.map { visibleArea(of: $0) }
        let area = screens.first { $0.contains(CGPoint(x: current.midX, y: current.midY)) } ?? screens.first ?? .zero
        guard let target = frame(op, window: current, area: area) else { throw RunError.notFound("unknown window move \(op)") }
        try setFrame(window, target)
    }

    /// A screen's usable area in Accessibility coordinates (origin at the top left of the main screen, y down).
    @MainActor
    static func visibleArea(of screen: NSScreen) -> CGRect {
        let mainHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let v = screen.visibleFrame
        return CGRect(x: v.minX, y: mainHeight - v.maxY, width: v.width, height: v.height)
    }

    static func frame(of window: AXUIElement) -> CGRect? {
        guard let p = AX.value(window, kAXPositionAttribute), let s = AX.value(window, kAXSizeAttribute) else { return nil }
        var point = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &point), AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: point, size: size)
    }

    static func setFrame(_ window: AXUIElement, _ r: CGRect) throws {
        var origin = r.origin, size = r.size
        guard let p = AXValueCreate(.cgPoint, &origin), let s = AXValueCreate(.cgSize, &size) else { return }
        // Position, size, then position again: a window may refuse a size that doesn't fit where it is.
        let e1 = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p)
        let e2 = AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, s)
        let e3 = AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, p)
        if e1 != .success && e2 != .success && e3 != .success {
            throw RunError.failed("the window can't be moved (AXError \(e2.rawValue))")
        }
    }
}
