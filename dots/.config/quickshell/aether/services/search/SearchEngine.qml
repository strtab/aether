pragma Singleton

import QtQuick
import Quickshell
import qs.services.search.providers

// Routes queries to providers and merges their results
// (port of Vicinae's RootItemManager idea: the engine owns the provider list,
// src/services/root-item-manager/root-item-manager.hpp).
// Only AppsProvider exists so far; other modes still run inside the facade.
Singleton {
  id: engine

  AppsProvider { id: appsProvider }
  ActionsProvider { id: actionsProvider }
  ClipboardProvider { id: clipboardProvider }
  MathProvider { id: mathProvider }
  ShellProvider { id: shellProvider }
  WebProvider { id: webProvider }

  // Latest qalc answer; the facade reads it inside its results binding
  property string mathResult: mathProvider.result

  // Executable path and existence for the first word of the query
  property string shellTypeResult: shellProvider.typeResult
  property bool shellCommandExists: shellProvider.commandExists

  function appResults(query) {
    return appsProvider.query(query);
  }

  // score = match + 0.35 * f / (f + 3). Sources give no match score today,
  // so match falls back to position: 1 / (1 + index * 0.1).
  function rank(results) {
    const scored = results.map((r, i) => {
      const match = r._match ?? 1 / (1 + i * 0.1);
      return {
        result: r,
        score: match + UsageStore.bonus(r.key)
      };
    });
    scored.sort((a, b) => b.score - a.score);
    return scored.map(s => s.result);
  }

  function actionResults(query) {
    return actionsProvider.query(query);
  }

  function clipboardResults(query) {
    return clipboardProvider.query(query);
  }

  function webResults(query) {
    return webProvider.query(query);
  }

  function calculateExpression(expression) {
    mathProvider.calculateExpression(expression);
  }

  function clearMathResult() {
    mathProvider.clear();
  }

  function lookupCommand(expression) {
    shellProvider.lookup(expression);
  }

  function clearShell() {
    shellProvider.clear();
  }
}