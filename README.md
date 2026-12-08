# tim3

A native macOS app that lists your Claude Code sessions beside a real terminal.

tim3 adds nothing to your Claude sessions: no flags, hooks, MCP servers, or instructions. It types `claude` into a normal shell, exactly as you would, and only reads Claude Code's files.

## Requirements

- A Mac with Apple Silicon and macOS 26 or later.
- Claude Code.

## Install

1. Download `tim3-X.Y.Z.zip` from the [latest release](https://github.com/timothy-johnston/tim3/releases/latest).
2. Unzip it and move tim3 to Applications.
3. Open tim3. The first time, macOS blocks it, because tim3 is not signed with an Apple Developer ID. Open System Settings > Privacy & Security, click Open Anyway next to the message about tim3, and confirm.

tim3 checks for updates once a day and asks before it updates. tim3 > Check for Updates… checks now.

## Build from source

Needs Xcode at `/Applications/Xcode.app`.

```sh
scripts/install.sh
```

This builds tim3 and puts it in `/Applications`. The first run also builds libghostty, which downloads Zig and the Ghostty source.

## Test

```sh
scripts/test.sh
```

This runs the unit tests and the UI tests. The UI tests take over the screen.

## Docs

- [docs/BRIEF.md](docs/BRIEF.md): what tim3 is and why.
- [docs/DECISIONS.md](docs/DECISIONS.md): each decision, with its reason.
- [docs/DESIGN.md](docs/DESIGN.md): the design system.
- [docs/CODE_STANDARDS.md](docs/CODE_STANDARDS.md): how the code is written and tested.
- [CHANGELOG.md](CHANGELOG.md): what changed in each release.

## License

MIT. See [LICENSE](LICENSE). The licenses of the code and data tim3 includes are in [tim3/Resources/Licenses.txt](tim3/Resources/Licenses.txt), and in the app under Help > Licenses.
