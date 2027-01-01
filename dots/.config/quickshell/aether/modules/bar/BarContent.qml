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

  // Background
  Rectangle {
    id: barBackground
    anchors {
      fill: parent
      margins: 0
    }
    color: Appearance.colors.colMenubarBackground
  }

  // Soft shadow under an opaque bar, which separates it from the wallpaper
  Rectangle {
    visible: BarColors.background.a > 0.99
    anchors {
      top: barBackground.bottom
      left: parent.left
      right: parent.right
    }
    height: 14
    // Goes away together with an auto-hidden bar
    opacity: Math.max(0, 1 + root.y / Appearance.sizes.barHeight)
    gradient: Gradient {
      GradientStop { position: 0.0; color: "#30000000" }
      GradientStop { position: 0.35; color: "#16000000" }
      GradientStop { position: 1.0; color: "#00000000" }
    }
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
      side: "left"
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      color: Appearance.colors.onMenubarBackground
    }
  }

  RowLayout { // Left side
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
      glowStrength: 0.8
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
          color: Appearance.colors.onMenubarBackground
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
      onClicked: {
        root.closeMenus();
        GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
      }
      onRightClicked: statusSlots.toggleEditMenu(controlCenterButton)

      MaterialSymbol {
        text: "menu"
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

  // "1 second", "58 seconds", never wrapped between the number and the unit
  function secondsText(seconds) {
    const text = seconds === 1 ? Translation.tr("1 second") : Translation.tr("%1 seconds").arg(seconds);
    return text.replace(" ", "\u00a0");
  }

  // Asks before a session action that closes all apps. As on macOS the action
  // runs by itself when the countdown ends.
  function confirmSession(icon, title, countdownText, confirmText, action) {
    const timeout = Config.options.session.confirmTimeout;
    const warning = Translation.tr("All open apps will be closed. Unsaved work may be lost.");
    DialogService.show({
      "icon": icon,
      "title": title,
      "message": timeout > 0 ? seconds => countdownText.arg(root.secondsText(seconds)) : warning,
      "timeout": timeout,
      "confirmText": confirmText,
      "action": action
    });
  }

  // The left-most menu, in the place of the menu
  PopupMenu {
    id: powerMenu
    edge: Edges.Bottom
    implicitWidth: 300

    PopupMenuItem {
      icon: "bedtime"
      label: Translation.tr("Sleep")
      onTriggered: Session.suspend()
    }
    PopupMenuItem {
      label: Translation.tr("Reboot...")
      onTriggered: root.confirmSession("restart_alt", Translation.tr("Are you sure you want to restart your computer now?"), Translation.tr("If you do nothing, the computer will restart automatically in %1."), Translation.tr("Restart"), () => Session.reboot())
    }
    PopupMenuItem {
      label: Translation.tr("Reboot to firmware...")
      onTriggered: root.confirmSession("memory", Translation.tr("Are you sure you want to restart into the firmware setup?"), Translation.tr("If you do nothing, the computer will restart into the firmware setup automatically in %1."), Translation.tr("Restart"), () => Session.rebootToFirmware())
    }
    PopupMenuItem {
      icon: "power_settings_new"
      label: Translation.tr("Shut Down...")
      onTriggered: root.confirmSession("power_settings_new", Translation.tr("Are you sure you want to shut down your computer now?"), Translation.tr("If you do nothing, the computer will shut down automatically in %1."), Translation.tr("Shut Down"), () => Session.poweroff())
    }
    PopupMenuSeparator {}
    PopupMenuItem {
      icon: "lock"
      label: Translation.tr("Lock Screen")
      onTriggered: Session.lock()
      shortcut: "⌃⌘Q"
    }
    PopupMenuItem {
      icon: "account_circle"
      label: Translation.tr("Log Out...")
      onTriggered: root.confirmSession("logout", Translation.tr("Are you sure you want to close all apps and log out now?"), Translation.tr("If you do nothing, you will be logged out automatically in %1."), Translation.tr("Log Out"), () => Session.logout())
    }
  }
}
