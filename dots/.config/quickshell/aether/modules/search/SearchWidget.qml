pragma ComponentBehavior: Bound

import Qt.labs.synchronizer
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell

import qs
import qs.services
import qs.modules.common
import qs.modules.search
import qs.modules.common.widgets
import qs.modules.common.functions

Item { // Wrapper
  id: root

  readonly property string xdgConfigHome: Directories.config

  property string emptyPlaceholderText: "No results found."

  property string searchingText: ""

  property bool showResults: _resultsReady && (searchingText != "" || LauncherSearch.mode != "")
  property bool _resultsReady: false

  implicitWidth: searchWidgetContent.implicitWidth + Appearance.sizes.elevationMargin * 2
  implicitHeight: searchWidgetContent.implicitHeight + searchBar.verticalPadding * 2 + Appearance.sizes.elevationMargin * 2

  Timer {
    id: showResultsTimer
    interval: 10
    onTriggered: root._resultsReady = true
  }

  Connections {
    target: LauncherSearch
    function onQueryChanged() {
      root.searchingText = LauncherSearch.query;
      if (LauncherSearch.query === "" && LauncherSearch.mode === "") {
        showResultsTimer.stop();
        root._resultsReady = false;
      } else {
        showResultsTimer.restart();
      }
    }
  }

  function focusFirstItem() {
    appResults.currentIndex = 0;
  }

  function focusSearchInput() {
    searchBar.forceFocus();
  }

  function disableExpandAnimation() {
    searchBar.animateWidth = false;
  }

  function cancelSearch() {
    searchBar.searchInput.selectAll();
    LauncherSearch.query = "";
    searchBar.animateWidth = true;
  }

  function setSearchingText(text) {
    searchBar.searchInput.text = text;
    LauncherSearch.query = text;
  }

  function setSearchingMode(text) {
    LauncherSearch.mode = text;
    LauncherSearch.query = "";
  }

  Keys.onPressed: event => {
    // Prevent Esc and Backspace from registering
    if (event.key === Qt.Key_Escape) {
      // Fallback: if the key reached the root (e.g. the filter field had not
      // finished taking the text-input surface yet), close the action panel
      if (LauncherSearch.actionPanelEntry != null) {
        LauncherSearch.actionPanelEntry = null;
        return;
      }
      return;
    }

    // Handle Backspace: focus and delete character if not focused
    if (event.key === Qt.Key_Backspace) {
      if (!searchBar.searchInput.activeFocus) {
        root.focusSearchInput();
        if (event.modifiers & Qt.ControlModifier) {
          // Delete word before cursor
          let text = searchBar.searchInput.text;
          let pos = searchBar.searchInput.cursorPosition;
          if (pos > 0) {
            // Find the start of the previous word
            let left = text.slice(0, pos);
            let match = left.match(/(\s*\S+)\s*$/);
            let deleteLen = match ? match[0].length : 1;
            searchBar.searchInput.text = text.slice(0, pos - deleteLen) + text.slice(pos);
            searchBar.searchInput.cursorPosition = pos - deleteLen;
          }
        } else {
          // Delete character before cursor if any
          if (searchBar.searchInput.cursorPosition > 0) {
            searchBar.searchInput.text = searchBar.searchInput.text.slice(0, searchBar.searchInput.cursorPosition - 1) + searchBar.searchInput.text.slice(searchBar.searchInput.cursorPosition);
            searchBar.searchInput.cursorPosition -= 1;
          }
        }
        // Always move cursor to end after programmatic edit
        searchBar.searchInput.cursorPosition = searchBar.searchInput.text.length;
        event.accepted = true;
      }
      // If already focused, let TextField handle it
      return;
    }

    // Only handle visible printable characters (ignore control chars, arrows, etc.)
    if (event.text && event.text.length === 1 && event.key !== Qt.Key_Enter && event.key !== Qt.Key_Return && event.key !== Qt.Key_Delete && event.text.charCodeAt(0) >= 0x20) // ignore control chars like Backspace, Tab, etc.
    {
      if (!searchBar.searchInput.activeFocus) {
        root.focusSearchInput();
        // Insert the character at the cursor position
        searchBar.searchInput.text = searchBar.searchInput.text.slice(0, searchBar.searchInput.cursorPosition) + event.text + searchBar.searchInput.text.slice(searchBar.searchInput.cursorPosition);
        searchBar.searchInput.cursorPosition += 1;
        event.accepted = true;
        root.focusFirstItem();
      }
    }
  }

  Rectangle { // Background
    id: searchWidgetContent
    anchors {
      top: parent.top
      horizontalCenter: parent.horizontalCenter
      topMargin: GlobalStates.searchOpen && Screen.height * 0.25
    }
    clip: true
    implicitWidth: columnLayout.implicitWidth
    implicitHeight: columnLayout.implicitHeight
    radius: Appearance.rounding.normal
    color: Appearance.colors.colBackgroundSurfaceContainer

    border.width: 1
    border.color: "#373737"

    Behavior on implicitHeight {
      id: searchHeightBehavior
      enabled: GlobalStates.searchOpen && root.showResults && (Config.options?.search?.contentAnimation ?? true)
      animation: Appearance.animation.searchExpand.numberAnimation.createObject(this)
    }

    ColumnLayout {
      id: columnLayout
      anchors {
        top: parent.top
        horizontalCenter: parent.horizontalCenter
      }
      spacing: 0

      // clip: true
      layer.enabled: true
      layer.effect: OpacityMask {
        maskSource: Rectangle {
          width: searchWidgetContent.width
          height: searchWidgetContent.width
          radius: searchWidgetContent.radius
        }
      }

      SearchInputField {
        id: searchBar
        property real verticalPadding: 4
        Layout.fillWidth: true
        Layout.leftMargin: 10
        Layout.rightMargin: 4
        Layout.topMargin: verticalPadding
        Layout.bottomMargin: verticalPadding
        Synchronizer on searchingText {
          property alias source: root.searchingText
        }
      }

      Rectangle { // Separator
        visible: root.showResults

        // Layout.fillWidth: true
        width: searchWidgetContent.width - 30

        Layout.alignment: Qt.AlignHCenter

        height: 1
        color: Appearance.colors.colOutlineVariant
      }

      ListView { // App results
        id: appResults
        visible: root.showResults && LauncherSearch.actionPanelEntry == null
        Layout.fillWidth: true
        implicitHeight: Math.min(600, appResults.contentHeight + topMargin + bottomMargin)
        clip: true
        topMargin: 10
        bottomMargin: 10
        spacing: 2
        KeyNavigation.up: searchBar
        highlightMoveDuration: 100

        onFocusChanged: {
          if (focus)
            root.focusFirstItem();
        }

        onCurrentIndexChanged: LauncherSearch.selectedIndex = currentIndex

        Connections {
          target: root
          function onSearchingTextChanged() {
            if (appResults.count > 0)
              root.focusFirstItem();
          }
        }

        Connections {
          target: LauncherSearch
          function onResultsChanged() {
            resultModel.values = LauncherSearch.results ?? [];
            root.focusFirstItem();
          }
          function onQueryChanged() {
            // A new query resets the selection; drop an open action panel with it
            LauncherSearch.actionPanelEntry = null;
          }
          function onActionPanelEntryChanged() {
            // Return keyboard focus to the query input when the panel closes
            if (LauncherSearch.actionPanelEntry == null)
              searchBar.forceFocus();
          }
        }

        model: ScriptModel {
          id: resultModel
          objectProp: "key"
        }

        delegate: SearchItem {
          id: searchItem
          // The selectable item for each search result
          required property var modelData
          anchors.left: parent?.left
          anchors.right: parent?.right
          entry: modelData
          query: StringUtils.cleanOnePrefix(root.searchingText, [Config.options.search.prefix.action, Config.options.search.prefix.app, Config.options.search.prefix.clipboard, Config.options.search.prefix.math, Config.options.search.prefix.shellCommand, Config.options.search.prefix.webSearch])
        }
      }

      Item {
        // Placeholder when list is empty
        visible: root.showResults && appResults.count === 0 && LauncherSearch.actionPanelEntry == null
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
            text: emptyPlaceholderText
          }
        }
      }

      ActionPanel {
        Layout.fillWidth: true
        visible: LauncherSearch.actionPanelEntry != null
      }
    }
  }
}
