// One example sentence per command, for testing the matcher and speech engines (TESTS.md T-008):
// the first way of saying it, with each {slot} filled by an everyday value.

import Foundation

public struct Sample: Sendable {
    public let commandID: String
    public let text: String
    public let slots: [String: String]
}

public enum Samples {
    /// Example values for each slot name. Numbers are written as digits; speech may give words.
    public static let values: [String: String] = [
        "app": "Safari", "app1": "Notes", "app2": "Safari", "text": "weather today", "site": "github",
        "engine": "youtube", "pane": "Bluetooth", "device": "MacBook Air Speakers", "focus": "Work",
        "name": "office", "shortcut": "Morning", "file": "project report", "folder": "downloads",
        "field": "search bar", "assistant": "claude", "label": "done", "ordinal": "second", "thing": "note", "area": "left", "index": "2", "key": "escape",
    ]

    /// Slot values that make every sample valid: the apps above plus the catalog's sites and engines.
    public static func slotValues(catalog: Catalog, apps: [String] = []) -> SlotValues {
        SlotValues(apps: apps + ["Safari", "Notes"], websites: Set(catalog.websites.keys),
                   searchEngines: Set(catalog.searchEngines.keys), panes: ["Bluetooth", "Wi-Fi", "Battery"],
                   shortcuts: ["Morning"])
    }

    public static func all(_ catalog: Catalog) -> [Sample] {
        catalog.commands.compactMap { c in
            guard let phrase = c.say.first, let first = try? Phrase.expand(phrase).first else { return nil }
            var slots: [String: String] = [:]
            var text = first
            for name in Phrase.slots(in: first) {
                var value = values[name] ?? "something"
                if name == "n" { value = String(c.ranges?["n"].map { min(max(3, $0[0]), $0[1]) } ?? 3) }
                slots[name] = value
                text = text.replacingOccurrences(of: "{\(name)}", with: value)
            }
            return Sample(commandID: c.id, text: text, slots: slots)
        }
    }
}
