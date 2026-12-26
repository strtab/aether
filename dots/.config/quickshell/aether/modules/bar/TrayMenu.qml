pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// The menu of a tray application as a PopupMenu, with the Pin / Unpin entry.
// A submenu replaces the rows and gets a Back entry.
PopupMenu {
  id: root

  property SystemTrayItem trayItem: null
  // Opened submenus, the last one is shown
  property list<var> path: []
  // True while the entries are needed. A row closes the menu before it emits triggered,
  // so this is cleared later, after the handler has used the entry (as in DockSlotMenu).
  property bool live: false

  menuWidth: 260

  // Sets the content, the caller opens the menu
  function load(item) {
    root.trayItem = item;
    root.path = [];
  }

  onOpenChanged: {
    if (root.open)
      root.live = true;
    else
      Qt.callLater(() => root.live = root.open);
  }

  // Holds the menu of the application while a submenu is shown. Without it, showing a submenu
  // releases the root menu and Quickshell destroys all of its entries, the submenu included.
  QsMenuOpener {
    menu: root.live ? root.trayItem?.menu ?? null : null
  }

  // The level on screen
  QsMenuOpener {
    id: opener
    menu: {
      if (!root.live)
        return null;
      return root.path.length > 0 ? root.path[root.path.length - 1] : root.trayItem?.menu ?? null;
    }
  }

  PopupMenuItem {
    visible: root.path.length > 0
    keepOpen: true
    labelLeftMargin: 32
    label: Translation.tr("Back")
    onTriggered: root.path = root.path.slice(0, -1)

    MaterialSymbol {
      anchors.left: parent.left
      anchors.leftMargin: 8
      anchors.verticalCenter: parent.verticalCenter
      text: "chevron_left"
      iconSize: 12
      color: Appearance.colors.colOnLayer1
    }
  }

  PopupMenuItem {
    visible: root.path.length === 0 && (root.trayItem?.id ?? "").length > 0
    label: TrayService.isPinned(root.trayItem?.id ?? "") ? Translation.tr("Unpin") : Translation.tr("Pin")
    onTriggered: TrayService.togglePin(root.trayItem.id)
  }
  PopupMenuSeparator {
    visible: root.path.length === 0
  }

  Repeater {
    model: opener.children
    delegate: PopupMenuItem {
      id: entry

      required property QsMenuEntry modelData
      readonly property bool separator: entry.modelData.isSeparator
      readonly property bool checkable: entry.modelData.buttonType !== QsMenuButtonType.None
      readonly property bool hasIcon: entry.modelData.icon.length > 0
      readonly property string mark: {
        if (entry.modelData.buttonType === QsMenuButtonType.RadioButton)
          return entry.modelData.checkState === Qt.Checked ? "radio_button_checked" : "radio_button_unchecked";
        if (entry.modelData.checkState === Qt.Checked)
          return "check";
        return entry.modelData.checkState === Qt.PartiallyChecked ? "check_indeterminate_small" : "";
      }

      Layout.preferredHeight: entry.separator ? 7 : 28
      enabled: !entry.separator && entry.modelData.enabled
      opacity: entry.separator || entry.enabled ? 1 : 0.45
      keepOpen: entry.modelData.hasChildren
      label: entry.separator ? "" : entry.modelData.text
      labelLeftMargin: entry.checkable || entry.hasIcon ? 32 : 10
      labelRightMargin: entry.modelData.hasChildren ? 28 : 10
      onTriggered: {
        if (entry.modelData.hasChildren)
          root.path = [...root.path, entry.modelData];
        else
          entry.modelData.triggered();
      }

      Rectangle {
        visible: entry.separator
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: 1
        color: Appearance.colors.colOutlineVariant
      }
      MaterialSymbol {
        visible: entry.checkable
        anchors.left: parent.left
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: entry.checkable ? entry.mark : ""
        iconSize: 12
        color: Appearance.colors.colOnLayer1
      }
      IconImage {
        visible: entry.hasIcon && !entry.checkable
        anchors.left: parent.left
        anchors.leftMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 16
        source: entry.modelData.icon
        IconReload {}
      }
      MaterialSymbol {
        visible: entry.modelData.hasChildren
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        text: "chevron_right"
        iconSize: 12
        color: Appearance.colors.colOnLayer1
      }
    }
  }
}
