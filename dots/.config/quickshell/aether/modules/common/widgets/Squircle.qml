import QtQuick
import qs.modules.common
import qs.modules.common.functions

Item {
  id: root

  property real radius: Appearance.rounding.large
  property real power: 4

  property color color: Appearance.colors.colLayer1Base

  // Outer ring
  property real borderWidth: 1
  property color borderColor: Appearance.colors.colSquircleBorder

  // Inner ring
  property real innerBorderWidth: 1
  property color innerBorderColor: Appearance.colors.colSquircleBorderInner

  // Gap between the rings, 0 = rings touch
  property real borderGap: 0

  // The shader expects straight (non-premultiplied) alpha colors.
  // A QML `color` uniform is premultiplied by Qt, so pass vec4 explicitly
  // to avoid double premultiplication inside the shader.
  readonly property vector4d _bg: Qt.vector4d(color.r, color.g, color.b, color.a)
  readonly property vector4d _outer: Qt.vector4d(borderColor.r, borderColor.g, borderColor.b, borderColor.a)
  readonly property vector4d _inner: Qt.vector4d(innerBorderColor.r, innerBorderColor.g, innerBorderColor.b, innerBorderColor.a)

  layer.enabled: true
  layer.smooth: true
  layer.effect: ShaderEffect {
    property vector2d uSize: Qt.vector2d(root.width, root.height)
    property real uRadius: root.radius
    property real uPower: root.power
    property real uBorderWidth: root.borderWidth
    property real uInnerBorderWidth: root.innerBorderWidth
    property real uBorderGap: root.borderGap
    property vector4d uBorderColor: root._outer
    property vector4d uInnerBorderColor: root._inner
    property vector4d uBgColor: root._bg

    fragmentShader: Qt.resolvedUrl(FileUtils.trimFileProtocol(`${Directories.assetsPath}/shaders/squircle.frag.qsb`))
  }
}
