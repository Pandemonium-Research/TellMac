# TellMac

Say what you want, and your Mac does it.

TellMac turns a spoken command into an action on a Mac. Commands it already knows are matched on the device and run straight away. A new task goes to an LLM once, and the result is saved as a new fast command, so the set of instant commands grows with use.

**Status:** Mac only, written in Swift. Nothing is built yet; the rest of the design is not decided.

- [`DECISIONS.md`](DECISIONS.md): what has been decided, by whom and why.
- [`FINDINGS.md`](FINDINGS.md): measurements and published facts, each with its source.
- [`BACKLOG.md`](BACKLOG.md): possible next parts, not prioritized.
- [`docs/research.md`](docs/research.md): what exists already, where Mac actions come from, a first architecture sketch and the name check (12 December 2026).
- [`tests/language-benchmark/`](tests/language-benchmark/): the start-up and memory benchmark behind the choice of Swift.
