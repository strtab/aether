import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.bar
import qs.modules.bar.tray
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Bar content region
  id: root

  property int itemSpacing: 10
  // A menu is open or a slot is dragged: an auto-hidden bar has to stay on screen
  readonly property bool busy: powerMenu.open || statusSlots.busy

  function closeMenus() {
    powerMenu.dismiss();
    statusSlots.dismissMenus();
  }

  // Background shadow
  Loader {
    active: Config.options.bar.background.enable && Config.options.bar.background.style != 2
    anchors.fill: barBackground
    sourceComponent: StyledRectangularShadow {
      anchors.fill: undefined // The loader's anchors act on this, and this should not have any anchor
      target: barBackground
    }
  }

  // Background
  Rectangle {
    id: barBackground
    anchors {
      fill: parent
      margins: 0
    }
    color: Config.options.bar.background.enable ? Appearance.colors.colMenubarBackground : "transparent"
  }

  FocusedScrollMouseArea {
    id: leading

    anchors {
      top: parent.top
      bottom: parent.bottom
      left: parent.left
    }

    implicitWidth: 10
    implicitHeight: Appearance.sizes.baseBarHeight

    onScrollDown: Brightness.decreaseBrightness()
    onScrollUp: Brightness.increaseBrightness()
    onMovedAway: GlobalStates.osdBrightnessOpen = false

    // Visual content
    ScrollHint {
      reveal: leading.hovered
      icon: Hyprsunset.gamma === 100 ? "light_mode" : "wb_twilight"
      tooltipText: Translation.tr("Scroll to change brightness")
      side: "left"
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      color: Appearance.colors.onMenubarBackground
    }
  }

  RowLayout { // Left side: power button and the active application
    id: leadingGroup

    anchors {
      top: parent.top
      bottom: parent.bottom
      left: parent.left
      right: trailingGroup.left
      leftMargin: root.itemSpacing
      rightMargin: root.itemSpacing
    }
    spacing: root.itemSpacing

    BarButton {
      id: powerButton
      Layout.fillHeight: true
      active: powerMenu.open
      onClicked: {
        statusSlots.dismissMenus();
        powerMenu.toggleFor(powerButton);
      }

      MaterialSymbol {
        text: "power_settings_new"
        iconSize: 14
        color: powerButton.color
      }
    }
    Workspaces {
      visible: Config.options?.bar?.workspaces?.enable
    }
    ActiveWindow {
      Layout.fillWidth: true
      Layout.fillHeight: true
    }
  }

  FocusedScrollMouseArea { // Right side
    id: trailing

    anchors {
      top: parent.top
      bottom: parent.bottom
      right: parent.right
    }

    implicitWidth: 10
    implicitHeight: Appearance.sizes.baseBarHeight

    onScrollDown: Audio.decrementVolume()
    onScrollUp: Audio.incrementVolume()
    onMovedAway: GlobalStates.osdVolumeOpen = false

    // Visual content
    ScrollHint {
      reveal: trailing.hovered
      icon: "volume_up"
      tooltipText: Translation.tr("Scroll to change volume")
      side: "right"
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      color: Appearance.colors.onMenubarBackground
    }
  }

  RowLayout { // Right side: menu bar extras, control center and clock
    id: trailingGroup

    anchors {
      top: parent.top
      bottom: parent.bottom
      right: parent.right
      rightMargin: root.itemSpacing
    }
    spacing: 2

    SysTray { // Overflow popup only, the pinned icons are slots
      visible: TrayService.unpinnedItems.length > 0
      pinnedItems: []
      implicitHeight: 24
      Layout.alignment: Qt.AlignVCenter
    }

    MenuBarSlots {
      id: statusSlots
      Layout.fillHeight: true
      onCloseOtherMenus: powerMenu.dismiss()
    }

    BarButton { // Control center (right sidebar)
      id: controlCenterButton
      Layout.fillHeight: true
      active: GlobalStates.sidebarRightOpen || statusSlots.editing
      tooltipText: Translation.tr("Control center | Right-click to edit the menu bar")
      onClicked: {
        root.closeMenus();
        GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
      }
      onRightClicked: statusSlots.toggleEditMenu(controlCenterButton)

      MaterialSymbol {
        text: "tune"
        iconSize: 14
        color: controlCenterButton.color
      }
    }

    BarButton { // Clock
      id: clockButton
      visible: Config.options.bar?.clock?.enable
      Layout.fillHeight: true
      active: GlobalStates.notificationCenterOpen
      onClicked: {
        root.closeMenus();
        GlobalStates.notificationCenterOpen = !GlobalStates.notificationCenterOpen;
      }

      ClockWidget {
        color: clockButton.color
      }
    }
  }

  // The left-most menu, in the place of the Apple menu
  PopupMenu {
    id: powerMenu
    edge: Edges.Bottom
    gap: 4
    menuWidth: 240

    PopupMenuItem {
      label: Translation.tr("Lock screen")
      onTriggered: Session.lock()
    }
    PopupMenuItem {
      label: Translation.tr("Sleep")
      onTriggered: Session.suspend()
    }
    PopupMenuSeparator {}
    PopupMenuItem {
      // The session screen asks for the action, and shows the running download warnings
      label: Translation.tr("Shut down, restart, log out…")
      onTriggered: GlobalStates.sessionOpen = true
    }
  }
}
