# Aether search: refactor toward a Raycast-style launcher

You are a coding agent working on Aether, a Quickshell (QML, Qt6) desktop shell for Hyprland.
Repository: `/home/user/Development/Nix/aether/dots/.config/quickshell/aether/`

## Quickshell source + search module input testing

- Quickshell 0.3.2 (rev 9b0f339b) source mirror: https://github.com/quickshell-mirror/quickshell (master branch). Raw file example: `https://raw.githubusercontent.com/quickshell-mirror/quickshell/master/src/core/scriptmodel.cpp`. The `outfoxx/quickshell` repo's tree API 404s for the pinned rev, use the mirror.
- Search module input/Enter behavior (`modules/search/`): typing goes to `SearchInputField.searchInput` only when the panel has focus; `wtype` otherwise lands in tmux. Enter in the input (`onAccepted`, SearchInputField.qml ~157) runs `firstItem.clicked()` -> first result's `entry.execute()` and closes the panel. Enter on a focused SearchItem delegate also triggers `clicked()` (Keys.onPressed). Esc/Backspace-on-empty handled by SearchWidget.
- Test recipe: `qs -c aether ipc call search open` (or toggle/close), ensure panel focused, `wtype "<query>"`, `wtype -k Return` to run the first result; `grim` + `tesseract` to check the screen, `qs log -c aether -t N` for logs.
- Test app on this system: Helium (browser). No Firefox installed, so use `helium` for app-mode queries.
- QML JS gotcha: object-literal spread (`{...obj}`) gives "Unexpected token" at parse in Quickshell's QJSEngine; use `Object.assign({}, defaults, props)`.

## Rules

1. Do exactly ONE task per session: the first unchecked one. Then tick it, report, and stop.
2. Read every file you are going to change before editing it. Never guess the contents of a file or the API of a type. Search the repository for an existing usage first.
3. Make targeted edits. Do not rewrite whole files unless the task says so.
4. Do not change behavior or visuals that the task does not mention.
5. Style: 2-space indent, comments only in English, no emoji, user-facing strings through `Translation.tr()`, settings through `Config.options.*`.
6. Never build a shell command by concatenating user input. Pass it as a separate argv element.
7. After editing, run or reload the shell and read the log. Open the launcher with `qs -p <repo> ipc call search toggle`. Fix all new warnings from the files you touched.
8. If a task contradicts what you find in the code, stop and explain. Do not work around it silently.
9. Before a task that has a "Reference" line, read those Vicinae files (see below) and state in the report which idea you took.

Report format: files changed, what and why (3-6 lines), what the user must check by hand.

## Reference: Vicinae

A read-only clone of the Vicinae launcher is in `/home/user/Development/vicinae`. All reference paths below are relative to `/home/user/Development/vicinae/src/`.

- It is C++ (business logic) + QML (presentation). Aether has no C++: port the design and the algorithms into QML singletons and `.js` files. Do not copy C++ bridge classes, its QML imports, theme or components.
- This file wins over Vicinae: keep our result contract, formulas and task scope.
- Do not read the whole repository. Open the listed files, then use `rg` for specific symbols. Large files: read only the relevant functions.
- Never edit, build or commit anything there.
- Vicinae is GPL-3.0. If you port code (not just an idea), add a header comment with the source path and license, and mention it in the report.
- If a listed path does not exist, find it with `rg --files | rg <name>` and report the difference.

## Current code

- `services/LauncherSearch.qml`: holds `query`, `mode`, and a `results` binding that creates `LauncherSearchResult` objects for every mode.
- `modules/search/`: `Search.qml` (window, IPC), `SearchWidget.qml` (list), `SearchInputField.qml` (prefixes, autocomplete), `SearchItem.qml` (row).

Verify these paths before relying on them.

## Target architecture

```
services/search/
  SearchProvider.qml   # Scope base: providerId, prefix, results, loading, query(), cancel()
  SearchEngine.qml     # singleton: routing, merging, ranking
  UsageStore.qml       # singleton: frecency
  SearchNavigator.qml  # singleton: view stack
  providers/           # Apps, Actions, Clipboard, Math, Shell, Web, Script
```

