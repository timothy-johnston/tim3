# tim3

A native macOS app that shows a list of Claude Code sessions beside a real terminal. Read [docs/BRIEF.md](docs/BRIEF.md) before any work: it holds what tim3 is and the zero-integration guardrail that every feature must keep.

## How to work

- **Docs.** [docs/BRIEF.md](docs/BRIEF.md) (what and why), [docs/DECISIONS.md](docs/DECISIONS.md) (each decision with its reason), [docs/DESIGN.md](docs/DESIGN.md) (the design system), [docs/CODE_STANDARDS.md](docs/CODE_STANDARDS.md) (code and test rules). Record each new decision in DECISIONS.md.
- **Xcode.** Xcode lives at `/Applications/Xcode.app`. Run build commands with `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`. `scripts/build-libghostty.sh` builds libghostty once; it downloads Zig and the Ghostty source.
- **Tests.** `scripts/test.sh` runs the `Tim3Core` unit tests and the UI tests (XCUITest). Tests run against sample session files in a test `CLAUDE_CONFIG_DIR`, with a stand-in `claude` on `PATH`. A test never opens, resumes, or writes the user's real `~/.claude` sessions. UI tests take over the screen.
- **User-visible changes** update Help and `CHANGELOG.md` in the same commit (CODE_STANDARDS.md rules 10 and 11).
- **Releases.** `scripts/release.sh X.Y.Z`, for the maintainer only: it needs the Sparkle signing key (DECISIONS.md D29).
