// Developer tools for training a small model on TellMac's commands (D-012):
//   tellmac functions                 commands as function declarations (JSON), with which slots are required
//   tellmac candidates <file>         for each sentence (one per line), the ~20 related command ids (JSON lines)
//   tellmac validate <file>           for each JSON line {"command":…, "slots":{…}}, TellMac's verdict (JSON lines)

import AppKit
import Foundation
import TellMacCore

@available(macOS 26.0, *)
@MainActor
enum DevTools {
    static func planner(_ catalog: Catalog, apps: [String] = []) -> Planner {
        var values = SlotValues.onThisMac(catalog: catalog)
        if !apps.isEmpty { values = SlotValues(apps: apps + Discovery.apps().map(\.name), websites: Set(catalog.websites.keys),
                                               searchEngines: Set(catalog.searchEngines.keys), panes: Discovery.settingsPanes().map(\.name),
                                               shortcuts: Set(Discovery.shortcuts())) }
        do { return try Planner(catalog: catalog, values: values) } catch { TellMac.fail("planner: \(error)") }
    }

    static func lines(_ path: String) -> [String] {
        guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { TellMac.fail("Can't read \(path)") }
        return text.split(separator: "\n").map(String.init).filter { !$0.isEmpty }
    }

    static func printJSON(_ object: Any) {
        let data = try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
        print(String(decoding: data, as: UTF8.self))
    }

    /// What the clicking commands (D-018) would find in an app's front window, without clicking or bringing it forward.
    @MainActor
    static func targets(_ catalog: Catalog, _ args: [String]) {
        guard let name = args.first, let app = NSWorkspace.shared.runningApplications.first(where: { $0.localizedName?.lowercased() == name.lowercased() }) else { print("Say which running app: tellmac targets <app> [\"click …\"]"); exit(1) }
        guard AX.isTrusted(prompt: false) else { print("TellMac needs the Accessibility permission."); exit(1) }
        let start = Date()
        let press = args.contains("--click")
        // --why "<name>": for each item, which of the spoken name's words its label has (other words shown as ·),
        // to see why a name didn't match without printing what's on screen.
        if let i = args.firstIndex(of: "--why"), i + 1 < args.count {
            let want = Clicking.canonical(args[i + 1]).filter { !Clicking.noise.contains($0) }
            for t in Clicking.targets(in: app) {
                let words = Clicking.canonical(t.label)
                let shown = words.prefix(12).map { w in want.contains(w) ? w : (want.contains { Clicking.fits($0, w) } ? "~" + w : "·") }
                print("\(t.role.replacingOccurrences(of: "AX", with: ""))\t\(words.count) words\t\(shown.joined(separator: " "))")
            }
            print("spoken words: \(want)")
            exit(0)
        }
        let args = args.filter { $0 != "--click" }
        if args.count > 1 {
            let text = args.dropFirst().joined(separator: " ")
            guard let m = Matcher(catalog: catalog).match(text, values: SlotValues.onThisMac(catalog: catalog)) else { print("No command matches \"\(text)\""); exit(1) }
            var found: Clicking.Target?
            switch m.command.id {
            case "click-named": found = Clicking.find(named: m.slots["label"] ?? "", in: app)
            case "click-position":
                let o = m.slots["ordinal"] ?? m.slots["index"] ?? "1"
                found = Clicking.find(ordinal: o == "last" ? -1 : o == "second last" ? -2 : Int(o) ?? 1, thing: m.slots["thing"], area: m.slots["area"], in: app)
            case "click-number":
                let list = Clicking.numberable(in: app)
                let n = Numbers.parse(m.slots["n"] ?? "") ?? 0
                found = list.indices.contains(n - 1) ? list[n - 1] : nil
            default: print("\(m.command.id) isn't a clicking command"); exit(1)
            }
            let ms = Date().timeIntervalSince(start) * 1000
            guard let t = found else { print(String(format: "%@ %@: nothing found (%.0f ms)", m.command.id, m.slots.description, ms)); exit(1) }
            let risk = MenuSafety.classify(t.label)
            print(String(format: "%@ → %@ (%@) at %.0f,%.0f; safety %@  (%.0f ms)", m.command.id, Clicking.name(t), t.role, t.frame.midX, t.frame.midY, risk.rawValue, ms))
            // --click: press it, for testing in a test page. Never a risky one: those need the panel's confirmation.
            if press {
                guard risk == .run else { print("  not clicked: \(risk.rawValue)-level, only TellMac's panel can confirm it"); exit(1) }
                Clicking.click(t)
                print("  clicked")
            }
        } else {
            let list = Clicking.numberable(in: app)
            for (i, t) in list.enumerated() { print("\(i + 1)\t\(t.role.replacingOccurrences(of: "AX", with: ""))\t\(Clicking.name(t))") }
            print(String(format: "%d targets (%.0f ms)", list.count, Date().timeIntervalSince(start) * 1000))
        }
    }

