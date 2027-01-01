import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.common

/**
 * Vignette overlay for the top bar.
 * Provides a smooth, non-blocking vertical gradient when the bar is transparent.
 * Its color is the opposite of the bar foreground, and it unrolls from the top.
 */
Variants {
  id: root
  model: Quickshell.screens

  PanelWindow {
    id: vignetteWindow
    required property var modelData

    screen: modelData

    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "quickshell:barVignette"
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Pass all pointer events straight through
    mask: Region {}

    color: "transparent"

    readonly property var cfg: Config.options?.bar?.vignette
    readonly property bool vignetteEnabled: cfg?.enable ?? true
    // Under a "glass" bar the vignette is only a light shadow: fixed values, not the configured ones
    readonly property real glassIntensity: 0.1
    readonly property int glassHeight: 100
    readonly property real vignetteIntensity: BarColors.glass ? glassIntensity : Math.max(0.0, Math.min(1.0, cfg?.intensity ?? 0.4))
    readonly property real vignetteRadius: Math.max(0.05, Math.min(1.0, cfg?.radius ?? 0.5))
    readonly property int minHeight: cfg?.minHeight ?? 120

    readonly property int vignetteHeight: {
      if (BarColors.glass)
        return glassHeight;
      const h = vignetteWindow.screen?.height ?? vignetteWindow.modelData?.height ?? 1080;
      return Math.max(minHeight, Math.round(h * vignetteRadius));
    }

    readonly property bool wanted: vignetteEnabled && vignetteIntensity > 0.0

    // A Behavior does not animate the initial value, so the reveal starts after creation
    property bool created: false
    // 0: hidden, 1: fully drawn
    property real reveal: created && BarColors.ready && wanted ? 1 : 0

    Behavior on reveal {
      NumberAnimation {
        duration: 900
        easing.type: Easing.OutCubic
      }
    }

    Component.onCompleted: Qt.callLater(() => vignetteWindow.created = true)

    // Stays mapped until the hide animation ends
    visible: wanted || reveal > 0

    anchors {
      top: true
      left: true
      right: true
    }

    implicitHeight: vignetteHeight

    // Eased multi-stop gradient (avoids harsh linear cutoff + reduces banding)
    Rectangle {
      id: shade
      anchors {
        top: parent.top
        left: parent.left
        right: parent.right
      }
      height: parent.height * (0.3 + 0.7 * vignetteWindow.reveal)
      opacity: vignetteWindow.reveal

      function stopColor(strength) {
        const tint = BarColors.vignette;
        return Qt.rgba(tint.r, tint.g, tint.b, vignetteWindow.vignetteIntensity * strength);
      }

      gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.00; color: shade.stopColor(1.00) }
        GradientStop { position: 0.25; color: shade.stopColor(0.55) }
        GradientStop { position: 0.55; color: shade.stopColor(0.20) }
        GradientStop { position: 0.82; color: shade.stopColor(0.04) }
        GradientStop { position: 1.00; color: shade.stopColor(0.00) }
      }
    }
  }
}
