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
//
// Usage (context menu under the cursor):
//   MouseArea {
//     id: area
//     anchors.fill: parent
//     acceptedButtons: Qt.RightButton
//     onClicked: mouse => menu.openAt(area, mouse.x, mouse.y)
//   }
PopupWindow {
  id: root

  property bool open: false

  // A click on a PopupMenuItem or PopupMenuToggle leaves the menu open, also when the row shows a
  // dialog of DialogService. A row can override it with its own keepOpen, for example
  // keepOpen: false on a row that opens a settings window.
  property bool keepOpen: false

  // Set by the parent menu when this menu is opened as its submenu
  property var parentMenu: null
  // Submenu that is open now, and the hovered row that decides which one comes next
  property var activeSubmenu: null
  property Item hoveredRow: null
  // True for a submenu that opens to the left or right of its row
  readonly property bool _beside: root.parentMenu !== null && (root.edge === Edges.Left || root.edge === Edges.Right)

  // True while the menu is opened by openAt. Then edge, gap and anchorInset are not used.
  property bool atCursor: false
  // Attach point of openAt, window coordinates
  property point _cursor: Qt.point(0, 0)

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
  property real minMenuWidth: 80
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
    root.atCursor = false;
    root.anchorItem = item;
    root.open = true;
  }

  // Opens the menu with its corner at a point of item, usually the mouse position of an event of
  // that item. It opens down and to the right, and flips when there is no room. Calling it again
  // while the menu is open moves the menu.
  function openAt(item, x, y) {
    // A submenu would stay at the old place
    root.activeSubmenu?.dismiss();
    root.activeSubmenu = null;
    root._cursor = item.mapToItem(null, x, y);
    root.atCursor = true;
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

  // Closes the whole chain, from the top menu down
  function dismissAll() {
    if (root.parentMenu)
      root.parentMenu.dismissAll();
    else
      root.dismiss();
  }

  // Called by a row under the pointer. The delay lets the pointer cross other rows on its way
  // into an open submenu.
  function hoverRow(row) {
    // The pointer is inside this submenu, so the parent must keep it open
    root.parentMenu?.holdSubmenu();
    root.hoveredRow = row;
    hoverTimer.restart();
  }

  function holdSubmenu() {
    hoverTimer.stop();
  }

  function showSubmenu(row) {
    hoverTimer.stop();
    const next = row?.subMenu ?? null;
    if (root.activeSubmenu && root.activeSubmenu !== next)
      root.activeSubmenu.dismiss();
    root.activeSubmenu = next;
    if (next && !(next.open && next.anchorItem === row)) {
      next.parentMenu = root;
      next.openFor(row);
    }
  }

  Timer {
    id: hoverTimer
    interval: 150
    onTriggered: root.showSubmenu(root.hoveredRow)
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

  // A submenu is anchored to the whole width of the parent menu, so that flipping it puts it on
  // the other side of the parent. Its first row lines up with the row that opened it.
  readonly property rect _anchorRect: {
    if (root.atCursor)
      return Qt.rect(root._cursor.x, root._cursor.y, 1, 1);
    if (!root._beside || !root.anchorItem)
      return Qt.rect(root._point.x, root._point.y, 1, 1);
    const o = root.originOf(root.anchorItem);
    const side = root.parentMenu.padding;
    return Qt.rect(o.x - side, o.y - root.padding, root.anchorItem.width + side * 2, root.anchorItem.height + root.padding * 2);
  }

  anchor.window: root.anchorWindow
  anchor.rect.x: root._anchorRect.x
  anchor.rect.y: root._anchorRect.y
  anchor.rect.width: root._anchorRect.width
  anchor.rect.height: root._anchorRect.height
  anchor.edges: root.atCursor ? Edges.Top | Edges.Left : root._beside ? root.edge | Edges.Top : root.edge
  anchor.gravity: root.atCursor ? Edges.Bottom | Edges.Right : root._beside ? root.edge | Edges.Bottom : root.edge
  // A submenu moves to the other side when there is no room, a cursor menu to the other side of the cursor
  anchor.adjustment: {
    if (root.atCursor)
      return PopupAdjustment.Flip | PopupAdjustment.Slide;
    return root._beside ? PopupAdjustment.FlipX | PopupAdjustment.SlideY : PopupAdjustment.Slide;
  }

  implicitWidth: Math.ceil(Math.max(root.minMenuWidth, Math.min(root.maxMenuWidth, menuCol.implicitWidth + root.padding * 2)))
  implicitHeight: menuCol.implicitHeight + root.padding * 2

  visible: root.open && root.anchorItem !== null && root.anchorWindow !== null
  color: "transparent"

  onOpenChanged: {
    if (root.open) {
      GlobalFocusGrab.addDismissable(root);
    } else {
      GlobalFocusGrab.removeDismissable(root);
      hoverTimer.stop();
      root.activeSubmenu?.dismiss();
      root.activeSubmenu = null;
    }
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
