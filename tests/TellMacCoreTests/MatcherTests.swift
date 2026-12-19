// The phrase matcher: recognized text to command and slot values (Part 3).

import Testing
@testable import TellMacCore
import ApplicationServices
import AppKit

@Suite struct MatcherTests {
    static let catalog = try! Catalog.bundled()
    static let matcher = Matcher(catalog: catalog)
    static let values = Samples.slotValues(catalog: catalog, apps: ["Google Chrome", "TextEdit", "Visual Studio Code"])

    func match(_ text: String) -> Match? { Self.matcher.match(text, values: Self.values) }

    @Test(arguments: [
        ("Open Safari.", "open-app"),
        ("open downloads", "open-downloads"),
        ("Close the window", "close-window"),
        ("quit chrome", "quit-app"),
        ("Go to desktop 2", "go-to-desktop"),
        ("desktop two", "go-to-desktop"),
        ("move right", "next-desktop"),
        ("Set the volume to 40%.", "set-volume"),
        ("search youtube for lo-fi beats", "search-site"),
        ("Wi-Fi off", "wifi-off"),
        ("WiFi off", "wifi-off"),
        ("What's my IP address?", "network-info"),
        ("open bluetooth settings", "open-settings-pane"),
        ("Take a screenshot.", "screenshot"),
        ("turn on dark mode", "dark-mode-on"),
        ("make it bigger", "window-bigger"),
        ("move the window to the left half", "left-half"),
        ("left half", "left-half"),
        ("put notes and safari side by side", "side-by-side"),
        ("google cats", "web-search"),
        ("show desktop", "show-desktop"),
        ("show safari", "switch-to-app"),
        ("mute the mic", "mic-mute"),
        ("empty the bin", "empty-trash"),
        // From the first spoken test (T-009):
        ("Open text edit.", "open-app"),
        ("Open new window.", "new-window"),
        ("Open YouTube in Safari, please.", "open-site"),
        ("Can you open safari please", "open-app"),
        ("Move, right?", "next-desktop"),
        // A wake word in front, however it was heard (T-012, the user's first always-on try):
        ("Hey Mac, open downloads.", "open-downloads"),
        ("Hey, Mac, open Safari.", "open-app"),
        ("Tell Mac, take a screenshot.", "screenshot"),
        ("TellMac, show the desktop.", "show-desktop"),
        // App nicknames and words around app names (D-015):
        ("go to the chrome window", "switch-to-app"),
        ("open vs code", "open-app"),
        ("quit the safari app", "quit-app"),
        // From the user's conversation-mode test (T-014):
        ("Move to the left tab.", "previous-tab"),
        ("go to the next tab", "next-tab"),
        ("Move right again.", "next-desktop"),
        // Typing (D-016):
        ("type hello world", "type-text"),
        ("type hello world in the search bar", "type-in-field"),
        ("put my name into the name field", "type-in-field"),
        ("press enter", "press-enter"),
        ("ask claude what the capital of peru is", "ask-ai"),
        ("start typing", "start-typing"),
        ("stop typing", "stop-typing"),
        // From the user's typing test (T-015):
        ("Type MrBeast video in the textbox.", "type-in-field"),
        ("Type in the search box for MrBeast video.", "type-in-field"),
        ("Go to mission control.", "mission-control"),
        // Clicking inside a window (D-018):
        ("click Done", "click-named"),
        ("Click on the Save button.", "click-named"),
        ("press the send button", "click-named"),
        ("open the downloads link", "click-named"),
        ("Open the top note on the left.", "click-position"),
        ("click the second result", "click-position"),
        ("open the first video", "click-position"),
        ("select the last item in the sidebar", "click-position"),
        ("show numbers", "show-numbers"),
        ("hide the numbers", "hide-numbers"),
        ("click 7", "click-number"),
        ("click seven", "click-number"),
        ("number twelve", "click-number"),
        // From the user's Notes test (T-018):
        ("Move to the first note.", "click-position"),
        ("Click on note one.", "click-position"),
        ("Click on note one on the left.", "click-position"),
        ("open email 3", "click-position"),
        ("Click on number 3.", "click-number"),
        ("Go to the top left note.", "click-position"),
        // T-019:
        ("Click escape.", "press-key"),
        ("press the escape key", "press-key"),
        ("hit tab", "press-key"),
        ("open desktop", "open-desktop-folder"),
        ("Go to desktop.", "go-to-desktop"),
        ("go to the main desktop", "go-to-desktop"),
        ("take me back to the first desktop", "go-to-desktop"),
        ("show desktop", "show-desktop"),
        ("Escape.", "escape"),
        // T-021:
        ("that's it, thank you", "end-conversation"),
        ("uh, go to youtube.com", "open-site"),
        // T-022:
        ("Keep it to the right.", "right-half"),
        ("put this window on the left", "left-half"),
        ("Scroll down.", "scroll-down"),
        ("scroll up a bit", "scroll-up"),
        ("go to the bottom", "scroll-bottom"),
        ("search for github.com", "open-site"),
        // T-023:
        ("Enter", "press-enter"),
        ("Send", "press-enter"),
        ("Return.", "press-enter"),
        ("Move to Safari.", "switch-to-app"),
        ("github.com", "open-site"),
        ("Search for github.com on this", "open-site"),

        ("show me number badges", "show-numbers"),
        // Not clicking:
        ("press enter", "press-enter"),
        ("open a new tab", "new-tab"),
        ("open the last download", "open-last-download"),
        // Everyday brightness and battery wording (T-030):
        ("turn up the brightness", "brightness-up"),
        ("increase screen brightness", "brightness-up"),
        ("make the screen brighter", "brightness-up"),
        ("the display is too dim", "brightness-up"),
        ("lower the brightness", "brightness-down"),
        ("dim the screen", "brightness-down"),
        ("my screen is too bright", "brightness-down"),
        ("battery percentage", "battery"),
        ("what's my battery at", "battery"),
        ("how much charge is left", "battery"),
        ("how much battery do I have left", "battery"),
        ("turn up the brightness a bit", "brightness-up"),
        ("increase my screen's brightness", "brightness-up"),
        ("lower the brightness a little", "brightness-down"),
        // Everyday volume, saving and help wording (T-031):
        ("turn up the volume", "volume-up"),
        ("increase the volume", "volume-up"),
        ("make it louder", "volume-up"),
        ("it's too quiet", "volume-up"),
        ("lower the volume", "volume-down"),
        ("turn the sound down", "volume-down"),
        ("make the music quieter", "volume-down"),
        ("this is too loud", "volume-down"),
        ("turn off the sound", "mute"),
        ("save my work", "save"),
        ("save the changes", "save"),
        ("what can you do", "help"),
        ("list all commands", "help"),
        // Wordings the user's live test missed, and earlier gaps (T-035, T-036):
        ("can you turn the brightness up a bit", "brightness-up"),
        ("turn down the brightness a little bit", "brightness-down"),
        ("turn the brightness down a little", "brightness-down"),
        ("a little louder", "volume-up"),
        ("make it a little louder", "volume-up"),
        ("make it a bit quieter please", "volume-down"),
        ("turn it down a little", "volume-down"),
        ("pull up safari for me", "open-app"),
        ("exit safari", "quit-app"),
        ("exit full screen", "full-screen"),
        ("okay, that's it. thank you so much.", "end-conversation"),
        ("keep my mac awake", "keep-awake"),
        ("shutdown", "shut-down"),
        ("reboot", "restart-mac"),
        ("unpause the music", "play-pause"),
        ("mute the system", "mute"),
        ("show me my downloads", "open-downloads"),
        ("make this window take up the whole screen", "fill-screen"),
        // Simple exchanges get a reply (T-036):
        ("are you there", "are-you-there"),
        ("can you hear me", "are-you-there"),
        ("is this working", "are-you-there"),
        // Everyday wordings the model turned down (T-046, tests/planner/everyday.tsv):
        ("I want to see my downloads", "open-downloads"),
        ("i'd like to see my documents", "open-documents"),
        ("where are the files I downloaded", "open-downloads"),
        ("where are my downloads", "open-downloads"),
        ("I can barely hear this", "volume-up"),
        ("I can't hear anything", "volume-up"),
        ("it's way too loud", "volume-down"),
        ("it's way too bright in here", "brightness-down"),
        ("the screen is really too dim", "brightness-up"),
        ("it's too dark in here", "brightness-up"),
        ("how much juice do I have left", "battery"),
        ("I need to look at the desktop", "show-desktop"),
        ("let me see the desktop", "show-desktop"),
        ("show me the desktop", "show-desktop"),
        ("switch to dark mode please", "dark-mode-on"),
        ("go to light mode", "dark-mode-off"),
        ("I wanna take a screenshot", "screenshot"),
        ("can I open safari", "open-app"),
        // ... while the old meanings stay (T-046):
        ("open my desktop", "open-desktop-folder"),
        ("go to the main desktop", "go-to-desktop"),
    ])
    func matches(text: String, id: String) {
        #expect(match(text)?.command.id == id, "\(text)")
    }

