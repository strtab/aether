import QtQuick
import QtQuick.Layouts
import qs.modules.common

// Thin line between groups of rows in a PopupMenu
Item {
  Layout.fillWidth: true
  // The space around the line is part of the height, so it is kept inside a Loader
  implicitHeight: 7

  Rectangle {
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.verticalCenter: parent.verticalCenter
    height: 1
    color: Appearance.m3colors.m3surfaceContainerHighest
  }
}
