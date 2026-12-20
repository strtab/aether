pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.modules.common

Singleton {
  id: root
  property QtObject font

  // Typography scale factor from config
  property real fontSizeScale: Config.options?.appearance?.typography?.sizeScale ?? 1.0

  property QtObject family: QtObject {
    property string main: Config.options.appearance.typography.main
    property string numbers: Config.options.appearance.typography.numbers
    property string title: Config.options.appearance.typography.title
    property string iconMaterial: "Material Symbols Rounded"
    property string iconNerd: Config.options.appearance.typography.iconNerd
    property string monospace: Config.options.appearance.typography.monospace
    property string expressive: Config.options.appearance.typography.expressive
  }
  property QtObject variableAxes: QtObject {
    property var main: ({
        "wght": 450,
        "wdth": 100
      })
    property var numbers: ({
        "wght": 450
      })
    property var title: ({ // Slightly bold weight for title
        "wght": 550 // Weight (Lowered to compensate for increased grade)
      })
  }
  property QtObject pixelSize: QtObject {
    property int smaller: Math.round(12 * root.fontSizeScale)
    property int small: Math.round(14 * root.fontSizeScale)
    property int normal: Math.round(16 * root.fontSizeScale)
    property int large: Math.round(18 * root.fontSizeScale)
    property int larger: Math.round(19 * root.fontSizeScale)
    property int huge: Math.round(22 * root.fontSizeScale)
    property int title: huge
  }
  property QtObject style: QtObject {
    property QtObject largeTitle: QtObject {
      property real pointSize: Math.round(26 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.title
    }
    property QtObject title1: QtObject {
      property real pointSize: Math.round(22 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.title
    }
    property QtObject title2: QtObject {
      property real pointSize: Math.round(17 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.title
    }
    property QtObject title3: QtObject {
      property real pointSize: Math.round(15 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.title
    }
    property QtObject headline: QtObject {
      property real pointSize: Math.round(13 * root.fontSizeScale)
      property int weight: Font.Bold
      property string family: root.font.family.main
    }
    property QtObject body: QtObject {
      property real pointSize: Math.round(13 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.main
    }
    property QtObject callout: QtObject {
      property real pointSize: Math.round(12 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.main
    }
    property QtObject subheadline: QtObject {
      property real pointSize: Math.round(11 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.main
    }
    property QtObject footnote: QtObject {
      property real pointSize: Math.round(10 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.main
    }
    property QtObject caption1: QtObject {
      property real pointSize: Math.round(10 * root.fontSizeScale)
      property int weight: Font.Normal
      property string family: root.font.family.main
    }
    property QtObject caption2: QtObject {
      property real pointSize: Math.round(10 * root.fontSizeScale)
      property int weight: Font.Medium
      property string family: root.font.family.main
    }
    property QtObject menubar: QtObject {
      property real pointSize: Math.round(11 * root.fontSizeScale)
      property int weight: Font.Medium
      property string family: root.font.family.main
    }
    property QtObject menu: QtObject {
      property real pointSize: Math.round(10 * root.fontSizeScale)
      property int weight: Font.Medium
      property string family: root.font.family.main
    }
  }
}
