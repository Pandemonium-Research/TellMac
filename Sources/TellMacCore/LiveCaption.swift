// The pill's live words while you speak (DECISIONS.md D-017), in the style the user picks
// (`tellmac settings caption`): their words tidied, or the command those words match so far.

import Foundation

public enum LiveCaption {
    public static let fillers: Set<String> = ["um", "umm", "uh", "uhh", "uh-huh", "er", "erm", "hmm", "hm", "mm", "ah"]

    /// Without filler words ("um", "uh"), and without punctuation left hanging at the start or end.
    public static func tidy(_ text: String) -> String {
        let kept = text.split(separator: " ").filter { w in
            !fillers.contains(w.lowercased().trimmingCharacters(in: .punctuationCharacters))
        }
        let edges = CharacterSet.whitespaces.union(.punctuationCharacters).subtracting(CharacterSet(charactersIn: "?"))
        return kept.joined(separator: " ").trimmingCharacters(in: edges)
    }

    /// The caption for the words heard so far (the wake word already taken off): nil when there's nothing to show.
    public static func caption(_ words: String, style: Settings.Caption, matcher: Matcher, values: SlotValues) -> String? {
        let text = tidy(words)
        guard !text.isEmpty else { return nil }
        if style == .intent, let intent = intent(text, matcher: matcher, values: values) { return "→ " + intent }
        return text
    }

    /// The command the words match so far, said plainly: "Open Safari", "Open Safari, then open youtube".
    public static func intent(_ text: String, matcher: Matcher, values: SlotValues) -> String? {
        if let m = matcher.match(text, values: values) { return said(m) }
        let parts = Matcher.parts(of: text)
        guard parts.count > 1 else { return nil }
        var labels: [String] = []
        for i in parts.indices {
            guard let m = matcher.matchPart(parts[i], after: i > 0 ? parts[i - 1] : nil, values: values) else { return nil }
            let s = said(m)
            labels.append(i == 0 ? s : s.prefix(1).lowercased() + s.dropFirst())
        }
        return labels.joined(separator: ", then ")
    }

    static let ordinalWords = [1: "first", 2: "second", 3: "third", 4: "fourth", 5: "fifth", 6: "sixth", 7: "seventh",
                               8: "eighth", 9: "ninth", 10: "tenth"]

    /// A match as words: the way of saying it that matched, with its slots filled in ("open {app}" → "Open Safari").
    public static func said(_ m: Match) -> String {
        var out = m.phrase
        for (name, value) in m.slots {
            var v = value
            if name == "ordinal", let n = Int(value) { v = ordinalWords[n] ?? value }
            out = out.replacingOccurrences(of: "{\(name)}", with: v)
        }
        return out.prefix(1).uppercased() + out.dropFirst()
    }
}
