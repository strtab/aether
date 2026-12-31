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
  // The key is gone and the slot plays its leave animation
  required property bool leaving
  // MenuBarSlots: drag state and menus
  required property var bar

  readonly property string kind: slot.key.split(":")[0]
  readonly property string name: slot.key.slice(slot.kind.length + 1)
  readonly property SystemTrayItem trayItem: MenuBarItems.trayByKey[slot.key] ?? null
  readonly property bool removable: slot.kind !== "tray"
  // Place among the shown keys, -1 while leaving. index also counts leaving slots.
  readonly property int position: MenuBarItems.keys.indexOf(slot.key)
  // Hidden behind the collapse arrow, at once and without animation. It goes by the place in the
  // model, so a leaving slot stays hidden.
  readonly property bool tucked: slot.bar.hiding && slot.index < slot.bar.arrowSlot
  // QuickToggleModel, created for toggle slots only
  property QtObject toggle: null
  // Outlives the tray item, so the icon is there while the slot leaves
  property string lastTrayIcon: ""

  property real glowStrength: 0.5
  property real bloomRadius: 0.1

  Binding {
    target: slot
    property: "lastTrayIcon"
    value: slot.trayItem?.icon ?? ""
    when: slot.trayItem !== null
    restoreMode: Binding.RestoreNone
  }

  // ------------------------------------------------------------- presence

  readonly property bool available: slot.kind === "toggle" ? (slot.toggle?.available ?? false) : slot.key !== "indicator:battery" || Battery.available
  // On the bar: not removed and backed by the system. Collapsing is not a part of it.
  readonly property bool shown: !slot.leaving && slot.available
  // Ready to be removed from the model
  readonly property bool gone: slot.leaving && slot.widthFactor === 0
  // Width at rest, the spacing between the slots is a part of it
  readonly property real fullWidth: content.implicitWidth + 12 + slot.bar.spacing
  // Same as in the dock: presence drives opacity and scale, widthFactor the room in the row
  property real presence: 0.0
  property real widthFactor: 0.0
  // 0 while the slot is dragged and its ghost is on screen
  property real liftFactor: (slot.bar.dragLifted && slot.bar.dragSlot === slot) ? 0.0 : 1.0

  visible: slot.widthFactor > 0 && !slot.tucked
  width: Math.round(slot.fullWidth * slot.widthFactor * slot.liftFactor)
  implicitWidth: slot.width
  clip: slot.widthFactor < 1.0 || slot.liftFactor < 1.0
  scale: 0.7 + 0.3 * slot.presence

  Behavior on presence {
    enabled: slot.bar.populated
    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
  }

  Behavior on widthFactor {
    enabled: slot.bar.populated
    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
  }

  Behavior on liftFactor {
    enabled: !slot.bar.dragSnap
    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
  }

  // A removed slot zooms and fades out, then gives up its room. A created one does the same
  // backwards: it makes room first, then zooms and fades in.
  function applyShown() {
    collapseTimer.stop();
    zoomInTimer.stop();
    if (slot.shown) {
      // No waiting for the first slots, or when the room is still there
      const instant = !slot.bar.populated || slot.widthFactor === 1.0;
      slot.widthFactor = 1.0;
      if (instant)
        slot.presence = 1.0;
      else
        zoomInTimer.restart();
    } else {
      slot.presence = 0.0;
      if (slot.widthFactor > 0)
        collapseTimer.restart();
    }
  }

  // Set once the slot may animate, shown changes already while the slot is being created
  property bool born: false

  function appear() {
    slot.born = true;
    slot.applyShown();
  }

  onShownChanged: {
    if (slot.born)
      slot.applyShown();
  }
  onGoneChanged: {
    if (slot.gone)
      Qt.callLater(slot.bar.purge);
  }

  Timer {
    id: collapseTimer
    interval: Appearance.animation.elementMoveFast.duration
    onTriggered: slot.widthFactor = 0.0
  }

  Timer {
    id: zoomInTimer
    interval: Appearance.animation.elementMoveFast.duration
    onTriggered: slot.presence = 1.0
  }

  Component.onCompleted: {
    if (slot.kind === "toggle")
      slot.toggle = MenuBarItems.createToggle(slot.name, slot);
    // A slot added later is shown a moment later, the Behaviors do not animate before that
    if (slot.bar.populated)
      Qt.callLater(() => slot.appear());
    else
      slot.appear();
  }

  // ------------------------------------------------------------- highlight

  readonly property bool hovered: area.containsMouse
  readonly property bool modeOn: (slot.toggle?.toggled ?? false) && MenuBarItems.modeToggles.includes(slot.name)
  readonly property bool lit: slot.hovered || slot.modeOn || slot.dragged || slot.bar.menuSlot === slot

  // The icon keeps its base color; the lit state is shown as a bloom halo around it
  readonly property color color: Appearance.colors.onMenubarBackground

  // ------------------------------------------------------------------- drag

  readonly property bool dragged: slot.bar.dragSlot === slot
  // Slides aside for the gap: the slots left of it move further left
  property real gapOffset: (slot.bar.gapIndex >= 0 && slot.index < slot.bar.gapIndex) ? -slot.bar.dragWidth : 0

  Behavior on gapOffset {
    enabled: !slot.bar.dragSnap
    NumberAnimation {
      duration: Appearance.animation.hover.duration
      easing.type: Easing.OutQuad
    }
  }

  transform: Translate {
    x: slot.gapOffset
  }
  opacity: area.ghostShown ? 0 : slot.presence * (area.pressed && !area.dragging ? 0.6 : 1)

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

    property real glow: slot.lit ? slot.glowStrength : 0
    Behavior on glow {
      NumberAnimation {
        duration: Appearance.animation.hover.duration
      }
    }

    property vector4d glowColor: Qt.vector4d(Appearance.colors.colMenubarHighlight.r, Appearance.colors.colMenubarHighlight.g, Appearance.colors.colMenubarHighlight.b, 0.5)
    property vector2d texelSize: Qt.vector2d(1 / width, 1 / height)
    property real radius: slot.bloomRadius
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
        source: slot.lastTrayIcon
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

  GlobalDragArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    enabled: !slot.leaving
    ghostItem: glowLayer
    keys: ["menubar-item"]
    payload: slot.key

    onDragStarted: slot.bar.beginDrag(slot)

    onGhostShownChanged: {
      if (area.ghostShown)
        slot.bar.liftSlot();
    }

    onDragMoved: (x, y) => {
      const cursor = slot.mapToItem(slot.bar, x, y);
      slot.bar.updateDrag(cursor.x, cursor.y);
      DragService.ghostOpacity = slot.bar.dragOffBar ? 0.35 : 1;
    }

    onDropped: slot.bar.finishDrag(true)
    onDragCanceled: slot.bar.finishDrag(false)

    onTapped: button => {
      if (button === Qt.LeftButton)
        slot.activate();
      else
        slot.bar.openMenu(slot);
    }
  }
}
