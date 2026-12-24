pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Automatically reloads generated material colors.
 * It is necessary to run reapplyTheme() on startup because Singletons are lazily loaded.
 */
Singleton {
  id: root
  property string filePath: Directories.generatedMaterialThemePath

  // Bumped when a new icon theme is fully applied. Items that show theme icons reload on it.
  property int iconEpoch: 0
  property var _iconTheme: null
  property bool _iconsPending: false
  property bool _updateFinished: false

  // End-of-update check. finished is true when kde-material-you-colors reports that it is done.
  function checkIconTheme(finished) {
    if (finished)
      root._updateFinished = true;
    kdeglobalsFile.reload();
  }

  function _readIconTheme(content) {
    const theme = /^\[Icons\][^\[]*?^Theme=(.*)$/m.exec(content)?.[1]?.trim() ?? "";
    if (theme !== root._iconTheme) {
      const initial = root._iconTheme === null;
      root._iconTheme = theme;
      if (!initial) {
        // Makes the KDE platform theme of this process reread kdeglobals
        Quickshell.execDetached(["dbus-send", "--session", "--type=signal", "/KGlobalSettings", "org.kde.KGlobalSettings.notifyChange", "int32:4", "int32:0"]);
        root._iconsPending = true;
        // Fallback delay for changes made by tools that do not report the end
        iconSettleTimer.interval = 3000;
        iconSettleTimer.restart();
      }
    }
    if (root._updateFinished && root._iconsPending) {
      iconSettleTimer.interval = 300;
      iconSettleTimer.restart();
    }
    root._updateFinished = false;
  }

  FileView {
    id: kdeglobalsFile
    path: Directories.kdeglobalsPath
    watchChanges: true
    onFileChanged: root.checkIconTheme(false)
    onLoaded: root._readIconTheme(this.text())
  }

  Timer {
    id: iconSettleTimer
    onTriggered: {
      root._iconsPending = false;
      root.iconEpoch++;
    }
  }

  // Called by on_change_hook in kde-material-you-colors/config.conf
  IpcHandler {
    target: "themeService"

    function applied(): void {
      root.checkIconTheme(true);
    }
  }

  function reapplyTheme() {
    themeFileView.reload();
  }

  function applyColors(fileContent) {
    const json = JSON.parse(fileContent);
    for (const key in json) {
      if (json.hasOwnProperty(key)) {
        // Convert snake_case to CamelCase
        const camelCaseKey = key.replace(/_([a-z])/g, g => g[1].toUpperCase());
        const m3Key = `m3${camelCaseKey}`;
        Appearance.m3colors[m3Key] = json[key];
      }
    }

    Appearance.m3colors.darkmode = (Appearance.m3colors.m3background.hslLightness < 0.5);
  }

  function resetFilePathNextTime() {
    resetFilePathNextWallpaperChange.enabled = true;
  }

  Connections {
    id: resetFilePathNextWallpaperChange
    enabled: false
    target: Config.options.background
    function onWallpaperPathChanged() {
      root.filePath = "";
      root.filePath = Directories.generatedMaterialThemePath;
      resetFilePathNextWallpaperChange.enabled = false;
    }
  }

  Timer {
    id: delayedFileRead
    interval: Config.options?.hacks?.arbitraryRaceConditionDelay ?? 100
    repeat: false
    running: false
    onTriggered: {
      root.applyColors(themeFileView.text());
    }
  }

  FileView {
    id: themeFileView
    path: Qt.resolvedUrl(root.filePath)
    watchChanges: true
    onFileChanged: {
      this.reload();
      delayedFileRead.start();
    }
    onLoadedChanged: {
      const fileContent = themeFileView.text();
      root.applyColors(fileContent);
    }
    onLoadFailed: root.resetFilePathNextTime()
  }
}
