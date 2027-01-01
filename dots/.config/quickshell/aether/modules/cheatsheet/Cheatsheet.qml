pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Popup with a scrollable list of the keybinds that have a description
Scope {
  id: root

  property bool open: false

  // In the order they are shown, with their bit in the Hyprland modmask
  function modifierNames(mask) {
    const mac = Config.options.cheatsheet.useMacSymbol;
    const superName = mac ? "⌘" : (Config.options.cheatsheet.superKey || "Super");
    return [[4, mac ? "⌃" : "Ctrl"], [8, mac ? "⌥" : "Alt"], [1, mac ? "⇧" : "Shift"], [64, superName]]
      .filter(entry => mask & entry[0]).map(entry => entry[1]);
  }

  function keyName(key) {
    const names = {
      "slash": "/", "minus": "-", "plus": "+", "equal": "=", "period": ".", "comma": ",",
      "return": "Enter", "escape": "Esc", "mouse_up": "Scroll down", "mouse_down": "Scroll up",
      "mouse:272": "LMB", "mouse:273": "RMB", "mouse:274": "MMB"
    };
    return names[key.toLowerCase()] ?? key;
  }

  // Category headers and binds in one flat list. Descriptions are "Category: text".
  // Binds which only differ by a direction or a number are merged into one row.
  function buildRows(binds) {
    const categories = new Map();
    for (const bind of binds) {
      if (!bind.description)
        continue;
      const colon = bind.description.indexOf(":");
      const category = colon < 0 ? "Other" : bind.description.slice(0, colon).trim();
      const text = bind.description.slice(colon + 1).trim();
      const general = text.replace(/\b(left|right|up|down)$/i, "<direction>").replace(/\b\d+$/, "<number>");
      if (!categories.has(category))
        categories.set(category, new Map());
      const rows = categories.get(category);
      const id = `${bind.modmask} ${general}`;
      const row = rows.get(id);
      if (row) {
        row.keys.push(bind.key);
        row.text = general;
      } else {
        rows.set(id, { header: false, text: text, modmask: bind.modmask, keys: [bind.key] });
      }
    }

    const result = [];
    for (const [category, rows] of categories) {
      result.push({ header: true, text: category, keys: [] });
      for (const row of rows.values()) {
        let key = root.keyName(row.keys[0]);
        if (row.keys.length > 1) {
          if (row.keys.every(k => /^(left|right|up|down)$/i.test(k)))
            key = "Arrows";
          else if (row.keys.every(k => /^\d$/.test(k)))
            key = "0-9";
          else
            key = row.keys.map(root.keyName).join(" / ");
        }
        result.push({ header: false, text: row.text, keys: root.modifierNames(row.modmask).concat(key) });
      }
    }
    return result;
  }

  Loader {
    active: root.open

    sourceComponent: PanelWindow {
      id: window

      // Without anchors the popup is centered
      implicitWidth: 560 + Appearance.sizes.elevationMargin * 2
      implicitHeight: Math.round((window.screen?.height ?? 1080) * 0.7)
      color: "transparent"
      WlrLayershell.namespace: "quickshell:cheatsheet"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

      mask: Region {
        item: panel
      }

      Component.onCompleted: GlobalFocusGrab.addDismissable(window)
      Component.onDestruction: GlobalFocusGrab.removeDismissable(window)

      // Closes on a click outside
      Connections {
        target: GlobalFocusGrab
        function onDismissed() {
          root.open = false;
        }
      }

      StyledRectangularShadow {
        target: panel
      }

      Rectangle {
        id: panel
        anchors.fill: parent
        anchors.margins: Appearance.sizes.elevationMargin
        color: Appearance.colors.colLayer0Base
        border.width: 1
        border.color: Appearance.colors.colLayer0Border
        radius: Appearance.rounding.windowRounding

        focus: true
        Keys.onEscapePressed: root.open = false
        Keys.onUpPressed: list.scrollBy(-60)
        Keys.onDownPressed: list.scrollBy(60)

        ColumnLayout {
          anchors.fill: parent
          anchors.margins: 16
          spacing: 12

          StyledText {
            text: Translation.tr("Keybinds")
            font.pixelSize: Typography.pixelSize.title
            color: Appearance.colors.colOnLayer0
          }

          StyledListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 4
            popin: false
            animateAppearance: false
            boundsBehavior: Flickable.StopAtBounds
            model: root.buildRows(HyprlandKeybinds.keybinds)

            function scrollBy(step) {
              const end = list.originY + Math.max(0, list.contentHeight - list.height);
              list.contentY = Math.max(list.originY, Math.min(end, list.contentY + step));
            }

            delegate: Item {
              id: line
              required property var modelData

              width: list.width
              implicitHeight: line.modelData.header ? 36 : 26

              StyledText {
                anchors.left: parent.left
                anchors.right: keys.left
                anchors.rightMargin: 12
                anchors.bottom: line.modelData.header ? parent.bottom : undefined
                anchors.verticalCenter: line.modelData.header ? undefined : parent.verticalCenter
                elide: Text.ElideRight
                text: line.modelData.text
                font.weight: line.modelData.header ? Font.Bold : Font.Normal
                color: line.modelData.header ? Appearance.colors.colPrimary : Appearance.colors.colOnLayer0
              }

              Row {
                id: keys
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                Repeater {
                  model: line.modelData.keys
                  delegate: KeyboardKey {
                    required property string modelData
                    key: modelData
                  }
                }
              }
            }
          }
        }
      }
    }
  }

  IpcHandler {
    target: "cheatsheet"

    function toggle(): void {
      root.open = !root.open;
    }

    function close(): void {
      root.open = false;
    }

    function open(): void {
      root.open = true;
    }
  }

  GlobalShortcut {
    name: "cheatsheetToggle"
    description: "Toggles cheatsheet on press"
    onPressed: root.open = !root.open
  }

  GlobalShortcut {
    name: "cheatsheetOpen"
    description: "Opens cheatsheet on press"
    onPressed: root.open = true
  }

  GlobalShortcut {
    name: "cheatsheetClose"
    description: "Closes cheatsheet on press"
    onPressed: root.open = false
  }
}