`LauncherSearch` stays as a facade, so the UI and IPC keep working during the migration.

Result contract: a plain JS object that keeps the CURRENT field names of `LauncherSearchResult`, so the delegate needs minimal changes:
`key, name, comment, verb, type, iconName, iconType, fontType, rawValue, blurImage, execute, actions, match`

## TODO

### [x] A. Keyboard focus lost after close + reopen

After the search panel is closed (Esc or shortcut) and reopened, the input has
no keyboard focus: typing goes to the focused window instead of the panel.
Observed 2026-12-18 while testing task 8. Suspect: `Input.qml`'s internal Esc
handler sets `root.focus = false` imperatively, which breaks SearchInputField's
`focus: GlobalStates.searchOpen && ...` binding, so reopening never re-grabs
focus. Verify which write breaks the binding and fix (keep the binding alive or
re-focus explicitly on open).

### [x] 0. Study (no code changes)

Read the four files in `modules/search/`, `LauncherSearch.qml`, `LauncherSearchResult.qml`, `AppSearch`, `ActionSearch`, `Cliphist`, and the `search` block of `Config.qml`.
Write `docs/search-notes.md`: data flow, every property `SearchItem` reads from `entry`, what `ActionSearch` loads from `Directories.userActions`.
Done when: the notes exist and list every consumer of `LauncherSearch`.

### [x] 1. Fix bugs in LauncherSearch.qml

- `typeProc` runs `sh -c "type ${expression}"` on each keystroke, so `a;cmd` or `$(cmd)` gets executed. Use `["sh", "-c", 'command -v -- "$1"', "sh", word]`.
- Web mode uses `p.engineBaseUrl`, but `p` is `search.prefix`. Use `Config.options.search.engineBaseUrl`.
- Wrap the web query in `encodeURIComponent` in both places.
- Terminal launches (apps, app actions, sudo) pass the whole command as one quoted word. Pass argv to the terminal with `-e`; for typed shell input use `-e sh -c <query>`.
- Clear `mathResult`, `typeResult`, `commandExsists` when the query changes, so stale values are not shown.

Done when: typing `$(touch /tmp/pwned)` in shell mode creates no file, web search opens a valid URL for `a & b`, a terminal app with arguments starts.

### [x] 2. Fix list updates in SearchWidget.qml

`onResultsChanged` assigns 15 items, then `debounceTimer` assigns the full list 200 ms later. Assign `LauncherSearch.results` once. Remove `debounceTimer`, `typingDebounceInterval`, `typingResultLimit`.
Done when: the list does not change a moment after typing stops.

### [x] 3. Plain JS results with stable keys

Replace `resultComp.createObject` with JS objects (nested `actions` too). Remove the manual `destroy()` logic and `internal.store`. Keep `LauncherSearchResult` only for its enums. If `SearchItem` types `entry` as `LauncherSearchResult`, change it to `var`.
Keys: `apps:<id>`, `actions:<name>`, `clip:<entry id>`, `math`, `shell`, `web`.
Add a `makeResult(props)` factory that sets every property of `LauncherSearchResult` to the same default as the QML file (see `docs/search-notes.md`, "`key` and ScriptModel today"), plus `key` and `match`. Callers pass only the fields they set; the factory fills the rest, so `SearchItem` never sees `undefined` where it expects a default (`shown`, `actions`, `blurImage`, ...).
Done when: all modes look as before, and the math, shell and web rows update while typing. If a row does not update, include the query in its key.

### [x] 4. Provider base, engine, AppsProvider

Create `SearchProvider.qml`, `SearchEngine.qml`, `providers/AppsProvider.qml`. The facade takes app results from the engine. Other modes stay as they are.
Reference: `server/src/services/root-item-manager/root-item-manager.hpp`, `typed-root-provider.hpp` in the same directory, `server/src/root-search/apps/app-root-provider.cpp`.
Done when: app search in default and app mode is unchanged.

### [x] 5. Move the remaining providers, one per session

