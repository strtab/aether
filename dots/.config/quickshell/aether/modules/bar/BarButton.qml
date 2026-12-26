import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets

// Menu bar button without a background: hover, or its open panel, lights up the content.
// Children bind their color to the `color` of the button.
Item {
  id: button

  // The panel or menu of this button is open
  property bool active: false
  property string tooltipText: ""
  readonly property bool hovered: area.containsMouse
  property color color: (button.hovered || button.active) ? Appearance.colors.colMenubarHighlight : Appearance.colors.onMenubarBackground

  default property alias content: holder.data

  signal clicked
  signal rightClicked

  implicitWidth: holder.width + 12
  implicitHeight: Appearance.sizes.barHeight
  opacity: area.pressed ? 0.6 : 1

  Behavior on color {
    animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
  }

  Item {
    id: holder
    anchors.centerIn: parent
    width: childrenRect.width
    height: childrenRect.height
  }

  PopupToolTip {
    extraVisibleCondition: button.tooltipText.length > 0 && button.hovered && !button.active
    anchorEdges: Edges.Bottom
    text: button.tooltipText
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => mouse.button === Qt.RightButton ? button.rightClicked() : button.clicked()
  }
}
