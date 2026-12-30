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
  // The snapshot is on screen, so the original can be hidden
  readonly property bool ghostShown: root.isDragging && DragService.source === root && DragService.ghostReady

  // Internal state
  property bool isDragging: false
  property bool wasDragged: false
  property point pressPos

  signal dragStarted
  // x, y: cursor in the coordinates of this area, it may be outside of it
  signal dragMoved(real x, real y)
  // dropArea is the GlobalDropArea under the cursor, or null
  signal dropped(Item dropArea)
  signal dragCanceled
  // A click that was not a drag
  signal tapped(int button)

  preventStealing: true

  onPressed: mouse => {
    if (!root.isDragging)
      root.wasDragged = false;
    if (mouse.button === Qt.LeftButton)
      root.pressPos = Qt.point(mouse.x, mouse.y);
  }

  onPositionChanged: mouse => {
    if (!root.dragEnabled || !(mouse.buttons & Qt.LeftButton))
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
