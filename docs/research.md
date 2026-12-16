# Research notes, 12 December 2026

These notes come from one conversation before the project started. The web findings come from web searches and from pages that subagents read and summarised. They were not checked independently, and most sources are vendor pages. Nothing here is a decision.

## 1. The idea

Voice → intent → action on a Mac, for any task, at launcher speed. Products such as Infina offer a fixed list of commands. Raycast and Spotlight are fast because you choose the command yourself from a list someone wrote in advance. They don't interpret what you mean.

## 2. Where Mac actions come from

The hard part is the set of actions, not speech recognition or intent classification. Possible sources:

| Source | Coverage | Notes |
|---|---|---|
| Menu bar items (Accessibility API) | Nearly every app | Largest free catalog; Raycast's "Search Menu Items" uses it |
| AppleScript dictionaries (`sdef /Applications/X.app`) | Finder, Mail, Safari, Music, Calendar, Notes, Office, many pro apps | Typed commands with parameters |
| App Intents / Shortcuts | Apple apps well, third-party apps patchily | Another app's intents are reached through Shortcuts (`shortcuts run`), not called directly |
| Shell / system | Settings, files, network, power | `defaults`, `open`, `pmset`, `networksetup`, `osascript` |
| URL schemes, web APIs | Slack, Notion, Gmail and so on | OAuth for each service |
| Accessibility UI tree | Anything on screen | Works everywhere; fragile and slow; used by the agent fallback |

## 3. Architecture sketch (proposal, not decided)

1. Speech to text on the device, streaming, with push-to-talk. Names of the frontmost app's menu items and of contacts are passed in as hints. Estimate: 100–300 ms after the user stops speaking.
2. Intent match: embedding search over the action catalog, then a small local model fills in the parameters. Estimate: 20–150 ms.
3. Execute through AppleEvents, a menu press or a shell command. Estimate: 50–300 ms.
4. Fallback: an LLM plans a chain of known actions, or drives the UI (3–30 s). When this works, the plan is saved as a new named action.

The latency figures are estimates, not measurements. Open problems:
- the long tail of tasks;
- working out what "this" and "her" refer to (the selection, the open file, which contact);
- confirming before irreversible actions (sending, deleting, paying);
- permissions (Accessibility, Automation, possibly Full Disk Access), which mean distributing outside the Mac App Store;
- Apple's Siri AI built on App Intents.

A first prototype could test the fast path alone: push-to-talk, on-device speech to text, a catalog made of the frontmost app's menu items plus Shortcuts plus about 100 hand-picked system actions, then execute. It would log misses and have no LLM. The measures are hit rate and latency.

## 4. Existing tools

| Tool | How it acts | Breadth | Speed | Source |
|---|---|---|---|---|
| Infina | A fixed list of about 40 documented commands; mainly hands-free dictation for prompting AI tools | Narrow | Fast, on device | infina.so |
| voice-launcher, Moonshine IntentRecognizer | Fixed phrases, fuzzy-matched. Moonshine matches with a Gemma300m sentence-embedding model and calls app code | Narrow | Fast | GitHub |
| Talon | A grammar you script yourself (`.talon` and Python) | As wide as you script it | Fast; steep learning curve | talonvoice.com |
| Fazm | An LLM plans each request over the Accessibility tree, with a screenshot fallback. Deepgram (cloud) for speech; Whisper.cpp in a community branch | Any app | An LLM call per request | fazm.ai |
| Gemini for Mac | Fn dictation and editing in any app; reasoning mode reads the screen. Its site says Gemini "clicks through apps and websites in a live background window" | Wide | Not stated | ppc.land, gemini.google/mac |
| Copilot Actions (Windows) | An agent in a contained workspace: opens apps, types, scrolls | Wide | Not stated | Microsoft, Oct 2025 |
| Sky (OpenAI) | Reads the screen and acts across apps. OpenAI bought it in Oct 2025; no public release found. *Update, 15 Dec 2026:* OpenAI released Skydive, computer control in the ChatGPT Mac app (FINDINGS F-030); the post doesn't say whether it comes from Sky | Wide | n/a | openai.com |
| Raycast | "Dictate to AI" (v2.11, Nov 2026) turns speech into an AI prompt with context from the current app. It doesn't run commands; AI Extensions are invoked by typing @ | n/a | n/a | 9to5mac, manual.raycast.com |
| **Atticus** (MIT, closest) | Simple commands go to built-in handlers with "no AI at all". Other requests go to headless Claude Code (`claude -p`). Learned shortcuts replay without calling the AI. Apple on-device speech recognition; asks before deletes, sends and purchases | Any app, via the LLM | About 1 s for "play X in Spotify" (its own example) | github.com/SaarthurR/atticus-mac |
| Apple Siri AI + App Intents | Personal context, onscreen awareness and in-app actions through App Intents. Macworld (4 Nov 2026) reported a developer preview tied to iOS 27.3; public release not confirmed | Apps that adopt App Intents | n/a | developer.apple.com, macworld.com |

