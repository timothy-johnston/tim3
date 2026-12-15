# Contributing to tim3

Thanks for helping. Bug reports, ideas, and pull requests are all welcome.

## The one rule

tim3 adds nothing to a Claude Code session: no flags, environment variables, hooks, MCP servers, skills, or instructions. It types `claude` into a normal shell. Its only write to Claude Code's files is the name line a rename adds, and Claude never sees it. A change that breaks this rule can't be merged, however useful it is. [docs/BRIEF.md](docs/BRIEF.md) explains the rule and the integrations it rules out.

## Report a bug

[Open an issue](https://github.com/timothy-johnston/tim3/issues) with:

- the tim3 version (**tim3 > About tim3**) and your macOS version;
- what you did, what you expected, and what happened;
- a screenshot, if the bug is visible. Check it first for anything private in your terminal or session titles.

## Suggest an idea

Check the roadmap in the [README](README.md#roadmap), then open an issue that says what you want to do and why.

## Set up

You need an Apple Silicon Mac with macOS 26, and Xcode 27 at `/Applications/Xcode.app`.

```sh
git clone https://github.com/timothy-johnston/tim3.git
cd tim3
scripts/build-libghostty.sh
```

`scripts/build-libghostty.sh` runs once. It downloads Zig and the Ghostty source, checks their SHA-256 sums, and builds libghostty into `Vendor/` (git-ignored).

Then open `tim3.xcodeproj` in Xcode, or build from the command line:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build \
    -project tim3.xcodeproj -scheme tim3 -configuration Debug \
    -destination 'platform=macOS,arch=arm64' -derivedDataPath build/DerivedData
```

Dev builds have their own app ID (`io.github.timothy-johnston.tim3.dev`) and settings folder (`~/Library/Application Support/tim3-dev`), so they never change an installed tim3's settings. They never check for updates.

## Test

```sh
scripts/test.sh
```

This runs the `Tim3Core` unit tests (Swift Testing) and the UI tests (XCUITest).

- The UI tests take over the screen for about 20 minutes. Don't use the Mac while they run: test keystrokes go to whichever app is in front.
- The first run may ask you to allow Xcode to control the Mac.
- Tests use made-up session files and a stand-in `claude` script from `TestSupport/`. They never run the real `claude` or touch your real `~/.claude`.
- `scripts/readme-screenshots.sh` takes the README screenshots from made-up demo sessions (`scripts/make-demo-env.sh`). The images go to `build/readme/`.

## Make a change

- Read [docs/CODE_STANDARDS.md](docs/CODE_STANDARDS.md) and [docs/DESIGN.md](docs/DESIGN.md). In short: simple, boring code; no code comments; no main-thread file I/O; no writes to Claude Code's files except the rename line.
- Record a design decision in [docs/DECISIONS.md](docs/DECISIONS.md), with its reason.
- A change you can see in the app also updates Help (`tim3/Help/HelpView.swift`) and adds a line under `## Unreleased` in [CHANGELOG.md](CHANGELOG.md).
- Add or update tests for the change.
- If you work with Claude Code, [CLAUDE.md](CLAUDE.md) gives it the same rules.

## Pull requests

- One change per pull request, with a short description of what it does and why.
- Screenshots for visible changes.
- `scripts/test.sh` passes.

## Releases

The maintainer publishes releases with `scripts/release.sh`, which signs each update with a private key. See [docs/DECISIONS.md](docs/DECISIONS.md) D29.

## License

By contributing, you agree that your contribution is licensed under the [MIT License](LICENSE).
