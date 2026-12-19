# Starter command list (12 December 2026)

**Status: approved by the user on 12 Dec 2026, and built (Part 2).** The commands TellMac should know before it learns anything, so it's useful straight away (DECISIONS.md D-006). Drawn from the survey in [command-survey.md](command-survey.md).

**The list as built** is [`Sources/TellMacCore/Resources/commands.json`](../Sources/TellMacCore/Resources/commands.json): 157 commands, each with its phrases, how it runs, its safety level, how far it has been tested, and its sources. `tellmac list` prints it. The tables below are the approved design; **[Changes while building](#changes-while-building)** at the end lists where the build differs from them.

It has three layers:
1. **Found automatically on each Mac:** apps, Settings panes, your Shortcuts, the front app's menus (Part 1), and a short list of websites.
2. **Hand-written system commands:** the tables below, 106 rows (about 150 commands, since rows such as "Halves" hold 4) in 14 groups.
   - 7 rows need confirmation and 2 are hands-only.
   - 13 rows had a method marked **verify**; the results are in FINDINGS.md F-009 and in the tables below.
3. **Later:** anything the LLM fallback learns.

## Safety levels (D-007)

Every command has one of three levels:

| Level | What happens |
|---|---|
| **run** | Runs straight away. Reversible or harmless. |
| **confirm** | TellMac shows what it's about to do, in plain words (D-028), and runs it only after a **key press or click** (Return or click to run, Esc or 10 s of silence to cancel). Voice can never confirm (D-007). |
| **hands-only** | Never run by voice. TellMac opens the place where you do it yourself and says so. |

Rules for commands found automatically, such as menu items:
- **A title ending in "…" runs.** By Mac convention the app then shows its own dialog, which needs your keyboard or mouse (for example "Empty Bin…").
- **A title starting with a destructive word and no "…" needs confirmation.** The words: Delete, Erase, Empty, Remove, Discard, Clear, Reset, Revert, Force Quit, Quit All, Log Out, Restart, Shut Down, Send, Pay, Buy, Purchase, Uninstall, Format, Replace All. This catches the Option-key versions that skip the app's dialog, such as "Empty Bin" (F-006).
- **"Delete Immediately", "Erase…" and anything that needs an admin password are hands-only.**
- **Unknown items run only if they're on the front app's own menus**, because pressing a menu item is what you'd do with the mouse anyway.

## Key to the tables

- **Say:** example phrasings. `[ ]` marks optional words, `|` separates alternatives, and `{ }` is a slot, as in Voice Control's own list. Real phrase lists will be longer.
- **How:**
  - `key` = a key press sent for you;
  - `menu` = press a menu item;
  - `ax` = move or resize a window through Accessibility;
  - `sh` = shell command;
  - `osa` = AppleScript;
  - `url` = open a link;
  - ✅ = the method was checked on this Mac (FINDINGS.md F-009); ❌ = it was tried and didn't work.
- **Seen in:**
  - VC = Voice Control
  - Ra = Raycast built-in
  - RS = Raycast Script Commands
  - RE = Raycast extensions
  - Ta = Talon
  - Re = Rectangle
  - At = Atticus
  - Al = Alfred
  - In = Infina
  - mac = macOS menus

## 1. Apps
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Open an app | open\|launch {app}, pull\|bring up {app} (T-036) | `sh open -a` | run | VC Ta At Ra Al In |
| Switch to an app | switch to\|show\|focus {app} | activate app | run | VC Ta At |
| Quit an app | quit\|close\|exit {app} | quit Apple event; the app asks to save | run | VC At Al |
| Quit this app | quit [this] app | quit Apple event | run | VC |
| Hide an app / this app | hide {app}\|hide [this] app | hide | run | VC Al |
| Hide all other apps | hide [all] other apps | `key ⌥⌘H` | run | Ra |
| Show all hidden apps | show all apps\|unhide all | unhide each | run | Ra |
| Next / previous app | next\|previous app | activate next running app | run | VC |
| Show this app's windows | show app windows | `key ⌃↓` | run | VC |
| Restart an app | restart {app}\|restart this app | quit, then open | run | Ra |
| Force-quit an app | force quit {app} | kill the process; unsaved work is lost | **confirm** | Al |
| Quit all apps | quit all [apps] [except this one] | quit each | **confirm** | Ra Al RS |
| Force Quit window | open force quit | `key ⌥⌘⎋` | run | mac |

## 2. Windows (the front window)
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Close window | close [this] window | `key ⌘W`; the app asks to save | run | VC Ta |
| Minimize window / all of this app's windows | minimize [this] window\|minimize all | `key ⌘M` / `key ⌥⌘M` | run | VC RS |
| New window | new window | `key ⌘N` | run | VC Ta |
| Next / previous window | next\|previous window | `key ⌘\`` / `key ⇧⌘\`` | run | VC Ta |
| Full screen on / off | [enter\|exit] full screen | `menu Window > Enter/Exit Full Screen` | run | VC At |
| Fill the screen | maximize\|fill [the] screen, make this window take up the whole screen (T-036) | `menu Window > Fill` (🌐⌃F) | run | VC Re Ta At |
| Center | center [the] window | `menu Window > Centre` (🌐⌃C) | run | Re Ta At |
| Halves (4) | left\|right\|top\|bottom half | `menu Move & Resize` (🌐⌃←→↑↓) | run | Re Ta At |
| Quarters (4) | top left\|top right\|bottom left\|bottom right | `menu Move & Resize` | run | Re Ta |
| Thirds (5) | left\|middle\|right third, left\|right two thirds | `ax` set frame (no macOS menu item) | run | Re Ta |
| Bigger / smaller | make [it] bigger\|smaller | `ax` | run | Re |
| Back to previous size | restore [the] window\|previous size | `menu Move & Resize > Return to Previous Size` | run | Re |
| Move to another display | move [it] to [the] next\|other display\|to {display} | `menu Window > Move to …` or `ax` | run | Re Ta At |
| Two apps side by side | put {app} and {app} side by side | `menu Move & Resize > Left & Right` | run | mac |
| Move window to a desktop | move [this] window to desktop {n}\|left\|right | hold the title bar, then `key ⌃{n}` (Talon's method; fragile) | run | Ta |

## 3. Desktops and overview
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Mission Control | [open\|show] mission control | `sh open -a "Mission Control"` | run | Ta RE |
| Next / previous desktop | next\|previous desktop\|space, move right\|left | `key ⌃→` / `key ⌃←` | run | VC Ta |
| Go to desktop N | [go to] desktop {n} | `key ⌃{n}`; the shortcut may need switching on (F-007) | run | Ta |
| Show / hide the desktop | show\|hide [the] desktop | Mission Control opened with argument 1 ✅ | run | VC Ra RE |
| Apps view (Launchpad) | show [all] apps\|launchpad | `open -a Apps` ✅ | run | mac |
| Stage Manager on / off | stage manager on\|off | Control Center switch: opens Apple's one-time introduction first (F-010) | run | Ra |

## 4. System screens
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Spotlight | open spotlight | `key ⌘Space` | run | VC |
| Spotlight search | search spotlight for {text} | `key ⌘Space`, then type | run | VC |
| Control Center | open\|close control center | `ax` press its menu-bar item ✅ | run | VC |
| Notification Center | open\|close notification center | `key 🌐N` ✅ (pressing the clock does nothing, F-010) | run | VC |
| Clear notifications | clear\|dismiss notifications | no method found yet (later) | run | Ra RS |
| Siri | open siri | `open -a Siri` (not tried yet) | run | VC |
| Dock auto-hide | show\|hide [the] dock | `key ⌥⌘D` | run | VC RS |
| Menu bar auto-hide | show\|hide [the] menu bar | `osa` System Events (needs the Automation permission, F-009) | run | VC RE |
| Emoji picker | emoji\|emoji and symbols | `menu Edit > Emoji & Symbols` | run | mac |
| Dictation | start dictation | `menu Edit > Start Dictation…` | run | mac |
| Screen saver | start [the] screen saver | `sh open -a ScreenSaverEngine` | run | Ra Al RS |

## 5. Sound and media
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Volume up / down | [turn] [the] volume up\|down, louder\|quieter, turn up\|down\|increase\|lower the volume, make it louder\|quieter, it's too quiet\|loud (T-031); … a bit\|a little\|a little bit, a little louder (T-036) | `osa set volume output volume` ±10 | run | VC Ta Ra |
| Set volume | [set\|turn] volume [to] {n} [percent]; max, all the way up\|down, half (T-036) | `osa` | run | Ta Ra |
| Mute / unmute | mute\|unmute [the sound], turn off the sound (T-031), mute the system (T-036) | `osa` | run | VC Ta Ra |
| Play / pause | play\|pause\|resume\|unpause [music] | media key event | run | Ta Ra At |
| Next / previous track | next\|previous track\|song, skip | media key event | run | Ta Ra |
| Sound output | switch sound\|audio to {device} | CoreAudio from Swift (no extra tool) | run | RS RE |
| Microphone mute | mute\|unmute [the] mic[rophone] | input volume to 0 / back | run | RS |

## 6. Display
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Brightness up / down | brighter\|dimmer, brightness up\|down, turn up\|down the brightness, increase\|lower the screen brightness, dim the screen, the screen is too dark\|bright, … brightness a bit (T-030, T-034); turn the brightness up\|down a little [bit], a little brighter\|dimmer (T-036) | brightness key event ✅ built-in display (external not tried) | run | RS RE |
| Dark mode | dark mode [on\|off]\|light mode\|toggle dark mode | Control Center switch ✅ (no System Events permission needed) | run | VC Ra RS In |
| Night Shift | night shift on\|off | private `CBBlueLightClient` ✅ | run | RS RE |
| Turn off the displays | turn off [the] screen\|sleep displays | `sh pmset displaysleepnow` | run | Ra Al |

## 7. Wi-Fi, Bluetooth and network
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Wi-Fi on / off | wi-fi on\|off | `sh networksetup -setairportpower en0 on\|off` | run | RS |
| Network info | which wi-fi am i on, what's my ip [address] | `sh networksetup`, `ipconfig` (answer only) | run | RS |
| Bluetooth on / off | bluetooth on\|off | Control Center switch ✅ (no extra tool) | run | Ra RE |
| VPN | connect\|disconnect [the] vpn [{name}] | `sh scutil --nc start\|stop` | run | RS RE |
| AirDrop | open airdrop | `key ⇧⌘R` in Finder | run | RE |

## 8. Focus and notifications
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Do Not Disturb | do not disturb on\|off | Control Center Focus switch ✅ | run | RS RE |
| Focus modes | {focus} [mode] on\|off | needs Control Center's Focus panel (later) | run | RE |

## 9. Power and session
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Lock screen | lock [the] screen\|lock [my] mac | `menu Apple > Lock Screen` | run | VC Ra Al |
| Sleep | [go to] sleep\|sleep [the] mac | `sh pmset sleepnow` | run | Ra Al |
| Keep awake | keep [the\|my] mac awake [for {n} minutes\|an hour\|two hours\|half an hour] (T-036)\|stop keeping awake | `sh caffeinate -di [-t]` / stop it | run | RS RE |
| Battery | battery [level\|percentage], how much battery\|charge [is left\|do I have left], what's my battery [at] (T-030) | `sh pmset -g batt` (answer only) | run | RS RE |
| Restart | restart [the] mac, reboot (T-036) | System Events restart | **confirm** | Ra Al RS |
| Shut down | shut down [the] mac, shutdown, power off the mac (T-036) | System Events shut down | **confirm** | Ra Al RS |
| Log out | log out | System Events log out | **confirm** | Ra Al |
| Low Power Mode | low power mode on\|off | needs an admin password, so open Battery settings instead | **hands-only** | RS |

## 10. Screenshots
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Whole screen | take a screenshot | `sh screencapture` to Desktop | run | VC Ta RS |
| Whole screen to clipboard | screenshot to clipboard | `sh screencapture -c` | run | Ta RS |
| Selection | screenshot [a] selection\|area | `sh screencapture -i` (you drag) | run | Ta RS |
| Window | screenshot [this] window | `sh screencapture -w` (you click) | run | Ta |
| Screenshot tools / record | screenshot options\|record [the] screen | `key ⇧⌘5` | run | Ta |
| Copy last screenshot | copy [the] last screenshot | find the newest screenshot, copy it | run | RS |

## 11. Files and Finder
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Open a folder | open downloads\|documents\|desktop\|home\|applications\|icloud drive; show me\|go to my downloads\|documents (T-036) | `sh open ~/…` | run | At Ta RS |
| New Finder window | new finder window | Finder | run | RE |
| Open last download | open [the] last download | newest file in ~/Downloads | run | RS |
| Open Trash | open [the] trash\|bin | Finder | run | Ra |
| Empty Trash | empty [the] trash\|bin | Finder | **confirm** | Ra Al RS |
| Move to Trash | delete\|trash [the] selected files\|this | `key ⌘⌫` in Finder | **confirm** | mac RS |
| Delete immediately | delete permanently\|immediately | — | **hands-only** | mac |
| Hidden files | show\|hide hidden files | `key ⇧⌘.` in Finder | run | Ra RS |
| Eject disks | eject all [disks] | Finder / `diskutil eject`; macOS refuses busy disks | run | Ra Al RS |

## 12. Editing (any app)
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Copy / cut / paste | copy\|cut\|paste [that] | `key ⌘C` / `⌘X` / `⌘V` | run | VC |
| Paste as plain text | paste [as] plain text | `key ⌥⇧⌘V` | run | mac |
| Undo / redo | undo\|redo [that] | `key ⌘Z` / `⇧⌘Z` | run | VC |
| Select all | select all | `key ⌘A` | run | VC |
| Find | find {text} | `key ⌘F`, then type | run | VC |
| Save | save [this] [document], save my work\|changes, save it (T-031) | `key ⌘S` | run | VC |
| Print | print [this] | `key ⌘P` (opens the dialog) | run | mac |
| Clear clipboard | clear [the] clipboard | empty the pasteboard | run | RS RE |
| Press a key (added, D-018) | press\|hit\|click [the] escape\|tab\|space\|up arrow…\|page down\|home\|end [key] | `key`, harmless keys only | run | VC |

## 13. Web and tabs
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Open a website | open {site} (gmail, youtube, github…) | `url`, from a short built-in list | run | Ta At In |
| Web search | search [the web] for {text} | `url` with the default search engine | run | VC Ta |
| Search a site | search youtube\|maps\|wikipedia\|github for {text} | `url` | run | Ta |
| New / close / reopen tab | new tab\|close tab\|reopen [closed] tab | `key ⌘T` / `⌘W` / `⇧⌘T` | run | Ta In |
| Next / previous tab | next\|previous tab | `key ⌃⇥` / `⌃⇧⇥` | run | Ta |
| Go to tab N / last tab | [go to] tab {n}\|last tab | `key ⌘1`–`⌘9` | run | Ta |
| Reload | reload\|refresh [the page] | `key ⌘R` | run | mac |
| Back / forward | go back\|forward | `key ⌘[` / `⌘]` | run | VC |

## 13b. Clicking inside windows (D-018, added 12 Dec 2026)
| Command | Say | How | Safety | Seen in |
|---|---|---|---|---|
| Click by name | click [on] [the] {label}\|press the {label} button\|open the {label} link | `ax` press; a real click if it can't be pressed | run; risky names ask first (D-007) | VC |
| Click by position | open\|click\|select\|move to the {first\|second\|top\|last…} [left\|right] {thing} [on the left\|right\|in the sidebar]; {thing} [number] {n} ("note one") | `ax`: the nth row of a list, or the nth link on a web page | run; risky names ask first | mac |
| Show / hide numbers | show [me] [the] numbers\|number badges\|what can i click; hide [the] numbers | badges over everything clickable | run | VC |
| Click a number | click {n}\|number {n} (or just the number while they show) | `ax` press | run; risky names ask first | VC |

## 14. TellMac itself
| Command | Say | Safety | Seen in |
|---|---|---|---|
| Help | what can i say\|show commands, what can you do, list all commands (T-031); a short line on the pill, every command as a plain example in the terminal (D-022) | run | VC Ta |
| Are you there? | are you there\|active\|working, can you hear me, is this working, hello → "Yes, I'm listening." (D-022) | run | |
| Stop / start listening | stop\|start listening | run | VC |
| Repeat | repeat that\|do that again | run | VC |
| Cancel | cancel\|never mind | run | |

## Found automatically (layer 1)
| Source | Commands it adds | How found |
|---|---|---|
| Installed apps | open / switch to / quit / hide {app} | /Applications, /System/Applications, ~/Applications |
| Settings panes | open {pane} settings | system extensions (179 ExtensionKit items on this Mac; the panes are a subset, to filter) |
| Your Shortcuts | run {shortcut} | `shortcuts list` (0 on this Mac now) |
| Front app's menus | every menu item | `tellmac-menus` (Part 1): about 200–300 per app |
| Websites | open {site} | a short hand-written list |

## Not in the starter list (on purpose)
- **Questions** ("what's the weather"). That's the LLM fallback's job.
- **Sending messages or email.** Always confirm, and only once contacts are handled (backlog).
- **Text dictation.** A separate feature.
- **Mouse-grid clicking** ("click Sign in"). That's the on-screen fallback, later.

## Changes while building
Where `commands.json` differs from the approved tables above, and why:
- **Restart, shut down and log out** press the Apple menu's items by identifier (`_restartNowRequested:`, `_shutDownNowRequested:`, `_logOutNowRequested:`) instead of System Events. System Events isn't allowed on this Mac (F-009), and the menu route needs no extra permission. These are the versions without macOS's own dialog: TellMac's key-press confirmation replaces it, and apps still ask about unsaved work. Not yet run.
- **Lock screen** presses the Apple menu's Lock Screen by identifier, so it works in any language.
- **Fill, centre, halves, quarters, restore, emoji and dictation** use menu identifiers (`_zoomFill:`, `startDictation:` and others) rather than titles, which differ by language ("Centre" here).
- **Dark mode and Bluetooth** use Control Center's switches (see the tables).
- **Quit all** is two commands: "quit all apps" and "quit all except this one". Both need confirmation and leave Finder alone.
- **"Show all apps"** now opens the Apps view. Showing hidden apps is "unhide all" or "show hidden apps".
- **Opening a folder** is one command per folder (Downloads, Documents, Desktop, home, Applications, iCloud Drive), so each phrase is exact.
- **Open the last download** shows files that can run code (apps, installers, scripts, disk images) in Finder instead of opening them.
- **Network info** gives the IP address. The Wi-Fi name is hidden from command-line tools on this macOS, so that part waits until TellMac is an app (F-009).
- **Changed after the on-screen tests (F-010),** because macOS ignores some simulated shortcuts:
  - **Next, previous and go-to desktop** use ⌃→ and ⌃←, pressed the way a real keyboard does (with the hidden function-key and numeric-pad flags; F-010, corrected). "Desktop N" presses them as many times as needed, so the ⌃1–⌃9 shortcuts needn't be switched on.
    - An earlier version pressed the desktop in Mission Control's bar; that left a black, undrawn desktop (T-009).
    - The user also asked for ⌃↑ / ⌃↓ for Mission Control: "Mission Control" now presses ⌃↑, and "close Mission Control" presses ⌃↓, only when it's open.
  - **show desktop and app windows** open Mission Control with argument 1 or 2, instead of 🌐H and ⌃↓;
  - **the Force Quit window** uses the Apple menu item instead of ⌥⌘⎋;
  - **Notification Center** uses 🌐N instead of pressing the clock;
  - **side by side** places each app's window on its half directly, instead of macOS's "Left & Right", which can pair two windows of the same app.
- **Added after the spoken tests (D-010):**
  - **close Mission Control** ("close/exit/leave Mission Control");
  - **open a file by name** ("open the file <name>", "open <name> in Downloads", "find my <name> in Documents"). It searches Desktop, Documents, Downloads and iCloud Drive two levels deep, asks for more of the name if two files fit equally, and shows files that can run code in Finder instead of opening them.
  - Broader phrasing for the Apps view ("show me my applications").
  - The list now has 160 commands.
- **Changed on 12 Dec 2026 (D-015):**
  - **Apps** can be named by nickname ("VS Code", "Zoom", "Settings") and with words around the name ("the Chrome window"). Switching to an app also accepts "go to / take me to / bring … to the front".
  - **Battery** answers in one line on the panel: "Battery 100%, charged, on the power adapter."
  - **Find on the page** needs an on-page wording ("find X on this page", "search this page for X", "find the word X"). Bare "find X" took "Find my AirPods" as find-on-page.
  - **Two new listening commands:** "keep listening" turns conversation mode on; "that's all" or "thanks" turns it off ("that's it, thank you so much" too, T-036).
  - **In "X and then Y",** a short Y borrows the start of X ("open Safari and then YouTube").
- **Typing (D-016, 12 Dec 2026):**
  - new commands: type text, type text into a named field, press Return ("press enter", "send it"), ask an AI assistant;
  - two listening commands for typing mode ("start typing" / "stop typing");
  - tab phrasings "move/go/switch to the left/right tab";
  - "again" at the end of a command is ignored.
- **"Go to the (main) desktop" (15 Dec 2026, T-026):** Desktop 1.
- **Several steps in one sentence (15 Dec 2026, D-021 part B):**
  - commas and "after that" / "also" split steps;
  - "X after doing Y" runs Y first;
  - "it / there / a new one" refer back;
  - "open Safari on the left" is two steps.
  - New phrasings: "make it full screen", "maximize it", "turn it up", "open desktop" (the Desktop folder).
- **Added after the seventh test (13 Dec 2026, T-023):**
  - "enter", "return", "send" and "submit" on their own press Return;
  - "type … and enter";
  - "move to <app>";
  - a web address on its own opens it;
  - sites and searches open in the browser in front;
  - a misheard address one letter off a known site goes to that site.
- **Added after the sixth test (13 Dec 2026, T-022):**
  - scroll down / up / to the top / to the bottom;
  - "keep / put / move it to the left / right" for the window halves;
  - "open <settings page>" ("open Wi-Fi");
  - "ask <assistant> for …";
  - "… twice" / "… three times";
  - "search for <web address>" opens it; "… in Chrome" picks the browser.
- **Ending conversation mode (13 Dec 2026, T-021):** "that's it, thank you" (either order); the last part of a sentence after a comma is also tried.
- **"Escape" on its own (13 Dec 2026, T-020):** presses Escape; "press escape" was already a command.
- **Press a key (12 Dec 2026, T-019):** a new command for Esc, Tab, Space, the arrows, Page Up/Down, Home and End. Return stays "press enter".
- **Status of the listening commands corrected (12 Dec 2026):** they had been marked "later" (not built), although `tellmac listen` handles them.
  - Start/stop listening and conversation mode on/off are now "verified" (T-012, T-014, the user's logs).
  - Typing mode on/off is "untested" (T-015).
  - Cancel stays "later": listen answers "Nothing to cancel", and stopping a running command isn't built.
- **Clicking (D-018, 12 Dec 2026):** a new group, 13b, with five commands: click by name, click by position, show numbers, hide numbers, and click a number.
- **Free-form sentences (D-011, D-012):** when no phrase matches, TellMac splits the sentence at "and"/"then", or asks a language model to pick commands (`tellmac plan`). That's in progress; see BACKLOG.
- **Found automatically** has its own group with three commands: open a Settings pane by name, open System Settings, and run one of your Shortcuts.
- **Not built yet** (status "later"): move a window to another desktop, clear notifications, Focus modes by name, move to a display by name, and stop/start listening and cancel, which come with speech.
- **Safety, enforced in code** (Sources/TellMacCore/Safety.swift, Runner.swift):
  - A confirm-level command runs only with a `Confirmation`, which only a real key press can create.
  - Hands-only commands may only open something or explain; the list check refuses anything else.
  - Spoken words never go into a program path or AppleScript source.
  - Spoken values can't start with "-", so a program can't mistake them for options.
  - Numbers are range-checked.

