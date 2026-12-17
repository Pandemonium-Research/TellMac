// Free-form speech to TellMac commands with Apple's on-device language model (DECISIONS.md D-011).
// Used only when the fast matcher doesn't recognize a sentence. The model can only answer in a fixed
// structure: up to 4 steps, each one of TellMac's command names with slot values, plus a short reply.
// TellMac then checks every step against its own list before anything runs, and each step runs with
// its usual safety level (D-007).

import Foundation
import FoundationModels
import NaturalLanguage

public struct PlanStep: Sendable, Codable, Equatable {
    public let commandID: String
    public let slots: [String: String]
    public init(commandID: String, slots: [String: String]) { self.commandID = commandID; self.slots = slots }
}

public struct Plan: Sendable {
    public let steps: [PlanStep]
    /// What the model said when nothing fits, or why a step was refused.
    public let reply: String
    /// How long the model took, in milliseconds.
    public let modelMs: Double
}

@available(macOS 26.0, *)
public final class Planner: @unchecked Sendable {
    let catalog: Catalog
    let values: SlotValues
    let usable: [Command]
    let lines: [String]
    let embedding: NLEmbedding?
    let vectors: [[Double]]
    let stems: [Set<String>]

    public static var isAvailable: Bool {
        if case .available = SystemLanguageModel.default.availability { return true }
        return false
    }

    static let rules = """
        You turn a spoken request for a Mac into TellMac commands. Put the commands that do what the \
        user asks in steps, in the order they should run, as few as possible. Put the words for each \
        slot in values, as the user said them (app names, website names, search words, numbers). \
        Use reply only when no command fits; then steps is empty. The reply is a short sentence for the \
        user, never a command id.
        Rules:
        - Websites such as YouTube, GitHub or Gmail are sites, not apps. To find something on a site, \
        use search-site with the site as engine and the search words as text.
        - Questions about the Mac itself (battery, Wi-Fi, IP address) use the command that shows it.
        - Never invent commands; use only the ones listed.
        Examples:
        "how charged is my laptop" -> steps: battery
        "open notes and make it fill the screen" -> steps: open-app [app: notes], fill-screen
        "look up pasta recipes on google" -> steps: search-site [engine: google, text: pasta recipes]
        "watch the latest cat videos on youtube" -> steps: search-site [engine: youtube, text: latest cat videos]
        """

    public init(catalog: Catalog, values: SlotValues) throws {
        self.catalog = catalog
        self.values = values
        // Commands that can actually run; ones marked "later" aren't offered.
        usable = catalog.commands.filter { $0.status != .later }
        var texts: [String] = []
        var lines: [String] = []
        var stems: [Set<String>] = []
        for c in usable {
            let examples = c.say.compactMap { try? Phrase.expand($0).first }
            let slots = c.slots.isEmpty ? "" : " [" + c.slots.joined(separator: ", ") + "]"
            let shown = examples.prefix(3).map { "\"\($0)\"" }.joined(separator: ", ")
            lines.append("\(c.id)\(slots): \(c.title)" + (shown.isEmpty ? "" : " (e.g. \(shown))"))
            texts.append(c.title + ". " + examples.joined(separator: ". "))
            stems.append(Set(texts.last!.split(whereSeparator: { !$0.isLetter }).map { Planner.stem(String($0)) }.filter { $0.count >= 4 }))
        }
        self.lines = lines
        self.stems = stems
        let english = NLEmbedding.sentenceEmbedding(for: .english)
        embedding = english
        vectors = texts.map { english?.vector(for: $0) ?? [] }
    }

    static func stem(_ word: String) -> String { String(word.lowercased().prefix(5)) }

    static func cosine(_ a: [Double], _ b: [Double]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var dot = 0.0, na = 0.0, nb = 0.0
        for i in a.indices { dot += a[i] * b[i]; na += a[i] * a[i]; nb += b[i] * b[i] }
        return dot / ((na * nb).squareRoot() + 1e-9)
    }

    /// The commands most related to the sentence: the 20 closest in meaning (Apple's on-device sentence
    /// embedding), plus any sharing a word stem with it, up to 28. A short list keeps the model fast
    /// and less distracted.
    /// The ids of the commands most related to a sentence (used for training data and at run time).
    public func candidateIDs(_ text: String) -> [String] { candidates(text).map { usable[$0].id } }

    /// Commands that can run (not "later").
    public var usableCommands: [Command] { usable }

