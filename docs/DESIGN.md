# tim3 design system

Precedents: VS Code, Obsidian, Figma UI3, and T3 Code's layout. Compact, calm, dense side areas; one big quiet terminal canvas. When a choice is close, less is more.

## Principles

1. **The terminal is the product.** The canvas has no chrome of its own: no tab strip, no status bar, no borders. The canvas background always equals the terminal background, so switching sessions never flashes.
2. **Side areas are dense but calm.** 13 pt text, 24 pt rows, muted secondary text, no bright fills. Selection is a soft slate tint, not the accent color.
3. **Native first.** `NavigationSplitView`, the system toolbar, native context menus, native menus, SF Symbols. Custom drawing only where the precedents demand density the system list cannot give.
4. **Dark is slate.** Dark surfaces are blue-gray, never black or neutral gray.

## Layout

| Element | Value | Precedent |
|---|---|---|
| Sidebar width | default 260, min 200, max 420 pt | VS Code 300/170, T3 256/208 |
| Toolbar | unified compact (40 pt), no title text in the sidebar column; hidden in full screen until the pointer reaches the top (D33) | macOS 26 measured |
| Session row | 24 pt tall, 8 pt side inset, 5 pt corner radius | VS Code 22, Obsidian 25, macOS small 24 |
| Project header | 26 pt tall, 10 pt gap above each group after the first | VS Code section 22, T3 32 |
| Row title indent | 22 pt from the row's leading edge, in line with the header's folder name | T3 |
| Chevron | 9 pt SF Symbol `chevron.right`, rotates 90° when expanded, leading side | VS Code, Obsidian |
| Terminal padding | 12 pt horizontal, 8 pt vertical, balanced (Ghostty `window-padding-*`) | quiet canvas |

## Type

| Role | Font | Color |
|---|---|---|
| Row title | SF Pro 13 regular; 13 medium when selected | primary |
| Project header | SF Pro 12 semibold, folder name in its real case | secondary |
| Relative time | SF Pro 11 regular, monospaced digits, right aligned: `now`, `5m`, `3h`, `2d`, `Nov 12` | tertiary |
| Placeholder heading | SF Pro 15 semibold | primary |
| Placeholder body | SF Pro 13 regular | secondary |
| Terminal | Ghostty defaults (JetBrains Mono 13) unless the user's Ghostty config says otherwise | — |

## Color tokens

Defined once in `tim3/Design/Palette.swift` as dynamic colors. Hex values:

| Token | Light | Dark |
|---|---|---|
| `canvas` (terminal background in the tim3 theme) | `#FAFBFC` | `#1E2229` |
| `sidebar` (window background behind the sidebar) | `#F1F3F6` | `#191C22` |
| `divider` | `#E1E4E9` | `#2C313A` |
| `textPrimary` | `#1F2328` | `#D6DBE2` |
| `textSecondary` | `#5A6370` | `#8E97A5` |
| `textTertiary` | `#8B939E` | `#606977` |
| `rowHover` | black 4% | white 5% |
| `rowSelected` | `#E2E6EC` | `#2C3340` |
| `newReply` (new reply dot) | `#2F9E6E` | `#5CC59A` |

The system accent color stays for focus rings, the default button, and text selection.

## Terminal themes

- **tim3** (default): `tim3-light` and `tim3-dark` Ghostty theme files, chosen by tim3's appearance. Background is `canvas`, foreground is `textPrimary`, and the 16 ANSI colors are muted to suit slate. Any color or `theme` in the user's Ghostty config wins.
- **Curated**: four Ghostty themes from the bundled set, two dark and two light: `Catppuccin Mocha`, `TokyoNight`, `Catppuccin Latte`, `Rose Pine Dawn`.
- **Use my Ghostty config**: the user's config only.

## Components

