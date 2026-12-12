// Switching desktops (Spaces). macOS 27 ignores simulated ⌃← / ⌃→ / ⌃N key presses
// (FINDINGS.md F-010), so TellMac opens Mission Control and presses the desktop's button in its
// desktop bar, as a person would click it. On macOS 27 that bar belongs to WindowManager.

import AppKit
import ApplicationServices

// Private SkyLight functions, read-only here: which Space is current, and the order of Spaces.
@_silgen_name("CGSMainConnectionID") private func CGSMainConnectionID() -> Int32
@_silgen_name("CGSGetActiveSpace") private func CGSGetActiveSpace(_ connection: Int32) -> Int
@_silgen_name("CGSCopyManagedDisplaySpaces") private func CGSCopyManagedDisplaySpaces(_ connection: Int32) -> CFArray

@MainActor
enum Desktops {
    struct Space { let id: Int; let isDesktop: Bool }

    static func activeSpace() -> Int { CGSGetActiveSpace(CGSMainConnectionID()) }

    /// The Spaces of the display showing the current one, left to right, and the current one's index.
    /// A Space is either a desktop or a full-screen app.
    static func spaces() -> (list: [Space], current: Int)? {
        let active = activeSpace()
        guard let displays = CGSCopyManagedDisplaySpaces(CGSMainConnectionID()) as? [[String: Any]] else { return nil }
        for display in displays {
            let list = (display["Spaces"] as? [[String: Any]] ?? []).map {
                Space(id: $0["ManagedSpaceID"] as? Int ?? -1, isDesktop: ($0["type"] as? Int) == 0)
            }
            if let i = list.firstIndex(where: { $0.id == active }) { return (list, i) }
        }
        return nil
    }

    /// Which Space a command goes to. `n` counts desktops only, as macOS numbers them ("Desktop 2"),
    /// while next and previous step through full-screen apps too, as ⌃→ and ⌃← do.
    static func target(_ op: String, n: Int?, list: [Space], current: Int) throws -> Int {
        switch op {
        case "next-desktop":
            guard current + 1 < list.count else { throw RunError.notFound("there's no desktop to the right") }
            return current + 1
        case "previous-desktop":
            guard current > 0 else { throw RunError.notFound("there's no desktop to the left") }
            return current - 1
        default:
            let desktops = list.indices.filter { list[$0].isDesktop }
            guard let n, n >= 1, n <= desktops.count else {
                throw RunError.notFound(desktops.count == 1 ? "there is only 1 desktop" : "there are only \(desktops.count) desktops")
            }
            return desktops[n - 1]
        }
    }

    static func go(_ op: String, n: Int?, say: (String) -> Void) throws {
        guard let (list, current) = spaces() else { throw RunError.failed("couldn't read the desktops") }
        let index = try target(op, n: n, list: list, current: current)
        if index == current { say("Already there."); return }

        _ = try Proc.run("/usr/bin/open", ["-a", "Mission Control"])
        guard let buttons = AX.wait(2.0, { () -> [AXUIElement]? in
            let found = barButtons()
            return found.count == list.count ? found : nil
        }) else {
            let seen = barButtons().count
            closeMissionControl()
            throw RunError.failed("Mission Control's desktop bar has \(seen) buttons for \(list.count) Spaces, so nothing was pressed")
        }
        // Only AXPress. These buttons also offer AXRemoveDesktop, which TellMac never uses.
        let error = AX.press(buttons[index])
        guard error == .success else {
            closeMissionControl()
            throw RunError.failed("pressing the desktop failed (AXError \(error.rawValue))")
        }
        guard AX.wait(2.0, { activeSpace() == list[index].id ? true : nil }) != nil else {
            throw RunError.failed("pressed the desktop, but the switch couldn't be read back")
        }
        let number = list[...index].filter(\.isDesktop).count
        say(list[index].isDesktop ? "Now on desktop \(number)." : "Now on a full-screen app's space.")
    }

    /// The buttons in Mission Control's desktop bar, left to right; empty when it isn't open.
    static func barButtons() -> [AXUIElement] {
        guard let windowManager = AX.running(bundle: "com.apple.WindowManager") else { return [] }
        let app = AX.application(windowManager)
        guard let bar = AX.find(in: app, maxDepth: 4, { AX.string($0, kAXIdentifierAttribute) == "mc.spaces.list" }) else { return [] }
        return AX.children(bar).filter { AX.string($0, kAXRoleAttribute) == kAXButtonRole }
    }

    static func closeMissionControl() {
        if !barButtons().isEmpty { _ = try? Proc.run("/usr/bin/open", ["-a", "Mission Control"]) }
    }
}
