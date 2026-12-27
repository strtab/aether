pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// Sound panel of the menu bar: mute, volume and device of the default output and input
PopupMenu {
  id: root

  minMenuWidth: 290
  // A panel: rows without a check mark stay at the left edge
  alignLabels: false

  // ---------------------------------------------------------------- output

  PopupMenuSwitch {
    header: true
    label: Translation.tr("Sound")
    enabled: Audio.sink !== null
    checked: !(Audio.sink?.audio?.muted ?? true)
    onToggled: Audio.toggleMute()
  }
  PopupMenuSlider {
    enabled: Audio.sink !== null
    leftIcon: "volume_mute"
    rightIcon: "volume_up"
    value: Audio.sink?.audio?.volume ?? 0
    onMoved: value => {
      if (Audio.sink)
        Audio.sink.audio.volume = value;
    }
  }
  Repeater {
    model: Audio.outputDevices
    delegate: PopupMenuToggle {
      required property var modelData
      keepOpen: true
      label: Audio.friendlyDeviceName(modelData)
      checked: modelData.id === Audio.sink?.id
      onTriggered: Audio.setDefaultSink(modelData)
    }
  }

  PopupMenuSeparator {}

  // ----------------------------------------------------------------- input

  PopupMenuSwitch {
    header: true
    label: Translation.tr("Microphone")
    enabled: Audio.source !== null
    checked: !(Audio.source?.audio?.muted ?? true)
    onToggled: Audio.toggleMicMute()
  }
  PopupMenuSlider {
    enabled: Audio.source !== null
    leftIcon: "mic_off"
    rightIcon: "mic"
    value: Audio.source?.audio?.volume ?? 0
    onMoved: value => {
      if (Audio.source)
        Audio.source.audio.volume = value;
    }
  }
  Repeater {
    model: Audio.inputDevices
    delegate: PopupMenuToggle {
      required property var modelData
      keepOpen: true
      label: Audio.friendlyDeviceName(modelData)
      checked: modelData.id === Audio.source?.id
      onTriggered: Audio.setDefaultSource(modelData)
    }
  }

  PopupMenuSeparator {}

  PopupMenuItem {
    label: Translation.tr("Sound settings…")
    onTriggered: Quickshell.execDetached(["bash", "-c", Config.options.apps.volumeMixer])
  }
}
