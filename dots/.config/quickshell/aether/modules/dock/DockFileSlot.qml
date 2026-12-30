pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// One slot of the file section: a file or a directory from the config list, or the trash.
// Follows the same layout and magnification protocol as DockSlot (restCenters, iconPx, widthFactor).
Item {
  id: slot

  // Dock PanelWindow: metrics, hover and menu state
  required property var dock

  // Filled in by the owner
  property string slotKey: ""
  property int order: 0
  property bool isTrash: false
  property string label: ""
  property string iconSource: ""
  // Shown when iconSource cannot be loaded (the type icon of an image preview)
  property string fallbackSource: ""
  // The icon is the file itself (an image), so it is not desaturated
  property bool isPreview: false
  // Path of the file or directory. Empty for the trash.
  property string itemPath: ""
  // What the slot stands for on disk, for the trash it is the trash directory
  readonly property string filePath: slot.isTrash ? DockFiles.trashDir : slot.itemPath
  // The slot is a directory: files dropped on it are copied into it
  property bool isDir: false

  // Position in the row. Files come after the apps, the trash comes last.
  readonly property real sortKey: slot.isTrash ? 100000 : 1000 + slot.order
  // The dock reads this on every slot kind
  readonly property bool leaving: false
  readonly property string tooltipText: slot.label

  // ------------------------------------------------------------- presence

  // 0 = collapsed, 1 = full width. A new slot grows from 0, which expands the capsule smoothly
  // (not during startup).
  property real widthFactor: (DockApps.settled && !slot.dock.dropHold) ? 0.0 : 1.0

  Component.onCompleted: slot.widthFactor = 1.0

  Behavior on widthFactor {
    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
  }

  clip: slot.widthFactor < 1.0
  Layout.preferredWidth: Math.round(slot.dock.slotWidth * (slot.iconPx / slot.dock.iconSize) * slot.widthFactor)
  Layout.fillHeight: true
  z: slot.hovered ? 20 : (slot.growSize > 0.01 ? 10 : 0)
  opacity: mouseArea.ghostShown ? 0 : 1

  // ------------------------------------------------------------ drag shift

  property real shiftOffset: {
    const source = slot.dock.dragSourceIndex;
    const target = slot.dock.dragTargetIndex;
    if (source === -1 || target === -1 || slot.sortKey === source)
      return 0;
    if (source < target)
      return (slot.sortKey > source && slot.sortKey <= target) ? -slot.dock.slotWidth : 0;
    if (source > target)
      return (slot.sortKey >= target && slot.sortKey < source) ? slot.dock.slotWidth : 0;
    return 0;
  }

  Behavior on shiftOffset {
    enabled: !slot.dock.dragSnap
    NumberAnimation {
      duration: Appearance.animation.hover.duration
      easing.type: Easing.OutQuad
    }
  }

  // Slides aside for the gap while a file from another application is over the dock. A transform,
  // not a layout width: it moves smoothly in sub-pixel steps, and the capsule width stays the same
  // while the gap moves from one place to another.
  property real gapOffset: slot.dock.gapShift(slot.sortKey)

  Behavior on gapOffset {
    enabled: !slot.dock.dropSnap
    NumberAnimation {
      duration: slot.dock.gapDuration
      easing.type: Easing.OutCubic
    }
  }

  transform: Translate {
    x: slot.shiftOffset + slot.gapOffset
  }

  // ---------------------------------------------------------- magnification

  // Same math as DockSlot: computed against the resting layout, so the zoom does not feed back.
  // The hover is tested against the icon on screen, the size comes from the smoothed state of the dock.
  readonly property real restCenter: slot.dock.restCenters[slot.slotKey] ?? 0
  readonly property bool hovered: slot.dock.pointerOnIcon(slot)

  readonly property real zoomRadius: slot.dock.zoomRadius
  readonly property real zoomPlateau: slot.dock.zoomPlateau

  readonly property real zoomMultiplier: {
    const level = slot.dock.zoomLevel;
    if (level <= 0)
      return 0.0;
    const d = Math.abs(slot.dock.zoomCursor - slot.restCenter) / slot.dock.slotWidth;
    if (d <= slot.zoomPlateau)
      return level;
    if (d >= slot.zoomRadius)
      return 0.0;
    const t = (d - slot.zoomPlateau) / (slot.zoomRadius - slot.zoomPlateau);
    return level * 0.5 * (1.0 + Math.cos(Math.PI * t));
  }

  // A file is dragged over the trash or a directory: the slot is dimmed and shows its tooltip,
  // and the dock stays revealed.
  readonly property bool dropping: slot.dock.dropIntoKey === slot.slotKey

  readonly property real growSize: slot.zoomMultiplier * slot.dock.zoomPx
  readonly property real iconPx: slot.dock.iconSize + slot.growSize
  // Top edge of the icon in slot coordinates
  readonly property real iconTop: slot.height - slot.dock.iconBottomMargin - slot.iconPx

  // ---------------------------------------------------------------- state

  readonly property bool menuTarget: slot.dock.menuOpen && slot.dock.menuFileKey === slot.slotKey
  readonly property bool pressedLeft: mouseArea.pressed && (mouseArea.pressedButtons & Qt.LeftButton) !== 0 && !mouseArea.wasDragged
  readonly property bool dimmed: slot.menuTarget || slot.pressedLeft || slot.dropping
  readonly property bool desaturate: slot.dock.monochrome && !slot.isPreview

  // ---------------------------------------------------------------- icon

  DockIcon {
    id: icon
    anchors.horizontalCenter: parent.horizontalCenter
    anchors.bottom: parent.bottom
    anchors.bottomMargin: slot.dock.iconBottomMargin
    // Resting size, scaled for the magnification (see DockSlot)
    width: slot.dock.iconSize
    height: slot.dock.iconSize
    scale: slot.iconPx / slot.dock.iconSize
    transformOrigin: Item.Bottom
    iconSource: slot.iconSource
    fallbackSource: slot.fallbackSource
    resetToken: DockApps.iconEpoch
    // Fixed raster size so magnification and resizing do not reload the image
    rasterSize: slot.dock.rasterSize

    layer.smooth: true
    layer.mipmap: true
    layer.textureSize: Qt.size(slot.dock.rasterSize, slot.dock.rasterSize)
    layer.enabled: slot.desaturate || slot.dimmed
    layer.effect: MultiEffect {
      saturation: slot.desaturate ? -1 : 0
      brightness: slot.dimmed ? -0.12 : 0
    }
  }

  // ----------------------------------------------------------------- input

  function activate() {
    if (slot.isTrash)
      DockFiles.openTrash();
    else
      DockFiles.open(slot.itemPath);
  }

  GlobalDragArea {
    id: mouseArea
    anchors.fill: parent
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    ghostItem: icon
    keys: ["dock-file"]
    payload: ({
        "path": slot.filePath
      })
    // The trash stays at the end and cannot be dragged
    dragEnabled: !slot.isTrash

    // Clicks are taken only within the width of the icon, matching the hover (see Dock.pointerOnIcon).
    // The full height of the slot is kept.
    containmentMask: QtObject {
      function contains(point: point): bool {
        return point.y >= 0 && point.y <= mouseArea.height && Math.abs(point.x - mouseArea.width / 2) <= slot.iconPx / 2;
      }
    }

    function endDrag() {
      slot.dock.dragSourceIndex = -1;
      slot.dock.dragTargetIndex = -1;
    }

    onDragStarted: {
      slot.dock.dragSourceIndex = slot.sortKey;
      slot.dock.dragTargetIndex = slot.sortKey;
    }

    onDragMoved: (x, y) => {
      const cursor = slot.mapToItem(slot.parent, x, y);
      // Well above the dock the icon is off it: the file can be dropped into other applications
      if (cursor.y < -slot.dock.slotWidth) {
        slot.dock.dragTargetIndex = slot.sortKey;
        mouseArea.startExternalDrag(slot.filePath);
        return;
      }
      slot.dock.dragTargetIndex = 1000 + slot.dock.fileSlotIndexAt(cursor.x);
    }

    onDropped: {
      const source = slot.dock.dragSourceIndex;
      const target = slot.dock.dragTargetIndex;
      const path = slot.itemPath;
      slot.dock.beginDragSettle();
      endDrag();
      if (target !== -1 && target !== source)
        DockFiles.move(path, target - 1000);
    }

    onDragCanceled: endDrag()

    onTapped: button => {
      if (button === Qt.LeftButton)
        slot.activate();
      else
        slot.dock.openFileMenu(slot);
    }
  }
}
