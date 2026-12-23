import QtQuick
import qs.modules.common
import qs.modules.common.functions

ShaderEffect {
  id: root

  property real radius: Appearance.rounding.large
  property real power: 4
  property color color: Appearance.colors.colLayer1Base
  property real borderWidth: 1
  property color borderColor: Appearance.colors.colSquircleBorder
  property real innerBorderWidth: 1
  property color innerBorderColor: Appearance.colors.colSquircleBorderInner
  // Gap between the rings, 0 = rings touch
  property real borderGap: 0

  // Uniforms: vec4 is used to pass straight (non-premultiplied) alpha
  readonly property vector2d uSize: Qt.vector2d(width, height)
  readonly property real uRadius: radius
  readonly property real uPower: power
  readonly property real uBorderWidth: borderWidth
  readonly property real uInnerBorderWidth: innerBorderWidth
  readonly property real uBorderGap: borderGap
  readonly property vector4d uBorderColor: Qt.vector4d(borderColor.r, borderColor.g, borderColor.b, borderColor.a)
  readonly property vector4d uInnerBorderColor: Qt.vector4d(innerBorderColor.r, innerBorderColor.g, innerBorderColor.b, innerBorderColor.a)
  readonly property vector4d uBgColor: Qt.vector4d(color.r, color.g, color.b, color.a)

  fragmentShader: Qt.resolvedUrl(FileUtils.trimFileProtocol(`${Directories.assetsPath}/shaders/squircle.frag.qsb`))
}
