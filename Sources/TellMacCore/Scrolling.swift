// "Scroll down", "scroll to the top" (T-022): scrolls what's in the middle of the front window.
// Through Accessibility first (the scroll area's page actions, or its scroll bar), so nothing depends on the
// pointer; a scroll-wheel event at the window's middle only if neither is there, and then only when that
// spot really belongs to the app in front.

import AppKit
import ApplicationServices

enum Scrolling {
    static func scroll(_ op: String, app: NSRunningApplication) throws {
        guard let window = AX.frontWindow(AX.application(app)), let frame = Clicking.frame(window) else {
            throw RunError.notFound("\(app.localizedName ?? "the app") has no window to scroll")
        }
        let middle = CGPoint(x: frame.midX, y: frame.midY)
        var hit: AXUIElement?
        AXUIElementCopyElementAtPosition(AX.application(app), Float(middle.x), Float(middle.y), &hit)
        // The scroll area holding the middle of the window.
        var area: AXUIElement? = hit
        while let e = area, AX.string(e, kAXRoleAttribute) != "AXScrollArea" { area = AX.element(e, kAXParentAttribute) }
        if let area {
            let down = op == "scroll-down" || op == "scroll-bottom"
            let page = down ? "AXScrollDownByPage" : "AXScrollUpByPage"
            if Clicking.actions(area).contains(page) {
                let times = op == "scroll-top" || op == "scroll-bottom" ? 60 : 1
                for _ in 0..<times where AXUIElementPerformAction(area, page as CFString) == .success {}
                return
            }
            if let bar = AX.element(area, "AXVerticalScrollBar"), let value = AX.value(bar, kAXValueAttribute) as? Double {
                let visible = (AX.value(area, kAXSizeAttribute)).flatMap { v -> Double? in
                    var s = CGSize.zero; return AXValueGetValue(v as! AXValue, .cgSize, &s) ? Double(s.height) : nil } ?? 600
                // A page is about 85% of what's on view; the bar's value runs 0 (top) to 1 (bottom) over the whole content.
                let step = 0.15
                let target: Double
                switch op {
                case "scroll-top": target = 0
                case "scroll-bottom": target = 1
                default: target = min(1, max(0, value + (down ? step : -step)))
                }
                _ = visible
                if AXUIElementSetAttributeValue(bar, kAXValueAttribute as CFString, target as CFNumber) == .success { return }
            }
        }
        try wheel(op, at: middle, height: frame.height, app: app)
    }

    /// A scroll-wheel event at the window's middle, only if that spot shows a window of the app in front.
    static func wheel(_ op: String, at point: CGPoint, height: CGFloat, app: NSRunningApplication) throws {
        let windows = (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]) ?? []
        let top = windows.first { w in
            guard (w[kCGWindowLayer as String] as? Int) == 0, let b = w[kCGWindowBounds as String] as? [String: CGFloat] else { return false }
            return CGRect(x: b["X"] ?? 0, y: b["Y"] ?? 0, width: b["Width"] ?? 0, height: b["Height"] ?? 0).contains(point)
        }
        guard (top?[kCGWindowOwnerPID as String] as? pid_t) == app.processIdentifier else {
            throw RunError.failed("another window covers the middle of \(app.localizedName ?? "the app")'s window, so nothing was scrolled")
        }
        let page = Int32(height * 0.85)
        let amount: Int32 = op == "scroll-down" ? -page : op == "scroll-up" ? page : op == "scroll-top" ? 30000 : -30000
        let events = op == "scroll-top" || op == "scroll-bottom" ? 4 : 1
        for _ in 0..<events {
            guard let e = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: amount, wheel2: 0, wheel3: 0) else { continue }
            e.location = point
            e.post(tap: .cghidEventTap)
            usleep(20_000)
        }
    }
}
