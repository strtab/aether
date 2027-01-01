pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

Scope {
  id: bar

  Variants {
    // For each monitor
    model: {
      const screens = Quickshell.screens;
      const list = Config.options.bar.screenList;
      if (!list || list.length === 0)
        return screens;
      return screens.filter(screen => list.includes(screen.name));
    }
    LazyLoader {
      id: barLoader
      active: GlobalStates.barOpen && !GlobalStates.screenLocked
      required property ShellScreen modelData
      component: PanelWindow { // Bar window
        id: barRoot
        screen: barLoader.modelData

        Timer {
          id: showBarTimer
          interval: (Config?.options.bar.autoHide.showWhenPressingSuper.delay ?? 100)
          repeat: false
          onTriggered: {
            barRoot.superShow = true;
          }
        }
        Connections {
          target: GlobalStates
          function onSuperDownChanged() {
            if (!Config?.options.bar.autoHide.showWhenPressingSuper.enable)
              return;
            if (GlobalStates.superDown)
              showBarTimer.restart();
            else {
              showBarTimer.stop();
              barRoot.superShow = false;
            }
          }
        }
        property bool superShow: false
        // An open menu or a dragged slot keeps an auto-hidden bar on screen
        property bool mustShow: hoverRegion.containsMouse || superShow || barContent.busy
        exclusionMode: (Config?.options.bar.autoHide.enable && (!mustShow || !Config?.options.bar.autoHide.pushWindows)) ? ExclusionMode.Ignore : ExclusionMode.Normal
        exclusiveZone: (Config?.options.bar.autoHide.enable && (!mustShow || !Config?.options.bar.autoHide.pushWindows)) ? 0 : Appearance.sizes.baseBarHeight
        WlrLayershell.namespace: "quickshell:bar"
        WlrLayershell.layer: WlrLayer.Top
        // Hyprland focuses a layer surface that accepts the keyboard when it is mapped, and at startup
        // the active window is not known yet. So map with None and switch afterwards: a later change to
        // OnDemand does not move the focus.
        property bool keyboardReady: false
        onBackingWindowVisibleChanged: {
          if (!barRoot.backingWindowVisible)
            barRoot.keyboardReady = false;
        }
        Timer {
          interval: 500
          running: barRoot.backingWindowVisible && !barRoot.keyboardReady
          onTriggered: barRoot.keyboardReady = true
        }
        WlrLayershell.keyboardFocus: barRoot.keyboardReady ? DragService.windowKeyboardFocus : WlrKeyboardFocus.None
        implicitHeight: Appearance.sizes.barHeight + Appearance.rounding.screenRounding
        mask: Region {
          item: hoverMaskRegion
        }
        color: "transparent"

        // Positioning
        anchors {
          top: true
          left: true
          right: true
        }

        margins {
          right: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * -1
          bottom: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * -1
        }

        // Include in focus grab
        Component.onCompleted: {
          GlobalFocusGrab.addPersistent(barRoot);
        }
        Component.onDestruction: {
          GlobalFocusGrab.removePersistent(barRoot);
        }

        MouseArea {
          id: hoverRegion
          hoverEnabled: true
          anchors {
            fill: parent
            rightMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * 1
            bottomMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * 1
          }

          Item {
            id: hoverMaskRegion
            anchors {
              fill: barContent
              topMargin: -Config.options.bar.autoHide.hoverRegionWidth
              bottomMargin: -Config.options.bar.autoHide.hoverRegionWidth
            }
          }

          BarContent {
            id: barContent

            implicitHeight: Appearance.sizes.barHeight
            anchors {
              right: parent.right
              left: parent.left
              top: parent.top
              topMargin: (Config?.options.bar.autoHide.enable && !mustShow) ? -Appearance.sizes.barHeight : 0
              bottomMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.bottom) * -1
              rightMargin: (Config.options.interactions.deadPixelWorkaround.enable && barRoot.anchors.right) * -1
            }
            Behavior on anchors.topMargin {
              animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
            Behavior on anchors.bottomMargin {
              animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
          }
        }
      }
    }
  }

  IpcHandler {
    target: "bar"

    function toggle(): void {
      GlobalStates.barOpen = !GlobalStates.barOpen;
    }

    function close(): void {
      GlobalStates.barOpen = false;
    }

    function open(): void {
      GlobalStates.barOpen = true;
    }
  }

  GlobalShortcut {
    name: "barToggle"
    description: "Toggles bar on press"

    onPressed: {
      GlobalStates.barOpen = !GlobalStates.barOpen;
    }
  }

  GlobalShortcut {
    name: "barOpen"
    description: "Opens bar on press"

    onPressed: {
      GlobalStates.barOpen = true;
    }
  }

  GlobalShortcut {
    name: "barClose"
    description: "Closes bar on press"

    onPressed: {
      GlobalStates.barOpen = false;
    }
  }
}
