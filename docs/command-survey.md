# Command survey: what other tools let you say or trigger (12 December 2026)

Done to build TellMac's starter command list (DECISIONS.md D-006). For each tool: where the list came from, its licence, and what it covers. Only command *ideas* are taken; no code or text is copied into TellMac. The draft list that came out of this is [starter-commands.md](starter-commands.md).

## Sources

| Tool | Where the list came from | Licence | What it covers |
|---|---|---|---|
| **macOS Voice Control** | Read on this Mac: `SpeechRecognitionCommandServices.framework/…/en.lproj/CommandStrings.strings`, converted with `plutil` | Apple system file (reference only) | 700 command strings: 383 system, 187 text editing, 57 accessibility, 42 VoiceOver, 13 dictation and so on. About 160 system commands remain after removing gestures, overlays and pointer commands |
| **Raycast, built in** | [manual.raycast.com/system-commands](https://manual.raycast.com/system-commands) | Product docs | Power and session, audio and media, appearance, Trash and disks, quitting and hiding apps, notifications, Bluetooth. Plus window management, read on 12 Dec 2026 (see below) |
| **Raycast Script Commands** | GitHub `raycast/script-commands`, folder `commands/system` (139 scripts) | MIT | Shell and AppleScript implementations: caffeinate, brightness, Do Not Disturb, Dock, hidden files, Night Shift, quit all, screenshots, Wi-Fi, VPN, audio devices and more |
| **Raycast extensions** | GitHub `raycast/extensions`, folder names only (3,809 extensions) | MIT | Shows what people install. System-related ones include audio-device, brightness-control, do-not-disturb, focus-modes, wi-fi, spaces, rex-mission-control, desktop-manager, display-modes, toggle-desktop-visibility, toggle-menu-bar, caps-lock, keyboard-brightness, quit-applications and kill-process |
| **Talon community** | GitHub `talonhub/community` (225 `.talon` files): `window_management`, `tabs`, `desktops`, `media`, `screenshot`, `window_snap_positions`, `websites_and_search_engines` | MIT | Spoken grammar for windows, tabs, desktops, media, screenshots, websites and web search |
| **Rectangle** | GitHub `rxhanson/Rectangle`, `WindowAction.swift` | MIT (per its LICENSE file; GitHub shows "NOASSERTION") | About 150 window layouts: halves, thirds, fourths, sixths, eighths, ninths, twelfths, sixteenths, displays, move, larger/smaller, maximize, almost maximize, center, restore, tile, cascade |
| **Atticus** | GitHub `SaarthurR/atticus-mac`, `fast()` in `atticus.py` and `docs/GUIDE.md` | MIT | No-AI fast path: open/close/quit/focus an app, site or folder; snap or move a window left/right/full/center or to another display; play music; learned shortcuts. Its safety rule: asks before anything that deletes, sends, buys or changes a file; `rm`, `sudo`, disk tools and shutdown are always blocked |
| **Alfred** | [alfredapp.com/help/features/system](https://www.alfredapp.com/help/features/system/) | Product docs | Screen saver, sleep, sleep displays, lock, restart, shut down, log out, empty Trash, eject, eject all, quit, quit all, force quit, hide. Optional confirmation for some |
| **Infina** | docs/research.md §4 | Product docs | About 40 fixed commands, such as "open Slack", "new tab", "dark mode", "click Sign in" and "send it" |

## Who covers what

✔ = has it built in; · = not found in the sources read; "not checked" = that part of the tool wasn't read. "Talon" means the community command set.

| Area | Voice Control | Raycast | Talon | Rectangle | Atticus | Alfred |
|---|---|---|---|---|---|---|
| Open / quit / hide an app | ✔ | ✔ | ✔ | · | ✔ | ✔ |
| Next / previous app, app windows | ✔ | · | ✔ | · | · | · |
| Close / minimize / full-screen a window | ✔ | · | ✔ | ✔ | ✔ | · |
| Snap a window (halves, quarters, thirds) | · | ✔ | ✔ | ✔ | ✔ | · |
| Move a window to another display | · | ✔ | ✔ | ✔ | ✔ | · |
| Next / previous desktop | ✔ | · | ✔ | · | · | · |
| Go to Desktop N | · | · | ✔ | · | · | · |
| Move a window to another desktop | · | · | ✔ | · | · | · |
| Mission Control / show desktop | show desktop only | show desktop | ✔ | · | · | · |
| Control Center / Notification Center / Spotlight / Siri | ✔ | dismiss notifications | · | · | · | · |
| Dock / menu bar show-hide | ✔ | extension | · | · | · | · |
| Volume / mute | ✔ | ✔ | ✔ | · | · | · |
| Play, pause, next / previous track | · | ✔ | ✔ | · | play in Spotify/Music | · |
| Brightness | · | extension, script | · | · | · | · |
| Dark mode | ✔ | ✔ | · | · | · | · |
| Wi-Fi / Bluetooth | · | Bluetooth; Wi-Fi via script | · | · | · | · |
| Do Not Disturb / Focus | · | extension, script | · | · | · | · |
| Lock / sleep / screen saver | lock only | ✔ | · | · | · | ✔ |
| Restart / shut down / log out | · | ✔ | · | · | · | ✔ (optional confirm) |
| Screenshots | ✔ (one command) | script | ✔ (9 variants) | · | · | · |
| Trash, eject, hidden files | · | ✔ | · | · | · | ✔ |
| Copy / paste / undo (global) | ✔ | · | ✔ | · | · | · |
| Tabs (new, close, reopen, next, go to N) | · | · | ✔ | · | · | · |
| Open a website / search the web | search the web | · | ✔ | · | ✔ | · |
| Keep awake (caffeinate) | · | extension, script | · | · | · | · |
| Help ("what can I say") | ✔ | · | ✔ | · | · | · |

### Raycast window management (read 12 Dec 2026)
Source: Raycast's manual page on window management.
- **Commands:** Maximize; Maximize Height and Maximize Width; left, right, top and bottom halves; Center; Move Up, Down, Left and Right; Move Window; Restore; Reasonable Size (60% of the screen, at most 1025 × 900); Resize; Minimize on This Display; Previous and Next Display; thirds (first, first two, center, last two, last); fourths; quarters; sixths.
- **No desktop (Space) commands.** A setting, "System Spaces Shortcuts", only changes macOS's own shortcuts.
- **Ideas TellMac doesn't have yet:** Maximize Height or Width, Reasonable Size, sixths and Move Up/Down/Left/Right. They aren't in the approved list, so they would need your approval to add.

## What we learned

- **No one tool covers it all.** Voice Control has no Mission Control, Wi-Fi, Bluetooth, brightness, Focus, sleep, restart, Trash or "Desktop N" commands. Raycast has no desktop switching: neither its system commands nor its window-management commands (read on 12 Dec 2026) include it. Talon has no system toggles.
- **Moving between desktops is done with key presses.**
  - Talon presses ⌃N for "desk N", ⌃→ and ⌃← for next and previous, and ⌃↑ for Mission Control.
  - To move a window to another desktop, it holds the mouse on the window's title bar, presses ⌃N, then releases. This matches FINDINGS F-007.
- **A compact way to write phrases.** Voice Control marks optional words with `[ ]` and alternatives with `|`, for example `Turn [the] volume up`, `Close [the] Control Center|Hide [the] Control Center`. It uses placeholders such as `{RunningApplication}`. TellMac could store phrases the same way. These two quoted strings are the only Voice Control text in the repo, kept as format examples. TellMac's own phrases are written fresh, although short commands such as "lock screen" inevitably overlap.
- **Safety in practice:**
  - Atticus asks before deleting, sending, buying or changing a file, and always blocks `rm`, `sudo`, disk tools and shutdown.
  - Raycast and Alfred offer an optional warning before Empty Trash and Quit All.
  - None of them requires the keyboard or mouse to confirm.
- **Built-in tools are enough for most commands.** `pmset`, `screencapture`, `networksetup`, `shortcuts`, `caffeinate`, `osascript`, `open` and `scutil` are all on this Mac. Bluetooth on/off and switching audio devices need extra code or a tool that isn't installed (`blueutil`, `SwitchAudioSource`).
