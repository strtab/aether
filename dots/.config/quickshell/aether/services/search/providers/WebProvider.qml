import qs.modules.common
import qs.modules.common.models
import qs.services
import qs.services.search
import QtQuick

// Web search row. Port of Vicinae's idea (src/builtins/root/root-search-model.cpp,
// GPL-3.0): the web search row is its own section that the engine merges into
// the result list, instead of being inlined in the search model.
SearchProvider {
  id: webProvider

  providerId: "web"
  prefix: Config.options.search.prefix.webSearch

  function query(q) {
    // Build into a local first: reading `results` back after assigning it
    // inside the facade's results binding would register a dependency the
    // assignment invalidates -> V4 "Binding loop detected".
    const r = [LauncherSearch.makeResult({
      key: "web",
      name: q,
      verb: Translation.tr("Search"),
      type: Translation.tr("Web search"),
      comment: Translation.tr("Search the Web"),
      iconName: 'travel_explore',
      iconType: LauncherSearchResult.IconType.Material,
      execute: () => {
        Qt.openUrlExternally(Config.options.search.engineBaseUrl + encodeURIComponent(q));
      }
    })];
    results = r;
    return r;
  }
}