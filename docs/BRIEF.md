# tim3 brief

What tim3 is, why it exists, and the decisions that shape it.

## Why

Many people run Claude Code in a plain terminal such as Ghostty and do not trust chat wrappers such as T3 Code, because those change the agent's context: T3 Code runs Claude through the Agent SDK and adds its own instructions and tools.

tim3 keeps T3 Code's layout, a session list on the left and a large canvas on the right, but the canvas is a real terminal. A click on a session shows that session's terminal.

## The guardrail: zero integration

This is tim3's North Star. Any feature that breaks it is rejected.

- tim3 has zero integration with the Claude Code session. It adds no flags, environment variables, instructions, hooks, or MCP servers to `claude`.
- The test for every feature: nothing tim3 does reaches Claude's context. Claude gets exactly what it gets when the user types `claude` in a plain terminal.
- To start Claude Code, tim3 opens the user's login shell in the session's folder and types `claude` (new session) or `claude --resume <session-id>` (existing session), exactly as a person would. When Claude Code exits, the user is in a normal shell and can do anything there.
- tim3 reads Claude Code's session files to list sessions. Its one write: when the user renames a session, tim3 adds one `custom-title` line at the end of the session file. That is the line Claude Code's `/rename` writes and its `/resume` list shows. tim3 never changes or removes a line (DECISIONS.md D36).
- Claude Code only. No other agents.
- Checked on Claude Code 2.1.339: the environment block of its system prompt holds the working directory, git state, platform, shell, and OS version, and nothing about the terminal app. `TERM` and `TERM_PROGRAM` change only rendering (colors, keys, terminal quirks). So the model gets the same context in tim3 as in Ghostty.
- Not used (checked in Claude Code's MCP, VS Code, and JetBrains docs):
  - **MCP server**, even an "open in tim3 editor" tool: by default every connected server puts its tool names and its instructions into the context of every turn, and Claude can call the tool unasked.
  - **Skill**: its name and description sit in the context of every turn.
  - **Hooks**: their output can go into the session.
  - **IDE link (`/ide`)**: it adds the open file and the selection to each prompt and gives Claude IDE tools. It also needs a lock file in Claude Code's folder (`$CLAUDE_CONFIG_DIR/ide/`).
- tim3 reaches a session's files only from its own side: it reads the session file, adds a rename line, watches the folder, runs `git` read-only, and handles links that the user clicks in the terminal. Claude never knows.

## Platform and stack

- **Target:** macOS 26 or later on Apple Silicon. iOS is not a target: an iOS app cannot start a local shell.
- **Language and UI:** Swift. SwiftUI for the window and sidebar, AppKit for the terminal view. Ghostty.app and cmux use the same stack.
- **Terminal:** libghostty, the Ghostty engine (Metal rendering), compiled from Ghostty's own source at a pinned release. tim3 writes none of libghostty's code. Zig at the exact version that Ghostty release requires.
- **Performance is a North Star** for every decision in the project. tim3 must add no friction: fast, snappy, responsive.
- **Risk:** libghostty's embedding API is not a stable public API. Ghostty's docs point outside apps to libghostty-vt, which parses terminal output and keeps screen state, with no renderer.
- **Rejected:** Electron or Tauri with React and xterm.js (web rendering, more memory and lag; T3 Code is Electron). Rust native (harder to maintain). Terminal.app and iTerm (cannot go inside another app).

## Data

- No database. tim3 reads Claude Code's session files fresh at launch and watches them for changes.
- tim3 reads `~/.claude`, or `CLAUDE_CONFIG_DIR` when tim3 is started with it, or a folder the user chooses (DECISIONS.md D32). The choice changes only where tim3 reads: tim3 never sets `CLAUDE_CONFIG_DIR` for `claude`.
- tim3's own data, such as settings, pins, and the archive list, goes in one small file in `~/Library/Application Support/tim3`.

## Core behavior

1. Sidebar with the user's Claude Code sessions, grouped by project folder, newest first.
2. Open an existing session: a new terminal runs `claude --resume <id>` in that session's folder.
3. New session: a new terminal opens in a folder the user picks and runs `claude`.
4. A click on a session shows it. Running terminals keep running in the background. A click never starts a session: a session that isn't running shows a recap and a Resume button.
5. Rename a session from a context menu. The name goes in tim3's own file.
6. The terminal reads the user's Ghostty config.
7. Light and dark mode, with a switch.
8. Terminal theme switcher: a few curated themes, plus "Use my Ghostty config". With no colors in the user's Ghostty config, the terminal follows tim3's light and dark themes. If the user's Ghostty config sets colors, the user's colors win.

## UI direction

- Precedent: VS Code, Obsidian, and Figma. Follow their layout, density, styling, and design approach.
- Compact, not comfy. Side areas (sidebar, toolbar) are dense but calm and elegant. The terminal gets one big quiet canvas.
- Dark mode is off-dark slate, not black.
- Add menus, popovers, and other affordances where a well-regarded modern Mac app has them.
- When a choice is close, less is more.

## Session files and editor

- **Session files list.** A right-side inspector for the selected session. It lists the files Claude changed and the files it read, from the file tool calls in the session file (Read, Edit, Write), with how often each was edited and when it was last touched. It updates live.
  - Changes made by shell commands or subagents are not in those calls. `git status` for the folder fills that gap.
  - Each file: Open, Open With…, Reveal in Finder, Copy Path. Open goes to the default app until the editor exists, then to the editor.
  - Session files can be 75 MB. tim3 reads the selected session's file once in the background, then only the new lines.
- **Integrated editor (planned).** Lightweight, in a side pane: view, edit, save, and a diff view. Not a VS Code fork: VS Code is Electron, which cannot go inside a native window.
  - Engine: a spike measured Monaco, the editor inside VS Code, in a system web view (DECISIONS.md D22). Web rendering in this one pane is a change to the stack decision above; a native Swift editor is the fallback.
  - Ways in, all from tim3's side: ⌘-click a file path in the terminal (Ghostty already detects paths such as `src/app.swift:42`), follow mode (open each file as the session file records an edit), and the session files list.
  - Limit: approving an edit before Claude applies it stays in the terminal, in Claude Code's own prompt.
  - Code intelligence through language servers is optional and later.
- **git is read-only.** tim3 runs `git --no-optional-locks` so that even `git status` never writes the repository's index.

## Later

- More of T3 Code's features.
- A phone version. It must connect to shells on the Mac. The SwiftUI sidebar code could run on iOS.
