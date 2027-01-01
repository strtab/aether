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

  // Average and most common color of the wallpaper under the bar
  property color wallpaperColor: "#202020"
  property color wallpaperPrimary: "#202020"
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
      "-colors", "5", "-depth", "8", "-format", "%c", "histogram:info:-"];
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
        // One "count: (r,g,b) #RRGGBB" line per color
        const colors = [];
        for (const line of sampleOutput.text.split("\n")) {
          const match = line.match(/(\d+):.*?(#[0-9a-f]{6})/i);
          if (match)
            colors.push({ count: Number(match[1]), color: Qt.color(match[2]) });
        }
        if (colors.length === 0)
          return;
        const total = colors.reduce((sum, entry) => sum + entry.count, 0);
        const mean = channel => colors.reduce((sum, entry) => sum + entry.color[channel] * entry.count, 0) / total;
        root.wallpaperColor = Qt.rgba(mean("r"), mean("g"), mean("b"), 1);
        root.wallpaperPrimary = colors.reduce((best, entry) => entry.count > best.count ? entry : best).color;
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

  // "glass": the wallpaper color, grayed a bit if bright and lifted a bit if dark,
  // so the bar does not blend into what is below it
  readonly property color glassColor: root.luminance(root.wallpaperPrimary) > root.darkTextThreshold
    ? ColorUtils.mix(root.wallpaperPrimary, "#d4d4d4", 0.8)
    : ColorUtils.mix(root.wallpaperPrimary, "#ffffff", 0.85)

  // What the text sits on: the bar color, if any, over the wallpaper
  readonly property color backdrop: root.glass ? root.glassColor
    : ColorUtils.mix(ColorUtils.applyAlpha(root.solidBackground, 1), root.wallpaperColor, root.solidBackground.a)

  readonly property color foregroundTarget: root.hexOr(root.options.foreground, root.luminance(root.backdrop) > root.darkTextThreshold ? "#000000" : "#ffffff")
  readonly property bool lightForeground: root.luminance(root.foregroundTarget) > 0.18

  readonly property color backgroundTarget: root.glass ? root.glassColor : root.solidBackground

  // Under a bar with a background the vignette is its shadow, otherwise the opposite of the text color
  readonly property color vignetteTarget: root.hexOr(Config.options.bar.vignette.color, root.lightForeground || root.backgroundTarget.a > 0 ? "#000000" : "#ffffff")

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
