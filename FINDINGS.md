# Findings

Facts gathered while building TellMac, each with its date, its source and how far to trust it:
- **Measured:** we ran it ourselves; the files to repeat it are linked.
- **Published:** someone else's numbers or statements, not checked by us.
- **Unverified:** a single or interested source.

The survey from before the project started is in [docs/research.md](docs/research.md).

## F-001 · Start-up time and memory by language (measured, 12 Dec 2026)
The same program in each language loads the Accessibility library and makes one call. 20 runs each, median, on an Apple M3 with 8 GB running macOS 27.2.1. Full data: [tests/language-benchmark/results/2026-12-12.txt](tests/language-benchmark/results/2026-12-12.txt).

| | Start-up, 3 runs (ms) | Peak memory (MB) |
|---|---|---|
| C | 24.2 / 26.6 / 27.3 | 7.0–7.1 |
| Rust | 24.2 / 34.1 / 25.7 | 7.1–7.2 |
| Go | 26.2 / 44.1 / 29.7 | 9.3–9.4 |
| Swift | 27.5 / 30.7 / 33.4 | 7.0–7.2 |
| Python (ctypes) | 38.8 / 43.4 / 44.1 | 14.6–14.7 |
| Node, doing nothing | 32.0 / 34.4 / 36.1 | 36.1 |
| Objective-C + AppKit | 77.7 / 81.2 / 84.6 | 28.2–28.4 |
| Swift + AppKit | 76.3 / 128.9 / 103.4 | 28.4–28.5 |
| Python + AppKit | 177.1 / 191.9 / 230.1 | 48.7–49.0 |

- C, Rust and Swift differ by less than the noise between runs. Memory repeats within 0.3 MB.
- AppKit, which any menu-bar app loads, costs about 50 ms and 21 MB in every language.
- **Not resolved:** Swift + AppKit started 20–45 ms slower than Objective-C + AppKit in runs 2 and 3, but not in run 1. The machine was busy (load average about 6), so this is unresolved. It happens once per launch, so it doesn't affect a resident app.

