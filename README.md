<h1 align="center"><img src="docs/brand/icon-inline-128.png" width="44" align="top" alt="TellMac's icon: a white and an orange quote mark on black">&nbsp;TellMac</h1>

<h3 align="center">Fast, private voice commands for your Mac.<br>Nothing you say leaves it.</h3>

<p align="center">Say what you want, and your Mac does it.</p>

<p align="center"><img src="docs/images/hero.png" width="560" alt="TellMac's pill under the notch: your words as you speak, then the result, then an answer"></p>

TellMac turns what you say into actions on your Mac. It opens apps, snaps windows into place, switches desktops, changes settings, types into fields and clicks buttons inside apps, while you hold a key or after you say "Hey Mac". Speech recognition, command matching and its small language model all run on your Mac, so nothing you say leaves it. Commands it knows start about a tenth of a second after you let go of the key. Anything risky waits for your click.

**[Download](#download)** · [Website](https://tellmac.vercel.app) · [What you can say](#what-you-can-say) · [Privacy](#privacy) · [FAQ](#faq) · [For developers](docs/DEVELOPMENT.md)

## Why TellMac

- **Private.** Everything runs on your Mac. No account, no API key, no internet needed.
- **Fast.** About a tenth of a second after you let go of ⌥Space, for commands it knows.
- **Say it your way.** "Make it louder", "put this window on the left". It understands everyday wording and remembers new phrasings.
- **Safe.** Voice can never confirm anything risky; that takes a click or a key press.

## What you can say

| | For example |
|---|---|
| **Apps** | "open Safari", "switch to VS Code", "quit Music", "hide other apps" |
| **Windows** | "left half", "top right", "fill the screen", "put Safari and Notes side by side" |
| **Desktops** | "next desktop", "desktop 3", "Mission Control", "show the desktop" |
| **Settings** | "volume to 40", "mute", "dark mode", "Wi-Fi off", "Bluetooth on", "Do Not Disturb on", "how much battery" |
| **Files and web** | "open Downloads", "open the last download", "open YouTube", "search the web for lofi", "new tab" |
| **Screenshots** | "take a screenshot", "screenshot this window", "screenshot to clipboard" |
| **Typing** | "type hello world", "type lofi beats in the search bar", "press enter", "ask Claude how tall is Mount Everest" |
| **Clicking** | "click Done", "open the top note on the left", "show numbers", then "click 7" |
| **In your own words** | "make it louder", "I want to see my downloads", "put this window on the left", "how much charge is left" |
| **Several steps** | "open Safari and then YouTube" |

## How you talk to it

- **Hold ⌥Space,** say the command, let go. You can change the key (Change Talk Key… in the menu), for example if another app such as Raycast uses ⌥Space.
- **Say "Hey Mac, …"** or "TellMac, …" without touching the keyboard.
- **Conversation mode:** say "Hey Mac, keep listening", or press ⌥⇧Space (your talk key plus ⇧). Everything you say is then a command, with no wake word, until you say "that's all".
- **Typing mode:** say "start typing", and what you say is typed where the cursor is, until "stop typing". Password fields are never typed into.
- **Numbers on screen:** say "show numbers" to put a number on everything clickable, then "click 7", or just "seven".

## The pill

A small black pill grows out of the notch, or floats below the menu bar on a Mac without one. It shows your words as you speak, then what TellMac did. It opens up for answers, and for questions that wait for your click. It never takes the keyboard from the app you're using. [See every state](docs/images/pill.png).

## Privacy

- **Nothing you say leaves your Mac unless you ask.** macOS turns your speech into text on the Mac, and TellMac's own model runs on the Mac too. TellMac makes no network requests of its own; a web search, or "ask ChatGPT …", hands those words to that site or app because you asked.
- **The exceptions are web things you ask for,** such as "open YouTube" or "ask ChatGPT …", which open in your browser.
- **Audio is never saved.** While TellMac runs, the microphone is on and macOS shows its orange dot. Only the last few seconds are kept in memory, so the start of a command isn't cut off.
- **Speech that isn't for TellMac is ignored.** If it doesn't start with "Hey Mac", or come while you hold ⌥Space, it's never shown, logged or stored.

## Download

Get TellMac from [tellmac.vercel.app](https://tellmac.vercel.app) or the [latest release](https://github.com/Pandemonium-Research/TellMac/releases/latest): open the .dmg and drag TellMac to Applications. It needs a Mac with Apple silicon and macOS 26 or later. It's early: so far it has been tested on one Mac, mostly with one person's voice.

**The first time you open it,** macOS says it can't verify TellMac, because it's signed by its author rather than through Apple's paid developer program. Click Done, then go to System Settings → Privacy & Security, scroll down to the message about TellMac, and click Open Anyway. You only need to do this once.

You can also build it yourself: see the [developer guide](docs/DEVELOPMENT.md).

## FAQ

**Could it do something I didn't mean?**
Anything hard to undo waits for a click or a key press, never your voice: restart, shut down, empty the Bin, quit all apps, a Delete or Send button. So a video or someone nearby can't approve it. When TellMac isn't sure what you meant, it asks on the pill instead of guessing.

**What if it mishears me?**
The pill shows what it heard. If nothing matches, nothing runs; plans it isn't sure of wait for your click; and it never fills in a site, app or name you didn't say.

**How fast is it?**
About 0.1 s after you let go of ⌥Space, for commands it knows. With "Hey Mac", it first waits for you to finish speaking (0.75 s of silence). Sentences in your own words add about 0.06 s.

**How is it different from Siri?**
Going by Apple's own example lists, Siri on the Mac opens apps and settings, and switches Wi-Fi, Bluetooth, Do Not Disturb, Night Shift, brightness and volume. Apple doesn't list arranging windows, switching desktops, several steps in one sentence, or learning your phrasing. TellMac does all of these, entirely on your Mac.

**How is it different from Voice Control?**
Voice Control is Apple's full hands-free tool: dictation, text editing and pointer control, with about 700 commands that you say in its own wording. It has no commands for Mission Control, Wi-Fi, Bluetooth, brightness, Focus, sleep, restart, the Bin or "desktop 3". TellMac covers those and understands your own wording; it's built for quick commands. If you need to run the whole Mac without your hands, Voice Control does more.

**Which Macs and languages?**
Apple silicon with macOS 26 or later; tested on an M3 with macOS 27.2. English only for now.

**What does it cost?**
To be announced.

## License

Copyright © 2026 Pranav Hemanth. TellMac is free software under the [GNU General Public License v3.0](LICENSE). You can use it, change it and share it. If you share a changed version, it must be under the GPL too, with its source.

- **The command model isn't under the GPL.** It's a fine-tuned FunctionGemma under the Gemma Terms of Use; see [app/NOTICE.txt](app/NOTICE.txt).
- **The license covers the code,** not the name "TellMac" or its icon.

## Credits

- **The command model** is built on Google's [FunctionGemma 270M](https://ai.google.dev/gemma/docs/functiongemma/model_card), used under the [Gemma Terms of Use](https://gemma.ai/resources/terms/).
- **Its training data** includes Amazon's [MASSIVE](https://github.com/alexa/massive) and Google's [mobile-actions](https://huggingface.co/datasets/google/mobile-actions), both licensed CC BY 4.0.
- **Speech recognition** is Apple's, built into macOS.
- TellMac isn't affiliated with or endorsed by Google or Apple. Mac and macOS are trademarks of Apple Inc.

Full credits, with the libraries TellMac uses: [developer guide](docs/DEVELOPMENT.md#credits).

---

Made by [Pranav Hemanth](https://github.com/Pranavh-2004).
