import qs.modules.common
import qs.services.search
import Quickshell.Io

SearchProvider {
  id: mathProvider

  providerId: "math"
  prefix: Config.options.search.prefix.math

  // Latest qalc answer. The facade reads it inside its results binding,
  // so assigning it here re-evaluates the result list.
  property string result: ""
  property string pendingQuery: ""
  property list<string> baseCommand: ["qalc", "-t"]

  function clear() {
    mathProvider.result = "";
    mathProvider.pendingQuery = "";
  }

  function calculateExpression(expression) {
    mathProvider.result = "";
    if (mathProc.running) {
      // shortcut: restarting a running Process is not immediate; run the
      // pending query from onExited instead
      mathProvider.pendingQuery = expression;
      mathProc.running = false;
      return;
    }
    startCalculation(expression);
  }

  function startCalculation(expression) {
    mathProc.command = baseCommand.concat(expression);
    mathProc.running = true;
  }

  Process {
    id: mathProc
    stdout: SplitParser {
      onRead: data => {
        // A newer query already replaced this process: its output is stale
        if (mathProvider.pendingQuery !== "")
          return;
        mathProvider.result = data;
      }
    }
    onExited: () => {
      if (mathProvider.pendingQuery !== "")
        mathProvider.startCalculation(mathProvider.pendingQuery);
      mathProvider.pendingQuery = "";
    }
  }
}