    static func functions(_ catalog: Catalog) {
        var out: [[String: Any]] = []
        for c in catalog.commands where c.status != .later {
            let variants = c.say.flatMap { (try? Phrase.expand($0)) ?? [] }
            var properties: [String: Any] = [:]
            var required: [String] = []
            for s in c.slots {
                let isNumber = c.ranges?[s] != nil
                properties[s] = ["type": isNumber ? "integer" : "string", "description": slotDescription(s)]
                if variants.allSatisfy({ $0.contains("{\(s)}") }) { required.append(s) }
            }
            let examples = c.say.compactMap { try? Phrase.expand($0).first }.prefix(2).joined(separator: "; ")
            out.append(["name": c.id.replacingOccurrences(of: "-", with: "_"), "id": c.id,
                        "description": c.title + (examples.isEmpty ? "" : " (e.g. \(examples))"),
                        "parameters": ["type": "object", "properties": properties, "required": required]])
        }
        printJSON(out)
    }

    static func slotDescription(_ slot: String) -> String {
        [
            "app": "an app's name", "app1": "the app for the left side", "app2": "the app for the right side",
            "browser": "a web browser's name", "n": "a number", "text": "words to search or type", "site": "a website name or address",
            "engine": "the site to search, e.g. youtube, google, wikipedia", "pane": "a System Settings pane",
            "device": "a sound output device", "focus": "a Focus mode name", "name": "a VPN name", "shortcut": "a Shortcut's name",
            "file": "words from a file's name", "folder": "downloads, documents, desktop, icloud drive or home",
        ][slot] ?? slot
    }

    static func candidates(_ catalog: Catalog, _ path: String) {
        let p = planner(catalog)
        for line in lines(path) { printJSON(["sentence": line, "candidates": p.candidateIDs(line)]) }
    }

    /// For each sentence (one per line), what the fast matcher makes of it (JSON lines).
    /// `apps`: a fixed app list (training data, D-021 part C), so labels never depend on this Mac's apps or Shortcuts.
    static func matchFile(_ catalog: Catalog, _ path: String, apps: [String] = []) {
        let matcher = Matcher(catalog: catalog)
        let values = apps.isEmpty ? SlotValues.onThisMac(catalog: catalog)
            : SlotValues(apps: apps, websites: Set(catalog.websites.keys), searchEngines: Set(catalog.searchEngines.keys),
                         panes: Discovery.settingsPanes().map(\.name), shortcuts: [])
        for line in lines(path) {
            if let m = matcher.match(line, values: values) {
                printJSON(["sentence": line, "command": m.command.id, "slots": m.slots])
            } else {
                printJSON(["sentence": line, "command": NSNull()])
            }
        }
    }

    static func validate(_ catalog: Catalog, _ path: String, apps: [String]) {
        let p = planner(catalog, apps: apps)
        for line in lines(path) {
            guard let data = line.data(using: .utf8), let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let id = obj["command"] as? String else { printJSON(["ok": false, "error": "bad line"]); continue }
            let slots = (obj["slots"] as? [String: Any] ?? [:]).mapValues { "\($0)" }
            switch p.validate(id, slots) {
            case .success(let accepted): printJSON(["ok": true, "command": id, "slots": accepted])
            case .failure(let error): printJSON(["ok": false, "command": id, "error": "\(error)"])
            }
        }
    }
}
