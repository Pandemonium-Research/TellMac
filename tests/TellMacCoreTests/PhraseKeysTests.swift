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

    /// A real keyboard's hidden flags, which macOS's ⌃-arrow shortcuts need (F-010).
    @Test func implicitFlags() {
        #expect(Keys.implicitFlags(123) == [.maskSecondaryFn, .maskNumericPad])  // left arrow
        #expect(Keys.implicitFlags(126) == [.maskSecondaryFn, .maskNumericPad])  // up arrow
        #expect(Keys.implicitFlags(122) == .maskSecondaryFn)                     // F1
        #expect(Keys.implicitFlags(0).isEmpty)                                    // A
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

/// Which Space a desktop command goes to. This Mac's layout on 12 Dec 2026:
/// full-screen app, full-screen app, desktop, full-screen app, full-screen app (F-010).
@Suite struct DesktopTargetTests {
    let spaces = [false, false, true, false, false].enumerated().map { Desktops.Space(id: $0.offset, isDesktop: $0.element) }

    @MainActor @Test func nextAndPrevious() throws {
        #expect(try Desktops.target("next-desktop", n: nil, list: spaces, current: 2) == 3)
        #expect(try Desktops.target("previous-desktop", n: nil, list: spaces, current: 2) == 1)
    }

    @MainActor @Test func edges() {
        #expect(throws: RunError.self) { try Desktops.target("next-desktop", n: nil, list: spaces, current: 4) }
        #expect(throws: RunError.self) { try Desktops.target("previous-desktop", n: nil, list: spaces, current: 0) }
    }

    @MainActor @Test func desktopNumbersSkipFullScreenApps() throws {
        #expect(try Desktops.target("go-to-desktop", n: 1, list: spaces, current: 0) == 2)
        #expect(throws: RunError.self) { try Desktops.target("go-to-desktop", n: 2, list: spaces, current: 0) }
    }
}

@Suite struct HalfLayoutTests {
    @Test func halves() {
        let area = CGRect(x: 0, y: 33, width: 1512, height: 868)
        let w = CGRect(x: 10, y: 50, width: 400, height: 300)
        #expect(WindowOps.frame("left-half", window: w, area: area) == CGRect(x: 0, y: 33, width: 756, height: 868))
        #expect(WindowOps.frame("right-half", window: w, area: area) == CGRect(x: 756, y: 33, width: 756, height: 868))
    }
}
