# tim3 code standards

## Stack

- Swift 6 language mode, Xcode 27.2, macOS 26.0 deployment target, arm64 only.
- App target: default actor isolation `MainActor`, approachable concurrency on.
- SwiftUI for the window, sidebar, toolbar, menus, and placeholders. AppKit for the terminal view and for what SwiftUI lacks (`NSOpenPanel`, `NSAlert`, `NSCursor`, `NSPasteboard`, `NSWorkspace`).
- Observation (`@Observable`) for models. No Combine.
- No third-party Swift packages. libghostty is the only outside code.
- Every build and test command runs with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.

## Layout

| Path | Holds |
|---|---|
| `tim3/App` | `@main` app, app delegate, root model, paths, updater |
| `tim3/Terminal` | the libghostty host: runtime, config, surface view, terminal model |
| `tim3/Sidebar` | sidebar views |
| `tim3/Canvas` | canvas container and placeholders |
| `tim3/Design` | palette and metrics |
| `tim3/Resources` | asset catalog, tim3 Ghostty themes, `Licenses.txt` |
| `Packages/Tim3Core` | logic with no UI: session files, catalog, settings, config plans, commands, file watching |
| `tim3UITests` | XCUITest flows |
| `TestSupport` | fixture `CLAUDE_CONFIG_DIR`, stand-in `claude`, test shell |
| `scripts` | `build-libghostty.sh`, `install.sh`, `release.sh`, `make-licenses.sh` (with `licenses/`), `test.sh`, `make-test-env.sh`, `uat-capture.sh`, `make-icon.swift` |

## Rules

1. **No code comments.** Names carry the intent.
2. **Simple and boring.** The size of a solution matches the size of the problem. No clever one-liners, no speculative abstraction, no protocols with one conformer.
3. **No main-thread file I/O** except tim3's own tiny files: the settings read at launch and the generated Ghostty config files that must exist before libghostty loads them. Settings saves run on a serial background queue. Session scanning runs on a background task.
4. **One write to Claude Code's files.** `SessionTitleWriter` appends one `custom-title` line to a session file when the user renames the session (BRIEF.md, DECISIONS.md D36). No other code path opens a file under `CLAUDE_CONFIG_DIR` for writing, and no code changes or removes a line.
5. **Zero integration.** No code path adds flags, environment variables, hooks, or instructions to `claude`. The typed command is `claude` or `claude --resume <uuid>` and nothing else.
6. **C interop stays in `tim3/Terminal`.** Only that folder imports `GhosttyKit`. libghostty callbacks are `nonisolated`; they convert C data to Swift values before they hop to the main actor. C callback closures are written inside a `nonisolated` function: a closure written in main-actor code inherits main-actor isolation, and Swift traps when libghostty calls it from its renderer or IO thread.
7. **Errors degrade, never crash.** No force unwraps on data from disk. A bad session file is skipped and logged with `os.Logger` (subsystem `io.github.timothy-johnston.tim3`).
8. **Performance is a feature.** Hidden terminals are marked occluded so they do not render. Large session files are read from the head and tail only. Sidebar updates are incremental.
9. **Access control.** `private` by default; `internal` when another file needs it; `public` only for `Tim3Core` API.
10. **Help stays current.** Every change a user can see (a feature, a menu item, a shortcut, a changed behavior) updates `HelpContent` in `tim3/Help/HelpView.swift` in the same commit. A change is not done until Help matches the app.
11. **Version and changelog.** Every change a user can see adds a line under `## Unreleased` in `CHANGELOG.md`, in the same commit. Before a release, that heading becomes `## X.Y.Z`, and `scripts/release.sh X.Y.Z` sets `MARKETING_VERSION` (DECISIONS.md D29).
12. **Formatting.** 4-space indent, 120-column soft limit, trailing commas in multi-line literals.

## Tests

- `Tim3Core`: Swift Testing (`import Testing`). Fixtures are written to a temporary folder by each test.
- UI: XCUITest. `scripts/make-test-env.sh` builds a fresh environment for each test (sample sessions and project folders). Every launch sets `CLAUDE_CONFIG_DIR`, `TIM3_SUPPORT_DIR`, `TIM3_TEST_LOG_DIR`, and `XDG_CONFIG_HOME` into it, and `TIM3_TEST_SHELL` to `TestSupport/bin/test-shell`. A test that cannot build it fails before launch.
- Xcode's UI test runner is sandboxed. Files it creates sit in its container and are quarantined, so macOS refuses to run scripts from there. The test shell and stand-in `claude` therefore run from `TestSupport/bin` in the repo; only data lives in the container.
- Colors: the canvas exposes the terminal background that libghostty resolved as its accessibility value, so UI tests check themes without screen capture.
- UAT screenshots: run `scripts/uat-capture.sh` in a terminal that has Screen Recording permission, then run the tests with `TEST_RUNNER_TIM3_UAT=1`. Each `checkpoint` in a test asks the script to capture the window into `build/uat`.
- Nothing under `~/.claude` is opened, resumed, or written by any test.
- Run all: `scripts/test.sh`.

## Git

- Commit to `main` at working checkpoints. Imperative subject line under 72 characters, then a short body if needed.
- Never commit `Vendor/` or `vendor-build/`.
