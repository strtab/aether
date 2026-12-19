import QtQuick
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// Small keycap chip for shortcut hints (search bar, footer pill, action panel).
// Purely decorative: the surface, border and text color come from Appearance.
Rectangle {
  id: root

  property string text: ""

  implicitWidth: label.implicitWidth + 10
  implicitHeight: label.implicitHeight + 6

  radius: Appearance.rounding.unsharpenmore
  color: ColorUtils.transparentize(Appearance.colors.colOnSurfaceVariant, 0.92)
  border.width: 1
  border.color: Appearance.colors.colHairline

  StyledText {
    id: label
    anchors.centerIn: parent
    text: root.text
    style: Appearance.font.style.caption1
    color: Appearance.colors.colSubtext
  }
}