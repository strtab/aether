pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts

import qs.services.search
import qs.modules.common
import qs.modules.search
import qs.modules.common.widgets

// Detail view of a result: shows which result is open and lists its actions
// as selectable rows. Port of the Vicinae DetailPanel idea
// (src/ui/qml/detail/DetailPanel.qml, GPL-3.0: content on top, metadata below).
ColumnLayout {
  id: root

  property var entry: SearchNavigator.top?.entry ?? null
  property int selectedIndex: 0

  readonly property int actionCount: entry?.actions?.length ?? 0

  // Reset the selection when a new entry is pushed
  onEntryChanged: selectedIndex = 0

  function moveUp() {
    root.selectedIndex = Math.max(root.selectedIndex - 1, 0);
  }

  function moveDown() {
    root.selectedIndex = Math.min(root.selectedIndex + 1, root.actionCount - 1);
  }

  // Runs the selected action the way a click on its row does: record usage,
  // close the search and execute (SearchItem.onClicked)
  function runSelected() {
    const item = actionList.itemAtIndex(root.selectedIndex);
    if (item)
      item.clicked();
  }

  ColumnLayout { // Header: the result whose detail is shown
    visible: root.entry != null
    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 8
    Layout.topMargin: 8
    spacing: 0

    StyledText {
      Layout.fillWidth: true
      style: Appearance.font.style.callout
      color: Appearance.m3colors.m3onSurface
      elide: Text.ElideRight
      text: root.entry?.name ?? ""
    }

    StyledText {
      Layout.fillWidth: true
      visible: text.length > 0
      style: Appearance.font.style.footnote
      color: Appearance.colors.colSubtext
      elide: Text.ElideRight
      text: root.entry?.comment ?? ""
    }
  }

  ListView { // Actions of the entry
    id: actionList
    Layout.fillWidth: true
    Layout.preferredHeight: Math.min(contentHeight + topMargin + bottomMargin, 400)
    model: root.entry?.actions ?? []
    clip: true
    spacing: 2
    topMargin: 4
    bottomMargin: 10

    delegate: SearchItem {
      required property var modelData
      required property int index
      width: actionList.width
      entry: modelData
      query: ""
      // Action rows are hints, not selectable results in the detail view
      showTypeLabel: false
      // Selection highlight: paint the selected row like a keyboard-focused result
      keyboardDown: root.selectedIndex === index
    }
  }
}