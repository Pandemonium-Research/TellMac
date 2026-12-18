// The trained command model (DECISIONS.md D-012, D-013): Google's FunctionGemma 270M, fine-tuned on TellMac's
// commands (training/), merged and stored in 8-bit, run on the GPU with Apple's MLX. Given a sentence the fast
// matcher doesn't know, it writes function calls such as `call:open_app{app:<escape>Safari<escape>}`. TellMac
// checks every call against its own command list, and reports how sure the model was: the lowest probability
// of any token it wrote. Plans under 95% are shown and wait for a click or ⌥Return before running.

import Foundation
import MLX
import MLXLLM
import MLXLMCommon
import TellMacCore
import Tokenizers

/// swift-transformers' tokenizer, seen through MLXLMCommon's tokenizer protocol.
struct TokenizerBridge: MLXLMCommon.Tokenizer {
    let upstream: any Tokenizers.Tokenizer
    func encode(text: String, addSpecialTokens: Bool) -> [Int] { upstream.encode(text: text, addSpecialTokens: addSpecialTokens) }
    func decode(tokenIds: [Int], skipSpecialTokens: Bool) -> String { upstream.decode(tokens: tokenIds, skipSpecialTokens: skipSpecialTokens) }
    func convertTokenToId(_ token: String) -> Int? { upstream.convertTokenToId(token) }
    func convertIdToToken(_ id: Int) -> String? { upstream.convertIdToToken(id) }
    var bosToken: String? { upstream.bosToken }
    var eosToken: String? { upstream.eosToken }
    var unknownToken: String? { upstream.unknownToken }
    func applyChatTemplate(messages: [[String: any Sendable]], tools: [[String: any Sendable]]?,
                           additionalContext: [String: any Sendable]?) throws -> [Int] {
        do {
            return try upstream.applyChatTemplate(messages: messages, tools: tools, additionalContext: additionalContext)
        } catch Tokenizers.TokenizerError.missingChatTemplate {
            throw MLXLMCommon.TokenizerError.missingChatTemplate
        }
    }
}

struct LocalTokenizerLoader: TokenizerLoader {
    func load(from directory: URL) async throws -> any MLXLMCommon.Tokenizer {
        TokenizerBridge(upstream: try await AutoTokenizer.from(modelFolder: directory))
    }
}

/// Keeps the lowest probability of the tokens the model picked (greedy, so the most likely one each time).
final class LowestProbability: @unchecked Sendable {
    private let lock = NSLock()
    private var value: Float = 1
    func update(_ p: Float) { lock.lock(); value = min(value, p); lock.unlock() }
    var lowest: Float { lock.lock(); defer { lock.unlock() }; return value }
}

struct ConfidenceProcessor: LogitProcessor {
    let box: LowestProbability
    mutating func prompt(_ prompt: MLXArray) {}
    func process(logits: MLXArray) -> MLXArray {
        let p = softmax(logits.asType(.float32), axis: -1).max(axis: -1)
        box.update(p.item(Float.self))
        return logits
    }
    mutating func didSample(token: MLXArray) {}
}

public struct ModelAnswer: Sendable {
    /// The calls TellMac accepted, in order.
    public let steps: [PlanStep]
    /// The model's lowest token probability, 0…1.
    public let confidence: Double
    /// What the model wrote, for logs and tests.
    public let raw: String
    /// Why a call was refused, if one was (then `steps` is empty).
    public let refused: String?
    public let milliseconds: Double
}

public final class CommandModel: @unchecked Sendable {
    /// The model TellMac uses: version 3, set balanced3 (D-021 part C, F-035), since 17 Dec 2026.
    public static let defaultName = "tellmac-functiongemma-v3-balanced3-8bit"

    /// Where the model is loaded from:
    /// - `TELLMAC_MODEL=<folder>`, for comparing trained models;
    /// - inside TellMac.app, which comes with it (D-024);
    /// - ~/Library/Caches/TellMac/models, for the `tellmac` tool; version 2 (D-015, T-014) on a Mac that has only that one.
    public static let defaultFolder: URL = {
        if let folder = ProcessInfo.processInfo.environment["TELLMAC_MODEL"] { return URL(fileURLWithPath: folder) }
        if let resources = Bundle.main.resourceURL {
            let inApp = resources.appendingPathComponent("Models").appendingPathComponent(defaultName)
            if FileManager.default.fileExists(atPath: inApp.path) { return inApp }
        }
        let models = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches/TellMac/models")
        let v3 = models.appendingPathComponent(defaultName)
        let v2 = models.appendingPathComponent("tellmac-functiongemma-v2-8bit")
        let has = { (folder: URL) in FileManager.default.fileExists(atPath: folder.path) }
        return !has(v3) && has(v2) ? v2 : v3
    }()
    /// Whether the model comes with TellMac.app, rather than from a folder on this Mac.
    public static var isBuiltIn: Bool { defaultFolder.path.hasPrefix(Bundle.main.bundlePath + "/") }

