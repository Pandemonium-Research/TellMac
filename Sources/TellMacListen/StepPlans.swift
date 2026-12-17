// Running a plan's steps in order, and describing a plan (D-011, D-021). Used by tellmac listen, tellmac plan
// and TellMac.app.

import AppKit
import TellMacCore

@MainActor
public enum StepPlans {
    public static func describe(_ steps: [PlanStep]) -> String {
        steps.map { s in
            let slots = s.slots.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
            return s.commandID + (slots.isEmpty ? "" : " " + slots)
        }.joined(separator: "  →  ")
    }

    /// Runs a plan's steps in order with their safety levels; nil when every step ran, else what stopped it.
    /// Between steps it waits until what a step started is ready (D-021), and steps that act on the app in front
    /// run only if the app the plan meant is still in front. `onStep` hears "step i of n" as each starts.
    public static func run(_ steps: [PlanStep], catalog: Catalog, runner: Runner, say: (String) -> Void,
                    onStep: ((Int, Int, Command) -> Void)? = nil) -> String? {
        let saved = runner.expectFront
        defer { runner.expectFront = saved }
        for (i, step) in steps.enumerated() {
            guard let command = catalog.command(step.commandID) else { return "unknown command \(step.commandID)" }
            let where_ = steps.count > 1 ? "Step \(i + 1) of \(steps.count) (\(command.title))" : command.title
            onStep?(i + 1, steps.count, command)
            do {
                // Right after an app opens, its menus can still be greyed out for a moment (T-026): try again, up to ~2 s.
                var tries = 0
                while true {
                    do {
                        try runner.run(command, slots: step.slots)
                        break
                    } catch let error where i > 0 && tries < 4 && "\(error)".contains("greyed out") {
                        tries += 1
                        RunLoop.current.run(until: Date().addingTimeInterval(0.5))
                    }
                }
            } catch RunError.notConfirmed(_) {
                let why = steps.count > 1 ? "\(where_) wasn't confirmed, so the rest was skipped" : "Not confirmed"
                say(why + ".")
                return why
            } catch {
                let why = "\(where_): \(error)" + (i < steps.count - 1 ? ". The rest was skipped" : "")
                say(why + ".")
                return why
            }
            // Before the next step: wait for what this one started; the next steps are meant for that app.
            if i < steps.count - 1, !runner.dryRun {
                switch Readiness.wait(after: command, slots: step.slots) {
                case .ready(let app):
                    if let app { runner.expectFront = app.processIdentifier }
                case .notReady(let reason):
                    let why = "\(where_): \(reason). The rest was skipped"
                    say(why + ".")
                    return why
                }
            }
        }
        return nil
    }
}
