pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.models.quickToggles

/**
 * Model of the menu bar extras (right side of the bar), the counterpart of DockApps.
 * Keys are "tray:<id>", "toggle:<type>" and "indicator:<name>", plus "arrow".
 * Config.options.bar.statusItems stores their order and which toggles and indicators are shown,
 * Config.options.bar.showCollapseArrow whether the arrow is shown.
 */
Singleton {
  id: root

  // Items offered in the menu bar editor
  readonly property var catalog: [
    { "key": "arrow", "label": Translation.tr("Collapse arrow") },
    { "key": "toggle:network", "label": Translation.tr("Internet") },
    { "key": "toggle:bluetooth", "label": Translation.tr("Bluetooth") },
    { "key": "toggle:audio", "label": Translation.tr("Audio output") },
    { "key": "toggle:mic", "label": Translation.tr("Audio input") },
    { "key": "toggle:nightLight", "label": Translation.tr("Night Light") },
    { "key": "toggle:darkMode", "label": Translation.tr("Dark Mode") },
    { "key": "toggle:idleInhibitor", "label": Translation.tr("Keep awake") },
    { "key": "toggle:notifications", "label": Translation.tr("Notifications") },
    { "key": "toggle:powerProfile", "label": Translation.tr("Power Profile") },
    { "key": "toggle:easyEffects", "label": Translation.tr("EasyEffects") },
    { "key": "toggle:musicRecognition", "label": Translation.tr("Identify Music") },
    { "key": "toggle:onScreenKeyboard", "label": Translation.tr("Virtual Keyboard") },
    { "key": "toggle:screenSnip", "label": Translation.tr("Screen snip") },
    { "key": "toggle:colorPicker", "label": Translation.tr("Color picker") },
    { "key": "indicator:keyboard", "label": Translation.tr("Keyboard layout") },
    { "key": "indicator:battery", "label": Translation.tr("Battery") }
  ]

  // Toggles that switch a special mode: their icon stays highlighted while they are on
  readonly property var modeToggles: ["nightLight", "idleInhibitor", "powerProfile", "easyEffects", "musicRecognition", "onScreenKeyboard"]

  // Slots left of this one are hidden while the bar is collapsed
  readonly property string arrowKey: "arrow"

  // Saved order without repeated entries. Until the arrow is moved it is left of everything saved,
  // so only tray icons that were never moved can be hidden.
  readonly property var saved: {
    const list = [...new Set(Array.from(Config.options.bar.statusItems))];
    return list.includes(root.arrowKey) ? list : [root.arrowKey, ...list];
  }

  // Tray items by key. Tray ids are not always unique, so repeats get a suffix.
  readonly property var trayByKey: {
    const result = {};
    const seen = {};
    for (const item of TrayService.items) {
      seen[item.id] = (seen[item.id] ?? 0) + 1;
      result[seen[item.id] > 1 ? `tray:${item.id}#${seen[item.id]}` : `tray:${item.id}`] = item;
    }
    return result;
  }

  // Keys shown on the bar, left to right
  readonly property var keys: {
    const tray = Object.keys(root.trayByKey);
    const known = root.catalog.map(entry => entry.key);
    // New tray icons appear at the left, like in the macOS menu bar
    const fresh = tray.filter(key => !root.saved.includes(key));
    return fresh.concat(root.saved.filter(key => tray.includes(key) || (known.includes(key) && root.has(key))));
  }

  function move(key, index) {
    const shown = Array.from(root.keys);
    const from = shown.indexOf(key);
    if (from < 0 || index < 0 || from === index)
      return;
    const order = Array.from(shown);
    order.splice(from, 1);
    order.splice(index, 0, key);
    // Entries that are not shown (tray apps that are closed) keep their place
    const full = shown.filter(k => !root.saved.includes(k)).concat(root.saved);
    let next = 0;
    Config.options.bar.statusItems = full.map(k => shown.includes(k) ? order[next++] : k);
  }

  function has(key) {
    return key === root.arrowKey ? Config.options.bar.showCollapseArrow : root.saved.includes(key);
  }

  function add(key) {
    if (root.has(key))
      return;
    if (key === root.arrowKey) {
      Config.options.bar.showCollapseArrow = true;
      return;
    }
    // Right of the arrow, so a new item is not hidden
    const order = Array.from(root.saved);
    order.splice(order.indexOf(root.arrowKey) + 1, 0, key);
    Config.options.bar.statusItems = order;
  }

  function remove(key) {
    if (key === root.arrowKey) {
      // Its place stays in statusItems, so it comes back where it was, expanded
      Config.options.bar.showCollapseArrow = false;
      Config.options.bar.collapseStatusItems = false;
      return;
    }
    Config.options.bar.statusItems = root.saved.filter(k => k !== key);
  }

  // ---------------------------------------------------------------- toggles

  readonly property var toggleComponents: ({
      "network": networkToggle,
      "bluetooth": bluetoothToggle,
      "audio": audioToggle,
      "mic": micToggle,
      "nightLight": nightLightToggle,
      "darkMode": darkModeToggle,
      "idleInhibitor": idleInhibitorToggle,
      "notifications": notificationToggle,
      "powerProfile": powerProfileToggle,
      "easyEffects": easyEffectsToggle,
      "musicRecognition": musicRecognitionToggle,
      "cloudflareWarp": cloudflareWarpToggle,
      "onScreenKeyboard": onScreenKeyboardToggle,
      "screenSnip": screenSnipToggle,
      "colorPicker": colorPickerToggle
    })

  function createToggle(type, parent) {
    const component = root.toggleComponents[type];
    return component ? component.createObject(parent) : null;
  }

  function settingsCommand(type) {
    const apps = Config.options.apps;
    if (type === "network")
      return Network.ethernet ? apps.networkEthernet : apps.network;
    if (type === "bluetooth")
      return apps.bluetooth;
    if (type === "audio" || type === "mic")
      return apps.volumeMixer;
    return "";
  }

  function hasSettings(type, toggle) {
    return root.settingsCommand(type) !== "" || toggle.altAction !== null || toggle.hasMenu;
  }

  function openSettings(type, toggle) {
    const command = root.settingsCommand(type);
    if (command !== "")
      Quickshell.execDetached(["bash", "-c", command]);
    else if (toggle.altAction)
      toggle.altAction();
    else
      GlobalStates.sidebarRightOpen = true; // The night light dialog lives in the sidebar
  }

  Component {
    id: networkToggle
    NetworkToggle {}
  }
  Component {
    id: bluetoothToggle
    BluetoothToggle {}
  }
  Component {
    id: audioToggle
    AudioToggle {}
  }
  Component {
    id: micToggle
    MicToggle {}
  }
  Component {
    id: nightLightToggle
    NightLightToggle {}
  }
  Component {
    id: darkModeToggle
    DarkModeToggle {}
  }
  Component {
    id: idleInhibitorToggle
    IdleInhibitorToggle {}
  }
  Component {
    id: notificationToggle
    NotificationToggle {}
  }
  Component {
    id: powerProfileToggle
    PowerProfilesToggle {}
  }
  Component {
    id: easyEffectsToggle
    EasyEffectsToggle {}
  }
  Component {
    id: musicRecognitionToggle
    MusicRecognitionToggle {}
  }
  Component {
    id: cloudflareWarpToggle
    CloudflareWarpToggle {}
  }
  Component {
    id: onScreenKeyboardToggle
    OnScreenKeyboardToggle {}
  }
  Component {
    id: screenSnipToggle
    ScreenSnipToggle {}
  }
  Component {
    id: colorPickerToggle
    ColorPickerToggle {}
  }
}