    static let system = "You are a model that can do function calling with the following functions"

    let container: ModelContainer
    let catalog: Catalog
    let values: SlotValues
    let stopIDs: Set<Int>

    public static func load(catalog: Catalog, values: SlotValues, from folder: URL = defaultFolder) async throws -> CommandModel {
        let container = try await LLMModelFactory.shared.loadContainer(from: folder, using: LocalTokenizerLoader())
        let stops: Set<Int> = await container.perform { (context: ModelContext) in
            Set(["<end_of_turn>", "<start_function_response>", "<eos>"].compactMap { context.tokenizer.convertTokenToId($0) })
        }
        return CommandModel(container: container, catalog: catalog, values: values, stopIDs: stops)
    }

    init(container: ModelContainer, catalog: Catalog, values: SlotValues, stopIDs: Set<Int>) {
        self.container = container
        self.catalog = catalog
        self.values = values
        self.stopIDs = stopIDs
    }

    public func ask(_ sentence: String) async throws -> ModelAnswer {
        let start = Date()
        let box = LowestProbability()
        let stops = stopIDs
        let raw: String = try await container.perform { (context: ModelContext) in
            let model = context.model, tokenizer = context.tokenizer
            let messages: [[String: any Sendable]] = [["role": "developer", "content": CommandModel.system],
                                                      ["role": "user", "content": sentence]]
            let prompt = try tokenizer.applyChatTemplate(messages: messages, tools: nil, additionalContext: nil)
            let parameters = GenerateParameters(maxTokens: 80, temperature: 0)
            let components = GenerationComponents(logitProcessorFactory: { ConfidenceProcessor(box: box) })
            var iterator = try TokenIterator(input: LMInput(tokens: MLXArray(prompt)), model: model,
                                             parameters: parameters, components: components)
            var out: [Int] = []
            while let token = iterator.next() {
                if stops.contains(token) { break }
                out.append(token)
            }
            return tokenizer.decode(tokenIds: out, skipSpecialTokens: false)
        }
        let ms = Date().timeIntervalSince(start) * 1000
        var steps: [PlanStep] = []
        var refused: String?
        for (name, args) in Self.parseCalls(raw) {
            let id = name.replacingOccurrences(of: "_", with: "-")
            guard let command = catalog.command(id), command.status != .later else { refused = "no command \(id)"; break }
            var slots: [String: String] = [:]
            for (slot, value) in args {
                guard command.slots.contains(slot),
                      let accepted = values.value(slot, Matcher.normalize(value).joined(separator: " "), range: command.ranges?[slot]) else {
                    refused = "\"\(value)\" isn't a \(slot) TellMac knows"
                    break
                }
                slots[slot] = accepted
            }
            if refused != nil { break }
            steps.append(PlanStep(commandID: id, slots: slots))
        }
        return ModelAnswer(steps: refused == nil ? steps : [], confidence: Double(box.lowest), raw: raw, refused: refused, milliseconds: ms)
    }

    /// `<start_function_call>call:name{arg:<escape>value<escape>,n:3}<end_function_call>` → [(name, [arg: value])].
    static func parseCalls(_ text: String) -> [(String, [String: String])] {
        var calls: [(String, [String: String])] = []
        var rest = Substring(text)
        while let open = rest.range(of: "<start_function_call>call:") {
            let after = rest[open.upperBound...]
            guard let brace = after.firstIndex(of: "{"), let close = after.range(of: "}<end_function_call>") else { break }
            let name = String(after[..<brace])
            var body = after[after.index(after: brace)..<close.lowerBound]
            var args: [String: String] = [:]
            while let colon = body.firstIndex(of: ":") {
                let key = body[..<colon].trimmingCharacters(in: CharacterSet(charactersIn: ", "))
                var value = body[body.index(after: colon)...]
                if value.hasPrefix("<escape>") {
                    value = value.dropFirst("<escape>".count)
                    guard let end = value.range(of: "<escape>") else { break }
                    args[key] = String(value[..<end.lowerBound])
                    body = value[end.upperBound...]
                } else {
                    let end = value.firstIndex(of: ",") ?? value.endIndex
                    args[key] = String(value[..<end]).trimmingCharacters(in: .whitespaces)
                    body = value[end...]
                }
            }
            calls.append((name, args))
            rest = after[close.upperBound...]
        }
        return calls
    }
}
