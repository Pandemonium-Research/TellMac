// Checks on the talk key's rules, its text form, and how it's saved (DECISIONS.md D-027).

import AppKit
import Carbon.HIToolbox
import Foundation
import Testing
@testable import TellMacCore

@Suite struct TalkKeyTests {
    let ctrl = TalkKey.control, opt = TalkKey.option, cmd = TalkKey.command, shift = TalkKey.shift

    func key(_ code: Int, _ modifiers: UInt32, _ label: String) -> TalkKey {
        TalkKey(keyCode: UInt32(code), modifiers: modifiers, keyLabel: label)
    }

    @Test func standardIsOptionSpace() {
        #expect(TalkKey.standard.text == "⌥Space")
        #expect(TalkKey.standard.conversationText == "⌥⇧Space")
        #expect(TalkKey.standard.ruleProblem == nil)
        #expect(TalkKey.standard.keycaps == ["⌥ option", "space"])
    }

    @Test func textUsesApplesOrder() {
        let k = key(kVK_ANSI_T, cmd | opt | ctrl, "T")
        #expect(k.text == "⌃⌥⌘T")
        #expect(k.conversationText == "⌃⌥⇧⌘T")
        #expect(k.keycaps == ["⌃ control", "⌥ option", "⌘ command", "T"])
    }

    @Test func allowedKeys() {
        for k in [key(kVK_ANSI_T, ctrl | opt, "T"), key(kVK_ANSI_K, opt | cmd, "K"), key(kVK_Space, ctrl, "Space"),
                  key(kVK_F5, opt, "F5"), key(kVK_ANSI_T, ctrl, "T"), key(kVK_Return, ctrl | opt, "Return")] {
            #expect(k.ruleProblem == nil, "\(k.text) should be allowed")
        }
    }

    @Test func refusedKeys() {
        let refused: [(TalkKey, String)] = [
            (key(kVK_Space, opt | shift, "Space"), "⇧ is kept"),            // ⇧ is conversation mode's
            (key(kVK_ANSI_T, 0, "T"), "Hold ⌃ or ⌥"),                         // no modifier
            (key(kVK_Space, cmd, "Space"), "⌘ alone"),                        // every app's ⌘ shortcuts
            (key(kVK_Return, opt, "Return"), "answer TellMac's questions"),   // the panel's confirm key
            (key(kVK_Escape, opt, "Esc"), "answer TellMac's questions"),      // the panel's cancel key
            (key(kVK_ANSI_A, opt, "A"), "types a character"),                 // å
            (key(kVK_ANSI_2, opt, "2"), "types a character"),                 // ™
            (key(kVK_LeftArrow, opt, "←"), "by word"),                        // word left
            (key(kVK_Delete, opt, "Delete"), "by word"),                      // delete a word
            (key(kVK_Option, opt, "Key 58"), "then press another key"),       // a modifier on its own
        ]
        for (k, why) in refused {
            #expect(k.ruleProblem?.contains(why) == true, "\(k.text): \(k.ruleProblem ?? "allowed")")
        }
    }

    @Test func parsesText() {
        #expect(TalkKey.parse("opt+space") == .standard)
        #expect(TalkKey.parse("ctrl + opt + T") == key(kVK_ANSI_T, ctrl | opt, "T"))
        #expect(TalkKey.parse("cmd+alt+k") == key(kVK_ANSI_K, cmd | opt, "K"))
        #expect(TalkKey.parse("opt+f5") == key(kVK_F5, opt, "F5"))
        #expect(TalkKey.parse("ctrl+opt+slash")?.keyLabel == "/")
        #expect(TalkKey.parse("opt+shift+space")?.ruleProblem != nil)
        for bad in ["opt", "opt+banana", "opt+space+t", ""] { #expect(TalkKey.parse(bad) == nil, "\(bad)") }
    }

    @Test func labelsRecordedKeys() {
        #expect(TalkKey.label(keyCode: UInt32(kVK_Space), typed: " ") == "Space")
        #expect(TalkKey.label(keyCode: UInt32(kVK_ANSI_T), typed: "t") == "T")
        #expect(TalkKey.label(keyCode: UInt32(kVK_F12), typed: nil) == "F12")
        #expect(TalkKey.label(keyCode: 200, typed: nil) == "Key 200")
    }

    @Test func modifiersConvert() {
        let all = ctrl | opt | shift | cmd
        #expect(TalkKey.carbonModifiers(TalkKey.cocoaModifiers(all)) == all)
        #expect(SystemShortcuts.cocoaFlags(ctrl | opt) == 0x40000 | 0x80000)
    }

    @Test func conversationMenuKey() {
        let space = TalkKey.standard.conversationMenuKey
        #expect(space?.key == " ")
        #expect(space?.modifiers == [.option, .shift])
        #expect(key(kVK_F5, opt, "F5").conversationMenuKey?.key == String(Character(UnicodeScalar(NSF5FunctionKey)!)))
        #expect(key(kVK_ANSI_T, ctrl | opt, "T").conversationMenuKey?.key == "t")
    }

    @Test func menuShortcutsAreRefused() {
        // Emoji & Symbols, in every app's Edit menu.
        #expect(key(kVK_Space, ctrl | cmd, "Space").problem?.contains("macOS uses") == true)
    }
}

@Suite struct SettingsTalkKeyTests {
    func decode(_ json: String) throws -> Settings { try JSONDecoder().decode(Settings.self, from: Data(json.utf8)) }

    @Test func missingMeansOptionSpace() throws {
        #expect(try decode(#"{"caption":"words"}"#).talkKey == .standard)
    }

    @Test func savedKeyComesBack() throws {
        var s = Settings()
        s.talkKey = TalkKey(keyCode: UInt32(kVK_ANSI_T), modifiers: TalkKey.control | TalkKey.option, keyLabel: "T")
        let back = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(s))
        #expect(back.talkKey == s.talkKey)
    }

    @Test func refusedKeyFallsBack() throws {
        // ⌥⇧Space, as an edited file might have it: conversation mode's key can't be the talk key.
        let json = #"{"talkKey":{"keyCode":49,"modifiers":2560,"keyLabel":"Space"}}"#
        #expect(try decode(json).talkKey == .standard)
    }

    @Test func setFromText() {
        var s = Settings()
        #expect(s.set("talk-key", "ctrl+opt+t") == nil)
        #expect(s.talkKey.text == "⌃⌥T")
        #expect(s.set("talk-key", "opt+a")?.contains("types a character") == true)
        #expect(s.set("talk-key", "nonsense") != nil)
        #expect(s.talkKey.text == "⌃⌥T")
    }
}
