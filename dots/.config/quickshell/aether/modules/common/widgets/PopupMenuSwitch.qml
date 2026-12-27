import QtQuick
import QtQuick.Layouts
import qs.modules.common

// Row of a PopupMenu with a switch at the right. The menu stays open.
// The switch only shows `checked`: handle `toggled` and change the source of that binding.
Rectangle {
  id: item

  property string label: ""
  // Second line, hidden when empty
  property string description: ""
  // Material Symbols ligature name, hidden when empty
  property string icon: ""
  property bool checked: false
  // Title row of a menu section
  property bool header: false
  signal toggled

  implicitWidth: Math.ceil(row.implicitWidth) + row.anchors.leftMargin + row.anchors.rightMargin
  Layout.fillWidth: true
  Layout.preferredHeight: item.description.length > 0 ? 42 : 32
  radius: Appearance.rounding.unsharpen
  color: area.containsMouse && !item.header ? Appearance.colors.colLayer1Hover : "transparent"
  opacity: item.enabled ? 1 : 0.45

  RowLayout {
    id: row
    anchors.fill: parent
    anchors.leftMargin: 10
    anchors.rightMargin: 8
    spacing: 8

    MaterialSymbol {
      visible: item.icon.length > 0
      text: item.icon
      iconSize: 12
      color: Appearance.colors.colOnLayer1
    }

    ColumnLayout {
      Layout.fillWidth: true
      spacing: 0

      StyledText {
        Layout.fillWidth: true
        text: item.label
        elide: Text.ElideRight
        color: Appearance.colors.colOnLayer1
        style: Typography.style.menu
        font.weight: item.header ? Font.Bold : Typography.style.menu.weight
      }
      StyledText {
        Layout.fillWidth: true
        visible: item.description.length > 0
        text: item.description
        elide: Text.ElideRight
        color: Appearance.colors.colSubtext
        style: Typography.style.footnote
      }
    }

    StyledSwitch {
      scale: 0.6
      checked: item.checked
    }
  }

  // Above the switch, so the switch never changes its own state
  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: item.toggled()
  }
}
