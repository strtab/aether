# Search notes

Study of the search subsystem: `modules/search/`, `services/LauncherSearch.qml`,
`LauncherSearchResult.qml` (actually lives in `modules/common/models/`),
`AppSearch`, `ActionSearch`, `Cliphist`, and the `search` block of `Config.qml`.

## Data flow

1. **Input.** User types into `SearchInputField.searchInput`.
   `onTextChanged` writes `LauncherSearch.query = text`.
   Prefix detection (`onSearchPrefixTypeChanged`): if a prefix char (`: > " = $ ?` from
   `Config.options.search.prefix.*`) is at the start of the text, `LauncherSearch.mode`
   is set to that char and the char is stripped from the input.
   Mode can also be set programmatically via `SearchWidget.setSearchingMode()` (used by
   `Search.qml` `toggleClipboard()` with the `"` prefix).
2. **Query/mode change in LauncherSearch.** `onQueryChanged`/`onModeChanged` call
   `_maybeRestartNonAppTimer()`, which restarts `nonAppResultsTimer`
   (debounce `Config.options.search.nonAppResultDelay`, default 30 ms), except in
   clipboard/web/app mode where it stops.
3. **Async lookups.** Timer fires `mathProc` (`qalc -t <expr>`, argv) when mode is math
   or query starts with a digit, and `typeProc` (`sh -c "type <first word>"`) when query
   is non-empty and mode is not clipboard/math/web. They write `mathResult`,
   `typeResult`, `commandExsists`, which re-trigger the `results` binding.
4. **`LauncherSearch.results`** (list<var>): empty when query and mode are both "".
   Otherwise it copies `internal.store.prevResults`, schedules `o.destroy()` via
   `Qt.callLater`, calls `_buildResults()` and stores the new list.
   `_buildResults()` dispatches on mode:
   - clipboard: `Cliphist.fuzzyQuery(query)`, sliced to `clipboardMaxResults` (40),
     each entry gets Copy/Delete actions, image entries blurred under "work safety"
     (`Config.options.workSafety` + network name / link keywords).
   - math: single row showing `mathResult`.
   - app: `AppSearch.fuzzyQuery(query)` -> `makeAppResult()` per entry.
   - action: `ActionSearch.fuzzyQuery(query)` -> `makeActionResult()` per action.
   - shell: single row; `verb`/`comment` from `commandExsists`/`typeResult`; execute
     runs via `sh -c` (terminal-wrapped when query starts with `sudo`).
   - web: single row; execute opens `p.engineBaseUrl + query` where `p =
Config.options.search.prefix` (BUG: `engineBaseUrl` lives on
     `Config.options.search`, not on `prefix`; default-mode web fallback reads it
     correctly).
   - default: math row if query starts with a digit, then apps, then actions, plus
     (when `showDefaultActionsWithoutPrefix`) shell row if `commandExsists` and web row.
5. **Results to UI.** `SearchWidget` listens to `onQueryChanged` (mirrors
   `LauncherSearch.query` into `searchingText`, gates `showResults` via
   `_resultsReady` + 10 ms `showResultsTimer`) and `onResultsChanged`:
   `resultModel.values = results.slice(0, 15)` immediately, then `debounceTimer`
   (200 ms) assigns the FULL list a moment later. `ScriptModel` with `objectProp: "key"`
   feeds `SearchItem { entry: modelData }`.
6. **Execution.** `SearchItem.onClicked`: `GlobalStates.searchOpen = false;
entry.execute()`. Shift+Delete runs the action named `Delete` from `entry.actions`.
   Enter triggers `clicked()` (also from `SearchInputField.onAccepted` on `appResults`).
7. **Window lifecycle.** `Search.qml`: `PanelWindow` visible on `GlobalStates.searchOpen`;
   on close it cancels the search (`LauncherSearch.query = ""` unless `dontAutoCancelSearch`),
   releases the focus grab. IPC target `search` (toggle/open/close/workspacesToggle/
   clipboardToggle/toggleReleaseInterrupt) and four `GlobalShortcut`s.

## Consumers of LauncherSearch

Verified with `grep -rnw --include='*.qml' --include='*.js' LauncherSearch .`
(word-boundary match; `-w` excludes `LauncherSearchResult` hits):

- `modules/search/SearchWidget.qml` — the only other consumer besides SearchInputField:
  - reads `query` + `mode` in `onQueryChanged` (mirror + `showResults` gate),
    `results` in `onResultsChanged` and `debounceTimer` (`.slice(0, 15)` / full list),
    and `results ?? []`.
  - writes `query` (`cancelSearch()`, `setSearchingText()`), `mode` + `query`
    (`setSearchingMode()`), `selectedIndex` (ListView `onCurrentIndexChanged`).
