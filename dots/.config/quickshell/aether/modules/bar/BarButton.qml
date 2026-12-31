import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// Menu bar button without a background: hover, or its open panel, blooms the content.
// Children bind their color to the `color` of the button, which stays at the base color;
// the lit state is shown as a bloom halo around the content instead.
Item {
  id: button

  // The panel or menu of this button is open
  property bool active: false
  property string tooltipText: ""
  readonly property bool hovered: area.containsMouse
  readonly property bool lit: button.hovered || button.active
  readonly property color color: Appearance.colors.onMenubarBackground

  default property alias content: holder.data

  signal clicked
  signal rightClicked

  implicitWidth: holder.width + 12
  implicitHeight: Appearance.sizes.barHeight
  opacity: area.pressed ? 0.6 : 1

  property real glowStrength: 0.5
  property real bloomRadius: 0.1

  // Wrapper sized with padding so the bloom halo has room around the content
  Item {
    id: glowLayer
    anchors.centerIn: parent
    width: holder.width + 12
    height: holder.height + 12

    Item {
      id: holder
      anchors.centerIn: parent
      width: childrenRect.width
      height: childrenRect.height
    }
  }

  // Renders the content into a texture so the shader can bloom it
  ShaderEffectSource {
    id: glowSource
    sourceItem: glowLayer
    live: true
  }

  ShaderEffect {
    anchors.centerIn: parent
    width: glowLayer.width
    height: glowLayer.height
    // Sampler uniforms bind to a property of the same name; the value must be an
    // Image or ShaderEffectSource, not an arbitrary item
    property var source: glowSource

    property real glow: button.lit ? button.glowStrength : 0
    Behavior on glow {
      NumberAnimation {
        duration: Appearance.animation.hover.duration
      }
    }

    property vector4d glowColor: Qt.vector4d(Appearance.colors.colMenubarHighlight.r, Appearance.colors.colMenubarHighlight.g, Appearance.colors.colMenubarHighlight.b, 0.5)
    property vector2d texelSize: Qt.vector2d(1 / width, 1 / height)
    property real radius: button.bloomRadius
    property real intensity: glow

    fragmentShader: Qt.resolvedUrl(FileUtils.trimFileProtocol(`${Directories.assetsPath}/shaders/bloom.frag.qsb`))
  }

  PopupToolTip {
    extraVisibleCondition: button.tooltipText.length > 0 && button.hovered && !button.active
    anchorEdges: Edges.Bottom
    text: button.tooltipText
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: mouse => {
      if (mouse.button === Qt.LeftButton)
        button.clicked()
      else
        button.rightClicked()
    }
  }
}
