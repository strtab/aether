pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell

import qs.services
import qs.modules.common
import qs.modules.search
import qs.modules.common.widgets
import qs.modules.common.functions

// Root view of the search view stack: the results list. Port of the Vicinae
// NavigationController idea (src/navigation-controller.hpp, GPL-3.0: a stack
// of views with the result list as the root view).
ColumnLayout {
  id: root

  // Mirrored from SearchWidget so delegates can highlight the query
  property string searchingText: ""
  property string emptyPlaceholderText: "No results found."

  function focusFirstItem() {
    appResults.currentIndex = 0;
  }

  function setResults(results) {
    resultModel.values = results ?? [];
  }

  function resultCount() {
    return appResults.count;
  }

  // Runs the first result the way Enter on the input field does: a click on
  // its row (records usage, opens a detail view or executes)
  function runFirstItem() {
    if (appResults.count > 0) {
      const firstItem = appResults.itemAtIndex(0);
      if (firstItem && firstItem.clicked)
        firstItem.clicked();
    }
  }

  ListView { // App results
    id: appResults
    Layout.fillWidth: true
    // Bottom margin keeps the last row reachable above the footer pill
    implicitHeight: Math.min(600, appResults.contentHeight + topMargin + bottomMargin)
    clip: true
    topMargin: 4
    bottomMargin: 40
    spacing: 0
    KeyNavigation.up: searchBar
    highlightMoveDuration: 100

    onFocusChanged: {
      if (focus)
        root.focusFirstItem();
    }

    onCurrentIndexChanged: LauncherSearch.selectedIndex = currentIndex

    model: ScriptModel {
      id: resultModel
      objectProp: "key"
    }

    // Sections (Favourites, Results, Fallback): the first row of each section
    // carries a muted non-selectable header above the selectable row
    delegate: Column {
      id: sectionColumn
      required property var modelData
      required property int index
      width: appResults.width
      readonly property string section: sectionColumn.modelData?.section ?? Translation.tr("Results")
      readonly property bool isFirstOfSection: {
        const prev = appResults.itemAtIndex(sectionColumn.index - 1)?.modelData;
        return prev == null || (prev?.section ?? Translation.tr("Results")) !== sectionColumn.section;
      }

      SectionHeader {
        visible: sectionColumn.isFirstOfSection
        text: sectionColumn.section
      }

      SearchItem {
        id: searchItem
        width: parent.width
        entry: sectionColumn.modelData
        query: StringUtils.cleanOnePrefix(root.searchingText, [Config.options.search.prefix.action, Config.options.search.prefix.app, Config.options.search.prefix.clipboard, Config.options.search.prefix.math, Config.options.search.prefix.shellCommand, Config.options.search.prefix.webSearch])
      }
    }
  }

  Item {
    // Placeholder when list is empty. Hidden together with the page when the
    // action panel or a detail view is shown.
    visible: appResults.count === 0 && LauncherSearch.actionPanelEntry == null
    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.bottomMargin: 40

    ColumnLayout {
      anchors.centerIn: parent

      StyledText {
        Layout.alignment: Qt.AlignHCenter
        style: Appearance.font.style.body
        color: Appearance.m3colors.m3outline
        horizontalAlignment: Text.AlignHCenter
        text: root.emptyPlaceholderText
      }
    }
  }
}