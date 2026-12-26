import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

Item {
  id: root
  property bool showDate: Config.options.bar?.clock?.showDate ?? false
  property color color: Appearance.colors.onMenubarBackground

  readonly property string timeFormat: Config.options?.time?.format ?? "hh:mm"
  readonly property string dateFormat: Config.options?.time?.dateFormat ?? "dddd, dd/MM"

  // Reference date: Dec 23 (wide double-digit day/month, covers 24h and 12h layouts)
  readonly property date referenceDate: new Date(2026, 11, 23, 23, 58, 58)

  implicitWidth: rowLayout.implicitWidth
  implicitHeight: Appearance.sizes.barHeight

  // Picks the widest date string across all 7 weekdays in the active locale
  function widestDateSample(fmt) {
    const locale = Qt.locale();
    let best = locale.toString(root.referenceDate, fmt);
    // Iterate over 7 consecutive days to catch the longest weekday name (dddd)
    for (let i = 0; i < 7; i++) {
      const d = new Date(2026, 11, 20 + i, 23, 58, 58);
      const candidate = locale.toString(d, fmt);
      if (candidate.length > best.length)
        best = candidate;
    }
    return best;
  }

  // Reference time string: replaces digits with "8" or compares AM/PM variants
  readonly property string timeSample: {
    const base = Qt.locale().toString(root.referenceDate, root.timeFormat);
    // If format includes AM/PM or ap, compare both variants
    if (/a/i.test(root.timeFormat)) {
      const pm = Qt.locale().toString(new Date(2026, 11, 23, 12, 58, 58), root.timeFormat);
      const am = Qt.locale().toString(new Date(2026, 11, 23, 0, 58, 58), root.timeFormat);
      return pm.length >= am.length ? pm : am;
    }
    return base.replace(/[0-9]/g, "8");
  }

  TextMetrics {
    id: timeMetrics
    font: timeText.font
    text: root.timeSample
  }

  TextMetrics {
    id: dateMetrics
    font: dateText.font
    text: root.widestDateSample(root.dateFormat)
  }

  RowLayout {
    id: rowLayout
    anchors.centerIn: parent
    spacing: 6

    StyledText {
      id: dateText
      Layout.fillHeight: true
      visible: root.showDate
      // Fixed width within the current format/locale; recalculates automatically on change
      Layout.preferredWidth: Math.ceil(dateMetrics.advanceWidth)
      Layout.minimumWidth: Layout.preferredWidth
      Layout.maximumWidth: Layout.preferredWidth
      horizontalAlignment: Text.AlignRight
      verticalAlignment: Text.AlignVCenter
      style: Typography.style.menubar
      color: root.color
      text: DateTime.longDate
      font.features: ({ "tnum": 1 })
    }

    StyledText {
      id: timeText
      Layout.fillHeight: true
      Layout.preferredWidth: Math.ceil(timeMetrics.advanceWidth)
      Layout.minimumWidth: Layout.preferredWidth
      Layout.maximumWidth: Layout.preferredWidth
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
      style: Typography.style.menubar
      color: root.color
      text: DateTime.time
      font.features: ({ "tnum": 1 })
    }
  }
}
