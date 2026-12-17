import qs.modules.common
import qs.services
import qs.services.search

SearchProvider {
  id: actionsProvider

  providerId: "actions"
  prefix: Config.options.search.prefix.action

  function query(q) {
    // The result factory stays in the facade: LauncherSearch owns the result
    // contract during the migration.
    // See AppsProvider: return a local, not the `results` property, to avoid
    // a binding-loop dependency on the facade's results binding.
    const r = ActionSearch.fuzzyQuery(q).map(e => LauncherSearch.makeActionResult(e));
    results = r;
    return r;
  }
}