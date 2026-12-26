import QtQuick
import QtQuick.Layouts
import qs.modules.common

// Slider row of a PopupMenu with an icon at each end, value from 0 to 1
RowLayout {
  id: item

  property real value: 0
  property string leftIcon: ""
  property string rightIcon: ""
  signal moved(real value)

  Layout.fillWidth: true
  Layout.leftMargin: 10
  Layout.rightMargin: 10
  spacing: 6
  opacity: item.enabled ? 1 : 0.45

  MaterialSymbol {
    text: item.leftIcon
    iconSize: 12
    color: Appearance.colors.colOnLayer1
  }
  StyledSlider {
    Layout.fillWidth: true
    implicitHeight: 28
    value: item.value
    onMoved: item.moved(value)
  }
  MaterialSymbol {
    text: item.rightIcon
    iconSize: 12
    color: Appearance.colors.colOnLayer1
  }
}
