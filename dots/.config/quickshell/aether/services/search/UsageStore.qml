pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common

// Frecency store (port of the Vicinae VisitTracker idea:
// server/src/services/root-item-manager/visit-tracker.cpp, GPL-3.0).
// Shape: { key: { f, last } }. On use: f = f * 2^(-dt / halfLife) + 1,
// half-life 7 days. Persisted as plain JSON with a debounced FileView write.
Singleton {
  id: root

  property var usage: ({})

  readonly property string filePath: `${Directories.state}/user/search-usage.json`
  readonly property real halfLifeMs: 7 * 24 * 60 * 60 * 1000

  function _decayedF(entry, now) {
    if (!entry)
      return 0;
    return entry.f * Math.pow(2, -(now - entry.last) / root.halfLifeMs);
  }

  // Frecency term of the ranking formula: 0.35 * f / (f + 3)
  function bonus(key) {
    const f = _decayedF(root.usage[key], Date.now());
    return 0.35 * f / (f + 3);
  }

  // Only apps and actions accumulate usage; clipboard/math/shell/web do not
  function record(key) {
    if (!key.startsWith("apps:") && !key.startsWith("actions:"))
      return;
    const now = Date.now();
    const entry = {
      f: _decayedF(root.usage[key], now) + 1,
      last: now
    };
    const next = Object.assign({}, root.usage);
    next[key] = entry;
    root.usage = next;
    writeTimer.restart();
  }

  Timer {
    id: writeTimer
    interval: 500
    onTriggered: usageFileView.setText(JSON.stringify(root.usage))
  }

  FileView {
    id: usageFileView
    path: root.filePath

    onLoaded: {
      try {
        root.usage = JSON.parse(usageFileView.text()) ?? {};
      } catch (e) {
        root.usage = {};
      }
    }
    onLoadFailed: error => {
      if (error == FileViewError.FileNotFound)
        root.usage = {};
      else
        console.log("UsageStore: failed to load", root.filePath, error);
    }
  }

  Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", `${Directories.state}/user`])
}