    @Test func slotValues() {
        #expect(match("set the volume to 40%")?.slots == ["n": "40"])
        #expect(match("put notes and safari side by side")?.slots == ["app1": "Notes", "app2": "Safari"])
        #expect(match("Open text edit.")?.slots == ["app": "TextEdit"])
        #expect(match("Open YouTube in Safari, please.")?.slots == ["site": "youtube", "browser": "Safari"])
        #expect(match("search youtube for lo-fi beats")?.slots == ["engine": "youtube", "text": "lo fi beats"])
        #expect(match("open bluetooth settings")?.slots == ["pane": "Bluetooth"])
        // Said in another unit (T-036): keep-awake counts minutes, set-volume is a percentage.
        #expect(match("keep my mac awake for an hour")?.slots == ["n": "60"])
        #expect(match("keep the mac awake for half an hour")?.slots == ["n": "30"])
        #expect(match("keep the mac awake for 30 minutes")?.slots == ["n": "30"])
        #expect(match("turn the volume all the way down")?.slots == ["n": "0"])
        #expect(match("set the volume to max")?.slots == ["n": "100"])
    }

    /// "Turn it down" right after a brightness change means brightness (D-022).
    @Test func itFollowsTheLastChange() {
        #expect(Matcher.itMeans("volume-down", in: "turn it down a little", lastChanged: "brightness") == "brightness-down")
        #expect(Matcher.itMeans("volume-up", in: "turn it up", lastChanged: "brightness") == "brightness-up")
        #expect(Matcher.itMeans("volume-down", in: "turn it down", lastChanged: "volume") == "volume-down")
        #expect(Matcher.itMeans("volume-down", in: "turn it down", lastChanged: nil) == "volume-down")
        #expect(Matcher.itMeans("volume-up", in: "make it louder", lastChanged: "brightness") == "volume-up")
        #expect(Matcher.itMeans("volume-down", in: "turn the volume down", lastChanged: "brightness") == "volume-down")
        #expect(Matcher.changes("set-volume") == "volume")
        #expect(Matcher.changes("brightness-up") == "brightness")
        #expect(Matcher.changes("open-app") == nil)
    }

