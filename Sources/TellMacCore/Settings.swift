// The user's settings (DECISIONS.md D-017), kept in ~/Library/Application Support/TellMac/settings.json.
// TellMac.app's menu and Settings window show them; `tellmac settings` lists and changes them too.

import Foundation

public struct Settings: Codable, Sendable {
    /// What the pill's caption line shows while you speak.
    public enum Caption: String, Codable, Sendable, CaseIterable {
        /// Your words as you speak, without "Hey Mac" and fillers like "um".
        case words
        /// The command your words match so far ("Open Safari"); your words while they match none yet.
        case intent
    }

    public var caption: Caption = .words
    /// Listen for "Hey Mac" and "TellMac" as well as the talk key (TellMac.app; `tellmac listen --wake`).
    public var wakeWord = false
    /// TellMac.app's first-run setup was finished (D-019); until then the app opens it at launch.
    public var setupDone = false
    /// The key held to speak (D-027); conversation mode is the same with ⇧.
    public var talkKey = TalkKey.standard

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        caption = (try? c.decodeIfPresent(Caption.self, forKey: .caption)) ?? .words
        wakeWord = (try? c.decodeIfPresent(Bool.self, forKey: .wakeWord)) ?? false
        setupDone = (try? c.decodeIfPresent(Bool.self, forKey: .setupDone)) ?? false
        // A key the rules don't allow (an edited file, or rules changed since) falls back to ⌥Space.
        let key = (try? c.decodeIfPresent(TalkKey.self, forKey: .talkKey)) ?? .standard
        talkKey = key.ruleProblem == nil ? key : .standard
    }

    public static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/TellMac/settings.json")
    }

    public static func load() -> Settings {
        guard let data = try? Data(contentsOf: url), let s = try? JSONDecoder().decode(Settings.self, from: data) else { return Settings() }
        return s
    }

    public func save() throws {
        try FileManager.default.createDirectory(at: Self.url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: Self.url, options: .atomic)
    }

    /// Each setting with its value and choices, for `tellmac settings`.
    public var described: [(name: String, value: String, choices: String, about: String)] {
        [("caption", caption.rawValue, Caption.allCases.map(\.rawValue).joined(separator: "|"),
          "what the pill shows while you speak: your words, or the command they match so far"),
         ("wake-word", wakeWord ? "on" : "off", "on|off", "TellMac.app also listens for “Hey Mac” and “TellMac”"),
         ("talk-key", talkKey.text, "keys joined by +, e.g. opt+space, ctrl+opt+t, opt+cmd+k",
          "the key you hold to speak; conversation mode is the same with ⇧ (\(talkKey.conversationText))")]
    }

    /// Sets one setting from text; returns an error message when the name or value isn't known.
    public mutating func set(_ name: String, _ value: String) -> String? {
        switch name {
        case "caption":
            guard let c = Caption(rawValue: value) else { return "caption is one of: \(Caption.allCases.map(\.rawValue).joined(separator: ", "))" }
            caption = c
            return nil
        case "wake-word":
            guard ["on", "off"].contains(value) else { return "wake-word is on or off" }
            wakeWord = value == "on"
            return nil
        case "talk-key":
            guard let key = TalkKey.parse(value) else { return "talk-key is keys joined by +, like opt+space, ctrl+opt+t or opt+cmd+k" }
            if let problem = key.problem { return problem }
            talkKey = key
            return nil
        default:
            return "no setting called \(name); there are: caption, wake-word, talk-key"
        }
    }
}
