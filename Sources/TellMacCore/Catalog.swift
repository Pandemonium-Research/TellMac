// The starter command list (docs/starter-commands.md) as data: commands.json in Resources.

import Foundation

/// How a command may be started (DECISIONS.md D-007).
public enum Safety: String, Codable, Sendable, CaseIterable {
    /// Runs straight away: reversible or harmless.
    case run
    /// Runs only after a key press or click (`Confirmation`). Voice can never confirm.
    case confirm
    /// Never run by voice. TellMac at most opens the place where you do it yourself.
    case handsOnly = "hands-only"
}

/// How far a command's method has been checked on a real Mac (see TESTS.md T-005).
public enum Status: String, Codable, Sendable, CaseIterable {
    /// The method ran on the development Mac and its effect was read back,
    /// by tellmac itself or by an earlier probe (TESTS.md T-005 says which).
    case verified
    /// The method is believed right but has not been run yet.
    case untested
    /// It ran, but the effect could not be confirmed.
    case unconfirmed
    /// Needs a permission the development Mac has not granted yet.
    case needsPermission = "needs-permission"
    /// Needs a part that is not built yet, or no working method was found.
    case later
}

/// What running a command does. One flat record; `kind` says which fields matter.
/// Values may contain `{slot}` placeholders filled from what the user said.
public struct Action: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable, CaseIterable {
        /// Open an app (`app` by name, `bundle` by id), a file or folder (`path`) or a link (`url`).
        case open
        /// Run a program directly, without a shell: `program` + `args`.
        case exec
        /// Run AppleScript (`script`); `args` arrive as `argv`.
        case osa
        /// Press key combinations (`keys`) in order, then type `text` if given.
        /// With `frontApp`, that app is brought to the front first.
        case keys
        /// A media or brightness key (`key`).
        case media
        /// Press a menu item: by `identifier` (language-independent) or by title `menu` path.
        /// `app` is a bundle id; without it, the app in front.
        case menu
        /// Press a menu-bar item such as Control Center, by `identifier`.
        case menuExtra = "menu-extra"
        /// Switch a Control Center control (`identifier`, matched as a substring) `to` on, off or toggle.
        /// `state` says how to read the real state: "checkbox" or "dark-mode".
        case controlCenter = "control-center"
        /// Move or resize the front window (`op`). `identifier` names the macOS menu item to use when present.
        case window
        /// Code in TellMac itself (`op`).
        case builtin
    }

    public var kind: Kind
    public var app: String?
    public var bundle: String?
    public var path: String?
    public var url: String?
    public var program: String?
    public var args: [String]?
    public var script: String?
    public var keys: [String]?
    public var text: String?
    public var frontApp: String?
    public var key: String?
    public var menu: [String]?
    public var identifier: String?
    public var to: String?
    public var state: String?
    public var op: String?

    public init(kind: Kind) { self.kind = kind }

    /// Every string value, for finding `{slot}` placeholders.
    var templateStrings: [String] {
        [app, bundle, path, url, program, script, text, frontApp, key, identifier, to, state, op].compactMap { $0 }
            + (args ?? []) + (keys ?? []) + (menu ?? [])
    }
}

public struct Command: Codable, Sendable {
    public var id: String
    public var group: String
    public var title: String
    /// Ways to say it: `[optional]` words, `(a|b)` alternatives, `{slot}` placeholders.
    public var say: [String]
    public var run: Action
    public var safety: Safety
    public var status: Status
    /// Tools the idea was seen in (docs/command-survey.md): VC, Ra, RS, RE, Ta, Re, At, Al, In, mac.
    public var sources: [String]
    public var note: String?
    /// For confirm-level commands: what the question says will happen, in plain words, after "It will …"
    /// ("delete everything in the Bin for good"). Used instead of `Runner.describe`, which names menu items,
    /// bundle ids and keys (T-047).
    public var confirm: String?
    /// Number slots and their allowed range, e.g. {"n": [1, 9]}.
    public var ranges: [String: [Int]]?

    /// Slots named in the phrases.
    public var slots: [String] {
        var seen: [String] = []
        for phrase in say { for s in Phrase.slots(in: phrase) where !seen.contains(s) { seen.append(s) } }
        return seen
    }
}

public struct Catalog: Codable, Sendable {
    public var version: Int
    /// Spoken site name → URL, for "open {site}".
    public var websites: [String: String]
    /// Engine name → URL template with `{text}`, for "search {engine} for {text}".
    public var searchEngines: [String: String]
    public var commands: [Command]

    public enum LoadError: Error { case missing }