    @Test(arguments: ["hello there, how was your weekend", "open nosuchapp", "set the volume to 400", "go to desktop 20", "",
                      "Don't close the window", "do not quit safari", "open safari in notes",
                      "dim the lights", "increase the brightness in the room", "turn up the brightness of the lamp",
                      "turn up the volume on the tv", "save this song", "what can you do about the weather",
                      "keep my mac awake for a while", "bring up a fresh tab",
                      // Wishes TellMac can't do stay unmatched once "I want to" / "let me" / "can I" go (T-046):
                      "I want to know the weather", "let me think", "I need to go", "can I ask you something",
                      "I can't hear you over the music", "it's too bright outside to go for a walk"])
    func noMatch(_ text: String) {
        #expect(match(text) == nil, "\(text)")
    }

    @Test func normalizing() {
        #expect(Matcher.normalize("Wi-Fi off.") == ["wi", "fi", "off"])
        #expect(Matcher.normalize("Open example.com, please!") == ["open", "example.com", "please"])
        #expect(Matcher.normalize("What’s my IP?") == ["what's", "my", "ip"])
    }

    /// Every command's own example sentence must come back to that command. A failure means two
    /// commands are said the same way.
    @Test func everySampleMatchesItsCommand() {
        var wrong: [String] = []
        for s in Samples.all(Self.catalog) {
            let got = match(s.text)?.command.id
            if got != s.commandID { wrong.append("\"\(s.text)\" → \(got ?? "nothing"), expected \(s.commandID)") }
        }
        let report = "\(wrong.count) of \(Self.catalog.commands.count):\n" + wrong.joined(separator: "\n")
        #expect(wrong.isEmpty, Comment(rawValue: report))
    }
}

