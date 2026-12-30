pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland

// Drag and drop across the whole screen, shared by all windows of the shell.
// A layer surface cannot draw outside of itself and a Qt DropArea only sees drags of its own
// window. So the state lives here: modules/drag/DragOverlay draws a snapshot of the dragged item
// above everything, and GlobalDropArea items are hit tested in compositor coordinates.
// The source window keeps receiving the pointer while the button is held.
// Use GlobalDragArea and GlobalDropArea instead of calling this directly.
Singleton {
  id: root

  // WlrLayershell.keyboardFocus for every window that has a GlobalDragArea.
  // Hyprland keeps the pointer on the pressed window only while some surface has keyboard focus.
  // With no focused window the drag window has to take it, otherwise the pointer is lost as soon
  // as it leaves the input region. OnDemand is safe then, there is no window to steal focus from.
  readonly property int windowKeyboardFocus: ToplevelManager.activeToplevel?.activated ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand

  // Marks native drags started by the shell, so its own DropAreas can ignore them
  readonly property string mimeType: "application/x-aether-drag"

  // The GlobalDragArea of the running drag
  property Item source: null
  readonly property bool active: root.source !== null
  property var payload: null
  property var keys: []

  // Cursor in compositor coordinates, and the grab point inside of the ghost
  property point position
  property point hotSpot
  property size ghostSize
  property var ghostResult: null
  readonly property bool ghostReady: root.ghostResult !== null
  property real ghostOpacity: 1
  // The drag goes on as a native one, see GlobalDragArea.startExternalDrag()
  property bool external: false

  // The GlobalDropArea under the cursor
  property Item target: null
  property var dropAreas: []

  // Ignores snapshots that arrive after their drag has ended
  property int serial: 0

  // Top left corner of a window. Layer surfaces are not told their position, so it is derived
  // from the anchors. It does not account for the exclusive zones of other panels on the edges
  // a window is anchored to.
  function windowOrigin(window) {
    const screen = window.screen;
    const anchors = window.anchors ?? {};
    const margins = window.margins ?? {};
    let x = (screen.width - window.width) / 2;
    let y = (screen.height - window.height) / 2;
    if (anchors.left)
      x = margins.left;
    else if (anchors.right)
      x = screen.width - window.width - margins.right;
    if (anchors.top)
      y = margins.top;
    else if (anchors.bottom)
      y = screen.height - window.height - margins.bottom;
    return Qt.point(screen.x + x, screen.y + y);
  }

  function toGlobal(item, x, y) {
    const origin = root.windowOrigin(item.QsWindow.window);
    const scene = item.mapToItem(null, x, y);
    return Qt.point(origin.x + scene.x, origin.y + scene.y);
  }

  function fromGlobal(item, point) {
    const origin = root.windowOrigin(item.QsWindow.window);
    return item.mapFromItem(null, point.x - origin.x, point.y - origin.y);
  }

  function start(area, ghostItem, pressX, pressY) {
    root.reset();
    const serial = root.serial;
    root.payload = area.payload;
    root.keys = area.keys;
    root.position = root.toGlobal(area, pressX, pressY);
    root.source = area;
    if (!ghostItem)
      return;

    root.hotSpot = ghostItem.mapFromItem(area, pressX, pressY);
    root.ghostSize = Qt.size(ghostItem.width, ghostItem.height);
    const ratio = area.QsWindow.window?.devicePixelRatio ?? 1;
    ghostItem.grabToImage(result => {
      if (serial === root.serial)
        root.ghostResult = result;
    }, Qt.size(Math.ceil(ghostItem.width * ratio), Math.ceil(ghostItem.height * ratio)));
  }

  function move(area, x, y) {
    if (root.source !== area)
      return;
    root.position = root.toGlobal(area, x, y);
    root.setTarget(root.dropAreaAt(root.position));
  }

  // Keeps the ghost on screen while the compositor runs the drag. Drop areas of the shell
  // are not tracked anymore.
  function handOver(area) {
    if (root.source !== area)
      return;
    root.setTarget(null);
    root.external = true;
  }

  // Cursor in compositor coordinates, the source window gets no events during a native drag
  function moveExternal(x, y) {
    if (root.external)
      root.position = Qt.point(x, y);
  }

  // Ends the drag. Returns the GlobalDropArea it was dropped on, or null.
  function finish(area) {
    if (root.source !== area)
      return null;
    const target = root.target;
    const payload = root.payload;
    const local = target ? root.fromGlobal(target, root.position) : null;
    // A drop is not followed by dragExited
    root.target = null;
    root.reset();
    if (target)
      target.dropped(payload, local.x, local.y);
    return target;
  }

  function cancel(area) {
    if (root.source === area)
      root.reset();
  }

  function reset() {
    root.serial++;
    root.setTarget(null);
    root.source = null;
    root.payload = null;
    root.keys = [];
    root.ghostResult = null;
    root.ghostOpacity = 1;
    root.external = false;
  }

  // The area registered last wins where areas overlap
  function dropAreaAt(point) {
    for (let i = root.dropAreas.length - 1; i >= 0; i--) {
      const area = root.dropAreas[i];
      if (!area.visible || !area.enabled || !area.QsWindow.window?.visible || !area.accepts(root.keys))
        continue;
      if (area.contains(root.fromGlobal(area, point)))
        return area;
    }
    return null;
  }

  function setTarget(next) {
    if (next !== root.target) {
      root.target?.dragExited();
      root.target = next;
      next?.dragEntered(root.payload);
    }
    if (next) {
      const local = root.fromGlobal(next, root.position);
      next.dragMoved(local.x, local.y, root.payload);
    }
  }

  function addDropArea(area) {
    root.dropAreas = root.dropAreas.concat([area]);
  }

  function removeDropArea(area) {
    if (root.target === area)
      root.target = null;
    root.dropAreas = root.dropAreas.filter(other => other !== area);
  }
}
