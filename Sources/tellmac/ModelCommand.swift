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
        if let m = matcher.match(text, values: values) { return ([PlanStep(commandID: m.command.id, slots: m.slots)], 1, "fast", 0) }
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
                guard !a.steps.isEmpty else { ok = false; break }
                steps += a.steps
                confidence = min(confidence, a.confidence)
            }
            if ok, !steps.isEmpty { return (steps, confidence, "parts", ms) }
        }
        let a = try await model.ask(text)
        return (a.steps, a.confidence, "model", a.milliseconds)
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
                let want = expected == "none" ? [] : expected.components(separatedBy: " > ").map { Set($0.components(separatedBy: "|")) }
                let nothingOK = want.isEmpty || (want.count == 1 && want[0].contains("none"))
                let ids = u.steps.map(\.commandID)
                let ok = (ids.isEmpty && nothingOK) || (ids.count == want.count && zip(ids, want).allSatisfy { $1.contains($0) })
                if ok { right += 1 } else if ids.isEmpty { none += 1 } else { wrong += 1 }
                if !ok && !ids.isEmpty && u.how != "fast" && u.confidence >= 0.95 { wrongUnasked += 1 }
                if ok && !ids.isEmpty && u.how != "fast" && u.confidence < 0.95 { rightAsked += 1 }
                let mark = ok ? "✓" : (ids.isEmpty ? "✗ no plan" : "✗ WRONG ACTION")
                print(String(format: "%@  %@  →  %@   [%@, confidence %.2f]   (expected %@)", mark, sentence,
                             ids.isEmpty ? "nothing" : ids.joined(separator: " > "), u.how, u.confidence, expected))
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
