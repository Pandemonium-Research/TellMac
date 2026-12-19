// Typing what was said into text fields (DECISIONS.md D-016). Text goes only into a real text field:
// the one with the cursor, or one found by name in the front window through Accessibility. Password
// fields are never typed into.

import AppKit
import ApplicationServices

public enum Typing {
    static let editableRoles: Set<String> = ["AXTextField", "AXTextArea", "AXSearchField", "AXComboBox"]

    /// Splits field names written as one word: "textbox" → "text box", "searchbar" → "search bar".
    public static func splitFieldWords(_ words: String) -> String {
        words.split(separator: " ").map { w -> String in
            let s = String(w)
            for tail in ["box", "bar", "field", "area"] where s.count > tail.count && s.hasSuffix(tail) {
                return String(s.dropLast(tail.count)) + " " + tail
            }
            return s
        }.joined(separator: " ")
    }

    /// Words that name a kind of field ("search bar", "prompt box"); a {field} slot must contain one.
    public static let fieldWords: Set<String> = [
        "bar", "box", "field", "search", "address", "url", "prompt", "message", "chat", "input", "text", "area",
        "title", "subject", "name", "comment", "reply", "query", "composer", "editor",
    ]

    /// Kinds of field and the words their labels tend to contain.
    static let fieldKinds: [(spoken: Set<String>, label: [String])] = [
        (["search", "query", "find"], ["search", "find", "query", "filter"]),
        (["address", "url", "website", "location"], ["address", "url", "location", "website", "smart search"]),
        (["prompt", "message", "chat", "ask", "reply", "composer", "compose"],
         ["message", "prompt", "ask", "chat", "reply", "send a message", "how can i help", "write", "type", "compose"]),
    ]

    // MARK: Text from the sentence

    /// The words of a slot value as they were said, with their case and punctuation: the value is found in
    /// the original sentence by its words ("Hello, world." for the value "hello world"). The last match wins.
    public static func rawText(of value: String, in original: String) -> String? {
        let want = Matcher.normalize(value)
        guard !want.isEmpty else { return nil }
        let tokens = original.split(separator: " ").map(String.init)
        var words: [(word: String, token: Int)] = []
        for (t, token) in tokens.enumerated() { for w in Matcher.normalize(token) { words.append((w, t)) } }
        guard words.count >= want.count else { return nil }
        for start in stride(from: words.count - want.count, through: 0, by: -1)
        where words[start..<(start + want.count)].map(\.word) == want {
            let first = words[start].token, last = words[start + want.count - 1].token
            var text = tokens[first...last].joined(separator: " ")
            // The recognizer ends sentences with a full stop; a typed search or name shouldn't.
            if text.hasSuffix(".") && !text.hasSuffix("..") { text.removeLast() }
            while let c = text.first, ",;:".contains(c) { text.removeFirst() }
            return text.trimmingCharacters(in: .whitespaces)
        }
        return nil
    }

    // MARK: Fields

    static func role(_ e: AXUIElement) -> String { AX.string(e, kAXRoleAttribute) ?? "" }
    static func subrole(_ e: AXUIElement) -> String { AX.string(e, kAXSubroleAttribute) ?? "" }

    static func isSecure(_ e: AXUIElement) -> Bool {
        role(e) == "AXSecureTextField" || subrole(e) == "AXSecureTextField"
    }

    static func isEditable(_ e: AXUIElement) -> Bool {
        if isSecure(e) { return false }
        if editableRoles.contains(role(e)) { return true }
        return (AX.value(e, "AXEditable") as? Bool) == true
    }

