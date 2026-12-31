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

  // The dragged slot
  property Item dragSlot: null
  // Its ghost is on screen: the slot takes no room anymore and the gap shows where it would land
  property bool dragLifted: false
  // The gap is before the slot with this model index (model count: after the last), -1: no gap
  property int gapIndex: -1
  // Width of the dragged slot
  property real dragWidth: 0
  // The dragged slot is below the bar. Releasing it there removes it, or changes nothing for a
  // slot that cannot be removed.
  property bool dragOffBar: false
  // True for a moment when the layout changes with nothing moving on screen
  property bool dragSnap: false
  // Set once the first slots exist, what happens to slots later is animated
  property bool populated: false

  property real gapWidth: root.gapIndex >= 0 ? root.dragWidth : 0
  Behavior on gapWidth {
    enabled: !root.dragSnap
    NumberAnimation {
      duration: Appearance.animation.hover.duration
      easing.type: Easing.OutQuad
    }
  }

  // Slots left of the arrow are hidden while collapsed. A drag or the editor shows them all.
  readonly property bool hiding: Config.options.bar.collapseStatusItems && !root.dragSlot && !root.editing && !(root.menuSlot?.position < root.arrowIndex)
  readonly property int arrowIndex: MenuBarItems.keys.indexOf(MenuBarItems.arrowKey)
  // Model index of the arrow, which also counts leaving slots
  property int arrowSlot: -1

  // The menu bar editor is open
  readonly property bool editing: editMenu.open
  readonly property var menus: [slotMenu, editMenu, trayMenu, soundMenu, bluetoothMenu]
  // Slot with an open menu or panel, it stays highlighted
  readonly property Item menuSlot: {
    for (const menu of [slotMenu, trayMenu, soundMenu, bluetoothMenu]) {
      if (menu.open)
        return menu.anchorItem;
    }
    return null;
  }
  readonly property bool busy: root.dragSlot !== null || root.menus.some(menu => menu.open)

  property int spacing: 10

  // Emitted when the menus of the bar outside of this item have to close
  signal closeOtherMenus

  // Every slot carries its spacing, so a collapsing slot takes it along. The outer halves of the
  // first and last one stick out of this item.
  implicitWidth: Math.max(0, row.implicitWidth - root.spacing) + root.gapWidth
  implicitHeight: Appearance.sizes.barHeight

  // ------------------------------------------------------------------ model

  // Follows MenuBarItems.keys. A removed key stays as "leaving" until its slot has collapsed.
  function syncModel() {
    // Frozen while a slot is dragged, so a new tray icon cannot shift the slots
    if (root.dragSlot)
      return;
    const keys = MenuBarItems.keys;
    for (let i = 0; i < slotModel.count; i++) {
      const entry = slotModel.get(i);
      const wanted = keys.includes(entry.key);
      if (entry.leaving === wanted)
        slotModel.setProperty(i, "leaving", !wanted);
    }
    let at = 0;
    for (const key of keys) {
      while (at < slotModel.count && slotModel.get(at).leaving)
        at++;
      let from = -1;
      for (let i = at; i < slotModel.count && from === -1; i++) {
        if (slotModel.get(i).key === key)
          from = i;
      }
      if (from === -1)
        slotModel.insert(at, {
          "key": key,
          "leaving": false
        });
      else if (from !== at)
        slotModel.move(from, at, 1);
      at++;
    }
    root.updateArrowSlot();
  }

  function updateArrowSlot() {
    let at = -1;
    for (let i = 0; i < slotModel.count && at === -1; i++) {
      const entry = slotModel.get(i);
      if (entry.key === MenuBarItems.arrowKey && !entry.leaving)
        at = i;
    }
    root.arrowSlot = at;
  }

  // Removes the slots whose leave animation is over
  function purge() {
    if (root.dragSlot)
      return;
    for (let i = slotModel.count - 1; i >= 0; i--) {
      if (slotModel.get(i).leaving && repeater.itemAt(i)?.gone)
        slotModel.remove(i);
    }
    root.updateArrowSlot();
  }

  // ------------------------------------------------------------------- drag

  function beginDrag(slot) {
    root.dismissMenus();
    root.dragWidth = slot.fullWidth;
    root.dragOffBar = false;
    root.dragLifted = false;
    root.gapIndex = -1;
    root.dragSlot = slot;
  }

  // The other slots that are on the bar, left to right
  function dragSiblings() {
    const items = [];
    for (let i = 0; i < repeater.count; i++) {
      const item = repeater.itemAt(i);
      if (item && item !== root.dragSlot && item.shown)
        items.push(item);
    }
    return items;
  }

  // Takes the dragged slot out of the row and puts the gap in its place, nothing moves on screen
  function liftSlot() {
    if (!root.dragSlot || root.dragLifted)
      return;
    root.dragSnap = true;
    root.dragLifted = true;
    root.gapIndex = root.dragSlot.index + 1;
    row.forceLayout();
    Qt.callLater(() => root.dragSnap = false);
  }

  // x, y: cursor in the coordinates of this item
  function updateDrag(x, y) {
    root.dragOffBar = y > row.height + 8;
    if (!root.dragLifted)
      return;
    // Off the bar the row closes, on it the gap follows the cursor
    if (root.dragOffBar) {
      root.gapIndex = -1;
      return;
    }
    // Measured from the right edge, which does not move, against the resting widths, so the
    // answer cannot oscillate while the slots move
    const others = root.dragSiblings();
    const distance = root.width - x + root.spacing / 2 - root.dragWidth / 2;
    let right = 0;
    let next = null;
    for (let i = others.length - 1; i >= 0; i--) {
      if (right + others[i].fullWidth / 2 > distance)
        break;
      next = others[i];
      right += next.fullWidth;
    }
    root.gapIndex = next ? next.index : slotModel.count;
  }

  // commit: the slot was released, not canceled
  function finishDrag(commit) {
    const slot = root.dragSlot;
    if (!slot)
      return;
    const key = slot.key;
    const removing = commit && root.dragOffBar && slot.removable;
    let target = -1;
    if (commit && !root.dragOffBar && root.gapIndex >= 0) {
      const keys = MenuBarItems.keys.filter(other => other !== key);
      const next = root.dragSiblings().find(item => item.index >= root.gapIndex);
      target = next ? keys.indexOf(next.key) : keys.length;
    }
    // The slot takes the place of the gap, or is gone already: nothing to animate. Otherwise it
    // returns and the row opens for it.
    const snap = removing || target >= 0;
    if (snap)
      root.dragSnap = true;
    root.gapIndex = -1;
    root.dragSlot = null;
    root.dragLifted = false;
    root.dragOffBar = false;
    if (removing) {
      slotModel.remove(slot.index);
      MenuBarItems.remove(key);
    } else if (target >= 0) {
      MenuBarItems.move(key, target);
    }
    root.syncModel();
    root.purge();
    row.forceLayout();
    if (snap)
      Qt.callLater(() => root.dragSnap = false);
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

  // Right click on a slot: the menu of the application, or Remove
  function openMenu(slot) {
    if (slot.kind === "tray" && slot.trayItem?.hasMenu)
      root.openTrayMenu(slot.trayItem, slot);
    else if (slot.removable)
      root.toggleMenu(slotMenu, slot);
    else
      root.closeMenus();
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
    id: row
    anchors.right: parent.right
    anchors.rightMargin: -root.spacing / 2
    height: root.height

    Repeater {
      id: repeater
      model: ListModel {
        id: slotModel
      }
      delegate: MenuBarSlot {
        bar: root
        height: row.height
      }
    }
  }

  Connections {
    target: MenuBarItems
    function onKeysChanged() {
      root.syncModel();
    }
  }

  Component.onCompleted: {
    root.syncModel();
    Qt.callLater(() => root.populated = true);
  }

  SoundMenu {
    id: soundMenu
    edge: Edges.Bottom
  }

  BluetoothMenu {
    id: bluetoothMenu
    edge: Edges.Bottom
  }

  TrayMenu {
    id: trayMenu
    edge: Edges.Bottom
  }

  PopupMenu {
    id: slotMenu
    edge: Edges.Bottom

    readonly property Item slot: slotMenu.anchorItem

    PopupMenuItem {
      label: Translation.tr("Remove")
      onTriggered: MenuBarItems.remove(slotMenu.slot.key)
    }
  }

  // Adds and removes toggles and indicators
  PopupMenu {
    id: editMenu
    keepOpen: true
    edge: Edges.Bottom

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
