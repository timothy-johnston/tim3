# Decisions

Decisions made while building tim3, with the reason for each. BRIEF.md holds the decisions that shape the product. Labels such as v2 and v4.1 name the build rounds before the first public release, 0.1.0 (D29).

## D1. libghostty 1.4.0, built with Zig 0.17.0 (spike passed, 2026-12-04)

- Ghostty 1.4.0 (released 2026-10-27) is the newest release. Its `build.zig.zon` sets `minimum_zig_version = "0.17.0"`, and its Nix flake pins Zig `0.17.0`. Zig 0.17.1 exists but came after the release, so tim3 pins 0.17.0.
- Build: `scripts/build-libghostty.sh`. It downloads the release tarball and Zig into `vendor-build/` (git-ignored), checks both SHA-256 sums, and runs `zig build -Doptimize=ReleaseFast -Demit-xcframework=true -Demit-macos-app=false -Dxcframework-target=native -Demit-docs=false -Di18n=false`. It copies `GhosttyKit.xcframework`, the terminfo database, shell integration, and themes into `Vendor/` (git-ignored).
- `-Dxcframework-target=native` builds arm64 macOS only. `-Di18n=false` drops gettext; tim3 is English only.
- Spike result: a bare `NSWindow` with one surface, linked by Xcode 27.2 against the macOS 27.2 SDK. A login shell started in the requested folder, `initial_input` typed a command, the screen text read back as `SPIKE-OK term=xterm-ghostty prog=ghostty`, and the renderer produced 1600×1000 frames on an IOSurface layer. The reported macOS 26 SDK link failure did not happen: Zig only compiles the static library, and Apple's linker links the app.
- Result: keep libghostty. SwiftTerm is not needed.

## D2. How tim3 starts Claude Code

- Each terminal is a libghostty surface with `working_directory` set to the session folder and `initial_input` set to `claude --resume <id>\n` or `claude\n`. `command` stays empty, so Ghostty starts the user's login shell exactly as Ghostty.app does. libghostty writes `initial_input` to the pty as raw input, the same as a person typing ahead.
- `ghostty_surface_text` is not used to type the command: it goes through the paste path, and zsh's bracketed paste would not run it.
- A session id is typed only if it is a canonical UUID. File names come from disk, and anything else typed into a shell would be a command injection.
- tim3 passes no `env_vars`. The shell gets tim3's own environment plus what Ghostty itself sets (`TERM=xterm-ghostty`, `TERM_PROGRAM=ghostty`, `TERMINFO`, `GHOSTTY_RESOURCES_DIR`, shell integration), the same as Ghostty.app.
- The bundle holds `Contents/Resources/terminfo` and `Contents/Resources/ghostty`, the layout Ghostty's resource lookup expects for an app bundle.

## D3. Which session files are listed