/// Tolerating one misheard word (T-009, D-010).
@Suite struct SoundAlikeTests {
    @Test func keys() {
        #expect(Matcher.soundKey("machine") == Matcher.soundKey("mission"))
        #expect(Matcher.soundKey("sapphire") == Matcher.soundKey("safari"))
        #expect(Matcher.soundKey("window") != Matcher.soundKey("widow"))
        #expect(Matcher.soundKey("close") != Matcher.soundKey("open"))
    }

    @Test func oneMisheardWord() {
        let values = Samples.slotValues(catalog: MatcherTests.catalog, apps: ["Safari", "TextEdit"])
        let m = MatcherTests.matcher
        #expect(m.match("open machine control", values: values)?.command.id == "mission-control")
        #expect(m.match("open sapphire", values: values)?.slots["app"] == "Safari")
        #expect(m.match("open wikipedia and safari", values: values)?.slots["browser"] == "Safari")
        // Never two misheard words, and never a negation.
        #expect(m.match("open machine controller", values: values) == nil)
        #expect(m.match("don't open mission control", values: values) == nil)
    }
}

/// Opening a file by a spoken name (D-010).
@Suite struct FileSearchTests {
    @Test func fileNameWords() {
        #expect(FileSearch.words(ofFileName: "Jane_Kenneth_AcademicCV-2025.pdf") == ["jane", "kenneth", "academic", "cv", "2025", "pdf"])
    }

    @Test func spokenNamesFit() {
        #expect(FileSearch.score(query: "Jane Kennet Academic CV", fileName: "Jane_Kenneth_Academic_CV.pdf") > 0.9)
        #expect(FileSearch.score(query: "the project report", fileName: "Project Report final.docx") > 0.9)
        #expect(FileSearch.score(query: "budget", fileName: "Holiday photos.zip") < 0.5)
    }

    @Test func phrasesFromTheSpokenTest() {
        let values = Samples.slotValues(catalog: MatcherTests.catalog)
        let m = MatcherTests.matcher
        let file = m.match("Open Jane Kennet Academic, CV in downloads.", values: values)
        #expect(file?.command.id == "open-file-in")
        #expect(file?.slots == ["file": "jane kennet academic cv", "folder": "downloads"])
        #expect(m.match("Show me my applications.", values: values)?.command.id == "apps-view")
        #expect(m.match("Exit mission control.", values: values)?.command.id == "close-mission-control")
        #expect(m.match("Close machine control.", values: values)?.command.id == "close-mission-control")
    }
}

/// Carrying the verb into a short second step (D-015).
@Suite struct CarryVerbTests {
    @Test func shortPartsBorrowTheVerb() {
        let values = Samples.slotValues(catalog: MatcherTests.catalog, apps: ["Safari", "Visual Studio Code", "Google Chrome"])
        let m = MatcherTests.matcher
        #expect(Matcher.parts(of: "open safari and then youtube") == ["open safari", "youtube"])
        #expect(m.matchPart("youtube", after: "open safari", values: values)?.command.id == "open-site")
        #expect(m.matchPart("bluetooth", after: "turn off wifi", values: values)?.command.id == "bluetooth-off")
        #expect(m.matchPart("take a screenshot", after: "open safari", values: values)?.command.id == "screenshot")
    }

    @Test func nicknames() {
        let values = Samples.slotValues(catalog: MatcherTests.catalog, apps: ["Visual Studio Code", "Google Chrome"])
        #expect(values.value("app", "vs code", range: nil) == "Visual Studio Code")
        #expect(values.value("app", "vscode", range: nil) == "Visual Studio Code")
        #expect(values.value("app", "the chrome window", range: nil) == "Google Chrome")
        #expect(values.value("app", "window", range: nil) == nil)
    }
}

/// The battery answer shown on the panel.
@Suite struct BatterySentenceTests {
    @Test func sentences() {
        let full = "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)\t100%; charged; 0:00 remaining present: true"
        #expect(Builtins.batterySentence(full) == "Battery 100%, charged, on the power adapter.")
        let low = "Now drawing from 'Battery Power'\n -InternalBattery-0 (id=1)\t54%; discharging; 3:21 remaining present: true"
        #expect(Builtins.batterySentence(low) == "Battery 54%, about 3:21 left, on battery.")
        let charging = "Now drawing from 'AC Power'\n -InternalBattery-0 (id=1)\t80%; charging; 0:45 remaining present: true"
        #expect(Builtins.batterySentence(charging) == "Battery 80%, charging, full in about 0:45, on the power adapter.")
    }
}

