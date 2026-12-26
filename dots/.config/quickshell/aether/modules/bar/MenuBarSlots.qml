pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Menu bar extras on the right side of the bar. Drag a slot sideways to reorder it,
// drag it down off the bar to remove it (same drag protocol as the dock).
Item {
  id: root

  property int dragSourceIndex: -1
  property int dragTargetIndex: -1
  property real dragWidth: 0
  // The dragged slot is below the bar and is removed on release
  property bool dragRemoving: false
  // True for a moment when a slot is released, see Dock.beginDragSettle()
  property bool dragSnap: false

  // The menu bar editor is open
  readonly property bool editing: editMenu.open
  readonly property var menus: [slotMenu, editMenu, trayMenu, overflowMenu, soundMenu, bluetoothMenu]
  // Slot with an open menu or panel, it stays highlighted
  readonly property Item menuSlot: {
    for (const menu of [slotMenu, trayMenu, soundMenu, bluetoothMenu]) {
      if (menu.open)
        return menu.anchorItem;
    }
    return null;
  }
  readonly property bool busy: root.dragSourceIndex !== -1 || root.menus.some(menu => menu.open)

  // Emitted when the menus of the bar outside of this item have to close
  signal closeOtherMenus

  implicitWidth: content.implicitWidth
  implicitHeight: Appearance.sizes.barHeight

  function beginDrag(index, width) {
    root.dismissMenus();
    root.dragWidth = width;
    root.dragTargetIndex = index;
    root.dragSourceIndex = index;
  }

  // x, y: cursor in row coordinates
  function updateDrag(x, y) {
    root.dragRemoving = y > row.height + 8;
    root.dragTargetIndex = root.indexAt(x);
  }

  // Index of the slot at x. item.x is the resting position (the shift of a slot is a transform),
  // so the answer cannot oscillate while the slots move.
  function indexAt(x) {
    let last = root.dragSourceIndex;
    for (let i = 0; i < repeater.count; i++) {
      const item = repeater.itemAt(i);
      if (!item || !item.visible)
        continue;
      last = i;
      if (x < item.x + item.width)
        break;
    }
    return last;
  }

  // The model is reordered in the same moment, the layout moves the neighbours by itself
  function beginDragSettle() {
    root.dragSnap = true;
    Qt.callLater(() => root.dragSnap = false);
  }

  function endDrag() {
    root.dragSourceIndex = -1;
    root.dragTargetIndex = -1;
    root.dragRemoving = false;
  }

  function drop(key) {
    const source = root.dragSourceIndex;
    const target = root.dragTargetIndex;
    const removing = root.dragRemoving;
    root.endDrag();
    if (removing)
      MenuBarItems.remove(key);
    else if (target !== source)
      MenuBarItems.move(key, target);
  }

  function dismissMenus() {
    for (const menu of root.menus)
      menu.dismiss();
  }

  // Closes every menu of the bar, used by clicks that open no menu
  function closeMenus() {
    root.dismissMenus();
    root.closeOtherMenus();
  }

  // Shows a menu for anchor, or closes it when it is already shown there.
  // An open menu moves to the new anchor, as in the dock.
  function toggleMenu(menu, anchor) {
    const wasOpen = menu.open && menu.anchorItem === anchor;
    for (const other of root.menus) {
      if (wasOpen || other !== menu)
        other.dismiss();
    }
    if (wasOpen)
      return;
    root.closeOtherMenus();
    menu.openFor(anchor);
  }

  // Right click on a slot: the menu of the application, or Configure / Remove
  function openMenu(slot) {
    if (slot.kind === "tray" && slot.trayItem?.hasMenu)
      root.openTrayMenu(slot.trayItem, slot);
    else
      root.toggleMenu(slotMenu, slot);
  }

  function openTrayMenu(trayItem, anchor) {
    trayMenu.load(trayItem);
    root.toggleMenu(trayMenu, anchor);
  }

  function toggleEditMenu(anchor) {
    root.toggleMenu(editMenu, anchor);
  }

  // Toggles that open a panel instead of switching directly
  function panelFor(type) {
    if (type === "audio" || type === "mic")
      return soundMenu;
    return type === "bluetooth" ? bluetoothMenu : null;
  }

  Row {
    id: content
    height: root.height

    // Tray icons that are not pinned to the bar
    BarButton {
      id: overflowButton
      visible: TrayService.unpinnedItems.length > 0
      height: content.height
      active: overflowMenu.open || (trayMenu.open && trayMenu.anchorItem === overflowButton)
      onClicked: root.toggleMenu(overflowMenu, overflowButton)

      MaterialSymbol {
        text: "expand_more"
        iconSize: 14
        color: overflowButton.color
      }
    }

    Row {
      id: row
      height: content.height

      Repeater {
        id: repeater
        model: ScriptModel {
          id: slotModel
        }
        delegate: MenuBarSlot {
          required property string modelData
          key: modelData
          bar: root
          height: row.height
        }
      }
    }
  }

  // Frozen while a slot is dragged, so a new tray icon cannot shift the indices
  Binding {
    target: slotModel
    property: "values"
    value: MenuBarItems.keys
    when: root.dragSourceIndex === -1
    restoreMode: Binding.RestoreNone
  }

  SoundMenu {
    id: soundMenu
    edge: Edges.Bottom
    gap: 4
  }

  BluetoothMenu {
    id: bluetoothMenu
    edge: Edges.Bottom
    gap: 4
  }

  TrayMenu {
    id: trayMenu
    edge: Edges.Bottom
    gap: 4
  }

  PopupMenu {
    id: overflowMenu
    edge: Edges.Bottom
    gap: 4
    menuWidth: 220

    Repeater {
      model: ScriptModel {
        values: TrayService.unpinnedItems
      }
      delegate: PopupMenuItem {
        id: overflowRow

        required property SystemTrayItem modelData
        labelLeftMargin: 32
        label: overflowRow.modelData.title || overflowRow.modelData.tooltipTitle || overflowRow.modelData.id
        onTriggered: {
          if (overflowRow.modelData.onlyMenu && overflowRow.modelData.hasMenu)
            root.openTrayMenu(overflowRow.modelData, overflowButton);
          else
            overflowRow.modelData.activate();
        }

        IconImage {
          anchors.left: parent.left
          anchors.leftMargin: 9
          anchors.verticalCenter: parent.verticalCenter
          implicitSize: 16
          source: overflowRow.modelData.icon
          IconReload {}
        }
        MouseArea {
          anchors.fill: parent
          acceptedButtons: Qt.RightButton
          onClicked: {
            if (overflowRow.modelData.hasMenu)
              root.openTrayMenu(overflowRow.modelData, overflowButton);
          }
        }
      }
    }
  }

  PopupMenu {
    id: slotMenu
    edge: Edges.Bottom
    gap: 4

    readonly property Item slot: slotMenu.anchorItem

    PopupMenuItem {
      label: Translation.tr("Configure…")
      visible: (slotMenu.slot?.toggle ?? null) !== null && MenuBarItems.hasSettings(slotMenu.slot.name, slotMenu.slot.toggle)
      onTriggered: MenuBarItems.openSettings(slotMenu.slot.name, slotMenu.slot.toggle)
    }
    PopupMenuItem {
      label: slotMenu.slot?.kind === "tray" ? Translation.tr("Move to overflow") : Translation.tr("Remove from menu bar")
      onTriggered: MenuBarItems.remove(slotMenu.slot.key)
    }
  }

  // Adds and removes toggles and indicators
  PopupMenu {
    id: editMenu
    edge: Edges.Bottom
    gap: 4
    menuWidth: 220

    Repeater {
      model: MenuBarItems.catalog
      delegate: PopupMenuToggle {
        required property var modelData
        label: modelData.label
        checked: MenuBarItems.has(modelData.key)
        onTriggered: checked ? MenuBarItems.remove(modelData.key) : MenuBarItems.add(modelData.key)
      }
    }
  }
}
