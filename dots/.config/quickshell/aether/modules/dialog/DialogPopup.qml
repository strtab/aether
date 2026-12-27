pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Window of DialogService: dims the screen and shows the dialog in its middle.
// Enter confirms, Escape or a click outside cancels.
Scope {
  id: root

  Connections {
    target: GlobalStates
    function onScreenLockedChanged() {
      // A dialog must not wait behind the lock screen
      if (GlobalStates.screenLocked)
        DialogService.cancel();
    }
  }

  Loader {
    active: DialogService.request !== null

    sourceComponent: PanelWindow {
      screen: DialogService.screen
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.namespace: "quickshell:dialog"
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      anchors {
        top: true
        bottom: true
        left: true
        right: true
      }

      Rectangle {
        anchors.fill: parent
        color: Appearance.colors.colScrim
        focus: true

        Keys.onPressed: event => {
          if (event.key === Qt.Key_Escape)
            DialogService.cancel();
          else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            DialogService.accept();
          else
            return;
          event.accepted = true;
        }

        MouseArea {
          anchors.fill: parent
          onClicked: DialogService.cancel()
        }

        Item {
          anchors.centerIn: parent
          width: 280
          height: column.implicitHeight + 40

          NumberAnimation on scale {
            from: 0.94
            to: 1
            duration: 150
            easing.type: Easing.OutCubic
          }

          Squircle {
            anchors.fill: parent
            radius: Appearance.rounding.verylarge
          }

          // Keeps clicks on the dialog from cancelling it
          MouseArea {
            anchors.fill: parent
          }

          ColumnLayout {
            id: column
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 20
            spacing: 8

            MaterialSymbol {
              Layout.alignment: Qt.AlignHCenter
              visible: text.length > 0
              text: DialogService.request?.icon ?? ""
              iconSize: 32
              color: Appearance.colors.colPrimary
            }

            StyledText {
              Layout.fillWidth: true
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.Wrap
              text: DialogService.request?.title ?? ""
              color: Appearance.colors.colOnLayer1
              style: Typography.style.headline
            }

            StyledText {
              Layout.fillWidth: true
              visible: text.length > 0
              horizontalAlignment: Text.AlignHCenter
              wrapMode: Text.Wrap
              text: DialogService.request?.message ?? ""
              color: Appearance.colors.colSubtext
              style: Typography.style.subheadline
            }

            RowLayout {
              Layout.topMargin: 8
              spacing: 8

              ActionButton {
                text: Translation.tr("Cancel")
                onClicked: DialogService.cancel()
              }
              ActionButton {
                primary: true
                text: DialogService.request?.confirmText ?? Translation.tr("OK")
                onClicked: DialogService.accept()
              }
            }
          }
        }
      }
    }
  }

  component ActionButton: Rectangle {
    id: button

    property string text: ""
    property bool primary: false
    signal clicked

    // Equal widths
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.preferredHeight: 30
    radius: height / 2
    color: {
      if (button.primary)
        return area.containsMouse ? Appearance.colors.colPrimaryHover : Appearance.colors.colPrimary;
      return area.containsMouse ? Appearance.colors.colLayer2Hover : Appearance.colors.colLayer2;
    }
    opacity: area.pressed ? 0.8 : 1

    StyledText {
      anchors.centerIn: parent
      text: button.text
      color: button.primary ? Appearance.colors.colOnPrimary : Appearance.colors.colOnLayer1
      style: Typography.style.menu
    }

    MouseArea {
      id: area
      anchors.fill: parent
      hoverEnabled: true
      onClicked: button.clicked()
    }
  }
}