/// Typing (D-016): text kept as it was said, and the field slot.
@Suite struct TypingTests {
    @Test func rawText() {
        #expect(Typing.rawText(of: "hello world", in: "Type Hello, World.") == "Hello, World")
        #expect(Typing.rawText(of: "what's the capital of peru", in: "Ask Claude what's the capital of Peru?") == "what's the capital of Peru?")
        #expect(Typing.rawText(of: "i live in london", in: "Type I live in London.") == "I live in London")
    }

    @Test func fieldsMustNameAField() {
        let values = Samples.slotValues(catalog: MatcherTests.catalog)
        #expect(values.value("field", "search bar", range: nil) != nil)
        #expect(values.value("field", "london", range: nil) == nil)
        // "type I live in London" is plain typing, not typing into a field called London.
        #expect(MatcherTests.matcher.match("type I live in London", values: values)?.command.id == "type-text")
        #expect(values.value("assistant", "chat gpt", range: nil) == "ChatGPT")
        #expect(values.value("field", "textbox", range: nil) == "text box")
        // A misheard address one letter off a known site goes to the known site; others are left alone (T-023).
        #expect(values.value("site", "githab.com", range: nil) == "github")
        #expect(values.value("site", "example.com", range: nil) == "example.com")
        #expect(MatcherTests.matcher.match("Open the top note on the left.", values: values)?.slots == ["ordinal": "1", "thing": "note", "area": "left"])
        #expect(MatcherTests.matcher.match("click the last one", values: values)?.slots == ["ordinal": "last", "thing": "one"])
        #expect(MatcherTests.matcher.match("go to the second desktop", values: values)?.command.id != "click-position")
        #expect(MatcherTests.matcher.match("Type in the search box for MrBeast video.", values: values)?.slots == ["field": "search box", "text": "mrbeast video"])
    }
}

/// The pill's live words (D-017): tidied, or the command they match so far.
@Suite struct LiveCaptionTests {
    let values = Samples.slotValues(catalog: MatcherTests.catalog)

    @Test func tidying() {
        #expect(LiveCaption.tidy("Um, open Safari.") == "open Safari")
        #expect(LiveCaption.tidy("uh") == "")
        #expect(LiveCaption.tidy("What's the battery percentage?") == "What's the battery percentage?")
    }

    @Test func wordsStyle() {
        #expect(LiveCaption.caption("Um, open Safari", style: .words, matcher: MatcherTests.matcher, values: values) == "open Safari")
        #expect(LiveCaption.caption("um", style: .words, matcher: MatcherTests.matcher, values: values) == nil)
    }

    @Test func intentStyle() {
        #expect(LiveCaption.caption("open safari", style: .intent, matcher: MatcherTests.matcher, values: values) == "→ Open Safari")
        #expect(LiveCaption.caption("open safari and then youtube", style: .intent, matcher: MatcherTests.matcher, values: values)
                == "→ Open Safari, then open youtube")
        #expect(LiveCaption.caption("click the second note", style: .intent, matcher: MatcherTests.matcher, values: values)
                == "→ Click the second note")
        // Words that match nothing yet stay as words.
        #expect(LiveCaption.caption("open the pod bay", style: .intent, matcher: MatcherTests.matcher, values: values) == "open the pod bay")
    }
}

/// Matching a spoken name to an on-screen label (D-018, T-018). Labels here are made-up stand-ins.
@Suite struct ClickNameTests {
    @Test func symbolsAndUnits() {
        #expect(Clicking.canonical("H=40 cm Monday") == ["h", "equals", "40", "cm", "monday"])
        #expect(Clicking.canonical("H equal to 40 centimetre") == ["h", "equals", "40", "cm"])
        #expect(Clicking.canonical("Box 40cm") == ["box", "40", "cm"])
    }

    @Test func nearlyTheSame() {
        #expect(Clicking.fits("duranda", "dhurandhar"))
        #expect(Clicking.fits("inspect", "inspector"))
        #expect(!Clicking.fits("send", "save"))
    }

