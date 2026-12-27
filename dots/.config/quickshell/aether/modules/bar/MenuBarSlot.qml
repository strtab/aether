pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Qt5Compat.GraphicalEffects
import qs
import qs.services
import qs.modules.bar
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// One menu bar extra: a tray icon, a system toggle, an indicator or the collapse arrow.
// It has no button background, the icon or text itself is highlighted.
Item {
  id: slot

  required property string key
  required property int index
  // MenuBarSlots: drag state and menus
  required property var bar

  readonly property string kind: slot.key.split(":")[0]
  readonly property string name: slot.key.slice(slot.kind.length + 1)
  readonly property SystemTrayItem trayItem: MenuBarItems.trayByKey[slot.key] ?? null
  readonly property bool removable: slot.kind !== "tray"
  // Hidden behind the collapse arrow
  readonly property bool tucked: slot.bar.hiding && slot.index < slot.bar.arrowIndex
  // QuickToggleModel, created for toggle slots only
  property QtObject toggle: null

  Component.onCompleted: {
    if (slot.kind === "toggle")
      slot.toggle = MenuBarItems.createToggle(slot.name, slot);
  }

  visible: !slot.tucked && (slot.kind === "toggle" ? (slot.toggle?.available ?? false) : slot.key !== "indicator:battery" || Battery.available)
  implicitWidth: content.implicitWidth + 12
  width: implicitWidth

  // ------------------------------------------------------------- highlight

  readonly property bool hovered: area.containsMouse
  readonly property bool modeOn: (slot.toggle?.toggled ?? false) && MenuBarItems.modeToggles.includes(slot.name)
  readonly property bool lit: slot.hovered || slot.modeOn || slot.dragged || slot.bar.menuSlot === slot

  // The icon keeps its base color; the lit state is shown as a bloom halo around it
  readonly property color color: Appearance.colors.onMenubarBackground

  // ------------------------------------------------------------ drag shift

  property real dragXOffset: 0
  property real dragYOffset: 0
  readonly property bool dragged: slot.index === slot.bar.dragSourceIndex
  property real shiftOffset: {
    const source = slot.bar.dragSourceIndex;
    const target = slot.bar.dragTargetIndex;
    if (source === -1 || slot.dragged)
      return 0;
    // Dragged off the bar: the slots close up towards the right edge
    if (slot.bar.dragRemoving)
      return slot.index < source ? slot.bar.dragWidth : 0;
    if (slot.index > source && slot.index <= target)
      return -slot.bar.dragWidth;
    if (slot.index >= target && slot.index < source)
      return slot.bar.dragWidth;
    return 0;
  }

  Behavior on shiftOffset {
    enabled: !slot.bar.dragSnap
    NumberAnimation {
      duration: Appearance.animation.hover.duration
      easing.type: Easing.OutQuad
    }
  }

  transform: Translate {
    x: slot.dragged ? slot.dragXOffset : slot.shiftOffset
    y: slot.dragged ? slot.dragYOffset : 0
  }
  z: slot.dragged ? 100 : 0
  opacity: slot.dragged && slot.bar.dragRemoving ? 0.35 : (area.pressed && !area.isDragging ? 0.6 : 1)

  // --------------------------------------------------------------- content

  // Wrapper sized with padding so the bloom halo has room around the icon
  Item {
    id: glowLayer
    anchors.centerIn: parent
    width: content.implicitWidth + 12
    height: content.implicitHeight + 12

    Loader {
      id: content
      anchors.centerIn: parent
      sourceComponent: {
        if (slot.kind === "arrow")
          return arrowContent;
        if (slot.kind === "tray")
          return trayContent;
        if (slot.kind === "toggle")
          return toggleContent;
        return slot.name === "battery" ? batteryContent : keyboardContent;
      }
    }
  }

  // Renders the content into a texture so the shader can bloom it
  ShaderEffectSource {
    id: glowSource
    sourceItem: glowLayer
    live: true
  }

  ShaderEffect {
    anchors.centerIn: parent
    width: glowLayer.width
    height: glowLayer.height
    // Sampler uniforms bind to a property of the same name; the value must be an
    // Image or ShaderEffectSource, not an arbitrary item
    property var source: glowSource

    property real glow: slot.lit ? 0.5 : 0
    Behavior on glow {
      NumberAnimation {
        duration: Appearance.animation.hover.duration
      }
    }

    property vector4d glowColor: Qt.vector4d(Appearance.colors.colMenubarHighlight.r, Appearance.colors.colMenubarHighlight.g, Appearance.colors.colMenubarHighlight.b, 0.5)
    property vector2d texelSize: Qt.vector2d(1 / width, 1 / height)
    property real radius: 0.5
    property real intensity: glow

    fragmentShader: Qt.resolvedUrl(FileUtils.trimFileProtocol(`${Directories.assetsPath}/shaders/bloom.frag.qsb`))
  }

  Component {
    id: arrowContent
    MaterialSymbol {
      // Points left while slots are hidden there, right while they can be hidden
      text: slot.bar.hiding ? "chevron_left" : "chevron_right"
      iconSize: 14
      color: slot.color
    }
  }

  Component {
    id: trayContent
    Item {
      id: trayIconBox
      readonly property bool tinted: Config.options.tray.monochromeIcons
      implicitWidth: 16
      implicitHeight: 16

      IconImage {
        id: trayIcon
        anchors.fill: parent
        source: slot.trayItem?.icon ?? ""
        visible: !trayIconBox.tinted
        IconReload {}
      }
      ColorOverlay {
        anchors.fill: trayIcon
        source: trayIcon
        color: slot.color
        visible: trayIconBox.tinted
      }
    }
  }

  Component {
    id: toggleContent
    MaterialSymbol {
      text: slot.toggle?.icon ?? ""
      iconSize: 14
      fill: slot.lit ? 1 : 0
      color: slot.color
    }
  }

  Component {
    id: batteryContent
    BatteryIndicator {
      color: slot.color
    }
  }

  Component {
    id: keyboardContent
    HyprlandXkbIndicator {
      color: slot.color
    }
  }

  // --------------------------------------------------------------- actions

  // Left click. Sound and Bluetooth open their panel, other toggles switch directly.
  function activate() {
    if (slot.kind === "arrow") {
      slot.bar.closeMenus();
      Config.options.bar.collapseStatusItems = !Config.options.bar.collapseStatusItems;
      return;
    }
    const panel = slot.kind === "toggle" ? slot.bar.panelFor(slot.name) : null;
    if (panel) {
      slot.bar.toggleMenu(panel, slot);
      return;
    }
    if (slot.kind === "tray" && slot.trayItem?.onlyMenu && slot.trayItem.hasMenu) {
      slot.bar.openMenu(slot);
      return;
    }
    slot.bar.closeMenus();
    if (slot.kind === "toggle")
      slot.toggle?.mainAction();
    else if (slot.kind === "indicator")
      GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
    else
      slot.trayItem?.activate();
  }

  // ----------------------------------------------------------------- input

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    preventStealing: true
    cursorShape: area.isDragging ? Qt.ClosedHandCursor : Qt.ArrowCursor

    property point pressPos: Qt.point(0, 0)
    property bool isDragging: false
    property bool dragOccurred: false

    function resetDrag() {
      area.isDragging = false;
      slot.dragXOffset = 0;
      slot.dragYOffset = 0;
    }

    onPressed: mouse => {
      // A drag released outside of the slot gets no click, so the flag is cleared here
      area.dragOccurred = false;
      if (mouse.button !== Qt.LeftButton)
        return;
      area.pressPos = Qt.point(mouse.x, mouse.y);
      area.isDragging = false;
    }

    onPositionChanged: mouse => {
      if (!(mouse.buttons & Qt.LeftButton))
        return;

      if (!area.isDragging) {
        if (Math.hypot(mouse.x - area.pressPos.x, mouse.y - area.pressPos.y) <= 8)
          return;
        area.isDragging = true;
        area.dragOccurred = true;
        slot.bar.beginDrag(slot.index, slot.width, slot.removable);
      }

      // Mapped to the row, so it includes the translate of this slot and cannot feed back
      const cursor = slot.mapToItem(slot.parent, mouse.x, mouse.y);
      slot.dragXOffset = cursor.x - slot.x - area.pressPos.x;
      slot.dragYOffset = Math.max(0, Math.min(12, cursor.y - slot.y - area.pressPos.y));
      slot.bar.updateDrag(cursor.x, cursor.y);
    }

    onReleased: mouse => {
      if (mouse.button !== Qt.LeftButton || !area.isDragging)
        return;
      const bar = slot.bar;
      const key = slot.key;
      bar.beginDragSettle();
      area.resetDrag();
      bar.drop(key);
    }

    onCanceled: {
      area.resetDrag();
      area.dragOccurred = false;
      slot.bar.endDrag();
    }

    onClicked: mouse => {
      if (area.dragOccurred) {
        area.dragOccurred = false;
        return;
      }
      if (mouse.button === Qt.LeftButton)
        slot.activate();
      else
        slot.bar.openMenu(slot);
    }
  }
}
