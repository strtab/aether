pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Action panel for the selected search result: lists the result's actions with
// a filter field below (Vicinae ActionListPanel idea, src/ui/qml/actions/
// ActionListPanel.qml, GPL-3.0: list + bottom filter bar, first action
// auto-selected, Up/Down/Enter/Esc handled from the filter field).
ColumnLayout {
  id: root

  // Result whose actions are listed; null = panel closed. The state lives in
  // the LauncherSearch facade so the input field and result delegates can open it.
  property var entry: LauncherSearch.actionPanelEntry
  property string filterText: ""

  // Case-insensitive substring filter. Vicinae filters through its model with a
  // debounce; action lists here are short, so a direct binding is enough.
  // shortcut: substring matching only, upgrade to fuzzy if action lists grow
  property var filteredActions: (root.entry?.actions ?? []).filter(action => root.filterText === "" || action.name.toLowerCase().includes(root.filterText.toLowerCase()))

  // Auto-select the first action when the panel opens or the filter changes
  // (Vicinae selects the first selectable item on model reset)
  onFilteredActionsChanged: actionList.currentIndex = filteredActions.length > 0 ? 0 : -1

  onVisibleChanged: {
    if (visible) {
      filterInput.text = ""; // fires onTextChanged -> filterText = ""
      filterText = "";
      filterInput.forceActiveFocus();
    }
  }

  // Popover over the footer pill: same surface tokens as the window and the
  // pill (m3surfaceContainer + hairline), rows carry keycaps on the right
  ListView {
    id: actionList
    Layout.fillWidth: true
    Layout.margins: 8
    Layout.preferredHeight: Math.min(contentHeight + topMargin + bottomMargin, 400)
    model: root.filteredActions
    clip: true
    spacing: 0
    topMargin: 4
    bottomMargin: 4

    delegate: SearchItem {
      required property var modelData
      required property int index
      width: actionList.width
      entry: modelData
      query: ""
      // Action rows are hints, not results
      showTypeLabel: false
      // Selection highlight: paint the current row like a keyboard-focused result
      keyboardDown: actionList.currentIndex === index
    }
  }

  StyledText {
    visible: root.filteredActions.length === 0
    Layout.fillWidth: true
    Layout.topMargin: 20
    Layout.bottomMargin: 20
    style: Appearance.font.style.body
    color: Appearance.m3colors.m3outline
    horizontalAlignment: Text.AlignHCenter
    text: Translation.tr("No matching actions")
  }

  Input {
    id: filterInput
    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 8
    Layout.bottomMargin: 8
    placeholderText: Translation.tr("Filter actions...")

    onTextChanged: root.filterText = text

    Keys.onPressed: event => {
      if (event.key === Qt.Key_Escape) {
        LauncherSearch.actionPanelEntry = null;
        event.accepted = true;
      } else if (event.key === Qt.Key_Down) {
        actionList.currentIndex = Math.min(actionList.currentIndex + 1, root.filteredActions.length - 1);
        actionList.positionViewAtIndex(actionList.currentIndex, ListView.Contain);
        event.accepted = true;
      } else if (event.key === Qt.Key_Up) {
        actionList.currentIndex = Math.max(actionList.currentIndex - 1, 0);
        actionList.positionViewAtIndex(actionList.currentIndex, ListView.Contain);
        event.accepted = true;
      } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        // Run the selected action the way a click on the row does: record
        // usage, close the search and execute (SearchItem.onClicked)
        const item = actionList.itemAtIndex(actionList.currentIndex);
        if (item)
          item.clicked();
        event.accepted = true;
      }
    }
  }
}