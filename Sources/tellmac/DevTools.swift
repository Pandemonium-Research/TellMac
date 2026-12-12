// Developer tools for training a small model on TellMac's commands (D-012):
//   tellmac functions                 commands as function declarations (JSON), with which slots are required
//   tellmac candidates <file>         for each sentence (one per line), the ~20 related command ids (JSON lines)
//   tellmac validate <file>           for each JSON line {"command":…, "slots":{…}}, TellMac's verdict (JSON lines)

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
    static func matchFile(_ catalog: Catalog, _ path: String) {
        let matcher = Matcher(catalog: catalog)
        let values = SlotValues.onThisMac(catalog: catalog)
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
