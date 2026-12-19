// Matching recognized text to a command (Part 3, DECISIONS.md D-005).
// Every way to say every command is expanded once (Phrase.expand). Spoken text is then matched
// word for word, with each {slot} taking one or more words. Slot values are checked
// ({app} must be an app on this Mac, {n} a number in range), and the most specific match wins:
// the most fixed words, then the fewest words taken by slots.

import AppKit
import Foundation

public struct Match: Sendable {
    public let command: Command
    public let slots: [String: String]
    /// The way of saying it that matched, e.g. "open {app}".
    public let phrase: String
    /// Fixed words in the phrase; higher is more specific.
    public let fixedWords: Int
}

extension Match {
    /// The same match for another command, with no values: "turn it down" as brightness, not volume (D-022).
    public func retargeted(to other: Command) -> Match { Match(command: other, slots: [:], phrase: phrase, fixedWords: fixedWords) }
}

/// What slot values may be. Names are compared after `Matcher.normalize`, ignoring spaces, and the
/// real name is passed on: "text edit" means TextEdit.
public struct SlotValues: Sendable {
    struct Name: Sendable { let words: String; let compact: String; let display: String; let nicknames: [String] }
    var apps: [Name]
    var panes: [Name]
    public var websites: Set<String>
    public var searchEngines: Set<String>
    public var shortcuts: Set<String>

    /// Common spoken names for apps whose real name differs (D-015). Used only when that app is on the Mac.
    static let aliases: [String: String] = [
        "zoom": "zoom.us", "settings": "System Settings", "system preferences": "System Settings", "control panel": "System Settings",
        "preferences": "System Settings", "vscode": "Visual Studio Code", "code": "Visual Studio Code",
        "teams": "Microsoft Teams", "word": "Microsoft Word", "excel": "Microsoft Excel",
        "powerpoint": "Microsoft PowerPoint", "outlook": "Microsoft Outlook", "edge": "Microsoft Edge",
    ]

    static func names(_ list: [String]) -> [Name] {
        list.map { display in
            let w = Matcher.normalizedText(display)
            let parts = w.split(separator: " ").map(String.init)
            var nicknames: [String] = []
            // Initials of the leading words plus the last word: Visual Studio Code → "vs code", "vscode".
            if parts.count >= 3 {
                let initials = parts.dropLast().compactMap(\.first).map(String.init).joined()
                nicknames += ["\(initials) \(parts.last!)", initials + parts.last!]
            }
            for (alias, target) in aliases where target == display { nicknames.append(alias) }
            return Name(words: w, compact: w.replacingOccurrences(of: " ", with: ""), display: display, nicknames: nicknames)
        }
    }

    /// Words around an app's name that aren't part of it: "the Chrome window" → "chrome".
    static func trimmedAppWords(_ value: String) -> String {
        var words = value.split(separator: " ").map(String.init)
        while let first = words.first, words.count > 1, ["the", "my", "a", "an"].contains(first) { words.removeFirst() }
        while let last = words.last, words.count > 1, ["window", "windows", "app", "application", "apps"].contains(last) { words.removeLast() }
        return words.joined(separator: " ")
    }

    public init(apps: [String] = [], websites: Set<String> = [], searchEngines: Set<String> = [],
                panes: [String] = [], shortcuts: Set<String> = []) {
        self.apps = Self.names(apps)
        self.panes = Self.names(panes)
        self.websites = Set(websites.map(Matcher.normalizedText))
        self.searchEngines = Set(searchEngines.map(Matcher.normalizedText))
        self.shortcuts = Set(shortcuts.map(Matcher.normalizedText))
    }

    /// The values on this Mac: installed apps, Settings panes, Shortcuts, and the catalog's sites.
    public static func onThisMac(catalog: Catalog) -> SlotValues {
        // Apps in the Applications folders, and every app running now: Finder lives in a system folder (T-022).
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.compactMap(\.localizedName)
        var names = Discovery.apps().map(\.name)
        for r in running where !names.contains(r) { names.append(r) }
        return SlotValues(apps: names, websites: Set(catalog.websites.keys),
                   searchEngines: Set(catalog.searchEngines.keys), panes: Discovery.settingsPanes().map(\.name),
                   shortcuts: Set(Discovery.shortcuts()))
    }

    static let partOfNameNever: Set<String> = ["the", "a", "an", "my", "this", "that", "it", "new", "next", "last", "first", "desktop",
                                               "window", "windows", "app", "apps", "tab", "screen", "control", "center", "and", "to", "on",
                                               "in", "for", "of", "pro", "studio", "player", "editor", "viewer", "manager"]

