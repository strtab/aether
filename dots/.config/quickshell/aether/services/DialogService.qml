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
//     "message": "This cannot be undone.", // optional
//     "icon": "delete",                    // optional, Material Symbols name
//     "confirmText": "Delete",             // optional, "OK" by default
//     "action": () => deleteFile()         // runs only on confirm
//   });
Singleton {
  id: root

  // Options of the open dialog, null while there is none
  property var request: null
  // Monitor of the dialog, the focused one at the time of the call
  property var screen: null

  function show(options) {
    root.screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0];
    root.request = options;
  }

  function accept() {
    const action = root.request?.action;
    root.request = null;
    action?.();
  }

  function cancel() {
    root.request = null;
  }
}
