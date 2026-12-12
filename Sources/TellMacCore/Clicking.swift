// Clicking things inside a window (DECISIONS.md D-018): by name ("click Done"), by position ("open the top
// note on the left") and by number ("show numbers", then "click 7"; the badges are NumberOverlay.swift).
// An Accessibility press first, so the pointer doesn't move; a real click at the element's centre if it
// can't be pressed, with the pointer put back. Risky labels (Delete, Send, Erase…) follow the menu rules
// (D-007): asked about on the panel first, or refused when hands-only (Builtins.clickSafely).

import AppKit
import ApplicationServices

public enum Clicking {
    public struct Target: @unchecked Sendable {
        public let element: AXUIElement
        public let label: String
        public let role: String
        public let frame: CGRect
    }

    /// Roles that are clicked as a whole: their insides aren't offered separately.
    static let leafRoles: Set<String> = ["AXButton", "AXLink", "AXCheckBox", "AXRadioButton", "AXPopUpButton", "AXMenuButton",
                                         "AXRow", "AXTab", "AXDisclosureTriangle", "AXSegment", "AXColorWell", "AXIncrementor"]
    /// Roles that are clickable even without a press action.
    static let clickableRoles: Set<String> = leafRoles.union(["AXCell", "AXComboBox", "AXMenuItem"])
    /// Roles never offered, even when they say they can be pressed (pages, groups and containers).
    static let containerRoles: Set<String> = ["AXGroup", "AXWebArea", "AXScrollArea", "AXSplitGroup", "AXWindow", "AXStaticText",
                                              "AXTextArea", "AXList", "AXTable", "AXOutline", "AXLayoutArea", "AXToolbar",
                                              "AXTabGroup", "AXRadioGroup", "AXSplitter", "AXHeading", "AXBrowser", "AXColumn"]

    // MARK: Reading the window

    static func frame(_ e: AXUIElement) -> CGRect? {
        guard let p = AX.value(e, kAXPositionAttribute), let s = AX.value(e, kAXSizeAttribute) else { return nil }
        var point = CGPoint.zero, size = CGSize.zero
        guard AXValueGetValue(p as! AXValue, .cgPoint, &point), AXValueGetValue(s as! AXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: point, size: size)
    }

    static func actions(_ e: AXUIElement) -> [String] {
        var names: CFArray?
        AXUIElementCopyActionNames(e, &names)
        return (names as? [String]) ?? []
    }

    static func elements(_ e: AXUIElement, _ attribute: String) -> [AXUIElement] {
        (AX.value(e, attribute) as? [AnyObject] ?? []).compactMap {
            CFGetTypeID($0) == AXUIElementGetTypeID() ? ($0 as! AXUIElement) : nil
        }
    }

