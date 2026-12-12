// The user's settings (DECISIONS.md D-017), kept in ~/Library/Application Support/TellMac/settings.json.
// TellMac.app's Settings window will show them; until then `tellmac settings` lists and changes them.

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

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        caption = (try? c.decodeIfPresent(Caption.self, forKey: .caption)) ?? .words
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
          "what the pill shows while you speak: your words, or the command they match so far")]
    }

    /// Sets one setting from text; returns an error message when the name or value isn't known.
    public mutating func set(_ name: String, _ value: String) -> String? {
        switch name {
        case "caption":
            guard let c = Caption(rawValue: value) else { return "caption is one of: \(Caption.allCases.map(\.rawValue).joined(separator: ", "))" }
            caption = c
            return nil
        default:
            return "no setting called \(name); there is: caption"
        }
    }
}
