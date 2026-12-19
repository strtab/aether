import QtQuick
import qs.modules.common
import qs.modules.common.widgets

// Muted non-selectable section header row (10d): hierarchy through text
// opacity, no border or fill.
Column {
  id: root

  property string text: ""

  StyledText {
    height: 24
    leftPadding: 12
    style: Appearance.font.style.caption2
    color: Appearance.colors.colSubtext
    opacity: 0.6
    verticalAlignment: Text.AlignVCenter
    text: root.text
  }
}
