// tellmac model "<sentence>" | model-test <file.tsv>: the trained command model from the command line (D-013).

import AppKit
import TellMacCore
import TellMacModel

@MainActor
enum ModelCommand {
    /// TellMac's flow for a sentence: the fast matcher; else split at "and"/"then" when a part is a command by
    /// itself (each part by the matcher, or by the model if it has 2+ words); else the whole sentence to the model.
    static func understand(_ text: String, matcher: Matcher, values: SlotValues, model: CommandModel) async throws
        -> (steps: [PlanStep], confidence: Double, how: String, modelMs: Double) {
        let whole = matcher.match(text, values: values)
        // Several steps, each a known command (D-021 part B). A whole-sentence match gives way only when every step
        // stands on its own ("click the search bar and type cats"), so "search for salt and pepper" stays one search.
        if let plan = matcher.compoundPlan(text, values: values), whole == nil || matcher.splitsCleanly(text, values: values) {
            return (plan.map { PlanStep(commandID: $0.command.id, slots: $0.slots) }, 1, "steps", 0)
        }
        if let m = whole { return ([PlanStep(commandID: m.command.id, slots: m.slots)], 1, "fast", 0) }
        let parts = Matcher.parts(of: text)
        let matched = parts.indices.map { i in matcher.matchPart(parts[i], after: i > 0 ? parts[i - 1] : nil, values: values) }
        if parts.count > 1, matched.contains(where: { $0 != nil }) {
            var steps: [PlanStep] = [], confidence = 1.0, ms = 0.0, ok = true
            for (i, part) in parts.enumerated() {
                if let m = matched[i] { steps.append(PlanStep(commandID: m.command.id, slots: m.slots)); continue }
                // After opening a site TellMac can search ("open youtube | mrbeast latest video"), the rest is a
                // search there (D-015).
                if let last = steps.last, last.commandID == "open-site", let site = last.slots["site"],
                   values.value("engine", site, range: nil) != nil {
                    steps[steps.count - 1] = PlanStep(commandID: "search-site", slots: ["engine": site, "text": part])
                    continue
                }
                guard part.split(separator: " ").count >= 2 else { ok = false; break }
                let a = try await model.ask(part)
                ms += a.milliseconds
                guard !a.steps.isEmpty, said(a.steps, in: part, values) else { ok = false; break }
                steps += a.steps
                confidence = min(confidence, a.confidence)
            }
            if ok, !steps.isEmpty, complete(steps, matcher) { return (steps, confidence, "parts", ms) }
        }
        let a = try await model.ask(text)
        // A plan missing a value its command needs can't run, so it isn't offered (T-027).
        guard complete(a.steps, matcher) else { return ([], a.confidence, "model, incomplete: " + describe(a.steps), a.milliseconds) }
        // Nor is a plan with a value that wasn't said: a site, app or words the model made up (T-029).
        guard said(a.steps, in: text, values) else { return ([], a.confidence, "model, made-up value: " + describe(a.steps), a.milliseconds) }
        return (a.steps, a.confidence, "model", a.milliseconds)
    }

    static func complete(_ steps: [PlanStep], _ matcher: Matcher) -> Bool {
        steps.allSatisfy { matcher.missingSlots($0.commandID, $0.slots).isEmpty }
    }

    static func said(_ steps: [PlanStep], in sentence: String, _ values: SlotValues) -> Bool {
        steps.allSatisfy { Matcher.unsaidSlots($0.slots, in: sentence, values: values, command: $0.commandID).isEmpty }
    }

