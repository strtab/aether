import QtQuick
import qs.services

// Put inside an Image or an IconImage that shows a theme icon: requests the icon again after the
// icon theme changed. The url stays the same, so the cache is off and the source is blanked briefly.
Item {
  id: root
  readonly property var image: root.parent?.backer ?? root.parent
  property bool reloading: false
  visible: false

  Component.onCompleted: {
    if (root.image)
      root.image.cache = false;
  }

  Binding {
    target: root.image
    property: "source"
    value: ""
    when: root.reloading
    restoreMode: Binding.RestoreBindingOrValue
  }

  Timer {
    id: restoreTimer
    interval: 50
    onTriggered: root.reloading = false
  }

  Connections {
    target: MaterialThemeLoader
    function onIconEpochChanged() {
      root.reloading = true;
      restoreTimer.restart();
    }
  }
}