    /// Checks a proposed call the way a model's plan is checked: a real command, its own slots, values
    /// TellMac accepts. Returns the accepted values, or why it was refused.
    public func validate(_ id: String, _ slots: [String: String]) -> Result<[String: String], RunError> {
        guard let command = catalog.command(id), command.status != .later else { return .failure(.notFound("no command \(id)")) }
        var out: [String: String] = [:]
        for (name, raw) in slots {
            guard command.slots.contains(name) else { return .failure(.badSlot("\(id) has no {\(name)}")) }
            guard let v = values.value(name, Matcher.normalize(raw).joined(separator: " "), range: command.ranges?[name], command: command.id) else {
                return .failure(.badSlot("\"\(raw)\" isn't a \(name) TellMac knows"))
            }
            out[name] = v
        }
        return .success(out)
    }

    func candidates(_ text: String) -> [Int] {
        let q = embedding?.vector(for: text) ?? []
        let similarity = vectors.map { Planner.cosine(q, $0) }
        let byMeaning = usable.indices.sorted { similarity[$0] > similarity[$1] }
        var chosen = Array(byMeaning.prefix(20))
        let words = Set(text.split(whereSeparator: { !$0.isLetter }).map { Planner.stem(String($0)) }.filter { $0.count >= 4 })
        for i in byMeaning where !chosen.contains(i) && !stems[i].isDisjoint(with: words) {
            if chosen.count >= 28 { break }
            chosen.append(i)
        }
        return chosen
    }

    func schema(for commands: [Command]) throws -> GenerationSchema {
        var names: [String] = []
        for c in commands { for s in c.slots where !names.contains(s) { names.append(s) } }
        if names.isEmpty { names = ["none"] }
        let value = DynamicGenerationSchema(name: "SlotValue", properties: [
            .init(name: "slot", schema: DynamicGenerationSchema(name: "SlotName", anyOf: names)),
            .init(name: "value", schema: DynamicGenerationSchema(type: String.self)),
        ])
        let step = DynamicGenerationSchema(name: "Step", properties: [
            .init(name: "command", schema: DynamicGenerationSchema(name: "CommandID", anyOf: commands.map(\.id))),
            .init(name: "values", schema: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(referenceTo: "SlotValue"), minimumElements: 0, maximumElements: 3)),
        ])
        let plan = DynamicGenerationSchema(name: "Plan", properties: [
            .init(name: "steps", schema: DynamicGenerationSchema(arrayOf: DynamicGenerationSchema(referenceTo: "Step"), minimumElements: 0, maximumElements: 4)),
            .init(name: "reply", schema: DynamicGenerationSchema(type: String.self)),
        ])
        return try GenerationSchema(root: plan, dependencies: [step, value])
    }

    func instructions(for picked: [Int]) -> String {
        Planner.rules + "\nCommands (id [slots]: what it does (example)):\n" + picked.map { lines[$0] }.joined(separator: "\n")
    }

    /// Loads the model so the first request is fast.
    public func prewarm() {
        LanguageModelSession(instructions: Planner.rules).prewarm()
    }

    /// The on-device model's context size in tokens.
    @available(macOS 26.4, *)
    public static var contextSize: Int { SystemLanguageModel.default.contextSize }

    /// How many tokens the instructions take for a sentence.
    @available(macOS 26.4, *)
    public func instructionTokens(for text: String = "open safari and go to youtube") async -> Int? {
        try? await SystemLanguageModel.default.tokenCount(for: Instructions(instructions(for: candidates(text))))
    }

    public func plan(_ text: String) async throws -> Plan {
        let picked = candidates(text)
        let commands = picked.map { usable[$0] }
        let session = LanguageModelSession(instructions: instructions(for: picked))
        let start = Date()
        let response = try await session.respond(to: text, schema: try schema(for: commands), includeSchemaInPrompt: true,
                                                 options: GenerationOptions(temperature: 0, maximumResponseTokens: 200))
        let ms = Date().timeIntervalSince(start) * 1000
        let content = response.content
        let reply = (try? content.value(String.self, forProperty: "reply")) ?? ""
        var steps: [PlanStep] = []
        var problems: [String] = []
        for step in (try? content.value([GeneratedContent].self, forProperty: "steps")) ?? [] {
            guard let id = try? step.value(String.self, forProperty: "command"), let command = catalog.command(id) else { continue }
            var slots: [String: String] = [:]
            for v in (try? step.value([GeneratedContent].self, forProperty: "values")) ?? [] {
                guard let name = try? v.value(String.self, forProperty: "slot"),
                      let raw = try? v.value(String.self, forProperty: "value") else { continue }
                // Only the command's own slots, with values TellMac accepts ("chrome" → Google Chrome).
                guard command.slots.contains(name) else { continue }
                let words = Matcher.normalize(raw).joined(separator: " ")
                if let accepted = values.value(name, words, range: command.ranges?[name]) {
                    slots[name] = accepted
                } else {
                    problems.append("\(id): \"\(raw)\" isn't a \(name) TellMac knows")
                }
            }
            steps.append(PlanStep(commandID: id, slots: slots))
        }
        if !problems.isEmpty { return Plan(steps: [], reply: problems.joined(separator: "; "), modelMs: ms) }
        return Plan(steps: steps, reply: reply, modelMs: ms)
    }
}