    /// What an element says about itself, or the text inside it (links and rows often hold their text in children).
    static func label(_ e: AXUIElement) -> String {
        var parts = [kAXTitleAttribute, kAXDescriptionAttribute].compactMap { AX.string(e, $0) }.filter { !$0.isEmpty }
        if parts.isEmpty, let v = AX.string(e, kAXValueAttribute), !v.isEmpty, !Typing.isEditable(e) { parts.append(v) }
        if parts.isEmpty {
            var queue = AX.children(e).map { ($0, 1) }
            while !queue.isEmpty, parts.count < 3 {
                let (c, depth) = queue.removeFirst()
                for a in [kAXValueAttribute, kAXTitleAttribute, kAXDescriptionAttribute] {
                    if let t = AX.string(c, a), !t.isEmpty { parts.append(t); break }
                }
                if depth < 3 { queue += AX.children(c).map { ($0, depth + 1) } }
            }
        }
        // Window buttons have no label, only their kind ("close button").
        if parts.isEmpty, let sub = AX.string(e, kAXSubroleAttribute), sub.hasSuffix("Button"),
           let kind = AX.string(e, kAXRoleDescriptionAttribute), !kind.isEmpty { parts.append(kind) }
        if parts.isEmpty, let help = AX.string(e, kAXHelpAttribute), !help.isEmpty { parts.append(help) }
        // A title repeated as the description ("YouTube YouTube") once.
        var unique: [String] = []
        for p in parts where !unique.contains(p) { unique.append(p) }
        return unique.joined(separator: " ").replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespaces)
    }

    static func window(of app: NSRunningApplication) -> AXUIElement? {
        Typing.enableAccessibility(app)
        let root = AX.application(app)
        return AX.frontWindow(root)
    }

    /// Everything clickable in the app's front window whose centre is on view, in the order the window lists
    /// them (at most 5,000 elements looked at).
    public static func targets(in app: NSRunningApplication) -> [Target] {
        guard let window = window(of: app), let bounds = frame(window) else { return [] }
        var out: [Target] = []
        var queue = [window]
        var seen = 0
        while !queue.isEmpty, seen < 5000 {
            let e = queue.removeFirst()
            seen += 1
            let role = AX.string(e, kAXRoleAttribute) ?? ""
            if e != window, !containerRoles.contains(role), clickableRoles.contains(role) || actions(e).contains("AXPress"),
               let f = frame(e), f.width > 2, f.height > 2, bounds.contains(CGPoint(x: f.midX, y: f.midY)), !Typing.isEditable(e) {
                out.append(Target(element: e, label: label(e), role: role, frame: f))
                if leafRoles.contains(role) { continue }
            }
            if role == "AXTable" || role == "AXOutline" {
                // Only the rows on view (a table may hold thousands), and its header.
                let rows = elements(e, "AXVisibleRows")
                if !rows.isEmpty {
                    queue += rows
                    if let header = AX.element(e, kAXHeaderAttribute) { queue.append(header) }
                    continue
                }
            }
            queue += AX.children(e)
        }
        return out
    }

    // MARK: By name

    static let noise: Set<String> = ["the", "a", "an", "on", "button", "link", "tab", "checkbox", "box", "icon", "item", "option"]

    /// The best target for a spoken name: the same words, then a label holding all of them (fewest extra
    /// words first), then a label inside what was said, then one word that sounds the same.
    public static func find(named spoken: String, in app: NSRunningApplication) -> Target? {
        best(named: spoken, among: targets(in: app))
    }

    public static func best(named spoken: String, among list: [Target]) -> Target? {
        let want = Matcher.normalize(spoken).filter { !noise.contains($0) }
        guard !want.isEmpty else { return nil }
        var best: (Target, Double)?
        for t in list where !t.label.isEmpty {
            let words = Matcher.normalize(t.label)
            guard !words.isEmpty else { continue }
            var score = 0.0
            if words == want { score = 4 }
            else if Set(want).isSubset(of: Set(words)) { score = 2 + 1 / Double(words.count) }
            else if Set(words).isSubset(of: Set(want)) { score = 1.5 }
            else if want.count == 1, want[0].count >= 4, words.contains(where: { $0.hasPrefix(want[0]) }) { score = 1.2 }
            else if want.count == 1, words.contains(where: { $0.count >= 4 && Matcher.soundKey($0) == Matcher.soundKey(want[0]) }) { score = 1 }
            if score > (best?.1 ?? 0) { best = (t, score) }
        }
        return best?.0
    }

    // MARK: By position

    public static let ordinals: [String: Int] = [
        "first": 1, "1st": 1, "top": 1, "topmost": 1, "latest": 1, "newest": 1, "most recent": 1,
        "second": 2, "2nd": 2, "third": 3, "3rd": 3, "fourth": 4, "4th": 4, "fifth": 5, "5th": 5,
        "sixth": 6, "6th": 6, "seventh": 7, "7th": 7, "eighth": 8, "8th": 8, "ninth": 9, "9th": 9, "tenth": 10, "10th": 10,
        "last": -1, "bottom": -1, "second last": -2, "second to last": -2,
    ]
    public static let areas: Set<String> = ["left", "right", "sidebar", "side bar", "list", "middle", "main", "left side",
                                            "right side", "page", "results"]

    struct ListFound { let frame: CGRect; let name: String; let items: [AXUIElement] }

    /// The lists, tables and outlines in the front window, each with the items on view; and the web page, if any.
    static func lists(in window: AXUIElement) -> (lists: [ListFound], web: AXUIElement?) {
        var out: [ListFound] = []
        var web: AXUIElement?
        var queue = [window]
        var seen = 0
        while !queue.isEmpty, seen < 5000 {
            let e = queue.removeFirst()
            seen += 1
            let role = AX.string(e, kAXRoleAttribute) ?? ""
            if role == "AXWebArea" {
                if web == nil { web = e }
                continue  // a page's lists are menus and link groups, not what "the first …" means
            }
            if ["AXTable", "AXOutline", "AXList", "AXBrowser"].contains(role), let f = frame(e) {
                // What's on view: the scroll area around the list, if any.
                let parent = AX.element(e, kAXParentAttribute)
                let clip = parent.flatMap { AX.string($0, kAXRoleAttribute) == "AXScrollArea" ? frame($0) : nil } ?? f
                var items = elements(e, "AXVisibleRows")
                if items.isEmpty { items = elements(e, kAXRowsAttribute) }
                if items.isEmpty { items = AX.children(e) }
                items = items.filter { frame($0).map { $0.height > 4 && clip.contains(CGPoint(x: $0.midX, y: $0.midY)) } ?? false }
                let name = [e, parent].compactMap { $0 }.flatMap { x in
                    [kAXDescriptionAttribute, kAXTitleAttribute, kAXIdentifierAttribute].compactMap { AX.string(x, $0) }
                }.joined(separator: " ")
                if !items.isEmpty { out.append(ListFound(frame: clip, name: name, items: items)); continue }
            }
            queue += AX.children(e)
        }
        return (out, web)
    }

    /// The item at a position: the nth item of the list named like the thing ("note" → the Notes list), else of
    /// the list on that side ("left", "sidebar", "right"), else of the largest list. On a web page, the nth link.
    public static func find(ordinal n: Int, thing: String?, area: String?, in app: NSRunningApplication) -> Target? {
        guard let window = window(of: app), let bounds = frame(window) else { return nil }
        let (all, web) = lists(in: window)
        let stems = Matcher.normalize(thing ?? "").filter { !["one", "item", "thing", "entry"].contains($0) }
            .map { $0.count > 3 && $0.hasSuffix("s") ? String($0.dropLast()) : $0 }
        let named = stems.isEmpty ? [] : all.filter { l in
            let words = Matcher.normalize(l.name.replacingOccurrences(of: "_", with: " "))
            return stems.contains { s in words.contains { $0.hasPrefix(s) } }
        }
        var items: [AXUIElement]
        if !named.isEmpty {
            items = pick(named, area: area).items
        } else if let web {
            // A browser: the page's links, unless "on the left" means a list beside the page (bookmarks).
            items = webLinks(in: web, area: area, window: bounds)
            if items.isEmpty, !all.isEmpty { items = pick(all, area: area).items }
        } else if !all.isEmpty {
            items = pick(all, area: area).items
        } else {
            return nil
        }
        guard !items.isEmpty else { return nil }
        let index = n > 0 ? n - 1 : items.count + n
        guard items.indices.contains(index), let f = frame(items[index]) else { return nil }
        let e = items[index]
        return Target(element: e, label: label(e), role: AX.string(e, kAXRoleAttribute) ?? "", frame: f)
    }

    static func pick(_ lists: [ListFound], area: String?) -> ListFound {
        switch area {
        case "left", "left side", "sidebar", "side bar": return lists.min { $0.frame.minX < $1.frame.minX }!
        case "right", "right side": return lists.max { $0.frame.maxX < $1.frame.maxX }!
        default: return lists.max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }!  // the main list
        }
    }

    /// Links on a web page in reading order, without the page's header, its side column (unless asked for)
    /// and repeats of the same link.
    static func webLinks(in web: AXUIElement, area: String?, window: CGRect) -> [AXUIElement] {
        guard let page = frame(web)?.intersection(window), !page.isEmpty else { return [] }
        var found: [(AXUIElement, CGRect)] = []
        var labels = Set<String>()
        var queue = [web]
        var seen = 0
        while !queue.isEmpty, seen < 6000 {
            let e = queue.removeFirst()
            seen += 1
            if AX.string(e, kAXRoleAttribute) == "AXLink" {
                let l = label(e).lowercased()
                if l.count >= 3, let f = frame(e), f.height > 4, page.contains(CGPoint(x: f.midX, y: f.midY)), !labels.contains(l) {
                    labels.insert(l)
                    found.append((e, f))
                }
                continue
            }
            queue += AX.children(e)
        }
        // The page's header: its top 64 points.
        let top = page.minY + min(64, page.height * 0.08)
        let side = page.minX + page.width * 0.18
        let kept = found.filter { _, f in
            switch area {
            case "left", "left side", "sidebar", "side bar": return f.midX < side && f.midY > top
            case "right", "right side": return f.midX > page.midX && f.midY > top
            default: return f.midX > side && f.midY > top
            }
        }
        // Reading order: rows of 24 points, then left to right.
        return kept.sorted { a, b in
            let ra = Int(a.1.minY / 24), rb = Int(b.1.minY / 24)
            return ra != rb ? ra < rb : a.1.minX < b.1.minX
        }.map(\.0)
    }

    // MARK: Numbers on screen

    /// The targets shown with numbers, and the app they belong to (Builtins "show-numbers").
    nonisolated(unsafe) public static var numbered: [Target] = []
    nonisolated(unsafe) public static var numberedApp: pid_t = 0

    // MARK: Clicking

    /// Selects a row, or presses the element; a real click at its centre if neither works.
    public static func click(_ t: Target) {
        if t.role == "AXRow", AXUIElementSetAttributeValue(t.element, kAXSelectedAttribute as CFString, kCFBooleanTrue) == .success {
            return
        }
        if actions(t.element).contains("AXPress"), AX.press(t.element) == .success { return }
        realClick(at: CGPoint(x: t.frame.midX, y: t.frame.midY))
    }

    static func realClick(at point: CGPoint) {
        let saved = CGEvent(source: nil)?.location ?? .zero
        let source = CGEventSource(stateID: .hidSystemState)
        for type in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
            CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: point, mouseButton: .left)?.post(tap: .cghidEventTap)
            usleep(30_000)
        }
        CGWarpMouseCursorPosition(saved)
    }

    /// What to call a target in messages: its label, or its kind.
    public static func name(_ t: Target) -> String {
        if !t.label.isEmpty { return "“\(t.label.prefix(50))”" }
        let kind = t.role.replacingOccurrences(of: "AX", with: "").lowercased()
        return "the unlabelled \(kind.isEmpty ? "item" : kind)"
    }
}