    static func find(_ value: String, in names: [Name], prefix: Bool) -> String? {
        let compact = value.replacingOccurrences(of: " ", with: "")
        if let n = names.first(where: { $0.words == value || $0.compact == compact }) { return n.display }
        if let n = names.first(where: { $0.nicknames.contains(value) || $0.nicknames.contains(compact) }) { return n.display }
        // "chrome" for Google Chrome; panes also by their start ("display" for Displays). Not little or generic words:
        // "the" isn't The Unarchiver, "desktop" isn't an app ending in Desktop (T-025).
        if partOfNameNever.contains(value) || value.count < 3 { return nil }
        return names.first(where: { $0.words.hasSuffix(" " + value) || $0.words.hasPrefix(value + " ") || (prefix && $0.compact.hasPrefix(compact)) })?.display
    }

    /// An app whose name sounds like the words ("sapphire" → Safari), for one sound-alike per command.
    func soundAlike(_ slot: String, _ words: String) -> String? {
        guard ["app", "app1", "app2", "browser"].contains(slot), words.count >= 4, !words.contains(" ") else { return nil }
        let key = Matcher.soundKey(words)
        return apps.first { $0.compact.count >= 4 && Matcher.soundKey($0.compact) == key }?.display
    }

    /// The words without a leading "the", joined.
    func rest(of w: [String]) -> String { (w.first == "the" ? Array(w.dropFirst()) : w).joined(separator: " ") }

