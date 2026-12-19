import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// Floating footer pill over the results list (bottom right): primary action
// + Enter hint, "Actions" + Ctrl K hint. Same surface tokens as Keycap.
Rectangle {
  id: root

  implicitWidth: rowLayout.implicitWidth + 16
  implicitHeight: rowLayout.implicitHeight + 8

  radius: Appearance.rounding.full
  color: Appearance.colors.colSurfaceContainerHigh
  border.width: 1
  border.color: Appearance.colors.colHairline

  RowLayout {
    id: rowLayout
    anchors.centerIn: parent
    spacing: 12

    RowLayout {
      spacing: 4
      Keycap {
        text: Translation.tr("Enter")
      }
      StyledText {
        style: Appearance.font.style.caption1
        color: Appearance.colors.colSubtext
        text: Translation.tr("Open")
      }
    }

    RowLayout {
      spacing: 4
      Keycap {
        text: "Ctrl K"
      }
      StyledText {
        style: Appearance.font.style.caption1
        color: Appearance.colors.colSubtext
        text: Translation.tr("Actions")
      }
    }
  }
}