- **Session row**: title (one line, truncated at the tail), relative time of the last message on the right (DECISIONS.md D24). The title is `textPrimary` while the session's terminal runs and `textSecondary` when it doesn't; an archived title is `textTertiary` (DECISIONS.md D35). The indent left of the title holds the working spinner or the new reply dot. Hover shows `rowHover`; selection shows `rowSelected`, on every selected row (DECISIONS.md D27).
- **Row actions** (DECISIONS.md D21): on hover, and on the selected row while the sidebar has focus, the relative time gives way to 20 pt plain icon buttons in `textSecondary`, each with a tooltip: `checkmark.circle` Mark as Read, `pin` Pin or `pin.slash` Unpin, `archivebox` Archive or `tray.and.arrow.up` Unarchive, `stop.circle` Stop Session. Only the actions that apply show. On a row that is part of a multi-selection, the buttons act on every selected row, and the tooltip says how many ("Archive 14 Sessions").
- **Working spinner**: a mini system `ProgressView` in the title indent while Claude works (DECISIONS.md D34). It wins over the new reply dot.
- **New reply dot**: a 7 pt `newReply` dot in the title indent when Claude stopped since you last looked (DECISIONS.md D20, D34), and the title turns semibold. When the folder is collapsed, the dot shows after the folder name.
- **Drag to pin**: a dragged session row drops on the Pinned section to pin, or on a folder header or unpinned row to unpin. The drop target shows `rowSelected`. Dragging a selected row moves every selected session; its preview is a `rowSelected` capsule with "N Sessions" in 13 pt medium.
- **Project header**: chevron, folder name, and on hover a `plus` button (new session in this folder) on the right. Full path in the tooltip.
- **Pinned section**: always first (DECISIONS.md D25). Its header looks like a project header with the name "Pinned" and no `plus` button. Pinned rows are session rows; their tooltip shows the folder (DECISIONS.md D15). With nothing pinned, one row-height line, "Drag sessions here to pin them", in 12 pt `textTertiary` at the title indent, is the drop target.
- **Archived row** (DECISIONS.md D28): the last row of a folder that has archived sessions, row height, a chevron at the dot indent, then "Archived (N)" in 12 pt `textTertiary`. Collapsed by default; a click shows that folder's archived sessions below it. An archived session row has its title in `textTertiary`. The same dimmed title marks archived results in the switcher.
- **Inline rename**: the row title becomes a text field in place. Return commits (the name goes to Claude Code too, DECISIONS.md D36), Escape cancels, an empty name removes a name saved only in tim3 before D36.
- **Empty sidebar** (no sessions in the Claude Code folder): centered under the Pinned section, "No sessions yet" in 13 pt `textSecondary`, then "tim3 reads sessions from ~/.claude." in 11 pt `textTertiary` with the folder in use, then a small Choose Claude Code Folder… button (DECISIONS.md D32).
- **Placeholder** (canvas, no running terminal): centered column, max width 480 pt, scrolls when the window is short. SF Symbol `terminal` 28 pt in `textTertiary`, heading, one line of body text, one bordered-prominent button. Two cases: no selection (New Session), and a selected session with no terminal (Resume). Under New Session, a 12 pt `textSecondary` line shows the default folder ("New sessions start in name", full path in the tooltip) with link-style Change… and Clear, or "New sessions ask for a folder." with Set Default Folder… (DECISIONS.md D19). A terminal whose shell exits is removed, so its session falls back to the Resume case. Under Resume, the recap (DECISIONS.md D23): up to three left-aligned sections, each a 12 pt semibold `textSecondary` label and 13 pt `textPrimary` selectable text: Recap (with its relative time in 11 pt `textTertiary`, at most 6 lines), Last Prompt (4 lines), Last Reply (8 lines). Sections with no data are left out; the full text is in the tooltip. The placeholder takes its light or dark text from the terminal background, so it stays readable on any theme.
- **Session switcher** (⌘P): a 560 pt panel at the top center of the window, under the toolbar, on `sidebar` with a `divider` border, 10 pt corners, and a soft shadow. A 42 pt search field with a `magnifyingglass` symbol, then up to 360 pt of 28 pt result rows: status dot, title, folder name in `textSecondary`, relative time in `textTertiary`. The highlighted row shows `rowSelected`. Up and Down move, Return shows the session (it does not start it), Escape or a click outside closes.
- **Session files pane** (DECISIONS.md D17): a native inspector on the right, default 300 pt, min 220, max 480. A sidebar-style list in up to three sections: Changed, Read, Other Changes. Each row: `doc` or `folder` symbol in `textSecondary`, file name in `textPrimary`, its folder (relative to the session folder, else `~`) in `textTertiary` truncated at the head, and on the right `N edits · 5m` (Changed) or `5m` (Read) in 11 pt `textTertiary`. The tooltip shows the full path. Double-click or Return opens. Empty states in `textSecondary`: "No session selected", "No session file yet", "Loading…", "No files yet".
- **Help window**: "tim3 Help", 620 by 720 pt, on `canvas`. A 20 pt semibold title, then topics: 15 pt semibold heading and 13 pt bulleted items with inline bold and code, then a Keyboard Shortcuts grid with keys in 13 pt monospaced `textSecondary`. Text is selectable.
- **Toolbar**: sidebar column has the system sidebar toggle and `square.and.pencil` (New Session). The detail column shows the session title and folder as window title and subtitle, and on the right one appearance button (`sun.max` / `moon`) that switches light and dark, then the session files button (`sidebar.trailing`). The terminal theme menu is not in the toolbar: it is the small easter egg in the View menu.

## Menus

- **File**: New Session (⌘N; "New Session…" when no default folder is set), New Session in Folder… (⇧⌘N), Set Default Folder…, Clear Default Folder, then Choose Claude Code Folder…, Use Default Claude Code Folder (only when a folder is chosen), then Stop Session (⌘W), Close Window (⇧⌘W). Closing the window quits tim3, after the quit question when a process runs.
- **View**: Appearance (System, Light, Dark), Terminal Theme (the theme list), Show Session Files (⌥⌘0, as in Xcode; Ghostty has no default binding for it), Show/Hide Sidebar (system).
- **Session files context menu**: Open, Open With (apps sorted by name), Reveal in Finder, Copy Path. It acts on every selected file.
- **Go**: Go to Session… (⌘P), then the running terminals by title, ⌘1 to ⌘9, in the order they were opened.
- **Session row context menu**: Resume (only when not running), then Mark as Read (only with the new reply dot), then Rename…, Reset Name (only with a name saved only in tim3, before D36), Copy Session ID, then Pin or Unpin, Archive (only when not running) or Unarchive, then Stop Session and Stop and Archive (only when running; Stop and Archive not on an archived row). On a row that is part of a multi-selection, the menu holds the batch actions instead, each with its count: Mark N as Read, Pin N Sessions, Unpin N Sessions, Archive N Sessions, Unarchive N Sessions, Stop N Sessions, Stop and Archive N Sessions. Stop and Archive is in menus only, not in the row's hover buttons.
- **Help**: tim3 Help (⌘?), in place of the system's "Help isn't available" item.
- **Project header context menu**: New Session Here, then Archive All Sessions and Unarchive All Sessions (each only when it has sessions to act on), then Reveal in Finder, Copy Path.

## Motion

- Row reordering and group changes animate with the default SwiftUI spring, 0.2 s.
- Chevron rotation 0.15 s ease-out.
- No other animation. Terminal switching is instant.
