pragma ComponentBehavior: Bound

import Qt.labs.synchronizer
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import Quickshell

import qs
import qs.services
import qs.services.search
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

  // Fixed window width: the surface does not follow the input, rows elide to
  // fit, so the window never resizes while typing (macOS/Raycast style)
  readonly property real windowPadding: 8
  implicitWidth: Appearance.sizes.searchWidth + windowPadding * 2
  implicitHeight: searchWidgetContent.implicitHeight + searchBar.verticalPadding * 2 + windowPadding * 2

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
    listPage.focusFirstItem();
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
      // Esc order: close action panel, clear query, pop view, close window.
      // Also the fallback when the key reached the root (e.g. the filter
      // field had not finished taking the text-input surface yet).
      if (LauncherSearch.actionPanelEntry != null) {
        LauncherSearch.actionPanelEntry = null;
      } else if (LauncherSearch.query !== "") {
        searchBar.searchInput.text = "";
        LauncherSearch.query = "";
        searchBar.forceFocus();
      } else if (SearchNavigator.canPop) {
        SearchNavigator.pop();
      } else {
        GlobalStates.searchOpen = false;
      }
      event.accepted = true;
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
    implicitWidth: searchBar.implicitWidth
    implicitHeight: columnLayout.implicitHeight
    radius: Appearance.rounding.large
    // Solid surface (user override: no transparency for this window); the
    // blur rule for the "quickshell:search" namespace stays but is hidden
    color: Appearance.m3colors.m3surfaceContainer

    border.width: 1
    border.color: Appearance.colors.colHairline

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
      // Fill the fixed-width surface so rows elide instead of driving the width
      width: parent.width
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
        Layout.leftMargin: root.windowPadding
        Layout.rightMargin: root.windowPadding
        Layout.topMargin: verticalPadding
        Layout.bottomMargin: verticalPadding
        Synchronizer on searchingText {
          property alias source: root.searchingText
        }
      }

      ListPage {
        id: listPage
        searchingText: root.searchingText
        emptyPlaceholderText: root.emptyPlaceholderText
        visible: root.showResults && LauncherSearch.actionPanelEntry == null && SearchNavigator.top.type === "list"
        Layout.fillWidth: true

        Connections {
          target: root
          function onSearchingTextChanged() {
            if (listPage.resultCount() > 0)
              root.focusFirstItem();
          }
        }

        Connections {
          target: LauncherSearch
          function onResultsChanged() {
            listPage.setResults(LauncherSearch.results);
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
      }

      DetailPage {
        id: detailPage
        visible: LauncherSearch.actionPanelEntry == null && SearchNavigator.top.type === "detail"
        Layout.fillWidth: true
      }

      ActionPanel {
        Layout.fillWidth: true
        visible: LauncherSearch.actionPanelEntry != null
      }
    }

    // Floating footer pill over the list: primary action hint + the
    // Actions/Ctrl+K hint, bottom right (Raycast style)
    FooterPill {
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      anchors.margins: 8
    }
  }
}