- Files: `$CLAUDE_CONFIG_DIR/projects/<encoded folder>/<uuid>.jsonl`. File names that are not a UUID are skipped. `subagents/` folders are not read.
- Folder: the first `cwd` in the file whose encoding matches the project folder name (Claude Code encodes a path by changing every character that is not a letter or digit to `-`). If none matches, the first `cwd`.
- Title, first match wins: tim3's own name, Claude Code's `custom-title` (`/rename`), `ai-title`, legacy `summary`, then the first user prompt. Title entries sit near the end of the file, so tim3 reads the tail in growing chunks (up to 8 MB); the first prompt comes from the head (up to 4 MB). When the tail does not reach the start of the file and holds no `custom-title`, tim3 also looks for titles in the head, so an early `/rename` still wins. Files can be 75 MB, so tim3 never reads a whole large file.
- Last activity: the file's modification time. Claude Code appends to the file on every turn.
- Updates: tim3 scans every file once at launch. After that, FSEvents gives the changed paths, and tim3 rereads only those files and folders. When FSEvents reports dropped events, tim3 scans everything again. Unchanged files (same size and modification time) are never reread.
- Hidden: sessions whose `entrypoint` starts with `sdk-` (headless `claude -p` runs, such as T3 Code's title generator), sessions with no title and no user prompt, and sessions whose folder no longer exists. `claude --resume` cannot find a session from a missing folder, so its row could not open.
- Shown: every other entrypoint, including `cli` and `t3-code`.

## D4. Which terminal belongs to which session

- Claude Code writes `$CLAUDE_CONFIG_DIR/sessions/<pid>.json` with the running process's `sessionId`. tim3 reads the terminal's foreground process id (`ghostty_surface_foreground_pid`) and that file to learn the session a terminal runs. This covers new sessions, `/clear`, and a resume that forks a new id. tim3 re-checks when the `sessions/` folder changes.
- If the file is missing (a future Claude Code change), a new terminal stays in the sidebar as "New session" under its folder, and a resumed terminal keeps the id it was opened with.

## D5. Opening sessions from the sidebar

- A click on a row selects it and shows its terminal, opening one if needed. Arrow keys only move the selection: a session that is not running shows a "Resume" placeholder, and Return opens it. Arrowing through the list must not start a `claude` process for every row it passes.

## D6. Terminal colors

- libghostty has no "load config from a string" call, so tim3 writes small config files in its support folder and loads them with `ghostty_config_load_file`.
- tim3 theme (default): tim3 first loads a file that sets `theme = light:<tim3-light>,dark:<tim3-dark>`, then the user's default Ghostty files. Ghostty applies a theme under every other setting, so a `theme` or any color key in the user's config wins. Light or dark follows tim3's appearance through `ghostty_app_set_color_scheme`.
- Curated theme: the user's files load first, then the bundled theme file itself, so the curated colors win.
- "Use my Ghostty config": the user's files only.

## D7. Project shape

- Logic with no UI (session files, settings, config plans, commands) lives in the local Swift package `Packages/Tim3Core`, tested with Swift Testing and no app host. Unit tests therefore never start the app and never read `~/.claude`.
- The app target holds SwiftUI, AppKit, and the libghostty host. UI tests (XCUITest) launch it with a test `CLAUDE_CONFIG_DIR`, a test support folder, and a test shell.
- `Vendor/` is a build output of `scripts/build-libghostty.sh` and is not committed (the static library is 143 MB).

## D8. Tests never reach the real shell or `claude`

- UI tests set `TIM3_TEST_SHELL`. Only then does tim3 add `command = <test shell>` to its Ghostty config. The test shell runs `zsh -f` with `PATH` set to the stand-in `claude` folder and `/usr/bin:/bin`, so the user's rc files and real `claude` are never on the path.
- UI tests also set `TIM3_TEST_MAIN_SCREEN`. Then tim3 moves its main and Help windows onto the main display whenever they land elsewhere. XCTest can't click on a rotated display, and a test-launched tim3 sees only the main display in `NSScreen.screens`, so it can't pick another one.
- Production code never sets these variables.

## D9. libghostty is built without Sentry

- Ghostty's build turns on its Sentry crash reporter on macOS by default. Inside tim3 it wrote crash dumps to Ghostty's own folder, `~/.local/state/ghostty/crash`. That breaks the rule that tim3 stays in its own folders, and Ghostty would later list tim3's crashes as its own.
- `scripts/build-libghostty.sh` passes `-Dsentry=false`. The dumps tim3 wrote during development were removed (each named `tim3.app`).

## D10. Unbound terminals and exits

- A new terminal shows as a "New session" row at the top of its folder until `sessions/<pid>.json` names its session and that session file has a prompt. Then the row becomes the session's row, and the selection follows it.
- When the shell in a terminal exits, tim3 removes the terminal. Its session row stays and shows the Resume placeholder.
- Stop Session (⌘W; named Close Terminal before D31) asks first when a process other than the shell runs (Ghostty's `needs_confirm_quit`). Quit asks the same question for all terminals.
- tim3 has one window, and closing it quits tim3, through the same question. A SwiftUI `Window` scene offers no way to reopen a closed window, so a closed window with live terminals would hide them. If the user cancels, the window opens again with its terminals.

## D11. Attention dots (v2; the trigger is replaced by D20)

- A terminal needs attention when it rings the bell or sends a desktop notification while it is hidden, or while tim3 is not the active app. libghostty reports both (`GHOSTTY_ACTION_RING_BELL`, `GHOSTTY_ACTION_DESKTOP_NOTIFICATION`). tim3 reads only terminal output, so the zero-integration guardrail holds.
- Checked in Claude Code 2.1.337: with its default `preferredNotifChannel` (`auto`) and `TERM_PROGRAM=ghostty`, Claude Code sends a Ghostty desktop notification (OSC 777) when it waits for input. The `terminal_bell` setting rings the bell instead. Both reach tim3.
- The mark clears when the terminal is shown while tim3 is active.
- tim3 posts no macOS notifications, so it needs no notification permission. The dot uses the system accent color, as Mail's unread dot does.

## D12. Session switcher (v2)

- ⌘P opens it (VS Code's Quick Open key). ⌘K was the first idea, but Ghostty binds ⌘K to clear the screen, and ⌘P is free in Ghostty's defaults.
- It searches every session, collapsed folders included. Each word must appear in the title or the folder name, ignoring case and accents. Results are newest first. Return or a click opens the result exactly as a sidebar click does.
- ⌘1 to ⌘9 show the running terminals in the order they were opened. Sidebar order changes as sessions get activity, so it would move the numbers. The Go menu lists the running terminals with their numbers.

## D13. Install (v2)

- `scripts/install.sh` makes a Release build and copies it to `/Applications`. The app is ad-hoc signed. An app built on the Mac it runs on has no quarantine flag, so Gatekeeper opens it with no Apple ID or Developer ID.
- The script stops if tim3 is running, so it never replaces a running app.
- Public releases come from GitHub (D29).

## D14. Reopen on launch (v3)

- tim3 keeps the open terminals in `tim3.json`: folder, session id, and which one is shown, in the order they were opened. It saves the list each time it changes, so a crash or force quit also reopens.
- At launch, after the first session scan, tim3 opens each terminal again in the same order, so ⌘1 to ⌘9 keep their numbers:
  - a listed session: `claude --resume <id>` in its folder;
  - no listed session (a new session with no prompt yet): `claude` in its folder;
  - a folder that no longer exists: skipped;
  - a second terminal for the same session: skipped.
- tim3 types `claude --resume` even if only the shell was left in that terminal. tim3 does not track what runs in a shell; it only types the command, as a person would.
- The terminal that was shown is shown again. Collapsed folders stay collapsed.
- Closing a terminal (⌘W, or its shell exits) takes it off the list. Quitting tim3 keeps the list.

## D15. Pin and archive (v3)

- Pin moves a session out of its folder into a Pinned section at the top of the sidebar. Pinned rows are newest first, like every other list, and the row tooltip shows the folder. The section collapses like a folder.
- Archive hides a session. Session files are never touched: tim3 keeps the pinned and archived session ids in `tim3.json`.
- Archive is not offered for a running session, so a live terminal always has a visible row. A session that runs while archived (for example, resumed by hand in a tim3 terminal) still shows.
- A folder's context menu has Archive All Sessions: every session in that folder that is not running. View > Show Archived Sessions shows archived rows in their folders with dimmed titles; Unarchive and Unarchive All Sessions bring them back. (v4.2: the toggle is gone; each folder's Archived row replaces it, D28.)
- ⌘P finds archived sessions too. Opening an archived session unarchives it.
- Pin and archive exclude each other: archiving unpins, pinning unarchives.

## D16. Dev builds stay apart from the installed app (v4)

- The maintainer uses the installed tim3 daily while building and testing it. XCUITest quits a running copy of the app before each launch ("If the application is already running, the existing instance will be terminated", `XCUIApplication.h`), and it finds the app by bundle ID.
- So the project builds `io.github.timothy-johnston.tim3.dev` in every configuration. Only `scripts/install.sh` and `scripts/release.sh` pass `TIM3_BUNDLE_ID_SUFFIX=` to build `io.github.timothy-johnston.tim3` (D30).
- A build that is not `io.github.timothy-johnston.tim3` uses the support folder `tim3-dev`, so a dev build launched by hand never reopens the installed app's terminals. Dev builds also get their own defaults domain.
- UI tests and other app launches still take over the screen, so they run only when the screen is free.

## D17. Session files pane (v4, T18)

- The pane reads the selected session's file only while it is shown: the whole file once on a background task, then only the new complete lines. A file that gets shorter is read again from the start. A 23 MB session file takes 0.16 s; an update with no new lines takes 0.1 ms.
- A file counts when Claude Code's `Read`, `Edit`, or `Write` call has a result that is not an error. A failed or unfinished call does not count. In 200 recent real session files (names only counted), no other tool wrote a `file_path`.
- Changed holds files with at least one edit; Read holds files that were only read. Both are newest first.
- Other Changes is `git status` for the whole repository, minus the Changed files. It catches changes from shell commands and subagents. It runs when the pane shows a session and after each new tool result. git runs with `--no-optional-locks` and `core.fsmonitor=false`, so it never writes to the repository. It lists untracked files one by one (`--untracked-files=all`, as VS Code does), so a file Claude creates in a new folder matches its Changed row and the folder does not show under Other Changes.
- Open uses the default app, except for apps, scripts, and executables, which tim3 reveals in Finder. The rule follows Ghostty.app's `UntrustedURL` file check. Open With is the user's explicit choice and is not checked.

## D18. ⌘-click links (v4, T19)

- libghostty sends every ⌘-clicked link to tim3 as text. It resolves a relative path only when that exact text exists as a file, so `src/a.swift:42` and absolute paths arrive as typed.
- tim3 treats the text as untrusted, as Ghostty.app does: text with control, invisible, or direction-changing characters is refused.
- `http` and `https` links with a host, and `mailto` links, open in the default browser or mail app.
- A path opens when it names an existing file or folder: `~` expands, a relative path resolves against the terminal's folder, and a `:line` or `:line:column` suffix is dropped. A `file://` link must be local. Apps, scripts, and executables are revealed in Finder, as in the session files pane (D17). If the file is in the pane, the pane selects it.
- Any other scheme asks first ("Open this link in App?"), as Ghostty.app does. A link that resolves to nothing beeps.
- When `TIM3_TEST_LOG_DIR` is set, tim3 writes each open to `open.log` and opens nothing, so UI tests never start another app.

## D19. Default folder (v4, T22)

- Choosing a folder for every new session was a chore. A default folder is empty at first. When it is set, New Session (⌘N, the toolbar button, the placeholder button) starts there with no panel. When it is empty, or the folder no longer exists, New Session asks, as before.
- The "No session selected" placeholder shows the default with Change… and Clear, or "New sessions ask for a folder." with Set Default Folder…. The File menu has Set Default Folder… and Clear Default Folder, so it can change at any time.
- File > New Session in Folder… (⇧⌘N) always asks, so a one-off folder needs no change to the default. The folder panel opens at the default folder, else the last folder used.
- The ⌘N menu title drops its ellipsis when a default is set, because it then asks nothing (HIG).

## D20. The dot means a new reply (v4, T23; replaces the trigger in D11)

- The D11 dot came up when it was not expected. Claude Code sends a terminal notification when it waits for input, for example after an idle time, so a session the user had already read got the dot again.
- The dot now means Claude finished a reply since you last looked at that session. tim3 reads the session file: a finished reply is an `assistant` line with `"stop_reason":"end_turn"` that is not a subagent line (`isSidechain`). Checked in Claude Code 2.1.337 and 2.1.323 session files (fields only counted): every finished turn has such a line, and lines in the middle of a turn have `tool_use`. `stop_reason` is the Messages API's own field, so it is more stable than Claude Code's `turn_duration` system line.
- The bell and terminal notifications no longer set the dot. A permission prompt is not a finished reply, so it showed no dot until D34.
- Only sessions with a terminal in tim3 get the dot. tim3 starts to read a session file at its current end when the terminal is bound to the session, then reads only the new complete lines on a background actor. A brand-new session file is read from its start.
- The dot clears when the terminal is shown while tim3 is active, or with Mark as Read (context menu or the row's hover button).

## D21. Row actions and drag to pin (v4, T24)

- On a hovered row, and on the selected row while the sidebar has keyboard focus, the relative time gives way to icon buttons, as in Gmail's inbox and VS Code's lists: Mark as Read (only with the dot), Pin or Unpin, Archive or Unarchive (when allowed, D15), Close Terminal (only when running). Every button is also in the context menu.
- Drag a session row onto the Pinned section to pin it, or onto any folder header or unpinned row to unpin it. The drag carries the session ID as text; tim3 acts only on IDs of sessions it lists. D25 replaced the drop zone that showed only during a drag.

## D22. Editor spike results (v4, T20)

- A spike branch: Monaco 0.58.0 (17 MB, bundled offline) in a `WKWebView` pane. `scripts/spike-measure.sh 3` launches the Debug app 3 times with the pane closed and 3 times with it open on a test copy of tim3's `AppModel.swift` (24 KB) in a temporary git repo. Measured 2026-12-07 on an Apple Silicon Mac.
- Pane closed: launch to window 357–377 ms; app memory at the window 29.4–29.6 MB.
- Pane open: launch to window 368–383 ms, so a closed pane costs nothing at launch. Pane open to editor ready 582–699 ms. App memory after 44.7–50.6 MB, plus 228–233 MB in the three WebKit processes the pane starts (WebContent about 200 MB, GPU about 27 MB, Networking about 5 MB). Switching to the diff against `git HEAD`: 119–181 ms.
- Typing: a synthetic keystroke (Monaco's own `type` command) is on screen in the next frame: median 13 ms, p95 14 ms, against an idle frame median of 13 ms. Real key events also pass through AppKit and WebKit's process hop, which this does not measure.
- Recommendation: Monaco. It is fast enough and gives VS Code's editor and diff view. Its cost is about 230 MB of WebKit memory while the pane is open, so the real pane should release its web view when it closes. Choosing it changes BRIEF.md's stack decision, which rules out web rendering.
- Decision (2026-12-07): ship without the editor. Editor work happens on its own branch until it is ready.
- Decision (2026-12-08): the spike is a proof of concept, not the base for the real editor. The real editor starts fresh from `main`.

## D23. A click shows a session; Resume starts it (v4.1, T26)

- A click must not start a session that isn't running. A click selects it. The canvas then shows the "Not running" screen with a recap and the Resume button. Resume, or Return in the sidebar, runs `claude --resume`. The switcher and ⌘1–9 also only show a session. A switcher pick of an archived session unarchives it, so its row is visible; Resume unarchives too.
- The recap is read from the session file's tail, off the main thread, when the screen shows: Claude Code's latest recap (a `system` line with subtype `away_summary`, written when recaps are on in Claude Code's `/config`; its trailing "(turn off recaps in /config)" hint is cut), the latest `last-prompt` line, and Claude's latest reply text (an `assistant` line with a text block, not a subagent's). Checked on 59 recent real session files: 39 hold an `away_summary` line, 155–292 characters long. tim3 only reads; nothing is generated or sent anywhere.

## D24. The list sorts by the last message (v4.1, T25)

- Close Terminal moved the session to the top of its folder. Cause: sessions sorted by the file's modification time, and Claude Code appends lines such as `cost-state`, `session-owner`, and `permission-mode` without any new message, for example when it exits. Checked on 40 recent real session files: every `user` and `assistant` line has a `timestamp`; those metadata lines have none.
- A session's time is now the `timestamp` of its last `user` or `assistant` line, skipping `isMeta` and subagent lines, read from the file's tail. A file with no such line falls back to its modification time. Opening a session no longer moves it either.
- The stand-in `claude` now writes a metadata line when it resumes and when it exits, as Claude Code does.

## D25. The Pinned section always shows (v4.1, T27; replaces the drop zone in D21)

- The Pinned section appearing at drag start shifted the whole list. The Pinned header now always shows. With nothing pinned, it holds one dimmed row, "Drag sessions here to pin them", which is the drop target. The drag-state tracking (`onDropSessionUpdated`) is gone.

## D26. Help and version (v4.1, T28, T29)

- Help > tim3 Help (⌘?) opens a "tim3 Help" window: topics with short items, then a keyboard shortcut table. The content lives in `tim3/Help/HelpView.swift` (`HelpContent`). Every change a user can see updates it in the same commit (CODE_STANDARDS.md rule 10).
- Closing the main window closes the Help window too, so closing the main window still quits tim3 (D10).
- The version is `MARKETING_VERSION` in the project, and About shows "Version X.Y.Z (N)". Versions and build numbers follow D29.

## D27. Select many sessions and act on them at once (v4.2, T30)

- Batch pin, archive, and the other session actions, because archiving a long list of old sessions one by one is slow.
- The Mac pattern, not a separate mode (Apple's Mac User Guide, "Select items"): ⌘-click adds or removes a row, ⇧-click selects every visible row from the anchor (the last row clicked) to the clicked row and keeps the rows added before the anchor. A plain click, the arrow keys, ⌘P, and ⌘1–9 select one row again.
- ⌘-click and ⇧-click change only the highlighted rows. The canvas keeps showing the session it showed, so selecting rows never switches terminals or clears a new reply dot.
- One rule for acting: an action on a highlighted row acts on every visible highlighted row; an action on any other row acts on that row only. This covers the context menu, the hover buttons, and a drag. Each action takes only the rows it applies to, and the label says how many: "Pin 12 Sessions", "Archive 14 Sessions" (running rows are skipped), "Close 3 Terminals". Closing several terminals asks once. After an action, the selection goes back to the shown row.
- The batch menu has no Rename…, Reset Name, or Copy Session ID.
- A drag carries the dragged row's session id only. The drop handler sees that the id is part of the selection and acts on the whole selection. The drag preview says "N Sessions".
- The sidebar is a custom `ScrollView` and `LazyVStack`, not a `List`, and SwiftUI's `contextMenu(forSelectionType:)` works only in `List` and `Table`. tim3 reads the modifier keys on a click (`NSEvent.modifierFlags`). The selection logic is `RowSelection` in Tim3Core, with unit tests.

## D28. Each folder ends in an Archived row (v4.2, T31; replaces View > Show Archived Sessions from D15)

- Archived sessions felt like they disappeared. The common pattern says "you have hidden some, and you can find them again".
- Precedents: Google Tasks and Microsoft To Do keep done tasks in a collapsible "Completed" section at the end of each list, and Google Tasks shows a count ("Completed (12)"). Apple Reminders on the Mac shows the count of completed reminders at the top of each list.
- Each folder with archived sessions ends in a dimmed "Archived (N)" row, collapsed by default. A click shows that folder's archived sessions below it, with dimmed titles. tim3 remembers which folders show their archived sessions (`expandedArchives` in `tim3.json`).
- A folder whose sessions are all archived still shows, with only its Archived row. Such folders sort after the others.
- View > Show Archived Sessions is gone, and so is its setting. "All sessions are archived" is gone too, because the folders stay.
- Archiving the session the canvas shows clears the selection, as before.

## D29. Versions, releases, and updates (0.1.0)

- Semantic versioning. While tim3 is in beta (0.x), a minor version adds features and a patch version only fixes bugs. 1.0.0 comes when tim3 is called stable. The first public release is 0.1.0; the build rounds before it (v1 to v4.2) were never released.
- The build number is the commit count on `main` (`scripts/install.sh`, `scripts/release.sh`). Sparkle compares build numbers, not version names, so `main`'s history is never rewritten after it is pushed.
- `CHANGELOG.md` has one section per release, headed `## X.Y.Z`. That section is the GitHub Release's notes and the update prompt's "what's new".
- `scripts/release.sh X.Y.Z` runs from a clean `main`: it sets `MARKETING_VERSION`, commits, builds Release, zips the app, signs the zip with Sparkle's `sign_update`, tags `vX.Y.Z`, pushes, and creates the GitHub Release with the zip. Then it adds the release to `appcast.xml` and pushes again. The feed changes last, so it never points at a download that does not exist yet.
- Updates: Sparkle 2.10.1 (Swift Package Manager). `SUFeedURL` is `appcast.xml` on `main` through `raw.githubusercontent.com`; the zips are GitHub Release assets. So no other hosting is needed. Sparkle checks every two hours (`SUEnableAutomaticChecks`, `SUScheduledCheckInterval` 7200; Sparkle's minimum is one hour) and shows the release notes (markdown) before it updates. tim3 > Check for Updates… checks now. Sparkle's system profile is off by default, so a check sends nothing about the user's sessions.
- Sparkle verifies each update with an EdDSA signature. The private key is in the maintainer's login Keychain, with a backup kept outside the repository; the public key is `SUPublicEDKey` in `tim3/Info.plist`. Without the private key, released copies cannot accept updates.
- Only builds with the release bundle ID start the updater. Dev and test builds never check (D16).
- Signing: releases are ad-hoc signed, with no Apple Developer ID. The first open of a downloaded copy needs the download mark removed: the README gives `xattr -dr com.apple.quarantine` first, because tim3's users are developers, and System Settings > Privacy & Security > Open Anyway as the way without Terminal. Developer ID signing was considered and declined for now (2026-12-15). An ad-hoc identity changes with each build, so macOS may ask again for folder access (for example, Documents) after an update. Developer ID signing and notarization would remove both and can come later without changing the rest.
- Licenses: tim3 is MIT. `tim3/Resources/Licenses.txt` (Help > Licenses) holds tim3's license and the licenses of the code and data the app includes: Ghostty and the libraries and fonts libghostty links, Ghostty's themes, the Zig standard library, and Sparkle. `scripts/make-licenses.sh` builds it from `vendor-build/`, the Sparkle package, and `scripts/licenses/`. Run it again when Ghostty or Sparkle changes.

## D30. Bundle ID (0.1.0)

- `io.github.timothy-johnston.tim3`: reverse DNS of a domain the maintainer controls (GitHub Pages), as Apple asks. The earlier `dev.tim3.app` used a domain nobody on the project owns. Dev builds add `.dev`; the UI test runner is `io.github.timothy-johnston.tim3.uitests`.
- The support folders keep their names (`tim3`, `tim3-dev`), so settings carry over from builds with the earlier ID.
- `os.Logger` uses the bundle ID as its subsystem.

## D31. Stop Session (after 0.1.0)

- "Close Terminal" left users unsure what happens to the Claude Code session. The rest of the app speaks in sessions ("Not running", "Resume"), so the action is now **Stop Session** everywhere: the context menu, the hover button (`stop.circle`), File > Stop Session (⌘W), and "Stop N Sessions" for a selection. It does what Close Terminal did.
- A session that isn't running has **Resume** at the top of its context menu, so the menu shows one of the pair.
- The question explains the result and the way back: "Claude Code quits and its terminal closes. The session stays in the list, and Resume picks it up again." It shows only while a process other than the shell runs, as before. Its **Don't ask again** checkbox (the standard `NSAlert` suppression button) sets `asksBeforeStopping` to false in `tim3.json`; it takes effect only when the user confirms.
- No toast: after a stop, the canvas already shows "Not running" with the Resume button.
- **Stop and Archive** in the context menu does both steps for a session the user is done with. It uses the same question, worded for archiving, and the same Don't ask again setting. It is in menus only: a third hover button on a running row would crowd it. It skips rows that are already archived.
- No separate "End Claude Code session" action that keeps the shell. Typing `/exit` already does that. For tim3 to do it, it would have to type into Claude Code's prompt or signal its process, which could wipe out a half-typed prompt. Help names `/exit` instead.

## D32. Choose the Claude Code folder (after 0.1.0)

- tim3 reads `CLAUDE_CONFIG_DIR` from its own environment, else `~/.claude`. An app opened from Finder or the Dock does not get variables set in `.zshrc`, so a user who sets `CLAUDE_CONFIG_DIR` there saw an empty or wrong sidebar, while `claude` in tim3's login shells used their folder.
- File > Choose Claude Code Folder… picks the folder tim3 reads. It is saved as `claudeFolder` in `tim3.json` and wins over `CLAUDE_CONFIG_DIR` and `~/.claude`. Use Default Claude Code Folder removes it. Choosing the default folder saves nothing. The session index and the folder watcher restart on the new folder; running terminals keep running.
- No question at first launch: most users keep `~/.claude`. When the folder has no sessions, the empty sidebar names the folder in use and offers the same chooser.
- The choice changes only where tim3 reads. tim3 never sets `CLAUDE_CONFIG_DIR` for `claude` (BRIEF.md guardrail), so the user's shell config decides where `claude` saves.
- Not detected from the login shell: running the user's interactive shell in the background to read the variable is slow and can print or prompt.

## D33. Full screen hides the toolbar (after 0.1.0)

- In full screen with the menu bar hidden, macOS 26 draws the toolbar as its own strip. The sidebar's panel then starts below the strip, and the strip shows a separate rounded cap above it, so the sidebar looks cut off from its toolbar. The Session Files pane shows a smaller seam. When the menu bar shows, the toolbar and panels join.
- `windowToolbarFullScreenVisibility(.onHover)`: in full screen the toolbar hides and comes back with the menu bar when the pointer reaches the top of the screen. The terminal and the Session Files pane get the whole height, and the sidebar is one panel.
- Not `.windowToolbarStyle(.unified)`: it joins the sidebar but not the Session Files pane, and it makes the toolbar about 14 pt taller in a normal window.
- Every toolbar button has a menu item (File > New Session, View > Hide Sidebar, View > Appearance, View > Show Session Files), so nothing is out of reach while the toolbar hides.
- The sidebar panel keeps the toolbar's height free above it, where the toolbar appears. That gap is the system layout.

## D34. Working spinner and the stop signal (after 0.1.0; adds a trigger to D20)

- With D20 alone, a green dot looked the same while Claude worked and while it waited for you, and a permission prompt or a question got no dot. The user had to show each session to see whose turn it was.
- Claude Code reports its busy state to the terminal with the ConEmu progress sequence: `OSC 9;4;3` (indeterminate) while it works, sent again about every 5 seconds, and `OSC 9;4;0` (remove) when it stops. It stops for a finished reply, a permission prompt, and an interrupt. libghostty passes the sequence to the app as `GHOSTTY_ACTION_PROGRESS_REPORT`. Checked in Claude Code 2.1.340 with a scratch config folder and a local stand-in for the API, so no real session or request was involved. The refresh went on through a 24-second tool run. A resumed session sends no busy state at start.
- tim3 reads the sequence as Ghostty.app does: any state but remove is busy, and busy ends 15 seconds after the last report (`SurfaceView_AppKit.swift`). Reading terminal output adds nothing to the session, as with the D11 bell and notifications.
- While busy, the row shows a spinner. When busy ends and the terminal is not in view, the row gets the D20 dot. The session-file reply stays as a second trigger, so the dot still works when Claude Code's "Terminal progress bar" setting is off.
- Not the title mark (Claude Code spins a glyph before the title while it works): reading it means matching Claude Code's glyphs. Not the "Claude needs your permission" notification: it comes about 6 seconds later and only for permission prompts.

## D35. Title brightness shows running; the green dot shows only a new reply (after 0.1.0; changes D20)

- Before, a green dot marked a running terminal and an accent dot marked a new reply. Two dots in two colors read as two kinds of notification, and the green one looked like "something new here".
- Now the title says whether a session runs: `textPrimary` when its terminal runs, `textSecondary` when it doesn't, `textTertiary` when archived. The only dot is the new reply dot, in the green the running dot used. The working spinner (D34) stays.
- Dim, not bold: bold already means unread, as in Mail and Slack, and tim3 uses it with the new reply dot. A dimmed entry for something that isn't running follows browsers that fade sleeping tabs, such as Microsoft Edge.
- `textSecondary` keeps a stopped title readable: 5.5:1 (light) and 5.8:1 (dark) on `sidebar`, 4.9:1 and 4.3:1 on `rowSelected`. Archived titles stay dimmer, in their own collapsed section (D28).

## D36. A rename also renames the session in Claude Code (after 0.1.0; changes BRIEF.md's no-write rule)

- Before, a tim3 name lived only in `tim3.json`, so Claude Code's `/resume` list still showed the old title.
- The guardrail protects Claude's context, not the bytes of its files. Now a rename appends `{"customTitle":…,"sessionId":…,"type":"custom-title"}` to the session file, the line Claude Code's `/rename` writes. The title order in D3 already reads it.
- Checked on Claude Code 2.1.347 with a scratch config folder and a local stand-in for the API, so no real session or request was involved:
  - No request to the model held the name: not on the next turn, not after a resume, and not in a 1 MB session.
  - A name added while Claude runs stays. As the file grows, Claude writes its title again at the end, and it writes the new name, not the old one.
  - `claude --resume` lists the session by the new name.
  - Claude Code's own `/rename` also adds a hidden user message, "The user named this session …", which does reach the model. tim3 adds only the title line.
- The write opens the file with `O_APPEND` and never creates it, and puts the whole line in one `write` call, so the line lands at the end even if Claude appended a moment before. If the file doesn't end with a newline, the line starts with one. It runs off the main thread.
- The new name shows at once; the index then reads it from the file. If the write fails, the old name stays and an alert says why.
- Names saved in `tim3.json` before this stay and still win. Renaming such a session writes the new name to Claude Code and drops the old one from `tim3.json`. Reset Name and an empty name remove only such an old name.

