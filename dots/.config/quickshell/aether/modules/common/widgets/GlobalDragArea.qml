import QtQuick
import qs.services

// MouseArea that drags an item across the whole screen, see DragService.
// A snapshot of ghostItem follows the cursor above all windows, the area itself stays in place.
MouseArea {
  id: root

  // Item drawn under the cursor. Only its own bounds are captured.
  property Item ghostItem: root.parent
  property var payload: null
  // Matched against GlobalDropArea.keys
  property var keys: []
  property bool dragEnabled: true
  // Distance the pointer has to travel before a press becomes a drag
  property real threshold: 8

  readonly property bool dragging: root.isDragging
  // A snapshot of the item follows the cursor, so the original has to be hidden. This also holds
  // while a drag handed to other applications is running.
  readonly property bool ghostShown: (root.isDragging && DragService.source === root && DragService.ghostReady) || root.Drag.active

  // Internal state
  property bool isDragging: false
  property bool wasDragged: false
  property point pressPos
  // No new drag from the same press after it was handed to other applications
  property bool handedOff: false

  // Copy only: a target must never move or delete the file behind the dragged item
  Drag.dragType: Drag.Automatic
  Drag.supportedActions: Qt.CopyAction
  Drag.proposedAction: Qt.CopyAction
  Drag.onDragFinished: {
    DragService.cancel(root);
    root.externalDragFinished();
  }

  signal dragStarted
  // x, y: cursor in the coordinates of this area, it may be outside of it
  signal dragMoved(real x, real y)
  // dropArea is the GlobalDropArea under the cursor, or null
  signal dropped(Item dropArea)
  signal dragCanceled
  // The drag goes on as a native one, see startExternalDrag()
  signal externalDragStarted
  signal externalDragFinished
  // A click that was not a drag
  signal tapped(int button)

  preventStealing: true

  // Turns the running drag into a native one that other applications accept, offering the file
  // as text/uri-list. There is no way back: the compositor takes the pointer, so this area gets
  // no more events for this press: externalDragStarted() and externalDragFinished() follow.
  // The native drag has no icon of its own: Qt loses its hot spot on Wayland, which would put it
  // beside the cursor. DragOverlay goes on drawing the snapshot with the same grab point.
  function startExternalDrag(path) {
    // Without the snapshot there would be no icon at all, a later move tries again
    if (!root.isDragging || !path || !DragService.ghostReady)
      return;
    const url = "file://" + path.split("/").map(encodeURIComponent).join("/");
    root.Drag.mimeData = {
      "text/uri-list": url + "\r\n",
      "text/plain": path,
      [DragService.mimeType]: path
    };
    root.handedOff = true;
    root.isDragging = false;
    DragService.handOver(root);
    root.externalDragStarted();
    root.Drag.active = true;
  }

  onPressed: mouse => {
    if (!root.isDragging)
      root.wasDragged = false;
    if (mouse.button === Qt.LeftButton)
      root.handedOff = false;
    if (mouse.button === Qt.LeftButton)
      root.pressPos = Qt.point(mouse.x, mouse.y);
  }

  onPositionChanged: mouse => {
    if (root.handedOff || !root.dragEnabled || !(mouse.buttons & Qt.LeftButton))
      return;

    if (!root.isDragging) {
      if (Math.hypot(mouse.x - root.pressPos.x, mouse.y - root.pressPos.y) <= root.threshold)
        return;
      root.isDragging = true;
      root.wasDragged = true;
      root.dragStarted();
      DragService.start(root, root.ghostItem, root.pressPos.x, root.pressPos.y);
    }

    DragService.move(root, mouse.x, mouse.y);
    root.dragMoved(mouse.x, mouse.y);
  }

  onReleased: mouse => {
    if (mouse.button !== Qt.LeftButton || !root.isDragging)
      return;
    root.isDragging = false;
    root.dropped(DragService.finish(root));
  }

  onCanceled: {
    root.wasDragged = false;
    if (!root.isDragging)
      return;
    root.isDragging = false;
    DragService.cancel(root);
    root.dragCanceled();
  }

  onClicked: mouse => {
    if (root.wasDragged)
      root.wasDragged = false;
    else
      root.tapped(mouse.button);
  }

  // The closed hand has to stay when the pointer leaves this area, and Qt takes the cursor from
  // the item under the pointer. So while dragging an item is put on top of the window, much larger
  // than the window so that it covers the pointer outside of it too. It takes no input.
  MouseArea {
    parent: root.isDragging ? root.Window.contentItem : root
    visible: root.isDragging
    x: -20000
    y: -20000
    width: 40000
    height: 40000
    z: 100000
    acceptedButtons: Qt.NoButton
    cursorShape: Qt.ClosedHandCursor
  }

  Component.onDestruction: DragService.cancel(root)
}
