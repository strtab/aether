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
  property bool exporting: false
  property var exportImage: null
  // No new drag from the same press after it was handed to other applications
  property bool handedOff: false

  // Copy only: a target must never move or delete the file behind the dragged item
  Drag.dragType: Drag.Automatic
  Drag.supportedActions: Qt.CopyAction
  Drag.proposedAction: Qt.CopyAction
  Drag.onDragFinished: root.exporting = false

  signal dragStarted
  // x, y: cursor in the coordinates of this area, it may be outside of it
  signal dragMoved(real x, real y)
  // dropArea is the GlobalDropArea under the cursor, or null
  signal dropped(Item dropArea)
  signal dragCanceled
  // A click that was not a drag
  signal tapped(int button)

  preventStealing: true

  // Turns the running drag into a native one that other applications accept, offering the file
  // as text/uri-list. There is no way back: the compositor takes the pointer, so this area gets
  // no more events for this press and dragCanceled() ends the drag inside of the shell.
  function startExternalDrag(path) {
    if (!root.isDragging || root.exporting || !path || !root.ghostItem)
      return;
    root.exporting = true;
    const serial = DragService.serial;
    const url = "file://" + path.split("/").map(encodeURIComponent).join("/");
    // A separate snapshot in logical pixels, the one of the ghost is scaled for the screen
    root.ghostItem.grabToImage(result => {
      // The button was released while the snapshot was taken
      if (!root.isDragging || serial !== DragService.serial) {
        root.exporting = false;
        return;
      }
      root.exportImage = result;
      root.Drag.imageSource = result.url;
      root.Drag.hotSpot = DragService.hotSpot;
      root.Drag.mimeData = {
        "text/uri-list": url + "\r\n",
        "text/plain": path,
        [DragService.mimeType]: path
      };
      root.handedOff = true;
      root.isDragging = false;
      DragService.cancel(root);
      root.dragCanceled();
      root.Drag.active = true;
    });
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

  Component.onDestruction: DragService.cancel(root)
}
