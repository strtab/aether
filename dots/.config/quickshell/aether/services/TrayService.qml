pragma Singleton

import qs.modules.common
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

Singleton {
  id: root

  property bool smartTray: Config.options.tray.filterPassive
  property list<var> items: SystemTray.items.values.filter(i => !root.smartTray || i.status !== Status.Passive)

  function getTooltipForItem(item) {
    var result = item.tooltipTitle.length > 0 ? item.tooltipTitle : (item.title.length > 0 ? item.title : item.id);
    if (item.tooltipDescription.length > 0)
      result += " • " + item.tooltipDescription;
    if (Config.options.tray.showItemId)
      result += "\n[" + item.id + "]";
    return result;
  }
}