    /// The value to pass on for a slot, or nil when the words can't be that slot. `command` lets a number be said
    /// another way: "an hour" for keep-awake's minutes, "all the way down" for set-volume (T-036).
    public func value(_ slot: String, _ words: String, range: [Int]?, command: String? = nil) -> String? {
        switch slot {
        case "app", "app1", "app2", "browser":
            if let found = Self.find(words, in: apps, prefix: false) { return found }
            let trimmed = Self.trimmedAppWords(words)
            return trimmed == words ? nil : Self.find(trimmed, in: apps, prefix: false)
        case "site":
            if websites.contains(words) { return words }
            guard words.range(of: #"^[a-z0-9-]+(\.[a-z0-9-]+)*\.[a-z]{2,}$"#, options: .regularExpression) != nil else { return nil }
            // "githab.com" (a mishearing of github.com): one letter off a site TellMac knows, same first letter,
            // 6+ letters. Opening near-miss addresses is risky: lookalike domains are used for scams (T-023).
            let name = String(words.split(separator: ".").first ?? "")
            if name.count >= 6, !websites.contains(name),
               let known = websites.first(where: { $0.count >= 6 && $0.first == name.first && abs($0.count - name.count) <= 1 && Clicking.similarity($0, name) >= 0.8 }) {
                return known
            }
            return words
        case "engine":
            return searchEngines.contains(words) ? words : nil
        case "pane":
            return Self.find(words.replacingOccurrences(of: "wifi", with: "wi fi"), in: panes, prefix: true)
        case "shortcut":
            return shortcuts.contains(words) ? words : nil
        case "folder":
            return FileSearch.folder(named: words) != nil ? words : nil
        case "field":
            // "search bar", "prompt box", "textbox": must name a kind of field (D-016).
            let split = Typing.splitFieldWords(words)
            return split.split(separator: " ").contains { Typing.fieldWords.contains(String($0)) } ? split : nil
        case "label":
            // "click Done": any name, but not a number ("click 7") or a position ("click the second result") (D-018).
            let w = words.split(separator: " ").map(String.init)
            guard !w.isEmpty, w.count <= 6, Numbers.parse(words) == nil else { return nil }
            let first = w[0] == "the" && w.count > 1 ? w[1] : w[0]
            if let n = Clicking.ordinals[first], !(["one", "two", "three"].contains(first)), n != 0 { return nil }
            // "click escape": a key, not a button called Escape.
            if Clicking.keyNames[words] != nil || Clicking.keyNames[rest(of: w)] != nil { return nil }
            // "note one", "the email 3 on the left": a position, not a name.
            let rest = w[0] == "the" ? Array(w.dropFirst()) : w
            if rest.count >= 2, Clicking.thingWords.contains(rest[0]), Numbers.parse(rest[1] == "number" && rest.count > 2 ? rest[2] : rest[1]) != nil { return nil }
            return words
        case "key":
            return Clicking.keyNames[words]
        case "index":
            guard let n = Numbers.parse(words), (1...50).contains(n) else { return nil }
            return String(n)
        case "ordinal":
            guard let n = Clicking.ordinals[words] else { return nil }
            return n == -1 ? "last" : n == -2 ? "second last" : String(n)
        case "thing":
            let w = Set(words.split(separator: " ").map(String.init))
            guard (1...2).contains(w.count), w.isDisjoint(with: ["tab", "tabs", "desktop", "space", "window", "windows", "display",
                                                                 "screen", "app", "download", "screenshot", "number"]),
                  // "the last one" is fine; numbers, positions and sides belong to their own slots.
                  !w.contains(where: { ($0 != "one" && Numbers.parse($0) != nil) || Clicking.ordinals[$0] != nil || Clicking.areas.contains($0) })
            else { return nil }
            return words
        case "area":
            return Clicking.areas.contains(words) ? words : nil
        case "assistant":
            return ["chatgpt": "ChatGPT", "chat gpt": "ChatGPT", "claude": "Claude", "gemini": "Gemini"][words]
        case "n":
            let inRange = { (n: Int) in range.map { n >= $0[0] && n <= $0[1] } ?? true }
            if let n = Numbers.parse(words) { return inRange(n) ? words : nil }
            guard let command else { return nil }
            let meant = Matcher.convertedNumbers(command, in: words.split(separator: " ").map(String.init)).meant
            guard meant.count == 1, let n = meant.first, inRange(n) else { return nil }
            return String(n)
        default:
            return words  // free text: {text}, {device}, {focus}, {name}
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

    /// A sentence split at "and" / "then" into parts, as normalized text: "open safari and go to youtube"
    /// → ["open safari", "go to youtube"].
    public static func parts(of text: String) -> [String] {
        let joins: [[String]] = [["and", "then"], ["and"], ["then"]]
        let words = normalize(text)
        var out: [[String]] = [[]]
        var i = 0
        while i < words.count {
            if let j = joins.first(where: { i + $0.count <= words.count && Array(words[i..<(i + $0.count)]) == $0 }) {
                if !out[out.count - 1].isEmpty { out.append([]) }
                i += j.count
                continue
            }
            out[out.count - 1].append(words[i])
            i += 1
        }
        return out.filter { !$0.isEmpty }.map { $0.joined(separator: " ") }
    }

    /// Matches one part of an "X and then Y" sentence. A short part (1–2 words) first borrows the start of the
    /// part before it: "open safari | youtube" → "open youtube"; "turn off wifi | bluetooth" → "turn off
    /// bluetooth" (D-015). Longest borrowed start first; then the part on its own.
    public func matchPart(_ part: String, after previous: String?, values: SlotValues) -> Match? {
        let words = part.split(separator: " ").map(String.init)
        // On its own first: "open the first note | scroll down" is a scroll, not "open the first scroll down".
        if words.count >= 2, let m = match(part, values: values) { return m }
        if let previous, words.count <= 2 {
            let before = previous.split(separator: " ").map(String.init)
            if before.count >= 2 {
                for k in stride(from: before.count - 1, through: 1, by: -1) {
                    if let m = match((before[..<k] + words).joined(separator: " "), values: values) { return m }
                }
            }
        }
        return match(part, values: values)
    }

    // MARK: Several steps in one sentence (D-021 part B)

    // Not "next": it starts commands ("next desktop", "next tab").
    static let stepJoins: [[String]] = [["and", "then"], ["and", "after", "that"], ["after", "that"], ["and", "also"], ["and"], ["then"],
                                        ["also"]]
    static let pronouns: Set<String> = ["it", "this", "that", "them"]
    static let fillerWords: Set<String> = ["uh", "um", "so", "okay", "ok", "wait", "yeah", "oh", "please", "hey", "well", "hmm", "now",
                                           "mac", "tellmac", "telmac"]
    /// "after turning off Bluetooth": the verb as a command.
    static let gerunds: [String: String] = ["turning": "turn", "opening": "open", "closing": "close", "muting": "mute", "taking": "take",
                                            "switching": "switch", "putting": "put", "locking": "lock", "quitting": "quit", "hiding": "hide",
                                            "going": "go", "playing": "play", "pausing": "pause", "starting": "start", "stopping": "stop",
                                            "making": "make", "moving": "move", "saving": "save", "closing down": "close"]

    /// The steps of a sentence, in the order to run them. Split at commas and at "and", "then", "after that",
    /// "also"; "lock the screen after turning off Bluetooth" becomes "turn off Bluetooth", then "lock the
    /// screen". Parts that are only fillers ("uh", "wait", "Hey Mac") are dropped.
    public static func steps(of text: String) -> [String] {
        var out: [String] = []
        for segment in text.split(whereSeparator: { ",;".contains($0) }) {
            let words = normalize(String(segment))
            if let a = words.firstIndex(of: "after"), a > 0, a + 1 < words.count, let verb = gerunds[words[a + 1]] {
                out += splitAtJoins([verb] + Array(words[(a + 2)...])) + splitAtJoins(Array(words[..<a]))
                continue
            }
            out += splitAtJoins(words)
        }
        return out.filter { part in !part.split(separator: " ").allSatisfy { fillerWords.contains(String($0)) } }
    }

    static func splitAtJoins(_ words: [String]) -> [String] {
        var out: [[String]] = [[]]
        var i = 0
        while i < words.count {
            if let j = stepJoins.first(where: { i + $0.count <= words.count && Array(words[i..<(i + $0.count)]) == $0 }) {
                if !out[out.count - 1].isEmpty { out.append([]) }
                i += j.count
                continue
            }
            out[out.count - 1].append(words[i])
            i += 1
        }
        return out.filter { !$0.isEmpty }.map { $0.joined(separator: " ") }
    }

    /// A sentence of several steps, each a command TellMac knows: nil unless there are 2+ steps and every one
    /// matches. "it" / "this" means the app the last step was about; "there" the site or app it opened; "a new
    /// one" the thing the last step named; "open Safari on the left" is two steps.
    public func compoundPlan(_ text: String, values: SlotValues) -> [Match]? {
        let parts = Self.steps(of: text)
        guard parts.count > 1 else { return nil }
        var out: [Match] = []
        var previousPart: String?
        for part in parts {
            guard let ms = matchStep(part, after: previousPart, previous: out.last, values: values) else { return nil }
            for m in ms {
                // "That's it, thank you": the same command twice is one, unless it makes sense twice ("scroll down and
                // scroll down again") (T-026).
                if let last = out.last, last.command.id == m.command.id, last.slots == m.slots, !Self.repeatable.contains(m.command.id) { continue }
                out.append(m)
            }
            previousPart = part
        }
        return out.count > 1 ? out : nil
    }

    /// The values a command can't do without: the slots every way of saying it has. A model plan missing one ("search a
    /// site" with no site or words) can't run, so it isn't offered (T-027).
    public func missingSlots(_ commandID: String, _ slots: [String: String]) -> [String] {
        let sets = patterns.filter { commands[$0.command].id == commandID }.map { p in
            Set(p.tokens.compactMap { if case .slot(let s) = $0 { return s } else { return nil } })
        }
        guard var required = sets.first else { return [] }
        for s in sets.dropFirst() { required.formIntersection(s) }
        return required.filter { (slots[$0] ?? "").trimmingCharacters(in: .whitespaces).isEmpty }.sorted()
    }

    /// The values in a model plan that weren't said: a site, app or words the model made up ("open the website for
    /// OSXDaily.com" → macbook.com). Such a plan isn't offered, like one missing a value (T-029). A value counts as
    /// said when its words are in the sentence; when it is a name said with or without spaces or dots ("text edit"
    /// for TextEdit, "washington post" for washingtonpost.com); or when some of the sentence's words mean it on this
    /// Mac: a nickname ("chrome" for Google Chrome), the start of a Settings pane ("privacy"), a number ("seventy").
    /// A device, VPN or Focus name needs only one of its words: "my airpods" for AirPods Pro.
    /// With the command, a number said in another unit counts too, and one said in the wrong unit doesn't (T-031):
    /// keep-awake's 60 for "an hour", but not its 2 for "two hours".
    public static func unsaidSlots(_ slots: [String: String], in sentence: String, values: SlotValues,
                                   command: String? = nil) -> [String] {
        let words = normalize(sentence)
        let said = Set(words)
        func squash(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }
        let squashed = squash(words.filter { $0 != "dot" }.joined())
        let units = command.map { convertedNumbers($0, in: words) } ?? ([], [])
        return slots.compactMap { slot, value -> String? in
            if slot == "n", let n = Int(value) {
                if units.meant.contains(n) { return nil }
                if units.notMeant.contains(n) { return slot }
            }
            let v = normalize(value)
            if v.isEmpty || v.allSatisfy(said.contains) { return nil }
            if ["device", "name", "focus"].contains(slot), v.contains(where: { $0.count >= 3 && said.contains($0) }) { return nil }
            if slot == "site" {
                // Each part of the address but "www" and the ending: osxdaily.com needs "osxdaily".
                var labels = value.lowercased().split(separator: ".").map(String.init)
                if labels.first == "www" { labels.removeFirst() }
                if labels.count > 1 { labels.removeLast() }
                if labels.allSatisfy({ squash($0).count >= 2 && squashed.contains(squash($0)) }) { return nil }
            } else if namedSlots.contains(slot), squash(value).count >= 3, squashed.contains(squash(value)) {
                return nil
            }
            guard lookedUpSlots.contains(slot), !words.isEmpty else { return slot }
            let target = v.joined(separator: " "), number = Numbers.parse(value)
            for length in 1...min(6, words.count) {
                for start in 0...(words.count - length) {
                    let span = words[start..<(start + length)].joined(separator: " ")
                    if let r = values.value(slot, span, range: nil), normalizedText(r) == target { return nil }
                    if let n = number, Numbers.parse(span) == n { return nil }
                }
            }
            return slot
        }.sorted()
    }

    /// Slots holding a name, said with or without spaces.
    /// Numbers a sentence says in a command's own unit (T-031). keep-awake counts minutes: "an hour" means 60, "half an
    /// hour" 30, "an hour and a half" 90, "two hours" 120, and the 2 of "two hours" can't mean 2 minutes. set-volume is
    /// a percentage: "max" or "all the way up" means 100, "all the way down" 0, "half" 50.
    static func convertedNumbers(_ command: String, in w: [String]) -> (meant: Set<Int>, notMeant: Set<Int>) {
        switch command {
        case "keep-awake":
            var meant = Set<Int>(), notMeant = Set<Int>()
            for (i, word) in w.enumerated() where word == "hour" || word == "hours" {
                if i >= 2, w[i - 2] == "half", ["a", "an"].contains(w[i - 1]) { meant.insert(30); continue }
                var hours: Double?
                if i >= 1, ["a", "an"].contains(w[i - 1]) {
                    hours = 1
                } else if i >= 4, Array(w[(i - 3)..<i]) == ["and", "a", "half"], let k = Numbers.parse(w[i - 4]) {
                    hours = Double(k) + 0.5; notMeant.insert(k)  // "one and a half hours"
                } else {
                    for length in stride(from: min(3, i), through: 1, by: -1) {
                        if let k = Numbers.parse(w[(i - length)..<i].joined(separator: " ")) { hours = Double(k); notMeant.insert(k); break }
                    }
                }
                guard var h = hours else { continue }
                if i + 3 < w.count, Array(w[(i + 1)...(i + 3)]) == ["and", "a", "half"] { h += 0.5 }
                meant.insert(Int(h * 60))
            }
            return (meant, notMeant.subtracting(meant))
        case "set-volume":
            let s = " " + w.joined(separator: " ") + " "
            var meant = Set<Int>()
            if [" max ", " maximum ", " full ", " all the way up ", " loudest ", " highest "].contains(where: s.contains) { meant.insert(100) }
            if [" all the way down ", " minimum ", " lowest ", " silent "].contains(where: s.contains) { meant.insert(0) }
            if s.contains(" half ") { meant.insert(50) }
            return (meant, [])
        default:
            return ([], [])
        }
    }

    /// What "it" means in "turn it up" / "turn it down" (D-022): the volume, unless brightness was the last thing
    /// changed, a short while ago. Returns the command to run; words naming the sound keep it volume.
    public static func itMeans(_ id: String, in text: String, lastChanged: String?) -> String {
        guard lastChanged == "brightness", id == "volume-up" || id == "volume-down" else { return id }
        let w = Set(normalize(text))
        guard w.contains("it"),
              w.isDisjoint(with: ["volume", "sound", "music", "louder", "quieter", "softer", "loud", "quiet", "audio"]) else { return id }
        return id == "volume-up" ? "brightness-up" : "brightness-down"
    }

    /// What a command changes, for "it" (D-022): "volume", "brightness", or nil.
    public static func changes(_ id: String) -> String? {
        switch id {
        case "volume-up", "volume-down", "set-volume", "mute", "unmute": return "volume"
        case "brightness-up", "brightness-down": return "brightness"
        default: return nil
        }
    }

    static let namedSlots: Set<String> = ["app", "app1", "app2", "browser", "engine", "pane", "assistant", "shortcut", "folder"]
    /// Slots whose value can differ from the words said: nicknames, pane starts, numbers, keys, positions.
    static let lookedUpSlots: Set<String> = ["app", "app1", "app2", "browser", "pane", "assistant", "key", "index", "ordinal", "n", "site"]

    /// Commands that make sense twice in a row.
    public static let repeatable: Set<String> = ["next-desktop", "previous-desktop", "next-tab", "previous-tab", "volume-up", "volume-down",
                                                 "brightness-up", "brightness-down", "scroll-down", "scroll-up", "undo", "redo",
                                                 "press-key", "escape", "close-tab", "reopen-tab", "press-enter", "window-bigger", "window-smaller"]

    /// Whether every step of the sentence is a command on its own, without borrowing a verb from the step before.
    /// Then a whole-sentence match that swallowed the second command ("click the search bar and type cats") gives
    /// way to the steps, while "search for salt and pepper shakers" stays one search.
    public func splitsCleanly(_ text: String, values: SlotValues) -> Bool {
        let parts = Self.steps(of: text)
        guard parts.count > 1 else { return false }
        let matches = parts.map { match($0, values: values) }
        guard matches.allSatisfy({ $0 != nil }) else { return false }
        // Two or more different commands: "that's it, thank you" is one command said twice, not two steps.
        return Set(matches.map { $0!.command.id }).count > 1
    }

    func matchStep(_ part: String, after previousPart: String?, previous: Match?, values: SlotValues) -> [Match]? {
        var words = Matcher.normalize(part)
        while let f = words.first, ["then", "also", "and"].contains(f) { words.removeFirst() }
        guard !words.isEmpty else { return [] }
        // "… there" / "… here": where the last step went.
        var there = false
        if words.count > 1, let l = words.last, ["there", "here"].contains(l) { words.removeLast(); there = true }
        let text = words.joined(separator: " ")
        // "open Safari on the left": open it, then snap it to that side.
        if words.count >= 5, ["open", "launch", "start"].contains(words[0]),
           let on = words.lastIndex(where: { $0 == "on" || $0 == "to" }), on >= 2, on + 2 < words.count, words[on + 1] == "the",
           let side = words[(on + 2)...].first, ["left", "right"].contains(side),
           let open = match("open " + words[1..<on].joined(separator: " "), values: values), open.command.id == "open-app",
           let snap = commands.first(where: { $0.id == side + "-half" }) {
            return [open, Match(command: snap, slots: [:], phrase: "\(side) half", fixedWords: 2)]
        }
        // "hide it", "quit it", "close it": the app the last step was about.
        if let app = previous?.slots["app"] ?? previous?.slots["browser"], let i = words.firstIndex(where: { Self.pronouns.contains($0) }) {
            var w = words
            w[i] = app.lowercased()
            if let m = match(w.joined(separator: " "), values: values), m.slots["app"] != nil { return [m] }
        }
        // "close this tab and open a new one": a new tab.
        if let one = words.lastIndex(of: "one"), one > 0, words[one - 1] == "new", let previousPart,
           let noun = Matcher.normalize(previousPart).last(where: { ["tab", "window", "note", "folder", "document"].contains($0) }) {
            var w = words
            w[one] = noun
            if let m = match(w.joined(separator: " "), values: values) { return [m] }
        }
        if let m = match(text, values: values) { return [afterSite(m, previous: previous, there: there, values: values)] }
        if let previousPart, let m = matchPart(text, after: previousPart, values: values) { return [m] }
        return nil
    }

    /// A web search right after opening a site TellMac can search ("open YouTube, then search for cooking videos")
    /// searches that site.
    func afterSite(_ m: Match, previous: Match?, there: Bool, values: SlotValues) -> Match {
        guard m.command.id == "web-search", let previous, previous.command.id == "open-site", let site = previous.slots["site"],
              let engine = values.value("engine", site, range: nil), let text = m.slots["text"],
              let search = commands.first(where: { $0.id == "search-site" }) else { return m }
        return Match(command: search, slots: ["engine": engine, "text": text], phrase: "search {engine} for {text}", fixedWords: m.fixedWords)
    }

    /// Polite words that may come before or after a command (T-009).
    static let leadingFillers = wakeForms + [["please"], ["can", "you"], ["could", "you"], ["would", "you"], ["will", "you"],
                                 ["hey"], ["ok"], ["okay"], ["uh"], ["um"], ["so"], ["yeah"], ["oh"], ["wait"],
                                 // A wish said as one: "I want to see my downloads" is "see my downloads" (T-046).
                                 ["i", "want", "to"], ["i", "wanna"], ["i'd", "like", "to"], ["i", "would", "like", "to"],
                                 ["i", "need", "to"], ["let", "me"], ["can", "i"], ["could", "i"]]

    /// How the recognizer writes the wake words "TellMac" and "Hey Mac" (F-017), longest first. A command
    /// may start with one whichever way it was heard (the talk key, always-on, a file).
    public static let wakeForms: [[String]] = [
        ["hey", "tell", "mac"], ["they", "tell", "mac"], ["ok", "tell", "mac"], ["okay", "tell", "mac"],
        ["hey", "tellmac"], ["ok", "tellmac"], ["okay", "tellmac"],
        ["hey", "mac"], ["k", "mac"], ["tell", "mac"], ["hotel", "mac"], ["tellmac"], ["telmac"],
    ]
    static let trailingFillers = [["please"], ["for", "me"], ["thanks"], ["thank", "you"], ["now"], ["again"], ["one", "more", "time"]]
    /// Commands whose website or search may open in a named browser: "… in Safari".
    static let browserCommands: Set<String> = ["open-site", "web-search", "search-site"]

    /// The best match for the text, or nil when nothing fits. Tries the words as said; then without
    /// polite words; then without a leading "open" or "show"; then without "in <browser>" at the end.
    public func match(_ text: String, values: SlotValues) -> Match? {
        if let m = matchAsSaid(text, values: values) { return adjusted(m, values: values) }
        // A web address on its own ("github.com") opens it (T-023).
        let words = Matcher.normalize(text)
        if words.count == 1, words[0].contains("."), let site = values.value("site", words[0], range: nil),
           let open = commands.first(where: { $0.id == "open-site" }) {
            return Match(command: open, slots: ["site": site], phrase: "{site}", fixedWords: 0)
        }
        return nil
    }

    static let browsers: Set<String> = ["Safari", "Google Chrome", "Firefox", "Arc", "Microsoft Edge", "Brave Browser", "Opera",
                                        "Vivaldi", "Orion", "Zen", "Comet", "Chromium"]

    /// Searches said more naturally (T-022): "search for github.com in Chrome" is a search in Chrome, not for
    /// "github.com in chrome"; and a web address on its own opens that site rather than searching for it.
    func adjusted(_ m: Match, values: SlotValues) -> Match {
        guard Self.browserCommands.contains(m.command.id), var text = m.slots["text"] ?? m.slots["site"] else { return m }
        var slots = m.slots
        // "… on this", "… here": the browser in front, which is where these open anyway (Runner).
        if let r = text.range(of: #"\s+(on|in)\s+(this|here|this tab|this page|this browser|this window|the current tab)$|\s+here$"#, options: .regularExpression) {
            text = String(text[..<r.lowerBound])
            slots[m.slots["text"] != nil ? "text" : "site"] = text
        }
        let w = text.split(separator: " ").map(String.init)
        if slots["browser"] == nil, w.count > 2, let at = w.lastIndex(where: { ["in", "on", "using", "with"].contains($0) }), at > 0,
           let browser = values.value("browser", w[(at + 1)...].joined(separator: " "), range: nil), Self.browsers.contains(browser) {
            text = w[..<at].joined(separator: " ")
            slots["browser"] = browser
            slots[m.slots["text"] != nil ? "text" : "site"] = text
        }
        if m.command.id == "web-search", !text.contains(" "), text.contains("."), values.value("site", text, range: nil) != nil,
           let site = commands.first(where: { $0.id == "open-site" }) {
            var siteSlots = ["site": text]
            siteSlots["browser"] = slots["browser"]
            return Match(command: site, slots: siteSlots, phrase: m.phrase, fixedWords: m.fixedWords)
        }
        return Match(command: m.command, slots: slots, phrase: m.phrase, fixedWords: m.fixedWords)
    }

    func matchAsSaid(_ text: String, values: SlotValues) -> Match? {
        var words = Matcher.normalize(text)
        if let m = exact(words, values) { return m }
        var trimmed = true
        while trimmed {
            trimmed = false
            for f in Self.leadingFillers where words.count > f.count && Array(words.prefix(f.count)) == f {
                words.removeFirst(f.count); trimmed = true
            }
            for f in Self.trailingFillers where words.count > f.count && Array(words.suffix(f.count)) == f {
                words.removeLast(f.count); trimmed = true
            }
        }
        if let m = exact(words, values) { return m }
        if words.count > 1, ["open", "show"].contains(words[0]), let m = exact(Array(words.dropFirst()), values) { return m }
        // "… in Safari": only for opening a website or a search, and only for a real app.
        if words.count > 2, let at = words.lastIndex(where: { ["in", "on", "using", "and"].contains($0) }), at > 0, at < words.count - 1,
           let browser = values.value("browser", words[(at + 1)...].joined(separator: " "), range: nil),
           let m = exact(Array(words[..<at]), values), Self.browserCommands.contains(m.command.id) {
            var slots = m.slots
            slots["browser"] = browser
            return Match(command: m.command, slots: slots, phrase: m.phrase + " in {browser}", fixedWords: m.fixedWords)
        }
        // Last: allow one word that sounds the same ("machine control" for "mission control").
        if let m = exact(words, values, soundAlike: 1) { return m }
        if words.count > 1, ["open", "show"].contains(words[0]), let m = exact(Array(words.dropFirst()), values, soundAlike: 1) { return m }
        return nil
    }

    /// A rough sound-alike key (a simplified Metaphone): "machine" and "mission" both give "mxn",
    /// "safari" and "sapphire" both "sfr".
    public static func soundKey(_ word: String) -> String {
        // Doubled letters count once ("sapphire" → "saphire"), before the letter-group rules.
        var s = ""
        for ch in word.lowercased() where ch.isLetter && ch != s.last { s.append(ch) }
        guard let first = s.first else { return "" }
        for (a, b) in [("ssio", "xo"), ("ssia", "xa"), ("tch", "x"), ("sch", "sk"), ("tio", "xo"), ("tia", "xa"), ("sio", "xo"),
                       ("sia", "xa"), ("ch", "x"), ("sh", "x"), ("ph", "f"), ("th", "0"), ("ck", "k"), ("gh", ""), ("wr", "r"),
                       ("kn", "n"), ("wh", "w"), ("ce", "se"), ("ci", "si"), ("cy", "sy"), ("dg", "j"), ("ge", "je"), ("gi", "ji"),
                       ("c", "k"), ("q", "k"), ("x", "ks"), ("z", "s")] {
            s = s.replacingOccurrences(of: a, with: b)
        }
        var out = ""
        for (i, ch) in s.enumerated() {
            if i > 0, "aeiouy".contains(ch) { continue }
            if let last = out.last, last == ch { continue }
            out.append(ch)
        }
        _ = first
        return out
    }

    func exact(_ words: [String], _ values: SlotValues, soundAlike: Int = 0) -> Match? {
        guard !words.isEmpty else { return nil }
        var best: (pattern: Pattern, slots: [String: String], slotWords: Int)?
        for p in patterns {
            guard let slots = fit(p.tokens, words, values: values, command: commands[p.command], soundAlike: soundAlike) else { continue }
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
    func fit(_ tokens: [Token], _ words: [String], values: SlotValues, command: Command, soundAlike: Int = 0) -> [String: String]? {
        var budget = soundAlike
        func go(_ t: Int, _ w: Int, _ slots: [String: String]) -> [String: String]? {
            if t == tokens.count { return w == words.count ? slots : nil }
            switch tokens[t] {
            case .word(let word):
                guard w < words.count else { return nil }
                if words[w] == word { return go(t + 1, w + 1, slots) }
                // One sound-alike word of at least 4 letters, when allowed.
                guard budget > 0, word.count >= 4, words[w].count >= 4,
                      Matcher.soundKey(word) == Matcher.soundKey(words[w]) else { return nil }
                budget -= 1
                if let done = go(t + 1, w + 1, slots) { return done }
                budget += 1
                return nil
            case .slot(let name):
                // Leave at least one word for each later token.
                let after = tokens.count - t - 1
                guard words.count - w - after >= 1 else { return nil }
                for end in (w + 1)...(words.count - after) {
                    let value = words[w..<end].joined(separator: " ")
                    if let earlier = slots[name], Matcher.normalizedText(earlier) != value { continue }
                    var accepted = values.value(name, value, range: command.ranges?[name], command: command.id)
                    if accepted == nil, budget > 0, let alike = values.soundAlike(name, value) { accepted = alike; budget -= 1 }
                    guard let accepted else { continue }
                    var next = slots
                    next[name] = accepted
                    if let done = go(t + 1, end, next) { return done }
                }
                return nil
            }
        }
        return go(0, 0, [:])
    }
}
