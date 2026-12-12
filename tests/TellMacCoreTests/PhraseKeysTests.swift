// Phrase notation, key parsing, menu shortcut decoding and window layouts.

import CoreGraphics
import Testing
@testable import TellMacCore

@Suite struct PhraseTests {
    @Test func optionalAndChoice() throws {
        #expect(try Phrase.expand("(open|launch) [the] {app}") == ["open the {app}", "open {app}", "launch the {app}", "launch {app}"])
    }

    @Test func multiWordAlternatives() throws {
        #expect(try Phrase.expand("keep [the mac] awake") == ["keep the mac awake", "keep awake"])
        #expect(try Phrase.expand("[go to|switch to] desktop {n}") == ["go to desktop {n}", "switch to desktop {n}", "desktop {n}"])
    }

    @Test func noDuplicatesOrEmpty() throws {
        #expect(try Phrase.expand("[a|a] b") == ["a b", "b"])
        #expect(try Phrase.expand("[x]") == ["x"])
    }

    @Test(arguments: ["(open", "[the", "open)", "{app", "()", "{bad name}"])
    func malformed(_ phrase: String) {
        #expect(throws: Phrase.ParseError.self) { try Phrase.expand(phrase) }
    }

    @Test func slotsInOrder() {
        #expect(Phrase.slots(in: "put {app1} and {app2} side by side {app1}") == ["app1", "app2"])
    }
}

@Suite struct KeysTests {
    @Test func parses() throws {
        #expect(try Keys.parse("ctrl+right") == KeyCombo(code: 124, flags: .maskControl))
        #expect(try Keys.parse("shift+cmd+3") == KeyCombo(code: 20, flags: [.maskShift, .maskCommand]))
        #expect(try Keys.parse("alt+cmd+escape").code == 53)
    }

    @Test(arguments: ["", "cmd+", "hyper+a", "cmd+nosuchkey"])
    func rejects(_ text: String) {
        #expect(throws: Keys.ParseError.self) { try Keys.parse(text) }
    }

    @Test func symbols() {
        #expect(Keys.symbol("ctrl+right") == "⌃→")
        #expect(Keys.symbol("shift+cmd+3") == "⇧⌘3")
        #expect(Keys.symbol("alt+shift+cmd+v") == "⌥⇧⌘V")
    }

    @Test func everyKeyInTheCatalogParses() throws {
        for c in try Catalog.bundled().commands {
            for k in c.run.keys ?? [] {
                let filled = k.replacingOccurrences(of: "{n}", with: "1")
                #expect(throws: Never.self, "\(c.id): \(k)") { try Keys.parse(filled) }
            }
        }
    }
}

/// Decoding menu shortcuts (Part 1), cases found on this Mac (FINDINGS.md F-006).
@Suite struct ShortcutTests {
    @Test func commandLetter() { #expect(Shortcut.format(char: "N", glyph: nil, virtualKey: nil, modifiers: 0) == "⌘N") }
    @Test func shiftCommand() { #expect(Shortcut.format(char: "N", glyph: nil, virtualKey: nil, modifiers: 1) == "⇧⌘N") }
    @Test func globeControl() {
        // Window > Centre in Finder: modifiers 0x1C = Globe + no Command + Control.
        #expect(Shortcut.format(char: "C", glyph: nil, virtualKey: nil, modifiers: 0x1C) == "🌐⌃C")
    }
    @Test func keyCodeOnly() {
        // Window > Move & Resize > Left: only a virtual key code (123 = left arrow).
        #expect(Shortcut.format(char: nil, glyph: nil, virtualKey: 123, modifiers: 0x1C) == "🌐⌃←")
    }
    @Test func glyphWins() {
        // Edit > Start Dictation: the microphone key alone (glyph 0x96, no Command).
        #expect(Shortcut.format(char: "x", glyph: 0x96, virtualKey: nil, modifiers: 8) == "🎤")
        #expect(Shortcut.format(char: nil, glyph: 0x17, virtualKey: nil, modifiers: 0) == "⌘⌫")
    }
    @Test func none() { #expect(Shortcut.format(char: nil, glyph: nil, virtualKey: nil, modifiers: 0) == nil) }
    @Test func functionKeys() {
        #expect(Shortcut.keyName("\u{F704}") == "F1")
        #expect(Shortcut.format(char: nil, glyph: 0x6F, virtualKey: nil, modifiers: 8) == "F1")
    }
}

@Suite struct WindowLayoutTests {
    let area = CGRect(x: 0, y: 25, width: 1500, height: 900)
    let window = CGRect(x: 100, y: 100, width: 600, height: 400)

    @Test func thirds() {
        #expect(WindowOps.frame("left-third", window: window, area: area) == CGRect(x: 0, y: 25, width: 500, height: 900))
        #expect(WindowOps.frame("center-third", window: window, area: area) == CGRect(x: 500, y: 25, width: 500, height: 900))
        #expect(WindowOps.frame("right-two-thirds", window: window, area: area) == CGRect(x: 500, y: 25, width: 1000, height: 900))
    }

    @Test func biggerStaysOnScreen() {
        let r = WindowOps.frame("bigger", window: CGRect(x: 0, y: 25, width: 1400, height: 880), area: area)!
        #expect(area.contains(r))
        #expect(r.width == 1500)
    }

    @Test func smallerHasAFloor() {
        let r = WindowOps.frame("smaller", window: CGRect(x: 10, y: 30, width: 210, height: 160), area: area)!
        #expect(r.width == 200 && r.height == 150)
    }
}
