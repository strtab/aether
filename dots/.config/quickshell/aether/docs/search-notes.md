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

- `SearchWidget` assigns 15 items immediately, then the full list after 200 ms. (task 2)

# Aliases, IPC, script commands

For review. One task per session (SEARCH_TASKS.md rule 1); this covers task 9 only.

## Scope

Three parts, all wired through existing singletons:

1. `search.aliases` — free-form alias -> result-key map in `Config.qml`.
2. IPC `run(commandId)` — `qs -c aether ipc call search run <commandId>` executes a result by key or alias without opening the panel.
3. Script commands — an executable in `~/.config/aether/actions/` plus an optional sibling manifest `<name>.manifest.json` supplying metadata.

## 1. search.aliases

`modules/common/Config.qml`, inside the `search` JsonObject:

```qml
// Free-form alias -> result key map, resolved by LauncherSearch.run().
// Example: { "ff": "apps:firefox" }
property var aliases: ({})
```

- Consumer: `LauncherSearch.run()` only. Exact alias match, no prefix matching.
- JsonAdapter has a `QVariant` branch (mirror master `src/io/jsonadapter.cpp:168`: JSON object -> QVariantMap -> QJSValue -> var property), so a `property var` map should round-trip. **Verify live** that aliases survive a config.json rewrite after any settings change.
- No new file, no extra watcher: the existing config FileView covers it.

## 2. IPC run(commandId)

`modules/search/Search.qml`, existing `IpcHandler { target: "search" }`:

```qml
function run(commandId: string) {
  LauncherSearch.run(commandId);
}
```

- IpcHandler supports string arguments (max 10; string slots in `src/io/ipchandler.cpp`), so `qs -c aether ipc call search run ff` works as-is.
- `services/LauncherSearch.qml` gains:

```qml
function run(commandId: string) {
  const aliases = Config.options.search.aliases ?? {};
  // hasOwnProperty so prototype names like "toString" are not resolved
  // (this QJSEngine build has no ES2022 Object.hasOwn)
  const key = Object.prototype.hasOwnProperty.call(aliases, commandId) ? aliases[commandId] : commandId;
  const result = _resultForKey(key);
  if (result == null) {
    console.warn(`LauncherSearch: unknown command key "${key}"`);
    return;
  }
  UsageStore?.record(key);
  // Close the panel the way a click would, then execute
  if (GlobalStates.searchOpen)
    GlobalStates.searchOpen = false;
  // result.execute(), not actions[0]: an app's actions are .desktop actions,
  // while execute() launches the app itself
  result.execute();
}

function _resultForKey(key) {
  // Live list first: the open panel may already hold this result,
  // carrying query-derived args
  const live = root.results.find(r => r.key === key);
  if (live != null)
    return live;
  if (key.startsWith("apps:")) {
    const entry = AppSearch.list.find(a => a.id === key.slice("apps:".length));
    return entry != null ? root.makeAppResult(entry) : null;
  }
  if (key.startsWith("actions:")) {
    const action = ActionSearch.allActions.find(a => a.action === key.slice("actions:".length));
    return action != null ? root.makeActionResult(action) : null;
  }
  return null;
}
```

- `UsageStore?.record(key)` on every run (guarded), matching the click path (SearchItem records on click, Ctrl+Enter records the secondary).
- The panel is closed by run() when open (matches the click path).
- AppSearch/ActionSearch need no import: same `services/` directory (ActionSearch already references Todo/Cliphist/Wallpapers the same way).

## 3. Script commands

### Manifest

Sibling file `<name>.manifest.json` next to the executable in `Directories.userActions`
(`~/.config/aether/actions/`). `<name>` = executable file name without extension = the
action name = the part after `actions:` in the result key.

```json
{
  "title": "Backup",
  "description": "Runs a full backup",
  "icon": "backup",
  "keywords": ["bkp", "restore"],
  "argument": "text",
  "output": "silent"
}
```

| Field         | Meaning                                                                        | Default when omitted              |
| ------------- | ------------------------------------------------------------------------------ | --------------------------------- |
| `title`       | Display name of the result                                                     | Executable base name              |
| `description` | Comment/subtitle                                                               | `Run` (makeActionResult fallback) |
| `icon`        | Material symbol name                                                           | `action_key`                      |
| `keywords`    | Extra fuzzy-match terms                                                        | `[]`                              |
| `argument`    | `"text"` passes the rest of the query as argv, `"none"` runs without arguments | `"text"` (old behaviour)          |
| `output`      | `"silent"` drops stdout, `"toast"` pipes stdout into `notify-send`             | `"silent"`                        |

- Title changes the display name and joins the fuzzy match string; keywords add more match terms.
- A script without a manifest keeps the old behaviour exactly: args passed, silent. Existing user scripts keep working (task requirement).

### Loading (services/ActionSearch.qml)

- `property var manifests: ({})` — base name -> parsed manifest (`null` = none/invalid).
- `manifestFiles` — file names from `userActionsFolder` ending in `.manifest.json`.
- `Instantiator { model: manifestFiles; delegate: FileView { ... } }` (`import QtQml.Models` — the pattern MprisController uses under a Singleton) — one FileView per manifest with `required property var modelData`, `watchChanges: true`, `JSON.parse` in `onLoaded` with try/catch (invalid -> `console.warn` + treat as none), `onLoadFailed(FileNotFound)` -> null. Manifest key = `modelData.replace(/\.manifest\.json$/, "")`.
- `Component.onDestruction` in the delegate -> `_removeManifest(name)` copies the map, `delete`s the key, reassigns. (`Instantiator.onObjectRemoved` was tried first but `object.modelData` is already torn down there — `Component.onDestruction` keeps `modelData` alive, the same place MprisController does its cleanup.)
- `_setManifest(name, manifest)` copies the map, sets the key, reassigns -> triggers the `userActions` rebuild.
- The `userActions` builder skips `*.manifest.json` files (metadata, not commands) and merges `manifests[name]` into each action object: `title`, `iconName`, `keywords`, `comment`.

