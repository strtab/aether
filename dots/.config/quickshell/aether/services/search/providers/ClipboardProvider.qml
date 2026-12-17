import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.models
import qs.services
import qs.services.search

SearchProvider {
  id: clipboardProvider

  providerId: "clipboard"
  prefix: Config.options.search.prefix.clipboard

  // Work safety: blur image previews while connected to a sensitive network
  property bool workSafetyActive: {
    const enabled = Config.options.workSafety.enable.clipboard;
    const sensitiveNetwork = StringUtils.stringListContainsSubstring(Network.networkName.toLowerCase(), Config.options.workSafety.triggerCondition.networkNameKeywords);
    return enabled && sensitiveNetwork;
  }

  function containsUnsafeLink(entry) {
    if (entry == undefined)
      return false;
    return StringUtils.stringListContainsSubstring(entry.toLowerCase(), Config.options.workSafety.triggerCondition.linkKeywords);
  }

  function query(q) {
    // The result factory stays in the facade: LauncherSearch owns the result
    // contract during the migration.
    // Build into a local first: reading `results` back after assigning it
    // inside the facade's results binding registers a dependency that the
    // assignment itself invalidates -> V4 "Binding loop detected".
    const r = Cliphist.fuzzyQuery(q).slice(0, Config.options.search.clipboardMaxResults ?? 30).map((entry, i, arr) => {
      const mightBlur = Cliphist.entryIsImage(entry) && clipboardProvider.workSafetyActive;
      const shouldBlur = mightBlur && (clipboardProvider.containsUnsafeLink(arr[i - 1]) || clipboardProvider.containsUnsafeLink(arr[i + 1]));
      return LauncherSearch.makeResult({
        key: `clip:${entry}`,
        rawValue: entry,
        name: StringUtils.cleanCliphistEntry(entry),
        verb: Translation.tr("Copy"),
        comment: `#${entry.match(/^\s*(\S+)/)?.[1] || ""}`,
        execute: () => Cliphist.copy(entry),
        actions: [
          LauncherSearch.makeResult({
            name: Translation.tr("Copy"),
            key: `actions:${Translation.tr("Copy")}`,
            iconName: "content_copy",
            iconType: LauncherSearchResult.IconType.Material,
            execute: () => Cliphist.copy(entry)
          }),
          LauncherSearch.makeResult({
            name: Translation.tr("Delete"),
            key: `actions:${Translation.tr("Delete")}`,
            iconName: "delete",
            iconType: LauncherSearchResult.IconType.Material,
            execute: () => Cliphist.deleteEntry(entry)
          })
        ],
        blurImage: shouldBlur
      });
    }).filter(Boolean);
    results = r;
    return r;
  }
}