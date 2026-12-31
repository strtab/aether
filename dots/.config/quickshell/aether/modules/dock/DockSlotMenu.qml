pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Context menu for an app slot of the dock.
PopupMenu {
  id: root

  // Attach at the icon top of the slot (slots and the separator expose iconTop)
  anchorInset: root.anchorItem?.iconTop ?? 0

  // Id of the slot the menu was opened for; live data comes from DockApps
  property string appId: ""
  // Monitor of the dock that owns this menu
  property string screenName: ""
  readonly property var app: DockApps.itemFor(root.appId)

  // True while the data of the menu rows is needed. A row closes the menu before it emits
  // triggered, so this is cleared later, after the handler has used the data.
  property bool live: false
  onOpenChanged: {
    if (root.open)
      root.live = true;
    else
      Qt.callLater(() => root.live = root.open);
  }

  // Playback streams of the app, empty when it has none
  readonly property var audioNodes: root.live ? DockApps.audioNodes(root.app) : []

  function openForApp(id, slot) {
    DockApps.refreshAudioOwners();
    root.appId = id;
    root.openFor(slot);
  }

  // [Desktop Action ...] groups of the .desktop file (or of the system entry for unpinned apps)
  Repeater {
    model: root.app.actions
    delegate: PopupMenuItem {
      required property var modelData
      label: modelData.name
      onTriggered: DockApps.runAction(root.app, modelData)
    }
  }

  PopupMenuItem {
    label: Translation.tr("New window")
    visible: root.app.running && !(root.app.actions.length > 0)
    onTriggered: DockApps.launch(root.app)
  }

  PopupMenuItem {
    readonly property bool muted: root.audioNodes.every(n => n.audio?.muted)
    label: muted ? Translation.tr("Unmute") : Translation.tr("Mute")
    visible: root.audioNodes.length > 0
    onTriggered: DockApps.setMuted(root.audioNodes, !muted)
  }

  PopupMenuItem {
    label: Translation.tr("Move to this workspace")
    visible: root.live && DockApps.awayClients(root.app.toplevels, root.screenName).length > 0
    onTriggered: DockApps.moveHere(root.app.toplevels, root.screenName)
  }

  PopupMenuSeparator {
    visible: root.app.running || (root.app.actions.length > 0)
  }

  PopupMenuItem {
    label: Translation.tr("Options")
    subMenu: optionsSubmenu
  }

  PopupMenu {
    id: optionsSubmenu
    edge: Edges.Right
    PopupMenuItem {
      readonly property bool pinned: DockApps.isPinned(root.app.appId)
      label: pinned ? Translation.tr("Remove from dock") : Translation.tr("Keep in dock")
      onTriggered: {
        if (pinned)
          DockApps.unpinApp(root.app.appId);
        else
          DockApps.pinApp(root.app.appId);
      }
    }
    PopupMenuItem {
      label: Translation.tr("Show in folder")
      onTriggered: {
        DockApps.open(root.app.file)
      }
    }
  }

  PopupMenuSeparator {}

  PopupMenuItem {
    label: Translation.tr("Force quit")
    danger: true
    visible: root.app.running
    onTriggered: DockApps.forceKill(root.app)
  }

  PopupMenuItem {
    label: Translation.tr("Quit")
    visible: root.app.running
    onTriggered: DockApps.quit(root.app)
  }

  PopupMenuItem {
    label: Translation.tr("Open")
    visible: !root.app.running
    onTriggered: DockApps.launch(root.app)
  }
}