/// Turns a sentence into steps: learned sentences first, then the fast matcher, then the sentence
/// split at "and"/"then" with each part matched (parts that don't match go to the model one by one),
/// then the whole sentence to the model (D-011).
@available(macOS 26.0, *)
public struct Understanding: Sendable {
    public enum Source: String, Sendable { case learned, fast, parts, model, none }
    public let steps: [PlanStep]
    public let source: Source
    public let reply: String
    public let modelMs: Double
}

@available(macOS 26.0, *)
extension Planner {
    static let joins: [[String]] = [["and", "then"], [",", "then"], ["and"], ["then"]]

    /// The sentence split at "and" / "then" into parts of words.
    static func parts(_ words: [String]) -> [[String]] {
        var out: [[String]] = [[]]
        var i = 0
        while i < words.count {
            if let j = joins.first(where: { j in i + j.count <= words.count && Array(words[i..<(i + j.count)]) == j }) {
                if !out[out.count - 1].isEmpty { out.append([]) }
                i += j.count
                continue
            }
            out[out.count - 1].append(words[i])
            i += 1
        }
        return out.filter { !$0.isEmpty }
    }

    public func understand(_ text: String, matcher: Matcher, useModel: Bool = true) async throws -> Understanding {
        if let steps = Learned.lookup(text) { return Understanding(steps: steps, source: .learned, reply: "", modelMs: 0) }
        if let m = matcher.match(text, values: values) {
            return Understanding(steps: [PlanStep(commandID: m.command.id, slots: m.slots)], source: .fast, reply: "", modelMs: 0)
        }
        let parts = Planner.parts(Matcher.normalize(text))
        var modelMs = 0.0
        // Split only when at least one part is a command by itself; otherwise the parts belong together
        // ("put chrome on the left and safari on the right").
        if parts.count > 1, parts.contains(where: { matcher.match($0.joined(separator: " "), values: values) != nil }) {
            var steps: [PlanStep] = []
            var usedModel = false
            for part in parts {
                let sentence = part.joined(separator: " ")
                if let m = matcher.match(sentence, values: values) {
                    steps.append(PlanStep(commandID: m.command.id, slots: m.slots))
                } else if part.count >= 2, useModel {
                    let plan = try await self.plan(sentence)
                    modelMs += plan.modelMs
                    usedModel = true
                    guard !plan.steps.isEmpty else { steps = []; break }
                    steps += plan.steps
                } else {
                    steps = []
                    break
                }
            }
            if !steps.isEmpty { return Understanding(steps: steps, source: usedModel ? .model : .parts, reply: "", modelMs: modelMs) }
        }
        guard useModel else { return Understanding(steps: [], source: .none, reply: "", modelMs: 0) }
        let plan = try await self.plan(text)
        return Understanding(steps: plan.steps, source: plan.steps.isEmpty ? .none : .model, reply: plan.reply, modelMs: modelMs + plan.modelMs)
    }
}

/// Sentences the model has turned into commands that then ran without error, so the next time
/// they run instantly (D-011). Kept in ~/Library/Application Support/TellMac/learned.json.
public enum Learned {
    public struct Entry: Codable, Sendable { public let phrase: String; public let steps: [PlanStep] }

    static var url: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/TellMac/learned.json")
    }

    public static func all() -> [Entry] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Entry].self, from: data)) ?? []
    }

    public static func lookup(_ text: String) -> [PlanStep]? {
        let phrase = Matcher.normalize(text).joined(separator: " ")
        return all().first { $0.phrase == phrase }?.steps
    }

    public static func save(_ text: String, _ steps: [PlanStep]) {
        let phrase = Matcher.normalize(text).joined(separator: " ")
        guard !phrase.isEmpty, !steps.isEmpty else { return }
        var entries = all().filter { $0.phrase != phrase }
        entries.append(Entry(phrase: phrase, steps: steps))
        write(entries)
    }

    /// Removes a learned sentence; returns whether there was one.
    @discardableResult
    public static func forget(_ text: String) -> Bool {
        let phrase = Matcher.normalize(text).joined(separator: " ")
        let entries = all()
        let kept = entries.filter { $0.phrase != phrase }
        write(kept)
        return kept.count != entries.count
    }

    static func write(_ entries: [Entry]) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try? encoder.encode(entries).write(to: url, options: .atomic)
    }
}