## F-002 · What similar tools are built with (published, 12 Dec 2026)
- **Raycast 1:** native Swift and AppKit. Extensions are React and TypeScript running in Node.
- **Raycast 2.0** (public beta 14 May 2026; out of beta by Aug 2026):
  - a Swift/AppKit shell on Mac and a C#/WPF shell on Windows;
  - a React interface in the system web view and a Node backend;
  - Rust "where performance or portability matter more than convenience": the file indexer, a data layer shared with iOS, and sync.
  - **Main reason for the change:** Windows support.
  - **Memory:** about 200–300 MB before, about 350–450 MB after; the Swift shell itself is about 40 MB.
  - Source: [Raycast technical deep dive](https://www.raycast.com/blog/a-technical-deep-dive-into-the-new-raycast).
- **Atticus:** GitHub counts about 2.4 MB of Python source and 0.86 MB of Swift (GitHub languages API, `repos/SaarthurR/atticus-mac/languages`).
- **Talon:** scripted in an embedded Python 3. Talon's own pages don't state the core's language; a third-party site says Rust (unverified).

## F-003 · The development Mac (measured, 12 Dec 2026)
- **Toolchains:**
  - Swift 6.4.2 through the Command Line Tools; full Xcode is not installed.
  - Rust 1.87.0, Go 1.23.4, Node 26.8.2.
  - Python 3.12.5 with PyObjC 10.3.2: Cocoa only, without `pyobjc-framework-ApplicationServices`.
- **Hardware and OS:** Mac15,3, Apple M3, 8 GB, macOS 27.2.1.
- **The app that needs permission:** Claude Code runs in VS Code's built-in terminal, so VS Code is the app that needs the Accessibility permission. `AXIsProcessTrusted()` returned `false` until the user switched it on later on 12 Dec.
- **Permissions VS Code has now (12 Dec 2026):** Accessibility ✅, Screen Recording ✅ (granted during F-009), Automation for System Events ❌ (error -1743).

## F-004 · Speech-to-text options (published, conflicting, 12 Dec 2026)
Word error rate (WER) is the share of words transcribed wrongly; lower is better.

| Test | Apple (SpeechAnalyzer) | Parakeet v2 | Whisper |
|---|---|---|---|
| [9to5Mac](https://9to5mac.com/2025/07/03/how-accurate-is-apples-new-transcription-ai-we-tested-it-against-whisper-and-parakeet/), Jul 2025, one recording, macOS 26 beta | ~10% WER, 9 s | ~12% WER, 2 s | Large V3 Turbo ~1.5% WER, 40 s |
| [Argmax](https://www.argmaxinc.com/blog/apple-and-argmax) (sells a competing SDK), earnings-call audio, M4 Mac mini | 14.0 WER, 70× real time | 11.8 WER, 359× real time | Small 12.8 WER |
| [Inscribe](https://www.gigazine.net/gsc_news/en/20260714-apple-speech-analyzer-benchmark/) (switched its own app to Apple), Jul 2026, LibriSpeech, M2 Pro | 2.12% clean / 4.56% noisy | not tested | Small 3.74% / 7.95% |

- **No test above uses short spoken commands**, which is TellMac's case.
- **Custom vocabulary in Apple's API:** `AnalysisContext.contextualStrings` lets you pass phrases the recognizer should expect, such as menu item names. According to an Apple forum answer and one blog, it works with `DictationTranscriber` but not with `SpeechTranscriber`. The blog's 100-phrase limit is unverified. Sources: [Apple docs](https://developer.apple.com/documentation/speech/dictationtranscriber.md), [forum thread](https://developer.apple.com/forums/thread/811083), [blog](https://blakecrosley.com/blog/speech-framework-vs-sfspeechrecognizer).
- **SpeakType:**
  - The [App Store version](https://apps.apple.com/us/app/speaktype/id6755644433) uses Whisper medium (about 1.5 GB).
  - The open-source karansinghgit/speaktype uses Whisper through WhisperKit, with Parakeet "coming soon".
- **Running Parakeet on a Mac:**
  - [FluidAudio](https://github.com/FluidInference/FluidAudio) is a Swift SDK that runs Parakeet TDT v3 (0.6B, batch) and Parakeet EOU (120M, streaming with end-of-speech detection) on the Neural Engine.
  - A third-party model card claims 17.7 ms mean latency for the streaming model (unverified).
  - Infina uses Parakeet TDT 0.6B v2 plus the EOU 120M model (docs/research.md §4).

## F-005 · Size of the menu catalog (measured, 12 Dec 2026)
Measured with `tellmac-menus` (D-004) on the M3 Mac in F-003. Run 3 times per app; counts were stable (Safari ±1). Data: [tests/menu-catalog/results/2026-12-12.txt](tests/menu-catalog/results/2026-12-12.txt) (summaries only); the test is TESTS.md T-003. Safari and Notes were opened in the background and had no window in front, so many items show as disabled.

| | Safari | Finder | Notes | VS Code |
|---|---|---|---|---|
| Menu items, total | 468 | 273 | 267 | 362 |
| … in the app's own menus | 406 | 211 | 205 | 300 |
| … in the Apple menu | 62 | 62 | 62 | 62 |
| With a keyboard shortcut | 116 | 124 | 99 | 120 |
| Disabled at that moment | 217 | 158 | 179 | 54 |
| Submenus (empty when read) | 35 (0) | 13 (0) | 26 (3) | 22 (0) |
| Deepest path | 4 | 3 | 4 | 4 |
| Accessibility calls | ~690 | 380 | 401 | 511 |
| Scan time, runs 1 / 2 / 3 (ms) | 948 / 569 / 268 | 128 / 113 / 61 | 152 / 86 / 39 | 307 / 65 / 47 |

**Not all items are commands.** Some are the user's own content:
- **Apple menu:** "Recent Items" accounts for 48 of its 62 items, which leaves 14 system commands (Sleep, Restart, Lock Screen and so on).
- **Safari:** about 85 bookmarks and 56 history entries.
- **Finder:** 11 recent folders.
- **VS Code:** about 21 recent files and folders.

**Rough count of fixed commands per app:**
- Safari ≈ 265, Finder ≈ 200, Notes ≈ 205, VS Code ≈ 280, plus the 14 system commands.
- These still include a few open-window titles (Window menus) and a few section headings (see F-006).
- Notes had 3 submenus that were empty when read (File > Share, an import submenu, View > Recent Notes). They fill in only when opened, so Notes' count is a little low.

**Sample (commands only):**
```
Safari > Settings…                          ⌘,
File > New Tab at End                       ⌥⌘T
Edit > Paste and Match Style                ⌥⇧⌘V
View > Reload Page From Origin              ⌥⌘R
Finder: File > Delete Immediately…          ⌥⌘⌫
Finder: View > Sort Groups By > Name        ⌃⌥⌘1
Notes: Format > Mark as Ticked              ⇧⌘U
Notes: Edit > Emoji & Symbols               🌐
Code: Selection > Move Line Up              ⌥↑
Code: View > Editor Layout > Flip Layout    ⌥⌘0
```

## F-006 · How menus look through the Accessibility API (measured, 12 Dec 2026)
- **Permission:** after Accessibility was switched on for VS Code, it applied straight away; no restart was needed.
- **Globe (fn) key:** modifier bit 16 means Globe/fn; Apple's header file lists only bits 1, 2, 4 and 8. Example: Finder's Window > Centre is modifiers 0x1C, which is 🌐⌃C.
- **Shortcuts given only as a key code:** some shortcuts have no key character, only a virtual key code. Example: Window > Move & Resize > Left is key code 123 (←) with 🌐⌃.
- **New symbols:** glyph 0x95 is 🌐 and 0x96 is 🎤 (Edit > Emoji & Symbols, Edit > Start Dictation…). Neither is in Apple's old menu header.
- **Effect of the three fixes above:** Finder went from 112 to 124 shortcuts. Before them:
  - 2 shortcuts printed as raw glyph codes;
  - Window > Centre printed as ⌃C instead of 🌐⌃C;
  - the Move & Resize items printed no shortcut.

  Found with the probes in [tests/menu-catalog/probes/](tests/menu-catalog/probes/) (TESTS.md T-004).
- **Option-key alternates** (for example Restart without the dialog, Empty Bin without confirming) appear as separate items, often with the same title. This causes most of the "duplicate paths" (Safari 16, Notes 7, Finder 6, VS Code 3).
- **Section headings** in menus (for example "Halves" and "Quarters" in Move & Resize) look exactly like disabled items: same role, no subrole, no flag. They can't be told apart reliably and are counted as items.
- **Stable action names:** Cocoa apps give menu items an `AXIdentifier` holding the action's internal name, for example `_zoomLeft:`. It stays the same in every language, so it could serve as a stable ID for catalog entries.
- **First scans are slow:** the first scan of an app takes 2–6 times longer than later ones (1.4 ms vs 0.1–0.4 ms per call). A catalog would be read once and cached.
- **Menus contain personal content.** The item lists include:
  - the user's full name (Apple > Log Out …);
  - Safari profile names;
  - bookmark and history titles;
  - the selected file's name (Finder: File > New Folder with "…");
  - recent files and folders.

  Raw lists are kept out of the repo. Any later step that sends the catalog to an online LLM must remove these or ask first.

## F-007 · What the menu catalog doesn't reach: system control (12 Dec 2026)
The user asked whether TellMac could handle "open Mission Control", "open Settings", "move left/right" (between desktops), "go to Desktop 2" and "move this window to Desktop 2". Menus cover only "open Settings" (Apple > System Settings…, present in every app). The rest are system actions with no menu item. The settings below were read from this Mac without changing anything (`defaults export com.apple.symbolichotkeys`, `com.apple.spaces`).

| Command | In menus? | How TellMac could do it | On this Mac |
|---|---|---|---|
| Open Mission Control | No | `open -a "Mission Control"`, or send its shortcut | `/System/Applications/Mission Control.app` exists |
| Open Settings, or one pane of it | Yes (Apple menu) | also `open -b com.apple.systempreferences`; `x-apple.systempreferences:` URLs for single panes | Pane URLs change between macOS versions (not checked) |
| Move left / right a desktop | No | send the "Move left/right a space" shortcut (default ⌃← / ⌃→) as a synthetic key press. There is no public API to switch desktops directly | Both shortcuts are switched on (hotkey IDs 79, 81) |
| Go to Desktop 2 | No | send "Switch to Desktop 2" (default ⌃2) | IDs 118–133 aren't in the prefs, so the system default applies; they may need switching on in Keyboard Shortcuts › Mission Control (not checked) |
| Move this window to Desktop 2 | No | no public API. Options: (a) hold the window's title bar with a synthetic mouse press and send ⌃2; (b) drag it in Mission Control; (c) private APIs, which yabai uses only with System Integrity Protection partly off | Hardest and most fragile |

- This Mac's main display has 5 spaces, of types 4, 4, 0, 4, 4 in order. Type 0 is a normal desktop; type 4 is believed to be a full-screen app. So there may be no "Desktop 2" right now.
- Synthetic key and mouse presses are believed to need the same Accessibility permission (not verified).
- **Conclusion:** menus give each app's own commands. Control of the system needs a separate, hand-made set of system actions run through shell commands, URLs, key presses and AppleScript. "Complete control" also needs a fallback that works the on-screen interface. There is no such list in the repo yet (BACKLOG: starter command list).

## F-008 · What other tools offer as commands (12 Dec 2026)
Full survey: [docs/command-survey.md](docs/command-survey.md). Sources read:
- **Voice Control:** its English command strings, read on this Mac.
- **Raycast:** the system-commands manual page; the names of the 139 scripts in Script Commands' `commands/system` (MIT); the names of all 3,809 extensions (MIT).
- **Talon community** (MIT): its window, tab, desktop, media, screenshot and website files.
- **Rectangle** (MIT): `WindowAction.swift`.
- **Atticus** (MIT): `fast()` and its guide.
- **Alfred:** its system-commands help page.

What it showed:
- **Voice Control has 700 command strings:** 383 system, 187 text, 57 accessibility, 42 VoiceOver, 13 dictation and others. About 160 system commands remain once gestures, overlays and pointer commands are dropped. It has no Mission Control, Wi-Fi, Bluetooth, brightness, Focus, sleep, restart, Trash or "Desktop N" commands, but it does have "Next space" and "Previous space".
- **No single tool covers everything** (see the table in the survey). Raycast and Alfred cover power, session and system toggles. Talon and Rectangle cover windows and desktops. Voice Control covers system screens and editing.
- **Talon switches desktops with key presses** (⌃N, ⌃←, ⌃→, ⌃↑ for Mission Control). It moves a window to another desktop by holding its title bar while pressing ⌃N, the approach noted in F-007.
- **Voice Control writes phrases** with `[optional]` words, `a|b` alternatives and `{slots}`. This is a compact format TellMac can reuse.
- **Safety practice:**
  - Atticus asks before anything that deletes, sends, buys or changes a file, and blocks `rm`, `sudo`, disk tools and shutdown.
  - Raycast and Alfred have optional warnings for Empty Trash and Quit All.
  - None needs a key press or click to confirm, which D-007 proposes.
- **This Mac has the built-in tools for most commands:** `pmset`, `screencapture`, `networksetup` (Wi-Fi device `en0`), `shortcuts`, `caffeinate`, `osascript`, `open` and `scutil`. Missing: `blueutil` and `SwitchAudioSource`, so Bluetooth on/off needs another route. Audio-device switching can use CoreAudio directly.
- **Shortcuts:** the user has 0 Shortcuts.
- **Settings panes:** `/System/Library/ExtensionKit/Extensions/` holds 179 extensions; the panes are a subset, still to be filtered.

## F-009 · Checking the "verify" methods on macOS 27 (measured, 12 Dec 2026)
The 13 starter-list rows marked "verify" were tried on this Mac with small probe programs. Every change was read back and then undone. Personal content (Recent Items, network names, device names) was seen but isn't recorded.

**Where things live on macOS 27:**
- **Menu-bar items on the right belong to `com.apple.MenuBarAgent`,** not ControlCenter. ControlCenter's own `AXExtrasMenuBar` returns "no value" (-25212). Each item is an `AXMenuBarItem` with a stable identifier: `com.apple.menuextra.controlcenter`, `…clock`, `…wifi`, `…battery` and `…keyboard-brightness`.
- **Control Center's switches have identifiers.** Once it's open, the controls are found by the stable part of their identifier:

  | Control | Identifier |
  |---|---|
  | Wi-Fi | `controlcenter-wifi` |
  | Bluetooth | `controlcenter-bluetooth` |
  | AirDrop | `controlcenter-airdrop` |
  | Focus | `controlcenter-focus-modes-compact-2` |
  | Brightness slider | `controlcenter-display-brightness-slider` |
  | Volume slider | `controlcenter-volume-slider` |
  | Screen Mirroring | `controlcenter-screen-mirroring` |

  Three controls have identifiers that end in an ID which may differ from Mac to Mac, so they are matched by the part before it: `…com.apple.windowmanager.stagemanager:<ID>`, `…com.apple.controls.display.dark-mode:<ID>` and the Capture Screen button.
- **Menu items have language-independent identifiers.** These are the same in every language, unlike titles ("Centre", "Bin" on this English-UK Mac). Seen in Finder:
  - Window menu: `_zoomFill:`, `_zoomCenter:`, `_zoomLeft:`, `_zoomRight:`, `_zoomTop:`, `_zoomBottom:`, the four `_zoomTopLeft:`-style quarters, `_zoomLeftAndRight:`, `_zoomUntile:` (Return to Previous Size) and `miniaturizeAll:`.
  - Edit menu: `startDictation:`, `orderFrontCharacterPalette:`.
  - Apple menu: `_lockScreenRequested:`, `_sleepRequested:`, `_restartRequested:`, `_restartNowRequested:`, `_shutDownRequested:`, `_shutDownNowRequested:`, `_logOutRequested:`, `_logOutNowRequested:` and `_forceQuitPanelRequested:`.
  - Many other items only have identifiers like `_NS:413`, which are generated and not stable, so those are matched by title.
- **Settings panes:** 52 of the 179 system extensions are Settings panes (extension point `com.apple.Settings.extension.ui`). Three have internal names: "PowerPreferences" is Battery, "HeadphoneSettingsExtension" is Headphones, and "FollowUps".

**Results by row:**

| Row | Method tried | Result |
|---|---|---|
| Control Center | press its menu-bar item | ✅ opens; pressing again closes |
| Bluetooth | Control Center switch | ✅ off → on in 540 ms → off again (see the note below) |
| Do Not Disturb | Control Center Focus switch | ✅ off → on in 224 ms → off. It switches the Focus shown there, normally Do Not Disturb |
| Dark mode | Control Center switch | ✅ dark → light. Pressing it closes Control Center, so the state is read from the `AppleInterfaceStyle` setting instead; restored to dark |
| Night Shift | private `CBBlueLightClient` (`setEnabled:`, `getBlueLightStatus:`) | ✅ off → on → off, read back each time |
| Brightness | brightness key events | ✅ built-in display 0.442 → 0.500 → 0.4375 (steps of 1/16, so not exactly back to the start). External displays not tried |
| Notification Center | press the clock | ⚠️ press succeeded, but no window appeared in `com.apple.notificationcenterui` through Accessibility. Needs a look at the screen |
| Apps view (Launchpad) | `open -a Apps` (`/System/Applications/Apps.app`) | ⚠️ opens without error; the view wasn't seen |
| Stage Manager | Control Center switch | ❌ press accepted but the value stayed 0 for 3 s. Writing `GloballyEnabled` with `defaults` showed no change either; restored to 0 |
| Show desktop | Mission Control's program with argument 1, or F11 | ⏳ not tried: it takes over the screen |
| Siri | `open -a Siri` (`Siri.app` exists) | ⏳ not tried: needs the user's OK |
| Menu bar auto-hide | System Events | ⏳ blocked: error -1743, no Automation permission for System Events |
| Clear notifications | — | ⏳ no method found yet |

**Other results:**
- **System Events is not allowed (-1743)** for the app TellMac runs from. This blocks menu-bar auto-hide. Dark mode, restart, shut down and log out now use other routes (Control Center, Apple-menu identifiers), so they don't need it.
- **The Wi-Fi name is hidden from command-line tools.** `networksetup -getairportnetwork` says "not associated", and `system_profiler` and `ipconfig getsummary` both show `<redacted>`, while the Mac is connected. Getting the name needs the Location permission, which needs TellMac to be an app. The IP address can still be read.
- **This Mac has 2 VPNs configured** (`scutil --nc list`). An earlier note said none.
- **Screenshots** failed ("could not create image from display") until the user gave VS Code the Screen Recording permission. They now work.
- **Swift Testing works with only the Command Line Tools,** but its macro plugin sits in `usr/lib/swift/host/plugins/testing`, which `swift test` doesn't search. Passing `-plugin-path` fixes it (`tests/run-unit-tests.sh`).

**Note on Bluetooth:** the Bluetooth switch was pressed during this check: off → on → off. It was off before, so no device was disconnected. The plan was to ask first, and that didn't happen.

## F-010 · Driving the screen on macOS 27: what works (measured, 12 Dec 2026)
From the on-screen part of T-005 ([results](tests/starter-commands/results/2026-12-12-onscreen.md)). Each point was checked by reading the result back or from a screenshot.

**Simulated key presses:**
- **App shortcuts work** when the key is sent with the modifiers marked as held: ⌘N, ⌘\`, ⌃⌘F, ⌘F, ⌘Z, ⌥⌘H, Safari's tab keys.
- **Some system shortcuts work too:** ⌘Space (Spotlight), ⇧⌘5 (screenshot tools), ⌥⌘D (Dock hiding), and 🌐N (Notification Center) when the 🌐 key itself is pressed down and up around the N.
- **Corrected 12 Dec 2026, evening: Mission Control's shortcuts do work when simulated like a real keyboard.** The earlier conclusion here, that ⌃← / ⌃→ / ⌃↓ are ignored, was wrong.
  - **What was missing:** a real arrow key always carries two hidden flags, the function-key flag (`maskSecondaryFn`) and the numeric-pad flag (`maskNumericPad`). macOS's desktop and Mission Control shortcuts only match with them, and only when Control is also pressed as its own key event.
  - **Source:** found by searching ([OpenLogi #1653](https://github.com/AprilNEA/OpenLogi/issues/1653) on macOS 27.0.1; [libvirtualhid #154](https://github.com/LizardByte/libvirtualhid/pull/154) and [legato #31](https://github.com/tvolk131/legato/pull/31) on macOS 26).
  - **Measured on this Mac (macOS 27.2.1):** with Control down, the arrow with Control + both flags, then Control up, all at `cghidEventTap` from a `hidSystemState` source:
    - ⌃← / ⌃→ switch desktops with the normal slide;
    - ⌃↑ opens Mission Control and ⌃↓ closes it.
  - **TellMac now adds these flags** to arrows, and the function-key flag to Home, End, Page Up/Down, Forward Delete and the F-keys.
  - **Earlier record, kept for the trail:** ⌃← and ⌃→ (desktops) and ⌃↓ (App Exposé) were posted without those flags and ignored; ⌥⌘⎋ (Force Quit) was also ignored. Force Quit still goes through the Apple menu.
- **Pressing a desktop in Mission Control's bar through Accessibility left a black, undrawn desktop,** and macOS then bounced back to the previously active app's desktop. A simulated click selected the desktop but left Mission Control open. TellMac no longer uses the bar for switching.
- **The order of desktops changes with use** on this Mac ("Automatically rearrange Spaces based on most recent use" is on). "Next/previous desktop" follows the order at that moment, so it can look wrong if you remember an older order.
  - Tried 4 ways of posting: no event source, the combined-session source, the private source, and the session tap instead of the HID tap. Also tried with the modifier keys pressed down and up separately. None switched desktops.
  - Since this fix, TellMac presses modifier keys as a keyboard does anyway.

**Routes that work instead:**
- **Desktops (first workaround, replaced; see the correction above):** Mission Control's desktop bar belongs to `com.apple.WindowManager` on macOS 27, not the Dock (path `mc.display > mc.spaces > mc.spaces.list`, one `AXButton` per Space).
  - Pressing a button switches to that Space in about 270 ms.
  - The buttons also offer `AXRemoveDesktop`, which TellMac never uses.
  - The order of Spaces and the current one come from the private but read-only `CGSCopyManagedDisplaySpaces` and `CGSGetActiveSpace`, and match the bar.
  - The Dock's own Accessibility tree now holds only the Dock list.
- **Show desktop and App Exposé:** `open -a "Mission Control" --args 1` and `--args 2`. Running Mission Control's program directly is stopped by macOS (signal 9).
- **Force Quit window:** the Apple menu item `_forceQuitPanelRequested:`.
- **Notification Center:** 🌐N. Pressing the clock in the menu bar (AXPress or AXShowMenu) shows nothing.

**Other behaviour:**
- **Bringing an app to the front can be refused.** Since macOS 14, a program that isn't active may not activate another app. `NSRunningApplication.activate()` from `tellmac` failed once, while Notification Center had focus. Asking Launch Services (`open`) always works, so TellMac falls back to it.
- **Accessibility can't tell which app is in front when it's VS Code** (error -25204). `NSWorkspace` answers correctly.
- **Accessibility lists only the windows on the current Space** (Finder, Safari). The window server's list (`CGWindowListCopyWindowInfo` with all windows) sees all of them.
- **Control Center:** a command that finds a switch already set closes Control Center. The next command must wait until it has fully closed, or it finds nothing.
- **Stage Manager:** Control Center's switch first opens Apple's one-time introduction (process `com.apple.windowmanager.StageManagerOnboarding`). It needs a person to choose once.
- **macOS's "Left & Right" tiling** pairs the front window with the one behind it, even when both belong to the same app. Side by side therefore places each app's window directly.
- **TextEdit's find bar** fills in the previous search after it appears, so typed text needs about 0.8 s, not 0.4 s.
- **The screenshot folder setting** (`com.apple.screencapture location`) can hold a literal `~/…` path, which has to be expanded.
- **Safari reopens the previous session on launch** on this Mac. A test must never assume tab 1 is its own.
- **System Settings quits** when its last window closes.
- **Sleep:** `pmset sleepnow` turns the display off at once, but the Mac only enters sleep about 5 s later. Waking it in between cancels the sleep, and the power log then shows no sleep entry.
- **The play key with nothing playing opens Music,** as the real key does.
- **Dictation is switched off on this Mac.** Pressing Start Dictation… brings up macOS's "enable Dictation?" question.
- **Turning Wi-Fi back on took 7 s** to get an address again.
- **Locking works through the Apple menu's Lock Screen** pressed in any app, with no shortcut and no permission beyond Accessibility. The locked state can be read from `CGSessionCopyCurrentDictionary` (`CGSSessionScreenIsLocked`).

## F-011 · Speech engines on TellMac's commands (measured, 12 Dec 2026)
Full results: [tests/speech/results/2026-12-12.md](tests/speech/results/2026-12-12.md). Tool: [bench/speech](bench/speech/). Test T-008.

**On the user's own voice (32 sentences)** most engines got every command right:

| Engine | Commands right | Median time | Memory |
|---|---|---|---|
| Apple SpeechTranscriber | 100% | 63 ms | 28 MB |
| Apple DictationTranscriber | 100% | 86 ms | 29 MB |
| Whisper small.en | 100% | 124 ms | 351 MB |
| Whisper large-v3 turbo | 100% | 443 ms | 272 MB |
| Apple Dictation + vocabulary | 100% | 1,478 ms | 29 MB |
| Parakeet v2 | 96.9% | 45 ms | 440 MB |
| Whisper base.en | 90.6% | 42 ms | 151 MB |
| Parakeet streaming | 62.5% | 331 ms | 452 MB |

**On macOS's synthetic voices (157 sentences each):**
- **The Indian English voice was hard for all engines:** Apple and Parakeet v2 got about 74% right, and Whisper about 40%.
- **The US voice was easier:** Apple with vocabulary 93.6%, Parakeet v2 93.0%, Apple 88–89%, Whisper 75–81%.

**What this suggests (one speaker, quiet room, 32 real sentences; not yet decided):**
- **Apple SpeechTranscriber** is as accurate as any engine on the real voice, fast, and the lightest by far. It needs no third-party code and no download beyond Apple's own model.
- **Parakeet v2** is the fastest and the most accurate on synthetic speech, but uses up to 440 MB.
- **Whisper** is accurate on the real voice but slower, and fails on the synthetic Indian voice.
- **The custom vocabulary** isn't worth 1.4 s per command at this point.
- **The streaming model** is the least accurate. It doesn't save time for sentences this short: 79 ms after the speech ends, against 43 ms for Parakeet v2 to process the whole sentence.

**Facts learned on the way:**
- **Apple's models are tracked per app.** Each program must `AssetInventory.reserve(locale:)` its language; another program's install shows as only "supported" until it does. `assetInstallationRequest` returns nil (nothing to download) when the files are already on the Mac. The model size isn't reported. At most 5 languages can be reserved per app.
- **DictationTranscriber works with Dictation switched off** in System Settings.
- **DictationTranscriber's `shortDictation` preset reports its only result with `isFinal == false`.** Code that keeps only final results gets empty text.
- **en_IN writes British spellings** ("Centre"). The phrase list already accepts both.
- **Without microphone access macOS records silence, not an error.** All 32 first recordings were zeros. A recorder must check `AVCaptureDevice.authorizationStatus` and the level of each take. VS Code's permission took effect without restarting it.
- **Swift's package manager**:
  - downloads every prebuilt binary a package declares, even one switched off with `traits: []` (FluidAudio's 94 MB text library);
  - asks for the github.com password in the login keychain before such downloads, and treats "Deny" as a fatal error;
  - `--disable-keychain` avoids both.
- **WhisperKit now lives at `argmaxinc/argmax-oss-swift`.** Its server dependencies (Vapor, OpenAPI) are optional and off by default.
- **FluidAudio's streaming model** returns nothing from `process()`; the whole transcript comes from `finish()`. It needs silence around speech to keep the first and last words.
- **First load of a Core ML model** (download plus compiling for the Neural Engine) took 1–5 minutes; later loads took 0.2–30 s. macOS sometimes recompiles: Parakeet v2 once took 24 s and 440 MB, otherwise 0.2 s and 92 MB.

## F-012 · Live listening: what the first spoken test showed (measured, 12 Dec 2026)
From T-009.
- **Audio from the microphone arrives in small chunks,** about 1,024 frames at 48 kHz, roughly 47 a second.
  - Creating an `AVAudioConverter` for each chunk made recognition take about 350 ms per command, and 1.4 s for the first one.
  - Joining the chunks and converting once brought it to about 97 ms; the first command after start-up took 146 ms.
  - A file of the same length took 59 ms, because it arrives as one buffer and is already at 16 kHz.
- **People don't say commands exactly as written.** Of 6 spoken tries, 3 failed on wording, not on recognition, which was right each time:
  - "Open text edit." (the app is "TextEdit", one word);
  - "Open new window." (an extra "open");
  - "Open YouTube in Safari, please." (politeness, and naming the browser).

  The matcher now allows for these, in narrow ways (T-009). Freer phrasing is a job for the planned LLM fallback.
- **The microphone hears the room.** Simulated presses picked up nearby speech ("Reflect the ironies of life."). Nothing matched, so nothing ran, but it shows why always-on listening needs a wake word (D-009).
- **A Carbon global hotkey (`RegisterEventHotKey`) also fires for simulated key presses,** which made automated smoke tests possible.
- **Second spoken test (10 of 16):**
  - The microphone needs 150–180 ms from start to its first audio, so starting it on key-down cut off first words.
  - Recognizing only after the key was released made long presses slow (up to 805 ms).
  - Keeping the microphone on with a half-second buffer, and recognizing while the key is held, gave 78–95 ms after letting go for 3-second presses (T-009).
- **Apple's recognizer offers alternatives** (`SpeechTranscriber` preset `transcriptionWithAlternatives`, `Result.alternatives`). TellMac tries them when the best guess doesn't match a command.
- **A recognition error can match a real command:** "open spotlight" was heard as "Open Spotify.", which is an app on this Mac. This doesn't come from TellMac's tolerance rules; it's a reason the LLM fallback or a confirmation display may be useful later.

## F-013 · Apple's on-device model for turning sentences into commands (measured, 12 Dec 2026)
Test T-010. Results: [tests/planner/results/2026-12-12-apple.txt](tests/planner/results/2026-12-12-apple.txt).

**The model:**
- About 3 billion parameters, trained for 2-bit weights ([Apple's 2025 tech report](https://arxiv.org/abs/2507.13575)).
- Built into macOS; available on this Mac; context of 8,192 tokens (`SystemLanguageModel.contextSize`, macOS 26.4+).

**How TellMac used it (`Sources/TellMacCore/Planner.swift`):**
- **The answer's structure is fixed at run time** (`DynamicGenerationSchema`), with command names limited to TellMac's (`anyOf`). The macros (`@Generable`) aren't usable, because the Command Line Tools lack their compiler plugin.
- **The model gets only the 20–28 commands most related to the sentence,** picked with Apple's on-device sentence embedding (`NLEmbedding`, 512 dimensions, 2.3 ms per sentence) plus shared word stems. Sending all 154 usable commands took 3,244 tokens, took 2.6–4.3 s per sentence, and once overflowed the context; with the short list, 830–880 tokens and about 1.2 s.
- **TellMac checks every step:** a real command, its own slot names, and values TellMac accepts.

**Results:**
- **On 32 sentences frozen before any run (`heldout.tsv`):** 22 right (69%); median 1.3 s with the model, 90th percentile 1.6 s.
  - **About 1 in 6 would have run something not asked for:** "quit the music app" → quit the app in front; "send a message to john" → open Documents.
  - **Two were dangerous** ("shut everything up" → shut down; "throw this file away" → empty the Bin) **and were stopped only by the confirm level (D-007).**
- **On the 29 development sentences (`cases.tsv`):** 21–23 right across attempts. The instructions were adjusted on this set, so it's optimistic. The user pointed out that fitting known cases doesn't solve intent mapping.

**Behaviour seen:**
- **Answers flip with small wording changes in the instructions:** two runs scored 23 of 29, but on different sentences.
- **It sometimes writes the right command id in the reply instead of the steps,** even when told not to.
- **Multi-step requests sometimes lose a step.** TellMac now splits at "and"/"then" when a part is a command by itself.

**Smaller alternative found:** Google's FunctionGemma, 270M parameters, is built for turning sentences into function calls on devices and meant to be fine-tuned on one's own functions. Google reports 58% → 85% on its mobile-actions test after fine-tuning ([Google](https://blog.google/technology/developers/functiongemma/), [model card](https://ai.google.dev/gemma/docs/functiongemma/model_card?hl=en)); these are Google's own figures. It runs on Macs through MLX or llama.cpp.

## F-014 · How training data for sentence-to-command models is made (published, 12 Dec 2026)
Research for D-012; published claims, not checked by us.
- **Generate the command first, then the sentence.** Pick the function and its values, then write requests that mean exactly that call. This keeps request and answer consistent ([ToolACE](https://arxiv.org/abs/2409.00920); [Linguistic and Argument Diversity…](https://arxiv.org/abs/2601.17829)).
- **Force and measure variety.**
  - The diversity study generates in rounds, scores candidates for variety (unique n-grams, embedding diversity), and steers away from rejected ones.
  - It reports about 4 points better accuracy out-of-distribution than ToolACE or APIGen data of equal size. It was tested with an 8B model, not a small one.
- **Check every example.** ToolACE's rule layer checks that the function exists, the required values are present, and their formats are right. Its model layer checks that the values come from the request.
- **"No call" examples are essential.** In ToolACE's ablation, removing them made the model's ability to recognise irrelevant requests fall from about 86% to about 7%.
- **Distractors:** show the right function among similar ones (retrieved by embedding), removing any that could also answer the request.
- **Small raw models struggle with structured calls;** fine-tuning fixed that in ToolACE's 0.5B and 1.8B tests. LoRA is the common method.
- **FunctionGemma** ([Google](https://blog.google/technology/developers/functiongemma/)):
  - Format: a `developer` turn starting "You are a model that can do function calling with the following functions"; declarations between `<start_function_declaration>` … `<end_function_declaration>`; calls as `<start_function_call>call:name{arg:<escape>value<escape>}<end_function_call>`.
  - Google's own fine-tuning demo uses 40 examples, 8 epochs, learning rate 5e-5, with Hugging Face TRL.
  - The official Hugging Face copy is gated (account and licence acceptance). The `mlx-community` MLX copies, converted with mlx-lm 0.28.4, are not gated. Both are under the Gemma licence.
- **Reusable datasets (both CC BY 4.0):**
  - **[MASSIVE](https://github.com/alexa/massive) (Amazon):** about 16,500 English voice-assistant requests by real people (en-US: 11,514 train, 2,033 dev, 2,974 test), in 60 intents across 18 scenarios. The download is 40 MB for all 52 languages.
  - **[google/mobile-actions](https://huggingface.co/datasets/google/mobile-actions):** 9,650 examples in FunctionGemma's format, covering phone actions (flashlight, Wi-Fi settings, email, calendar, contacts, maps). 26 MB.
- **Google Colab CLI** ([announcement](https://developers.googleblog.com/introducing-the-google-colab-cli/), June 2026): runs local scripts on Colab GPUs from the terminal (`colab new --gpu T4`, `colab exec -f …`, `colab download`). It's meant for use by agents too. The post doesn't describe sign-in, limits or costs.

## F-015 · FunctionGemma 270M trained on TellMac's commands (measured, 12 Dec 2026)
Test T-010, decision D-012. Results: [tests/planner/results/2026-12-12-functiongemma.txt](tests/planner/results/2026-12-12-functiongemma.txt). How it was trained: [training/](training/).

**Training on this Mac (M3, 8 GB):**
- 6,790 examples, 1,500 steps, LoRA on all 18 layers (1.9M of 268M parameters trained).
- About 260 tokens a second, so the run took roughly 10 minutes.
- Validation loss went from 10.8 to 0.02–0.06. The adapter is 7.3 MB. Colab wasn't needed.

**On the 32 frozen held-out sentences, through TellMac's pipeline** (fast matcher, splitting at and/then, then the model):

| | Apple's model (3B, general) | FunctionGemma 270M, trained |
|---|---|---|
| Right | 22 | 25 |
| Would run something not asked for | 7, two of them dangerous ("shut everything up" → shut down, "throw this file away" → empty the Bin) | 5, none dangerous ("what's my wifi called" → Wi-Fi on; "start a new document" → open a file) |
| No plan | 3 | 2 |
| Time per sentence | about 1.3 s | about 140 ms |
| Memory | about 0.75–1 GB in macOS's shared service (estimate) | about 820 MB for the whole Python scoring process; the model alone is about 540 MB in bf16 and 285 MB in 8-bit (not tested) |

- **On the 29 development sentences:** 24 right, 4 wrong actions.

**Confidence works as a warning:**
- **Measure:** the model's lowest probability for any token it wrote.
- **Held-out:** every wrong plan the model made was at 0.88 or below. 14 of its 20 right plans were at 1.0.
- **Development set:** one wrong plan was at 1.0 ("turn the volume all the way down" → volume down, a harmless near-miss).
- **So:** running only plans at about 0.95 or above, and asking otherwise, would have stopped every wrong model plan on the held-out set, at the cost of asking about 6 right ones.

**Remaining mistakes:**
- Close neighbours: Wi-Fi name vs Wi-Fi on; screenshot to clipboard vs screenshot tools; the Bluetooth pane vs Settings.
- Requests it never saw a pattern for: "save my work", "bring safari to the front".
- **"Open youtube and search for lofi"** is split by TellMac's own matcher into "open YouTube" then a Google search. That's a pipeline issue, not the model's.

**Caveat:**
- I wrote the training patterns in the same session in which the held-out sentences existed. Near-copies were filtered (Jaccard ≥ 0.75), but some phrasing may have leaked.
- **An unbiased number needs new sentences written after training,** ideally by the user, or the live test.
- **Second, independent test: 182 published requests** ([tests/planner/public.tsv](tests/planner/public.tsv), labelled before any model ran; results [here](tests/planner/results/2026-12-12-public.txt)).
  - **Sources:** Apple's Siri and Voice Control pages, MacRumors, OS X Daily, Fortune and the macOSWorld benchmark.
  - **Mix:** 39 need a TellMac command; 31 are fine either way; 112 are things TellMac can't do (calls, messages, smart home, music questions, Voice Control clicks).
  - **Requests TellMac can do:** FunctionGemma 37 of 39 with no wrong actions; Apple's model 31 of 39 with 6.
  - **Requests TellMac can't do:** both models often picked something anyway. FunctionGemma did that 36 times (for example "What album is this on?" → volume up; "Is Bluetooth on?" → Bluetooth on). Apple's model did it 30 times.
  - **Totals:** FunctionGemma 137 of 182, 43 wrong actions, 139 ms. Apple 134 of 182, 46 wrong actions, 1.3 s.
  - **The 95% rule (D-013)** would have shown and held 37 of FunctionGemma's 41 wrong model plans, and also held 8 of its 20 right ones. Apple's model gives no confidence, so all 46 of its wrong actions would have run.
  - **TellMac's own phrase matcher caused two wrong actions:** "Show numbers" (a Voice Control command) opened the Numbers app, and "Find me a good restaurant nearby" became find-in-page.
  - **Lesson:** the trained model knows the commands well but is too eager when nothing fits. It needs more varied "no command" training, especially questions about music and the Mac. Any retraining needs yet another fresh test set, because this one has now been seen.

## F-016 · A panel at the notch that never takes focus (measured, 12 Dec 2026)
From T-011.
- **What works:**
  - An `NSPanel` with `.nonactivatingPanel` and `.borderless`, whose `canBecomeKey` and `canBecomeMain` return false, at window level `.statusBar`;
  - with `collectionBehavior` `[.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]`.
  - It shows over full-screen apps and on every desktop, and never takes focus from the app in front.
- **Buttons in a panel that can't be focused** need `acceptsFirstMouse` to return true. Then a single real click works.
- **Waiting for an answer:** a loop over `NSApp.nextEvent(… until: 50 ms …)` and `sendEvent` delivers both clicks and Carbon hotkey events (⌥Return, ⌥Esc) while TellMac waits. Those keys are registered only while a question is open.
- **Hotkey handlers:** several Carbon hotkey handlers on the application target must each return `eventNotHandledErr` for hotkey ids that aren't theirs, or one handler swallows another's keys.
- **Accessibility:** a command-line process that never calls `NSApplication.finishLaunching()` doesn't answer Accessibility requests at all (error -25204, "cannot complete"). VoiceOver couldn't read the panel until it did.
- **Notch size:** the notch height is `NSScreen.safeAreaInsets.top`. Its width is the screen width minus `auxiliaryTopLeftArea` and `auxiliaryTopRightArea`.
- **Activating an app with no window** (Finder here) makes it the active app without switching desktops.

## F-017 · Always-on listening: what works (measured, 12 Dec 2026)
From T-012.
- **How Apple's recognizer writes the wake words** (macOS voices, en_IN model):

  | Said | Written as |
  |---|---|
  | Hey Mac | "Hey Mac", "Hey, Mac", "K Mac" |
  | TellMac | "Tell Mac", "Hotel Mac" |
  | Hey TellMac | "Hey, tell Mac", "They tell Mac" |

  Said on its own by the Indian-English voice, "Hey Mac" once came out as "The 2nd Ducky Mac".
  - TellMac accepts these forms only at the start of speech or after a pause (punctuation). "Tell me" is never accepted.
- **When recognizing continuously, final results come in fragments,** not sentences: "Hey Mac," then "open", then "downloads". Acting on them failed.
- **What works instead:**
  1. Spot the wake word in the recognizer's running "volatile" text (`reportingOptions: [.volatileResults, .fastResults]`).
  2. At the wake word, start a recording the same way a ⌥Space press does, beginning with the last 3 s of audio kept in memory, so the command isn't cut off.
  3. End the recording when the speech level stays below the room's level for 0.75 s (or after 9 s).
  4. Recognize the recording in one go, and keep the words after the last wake word.

  The continuous recognizer is stopped while recording and started fresh afterwards, so the same wake word can't trigger twice.
- **The speech level:** loud means more than 3.2 times the room's slowly-tracked background level, and at least 0.004 (about −48 dBFS).
- **Privacy:** speech without a wake word is never printed, logged or stored. Only the last 3 s of audio stay in memory, overwritten continuously.

## F-018 · The trained model inside TellMac, with mlx-swift (measured, 12 Dec 2026)
Decision D-013; test T-013.

**Building:**
- mlx-swift compiles Metal shaders. Swift's package manager tries to on every Mac, and the Command Line Tools have no Metal compiler ("unable to spawn process 'metal'"). mlx-swift's only no-Metal switch is for Linux.
- **Xcode 26.0.1 couldn't help on macOS 27.2:** its plugins failed to load against newer shared developer frameworks ("Symbol not found … DVTDownloads").
- **What made it work,** after updating Xcode to 27.2 (Swift 6.4.2, the macOS 27.2 SDK, a 10.35 GB App Store update):
  1. `sudo xcodebuild -license accept`;
  2. `sudo xcodebuild -runFirstLaunch` (installs the matching shared frameworks);
  3. `xcodebuild -downloadComponent MetalToolchain` (838.9 MB). The first try failed to fetch Apple's catalog; a retry worked.
- **TellMac now builds with** `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swift build`. A full release build of MLX takes about 2.5 minutes.
- **Packages:** mlx-swift-lm 3.32.3 (with mlx-swift 0.32.3) and swift-transformers 1.4.0. swift-transformers brings swift-huggingface, swift-jinja, swift-crypto, swift-collections and others.

**Running the model:**
- Merge the LoRA add-on into the model (`mlx_lm.fuse`), make an 8-bit copy (`mlx_lm.convert -q --q-bits 8`, 304 MB), and load the folder with `LLMModelFactory.shared.loadContainer(from:using:)`. Gemma 3 text models (`gemma3_text`) are supported.
- **Tokenizer:** swift-transformers' `AutoTokenizer.from(modelFolder:)`, wrapped in a 30-line bridge to MLXLMCommon's tokenizer protocol (instead of the library's Swift macros). Its chat template handles FunctionGemma's `developer` role.
- **Confidence:** a `LogitProcessor`, passed through `GenerationComponents(logitProcessorFactory:)`, records the highest token probability at each step. Decoding is greedy, so that is the chosen token's probability. Stop tokens: `<end_of_turn>`, `<start_function_response>`, `<eos>`.

**Results:**
- **Same answers as Python:**
  - held-out 25 of 32, 5 wrong actions;
  - public 136 of 182, 44 wrong actions;
  - the 95% rule lets through the same 1 and 4 wrong plans.
- **Speed:** a release build takes 58 ms median per sentence (90th percentile about 90 ms), against Python's 70 ms. A debug build is 180–250 ms, because MLX's C++ is compiled without optimization.
- **Memory:** peak resident memory over a scoring run was 370–610 MB. Loading took 0.5–2.4 s (3.8 s the first time after building).
- **In `tellmac listen --wake`** (a dry run, macOS's voice through the speakers), the done-state appeared this long after the speech ended:
  - "what's the battery percentage" → battery, 99% sure: 0.70 s;
  - "turn up the volume" → volume up, 99%: 0.92 s;
  - "start a new document" → open a file, only 59% sure, so it asked on the panel and was cancelled;
  - "what's the weather" → nothing: 0.81 s.
- **Bug found and fixed:** the room-background estimate could only go down. In a room louder than its starting guess, speech seemed never to end, and one command waited 6.1 s. It now uses the quietest fifth of the last 3 s.

## F-019 · Command model version 2: more "nothing fits" training (measured, 12 Dec 2026)
Decision D-015; test T-014; results: [tests/planner/results/2026-12-12-v1-v2.txt](tests/planner/results/2026-12-12-v1-v2.txt).

**Version 2's training data** (8,772 examples, against 6,790 for version 1):
- 3,840 "nothing fits" examples, against 1,778. MASSIVE requests come only from its train and dev parts.
- A new pattern file of things TellMac can't do (`training/templates/5-nothing-fits.tsv`): questions about the Mac, music questions, assistant tasks, smart home, general knowledge, clicking and scrolling, small talk.
- The new app nicknames.
- Anything close to any test set removed (82 examples).

Same training settings; about 15 minutes, with the GPU shared.

**New, unseen test sets:**
- `fresh.tsv`: 58 published requests from Apple's macOS 10.14, 10.15 and 12 Siri guides and iMore (2020), labelled before any model ran.
- MASSIVE's held-back test part: 2,655 requests, 2,601 of them "nothing fits" (`training/massive_test.py`).

| Set | Version 1: right / wrong actions | Version 2: right / wrong actions |
|---|---|---|
| Frozen 32 | 26 / 5 | 25 / 3 |
| Fresh 58 (unseen) | 47 / 11 | 50 / 8 |
| MASSIVE 2,655 (unseen) | 2,468 / 186 (7.0%) | 2,571 / 80 (3.0%) |
| Public 182 (its categories trained on since version 2) | 136 / 44 | 153 / 28 |
| Wrong plans run without asking (95% rule): frozen + fresh + MASSIVE | 1 + 1 + 17 | 1 + 0 + 10 |

- **Version 2 halves wrong actions on everyday requests TellMac can't do.** It is more careful: a few requests it used to get right now get no plan ("I'm done for the day, lock the screen", "open bluetooth in system settings"). TellMac switched to version 2.
- **Speed is unchanged:** about 60 ms per sentence.
- **4 of version 2's 8 wrong actions on the fresh set came from the fast matcher, not the model.** Its bare "find {text}" took "Find my AirPods" and "Find reservations for dinner" as find-on-the-page. "Find" now needs a clear on-page wording ("find X on this page", "search this page for X", "find the word X"). After that, version 2 got 53 of 58 on the fresh set, with 5 wrong actions, all of them asked about rather than run.
- **Comparison with Siri on the Mac** (from Apple's own example lists): Siri opens apps and settings pages, switches Wi-Fi, Bluetooth, Do Not Disturb and Night Shift, and changes brightness and volume. Apple doesn't document window arranging, desktops, any app's menu items, in-app shortcuts, plans with more than one step, or learning the user's phrasings; TellMac does these.

## F-020 · Typing what was said into fields (measured, 12 Dec 2026)
Decision D-016; test T-015.
- **Typing any character:** `CGEvent` keyboard events with `keyboardSetUnicodeString` type any text whatever the keyboard layout ("Hello, World! TellMac typing test." came out exactly).
- **Keeping the words as said:** the matcher works on lowercase words without punctuation, so the typed text is taken back from the recognized sentence by matching its words ("type hello world" → "Hello, World"). A final full stop is dropped, since the recognizer adds one to every sentence.
- **Finding a field by name:** walk the front window's Accessibility tree (at most 6,000 elements) for text fields, text areas, search fields and combo boxes, skipping secure (password) fields. Match the spoken kind of field (search, address, prompt…) against each field's title, description, placeholder, help and identifier.
  - Browsers' address bars are reached with ⌘L instead.
  - Chrome and Electron apps build their tree only after `AXManualAccessibility` is set on the app.
- **Typing with no text field focused is refused,** so letters can't trigger an app's single-key shortcuts.
- **TextEdit's find bar** only appears to Accessibility while it is open. TextEdit renames an unsaved document after its first line ("Untitled Text Edit Document").
- **A search field's old text is replaced** (⌘A first). Other fields are added to, so a draft in a chat box isn't lost.
- **Electron apps (the Claude app) and the keyboard focus:**
  - macOS's system-wide "focused element" (and "focused app") can come back empty while the app is in front. Asked directly, the app does report its focused element.
  - `Typing.focused()` now asks the front app when the system-wide answer is empty.
- **Electron apps build their Accessibility tree only after being asked** (`AXManualAccessibility`). So the first look can find almost nothing: 3 items in Claude's window, then 48 a moment later.
- **The Claude app** took more than 12 s from launch to show its prompt box (T-015).

## F-021 · Clicking inside windows through Accessibility (measured, 12 Dec 2026)
Decision D-018; test T-016.
- **An Accessibility press works on a window behind others,** without moving the pointer or bringing the app forward. On a test page in a background Safari window, these all happened:
  - a link (the second result) was followed;
  - a button (Subscribe) was pressed;
  - a checkbox was ticked.
- **Safari shows its web pages to Accessibility without being asked.** Links, buttons and checkboxes come with their text.
- **Chrome:**
  - It keeps invisible helper windows (subrole `AXUnknown`, nothing inside), and one of them can be the "focused window". TellMac now takes the frontmost standard window instead, for clicking, typing into fields and window commands alike (`AX.frontWindow`).
  - In full screen, Chrome's toolbar sits above the screen (y = −72) until the pointer reaches the top. Its buttons are rightly not offered.
  - Chrome's web page didn't appear to Accessibility while its full-screen window was on another desktop, even with `AXEnhancedUserInterface` on for a moment (then turned back off). Not yet checked with Chrome on screen.
- **Speed:** finding everything clickable in Activity Monitor took 770 ms when the walk went through every table row, and 132 ms using only the rows on view (`AXVisibleRows`). Finding one item by name takes 0.2–0.9 s; by position, 0.15–0.3 s.
- **Labels:**
  - window buttons have no title, only a kind ("close button");
  - Safari's tab buttons repeat their title as their description ("YouTube YouTube"), so repeats are dropped;
  - a link's text is inside it, in its children.

## F-022 · Drawing the pill off screen (12 Dec 2026)
Test T-017.
- **`cacheDisplay` leaves things out.** It draws a view's own drawing, but leaves out its layer's background colour and rounded corners, and paints white behind them. The pictures therefore draw the island's shape themselves and clip to it. The live pill uses the layer, so it animates smoothly.
- **Order matters for the stage.** The content is pinned to the top centre of the island, so the island has to be sized before the content is laid out. Otherwise the content is pushed up out of view (the first pictures came out empty).
- **Symbols in one colour:** filled symbols with a mark inside ("?" in a circle) lose the mark. They get a white mark on the colour instead.

## F-023 · Live words from the recognizer (12 Dec 2026)
Test T-017.
- **The recording's recognizer can report its running guess as you speak** (`.volatileResults`) without changing the final text. Two spoken test files gave the same final text, with live words on and off.
- **Partial words are rough at first** ("cl", "click", "click on the 2"). When part of a sentence is settled, the running text can briefly cover less than before ("open Safari and then YouTube" → "open"), until the next guess arrives. A shorter version of the same words is therefore ignored for half a second.
- **The wake word arrives a word at a time** ("Hey" before "Mac"). A caption that could be the start of a wake word is hidden.
- **Not measured yet:** whether live words add to the time from the end of speech to the text (it was 50–100 ms).

## F-024 · Lists with headings, and finding names on screen (12 Dec 2026)
Test T-018.
- **Notes' list of notes is one table** ("My Notes as List") with headings mixed in as ordinary rows:
  - a heading row holds 1 line of text and is 40 points tall;
  - a note row holds 4 lines (title, date, preview, folder) and is 68 points tall;
  - both kinds can be selected, so being selectable doesn't tell them apart; their shape does.
- **What a note row's label holds:** its title, date and the start of the note. A spoken name has to be compared word by word, with symbols and units written the way they're said ("H=40 cm" was said "H equal to 40").
- **The badges' numbers were cut short:** a text label sized exactly to its text clips the second digit. The badge now draws its own number.
- **A Notes window opened in the background** (`open -g`) can report a zero-size frame to Accessibility, so read-only checks against it aren't reliable. Use made-up labels in unit tests instead.

## F-025 · Apps built on Chrome's engine and Accessibility (13 Dec 2026)
Test T-020.
- **Spotify's window showed only 16–17 items to Accessibility** (groups and 3 buttons). TellMac found 3 numbers in the user's test, and no search field.
- **The two known switches, tried with Spotify opened in the background:**
  - `AXManualAccessibility` (Electron's) was refused as unsupported (AXError −25205);
  - `AXEnhancedUserInterface` (Chromium's, as VoiceOver sets it) answered "not implemented" (−25208), which Chromium apps often answer even when it takes effect.
  - Neither changed the count within 1.5 s.
  - A background window may not be filled in at all (compare F-024), so this is not yet a verdict for Spotify in front.
- **Built anyway, to be checked live:** a "look again" when a window shows almost nothing, and AXEnhancedUserInterface switched off during window moves.
- **WhatsApp's chat list isn't reported as a list or table,** so "the first chat" found no list. Its chats are clickable items in a column, which the new column test covers.

## F-026 · How polished Mac apps set up permissions (researched 13 Dec 2026)
From help centres, changelogs, screenshots and open-source code. Raycast's and Comet's screens are thinly documented. Basis for the setup proposal (DECISIONS D-019).
- **Wispr Flow** ([setup guide](https://docs.wisprflow.ai/articles/3152211871-setup-guide), [re-verify after updating](https://docs.wisprflow.ai/articles/5510622673-re-verify-wispr-flow-permissions-after-updating)):
  - sign-in, then questions, then permissions, a microphone test, the shortcut (fn), languages and a practice dictation;
  - one permissions page with an **Allow** button per row (the system prompt first, System Settings if it was refused);
  - Flow comes back to the front when a permission registers;
  - Continue only once everything is granted; a friendly message after a 10 s timeout;
  - it resumes where you left off; it checks that it runs from /Applications;
  - signed and notarised.
- **Superwhisper** ([quickstart](https://superwhisper.com/docs/get-started/quickstart)):
  - "Estimated time: less than 2 minutes" on the welcome screen;
  - permission rows give a reason with their scope ("Only used when dictation is active") and turn into "✓ Allowed";
  - a microphone test with a waveform, a shortcut (Right ⌘), then a practice message;
  - optional permissions only when that feature is first used ("Not now");
  - signed (Developer ID).
- **SpeakType** (open source, [onboarding code](https://github.com/karansinghgit/speaktype/blob/HEAD/desktop/src/screens/onboarding/OnboardingScreen.tsx)):
  - welcome with an animated preview of its pill, then permissions, a starter model with a progress bar, the hotkey and "start dictating";
  - permissions are re-checked every 0.5–1 s and when the app comes to the front;
  - a disabled Continue says why ("Download a model to continue");
  - signed and notarised.
- **Raycast:**
  - a welcome walkthrough, ⌥Space by default, and "Replace Spotlight" frees ⌘Space for you;
  - most permissions are asked when a feature is first used, with a Grant Permission card;
  - it already walks users through the macOS 27.3 permission ([2.14](https://www.raycast.com/changelog/macos/2-14.md)).
- **Warp** ([onboarding code](https://github.com/warpdotdev/warp/tree/HEAD/crates/onboarding/src)):
  - slides with Back/Next and progress dots;
  - an early "how do you want to work?" choice shapes the rest;
  - no permissions in setup; the microphone only when voice is first used.
- **Comet:** sign-in or a profile, and importing from another browser. No macOS privacy permissions are documented.
- **macOS changes that matter:**
  - **Menu bar (macOS 26):** a menu-bar app's icon stays hidden until allowed in System Settings → Menu Bar ([Raycast manual](https://manual.raycast.com/settings)).
  - **macOS 27.3** (release candidate ~8 Dec 2026):
    - app control moves to a new "System & App Protection Override" page, and Accessibility narrows to assistive technology;
    - Apple tells developers to adjust their setup ([Apple](https://developer.apple.com/news?id=oqng0zjk), [support 149699](https://support.apple.com/en-us/149699));
    - not yet confirmed: which page covers TellMac's key presses and reading of other apps, and whether the System Settings links still work.
  - **macOS 27 betas:** `AXIsProcessTrusted()` could say yes while Accessibility calls failed ([forum 836770](https://developer.apple.com/forums/thread/836770)), so a real test call is safer than the flag alone.
  - **No notification** for an Accessibility grant: apps poll ([forum 735204](https://developer.apple.com/forums/thread/735204)).
- **All the polished ones are signed with Developer ID and notarised.** That's what gives the simple "downloaded from the internet… Open" popup.

## F-027 · A colour emoji in the pill crashed TellMac (13 Dec 2026)
Test T-021.
- **What happened:** TellMac clicked a chat whose name ends in two emoji and showed "Clicked “…”" in the pill. While the pill's text was being drawn, the process died with a bus error.
- **The crash report:** the crash is `EXC_BAD_ACCESS (SIGBUS)`, `EXC_ARM_DA_ALIGN` at 0xbad4007, on the main thread, inside Apple's code:
  - AppKit drawing the text field;
  - CoreText `CopyEmojiImage`, which fetches the emoji's colour picture;
  - ImageIO `PNGReadPlugin::InitializePluginData`, where it crashed.
- **What it means:** the colour-emoji drawing in macOS itself failed. The pill lives in TellMac's process, so it took TellMac down. It happened once, on an 8 GB Mac with the command model loaded; the cause inside macOS isn't known.
- **Avoided:**
  - the pill leaves emoji out of all text it shows (`NotchPanel.displayable`); clicking still uses the full name;
  - the terminal, a different process, prints the full name.

## F-028 · Finder's column view, and scrolling through Accessibility (13 Dec 2026)
Test T-022.
- **Finder's column view** reports an `AXBrowser` holding scroll areas, each holding an `AXList` (one per column). The sidebar is an `AXOutline` described "sidebar", with rows and cells. Window buttons, the toolbar's segments and its search field are separate.
- **Finder isn't in /Applications** (it's in /System/Library/CoreServices), so a list of installed apps misses it. Running apps fill the gap.
- **Scrolling without moving the pointer:** Accessibility scroll areas may offer `AXScrollDownByPage` / `AXScrollUpByPage`, and their vertical scroll bar's value runs from 0 (top) to 1 (bottom). A scroll-wheel event goes to whatever window is under its location, so TellMac checks the window list first, to avoid scrolling another app.

## F-029 · Plans that open apps: bringing them forward, and knowing a page has loaded (13 Dec 2026)
Test T-024.
- **A command-line program can't bring another app forward.** `open -a Calculator` from TellMac in a terminal launched Calculator, but it stayed behind the app in front (VS Code) for 8+ s. This is macOS's cooperative activation: only the active app can hand over the front. `tellmac listen` does bring apps forward (the user's logs).
- **Knowing an app is ready:** it is in front (`kAXFocusedApplicationAttribute`) and has a front window.
- **Knowing a page has loaded:** WebKit and Chromium web areas report an `AXLoaded` value. Where it isn't readable (a Chrome page not yet shown to Accessibility, F-025), the window title staying the same for 0.8 s is used instead. Not yet checked live.
- **The command model's training data (version 2):** 8,772 examples (7,894 to train, 878 to check), 1,500 steps of 8 (about 1.5 passes over the data), LoRA on 18 layers, about 10 minutes on the M3.


## F-030 · OpenAI's Skydive: computer control inside ChatGPT (published, 15 Dec 2026)
Read on 15 Dec 2026 from OpenAI's announcement, [Meet Skydive](https://openai.com/index/meet-skydive/), dated 14 Dec 2026. These are OpenAI's own statements, not checked by us. The post doesn't say whether Skydive comes from Sky, the Mac app OpenAI bought in Oct 2025 ([docs/research.md §4](docs/research.md#4-existing-tools)).
- **What it is:** "a new interface for your computer that turns words into actions", by speaking or typing. It sees the screen and clicks, types and navigates "through your apps". It can also draw on the screen to teach a task.
- **Where:** in the ChatGPT desktop app for macOS, rolling out on 14 Dec 2026; Windows "soon". It starts from the ChatGPT sidebar, its Dock icon or a keyboard shortcut (not named). No wake word is mentioned.
- **Who can use it:**
  - ChatGPT Pro (Pro 100, 200 and 500) and Business Premium;
  - not Pro users in the EEA, the UK or Switzerland at launch.
  - It draws on the plan's usage limits: 5 to 25 hours a week depending on the tier, or 2.7 hours at the "Fastest" speed. No separate price is given.
- **Processing:** in OpenAI's cloud.
  - It streams "a live video feed of the entire desktop" and the microphone's audio to the model.
  - OpenAI says screen images, video and audio are "never stored or retained". A transcript, a text summary of the screen and a record of actions may be kept if its safety checks flag a concern.
  - Whether the data is used for training isn't stated.
- **Speed:** "over 10× faster" than ChatGPT's earlier computer use. On OSWorld 2.1 it took about 2 minutes per task, against 11 before, with similar accuracy. It "still has to wait for apps and websites to respond".
- **Safety:**
  - It asks for review and pauses a few seconds before some actions, "like sending a message or permanently deleting files". How the review is given isn't stated.
  - You take over by moving the mouse, and stop it with an on-screen button, Esc twice, or the same shortcut.
- **Compared with TellMac** (TellMac's figures from this file):
  - **Speed:** Skydive works at task speed, minutes per task. TellMac's known commands start about 0.1 s after letting go of ⌥Space (T-009).
  - **Processing:** Skydive streams the screen and audio to the cloud; TellMac runs on the Mac and makes no network requests of its own.
  - **Cost:** Skydive needs a Pro or Business Premium plan and uses up its hours; TellMac needs no account.
  - **Breadth:** Skydive aims at "any task" in any software, including long multi-step work and teaching. TellMac has a fixed set of commands plus a small model.

## F-031 · Training data for model version 3: sources, licences, and where to train (14–15 Dec 2026)
Decision D-021 part C. Researched from dataset cards, LICENSE files and papers.
- **Usable** (licence allows a public, possibly paid model, with credit):
  - **OmniACT:** MIT. 9.8k short desktop and web commands, 4.3k in macOS apps. Each has a PyAutoGUI script, which gives click, type, key and scroll labels.
  - **AndroidControl** (Google): Apache 2.0, stated in the dataset's README.
    - 15,283 episodes, about 75k human-written step commands ("Click on the search bar", "Enter … in the search bar").
    - Phone wording. About 50 GB of TFRecord files with screenshots, and no text-only file.
  - **MASSIVE** (Amazon): CC BY 4.0. 16.5k English voice-assistant requests: volume and brightness wording, questions (which can become web searches), and about 85% things TellMac can't do.
  - **OVOS intents-for-eval:** Apache 2.0. 2.8k English, on target ("dim the screen to 30", "mute the system").
  - **google/mobile-actions:** CC BY 4.0. 9.7k rows, 1.2k of them "open Wi-Fi settings"; FunctionGemma's own training format.
- **Not usable:**
  - **Android in the Wild:** the best fit ("Go to Reddit.com", "turn on wifi"), but no licence for the data.
    - Checked: its paper ([arXiv 2307.10088](https://arxiv.org/abs/2307.10088)) has no licence wording on any of its 20 pages; the arXiv CC BY 4.0 covers the paper, not the data.
    - The dataset README states none either.
  - **Research-only or unclear:** Mind2Web; Salesforce xLAM function-calling.
  - **Non-commercial:** Snips SLU, Fluent Speech Commands, macOSWorld, the SLURP audio.
- **The problem is skew, not size.** The real data is mostly click, type, scroll and open-app, with little on windows, desktops, screenshots or settings. So each command gets a cap, and the rare ones are filled from patterns and paraphrases.
- **Paraphrases from FreeInference** (OpenAI-style API at freeinference.org/v1; terms dated 7 Dec 2026):
  - **Models:** qwen4-35b-a3b and deepseek-v4-flash answered in about 2 s; DeepSeek's lines were more like speech. Its docs also list glm-5.3-flash, qwen3.6-35b and the bge-m3 embedding model.
  - **Limits:** a daily quota counted in dollars, resetting at 00:00 UTC; no stated number of requests at once (a 429 means wait); no batch service for free accounts; "high-volume, automated" use may be limited or blocked.
  - **Using outputs for training:** not mentioned in the terms.
  - **Privacy:** all prompts and responses are logged "for research", and anonymised data may be published, so nothing personal is ever sent.
  - **Two practical notes:** the August keys had expired; and Python's default user agent got 403 while curl worked.
- **Colab** (Google's official `colab` command, version 0.8.1, `uv tool install google-colab-cli`):
  - sign-in is through the browser, once, by the user;
  - the free account (0 compute units) got a **Tesla T4 (15 GB)**, with Python 3.13, PyTorch 2.14 + CUDA and 120 GB of disk, then was stopped;
  - the 120 GB of disk is room to unpack AndroidControl there and bring back only its text.

## F-032 · Version 3, first balanced model: better at commands, worse at "nothing fits" near misses (15 Dec 2026)
- **What:** the first balanced version-3 model (35,396 examples, D-021 part C) against version 2, with the same code, on every test set (`TELLMAC_MODEL=<folder> tellmac model-test`):

  | Set | v2 | v3 balanced, first run |
  |---|---|---|
  | held-out | 26 / 32 | 27 |
  | cases | 24 / 29 | 25 |
  | fresh | 54 / 58 | 46 |
  | public | 152 / 182 | 136 |
  | compound | 51 / 51 | 51 |
  | compound2 (blind) | 36 / 42 | 38 |
  | MASSIVE test | 2,570 / 2,655 | 2,570 |
- **Gained:** "turn Bluetooth on" (v2 turned it off), "turn down the brightness" (v2: volume), "show me privacy / network settings" (the right panes), "throw this file away", two compound2 sentences.
- **Lost:** Mac-like requests TellMac can't do now get a command: "how much storage / memory / RAM do I have" → battery, "show me files from last week" → open last download, "FaceTime mom" → open FaceTime, "close the garage" → quit app, "set the temperature to 72" → volume 72. And "save my work" → the VPN named "work", one of the made-up VPN names in the data.
- **Why:** version 2 repeated its 116 hand-written near misses three times, 4% of its data (7% against its command examples). In the first version-3 sets they were 0.3%, among "nothing fits" examples that were mostly weather and alarms from MASSIVE, which are easy to tell apart; with 150 examples per command, the model maps anything Mac-sounding to a command.
- **Also found:** the near-miss file still had a "clicking, scrolling and typing" category from before TellMac could click (D-018): "scroll down a bit" and "click the blue button" were in the data as "nothing fits". And two lines were questions network-info answers.
- **Fix:** 1,526 near misses written by open models on FreeInference in 9 categories (`training/v3/near_misses.py`), 4.1% of the balanced set; the outdated lines removed; any "nothing fits" sentence TellMac's matcher reads as a command dropped automatically; VPN names that aren't everyday words. The large run was stopped at 18% (it had the same data) and the balanced set retrained.

## F-033 · Version 3, second round: the retrained balanced model beats version 2 on TellMac's own tests but not on home-assistant requests; the large model is worse (15–16 Dec 2026)
- **What:** the balanced set retrained with the near misses (F-032), and the large set (55,569 examples, twice the near misses), against version 2, with the same code. In brackets: wrong plans sure enough (95%) to run without asking.

  | Set | v2 | v3 balanced, first run | v3 balanced, retrained | v3 large |
  |---|---|---|---|---|
  | held-out | 26 / 32 (0) | 27 (2) | **29** (0) | **29** (0) |
  | cases | 24 / 29 (0) | 25 (0) | **26** (1) | **26** (1) |
  | fresh | **54** / 58 (1) | 46 (2) | 51 (1) | 50 (1) |
  | public | 152 / 182 (3) | 136 (6) | **154** (0) | 138 (4) |
  | compound | **51** / 51 | **51** | **51** | 50 |
  | compound2 (blind) | 36 / 42 (3) | 38 (2) | **39** (1) | **39** (2) |
  | our six sets | 343 / 394 (7) | 323 (12) | **350** (3) | 332 (8) |
  | MASSIVE test | **2,570** / 2,655 (13) | 2,570 (13) | 2,496 (20) | 2,518 (**9**) |
- **Gained by the retrained balanced model:** "how big is my hard drive" and "how fast is my processor" no longer read the battery; "What processor does my Mac have?" and "Tell me about my Mac" get nothing; "lock my screen after turning on do not disturb", "turn bluetooth on and wifi off", "I'm going into a meeting so silence notifications"; no wrong plan on the public set would run without asking (version 2: 3).
- **Lost:** on MASSIVE, 106 sentences right for version 2 are wrong, and 33 the other way. 99 of the 106 are home-assistant requests that should get nothing ("give me more light", "I like this song please save"); only 7 are sure enough to run without asking, so the cost is mostly questions. About half of its 20 sure-enough mistakes on MASSIVE are right on a Mac ("turn up the brightness", "turn off my wifi", "show me latest notifications"), which MASSIVE marks "nothing".
- **The large model** says yes to more Mac-like requests it can't do: "show me files from yesterday", "photos from last week" → commands; "Is Bluetooth on?" → turn it on; "Open the Pictures folder" → Photos (0.99); "Delete" → move to the Bin (0.97); "Open Safari and book me a flight to Paris" → open a file called "book".
- **Why, most likely:** version 2's data was 44% "nothing fits" (3,840 of 8,772, 3,000 of them from MASSIVE); the version-3 sets were 25%. More near misses (the large set) didn't make up for it.
- **Also found:**
  - 47 of the 1,526 near misses written for round 2 name a TellMac action, a volume or playback control, or settings, and many are TellMac commands ("Play the next track", "skip this song, I hate it", "undo that last edit", "paste this without formatting", "show me the keyboard settings"): they were in the data as "nothing fits". The matcher guard (F-032) drops only sentences it reads as a command as a whole, and these had extra words.
  - A model can make up a value: "Open the website for OSXDaily.com" → macbook.com, "keep my Mac awake for an hour" → 10 minutes. `model-test` checks commands, not values, so both counted as right. Fixed in T-029.
  - The first retraining's Colab session disappeared halfway; the script that waited for it looked only for the finished log, so it waited 90 minutes for nothing. `colab_train.sh wait` now stops after three checks without an answer.
- **Decision (the user, 16 Dec):** version 2 stays the default; one more round.
- **Round 3 (`balanced3`):** 40% "nothing fits"; 1,034 more near misses in six sharper categories (room lights, opinions about music, files by date or content, "is X on?" questions, news, accessibility features); near misses that name a TellMac action, a volume or playback control, or settings are dropped by their words; a blind near-miss test (`tests/planner/nearmiss.tsv`, T-029) was written before the data: version 2 scores 42 / 53, the retrained balanced model 46, the large one 42.

## F-034 · Version 3, rounds 3 and 4: both turn down far more requests they can't do than version 2; round 4 (balanced4) also handles brightness and becomes TellMac's model (16 Dec 2026)
- **What:** balanced3 (40% "nothing fits" and round 3's near misses, F-033) against version 2 and the retrained balanced model, all three with the made-up-value check (T-029). In brackets: wrong plans sure enough (95%) to run without asking.

  | Set | v2 | v3 balanced, retrained | v3 balanced3 |
  |---|---|---|---|
  | held-out | 26 / 32 (0) | **28** (0) | 25 (0) |
  | cases | 24 / 29 (0) | **26** (1) | 21 (1) |
  | fresh | 54 / 58 (1) | 52 (1) | **55** (0) |
  | public | 152 / 182 (3) | 154 (0) | **165** (2) |
  | compound | **51** / 51 | **51** | **51** |
  | compound2 (blind) | 36 / 42 (3) | **39** (1) | **39** (1) |
  | our six sets | 343 / 394 (7) | 350 (3) | **356** (4) |
  | nearmiss (blind) | 42 / 53 (0) | 46 (0) | **50** (0) |
  | MASSIVE test | 2,572 / 2,655 (10) | 2,504 (20) | **2,622** (**3**) |
- **Says yes less often:** wrong plans of any confidence (most wait for a click): 16 on our six sets (version 2: 42), 1 on the near misses (11), 20 on MASSIVE (79). Sure enough to run without asking, all eight sets: 7 (version 2: 17). Now right ("nothing"): "Hey Siri, block off an hour" (was mute), MASSIVE's "let's play", "play next" and "make it brighter in here". Still wrong but now asked first: "Skip ahead three minutes" → go forward (0.88); "Close the tab, then reopen it" → close tab, redo (0.66). New: "go back to the previous desktop" → go back (0.99).
- **Lost:** no plan for 22 sentences of our six sets (version 2: 9). Nothing runs and the user says it again, but these are plain commands:
  - brightness, four times: "Increase my screen brightness", "My screen is too bright", "turn up the brightness a bit", "Increase my screen's brightness";
  - "save my work", "I want to see the desktop", "I need to see all my open windows", "play some music", "What can you do?", "turn the volume all the way down";
  - on MASSIVE: "i can't hear you", "do not talk".
- **Why the brightness ones:** the data has "nothing fits" lines that are plain screen-brightness commands on a Mac: "decrease brightness", "reduce the brightness", "this is too bright", "a little brighter thanks", "um increase brightness by twenty percent now". MASSIVE files them as smart-light requests, and 40% "nothing fits" brought in more of them. A few near misses were volume commands ("Turn it up, I love this part", "Can you make it louder?"). The other losses have no contradicting line: the closest to "save my work" are "save this song" and "save my contacts".
- **Decision (the user, 16 Dec):** version 2 stays the default until round 4 is scored.
- **Round 4 (`balanced4`):** as balanced3, but "nothing fits" lines that read as screen-brightness or sound commands ("brightness", "dim", "darker", "volume", "louder", "mute", "turn it up"…) are dropped unless they name lights, a room, another device, a colour or media (`build_data_v3.py`). Only 17 of 18,199 "nothing fits" candidates go, so the change is small; room-light near misses such as "please increase the brightness in this room" stay on purpose. 43,941 examples (balanced3: 44,076); 0 test sentences, 0 personal data. The rest of the set differs a little too (862 generated sentences clashed with the matcher, against 852), so not every change in the scores comes from the filter. Trained on Colab in 43 minutes.
- **Round 4 result,** same code and check:

  | Set | v2 | balanced3 | balanced4 |
  |---|---|---|---|
  | held-out | **26** / 32 (0) | 25 (0) | 25 (0) |
  | cases | **24** / 29 (0) | 21 (1) | 21 (0) |
  | fresh | 54 / 58 (1) | 55 (0) | **58** (0) |
  | public | 152 / 182 (3) | **165** (2) | 157 (1) |
  | compound | **51** / 51 | **51** | **51** |
  | compound2 (blind) | 36 / 42 (3) | **39** (1) | **39** (1) |
  | our six sets | 343 / 394 (7) | **356** (4) | 351 (**2**) |
  | nearmiss (blind) | 42 / 53 (0) | **50** (0) | 49 (0) |
  | MASSIVE test | 2,572 / 2,655 (10) | **2,622** (**3**) | 2,598 (8) |
  - Fixed by the filter: the four brightness sentences, and MASSIVE's "turn up the brightness" (which MASSIVE marks "nothing").
  - Also gained: "play some music", "put chrome on the left and safari on the right", "Show me network settings".
  - Lost: three battery questions ("What's the battery percentage?", "how much charge do I have left", "How much battery do I have left?") get nothing. It takes more requests it can't do for commands: 23 on our seven sets, against balanced3's 14 and version 2's 38. Among them: "Lock the front door" → lock screen (1.00); "Take a selfie" → screenshot tools (0.94).
  - Its worst wrong plans are held back by their safety level: delete immediately is keyboard-and-mouse only (5 low-confidence plans on MASSIVE), and quit all apps always asks ("shut everything up", 0.90).
- **Noise:** 17 fewer lines moved about 20 test sentences, among them battery questions the filter doesn't touch. Between two trainings on nearly the same data, a few sentences either way mean little. What holds across rounds 3 and 4: version 3 turns down far more requests it can't do than version 2, and when it fails it mostly does nothing, where version 2 did the wrong thing ("Turn Bluetooth on" → Bluetooth off; "Turn down the brightness" → volume down).
- **Decision (the user, 16 Dec):** balanced4 is TellMac's model (`CommandModel.defaultFolder`; version 2 on a Mac that has only that one). The everyday brightness and battery wordings go in the fast matcher, so they no longer depend on the model (T-030).
- **Round 5: not now** (Claude's recommendation, when the user asked). With this much noise, a round aimed at a few sentences would likely fix them and break others at random. First the fast matcher for common wordings, and real use to show what balanced4 misses. A later round would train two or three copies with different random seeds and average their weights, which cuts this kind of noise.

## F-035 · One build, three models, nine test sets: balanced3 turns down the most and becomes TellMac's model (17 Dec 2026)
- **What:** version 2, balanced3 and balanced4 scored with the same build: the fast matcher with the everyday wordings (T-030, T-031), the unit check and scorer (T-032), and OVOS's test file as a ninth set (T-033). In brackets: wrong plans sure enough (95%) to run without asking.

  | Set | v2 | balanced3 | balanced4 |
  |---|---|---|---|
  | held-out | 26 / 32 (0) | 26 (0) | 26 (0) |
  | cases | **25** / 29 (0) | 21 (1) | 23 (0) |
  | fresh | 54 / 58 (1) | 57 (0) | **58** (0) |
  | public | 153 / 182 (3) | **166** (2) | 158 (1) |
  | compound | **51** / 51 | **51** | **51** |
  | compound2 (blind) | 38 / 42 (1) | **40** (0) | **40** (0) |
  | our six sets | 347 / 394 (5) | **361** (3) | 356 (**1**) |
  | nearmiss (blind) | 42 / 53 (0) | **50** (0) | **50** (0) |
  | MASSIVE test | 2,572 / 2,655 (10) | **2,621** (**3**) | 2,598 (7) |
  | OVOS test | 1,201 / 1,385 (22) | **1,245** (**5**) | 1,201 (9) |
  | wrong plans, any confidence, all sets | 274 | **95** | 199 |
- **Why balanced3 now:** with the everyday brightness and battery wordings in the fast matcher, the misses that made balanced4 the choice (F-034) mostly go to the matcher. Balanced3 is ahead on the two large sets never trained on (MASSIVE and OVOS, 4,040 requests), and makes half as many wrong plans as balanced4 and a third as many as version 2. Balanced4 is ahead on cases (23 against 21) and fresh (58 against 57), and has the fewest wrong plans sure enough to run on our six sets (1 against 3).
- **Balanced3 against balanced4:**
  - right only for balanced3: "Lock the front door" (balanced4: lock screen, 1.00, without asking), "Take a selfie", "Delete", "Read my messages", "Create a note", "Look up nutrition", "shut everything up" → mute;
  - right only for balanced4: "play some music", "put chrome on the left and safari on the right", "Show me network settings" (balanced3: no plan); on OVOS balanced3 says nothing to more real commands (133 of 248 against 141), shutting down most of all (T-033).
- **Decision (17 Dec):** the user asked which would be better; on Claude's recommendation balanced3 is TellMac's model (`CommandModel.defaultFolder`, one line to change back). "turn up the brightness a bit" and "Increase my screen's brightness" now go to the fast matcher too (T-034).
- **As TellMac's model, with those two wordings:** our six sets **363** / 394 (3), nearmiss 50, MASSIVE 2,621 (3), OVOS 1,245 (5).

## F-036 · Sharing TellMac.app without Apple's $99 a year (17 Dec 2026)
- **The question** (the user): "no way to get around the 99$?"
- **No free way to a download that opens without a warning.** Apple's Developer ID and notarization need the Apple Developer Program. Its fee waiver is only for nonprofits, schools and government bodies, not individuals.
- **The free routes, and their limits:**
  - **A self-signed .dmg.** It works on this Mac, and Accessibility and Microphone permissions survive updates as long as the signing identity stays the same. Since macOS 15, people who download it can no longer Control-click → Open ([Apple](https://developer.apple.com/news/?id=saqachfa)). They have to try to open it once, then click "Open Anyway" in System Settings → Privacy & Security, once per app.
  - **Building from source** (`swift build`): no warning, since an app built on the Mac isn't quarantined. It suits only developers.
  - **Homebrew isn't a way round it any more.** Homebrew 5 deprecated casks that fail Gatekeeper's checks (not signed and notarized) and the `--no-quarantine` flag, and planned to disable such casks in September 2026 ([Workbrew](https://workbrew.com/blog/what-homebrew-5-0-0-means-for-your-mac-fleet), [Homebrew 6.0.0](https://brew.sh/2026/06/11/homebrew-6.0.0/)). The final state wasn't checked.
- **Claude's recommendation:** start with the self-signed .dmg and pay only when sharing beyond friends. Only the last signing step changes; the app is the same.

## F-037 · Balanced3 or balanced4, after the live test: level on real requests, balanced3 makes half the wrong plans (17 Dec 2026)
- **The question** (the user, after T-035): "is model 4 better or 3 then", and "what do u recommend? or do we train better?"
- **The live test's sentences, before T-036:** the 23 sentences that went to the model, planned again with each model:
  - real requests: balanced4 **8** of 12 right (6 sure enough to run), balanced3 4;
  - wrong guesses: 2 each, all asked first (balanced4: "make it a bit quieter please" → window smaller; both: "Better shows me battery wow" → battery);
  - the user's 10 sentences to someone else: both turned all of them down.
  - Claude first recommended switching back to balanced4 on this.
- **After T-036,** 10 of those 12 requests go to the fast matcher. The other two: "Get me to GitHub, please" (both right; balanced4 sure enough to run, balanced3 asks) and "Turn the brightness down, <a misheard word>" (neither gives a plan that would be offered).
- **All nine sets, with the T-036 build** (wrong plans sure enough to run in brackets):

  | Set | balanced3 | balanced4 |
  |---|---|---|
  | held-out (32) | **28** (0) | 27 (0) |
  | cases (29) | 22 (1) | **24** (0) |
  | fresh (58) | 57 (0) | **58** (0) |
  | public (182) | **167** (2) | 158 (1) |
  | compound (51) | 51 | 51 |
  | compound2 (42) | 40 (0) | 40 (0) |
  | our six sets (394) | **365** (3) | 358 (**1**) |
  | nearmiss (53) | 50 (0) | 50 (0) |
  | MASSIVE test (2,655) | **2,621** (**3**) | 2,598 (7) |
  | OVOS test (1,385) | **1,245** (**5**) | 1,201 (9) |

- **Split by what was asked** (all nine sets):
  - **566 real requests:** balanced3 **417** right, balanced4 **419**. Balanced3 gives no plan more often (111 against 80); balanced4 plans the wrong command more often (67 against 38). Of the 365 left to the model, 218 against 220;
  - **3,921 requests TellMac can't do:** balanced3 makes **57** wrong plans, balanced4 **133**. Counting the fast matcher's few, which are the same for both, 19 against 26 are sure enough to run.
- **Recommendation (Claude, revised):** keep balanced3. With the everyday wordings in the fast matcher, the two are level on real requests, and balanced3 makes less than half the wrong plans on everything else. Balanced4's lead in the live test came from wordings the fast matcher now takes.
- **Training again:** not on the same data. Two trainings on nearly the same data differ by about 20 test sentences (F-034). A better round needs the requests that reach the model in real use and fail; then two or three random seeds, averaged.

## F-038 · Balanced3 turns down everyday indirect wordings, the README's own example among them (19 Dec 2026)
- **Found by** the marketing session while trying sentences for the demo video: "I want to see my downloads", an example on both the README and the website, got "No plan." from `tellmac model`. So did "I can barely hear this", "it's way too bright in here", "how much juice do I have left" and "I need to look at the desktop".
- **That example was never checked.** T-036 left "i'd like to see my downloads" to the model; nobody confirmed the model took it.
- **26 everyday wordings** (`tests/planner/everyday.tsv`, written for this), through the full path (learned sentences, fast matcher, model):

  | Model | Right | Wrong plan | No plan |
  |---|---|---|---|
  | balanced3 (TellMac's) | 12 | 1 | 13 |
  | balanced4 | 11 | 3 | 12 |
  | large | 16 | 5 | 5 |
  | version 2 | **20** | 1 | 5 |

- **Why:** balanced3 is the model that turns down the most (F-035, F-037), which is why it makes the fewest wrong plans: 95 across all sets, against version 2's 274. The version-3 data has many "nothing fits" lines from MASSIVE, where sentences like "it's too bright in here" are smart-light requests (`training/v3/build_data_v3.py`); the model learned that sound and brightness complaints are often not for the Mac. Its "no" is very sure: 0.98–1.00.
- **Fixed in the fast matcher, not the model** (the user, 19 Dec 2026: "Matcher + true examples"; D-028, T-046):
  - "I want to", "I wanna", "I'd like to", "I would like to", "I need to", "let me", "can I" and "could I" are dropped at the start, like "please" and "can you": "I want to see my downloads" is "see my downloads";
  - phrases for the rest: "I can't / can barely hear this", "it's (way) too bright / dim / dark (in here)", "way too loud / quiet", "how much juice …", "(see / look at) the desktop", "where are the files I downloaded", "switch to dark / light mode".
  - everyday: 12 → **21** of 26. The five left are for the model or a later training: "I can't see the screen, it's too dim", "my eyes hurt, it's so bright", "it's late, make everything dark", "I want to browse the web", "I need to write an email".
  - nothing lost elsewhere: our six sets 365 → **367** / 394 (held-out 29, cases 23 with "it's way too bright"), nearmiss 50, MASSIVE 2,621 and OVOS 1,245 unchanged, with the same 3 and 5 wrong plans sure enough to run. On OVOS the fast matcher's only wrong plans are the two known since T-036.
- **The examples stay true:** a unit test reads every example sentence on the README and the website and fails if one gets no plan from the fast path. All 41 do.
- **Also:** `tellmac model` printed "No plan." next to "confidence 1.00 (would run)". With no plan, the confidence is that nothing fits; it now says so.
- **Next, if the model is trained again** (on Colab, as before): more indirect requests for the Mac's own sound, brightness and folders, so the model takes them as well as the matcher's exact wordings.