    /// Chrome, Electron apps and others build their accessibility tree only when asked.
    static func enableAccessibility(_ app: NSRunningApplication) {
        AXUIElementSetAttributeValue(AX.application(app), "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    /// The element with the keyboard focus, system-wide.
    /// Electron apps (Claude, Slack…) may not report it system-wide; then the front app's own answer (F-020).
    static func focused() -> AXUIElement? {
        if let e = AX.element(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute) { return e }
        guard let app = AX.frontApp() else { return nil }
        return AX.element(AX.application(app), kAXFocusedUIElementAttribute)
    }

    /// What a field says about itself: its title, description, placeholder, help and identifier.
    static func label(_ e: AXUIElement) -> String {
        var parts = [kAXTitleAttribute, kAXDescriptionAttribute, kAXPlaceholderValueAttribute as String, kAXHelpAttribute,
                     kAXIdentifierAttribute, "AXDOMIdentifier"].compactMap { AX.string(e, $0) }
        if let titled = AX.element(e, kAXTitleUIElementAttribute), let t = AX.string(titled, kAXValueAttribute) { parts.append(t) }
        if role(e) == "AXSearchField" || subrole(e) == "AXSearchField" { parts.append("search") }
        return parts.joined(separator: " ").lowercased()
    }

    /// Editable fields in the app's front window, in reading order (at most 6,000 elements looked at).
    /// The editable fields in the front window. `pageOnly`: only those on the web page itself (inside its
    /// AXWebArea), leaving out a browser's address bar.
    static func fields(in app: NSRunningApplication, pageOnly: Bool = false) -> [AXUIElement] {
        enableAccessibility(app)
        let found = walkFields(app, pageOnly: pageOnly)
        // None at all: an app built on Chrome's engine may not have shown its contents yet (F-025).
        if found.isEmpty, AX.wakeTree(app) {
            Thread.sleep(forTimeInterval: 0.8)
            return walkFields(app, pageOnly: pageOnly)
        }
        return found
    }

    static func walkFields(_ app: NSRunningApplication, pageOnly: Bool = false) -> [AXUIElement] {
        let root = AX.application(app)
        guard let window = AX.frontWindow(root) else { return [] }
        var found: [AXUIElement] = []
        var queue: [(element: AXUIElement, inPage: Bool)] = [(window, false)]
        var seen = 0
        while !queue.isEmpty, seen < 6000 {
            let (e, inPage) = queue.removeFirst()
            seen += 1
            let page = inPage || (pageOnly && role(e) == "AXWebArea")
            if isEditable(e) {
                if !pageOnly || page { found.append(e) }
                continue
            }
            queue += AX.children(e).map { ($0, page) }
        }
        return found
    }

    /// Browsers. Their address bar is ⌘L away, so it's typed into only when named.
    static let browserBundles: Set<String> = ["com.apple.Safari", "com.apple.SafariTechnologyPreview", "com.google.Chrome",
                                              "org.mozilla.firefox", "company.thebrowser.Browser", "com.microsoft.edgemac",
                                              "com.brave.Browser"]

    /// Whether a named field is looked for only on the page: in a browser, unless the address bar is named
    /// ("address", "URL"). "The search bar" on YouTube is YouTube's search box, not Safari's address bar,
    /// though the address bar also searches and comes first in the window (T-049).
    static func pageFieldsOnly(bundle: String?, spokenWords: Set<String>) -> Bool {
        browserBundles.contains(bundle ?? "") && spokenWords.isDisjoint(with: ["address", "url"])
    }

    /// The field in the front window that best fits a spoken name ("search bar", "prompt box").
    static func field(named spoken: String, in app: NSRunningApplication) -> AXUIElement? {
        let words = Set(Matcher.normalize(splitFieldWords(spoken)))
        let candidates = fields(in: app, pageOnly: pageFieldsOnly(bundle: app.bundleIdentifier, spokenWords: words))
        guard !candidates.isEmpty else { return nil }
        let labels = candidates.map(label)
        // A kind of field named: the first field whose label fits that kind.
        for kind in fieldKinds where !kind.spoken.isDisjoint(with: words) {
            if let i = labels.firstIndex(where: { l in kind.label.contains { l.contains($0) } }) { return candidates[i] }
            // A chat app's prompt box is usually its only multi-line field.
            if kind.spoken.contains("prompt"), let area = candidates.last(where: { role($0) == "AXTextArea" }) { return area }
            if kind.spoken.contains("search"), let s = candidates.first(where: { role($0) == "AXSearchField" }) { return s }
        }
        // Words from the field's own label ("subject", "name").
        let wanted = words.subtracting(["the", "a", "bar", "box", "field", "input", "area"])
        if !wanted.isEmpty, let i = labels.firstIndex(where: { l in wanted.contains { l.contains($0) } }) { return candidates[i] }
        // Only one field: that one. A generic "text box" on a page with several: its search field, if it has one.
        if candidates.count == 1 { return candidates[0] }
        if words.isSubset(of: ["text", "box", "field", "input", "the", "a", "area", "bar"]),
           let i = labels.firstIndex(where: { $0.contains("search") }) { return candidates[i] }
        return nil
    }

    // MARK: Typing

    /// Types into the field that has the cursor. Refuses when no text field has it, so letters can't
    /// trigger an app's own single-key shortcuts.
    public static func typeIntoFocused(_ text: String, app: NSRunningApplication?) throws {
        if let app { enableAccessibility(app) }
        guard let e = focused() else { throw RunError.failed("no text field has the cursor; click into one, or say “type … in the search bar”") }
        if isSecure(e) { throw RunError.failed("that's a password field; TellMac never types into those") }
        guard isEditable(e) else { throw RunError.failed("the cursor isn't in a text field; click into one, or say “type … in the search bar”") }
        Keys.type(text)
    }

    /// Finds a field by its spoken name in the front window, puts the cursor there and types.
    public static func type(_ text: String, intoFieldNamed spoken: String, app: NSRunningApplication) throws {
        let words = Set(Matcher.normalize(splitFieldWords(spoken)))
        // Browsers: the address bar is ⌘L away, which is more reliable than finding it.
        if !words.isDisjoint(with: ["address", "url"]), browserBundles.contains(app.bundleIdentifier ?? "") {
            Keys.post(try Keys.parse("cmd+l"))
            Thread.sleep(forTimeInterval: 0.2)
            Keys.type(text)
            return
        }
        guard let field = field(named: spoken, in: app) else {
            throw RunError.notFound("no field like “\(spoken)” in \(app.localizedName ?? "the front window")")
        }
        if isSecure(field) { throw RunError.failed("that's a password field; TellMac never types into those") }
        AXUIElementSetAttributeValue(field, kAXFocusedAttribute as CFString, kCFBooleanTrue)
        Thread.sleep(forTimeInterval: 0.2)
        if let now = focused(), isSecure(now) { throw RunError.failed("that's a password field; TellMac never types into those") }
        // A search replaces what was there; anything else (a prompt with a draft, a document) is added to.
        if !words.isDisjoint(with: ["search", "query", "find"]) {
            Keys.post(try Keys.parse("cmd+a"))
            Thread.sleep(forTimeInterval: 0.05)
        }
        Keys.type(text)
    }
}
