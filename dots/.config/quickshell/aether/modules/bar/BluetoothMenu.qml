pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Bluetooth
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Bluetooth panel of the menu bar: adapter switch and one switch per paired device
PopupMenu {
  id: root

  readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
  readonly property bool powered: root.adapter?.enabled ?? false
  // Paired devices in a stable order, so a row does not jump away when its switch is used.
  // Filtered in one pass: joining the connected and disconnected lists of BluetoothStatus can
  // list a device twice for a moment, and ScriptModel needs unique values.
  readonly property var devices: root.powered ? Bluetooth.devices.values.filter(d => d.paired || d.connected).sort(BluetoothStatus.sortFunction) : []

  minMenuWidth: 290

  PopupMenuSwitch {
    header: true
    label: Translation.tr("Bluetooth")
    description: root.adapter?.state === BluetoothAdapterState.Blocked ? Translation.tr("Blocked by rfkill") : ""
    enabled: root.adapter !== null
    checked: root.powered
    onToggled: root.adapter.enabled = !root.adapter.enabled
  }

  PopupMenuSeparator {}

  Repeater {
    model: ScriptModel {
      values: root.devices
    }
    delegate: PopupMenuSwitch {
      id: row

      required property BluetoothDevice modelData
      readonly property bool connecting: row.modelData.state === BluetoothDeviceState.Connecting
      readonly property bool disconnecting: row.modelData.state === BluetoothDeviceState.Disconnecting

      icon: Icons.getBluetoothDeviceMaterialSymbol(row.modelData.icon || "")
      label: row.modelData.name || Translation.tr("Unknown device")
      description: {
        if (row.connecting)
          return Translation.tr("Connecting…");
        if (row.disconnecting)
          return Translation.tr("Disconnecting…");
        if (!row.modelData.connected)
          return "";
        const connected = Translation.tr("Connected");
        return row.modelData.batteryAvailable ? `${connected} • ${Math.round(row.modelData.battery * 100)}%` : connected;
      }
      checked: row.connecting || (row.modelData.connected && !row.disconnecting)
      enabled: !row.connecting && !row.disconnecting
      onToggled: row.modelData.connected ? row.modelData.disconnect() : row.modelData.connect()
    }
  }

  PopupMenuItem {
    visible: root.devices.length === 0
    enabled: false
    label: root.powered ? Translation.tr("No paired devices") : Translation.tr("Bluetooth is off")
  }

  PopupMenuSeparator {}

  PopupMenuItem {
    label: Translation.tr("Bluetooth settings…")
    onTriggered: Quickshell.execDetached(["bash", "-c", Config.options.apps.bluetooth])
  }
}
