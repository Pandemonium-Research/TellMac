// TellMac's flow for a sentence the fast matcher doesn't know: steps of known commands, or the trained
// command model, with its plans checked (D-013, D-021, T-027, T-029). Used by tellmac listen, tellmac model
// and TellMac.app.

import TellMacCore
import TellMacModel

@MainActor
public enum ModelPlans {
    /// TellMac's flow for a sentence: the fast matcher; else split at "and"/"then" when a part is a command by
    /// itself (each part by the matcher, or by the model if it has 2+ words); else the whole sentence to the model.
    public static func understand(_ text: String, matcher: Matcher, values: SlotValues, model: CommandModel) async throws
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

    public static func complete(_ steps: [PlanStep], _ matcher: Matcher) -> Bool {
        steps.allSatisfy { matcher.missingSlots($0.commandID, $0.slots).isEmpty }
    }

    public static func said(_ steps: [PlanStep], in sentence: String, _ values: SlotValues) -> Bool {
        steps.allSatisfy { Matcher.unsaidSlots($0.slots, in: sentence, values: values, command: $0.commandID).isEmpty }
    }

    /// A refused plan, for the "how" label: "keep-awake n=10".
    public static func describe(_ steps: [PlanStep]) -> String {
        steps.map { s in s.commandID + (s.slots.isEmpty ? "" : " " + s.slots.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")) }
            .joined(separator: " > ")
    }
}
