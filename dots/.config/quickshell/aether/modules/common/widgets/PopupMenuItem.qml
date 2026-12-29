import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.modules.common

// Row of a PopupMenu: left column (check mark or icon), label, key hint and submenu arrow.
// A click closes the menu first (unless keepOpen), then emits triggered.
Rectangle {
  id: item

  property string label: ""
  property bool danger: false
  // A click leaves the menu open. Follows keepOpen of the menu unless the row sets its own.
  property bool keepOpen: item.menu?.keepOpen ?? false
  // Material Symbols ligature name for the left column
  property string icon: ""
  // Image url for the left column (tray and app icons), used instead of icon
  property string iconSource: ""
  // A checkable row shows mark in the left column instead of an icon
  property bool checkable: false
  property string mark: ""
  // Key hint at the right, for example "⌘Q". Display only, it does not bind the key.
  property string shortcut: ""
  // PopupMenu opened beside this row while the pointer rests on it
  property var subMenu: null
  // Shows an arrow at the right
  property bool submenu: item.subMenu !== null
  signal triggered

  readonly property bool hasLeading: item.checkable || item.icon.length > 0 || item.iconSource.length > 0
  readonly property color textColor: item.danger ? Appearance.colors.colError : Appearance.colors.colOnLayer1
  // The PopupMenu that holds this row
  readonly property var menu: {
    for (let p = item.parent; p; p = p.parent) {
      if (p.popupMenu)
        return p.popupMenu;
    }
    return null;
  }

  implicitWidth: Math.ceil(row.implicitWidth) + row.anchors.leftMargin + row.anchors.rightMargin
  // Also sizes the row inside a Loader, where Layout properties are ignored
  implicitHeight: 28
  Layout.fillWidth: true
  radius: Appearance.rounding.verysmall
  color: area.containsMouse || (item.subMenu?.open ?? false) ? Appearance.m3colors.m3surfaceContainerHigh : "transparent"
  opacity: item.enabled ? 1 : 0.45

  RowLayout {
    id: row
    anchors.fill: parent
    anchors.leftMargin: 10
    anchors.rightMargin: 10
    spacing: 0

    // Left column, it keeps its width while empty so the labels line up
    Item {
      visible: item.hasLeading || (item.menu?.leadingColumn ?? false)
      Layout.preferredWidth: 16
      Layout.preferredHeight: 16
      Layout.rightMargin: 6

      MaterialSymbol {
        anchors.centerIn: parent
        visible: item.checkable || item.iconSource.length === 0
        text: item.checkable ? item.mark : item.icon
        iconSize: 11
        color: item.textColor
      }
      Loader {
        anchors.fill: parent
        active: !item.checkable && item.iconSource.length > 0
        sourceComponent: IconImage {
          source: item.iconSource
          IconReload {}
        }
      }
    }

    StyledText {
      Layout.fillWidth: true
      text: item.label
      elide: Text.ElideRight
      color: item.textColor
      style: Typography.style.menu
    }

    StyledText {
      visible: item.shortcut.length > 0
      Layout.leftMargin: 24
      text: item.shortcut
      color: area.containsMouse ? item.textColor : Appearance.m3colors.m3secondaryContainer
      style: Typography.style.menu
    }

    MaterialSymbol {
      visible: item.submenu
      Layout.leftMargin: 12
      text: "chevron_right"
      iconSize: 12
      color: item.textColor
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    onContainsMouseChanged: {
      if (area.containsMouse)
        item.menu?.hoverRow(item);
    }
    onClicked: {
      if (item.subMenu) {
        item.menu?.showSubmenu(item);
        return;
      }
      if (item.submenu) {
        item.triggered();
        return;
      }
      if (!item.keepOpen)
        item.menu?.dismissAll();
      item.triggered();
    }
  }
}