**Gap found:** no tool combines
1. an action catalog collected automatically from menus, AppleScript dictionaries, App Intents and Shortcuts;
2. fast local intent matching with parameter filling;
3. an LLM fallback that saves new tasks as fast actions.

### Infina in detail (infina.so)

- **Positioning:** "Hands-free voice typing for Mac & Windows".
- **Commands:** a fixed list, for example "type …", "send it", "open Slack", "new tab", "dark mode", "click Sign in" and "open the first result". The docs list what it can't do: answer questions, read the screen aloud, send messages on its own, move or resize windows.
- **Speech stack, all on device:**
  - NVIDIA Parakeet TDT 0.6B v2 for speech to text;
  - Parakeet Realtime EOU 120M for the wake word and end of speech;
  - Silero VAD v5 for voice detection;
  - pyannote segmentation 3.0 and WeSpeaker CAM++ for telling voices apart;
  - "Tami 1" (built on Qwen3-0.6B) for cleaning up the text.
- **Requirements and price:** Apple Silicon. Free for 2,000 words, then $99 a year.

## 5. Name check

The name chosen is TellMac. It was checked on 12 December 2026 with the GitHub search API (exact repository-name matches), the GitHub users API and the PyPI JSON API:
- no public repository is named `tellmac`;
- the `tellmac` GitHub username is free;
- the `tellmac` PyPI name is free.

The name also nods to AppleScript's `tell application "…"`.

## Sources

- Infina: https://www.infina.so/ · https://www.infina.so/docs/voice-commands · https://www.infina.so/pricing
- Atticus: https://github.com/SaarthurR/atticus-mac · https://www.zeniteq.com/atticus-adds-mac-voice-control-to-anthropic-s-claude-qx1tf7
- Fazm: https://fazm.ai/t/voice-controlled-macos-agent · https://fazm.ai/macos-ai-agent
- Gemini for Mac: https://ppc.land/google-gives-gemini-for-mac-voice-control-over-any-open-app/ · https://gemini.google/mac
- Raycast: https://9to5mac.com/2026/11/06/raycast-combines-voice-dictation-and-screen-awareness-in-new-ai-feature/ · https://manual.raycast.com/ai/dictation · https://manual.raycast.com/ai/ai-extensions.md
- Apple: https://developer.apple.com/tutorials/data/documentation/appintents.md · https://macworld.com/article/3276244/with-ios-27-3-the-siri-ai-floodgates-are-about-to-open.html
- Sky: https://openai.com/index/openai-acquires-software-applications-incorporated/
- Microsoft: https://blogs.windows.com/windowsexperience/2025/10/16/making-every-windows-11-pc-an-ai-pc/
- Talon: https://talonvoice.com/docs/ · Moonshine: https://github.com/moonshine-ai/moonshine-v2 · voice-launcher: https://github.com/umkasanki/voice-launcher
