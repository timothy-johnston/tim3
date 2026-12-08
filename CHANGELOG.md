# Changelog

Each release of tim3, newest first. Versions follow semantic versioning. While tim3 is in beta (0.x), a minor version adds features and a patch version only fixes bugs.

## 0.1.0

The first public release.

- Your Claude Code sessions in a sidebar, grouped by project folder, beside a real terminal (Ghostty's engine).
- Click a session to see a recap. Resume runs `claude --resume` in the session's folder. Terminals keep running in the background.
- New sessions in a default folder, or in any folder you pick.
- A dot marks sessions where Claude finished a reply since you last looked.
- Rename, pin, and archive sessions. Select many sessions with ⌘-click and ⇧-click, and act on all of them at once.
- Go to Session (⌘P), and ⌘1 to ⌘9 for running terminals.
- A Session Files pane with the files Claude changed and read, plus the folder's other uncommitted changes.
- ⌘-click a file path in the terminal to open the file.
- Light and dark appearance, curated terminal themes, or your own Ghostty config.
- Terminals reopen when tim3 relaunches.
- tim3 checks for updates every two hours and shows what's new before it updates.
- tim3 adds nothing to your Claude sessions: no flags, hooks, MCP servers, or instructions. It only reads Claude Code's files.
