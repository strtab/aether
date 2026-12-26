pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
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
  // Slot whose context menu is open
  readonly property Item menuSlot: slotMenu.open ? slotMenu.slot : null
  property Item trayMenuSlot: null
  readonly property bool busy: root.dragSourceIndex !== -1 || slotMenu.open || editMenu.open || (root.trayMenuSlot?.trayMenuOpen ?? false)

  // Emitted when the menus of the bar outside of this row have to close
  signal closeOtherMenus

  implicitWidth: row.implicitWidth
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
    slotMenu.dismiss();
    editMenu.dismiss();
    for (let i = 0; i < repeater.count; i++)
      repeater.itemAt(i)?.closeTrayMenu();
  }

  // Closes every menu of the bar, used by clicks that open no menu
  function closeMenus() {
    root.dismissMenus();
    root.closeOtherMenus();
  }

  function openMenu(slot) {
    const wasOpen = root.menuSlot === slot || slot.trayMenuOpen;
    root.dismissMenus();
    if (wasOpen)
      return;
    root.closeOtherMenus();
    if (slot.kind === "tray" && slot.trayItem?.hasMenu) {
      root.trayMenuSlot = slot;
      slot.openTrayMenu();
    } else {
      slotMenu.slot = slot;
      slotMenu.openFor(slot);
    }
  }

  function toggleEditMenu(item) {
    const wasOpen = editMenu.open;
    root.dismissMenus();
    if (wasOpen)
      return;
    root.closeOtherMenus();
    editMenu.openFor(item);
  }

  Row {
    id: row
    height: root.height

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

  // Frozen while a slot is dragged, so a new tray icon cannot shift the indices
  Binding {
    target: slotModel
    property: "values"
    value: MenuBarItems.keys
    when: root.dragSourceIndex === -1
    restoreMode: Binding.RestoreNone
  }

  PopupMenu {
    id: slotMenu
    property Item slot: null
    edge: Edges.Bottom
    gap: 4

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
