pragma Singleton

import qs
import qs.services.search
import qs.modules.common
import qs.modules.common.models
import QtQuick
import Quickshell

Singleton {
  id: root

  property string query: ""
  property string mode: ""
  property int selectedIndex: 0
  // Result whose actions the ActionPanel lists; null = panel closed. UI state
  // kept here next to selectedIndex so input field, delegates and panel share one source.
  property var actionPanelEntry: null

  // Plain-JS result factory. Defaults mirror the QML defaults of
  // LauncherSearchResult.qml — keep both in sync. Callers pass only the
  // fields they set; the factory fills the rest, so SearchItem never sees
  // undefined where it expects a default.
  function makeResult(props) {
    // Object.assign instead of `...props`: the QML JS engine rejects object-literal spread
    const result = Object.assign({
      type: "",
      fontType: LauncherSearchResult.FontType.Normal,
      name: "",
      rawValue: "",
      iconName: "",
      iconType: LauncherSearchResult.IconType.None,
      verb: "",
      blurImage: false,
      execute: () => {
        print("Not implemented");
      },
      actions: [],
      id: "",
      // List section the row belongs to; see ListPage's section headers
      section: "",
      shown: true,
      comment: "",
      runInTerminal: false,
      genericName: "",
      keywords: [],
      category: "",
      key: "",
      match: root.query
    }, props);
    // Mirrors `category: type` of the QML type
    result.category = result.type;
    return result;
  }

  // Defined at singleton level — not recreated on every results recompute
  function makeAppResult(entry) {
    return root.makeResult({
      type: Translation.tr("App"),
      key: `apps:${entry.id ?? ""}`,
      id: entry.id ?? "",
      name: entry.name ?? "",
      iconName: entry.icon ?? "",
      iconType: LauncherSearchResult.IconType.System,
      verb: Translation.tr("Open"),
      execute: () => {
        if (!entry.runInTerminal)
          entry.execute();
        else
          // Pass argv directly to the terminal instead of building one quoted command word
          Quickshell.execDetached([Config.options.apps.terminal, "-e", ...entry.command]);
      },
      comment: entry.comment ?? "",
      runInTerminal: entry.runInTerminal ?? false,
      genericName: entry.genericName ?? "",
      keywords: entry.keywords ?? "",
      actions: (entry.actions ?? []).map(action => {
        return root.makeResult({
          name: action.name ?? "",
          key: `actions:${action.name ?? ""}`,
          // Desktop actions rarely carry icons; fall back to a Material symbol
          // instead of an empty System icon name (renders image-missing)
          iconName: action.icon || "open_in_new",
          iconType: action.icon ? LauncherSearchResult.IconType.System : LauncherSearchResult.IconType.Material,
          execute: () => {
            if (!action.runInTerminal)
              action.execute();
            else
              Quickshell.execDetached([Config.options.apps.terminal, "-e", ...action.command]);
          }
        });
      })
    });
  }

  function makeActionResult(entry) {
    return root.makeResult({
      // Manifest title changes the display name only; the key stays actions:<name>
      name: entry.title ?? entry.action,
      key: `actions:${entry.action}`,
      verb: entry.verb ?? Translation.tr("Run"),
      type: Translation.tr("Action"),
      comment: entry.comment ?? entry.verb ?? Translation.tr("Run"),
      iconName: entry.iconName ?? 'action_key',
      iconType: entry.iconType ?? LauncherSearchResult.IconType.Material,
      execute: () => {
        entry.execute(root.query.split(" ").slice(1).join(" "));
      }
    });
  }

  // Resolve an alias or a result key and run it, e.g.
  // `qs -c aether ipc call search run ff`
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
    result.execute();
  }

  // Find a result by its key: the live list first (the open panel may carry
  // query-derived args), then built from the key itself
  function _resultForKey(key) {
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

  // Timer restart moved out of results binding to avoid side effects on every recompute
  function _maybeRestartNonAppTimer() {
    if (root.query === "" && root.mode === "") {
      nonAppResultsTimer.stop();
      return;
    }
    const p = Config.options.search.prefix;
    const skip = root.mode === p.clipboard || root.mode === p.webSearch || root.mode === p.app;
    skip ? nonAppResultsTimer.stop() : nonAppResultsTimer.restart();
  }

  onQueryChanged: {
    // Drop async results of the previous query so stale values are not shown
    SearchEngine.clearMathResult();
    SearchEngine.clearShell();
    _maybeRestartNonAppTimer();
  }
  onModeChanged: _maybeRestartNonAppTimer()

  property list<var> results: {
    if (root.query === "" && root.mode === "")
      return [];
    return root._buildResults();
  }

  function _buildResults() {
    const p = Config.options.search.prefix;
    const startsWithNumber = /^\d/.test(root.query);
    const mathMode = root.mode === p.math;
    const appMode = root.mode === p.app;
    const shellMode = root.mode === p.shellCommand;
    const webMode = root.mode === p.webSearch;
    const clipMode = root.mode === p.clipboard;
    const actionMode = root.mode === p.action;
    const showFallbacks = p.showDefaultActionsWithoutPrefix;

    if (clipMode) {
      return SearchEngine.clipboardResults(root.query);
    }

    if (mathMode) {
      return [root.makeResult({
          key: "math",
          name: root.query === "" ? "0" : SearchEngine.mathResult,
          verb: Translation.tr("Copy"),
          comment: Translation.tr("Math result"),
          type: Translation.tr("Math result"),
          fontType: LauncherSearchResult.FontType.Monospace,
          iconType: LauncherSearchResult.IconType.None,
          execute: () => {
            Quickshell.clipboardText = SearchEngine.mathResult;
          }
        })];
    }

    if (appMode) {
      return SearchEngine.rank(SearchEngine.appResults(root.query));
    }

    if (actionMode) {
      return SearchEngine.rank(SearchEngine.actionResults(root.query));
    }

    if (shellMode) {
      return [root.makeResult({
          key: "shell",
          name: root.query ?? "",
          verb: SearchEngine.shellCommandExists ? Translation.tr("Run") : "",
          type: Translation.tr("Shell Command"),
          comment: root.query === "" ? "Command Path" : SearchEngine.shellCommandExists ? SearchEngine.shellTypeResult : Translation.tr("Command Not Found"),
          fontType: LauncherSearchResult.FontType.Monospace,
          iconType: LauncherSearchResult.IconType.None,
          execute: () => {
            if (root.query.startsWith("sudo"))
              Quickshell.execDetached([Config.options.apps.terminal, "-e", "sh", "-c", root.query]);
            else
              Quickshell.execDetached(["sh", "-c", root.query]);
          }
        })];
    }

    if (webMode) {
      return SearchEngine.webResults(root.query);
    }

    // Default mode
    let result = [];

    if (startsWithNumber) {
      result.push(root.makeResult({
        key: "math",
        name: SearchEngine.mathResult,
        verb: Translation.tr("Copy"),
        type: Translation.tr("Math result"),
        comment: Translation.tr("Math result"),
        fontType: LauncherSearchResult.FontType.Monospace,
        iconName: 'calculate',
        iconType: LauncherSearchResult.IconType.Material,
        execute: () => {
          Quickshell.clipboardText = SearchEngine.mathResult;
        }
      }));
    }

    result = result.concat(SearchEngine.appResults(root.query)); // Apps
    result = result.concat(SearchEngine.actionResults(root.query)); // Actions

    if (showFallbacks) {
      if (!startsWithNumber && SearchEngine.shellCommandExists) {
        result.push(root.makeResult({
          key: "shell",
          name: root.query,
          verb: Translation.tr("Run"),
          type: Translation.tr("Shell Command"),
          comment: SearchEngine.shellTypeResult,
          fontType: LauncherSearchResult.FontType.Monospace,
          iconName: 'terminal',
          iconType: LauncherSearchResult.IconType.Material,
          section: Translation.tr("Fallback"),
          execute: () => {
            if (root.query.startsWith("sudo"))
              Quickshell.execDetached([Config.options.apps.terminal, "-e", "sh", "-c", root.query]);
            else
              Quickshell.execDetached(["sh", "-c", root.query]);
          }
        }));
      }
      result = result.concat(SearchEngine.webResults(root.query).map(r => Object.assign(r, { section: Translation.tr("Fallback") })));
    }

    // Section tags for the list headers (10d): apps the user launched often
    // are Favourites, everything else is Results; fallbacks are tagged Fallback
    result = SearchEngine.rank(result);
    return result.map(r => {
      if (r.section === undefined)
        r.section = (r.key.startsWith("apps:") && UsageStore.bonus(r.key) > 0) ? Translation.tr("Favourites") : Translation.tr("Results");
      return r;
    });
  }

  Timer {
    id: nonAppResultsTimer
    interval: Config.options.search.nonAppResultDelay
    onTriggered: {
      const p = Config.options.search.prefix;
      const startsWithNumber = /^\d/.test(root.query);
      if (root.mode === p.math || startsWithNumber)
        SearchEngine.calculateExpression(root.query);
      // Skip type lookup for modes that don't need it
      if (root.query !== "" && root.mode !== p.clipboard && root.mode !== p.math && root.mode !== p.webSearch)
        SearchEngine.lookupCommand(root.query.split(" ")[0]);
    }
  }

}
