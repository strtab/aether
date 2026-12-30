import QtQuick
import qs.services

// Target for items dragged with GlobalDragArea, from any window of the shell.
// It is a plain Item: it takes no pointer input, so it can cover other items.
Item {
  id: root

  // Kinds of drags that are accepted, empty accepts everything
  property var keys: []
  readonly property bool containsDrag: DragService.target === root

  signal dragEntered(var payload)
  // x, y: cursor in the coordinates of this area
  signal dragMoved(real x, real y, var payload)
  signal dragExited
  signal dropped(var payload, real x, real y)

  function accepts(dragKeys) {
    return root.keys.length === 0 || root.keys.some(key => dragKeys.includes(key));
  }

  Component.onCompleted: DragService.addDropArea(root)
  Component.onDestruction: DragService.removeDropArea(root)
}