    @Test func spokenNamesFindLabels() {
        let dummy = AXUIElementCreateApplication(0)
        func row(_ label: String) -> Clicking.Target { Clicking.Target(element: dummy, label: label, role: "AXRow", frame: .zero) }
        let rows = [row("Previous 7 Days"), row("H=40 cm Monday Sketch of a shelf Notes"), row("Shopping list Tuesday eggs milk Notes"),
                    row("Dhurandhar Playlist"), row("Dear Sir, 10/10/26 I am writing Notes")]
        #expect(Clicking.best(named: "h equal to 40 note", among: rows)?.label == rows[1].label)
        #expect(Clicking.best(named: "H equals 40 centimetre", among: rows)?.label == rows[1].label)
        #expect(Clicking.best(named: "shopping list", among: rows)?.label == rows[2].label)
        #expect(Clicking.best(named: "Duranda playlist", among: rows)?.label == rows[3].label)
        #expect(Clicking.best(named: "the weather report", among: rows) == nil)
        // "open <name>" asks for every word (T-019).
        #expect(Clicking.best(named: "shopping list", among: rows, strict: true)?.label == rows[2].label)
        #expect(Clicking.best(named: "Duranda playlist", among: rows, strict: true) == nil)
        // Said as two words, written as one (T-022).
        let joined = [row("bookclub"), row("Documents")]
        #expect(Clicking.best(named: "book club", among: joined, strict: true)?.label == "bookclub")
    }

    @Test func noteRowsHaveTheirIndexAsPosition() {
        let values = Samples.slotValues(catalog: MatcherTests.catalog)
        #expect(MatcherTests.matcher.match("Click on note one on the left.", values: values)?.slots == ["thing": "note", "index": "1", "area": "left"])
        #expect(MatcherTests.matcher.match("Go to the top left note.", values: values)?.slots == ["ordinal": "1", "area": "left", "thing": "note"])
    }
}

/// A column of similar items is a list even when the app doesn't call it one (WhatsApp's chats, T-020).
@Suite struct VisualListTests {
    @Test func chatsInAColumn() {
        // A toolbar row, then five chats of 72 points stacked, then a button off to the right.
        let frames = [CGRect(x: 10, y: 40, width: 30, height: 24), CGRect(x: 50, y: 40, width: 30, height: 24),
                      CGRect(x: 0, y: 100, width: 320, height: 72), CGRect(x: 0, y: 172, width: 320, height: 72),
                      CGRect(x: 0, y: 244, width: 320, height: 72), CGRect(x: 0, y: 316, width: 320, height: 72),
                      CGRect(x: 0, y: 388, width: 320, height: 72), CGRect(x: 600, y: 500, width: 80, height: 30)]
        let runs = Clicking.visualRuns(frames)
        #expect(runs.first == [2, 3, 4, 5, 6])
    }

    @Test func scatteredButtonsAreNoList() {
        let frames = [CGRect(x: 10, y: 40, width: 30, height: 24), CGRect(x: 300, y: 200, width: 90, height: 30),
                      CGRect(x: 50, y: 400, width: 200, height: 60)]
        #expect(Clicking.visualRuns(frames).isEmpty)
    }
}

/// The pill shows names without emoji: drawing a colour emoji crashed TellMac inside macOS (T-021).
@Suite @MainActor struct PillTextTests {
    @Test func emojiAreLeftOut() {
        #expect(NotchPanel.displayable("Clicked “Book Club 📚🎉”.") == "Clicked “Book Club”.")
        #expect(NotchPanel.displayable("Family 👨‍👩‍👧 chat") == "Family chat")
        #expect(NotchPanel.displayable("Volume 40%, tab #3") == "Volume 40%, tab #3")
        #expect(NotchPanel.displayable("Café déjà vu") == "Café déjà vu")
    }
}

/// Waiting between plan steps (D-021): knowing an app by its name or its bundle's name.
@Suite struct ReadinessTests {
    @Test func appByName() {
        let finder = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").first
        guard let finder else { return }  // Finder always runs on a Mac with a desktop
        #expect(Readiness.isApp(finder, named: "Finder"))
        #expect(Readiness.isApp(finder, named: "finder"))
        #expect(!Readiness.isApp(finder, named: "Safari"))
    }
}

/// Several steps in one sentence (D-021 part B). Values from Samples (apps Safari and Notes).
@Suite struct CompoundTests {
    let values = Samples.slotValues(catalog: MatcherTests.catalog)
    func plan(_ text: String) -> [String]? { MatcherTests.matcher.compoundPlan(text, values: values)?.map(\.command.id) }

    @Test func splitting() {
        #expect(Matcher.steps(of: "Open Safari, new tab, go to reddit.com") == ["open safari", "new tab", "go to reddit.com"])
        #expect(Matcher.steps(of: "Lock the screen after turning off bluetooth") == ["turn off bluetooth", "lock the screen"])
        #expect(Matcher.steps(of: "Uh, open Safari and, um, go to youtube.com") == ["open safari", "go to youtube.com"])
        #expect(Matcher.steps(of: "Go to the next desktop and then open Mission Control") == ["go to the next desktop", "open mission control"])
    }

