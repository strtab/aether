# Task 9 design: aliases, IPC run, script commands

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
