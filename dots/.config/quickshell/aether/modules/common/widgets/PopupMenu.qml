pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common

// Standard context menu. It attaches to any Item, in any window, and closes on focus loss.
// Put PopupMenuItem, PopupMenuToggle and PopupMenuSeparator inside it; a Repeater of them works too.
//
// Usage (menu below a bar button):
//   PopupMenu {
//     id: menu
//     edge: Edges.Bottom
//     PopupMenuItem { icon: "folder_open"; label: "Open"; shortcut: "⌘O"; onTriggered: doSomething() }
//     PopupMenuSeparator {}
//     PopupMenuToggle { label: "Flag"; checked: flag; onTriggered: flag = !flag }
//   }
//   MouseArea { onClicked: menu.toggleFor(parent) }
PopupWindow {
  id: root

  property bool open: false

  // A click on a PopupMenuItem or PopupMenuToggle leaves the menu open, also when the row shows a
  // dialog of DialogService. A row can override it with its own keepOpen, for example
  // keepOpen: false on a row that opens a settings window.
  property bool keepOpen: false

  // Item the menu is attached to. Null once it is destroyed, which hides the menu.
  property Item anchorItem: null
  // Window that holds anchorItem. Found automatically, set it only for unusual setups.
  property var anchorWindow: root.anchorItem ? root.anchorItem.QsWindow.window : null
  // Side of anchorItem the menu opens towards: Edges.Top, Edges.Bottom, Edges.Left or Edges.Right
  property int edge: Edges.Top
  // Distance between the attach point and the menu, px
  property real gap: 0
  // Moves the attach point from the edge of anchorItem towards its inside, px.
  // For example a dock slot attaches at its icon top, not at the top of the slot.
  property real anchorInset: 0
  // The menu is as wide as its widest row, kept between these two limits, px
  property real minMenuWidth: 180
  property real maxMenuWidth: 420
  // Every row reserves the left column once one row uses it, so the labels line up
  property bool alignLabels: true
  readonly property bool leadingColumn: {
    if (!root.alignLabels)
      return false;
    const rows = menuCol.children;
    for (let i = 0; i < rows.length; i++) {
      if (rows[i].visible && rows[i].hasLeading)
        return true;
    }
    return false;
  }
  // Space between the menu border and the rows, px
  property real padding: 6
  // Corner radius of the background, concentric with the row highlight
  property real radius: Appearance.rounding.small + root.padding

  // Children declared where the menu is used land in the menu column
  default property alias content: menuCol.data

  function openFor(item) {
    root.anchorItem = item;
    root.open = true;
  }

  // Opens the menu, or closes it when it is already open for the same item
  function toggleFor(item) {
    if (root.open && root.anchorItem === item)
      root.dismiss();
    else
      root.openFor(item);
  }

  function dismiss() {
    root.open = false;
  }

  // Position of an item in window coordinates, summed up the parent chain. Only plain property
  // reads, so bindings that use it follow the item when it moves or resizes. Scale and rotation
  // of the ancestors are not taken into account.
  function originOf(item) {
    let x = 0;
    let y = 0;
    for (let it = item; it; it = it.parent) {
      x += it.x;
      y += it.y;
    }
    return Qt.point(x, y);
  }

  // Attach point in window coordinates: the middle of the chosen side of anchorItem
  readonly property point _point: {
    const item = root.anchorItem;
    if (!item)
      return Qt.point(0, 0);
    const o = root.originOf(item);
    const inset = root.anchorInset;
    const gap = root.gap;
    switch (root.edge) {
    case Edges.Bottom:
      return Qt.point(o.x + item.width / 2, o.y + item.height - inset + gap);
    case Edges.Left:
      return Qt.point(o.x + inset - gap, o.y + item.height / 2);
    case Edges.Right:
      return Qt.point(o.x + item.width - inset + gap, o.y + item.height / 2);
    default:
      return Qt.point(o.x + item.width / 2, o.y + inset - gap);
    }
  }

  anchor.window: root.anchorWindow
  anchor.rect.x: root._point.x
  anchor.rect.y: root._point.y
  anchor.rect.width: 1
  anchor.rect.height: 1
  anchor.edges: root.edge
  anchor.gravity: root.edge
  anchor.adjustment: PopupAdjustment.Slide

  implicitWidth: Math.ceil(Math.max(root.minMenuWidth, Math.min(root.maxMenuWidth, menuCol.implicitWidth + root.padding * 2)))
  implicitHeight: menuCol.implicitHeight + root.padding * 2

  visible: root.open && root.anchorItem !== null && root.anchorWindow !== null
  color: "transparent"

  onOpenChanged: {
    if (root.open)
      GlobalFocusGrab.addDismissable(root);
    else
      GlobalFocusGrab.removeDismissable(root);
  }

  Connections {
    target: GlobalFocusGrab
    function onDismissed() {
      // A dialog takes the keyboard, which ends the focus grab. A keepOpen menu stays behind it.
      if (root.keepOpen && DialogService.request !== null)
        return;
      root.open = false;
    }
  }

  // The dialog is closed: take the grab again, so the next outside click closes the menu
  Connections {
    target: DialogService
    enabled: root.open && root.keepOpen
    function onRequestChanged() {
      if (DialogService.request !== null)
        return;
      Qt.callLater(() => {
        if (!root.open)
          return;
        // The dialog was cancelled by the lock screen
        if (GlobalStates.screenLocked)
          root.dismiss();
        else
          GlobalFocusGrab.addDismissable(root);
      });
    }
  }

  Squircle {
    anchors.fill: parent
    radius: root.radius
    color: Appearance.m3colors.m3surface
  }

  ColumnLayout {
    id: menuCol
    anchors.fill: parent
    anchors.margins: root.padding
    spacing: 0

    // The menu rows find their menu through this property (see PopupMenuItem)
    readonly property var popupMenu: root
  }
}