- `modules/search/SearchInputField.qml`:
  - reads `mode` (`onModeChanged` → `activeModeType`, Backspace-on-empty clears it),
    `results.length` / `results[0].name` (Tab completion),
    `results[LauncherSearch.selectedIndex]` `.name` / `.verb` (autocomplete suggestion).
  - writes `query` (`onTextChanged`, Ctrl+C, Tab), `mode` (prefix detection,
    Backspace-on-empty).

No other file references the `LauncherSearch` singleton (Search.qml drives it only
indirectly via `searchWidget.setSearchingText/Mode`). `LauncherSearchResult`
(in `modules/common/models/`, NOT `services/`) is additionally referenced by
SearchItem (types `entry` as it, reads its enums) and ActionSearch (`IconType` enum).

## Properties SearchItem reads from entry

From `entry` (`LauncherSearchResult`): `shown`, `type`, `name`, `iconType`, `iconName`,
`execute`, `fontType`, `verb`, `rawValue`, `blurImage`, `actions`, `comment`.

Full property list of `LauncherSearchResult.qml` (with QML defaults):
`type "", fontType FontType.Normal, name "", rawValue "", iconName "", iconType
IconType.None, verb "", blurImage false, execute (prints "Not implemented"), actions [],
id "", shown true, comment "", runInTerminal false, genericName "", keywords [],
category (= type)`. SearchItem ignores `id`, `runInTerminal`, `genericName`,
`keywords`, `category`. Note the SEARCH_TASKS result contract lists `key` and `match`
fields that do not exist yet.

## `key` and ScriptModel today

`LauncherSearchResult` has **no `key` property**. `SearchWidget` sets
`ScriptModel { objectProp: "key" }` anyway. In Quickshell 0.3.2 (`src/core/scriptmodel.cpp`,
rev 9b0f339), `comparisonValue` returns `value.property(cmpKey)` only when the value
`hasProperty(cmpKey)`, else it falls back to the value itself. So today every
comparison falls back to the wrapped QObject itself, and rows are matched by
**object identity**: each recompute creates fresh QObjects via `resultComp.createObject`,
nothing is ever equal to a previous row, and the whole ListView is torn down and
rebuilt on every results change. The `objectProp: "key"` setting is currently dead
code; only task 3 (plain JS objects with real `key`s) gives it meaning.

## What ActionSearch loads from Directories.userActions

- `Directories.userActions` = `<shellConfig>/actions` (`FileUtils.trimFileProtocol`,
  mkdir -p'd by Directories on startup).
- A `FolderListModel` over that directory (`showDirs: false, showHidden: false`).
- For each non-hidden file: `action` = filename minus extension, `iconName: "action_key"`
  (Material), `iconType: Material`, and `execute` execs the script directly (must be
  executable). Arguments are parsed as "query minus the first word" (the action name),
  split on spaces; a sibling `<name>.manifest.json` can override that via its `argument`
  field (`"text"` keeps the args, `"none"` passes nothing).
- `allActions` = `builtinActions.concat(userActions)`. Builtins: Dark/Light theme,
  Todo (adds task from args), Random Wallpaper, Change Wallpaper, Wipe Clipboard,
  Super paste (arg `NUM[i]`).
- `fuzzyQuery` scores against a Fuzzy-prepared cache rebuilt on `allActions` change;
  `prefixQuery` also exists (currently unused by LauncherSearch).

## Config search block (Config.qml, ~line 438)

`enable, collapsed, fontSize (20), nonAppResultDelay (30), engineBaseUrl
("https://www.google.com/search?q="), clipboardMaxResults (40), sloppy, contentAnimation,
blacklist (app ids/names), autocomplete.{enable,showBorder,showBackground},
prefix.{showDefaultActionsWithoutPrefix:true, action ":", app ">", clipboard '"', math "=",
shellCommand "$", webSearch "?"}, imageSearch.{imageSearchEngineBaseUrl, useCircleSelection}`.

## Known issues spotted (relevant to task 1+)

- ~~`typeProc` interpolates the first word into `sh -c "type ${expr}"` -> shell injection.~~ Fixed: `command -v -- "$1"` with the word as argv.
- ~~Web mode reads `p.engineBaseUrl` where `p` is `Config.options.search.prefix` -> undefined.~~ Fixed: `Config.options.search.engineBaseUrl`.
- ~~Web query is not URL-encoded.~~ Fixed: `encodeURIComponent` in both web rows.
- `SearchWidget` assigns 15 items immediately, then the full list after 200 ms. (task 2)
- ~~Terminal launch passes the whole command as one quoted word to `-e`.~~ Fixed: argv after `-e`; typed shell input via `-e sh -c <query>`.
- ~~`mathResult` / `typeResult` / `commandExsists` are not cleared on query change.~~ Fixed in `onQueryChanged`.