    @Test func plans() {
        #expect(plan("Open Safari and put it on the left") == ["open-app", "left-half"])
        #expect(plan("Close this tab and open a new one") == ["close-tab", "new-tab"])
        #expect(plan("Open the first note and scroll down") == ["click-position", "scroll-down"])
        #expect(plan("Open Notes, put it on the right, then open Safari on the left") == ["open-app", "right-half", "open-app", "left-half"])
        #expect(MatcherTests.matcher.compoundPlan("Open Notes and quit it", values: values)?.last?.slots["app"] == "Notes")
    }

    @Test func sameCommandTwiceIsOne() {
        // "That's it, thank you" stayed in conversation mode in the user's live test (T-026).
        #expect(MatcherTests.matcher.compoundPlan("That's it, thank you.", values: values) == nil)
        #expect(!MatcherTests.matcher.splitsCleanly("That's it, thank you.", values: values))
        #expect(plan("Scroll down and then scroll down again") == ["scroll-down", "scroll-down"])
    }

    @Test func plansNeedTheirValues() {
        // "Open a new tab in Safari and search": the model planned a site search with no site or words (T-027).
        #expect(MatcherTests.matcher.missingSlots("search-site", [:]) == ["engine", "text"])
        #expect(MatcherTests.matcher.missingSlots("search-site", ["engine": "youtube", "text": "cats"]).isEmpty)
        #expect(MatcherTests.matcher.missingSlots("new-tab", [:]).isEmpty)
    }

    @Test func plansUseValuesThatWereSaid() {
        func unsaid(_ slots: [String: String], _ sentence: String, _ command: String? = nil) -> [String] {
            Matcher.unsaidSlots(slots, in: sentence, values: MatcherTests.values, command: command)
        }
        // Said in the command's own unit (T-031): keep-awake counts minutes, set-volume is a percentage.
        #expect(unsaid(["n": "60"], "keep my mac awake for an hour", "keep-awake").isEmpty)
        #expect(unsaid(["n": "30"], "keep the mac awake for half an hour", "keep-awake").isEmpty)
        #expect(unsaid(["n": "90"], "keep it awake for an hour and a half", "keep-awake").isEmpty)
        #expect(unsaid(["n": "90"], "keep it awake for one and a half hours", "keep-awake").isEmpty)
        #expect(unsaid(["n": "120"], "keep my mac awake for two hours", "keep-awake").isEmpty)
        #expect(unsaid(["n": "20"], "keep my mac awake for twenty minutes", "keep-awake").isEmpty)
        #expect(unsaid(["n": "100"], "set the volume to max", "set-volume").isEmpty)
        #expect(unsaid(["n": "0"], "turn the volume all the way down", "set-volume").isEmpty)
        #expect(unsaid(["n": "50"], "half volume please", "set-volume").isEmpty)
        // In the wrong unit, made up, or another command's unit.
        #expect(unsaid(["n": "2"], "keep my mac awake for two hours", "keep-awake") == ["n"])
        #expect(unsaid(["n": "1"], "keep it awake for one and a half hours", "keep-awake") == ["n"])
        #expect(unsaid(["n": "10"], "keep my mac awake for an hour", "keep-awake") == ["n"])
        #expect(unsaid(["n": "60"], "keep my mac awake for an hour") == ["n"])
        #expect(unsaid(["n": "100"], "set the volume to max", "keep-awake") == ["n"])
        // Made up by the model (T-029).
        #expect(unsaid(["site": "macbook.com"], "Open the website for OSXDaily.com") == ["site"])
        #expect(unsaid(["text": "yester"], "Show me what I was working on yesterday") == ["text"])
        #expect(unsaid(["app": "Notes"], "Open the Pictures folder") == ["app"])
        #expect(unsaid(["n": "70"], "seven hundred") == ["n"])
        // Said, though not word for word.
        #expect(unsaid(["site": "osxdaily.com"], "Open the website for OSXDaily.com").isEmpty)
        #expect(unsaid(["site": "washingtonpost.com"], "go to the washington post website").isEmpty)
        #expect(unsaid(["site": "news.ycombinator.com"], "open news dot ycombinator dot com").isEmpty)
        #expect(unsaid(["app": "Google Chrome"], "switch to chrome").isEmpty)
        #expect(unsaid(["app": "TextEdit"], "open text edit").isEmpty)
        #expect(unsaid(["app": "Visual Studio Code"], "open vs code").isEmpty)
        #expect(unsaid(["pane": "Wi-Fi"], "show me wifi settings").isEmpty)
        #expect(unsaid(["n": "70"], "set the volume to seventy").isEmpty)
        #expect(unsaid(["n": "75"], "volume seventy five percent").isEmpty)
        #expect(unsaid(["ordinal": "2"], "click the second result").isEmpty)
        #expect(unsaid(["device": "AirPods Pro"], "play sound through my airpods").isEmpty)
        #expect(unsaid(["engine": "youtube", "text": "how to cook rice"], "Search YouTube for how to cook rice").isEmpty)
    }

