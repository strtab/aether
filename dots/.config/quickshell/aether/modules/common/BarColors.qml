pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common.functions

/**
 * Colors of the menu bar and its vignette.
 *
 * The "auto" foreground is black or white, depending on what is behind the bar:
 * the top strip of the wallpaper, or the bar's own color when it has one.
 */
Singleton {
  id: root

  readonly property var options: Config.options.bar.colors

  // ------------------------------------------------------------- wallpaper

  readonly property string wallpaperPath: {
    const path = Config.options.background.wallpaperPath;
    const video = /\.(mp4|webm|mkv|avi|mov)$/i.test(path);
    return FileUtils.trimFileProtocol(video ? Config.options.background.thumbnailPath : path);
  }
  readonly property var screen: Quickshell.screens[0] ?? null
  // Slightly taller than the bar, the parallax moves the wallpaper a bit
  readonly property int stripHeight: 36

  // Average color of the wallpaper under the bar
  property color wallpaperColor: "#202020"
  // The first sample has finished, successfully or not
  property bool ready: false

  // The strip is cut out the same way the background places the wallpaper: scaled to
  // cover the zoomed screen, centered. Done at a quarter of the size, to be fast.
  readonly property var sampleCommand: {
    if (!Config.ready || !root.screen || root.wallpaperPath.length === 0)
      return [];
    const zoom = Math.max(1, Config.options.background.parallax.workspaceZoom);
    const width = Math.round(root.screen.width / 4);
    const height = Math.round(root.screen.height / 4);
    const strip = Math.max(1, Math.round(root.stripHeight / 4));
    return ["magick", `${root.wallpaperPath}[0]`,
      "-resize", `${Math.round(width * zoom)}x${Math.round(height * zoom)}^`,
      "-gravity", "center", "-extent", `${width}x${height}`,
      "-gravity", "north", "-crop", `${width}x${strip}+0+0`, "+repage",
      "-background", "black", "-alpha", "remove", "-colorspace", "sRGB",
      "-scale", "1x1!", "-format", "%[fx:r] %[fx:g] %[fx:b]", "info:"];
  }

  onSampleCommandChanged: sampleDelay.restart()
  Component.onCompleted: sampleDelay.restart()

  // Wallpaper, screen and config often change together
  Timer {
    id: sampleDelay
    interval: 100
    onTriggered: {
      if (root.sampleCommand.length > 0)
        sampler.exec(root.sampleCommand);
    }
  }

  Process {
    id: sampler
    stdout: StdioCollector {
      id: sampleOutput
      onStreamFinished: {
        const rgb = sampleOutput.text.trim().split(/\s+/).map(Number);
        if (rgb.length === 3 && rgb.every(value => value >= 0 && value <= 1))
          root.wallpaperColor = Qt.rgba(rgb[0], rgb[1], rgb[2], 1);
      }
    }
    onExited: root.ready = true
  }

  // ---------------------------------------------------------------- colors

  // Relative luminance above which dark text is used. The contrast of black and white
  // is equal at 0.18, but white text reads better on mid tones, as in macOS.
  readonly property real darkTextThreshold: 0.35

  function luminance(color) {
    const linear = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
    return 0.2126 * linear(color.r) + 0.7152 * linear(color.g) + 0.0722 * linear(color.b);
  }

  // "#rrggbb" or "#aarrggbb", anything else gives the fallback
  function hexOr(text, fallback) {
    return /^#([0-9a-f]{6}|[0-9a-f]{8})$/i.test(text) ? Qt.color(text) : fallback;
  }

  readonly property bool glass: root.options.background === "glass"
  readonly property color solidBackground: root.hexOr(root.options.background, "transparent")

  // What the text sits on: the solid bar color, if any, over the wallpaper
  readonly property color backdrop: ColorUtils.mix(ColorUtils.applyAlpha(root.solidBackground, 1), root.wallpaperColor, root.solidBackground.a)

  readonly property color foregroundTarget: root.hexOr(root.options.foreground, root.luminance(root.backdrop) > root.darkTextThreshold ? "#000000" : "#ffffff")
  readonly property bool lightForeground: root.luminance(root.foregroundTarget) > 0.18

  // Glass is the color under the bar, pushed away from the text color. Hyprland blurs it
  // when blur is enabled.
  readonly property color backgroundTarget: root.glass
    ? ColorUtils.applyAlpha(ColorUtils.mix(root.wallpaperColor, root.lightForeground ? "#000000" : "#ffffff", 0.5), 0.45)
    : root.solidBackground

  // The vignette is the opposite of the text color
  readonly property color vignetteTarget: root.hexOr(Config.options.bar.vignette.color, root.lightForeground ? "#000000" : "#ffffff")

  // Animated values, for the widgets
  property color foreground: root.foregroundTarget
  property color background: root.backgroundTarget
  property color vignette: root.vignetteTarget

  Behavior on foreground {
    ColorAnimation {
      duration: 300
    }
  }
  Behavior on background {
    ColorAnimation {
      duration: 300
    }
  }
  Behavior on vignette {
    ColorAnimation {
      duration: 300
    }
  }
}
