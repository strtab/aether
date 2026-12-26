import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.common

/**
 * Vignette overlay for the top bar.
 * Provides a smooth, non-blocking vertical gradient when the bar is transparent.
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
    readonly property bool vignetteEnabled: cfg?.enabled ?? true
    readonly property real vignetteIntensity: Math.max(0.0, Math.min(1.0, cfg?.intensity ?? 0.4))
    readonly property real vignetteRadius: Math.max(0.05, Math.min(1.0, cfg?.radius ?? 0.5))
    readonly property int minHeight: cfg?.minHeight ?? 120

    readonly property int vignetteHeight: {
      const h = vignetteWindow.screen?.height ?? vignetteWindow.modelData?.height ?? 1080;
      return Math.max(minHeight, Math.round(h * vignetteRadius));
    }

    visible: vignetteEnabled && vignetteIntensity > 0.0

    anchors {
      top: true
      left: true
      right: true
    }

    implicitHeight: vignetteHeight

    // Eased multi-stop gradient (avoids harsh linear cutoff + reduces banding)
    Rectangle {
      anchors.fill: parent
      color: "transparent"

      gradient: Gradient {
        orientation: Gradient.Vertical
        GradientStop { position: 0.00; color: Qt.rgba(0, 0, 0, vignetteWindow.vignetteIntensity) }
        GradientStop { position: 0.25; color: Qt.rgba(0, 0, 0, vignetteWindow.vignetteIntensity * 0.55) }
        GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, vignetteWindow.vignetteIntensity * 0.20) }
        GradientStop { position: 0.82; color: Qt.rgba(0, 0, 0, vignetteWindow.vignetteIntensity * 0.04) }
        GradientStop { position: 1.00; color: "transparent" }
      }
    }
  }
}