    @Test func notSplit() {
        #expect(!MatcherTests.matcher.splitsCleanly("Search for salt and pepper shakers", values: values))
        #expect(!MatcherTests.matcher.splitsCleanly("Type rock and roll", values: values))
        #expect(MatcherTests.matcher.splitsCleanly("Type hello world and press enter", values: values))
    }
}


/// Every example sentence on the README and the website gets a plan from the fast path, so the examples stay
/// true (T-046: "I want to see my downloads" was shown on both but turned down by the model).
@Suite struct ExampleSentenceTests {
    static let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// The quoted examples in the README's table of what you can say.
    static func readmeExamples() throws -> [String] {
        let readme = try String(contentsOf: root.appendingPathComponent("README.md"), encoding: .utf8)
        guard let start = readme.range(of: "| **Apps** |"), let end = readme.range(of: "\n\n", range: start.upperBound..<readme.endIndex) else { return [] }
        return readme[start.lowerBound..<end.lowerBound].matches(of: /"([^"]+)"/).map { String($0.1) }
    }

    /// The list items in the website's "say" cards.
    static func siteExamples() throws -> [String] {
        let site = try String(contentsOf: root.appendingPathComponent("site/index.html"), encoding: .utf8)
        return site.matches(of: /<article class="say">(.*?)<\/article>/).flatMap { card in
            String(card.1).matches(of: /<li>(.*?)<\/li>/).map { String($0.1) }
        }
    }

    @Test func examplesAreFound() throws {
        #expect(try Self.readmeExamples().count >= 40)
        #expect(try Self.siteExamples().count >= 30)
    }

    @Test func everyExampleHasAPlan() throws {
        let values = Samples.slotValues(catalog: MatcherTests.catalog, apps: ["Visual Studio Code", "Music"])
        for text in Set(try Self.readmeExamples() + Self.siteExamples()) {
            let single = MatcherTests.matcher.match(text, values: values)
            let steps = MatcherTests.matcher.compoundPlan(text, values: values)
            #expect(single != nil || (steps?.count ?? 0) > 1, "no plan for the example \"\(text)\"")
        }
    }
}

/// Which fields "type … in the search bar" looks at (T-049).
@Suite struct FieldChoiceTests {
    func words(_ spoken: String) -> Set<String> { Set(Matcher.normalize(Typing.splitFieldWords(spoken))) }

    @Test func browsersLookOnThePage() {
        // In a browser, "the search bar" is the page's (YouTube's), not the address bar, which also searches.
        #expect(Typing.pageFieldsOnly(bundle: "com.apple.Safari", spokenWords: words("the search bar")))
        #expect(Typing.pageFieldsOnly(bundle: "com.google.Chrome", spokenWords: words("search box")))
        #expect(Typing.pageFieldsOnly(bundle: "org.mozilla.firefox", spokenWords: words("the email field")))
    }

    @Test func theAddressBarWhenNamed() {
        #expect(!Typing.pageFieldsOnly(bundle: "com.apple.Safari", spokenWords: words("the address bar")))
        #expect(!Typing.pageFieldsOnly(bundle: "com.google.Chrome", spokenWords: words("the URL bar")))
    }

    @Test func otherAppsUseEveryField() {
        // Notes, Mail and apps built on Chrome's engine (VS Code) have no address bar to leave out.
        for bundle in ["com.apple.Notes", "com.apple.mail", "com.microsoft.VSCode", nil] {
            #expect(!Typing.pageFieldsOnly(bundle: bundle, spokenWords: words("the search bar")))
        }
    }
}
