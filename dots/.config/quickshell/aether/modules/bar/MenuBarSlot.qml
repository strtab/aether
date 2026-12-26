pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import Qt5Compat.GraphicalEffects
import qs
import qs.services
import qs.modules.bar
import qs.modules.bar.tray
import qs.modules.common
import qs.modules.common.widgets

// One menu bar extra: a tray icon, a system toggle or an indicator.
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
  // QuickToggleModel, created for toggle slots only
  property QtObject toggle: null

  Component.onCompleted: {
    if (slot.kind === "toggle")
      slot.toggle = MenuBarItems.createToggle(slot.name, slot);
  }
  Component.onDestruction: {
    if (trayMenu.item)
      GlobalFocusGrab.removeDismissable(trayMenu.item);
  }

  visible: slot.kind === "toggle" ? (slot.toggle?.available ?? false) : slot.key !== "indicator:battery" || Battery.available
  implicitWidth: content.implicitWidth + 12
  width: implicitWidth

  // ------------------------------------------------------------- highlight

  readonly property bool hovered: area.containsMouse
  readonly property bool modeOn: (slot.toggle?.toggled ?? false) && MenuBarItems.modeToggles.includes(slot.name)
  readonly property bool lit: slot.hovered || slot.modeOn || slot.dragged || slot.bar.menuSlot === slot || trayMenu.active

  property color color: slot.lit ? Appearance.colors.colMenubarHighlight : Appearance.colors.onMenubarBackground

  Behavior on color {
    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
  }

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

  Loader {
    id: content
    anchors.centerIn: parent
    sourceComponent: {
      if (slot.kind === "tray")
        return trayContent;
      if (slot.kind === "toggle")
        return toggleContent;
      return slot.name === "battery" ? batteryContent : keyboardContent;
    }
  }

  Component {
    id: trayContent
    Item {
      id: trayIconBox
      readonly property bool tinted: Config.options.tray.monochromeIcons || slot.lit
      implicitWidth: 18
      implicitHeight: 18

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

  function activate() {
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

  readonly property bool trayMenuOpen: trayMenu.active

  function openTrayMenu() {
    trayMenu.active = true;
  }

  function closeTrayMenu() {
    trayMenu.item?.close();
  }

  // The menu provided by the application, with the Pin / Unpin entry
  Loader {
    id: trayMenu
    active: false
    sourceComponent: SysTrayMenu {
      id: menuWindow
      Component.onCompleted: this.open()
      trayItemMenuHandle: slot.trayItem?.menu ?? null
      trayItemId: slot.trayItem?.id ?? ""
      anchor {
        window: slot.QsWindow.window
        item: slot
        gravity: Edges.Bottom
        edges: Edges.Bottom
      }
      onMenuOpened: window => GlobalFocusGrab.addDismissable(window)
      onMenuClosed: {
        GlobalFocusGrab.removeDismissable(menuWindow);
        trayMenu.active = false;
      }
    }
  }

  Connections {
    target: GlobalFocusGrab
    enabled: trayMenu.active
    function onDismissed() {
      slot.closeTrayMenu();
    }
  }

  PopupToolTip {
    extraVisibleCondition: text.length > 0 && slot.hovered && !slot.bar.busy
    anchorEdges: Edges.Bottom
    text: {
      if (slot.kind === "tray")
        return slot.trayItem ? TrayService.getTooltipForItem(slot.trayItem) : "";
      return slot.toggle?.tooltipText ?? "";
    }
  }

  // ----------------------------------------------------------------- input

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    preventStealing: true
    cursorShape: area.isDragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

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
        slot.bar.beginDrag(slot.index, slot.width);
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
      if (mouse.button === Qt.RightButton)
        slot.bar.openMenu(slot);
      else
        slot.activate();
    }
  }
}
