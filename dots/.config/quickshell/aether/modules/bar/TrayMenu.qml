pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// The menu of a tray application as a PopupMenu.
// A submenu replaces the rows and gets a Back entry.
PopupMenu {
  id: root

  property SystemTrayItem trayItem: null
  // Opened submenus, the last one is shown
  property list<var> path: []
  // True while the entries are needed. A row closes the menu before it emits triggered,
  // so this is cleared later, after the handler has used the entry (as in DockSlotMenu).
  property bool live: false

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
    icon: "chevron_left"
    label: Translation.tr("Back")
    onTriggered: root.path = root.path.slice(0, -1)
  }

  Repeater {
    model: opener.children
    delegate: Loader {
      id: entryLoader

      required property QsMenuEntry modelData
      // Read by PopupMenu to line up the labels of all rows
      readonly property bool hasLeading: item?.hasLeading ?? false

      Layout.fillWidth: true
      active: root.live
      sourceComponent: modelData.isSeparator ? separatorComp : itemComp

      onLoaded: {
        if (modelData.isSeparator || !item)
          return;
        item.entryData = Qt.binding(() => entryLoader.modelData);
        item.menuKeepOpen = Qt.binding(() => root.keepOpen);
      }

      Component {
        id: itemComp
        PopupMenuItem {
          id: itemEntry

          property var entryData: null
          property bool menuKeepOpen: false

          signal navigateSubmenu(var entry)
          signal activateEntry(var entry)

          enabled: entryData ? entryData.enabled : false
          opacity: enabled ? 1 : 0.45
          keepOpen: (entryData ? entryData.hasChildren : false) || menuKeepOpen
          label: entryData ? entryData.text : ""
          checkable: entryData ? entryData.buttonType !== QsMenuButtonType.None : false
          mark: {
            if (!entryData)
              return "";
            if (entryData.buttonType === QsMenuButtonType.RadioButton)
              return entryData.checkState === Qt.Checked ? "radio_button_checked" : "radio_button_unchecked";
            if (entryData.checkState === Qt.Checked)
              return "check";
            return entryData.checkState === Qt.PartiallyChecked ? "check_indeterminate_small" : "";
          }
          iconSource: entryData ? entryData.icon : ""
          submenu: entryData ? entryData.hasChildren : false
          onTriggered: {
            if (!entryData)
              return;
            if (entryData.hasChildren)
              root.path = [...root.path, entryData];
            else
              entryData.triggered();
          }
        }
      }

      Component {
        id: separatorComp
        PopupMenuSeparator {}
      }
    }
  }
}