    /// The list shipped with TellMac.
    /// Where TellMac's resources were found: inside TellMac.app, or next to the tellmac tool (D-023).
    public static var resourceBundlePath: String { Bundle.module.bundlePath }

    public static func bundled() throws -> Catalog {
        guard let url = Bundle.module.url(forResource: "commands", withExtension: "json") else { throw LoadError.missing }
        return try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: url))
    }

    public func command(_ id: String) -> Command? { commands.first { $0.id == id } }

    /// Groups in the order they first appear.
    public var groupOrder: [String] {
        var seen: [String] = []
        for c in commands where !seen.contains(c.group) { seen.append(c.group) }
        return seen
    }

    /// Problems with the data; empty when the catalog is consistent.
    public func problems() -> [String] {
        var out: [String] = []
        var ids = Set<String>()
        for c in commands {
            if !ids.insert(c.id).inserted { out.append("\(c.id): duplicate id") }
            if c.say.isEmpty { out.append("\(c.id): no phrases") }
            if c.sources.isEmpty && c.group != "tellmac" { out.append("\(c.id): no sources") }
            // A confirm question is the safety moment: it says what will happen in plain words. Built-in actions
            // describe themselves plainly ("quit 3 apps: …"); the others need a `confirm` line (T-047).
            if c.safety == .confirm, c.run.kind != .builtin, c.confirm == nil {
                out.append("\(c.id): confirm-level, so it needs a plain \"confirm\" line for its question")
            }
            if c.safety == .handsOnly, !(c.run.kind == .open || (c.run.kind == .builtin && c.run.op == "note")) {
                // Hands-only commands may only open the place where the user acts, or explain.
                out.append("\(c.id): hands-only, so it may only open something or show a note")
            }
            // Spoken words may fill arguments, never code: no {slot} in a program path or AppleScript source.
            for t in [c.run.program, c.run.script].compactMap({ $0 }) where !Phrase.slots(in: t).isEmpty {
                out.append("\(c.id): {slot} inside a program or script; pass it in args instead")
            }
            if let ranges = c.ranges {
                for (slot, r) in ranges where r.count != 2 || r[0] > r[1] || !c.slots.contains(slot) {
                    out.append("\(c.id): bad range for {\(slot)}")
                }
            }
            for p in c.say {
                do { _ = try Phrase.expand(p) } catch { out.append("\(c.id): phrase \"\(p)\" does not parse: \(error)") }
            }
            // Every placeholder the action uses must be fillable from what the user says.
            let spoken = Set(c.slots)
            for t in c.run.templateStrings {
                for s in Phrase.slots(in: t) where !spoken.contains(s) {
                    out.append("\(c.id): the action uses {\(s)} but no phrase has it")
                }
            }
            out += Self.fieldProblems(c)
        }
        return out
    }

    static func fieldProblems(_ c: Command) -> [String] {
        let a = c.run
        func need(_ ok: Bool, _ what: String) -> [String] { ok ? [] : ["\(c.id): \(a.kind.rawValue) needs \(what)"] }
        switch a.kind {
        case .open: return need(a.app != nil || a.bundle != nil || a.path != nil || a.url != nil, "app, bundle, path or url")
        case .exec: return need(a.program != nil, "program")
        case .osa: return need(a.script != nil, "script")
        case .keys:
            let parse = (a.keys ?? []).compactMap { k -> String? in
                if Phrase.slots(in: k).isEmpty, (try? Keys.parse(k)) == nil { return "\(c.id): key \"\(k)\" does not parse" }
                return nil
            }
            return need(!(a.keys ?? []).isEmpty, "keys") + parse
        case .media: return need(a.key.map { Keys.mediaKeys[$0] != nil } ?? false, "a known media key")
        case .menu: return need(a.identifier != nil || a.menu != nil, "identifier or menu path")
        case .menuExtra: return need(a.identifier != nil, "identifier")
        case .controlCenter: return need(a.identifier != nil && ["on", "off", "toggle"].contains(a.to ?? ""), "identifier and to: on|off|toggle")
        case .window: return need(a.op.map { WindowOps.all.contains($0) } ?? false, "a known op")
        case .builtin: return need(a.op.map { Builtins.all.contains($0) } ?? false, "a known op")
        }
    }
}

/// Fills `{slot}` placeholders.
public enum Slots {
    public struct Missing: Error, CustomStringConvertible {
        public let name: String
        public var description: String { "missing value for {\(name)}" }
    }

    public static func fill(_ template: String, _ values: [String: String]) throws -> String {
        var out = template
        for name in Phrase.slots(in: template) {
            guard let v = values[name], !v.isEmpty else { throw Missing(name: name) }
            out = out.replacingOccurrences(of: "{\(name)}", with: v)
        }
        return out
    }
}
