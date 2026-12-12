// Checks on the starter command list (commands.json) and the safety rules (D-007).

import Testing
@testable import TellMacCore

@Suite struct CatalogTests {
    let catalog = try! Catalog.bundled()

    @Test func loadsAndHasNoProblems() {
        #expect(catalog.problems() == [])
        #expect(catalog.commands.count > 150)
    }

    @Test func everyApprovedGroupIsThere() {
        let groups = Set(catalog.groupOrder)
        for g in ["apps", "windows", "desktops", "screens", "sound", "display", "network", "focus", "power",
                  "screenshots", "files", "editing", "web", "tellmac"] {
            #expect(groups.contains(g), "missing group \(g)")
        }
    }

    /// The 7 confirm rows and 2 hands-only rows of docs/starter-commands.md.
    @Test func safetyLevelsMatchTheApprovedList() {
        let confirm = Set(catalog.commands.filter { $0.safety == .confirm }.map(\.id))
        #expect(confirm == ["force-quit-app", "quit-all-apps", "quit-other-apps", "restart-mac", "shut-down",
                            "log-out", "empty-trash", "move-to-trash"])
        let handsOnly = Set(catalog.commands.filter { $0.safety == .handsOnly }.map(\.id))
        #expect(handsOnly == ["low-power-mode", "delete-immediately"])
    }

    @Test func handsOnlyCommandsOnlyOpenOrExplain() {
        for c in catalog.commands where c.safety == .handsOnly {
            #expect(c.run.kind == .open || c.run.op == "note", "\(c.id)")
        }
    }

    @Test func spokenWordsNeverBecomeCode() {
        for c in catalog.commands {
            #expect(Phrase.slots(in: c.run.script ?? "").isEmpty, "\(c.id) script")
            #expect(Phrase.slots(in: c.run.program ?? "").isEmpty, "\(c.id) program")
        }
    }

    @Test func problemsAreCaught() {
        var bad = catalog
        var c = bad.commands[0]
        c.run = Action(kind: .osa)
        c.run.script = "display dialog \"{app}\""
        c.safety = .handsOnly
        bad.commands = [c, c]
        let problems = bad.problems().joined(separator: "\n")
        #expect(problems.contains("duplicate id"))
        #expect(problems.contains("inside a program or script"))
        #expect(problems.contains("hands-only"))
    }
}

@Suite struct MenuSafetyTests {
    @Test(arguments: [
        ("Empty Bin…", Safety.run),            // Finder asks first with its own dialog
        ("Empty Bin", .confirm),               // the Option-key version skips that dialog
        ("Delete Immediately…", .handsOnly),
        ("Erase…", .handsOnly),
        ("Move to Bin", .run),
        ("Delete", .confirm),
        ("Remove Download", .confirm),
        ("Restart…", .run),
        ("Log Out Jane Doe…", .run),
        ("Force Quit…", .run),
        ("Quit All", .confirm),
        ("Send", .confirm),
        ("Sending Options", .run),             // a word that only starts like "Send"
        ("New Window", .run),
        ("Replace All", .confirm),
        ("Clear History…", .run),
    ])
    func classify(title: String, expected: Safety) {
        #expect(MenuSafety.classify(title) == expected, "\(title)")
    }
}

@Suite struct SlotTests {
    @Test func fillsAndRefusesMissing() throws {
        #expect(try Slots.fill("ctrl+{n}", ["n": "3"]) == "ctrl+3")
        #expect(throws: Slots.Missing.self) { try Slots.fill("{a} {b}", ["a": "x"]) }
    }

    @Test(arguments: [("7", 7), ("seven", 7), ("twenty five", 25), ("twenty-five", 25), ("40%", 40), ("a hundred", 100)])
    func numbers(text: String, value: Int) {
        #expect(Numbers.parse(text) == value)
    }

    @Test func notANumber() {
        #expect(Numbers.parse("loud") == nil)
        #expect(Numbers.parse("twenty twenty") == nil)
    }
}
