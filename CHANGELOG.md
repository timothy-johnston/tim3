# Changelog

Each release of tim3, newest first. Versions follow semantic versioning. While tim3 is in beta (0.x), a minor version adds features and a patch version only fixes bugs.

## Unreleased

- Close Terminal is now **Stop Session**, everywhere: the right-click menu, the hover button, File > Stop Session (⌘W), and "Stop 3 Sessions" for a selection.
- A session that isn't running has **Resume** in its right-click menu.
- Stop Session explains what happens: Claude Code quits, its terminal closes, the session stays in the list, and Resume picks it up again. **Don't ask again** turns the question off.
- **Stop and Archive** in a running session's right-click menu stops it and archives it in one step. It works on a selection too.
- Help explains how to quit Claude Code but keep the shell: type `/exit`.
- If your Claude Code folder isn't `~/.claude`, choose it with **File > Choose Claude Code Folder…**, or from the empty sidebar.
- In full screen, the toolbar hides until you move the pointer to the top of the screen. The sidebar no longer looks cut off below the toolbar, and the terminal gets the whole height.
- **Rename** now renames the session in Claude Code too, so the new name shows in Claude Code's `/resume` list. tim3 adds one name line to the session file, the line Claude Code's `/rename` writes. Claude never sees it.
- Fixed: a file Claude created in a new folder showed that folder under Other Changes in the Session Files pane.
- A spinner shows in a session's row while Claude works.
- Running sessions no longer have a green dot. A session that isn't running has a dimmed title.
- The new reply dot is green. It also shows when Claude stops to wait for you, for example at a permission prompt or a question, not only when it finishes a reply.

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