- [x] 5a. Actions
- [x] 5b. Clipboard (keep the image blur logic and `clipboardMaxResults`). Reference: `server/src/builtins/clipboard/history/`
- [x] 5c. Math (`qalc`). Reference: `server/src/services/calculator-service/`
- [x] 5d. Shell
- [x] 5e. Web, then delete the dead code in `LauncherSearch`. Reference for the fallback section: `server/src/builtins/root/root-search-model.cpp`

Async providers: restarting a running `Process` is not immediate. Store the pending query, set `running = false`, and start the pending one from `onExited`. Ignore output that belongs to an old query.

### [x] 6. Ranking and frecency

`score = match + 0.35 * f / (f + 3)`. If a source gives no score, use `match = 1 / (1 + index * 0.1)`.
`UsageStore`: `{ key: { f, last } }`, half-life 7 days, on use `f = f * 2^(-dt / halfLife) + 1`. Persist to `Directories.state/user/search-usage.json` with a debounced `FileView` write.
Also match the query converted from the Russian keyboard layout (ЙЦУКЕН to QWERTY).
Do not store usage for clipboard, math, shell or web.
Reference: `lib/fuzzy/include/fuzzy/weighted-fuzzy-scorer.hpp` (field weights: name above keywords), `server/src/services/root-item-manager/visit-tracker.cpp`. Keep our existing `Fuzzy`; do not port fzf.
Done when: a frequently launched app moves up after a restart of the shell, and `ашкуащч` finds Firefox.

### [x] 7. ActionPanel

`ActionPanel.qml`: Ctrl+K opens the actions of the selected result, with filtering, Up/Down, Enter, Esc. `actions[0]` is the primary one, Ctrl+Enter runs `actions[1]`. Keep Shift+Delete.
Reference: `server/src/ui/qml/actions/ActionPanelPopover.qml`, `ActionListPanel.qml` in the same directory, `server/src/ui/action-panel/action-panel-controller.cpp`.

### [x] 8. View stack

`SearchNavigator` with `push`/`pop`, and `ListPage`, `DetailPage`. Esc order: close panel, clear query, pop, close window. Backspace on empty input pops.
Reference: `server/src/navigation-controller.hpp` and `.cpp`, `server/src/ui/qml/views/DetailListView.qml`, `server/src/ui/qml/detail/DetailPanel.qml`.

### [x] 9. Aliases, IPC, script commands

`search.aliases` in Config, IPC `run(commandId)`, script commands (manifest + executable printing JSON). Check task 0 notes first: `Directories.userActions` may already be in use, and existing user scripts must keep working.
Reference: `server/src/script/script-command-file.cpp`, `script-scanner.cpp`, `server/src/services/script-command/`. Vicinae reads metadata from script headers: report how that differs from our manifest before implementing, and let the user choose.

### [ ] 10. macOS (Raycast-like) style, one subtask per session

- Colors, fonts, radius, animation come only from Appearance.qml. Never add hex values.
- Hierarchy comes from text opacity and spacing, not borders or accent fills.
- Spacing grid: 4px. Window padding 8px, row padding 10px.
- Concentric radii: inner radius = outer radius - padding.
- Motion: short fades on hover and selection; the window never resizes while typing.
- Do not invent QML properties. Check existing usage in modules/common/widgets.

- [x] 10a. Window: fixed size, translucent surface, 1px `colHairline` border, radius `rounding.large`. Compositor blur via a Hyprland layer rule for this window's namespace.
- [x] 10b. Search bar: large borderless input, muted placeholder, no separator below, hint with keycap on the right.
- [ ] 10c. Rows: 1 line, about 36px: icon 20px, name, muted subtitle, optional alias chip and keycaps, type label aligned right. Selection is a soft rounded fill inset from the window edges.
- [ ] 10d. Muted non-selectable section headers: Favourites, Suggestions, Results, Fallback.
- [ ] 10e. Floating footer pill at bottom right over the list: primary action + Enter, "Actions" + Ctrl K. The list fades under it and has a bottom margin, so the last row stays reachable.
- [ ] 10f. ActionPanel: popover above the pill, same surface, keycaps on the right.

Done when: keyboard navigation is unchanged, light and dark themes are readable, the user approved a screenshot.
