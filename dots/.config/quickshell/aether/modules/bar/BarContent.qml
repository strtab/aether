import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Services.UPower
import qs
import qs.services
import qs.modules.bar
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Bar content region
  id: root

  property int itemSpacing: 5
  property int sideSpacing: 15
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
      leftMargin: root.sideSpacing
      rightMargin: root.itemSpacing
    }
    spacing: root.sideSpacing - 4

    BarButton {
      id: powerButton
      Layout.fillHeight: true
      active: powerMenu.open
      onClicked: {
        statusSlots.dismissMenus();
        powerMenu.toggleFor(powerButton);
      }

      Item {
        width: 14
        height: 14
        Layout.fillHeight: true
        Layout.fillWidth: true

        Image {
          id: icon
          anchors.fill: parent
          source: `${Directories.assetsPath}/icons/nixos-lambda.svg`
          sourceSize: Qt.size(parent.width, parent.height)
          visible: false
        }

        ColorOverlay {
          anchors.fill: icon
          source: icon
          color: "#ffffff"
        }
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
      rightMargin: root.sideSpacing
    }
    spacing: 2

    MenuBarSlots {
      id: statusSlots
      spacing: root.itemSpacing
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
        text: "view_cozy"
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

  // Asks before a session action that closes all apps
  function confirmSession(icon, title, confirmText, action) {
    DialogService.show({
      "icon": icon,
      "title": title,
      "message": Translation.tr("All open apps will be closed. Unsaved work may be lost."),
      "confirmText": confirmText,
      "action": action
    });
  }

  // The left-most menu, in the place of the Apple menu
  PopupMenu {
    id: powerMenu
    edge: Edges.Bottom
    gap: 0
    minMenuWidth: 220

    PopupMenuItem {
      icon: "bedtime"
      label: Translation.tr("Sleep")
      onTriggered: Session.suspend()
    }
    PopupMenuItem {
      icon: "restart_alt"
      label: Translation.tr("Restart...")
      onTriggered: root.confirmSession("restart_alt", Translation.tr("Are you sure you want to restart your computer now?"),
                                       Translation.tr("Restart"), () => Session.reboot())
    }
    PopupMenuItem {
      icon: "power_settings_new"
      label: Translation.tr("Shut Down...")
      onTriggered: root.confirmSession("power_settings_new", Translation.tr("Are you sure you want to shut down your computer now?"),
                                       Translation.tr("Shut Down"), () => Session.poweroff())
    }
    PopupMenuItem {
      icon: "memory"
      label: Translation.tr("Reboot to firmware...")
      onTriggered: root.confirmSession("memory", Translation.tr("Are you sure you want to restart into the firmware setup?"),
                                       Translation.tr("Restart"), () => Session.rebootToFirmware())
    }
    PopupMenuSeparator {}
    PopupMenuItem {
      icon: "lock"
      label: Translation.tr("Lock Screen")
      onTriggered: Session.lock()
      shortcut: "⌃⌘Q"
    }
    PopupMenuItem {
      icon: "logout"
      label: Translation.tr("Log Out...")
      onTriggered: root.confirmSession("logout", Translation.tr("Are you sure you want to close all apps and log out now?"),
                                       Translation.tr("Log Out"), () => Session.logout())
    }
  }
}
