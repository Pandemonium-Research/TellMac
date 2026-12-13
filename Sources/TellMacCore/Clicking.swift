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
            // Rows hold several bits of text (a note: a picture's description, its date, its title, a preview):
            // take them all, so the title is in the label. Buttons and links: the first few.
            let row = ["AXRow", "AXCell"].contains(AX.string(e, kAXRoleAttribute) ?? "")
            let most = row ? 10 : 3, deepest = row ? 6 : 3
            var queue = AX.children(e).map { ($0, 1) }
            while !queue.isEmpty, parts.count < most {
                let (c, depth) = queue.removeFirst()
                for a in [kAXValueAttribute, kAXTitleAttribute, kAXDescriptionAttribute] {
                    if let t = AX.string(c, a), !t.isEmpty { parts.append(t); break }
                }
                if depth < deepest { queue += AX.children(c).map { ($0, depth + 1) } }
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
        let found = walk(app)
        // Almost nothing (the window's own buttons): an app built on Chrome's engine may not have shown its
        // contents yet. Ask it to, wait a moment and look again (the backlog's "look again", F-025).
        if found.count <= 4, AX.wakeTree(app) {
            Thread.sleep(forTimeInterval: 0.8)
            return walk(app)
        }
        return found
    }

    static func walk(_ app: NSRunningApplication) -> [Target] {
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

    public static let noise: Set<String> = ["the", "a", "an", "on", "button", "link", "tab", "checkbox", "box", "icon", "item", "option",
                                     "note", "chat", "playlist", "song", "file", "folder", "email", "message", "video", "called", "named"]

    /// Kinds of things said with a number ("note one", "email 3"): a position, not a name.
    public static let thingWords: Set<String> = ["note", "notes", "email", "emails", "result", "results", "item", "items", "video",
                                                 "videos", "message", "messages", "file", "files", "chat", "chats", "row", "entry",
                                                 "song", "songs", "playlist", "link", "links", "folder", "photo", "conversation", "one"]

    static let units: [String: String] = [
        "centimetre": "cm", "centimetres": "cm", "centimeter": "cm", "centimeters": "cm",
        "millimetre": "mm", "millimetres": "mm", "millimeter": "mm", "millimeters": "mm",
        "metre": "m", "metres": "m", "meter": "m", "meters": "m", "kilometre": "km", "kilometres": "km",
        "kilometer": "km", "kilometers": "km", "kilogram": "kg", "kilograms": "kg", "kilo": "kg", "kilos": "kg",
        "gram": "g", "grams": "g", "percent": "%", "per cent": "%",
    ]

    /// Words for comparing a spoken name with a label: symbols said as words ("H=40" ↔ "H equal to 40"), units
    /// written short ("centimetre" ↔ "cm"), numbers as digits, and numbers apart from letters ("40cm" → "40 cm").
    public static func canonical(_ text: String) -> [String] {
        var t = text.lowercased()
        for (a, b) in [("=", " equals "), ("&", " and "), ("+", " plus "), ("%", " percent "), ("@", " at ")] {
            t = t.replacingOccurrences(of: a, with: b)
        }
        t = t.replacingOccurrences(of: #"(\d)([a-z])"#, with: "$1 $2", options: .regularExpression)
        t = t.replacingOccurrences(of: #"([a-z])(\d)"#, with: "$1 $2", options: .regularExpression)
        var out: [String] = []
        for w in Matcher.normalize(t) {
            var v = units[w] ?? w
            if v == "equal" || v == "equals" || v == "is" && out.last == "equals" { v = "equals" }
            if v == "to", out.last == "equals" { continue }          // "equal to"
            if v == "equals", out.last == "equals" { continue }
            if let n = Numbers.parse(v), Int(v) == nil, !["a", "an"].contains(v) { v = String(n) }
            out.append(v)
        }
        return out
    }

    /// How alike two words are: 1 when the same, by spelling (edits) otherwise.
    static func similarity(_ a: String, _ b: String) -> Double {
        let x = Array(a), y = Array(b)
        guard !x.isEmpty, !y.isEmpty else { return 0 }
        var row = Array(0...y.count)
        for i in 1...x.count {
            var prev = row[0]
            row[0] = i
            for j in 1...y.count {
                let cur = row[j]
                row[j] = min(row[j] + 1, row[j - 1] + 1, prev + (x[i - 1] == y[j - 1] ? 0 : 1))
                prev = cur
            }
        }
        return 1 - Double(row[y.count]) / Double(max(x.count, y.count))
    }

    /// Whether a spoken word fits a label's word: the same, or (for longer words) spelt or sounding nearly the same.
    public static func fits(_ spoken: String, _ label: String) -> Bool {
        if spoken == label { return true }
        guard spoken.count >= 4, label.count >= 4 else { return false }
        if label.hasPrefix(spoken) || spoken.hasPrefix(label) { return true }
        if similarity(spoken, label) >= 0.7 { return true }
        let a = Matcher.soundKey(spoken), b = Matcher.soundKey(label)
        return a.count >= 3 && b.count >= 3 && (a == b || a.hasPrefix(b) || b.hasPrefix(a))
    }

    /// The best target for a spoken name: the same words, then a label holding all of them (fewest extra
    /// words first), then a label inside what was said, then one word that sounds the same.
    /// `strict`: only a label holding every spoken word (for "open <name>", which could mean many things).
    public static func find(named spoken: String, in app: NSRunningApplication, strict: Bool = false) -> Target? {
        best(named: spoken, among: targets(in: app), strict: strict)
    }

    /// The best target for a spoken name. Exact words first; then labels holding all the spoken words (fewest
    /// extra words first); then labels holding most of them, with words spelt or sounding nearly the same
    /// ("Duranda" ↔ "Dhurandhar"): at least two thirds of the spoken words must fit.
    public static func best(named spoken: String, among list: [Target], strict: Bool = false) -> Target? {
        let want = canonical(spoken).filter { !noise.contains($0) }
        guard !want.isEmpty else { return nil }
        var best: (Target, Double)?
        for t in list where !t.label.isEmpty {
            let words = canonical(t.label)
            guard !words.isEmpty else { continue }
            var score = 0.0
            // Said as separate words, written as one ("Book Club" ↔ "bookclub", a home folder's name).
            let compact = want.joined()
            if words == want { score = 4 }
            else if want.count > 1, words.contains(where: { $0 == compact || (compact.count >= 6 && $0.count >= 6 && fits(compact, $0)) }) { score = 2.5 }
            else if Set(want).isSubset(of: Set(words)) { score = 2 + 1 / Double(words.count) }
            else if Set(words).isSubset(of: Set(want)), words.count * 2 >= want.count { score = 1.5 }
            else {
                let fitting = want.filter { w in words.contains { fits(w, $0) } }.count
                let share = Double(fitting) / Double(want.count)
                if share >= 0.66 { score = share + 0.1 / Double(words.count) }
            }
            if strict && score < 2 { continue }
            if score > (best?.1 ?? 0) { best = (t, score) }
        }
        return best?.0
    }

    /// Keys that "press …" can press (D-018, T-019): harmless ones only; Return is "press enter".
    public static let keyNames: [String: String] = [
        "escape": "escape", "esc": "escape", "tab": "tab", "space": "space", "space bar": "space", "spacebar": "space",
        "up": "up", "up arrow": "up", "arrow up": "up", "down": "down", "down arrow": "down", "arrow down": "down",
        "left arrow": "left", "arrow left": "left", "right arrow": "right", "arrow right": "right",
        "page up": "pageup", "page down": "pagedown", "home": "home", "end": "end",
    ]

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
            // A browser (Finder's column view) holds one list per column: look inside it, not at it (T-022).
            if ["AXTable", "AXOutline", "AXList"].contains(role), let f = frame(e) {
                // What's on view: the scroll area around the list, if any.
                let parent = AX.element(e, kAXParentAttribute)
                let clip = parent.flatMap { AX.string($0, kAXRoleAttribute) == "AXScrollArea" ? frame($0) : nil } ?? f
                var items = elements(e, "AXVisibleRows")
                if items.isEmpty { items = elements(e, kAXRowsAttribute) }
                if items.isEmpty { items = AX.children(e) }
                items = items.filter { frame($0).map { $0.height > 4 && clip.contains(CGPoint(x: $0.midX, y: $0.midY)) } ?? false }
                items = withoutHeadings(items)
                let name = [e, parent].compactMap { $0 }.flatMap { x in
                    [kAXDescriptionAttribute, kAXTitleAttribute, kAXIdentifierAttribute].compactMap { AX.string(x, $0) }
                }.joined(separator: " ")
                if !items.isEmpty { out.append(ListFound(frame: clip, name: name, items: items)); continue }
            }
            queue += AX.children(e)
        }
        return (out, web)
    }

    /// Lists grouped under headings ("Previous 7 Days", "October" in Notes): a heading row holds one line of text
    /// and is clearly shorter than most rows, which hold more. Those rows aren't counted (T-018).
    static func withoutHeadings(_ rows: [AXUIElement]) -> [AXUIElement] {
        guard rows.count >= 3 else { return rows }
        func lines(_ e: AXUIElement) -> Int {
            var n = 0
            var queue = AX.children(e).map { ($0, 1) }
            while !queue.isEmpty, n < 6 {
                let (c, depth) = queue.removeFirst()
                if AX.string(c, kAXRoleAttribute) == "AXStaticText" { n += 1 }
                if depth < 4 { queue += AX.children(c).map { ($0, depth + 1) } }
            }
            return n
        }
        let info = rows.map { (row: $0, lines: lines($0), height: frame($0)?.height ?? 0) }
        let heights = info.map(\.height).sorted()
        let typical = heights[heights.count / 2]
        let multiLine = info.filter { $0.lines >= 2 }.count
        guard multiLine * 2 >= info.count else { return rows }  // most rows have more than one line
        return info.filter { !($0.lines <= 1 && $0.height < typical * 0.8) }.map(\.row)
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
            // No list the app calls a list (WhatsApp's chats): a column of similar items stacked one under another.
            let clickable = targets(in: app)
            let runs = visualRuns(clickable.map(\.frame))
            guard !runs.isEmpty else { return nil }
            let run: [Int]
            switch area {
            case "left", "left side", "sidebar", "side bar": run = runs.min { clickable[$0[0]].frame.minX < clickable[$1[0]].frame.minX }!
            case "right", "right side": run = runs.max { clickable[$0[0]].frame.maxX < clickable[$1[0]].frame.maxX }!
            default: run = runs.max { $0.count < $1.count }!
            }
            let index = n > 0 ? n - 1 : run.count + n
            guard run.indices.contains(index) else { return nil }
            return clickable[run[index]]
        }
        guard !items.isEmpty else { return nil }
        let index = n > 0 ? n - 1 : items.count + n
        guard items.indices.contains(index), let f = frame(items[index]) else { return nil }
        let e = items[index]
        return Target(element: e, label: label(e), role: AX.string(e, kAXRoleAttribute) ?? "", frame: f)
    }

    /// Columns of similar items, top to bottom: at least 3 items with about the same left edge, width and height,
    /// each just below the one before. Indexes into `frames`, longest columns first.
    public static func visualRuns(_ frames: [CGRect]) -> [[Int]] {
        let order = frames.indices.sorted { frames[$0].minY < frames[$1].minY }
        var used = Set<Int>()
        var runs: [[Int]] = []
        for start in order where !used.contains(start) {
            var run = [start]
            var last = frames[start]
            for i in order where !used.contains(i) && i != start && frames[i].minY > last.minY {
                let f = frames[i]
                let sameColumn = abs(f.minX - last.minX) <= 12 && abs(f.width - last.width) <= max(12, last.width * 0.15)
                let sameSize = abs(f.height - last.height) <= max(6, last.height * 0.3)
                let next = f.minY - last.maxY <= max(14, last.height * 0.6) && f.minY >= last.maxY - 4
                if sameColumn && sameSize && next {
                    run.append(i)
                    last = f
                }
            }
            if run.count >= 3, frames[start].height >= 16 {
                run.forEach { used.insert($0) }
                runs.append(run)
            }
        }
        return runs.sorted { $0.count > $1.count }
    }

    static func pick(_ lists: [ListFound], area: String?) -> ListFound {
        switch area {
        case "left", "left side", "sidebar", "side bar": return lists.min { $0.frame.minX < $1.frame.minX }!
        case "right", "right side": return lists.max { $0.frame.maxX < $1.frame.maxX }!
        default:
            // The main list: not a sidebar (unless that's all there is); of Finder's columns, the last one.
            let main = lists.filter { !$0.name.lowercased().contains("sidebar") }
            let pool = main.isEmpty ? lists : main
            if pool.count > 1, pool.allSatisfy({ abs($0.frame.height - pool[0].frame.height) < 8 }) {
                return pool.max { $0.frame.minX < $1.frame.minX }!  // columns side by side: the rightmost
            }
            return pool.max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }!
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

    /// The targets to number, in reading order: rows of 12 points from the top, then left to right (at most 300).
    public static func numberable(in app: NSRunningApplication) -> [Target] {
        let sorted = targets(in: app).sorted { a, b in
            let ra = Int(a.frame.minY / 12), rb = Int(b.frame.minY / 12)
            return ra != rb ? ra < rb : a.frame.minX < b.frame.minX
        }
        return Array(sorted.prefix(300))
    }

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
