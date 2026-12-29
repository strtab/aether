pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// Window of DialogService: a macOS style alert in the middle of the screen.
// Enter confirms, Escape or a click outside cancels.
Scope {
  id: root

  // Sizes of the alert, px
  readonly property real dialogWidth: 268
  readonly property real textMargin: 22
  readonly property real buttonMargin: 16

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

      Item {
        anchors.fill: parent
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
          width: root.dialogWidth
          height: column.implicitHeight + 20 + root.buttonMargin

          NumberAnimation on scale {
            from: 0.94
            to: 1
            duration: 150
            easing.type: Easing.OutCubic
          }

          StyledRectangularShadow {
            target: background
            blur: 32
            offset: Qt.vector2d(0, 10)
            color: ColorUtils.applyAlpha(Appearance.m3colors.m3shadow, 0.45)
          }

          Squircle {
            id: background
            anchors.fill: parent
            radius: 32
            color: Appearance.m3colors.m3surfaceContainerHigh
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
            anchors.topMargin: 20
            spacing: 0

            Rectangle {
              Layout.leftMargin: root.textMargin
              Layout.bottomMargin: 18
              visible: glyph.text.length > 0
              implicitWidth: 62
              implicitHeight: 62
              radius: width / 2
              color: ColorUtils.applyAlpha(Appearance.m3colors.m3onSurface, 0.6)

              MaterialSymbol {
                id: glyph
                anchors.centerIn: parent
                text: DialogService.request?.icon ?? ""
                iconSize: 33
                font.variableAxes: ({ "FILL": 0, "wght": 250, "opsz": 48 })
              }
            }

            DialogText {
              text: DialogService.request?.title ?? ""
              font.weight: Font.Bold
            }

            DialogText {
              Layout.topMargin: 10
              visible: text.length > 0
              text: {
                const message = DialogService.request?.message ?? "";
                return typeof message === "function" ? message(DialogService.remaining) : message;
              }
            }

            RowLayout {
              Layout.topMargin: 16
              Layout.leftMargin: root.buttonMargin
              Layout.rightMargin: root.buttonMargin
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

  component DialogText: StyledText {
    Layout.fillWidth: true
    Layout.leftMargin: root.textMargin
    Layout.rightMargin: root.textMargin
    horizontalAlignment: Text.AlignLeft
    wrapMode: Text.Wrap
    color: Appearance.m3colors.m3onSurface
    style: Typography.style.menu
    font.weight: Font.Normal
  }

  component ActionButton: Rectangle {
    id: button

    property string text: ""
    property bool primary: false
    signal clicked

    // Equal widths
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.preferredHeight: 28
    radius: height / 2
    color: {
      if (button.primary)
        return area.containsMouse ? Appearance.colors.colPrimaryHover : Appearance.colors.colPrimary;
      return area.containsMouse ? Appearance.colors.colLayer3Hover : Appearance.colors.colLayer3;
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
