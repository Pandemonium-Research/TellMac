# TellMac

Say what you want, and your Mac does it.

TellMac turns a spoken command into an action on a Mac. Commands it already knows are matched on the device and run straight away. A new task goes to an LLM once, and the result is saved as a new fast command, so the set of instant commands grows with use.

**Status:** Mac only, written in Swift. Part 1 is done: `tellmac-menus`, a command-line tool that lists an app's menu items (results in [FINDINGS.md](FINDINGS.md), F-005 and F-006). Next: a starter command list, drafted in [docs/starter-commands.md](docs/starter-commands.md) and waiting for review; then speech to text. The rest of the design is not decided.

- [`DECISIONS.md`](DECISIONS.md): what has been decided, by whom and why.
- [`FINDINGS.md`](FINDINGS.md): measurements and published facts, each with its source.
- [`BACKLOG.md`](BACKLOG.md): possible next parts, not prioritized.
- [`TESTS.md`](TESTS.md): every check run so far, how to repeat it and its result.
- [`docs/command-survey.md`](docs/command-survey.md): which commands Voice Control, Raycast, Talon, Rectangle, Atticus and Alfred offer.
- [`docs/starter-commands.md`](docs/starter-commands.md): the draft starter command list, with safety levels.
- [`docs/research.md`](docs/research.md): what exists already, where Mac actions come from, a first architecture sketch and the name check (12 December 2026).
- [`tests/language-benchmark/`](tests/language-benchmark/): the start-up and memory benchmark behind the choice of Swift.
- [`tests/menu-catalog/`](tests/menu-catalog/): the Part 1 check, the probe scripts and their results.

## Part 1: list an app's menu items

```sh
swift build -c release
.build/release/tellmac-menus --app Safari   # by name or bundle id; the app must be running
.build/release/tellmac-menus                # the app in front
```

It needs the Accessibility permission for the app you run it from (System Settings → Privacy & Security → Accessibility).
