# tim3

**Your Claude Code sessions in a sidebar, beside a real terminal.** A native macOS app that adds nothing to your Claude Code sessions and changes nothing about them.

[![Latest release](https://img.shields.io/github/v/release/timothy-johnston/tim3?include_prereleases&label=release)](https://github.com/timothy-johnston/tim3/releases/latest)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)
![macOS 26+ on Apple Silicon](https://img.shields.io/badge/macOS-26%2B%20%C2%B7%20Apple%20Silicon-lightgrey)

tim3 gives Claude Code the layout of a chat app, a session list on the left and a big canvas on the right, but the canvas is a real terminal running the real `claude`. Nothing sits between you and Claude Code.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://github.com/user-attachments/assets/04e76426-4405-4f2c-82be-808577a95cb9">
  <img alt="tim3 with the sessions sidebar and a session's recap" src="https://github.com/user-attachments/assets/8352d133-d9e6-4319-a0a7-acff255da8e4">
</picture>

## Why tim3

Other apps that wrap Claude Code change what Claude sees, even if only a little. They run it through an SDK, or add their own system prompt, instructions, or tools.

tim3 has one rule that every feature must keep:

**tim3 adds nothing to your Claude Code sessions and changes nothing about what Claude sees.**

You get the native Claude Code CLI, one to one. Claude gets the same context, tools, and settings as when you type `claude` in your own terminal.

- No flags, environment variables, hooks, MCP servers, skills, or instructions.
- tim3 opens your login shell in the session's folder and types `claude` or `claude --resume <id>`, exactly as you would. When Claude Code exits, you are in a normal shell.
- tim3 reads Claude Code's files. It writes to them only when you rename a session: it adds one line with the name, which Claude Code's `/resume` list shows and Claude never sees (checked on Claude Code 2.1.347).
- Nothing in Claude's context mentions tim3. Claude Code's environment block holds the working directory, git state, platform, shell, and OS version, and nothing about the terminal app (checked on Claude Code 2.1.339).

[docs/BRIEF.md](docs/BRIEF.md) explains the rule and the integrations it rules out.

## Features

- **Sessions sidebar.** Every Claude Code session, grouped by project folder, newest message first.
- **Real terminals.** Ghostty's terminal engine, with Metal rendering. Your Ghostty config applies.
- **Background sessions.** Terminals keep running while you look at another session. ⌘1 to ⌘9 jump between them.
- **Recaps.** Click a session that isn't running to see Claude Code's recap, your last prompt, and Claude's last reply. Resume picks it up again.
- **Working spinner and new reply dot.** A spinner shows while Claude works. A green dot shows when Claude stopped in a session you aren't looking at: a reply you haven't read, or a permission prompt waiting for you.
- **Organize.** Rename, pin, and archive sessions. Select many with ⌘-click and ⇧-click and act on all of them at once.
- **Go to Session (⌘P).** Find any session by title or folder.
- **Session Files pane.** The files Claude changed and read in a session, plus the folder's other uncommitted changes. ⌘-click a file path in the terminal to open it.
- **Themes.** Light and dark, curated terminal themes, or your own Ghostty colors.
- **Picks up where you left off.** Terminals reopen when tim3 relaunches.
- **Updates.** tim3 checks for a new version every two hours and shows what's new before it updates.

**Session Files pane**

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://github.com/user-attachments/assets/d0daceb0-49a5-45f3-8b38-490876229b45">
  <img alt="The Session Files pane beside a session" src="https://github.com/user-attachments/assets/25fed48c-e544-48a8-96a0-bfc5d66811d3">
</picture>

**Go to Session (⌘P)**

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://github.com/user-attachments/assets/a85b7180-3655-47c5-90c3-fd110812e039">
  <img alt="Go to Session finds sessions in every folder" src="https://github.com/user-attachments/assets/b315eb85-7dd3-4f07-a565-c7453c7dafd9">
</picture>

## Install

### Requirements

- A Mac with Apple Silicon and macOS 26 or later.
- [Claude Code](https://code.claude.com/docs/en/overview), with `claude` on your login shell's `PATH`.

### Steps

1. Download `tim3-X.Y.Z.zip` from the [latest release](https://github.com/timothy-johnston/tim3/releases/latest).
2. Open the zip if your browser did not, and drag **tim3** into your **Applications** folder.
3. In Terminal, remove the download mark, so macOS doesn't stop tim3 when it opens:

   ```sh
   xattr -dr com.apple.quarantine /Applications/tim3.app
   ```

4. Open tim3.

You do this once. After that, tim3 opens normally, and updates install from inside the app.

**Why the extra step?** tim3 is not signed with an Apple Developer ID, so macOS can't check who made it. The source is all here, and you can [build it yourself](#build-from-source) instead.

**Without Terminal:** skip step 3 and open tim3. macOS stops it and says it can't check the app. Click **Done**. Then open **System Settings > Privacy & Security**, scroll to **Security**, and click **Open Anyway** next to the message about tim3. Confirm with your password or Touch ID. The button stays for about an hour after you try to open the app.

### Updates

tim3 checks GitHub for a new version every two hours. No GitHub account is needed. When one is out, it shows the release notes and asks before it updates. **tim3 > Check for Updates…** checks now.

### Uninstall

Quit tim3, then delete `/Applications/tim3.app`. To remove its settings too, delete `~/Library/Application Support/tim3`. Your Claude Code sessions are not affected.

## What tim3 touches

- **Reads** Claude Code's session files in `~/.claude`, or in the folder you choose with **File > Choose Claude Code Folder…**. Writes to them only when you rename a session: one `custom-title` line at the end of the file.
- **Writes** its own settings (pins, archive, open terminals) to `~/Library/Application Support/tim3/tim3.json`.
- **Runs git read-only** in a session's folder for the Session Files pane (`git --no-optional-locks status`), so it never changes your repositories.
- **Connects** only to GitHub, every two hours, to check for updates. The check sends nothing about your sessions. There is no analytics or tracking.

## Roadmap

No dates. tim3 moves in small, quick releases, and every item keeps the rule above: nothing is added to your Claude sessions.

**Planned**

- **Editor**, in steps:
  1. View a file from the Session Files pane or a ⌘-click in the terminal.
  2. A diff view of what Claude changed, against git.
  3. Light editing and saving, and a follow mode that opens each file as Claude edits it.
- **Git info.** Branch, changed and staged files, and more for each session and folder, read-only.
- **Worktrees.** Start a session in a new git worktree with Claude Code's own `--worktree` option, see which worktree each session runs in, and clean up when you are done.

**Exploring**

- More of the session tools that chat apps for Claude Code have.
- A phone companion for the sessions on your Mac.

Ideas are welcome: [open an issue](https://github.com/timothy-johnston/tim3/issues).

## Build from source

Needs an Apple Silicon Mac with macOS 26 and Xcode 27 at `/Applications/Xcode.app`.

```sh
git clone https://github.com/timothy-johnston/tim3.git
cd tim3
scripts/install.sh
```

`scripts/install.sh` builds tim3 and puts it in `/Applications`. The first run also builds libghostty: it downloads Zig 0.17.0 and the Ghostty 1.4.0 source, and checks both against SHA-256 sums.

## Contributing

Bug reports, ideas, and pull requests are welcome. [CONTRIBUTING.md](CONTRIBUTING.md) covers setup, tests, and how changes are made.

## Docs

- [docs/BRIEF.md](docs/BRIEF.md): what tim3 is and why.
- [docs/DECISIONS.md](docs/DECISIONS.md): each decision, with its reason.
- [docs/DESIGN.md](docs/DESIGN.md): the design system.
- [docs/CODE_STANDARDS.md](docs/CODE_STANDARDS.md): how the code is written and tested.
- [CHANGELOG.md](CHANGELOG.md): what changed in each release.

## Thanks

- [Ghostty](https://ghostty.org), whose terminal engine (libghostty) runs every tim3 terminal.
- [Sparkle](https://sparkle-project.org), for updates.
- [iTerm2-Color-Schemes](https://github.com/mbadolato/iTerm2-Color-Schemes), for the terminal themes.
- T3 Code, for the layout tim3 starts from.

## License

MIT. See [LICENSE](LICENSE). The licenses of the code and data tim3 includes are in [tim3/Resources/Licenses.txt](tim3/Resources/Licenses.txt), and in the app under **Help > Licenses**.