### Execution

```js
execute: (args) => {
  const argv = [path, ...(argument === "text" && args ? args.split(" ") : [])];
  if (output === "toast") {
    // stdout -> notification; title, path and args are separate argv elements,
    // nothing is concatenated into the shell (SEARCH_TASKS rule 6)
    Quickshell.execDetached([
      "sh",
      "-c",
      'T="$1"; P="$2"; shift 2; out=$("$P" "$@"); if [ -n "$out" ]; then notify-send -- "$T" "$out"; fi',
      "sh",
      title,
      path,
      ...(argument === "text" && args ? args.split(" ") : []),
    ]);
  } else {
    Quickshell.execDetached(argv);
  }
};
```

- The toast uses `sh -c` with argv elements (same pattern as ShellProvider's `command -v`), so a running script is never restarted mid-flight and every value is quoted by the shell, not by us.
- Empty stdout -> no notification.

### Matching and display

- `_rebuildCache`: prepared string becomes `` `${a.action} ${a.title ?? ""} ${(a.keywords ?? []).join(" ")}` `` — title and keywords join fuzzy matching. SearchInputField autocomplete and Tab completion both read `res.name` (the title); Tab inserts that title back into the query, which matches via the title in the match string — consistent when title != action.
- `makeActionResult`: `name: entry.title ?? entry.action` — the key stays `actions:<name>`.
- `comment: entry.comment ?? entry.verb ?? tr("Run")` already falls back, so a manifest without `description` renders as before.

## 4. Vicinae comparison (rule 9)

Read: `lib/script-command/script-command.hpp` + `src/script-command.cpp`,
`server/src/script/script-scanner.cpp`, `server/src/script/script-command-file.cpp`,
`server/src/script/script-process.hpp`,
`server/src/services/script-command/script-command-service.cpp`,
`server/src/root-item-manager/root-item-manager.hpp` (alias field).

- **Vicinae**: metadata lives in script header annotations; the executable prints JSON on stdout which Vicinae parses (output modes Full/Compact/Inline/Silent/Terminal; 15-min refresh timer; alias prefix-matching with shorter-alias-wins).
- **Ours (chosen)**: sidecar `<name>.manifest.json` file; plain executable; stdout dropped or toasted as plain text — no JSON stdout protocol.
- **Ideas taken**: alias -> entrypoint map (root-item-manager `setAlias`, but exact match only); manifests excluded from the command listing (analogous to script-scanner skipping dotfiles/templates); manifest keyed by base name.
- **Not taken**: JSON output protocol, refresh timer, needs-confirmation, dropdown/password arguments, terminal output mode.

## 5. Files changed

| File                          | Change                                                                                     |
| ----------------------------- | ------------------------------------------------------------------------------------------ |
| `modules/common/Config.qml`   | `search.aliases` var property                                                              |
| `modules/search/Search.qml`   | IPC `run(commandId)`                                                                       |
| `services/LauncherSearch.qml` | `run()`, `_resultForKey()`, `makeActionResult` title                                       |
| `services/ActionSearch.qml`   | manifests map, Instantiator manifest FileViews, userActions merge, title+keywords in cache |

## 6. Self-check (ponytail)

Live, after restart:

1. `testhello.sh` + `testhello.manifest.json` (title/icon/keywords) + alias `"hello": "actions:testhello"` in config.json.
2. `qs -c aether ipc call search run hello` -> script runs (toast or file marker).
3. `qs -c aether ipc call search run nope` -> warning in `qs log`, nothing runs.
4. Invalid manifest (broken JSON) -> warning in log, script still listed.
5. Change any setting -> config.json rewritten -> aliases still present (JsonAdapter var round-trip).
6. Panel open with `:testhello` -> result shows the manifest title.
7. Prototype-name guard: `run valueOf` (no such alias) warns unknown key instead of resolving the inherited method or crashing; `run toString` with "toString" as an own-key alias resolves it.
8. A script without a manifest still runs with args passed (old behaviour).
9. `run apps:<id>` launches the app itself (result.execute()), not a .desktop action.

## 7. Decisions and open points

Approved 2026-12-18 with these changes:

1. `run()` calls `result.execute()`, not `actions[0]` (an app's actions are .desktop actions).
2. Alias lookup uses `Object.prototype.hasOwnProperty.call(aliases, commandId)` (this QJSEngine build lacks ES2022 `Object.hasOwn`) so "toString"/"constructor" are not resolved.
3. Instantiator (not Repeater) for the manifest FileViews; `Component.onDestruction` in the delegate deletes the manifests key (`onObjectRemoved`'s `object.modelData` is torn down).
4. Title joins the prepared match string; SearchInputField autocomplete/Tab checked for title != action.
5. `run()` closes the panel when it is open.
6. Toast uses `notify-send -- "$T" "$out"`; `UsageStore?.record(key)` guards the call.

Kept from the original design:

- Metadata via sidecar manifest, not script header annotations or JSON stdout (Vicinae style).
- `search.aliases` maps alias -> result key, runnable without opening the panel.
- `argument` defaults to `"text"` even with a manifest, so existing scripts keep their argument behaviour.