    /// A refused plan, for the "how" label: "keep-awake n=10".
    static func describe(_ steps: [PlanStep]) -> String {
        steps.map { s in s.commandID + (s.slots.isEmpty ? "" : " " + s.slots.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")) }
            .joined(separator: " > ")
    }

    static func loadModel(_ catalog: Catalog) async -> (CommandModel, SlotValues, Double) {
        let values = SlotValues.onThisMac(catalog: catalog)
        let start = Date()
        do {
            let model = try await CommandModel.load(catalog: catalog, values: values)
            _ = try? await model.ask("open safari")  // warm-up
            return (model, values, Date().timeIntervalSince(start) * 1000)
        } catch {
            TellMac.fail("Couldn't load the command model from \(CommandModel.defaultFolder.path): \(error)")
        }
    }

    static func main(_ catalog: Catalog, _ args: [String]) -> Never {
        let run = args.contains("--run")
        let sentence = args.filter { $0 != "--run" }.joined(separator: " ")
        guard !sentence.isEmpty else { TellMac.fail("Usage: tellmac model \"<sentence>\" [--run]") }
        Task { @MainActor in
            let (model, values, loadMs) = await loadModel(catalog)
            let matcher = Matcher(catalog: catalog)
            let u: (steps: [PlanStep], confidence: Double, how: String, modelMs: Double)
            do { u = try await understand(sentence, matcher: matcher, values: values, model: model) } catch { TellMac.fail("model: \(error)") }
            let plan = u.steps.map { s in s.commandID + (s.slots.isEmpty ? "" : " " + s.slots.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")) }
            print(u.steps.isEmpty ? "No plan." : "Plan: " + plan.joined(separator: "  →  "))
            print(String(format: "how: %@; confidence %.2f%@; model %.0f ms; loading %.0f ms", u.how, u.confidence,
                         u.confidence >= 0.95 ? " (would run)" : " (would ask first)", u.modelMs, loadMs))
            // --run: run the plan as listen would, with the waits between steps (D-021); asks on the terminal
            // for confirm-level steps, and for a plan under 95%.
            if run, !u.steps.isEmpty, #available(macOS 26.0, *) {
                if u.confidence < 0.95, Confirmation.askOnTerminal(commandID: "model-plan", prompt: "Run this plan?") == nil { exit(3) }
                let runner = Runner(catalog: catalog, say: { print("  " + $0) }, confirm: { command, p in
                    Confirmation.askOnTerminal(commandID: command.id, prompt: "TellMac is about to: \(command.title). It will \(p).")
                })
                let start = Date()
                let failure = PlanCommand.run(u.steps, catalog: catalog, runner: runner, say: { print("  " + $0) },
                                              onStep: { i, n, c in print(String(format: "  [%.1f s] step %d of %d: %@", Date().timeIntervalSince(start), i, n, c.title)) })
                print(String(format: "  %@ (%.1f s)", failure == nil ? "Done" : "Stopped", Date().timeIntervalSince(start)))
            }
            exit(u.steps.isEmpty ? 1 : 0)
        }
        RunLoop.main.run()
        exit(0)
    }

    /// Whether a plan fits one expected plan: steps joined by " > ", "a|b" either command, "{key=value,...}" values the
    /// step must have (ignoring case), "none" nothing (D-021 part B).
    static func planMatches(_ steps: [PlanStep], _ expected: String) -> Bool {
        let e = expected.trimmingCharacters(in: .whitespaces)
        if e == "none" { return steps.isEmpty }
        let want = e.components(separatedBy: " > ")
        // "open-app|none": either that command, or nothing at all.
        if steps.isEmpty { return want.count == 1 && want[0].components(separatedBy: "|").contains("none") }
        guard want.count == steps.count else { return false }
        for (step, spec) in zip(steps, want) {
            let ok = spec.components(separatedBy: "|").contains { alt in
                var id = alt, required: [String: String] = [:]
                if let open = alt.firstIndex(of: "{"), alt.hasSuffix("}") {
                    id = String(alt[..<open])
                    for pair in alt[alt.index(after: open)..<alt.index(before: alt.endIndex)].split(separator: ",") {
                        let kv = pair.split(separator: "=", maxSplits: 1).map { $0.trimmingCharacters(in: .whitespaces) }
                        if kv.count == 2 { required[kv[0]] = kv[1] }
                    }
                }
                guard id == step.commandID else { return false }
                // Numbers as TellMac runs them: "twenty" is 20 (Runner turns spoken numbers into digits).
                return required.allSatisfy { k, v in
                    let got = (step.slots[k] ?? "").lowercased().trimmingCharacters(in: .whitespaces)
                    if let a = Numbers.parse(got), let b = Numbers.parse(v) { return a == b }
                    return got == v.lowercased()
                }
            }
            if !ok { return false }
        }
        return true
    }

    /// Same scoring as training/eval.py and `tellmac plan-test`.
    static func test(_ catalog: Catalog, _ path: String) -> Never {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { TellMac.fail("Can't read \(path)") }
        let rows = text.split(separator: "\n").filter { !$0.hasPrefix("#") && !$0.isEmpty }.map { $0.split(separator: "\t").map(String.init) }
        Task { @MainActor in
            let (model, values, loadMs) = await loadModel(catalog)
            let matcher = Matcher(catalog: catalog)
            var right = 0, wrong = 0, none = 0, wrongUnasked = 0, rightAsked = 0
            var times: [Double] = []
            for row in rows where row.count >= 2 {
                let (sentence, expected) = (row[0], row[1])
                let u: (steps: [PlanStep], confidence: Double, how: String, modelMs: Double)
                do { u = try await understand(sentence, matcher: matcher, values: values, model: model) } catch { TellMac.fail("model-test: \(error)") }
                if u.modelMs > 0 { times.append(u.modelMs) }
                let ids = u.steps.map(\.commandID)
                let ok = expected.components(separatedBy: " || ").contains { Self.planMatches(u.steps, $0) }
                if ok { right += 1 } else if ids.isEmpty { none += 1 } else { wrong += 1 }
                if !ok && !ids.isEmpty && u.how != "fast" && u.confidence >= 0.95 { wrongUnasked += 1 }
                if ok && !ids.isEmpty && u.how != "fast" && u.confidence < 0.95 { rightAsked += 1 }
                let mark = ok ? "✓" : (ids.isEmpty ? "✗ no plan" : "✗ WRONG ACTION")
                let shown = u.steps.map { s in s.commandID + (s.slots.isEmpty ? "" : "{" + s.slots.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: ",") + "}") }
                print(String(format: "%@  %@  →  %@   [%@, confidence %.2f]   (expected %@)", mark, sentence,
                             ids.isEmpty ? "nothing" : shown.joined(separator: " > "), u.how, u.confidence, expected))
            }
            times.sort()
            let median = times.isEmpty ? 0 : times[times.count / 2], p90 = times.isEmpty ? 0 : times[min(times.count - 1, Int(Double(times.count) * 0.9))]
            print(String(format: "\n%d of %d right, %d would run something not asked for, %d no plan. Model median %.0f ms, 90th percentile %.0f ms; loading %.0f ms.",
                         right, rows.count, wrong, none, median, p90, loadMs))
            print("With the 95% rule: \(wrongUnasked) wrong model plans would run without asking; \(rightAsked) right ones would be asked about.")
            exit(0)
        }
        RunLoop.main.run()
        exit(0)
    }
}
