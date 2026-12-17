import qs.modules.common
import qs.services.search
import Quickshell.Io

SearchProvider {
  id: shellProvider

  providerId: "shell"
  prefix: Config.options.search.prefix.shellCommand

  // Path of the executable found for the first word of the query.
  // The facade reads it inside its results binding, so assigning it here
  // re-evaluates the result list.
  property string typeResult: ""
  property bool commandExists: false
  property string pendingQuery: ""

  function clear() {
    shellProvider.typeResult = "";
    shellProvider.commandExists = false;
    shellProvider.pendingQuery = "";
  }

  function lookup(expression) {
    shellProvider.typeResult = "";
    shellProvider.commandExists = false;
    if (typeProc.running) {
      // shortcut: restarting a running Process is not immediate; run the
      // pending query from onExited instead
      shellProvider.pendingQuery = expression;
      typeProc.running = false;
      return;
    }
    startLookup(expression);
  }

  function startLookup(expression) {
    // Pass the word as $1 so shell syntax inside it is never interpreted
    typeProc.command = ["sh", "-c", 'command -v -- "$1"', "sh", expression];
    typeProc.running = true;
  }

  Process {
    id: typeProc
    stdout: SplitParser {
      onRead: data => {
        // A newer query already replaced this process: its output is stale
        if (shellProvider.pendingQuery !== "")
          return;
        shellProvider.typeResult = data.trim();
      }
    }
    onExited: (code) => {
      if (shellProvider.pendingQuery !== "") {
        const expression = shellProvider.pendingQuery;
        shellProvider.pendingQuery = "";
        shellProvider.startLookup(expression);
        return;
      }
      shellProvider.commandExists = (code === 0);
    }
  }
}