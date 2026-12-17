import qs.modules.common
import qs.services
import qs.services.search

SearchProvider {
  id: appsProvider

  providerId: "apps"
  prefix: Config.options.search.prefix.app

  function query(q) {
    // The result factory stays in the facade: LauncherSearch owns the result
    // contract during the migration.
    // Build into a local first: reading `results` back after assigning it
    // inside the facade's results binding registers a dependency that the
    // assignment itself invalidates -> V4 "Binding loop detected".
    const r = AppSearch.fuzzyQuery(q).map(e => LauncherSearch.makeAppResult(e));
    results = r;
    return r;
  }
}