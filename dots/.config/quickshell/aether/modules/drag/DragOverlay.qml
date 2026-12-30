pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// Draws the dragged item above all windows. It exists only while something is dragged
// and takes no input.
Scope {
  // The shell gets no pointer events during a native drag, so the cursor is asked from Hyprland.
  // It answers one request per connection with "x, y" and closes it.
  Socket {
    id: cursorSocket
    path: Hyprland.requestSocketPath
    onConnectionStateChanged: {
      if (cursorSocket.connected) {
        cursorSocket.write("cursorpos");
        cursorSocket.flush();
      }
    }
    parser: SplitParser {
      splitMarker: ""
      onRead: data => {
        const [x, y] = data.split(",").map(Number);
        if (Number.isFinite(x) && Number.isFinite(y))
          DragService.moveExternal(x, y);
      }
    }
  }

  Timer {
    interval: 8
    repeat: true
    triggeredOnStart: true
    running: DragService.external
    onTriggered: {
      if (!cursorSocket.connected)
        cursorSocket.connected = true;
    }
  }

  Variants {
    model: Quickshell.screens

    LazyLoader {
      id: loader
      required property ShellScreen modelData
      active: DragService.active

      component: PanelWindow {
        id: overlay
        screen: loader.modelData
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:drag"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        // Empty region: clicks and drops go through
        mask: Region {}

        anchors {
          top: true
          bottom: true
          left: true
          right: true
        }

        Image {
          source: DragService.ghostResult?.url ?? ""
          cache: false
          x: Math.round(DragService.position.x - loader.modelData.x - DragService.hotSpot.x)
          y: Math.round(DragService.position.y - loader.modelData.y - DragService.hotSpot.y)
          width: DragService.ghostSize.width
          height: DragService.ghostSize.height
          opacity: DragService.ghostOpacity

          // Keeps the item visible over backgrounds of its own color
          layer.enabled: true
          layer.effect: MultiEffect {
            shadowEnabled: true
            shadowOpacity: 0.5
            shadowBlur: 0.5
            shadowVerticalOffset: 2
          }
        }
      }
    }
  }
}
