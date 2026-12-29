pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

// One dialog at a time, drawn by modules/dialog/DialogPopup.qml.
//
// Usage:
//   DialogService.show({
//     "title": "Delete the file?",
//     "message": "This cannot be undone.", // optional, a string or seconds => string
//     "icon": "delete",                    // optional, Material Symbols name
//     "confirmText": "Delete",             // optional, "OK" by default
//     "timeout": 60,                       // optional, seconds until it confirms itself
//     "action": () => deleteFile()         // runs on confirm or when the time is up
//   });
Singleton {
  id: root

  // Options of the open dialog, null while there is none
  property var request: null
  // Monitor of the dialog, the focused one at the time of the call
  property var screen: null
  // Seconds left until the dialog confirms itself, 0 without a countdown
  property int remaining: 0

  function show(options) {
    root.screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0];
    root.remaining = options.timeout ?? 0;
    root.request = options;
    if (root.remaining > 0)
      countdown.restart();
    else
      countdown.stop();
  }

  function accept() {
    const action = root.request?.action;
    root.cancel();
    action?.();
  }

  function cancel() {
    countdown.stop();
    root.request = null;
    root.remaining = 0;
  }

  // Counts ticks, not wall clock time: after a suspend the countdown goes on
  // where it stopped instead of firing at once
  Timer {
    id: countdown
    interval: 1000
    repeat: true
    onTriggered: {
      if (root.remaining > 1)
        root.remaining--;
      else
        root.accept();
    }
  }
}
