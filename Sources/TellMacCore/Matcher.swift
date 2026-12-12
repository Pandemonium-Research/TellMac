// Matching recognized text to a command (Part 3, DECISIONS.md D-005).
// Every way to say every command is expanded once (Phrase.expand). Spoken text is then matched
// word for word, with each {slot} taking one or more words. Slot values are checked
// ({app} must be an app on this Mac, {n} a number in range), and the most specific match wins:
// the most fixed words, then the fewest words taken by slots.

import Foundation

public struct Match: Sendable {
    public let command: Command
    public let slots: [String: String]
    /// The way of saying it that matched, e.g. "open {app}".
    public let phrase: String
    /// Fixed words in the phrase; higher is more specific.
    public let fixedWords: Int
}

/// What slot values may be. Names are compared after `Matcher.normalize`.
public struct SlotValues: Sendable {
    public var apps: [String]
    public var websites: Set<String>
    public var searchEngines: Set<String>
    public var panes: [String]
    public var shortcuts: Set<String>

    public init(apps: [String] = [], websites: Set<String> = [], searchEngines: Set<String> = [],
                panes: [String] = [], shortcuts: Set<String> = []) {
        self.apps = apps.map(Matcher.normalizedText)
        self.websites = Set(websites.map(Matcher.normalizedText))
        self.searchEngines = Set(searchEngines.map(Matcher.normalizedText))
        self.panes = panes.map(Matcher.normalizedText)
        self.shortcuts = Set(shortcuts.map(Matcher.normalizedText))
    }

    /// The values on this Mac: installed apps, Settings panes, Shortcuts, and the catalog's sites.
    public static func onThisMac(catalog: Catalog) -> SlotValues {
        SlotValues(apps: Discovery.apps().map(\.name), websites: Set(catalog.websites.keys),
                   searchEngines: Set(catalog.searchEngines.keys), panes: Discovery.settingsPanes().map(\.name),
                   shortcuts: Set(Discovery.shortcuts()))
    }

    func accepts(_ slot: String, _ value: String, range: [Int]?) -> Bool {
        switch slot {
        case "app", "app1", "app2":
            // "chrome" for Google Chrome, "code" for Visual Studio Code's short name is not accepted.
            return apps.contains { $0 == value || $0.hasSuffix(" " + value) || $0.hasPrefix(value + " ") }
        case "site":
            return websites.contains(value) || value.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$"#, options: .regularExpression) != nil
        case "engine":
            return searchEngines.contains(value)
        case "pane":
            let v = value.replacingOccurrences(of: "wifi", with: "wi fi")
            return panes.contains { $0 == v || $0.hasPrefix(v) }
        case "shortcut":
            return shortcuts.contains(value)
        case "n":
            guard let n = Numbers.parse(value) else { return false }
            return range.map { n >= $0[0] && n <= $0[1] } ?? true
        default:
            return true  // free text: {text}, {device}, {focus}, {name}
        }
    }
}

public final class Matcher: Sendable {
    enum Token: Sendable, Equatable { case word(String), slot(String) }

    struct Pattern: Sendable {
        let command: Int
        let tokens: [Token]
        let fixedWords: Int
        let phrase: String
    }

    let commands: [Command]
    let patterns: [Pattern]

    public init(catalog: Catalog) {
        commands = catalog.commands
        var list: [Pattern] = []
        for (i, c) in catalog.commands.enumerated() {
            for phrase in c.say {
                for variant in (try? Phrase.expand(phrase)) ?? [] {
                    var tokens: [Token] = []
                    for part in variant.split(separator: " ").map(String.init) {
                        if part.hasPrefix("{"), part.hasSuffix("}") {
                            tokens.append(.slot(String(part.dropFirst().dropLast())))
                        } else {
                            tokens += Matcher.normalize(part).map { .word($0) }
                        }
                    }
                    let fixed = tokens.filter { if case .word = $0 { return true } else { return false } }.count
                    list.append(Pattern(command: i, tokens: tokens, fixedWords: fixed, phrase: variant))
                }
            }
        }
        patterns = list
    }

    /// Number of ways to say things that the matcher knows.
    public var patternCount: Int { patterns.count }

    /// Lowercase words without punctuation: "Wi-Fi off." → ["wi", "fi", "off"].
    /// Dots inside a word are kept, for addresses like "example.com".
    public static func normalize(_ text: String) -> [String] {
        var t = text.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "%", with: " percent")
        t = String(t.map { $0.isLetter || $0.isNumber || $0 == "'" || $0 == "." ? $0 : " " })
        return t.split(separator: " ").map { word in
            var w = String(word)
            while w.hasSuffix(".") || w.hasSuffix("'") { w.removeLast() }
            while w.hasPrefix(".") || w.hasPrefix("'") { w.removeFirst() }
            return w
        }.filter { !$0.isEmpty }
    }

    static func normalizedText(_ text: String) -> String { normalize(text).joined(separator: " ") }

    /// The best match for the text, or nil when nothing fits.
    public func match(_ text: String, values: SlotValues) -> Match? {
        let words = Matcher.normalize(text)
        guard !words.isEmpty else { return nil }
        var best: (pattern: Pattern, slots: [String: String], slotWords: Int)?
        for p in patterns {
            guard let slots = fit(p.tokens, words, values: values, ranges: commands[p.command].ranges) else { continue }
            let slotWords = words.count - p.fixedWords
            if let b = best {
                if p.fixedWords < b.pattern.fixedWords { continue }
                if p.fixedWords == b.pattern.fixedWords && slotWords >= b.slotWords { continue }
            }
            best = (p, slots, slotWords)
        }
        guard let b = best else { return nil }
        return Match(command: commands[b.pattern.command], slots: b.slots, phrase: b.pattern.phrase, fixedWords: b.pattern.fixedWords)
    }

    /// Fits the words to the tokens; each slot takes one or more words. Returns the slot values.
    func fit(_ tokens: [Token], _ words: [String], values: SlotValues, ranges: [String: [Int]]?) -> [String: String]? {
        func go(_ t: Int, _ w: Int, _ slots: [String: String]) -> [String: String]? {
            if t == tokens.count { return w == words.count ? slots : nil }
            switch tokens[t] {
            case .word(let word):
                guard w < words.count, words[w] == word else { return nil }
                return go(t + 1, w + 1, slots)
            case .slot(let name):
                // Leave at least one word for each later token.
                let after = tokens.count - t - 1
                guard words.count - w - after >= 1 else { return nil }
                for end in (w + 1)...(words.count - after) {
                    let value = words[w..<end].joined(separator: " ")
                    if let earlier = slots[name], earlier != value { continue }
                    guard values.accepts(name, value, range: ranges?[name]) else { continue }
                    var next = slots
                    next[name] = value
                    if let done = go(t + 1, end, next) { return done }
                }
                return nil
            }
        }
        return go(0, 0, [:])
    }
}
