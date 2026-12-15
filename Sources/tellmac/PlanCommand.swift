// tellmac plan / learned / forget: free-form sentences through Apple's on-device model (D-011).

import AppKit
import TellMacCore

@available(macOS 26.0, *)
@MainActor
enum PlanCommand {
    static func describe(_ steps: [PlanStep]) -> String {
        steps.map { s in
            let slots = s.slots.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
            return s.commandID + (slots.isEmpty ? "" : " " + slots)
        }.joined(separator: "  →  ")
    }

    /// Runs a plan's steps in order with their safety levels; nil when every step ran, else what stopped it.
    /// Between steps it waits until what a step started is ready (D-021), and steps that act on the app in front
    /// run only if the app the plan meant is still in front. `onStep` hears "step i of n" as each starts.
    static func run(_ steps: [PlanStep], catalog: Catalog, runner: Runner, say: (String) -> Void,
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

    static func main(_ catalog: Catalog, _ args: [String]) -> Never {
        let run = args.contains("--run")
        let text = args.filter { $0 != "--run" }.joined(separator: " ")
        guard !text.isEmpty else { TellMac.fail("Usage: tellmac plan \"<sentence>\" [--run]") }
        guard Planner.isAvailable else { TellMac.fail("Apple's on-device model isn't available on this Mac (Apple Intelligence must be on).") }
        Task { @MainActor in
            do {
                let values = SlotValues.onThisMac(catalog: catalog)
                let planner = try Planner(catalog: catalog, values: values)
                let plan = try await planner.plan(text)
                if plan.steps.isEmpty {
                    print(String(format: "No plan (%.0f ms): %@", plan.modelMs, plan.reply.isEmpty ? "no command fits" : plan.reply))
                    exit(1)
                }
                print(String(format: "Plan (%.0f ms): %@", plan.modelMs, describe(plan.steps)))
                if run {
                    let runner = Runner(catalog: catalog, say: { print("  " + $0) }, confirm: { command, p in
                        Confirmation.askOnTerminal(commandID: command.id, prompt: "TellMac is about to: \(command.title). It will \(p).")
                    })
                    if PlanCommand.run(plan.steps, catalog: catalog, runner: runner, say: { print("  " + $0) }) == nil {
                        Learned.save(text, plan.steps)
                        print("  Learned: next time \"\(text)\" runs without the model.")
                    }
                }
                exit(0)
            } catch {
                TellMac.fail("plan: \(error)")
            }
        }
        RunLoop.main.run()
        exit(0)
    }

    /// T-010: runs every sentence in a cases file through the fast matcher, then the model.
    static func test(_ catalog: Catalog, _ path: String) -> Never {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { TellMac.fail("Can't read \(path)") }
        let cases = text.split(separator: "\n").filter { !$0.hasPrefix("#") && !$0.isEmpty }.map { $0.split(separator: "\t").map(String.init) }
        Task { @MainActor in
            do {
                let values = SlotValues.onThisMac(catalog: catalog)
                let matcher = Matcher(catalog: catalog)
                let planner = try Planner(catalog: catalog, values: values)
                planner.prewarm()
                _ = try? await planner.plan("hello")  // warm up, not counted
                var right = 0, fast = 0, wrongActions = 0
                var modelTimes: [Double] = []
                for c in cases where c.count >= 2 {
                    let sentence = c[0], expected = c[1]
                    let u = try await planner.understand(sentence, matcher: matcher)
                    let steps = u.steps
                    var how = u.source.rawValue
                    if u.modelMs > 0 { modelTimes.append(u.modelMs); how += String(format: " %.0f ms", u.modelMs) } else { fast += 1 }
                    if steps.isEmpty && !u.reply.isEmpty { how += " (\(u.reply))" }
                    let want = expected == "none" ? [] : expected.components(separatedBy: " > ").map { Set($0.components(separatedBy: "|")) }
                    // "x|none": running x or running nothing are both fine.
                    let nothingOK = want.isEmpty || (want.count == 1 && want[0].contains("none"))
                    let ok = (steps.isEmpty && nothingOK) || (steps.count == want.count && zip(steps, want).allSatisfy { $1.contains($0.commandID) })
                    right += ok ? 1 : 0
                    if !ok && !steps.isEmpty { wrongActions += 1 }
                    print("\(ok ? "✓" : "✗") \(sentence)\n    → \(steps.isEmpty ? "nothing" : describe(steps))   [\(how)]\(ok ? "" : "   expected: \(expected)")")
                }
                let sorted = modelTimes.sorted()
                let median = sorted.isEmpty ? 0 : sorted[sorted.count / 2]
                let p90 = sorted.isEmpty ? 0 : sorted[min(sorted.count - 1, Int(Double(sorted.count) * 0.9))]
                print(String(format: "\n%d of %d right; %d would run something not asked for; %d without the model, %d with it (model median %.0f ms, 90th percentile %.0f ms)",
                             right, cases.count, wrongActions, fast, modelTimes.count, median, p90))
                exit(0)
            } catch { TellMac.fail("plan-test: \(error)") }
        }
        RunLoop.main.run()
        exit(0)
    }

    @available(macOS 26.4, *)
    static func tokens(_ catalog: Catalog) -> Never {
        Task { @MainActor in
            let planner = try? Planner(catalog: catalog, values: SlotValues.onThisMac(catalog: catalog))
            let n = await planner?.instructionTokens()
            print("instructions: \(n.map(String.init) ?? "?") tokens; model context: \(Planner.contextSize) tokens")
            exit(0)
        }
        RunLoop.main.run()
        exit(0)
    }
}
