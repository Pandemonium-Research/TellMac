// Phrase notation (docs/command-survey.md, after Voice Control's format):
//   [the]            optional words
//   (open|launch)    one of several alternatives; alternatives may hold several words
//   [left|right]     optional, and one of several
//   {app}            a slot filled from what the user says
// Example: "(open|launch) [the] {app} [app]" expands to 8 phrases.

import Foundation

public enum Phrase {
    public struct ParseError: Error, CustomStringConvertible {
        public let message: String
        public var description: String { message }
    }

    indirect enum Node: Equatable {
        case word(String)
        case slot(String)
        case optional([[Node]])
        case choice([[Node]])
    }

    /// Every way to say the phrase, in order, without duplicates. Words are separated by single spaces.
    public static func expand(_ phrase: String, limit: Int = 2000) throws -> [String] {
        var parser = Parser(Array(phrase))
        let seq = try parser.sequence()
        if parser.pos < parser.chars.count { throw ParseError(message: "unexpected \"\(parser.chars[parser.pos])\"") }
        var out: [String] = []
        var seen = Set<String>()
        for words in try variants(seq, limit: limit) {
            let s = words.joined(separator: " ")
            if !s.isEmpty, seen.insert(s).inserted { out.append(s) }
        }
        return out
    }

    /// Slot names in a phrase or template, in order of appearance.
    public static func slots(in text: String) -> [String] {
        var out: [String] = []
        var i = text.startIndex
        while let open = text[i...].firstIndex(of: "{") {
            guard let close = text[open...].firstIndex(of: "}") else { break }
            let name = String(text[text.index(after: open)..<close])
            if !name.isEmpty, !out.contains(name) { out.append(name) }
            i = text.index(after: close)
        }
        return out
    }

    static func variants(_ seq: [Node], limit: Int) throws -> [[String]] {
        var acc: [[String]] = [[]]
        for node in seq {
            let options: [[String]]
            switch node {
            case .word(let w): options = [[w]]
            case .slot(let s): options = [["{\(s)}"]]
            case .choice(let alts): options = try alts.flatMap { try variants($0, limit: limit) }
            case .optional(let alts): options = try alts.flatMap { try variants($0, limit: limit) } + [[]]
            }
            acc = acc.flatMap { prefix in options.map { prefix + $0 } }
            if acc.count > limit { throw ParseError(message: "more than \(limit) variants") }
        }
        return acc
    }

    struct Parser {
        let chars: [Character]
        var pos = 0
        init(_ chars: [Character]) { self.chars = chars }

        /// Items up to a closing bracket, a "|" or the end.
        mutating func sequence() throws -> [Node] {
            var nodes: [Node] = []
            while pos < chars.count {
                let c = chars[pos]
                switch c {
                case " ": pos += 1
                case "]", ")", "|": return nodes
                case "[":
                    pos += 1
                    let alts = try alternatives(closing: "]")
                    nodes.append(.optional(alts))
                case "(":
                    pos += 1
                    let alts = try alternatives(closing: ")")
                    nodes.append(.choice(alts))
                case "{":
                    guard let end = chars[pos...].firstIndex(of: "}") else { throw ParseError(message: "unclosed {") }
                    let name = String(chars[(pos + 1)..<end])
                    if name.isEmpty || name.contains(" ") { throw ParseError(message: "bad slot name \"\(name)\"") }
                    nodes.append(.slot(name))
                    pos = end + 1
                default:
                    var word = ""
                    while pos < chars.count, !" []()|{}".contains(chars[pos]) { word.append(chars[pos]); pos += 1 }
                    nodes.append(.word(word))
                }
            }
            return nodes
        }

        mutating func alternatives(closing: Character) throws -> [[Node]] {
            var alts: [[Node]] = [try sequence()]
            while pos < chars.count, chars[pos] == "|" {
                pos += 1
                alts.append(try sequence())
            }
            guard pos < chars.count, chars[pos] == closing else { throw ParseError(message: "missing \"\(closing)\"") }
            pos += 1
            if alts.allSatisfy({ $0.isEmpty }) { throw ParseError(message: "empty group") }
            return alts
        }
    }
}
