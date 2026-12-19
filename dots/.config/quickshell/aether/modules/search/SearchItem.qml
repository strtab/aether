// pragma NativeMethodBehavior: AcceptThisObject
import qs
import qs.services
import qs.services.search
import qs.modules.common
import qs.modules.common.models
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Hyprland

RippleButton {
  id: root
  // Plain JS object from LauncherSearch.makeResult(); LauncherSearchResult is kept only for its enums
  property var entry
  property string query
  property bool entryShown: entry?.shown ?? true
  property string itemType: entry?.type ?? Translation.tr("App")
  property string itemName: entry?.name ?? ""
  property var iconType: entry?.iconType
  property string iconName: entry?.iconName ?? ""
  property var itemExecute: entry?.execute
  property var fontType: switch (entry?.fontType) {
  case LauncherSearchResult.FontType.Monospace:
    return "monospace";
  case LauncherSearchResult.FontType.Normal:
    return "main";
  default:
    return "main";
  }
  property string itemClickActionName: entry?.verb ?? Translation.tr("Open")
  property string bigText: entry?.iconType === LauncherSearchResult.IconType.Text ? (entry?.iconName ?? "") : ""
  property string materialSymbol: entry.iconType === LauncherSearchResult.IconType.Material ? (entry?.iconName ?? "") : ""
  property string cliphistRawString: entry?.rawValue ?? ""
  property bool blurImage: entry?.blurImage ?? false
  // IPC alias pointing at this result's key, shown as a chip on the right
  property string aliasChip: {
    const aliases = Config.options.search.aliases ?? {};
    const key = entry?.key ?? "";
    if (key === "")
      return "";
    // hasOwnProperty: prototype names like "toString" are not aliases
    return Object.keys(aliases).find(alias => aliases[alias] === key) ?? "";
  }

  visible: root.entryShown
  // macOS/Raycast row: one ~36px line, selection is a soft fill inset from
  // the window edges; hierarchy comes from text opacity, not borders
  property int horizontalMargin: 4
  property int buttonHorizontalPadding: 6
  property int buttonVerticalPadding: 4
  property bool keyboardDown: false
  // Type label on the right: shown on result rows, hidden inside the action
  // panel and detail view (rows there are hints, not results)
  property bool showTypeLabel: true

  implicitHeight: 36
  implicitWidth: rowLayout.implicitWidth + root.buttonHorizontalPadding * 2
  buttonRadius: Appearance.rounding.verylarge
  colBackground: (root.down || root.keyboardDown) ? Appearance.colors.colPrimaryContainer : ((root.hovered || root.focus) ? ColorUtils.transparentize(Appearance.colors.colPrimaryContainer, 0.6) : "transparent")
  colBackgroundHover: ColorUtils.transparentize(Appearance.colors.colPrimaryContainer, 0.6)
  colRipple: Appearance.colors.colPrimaryContainerActive

  property string highlightPrefix: `<u><font color="${Appearance.colors.colPrimary}">`
  property string highlightSuffix: `</font></u>`
  function highlightContent(content, query) {
    if (!query || query.length === 0 || content == query || fontType === "monospace")
      return StringUtils.escapeHtml(content);

    let contentLower = content.toLowerCase();
    let queryLower = query.toLowerCase();

    let result = "";
    let lastIndex = 0;
    let qIndex = 0;

    for (let i = 0; i < content.length && qIndex < query.length; i++) {
      if (contentLower[i] === queryLower[qIndex]) {
        // Add non-highlighted part (escaped)
        if (i > lastIndex)
          result += StringUtils.escapeHtml(content.slice(lastIndex, i));
        // Add highlighted character (escaped)
        result += root.highlightPrefix + StringUtils.escapeHtml(content[i]) + root.highlightSuffix;
        lastIndex = i + 1;
        qIndex++;
      }
    }
    // Add the rest of the string (escaped)
    if (lastIndex < content.length)
      result += StringUtils.escapeHtml(content.slice(lastIndex));

    return result;
  }
  property string displayContent: highlightContent(root.itemName, root.query)

  property list<string> urls: {
    if (!root.itemName)
      return [];
    // Regular expression to match URLs
    const urlRegex = /https?:\/\/[^\s<>"{}|\\^`[\]]+/gi;
    const matches = root.itemName?.match(urlRegex)?.filter(url => !url.includes("…")); // Elided = invalid
    return matches ? matches : [];
  }

  PointingHandInteraction {}

  background {
    anchors.fill: root
    anchors.leftMargin: root.horizontalMargin
    anchors.rightMargin: root.horizontalMargin
  }

  onClicked: {
    UsageStore.record(entry?.key ?? "");
    // Raycast-style: a result with actions opens a detail view instead of
    // executing (Vicinae pushes the result's command view on activation)
    if ((root.entry?.actions?.length ?? 0) > 0) {
      SearchNavigator.push({ type: "detail", entry: root.entry });
      return;
    }
    GlobalStates.searchOpen = false;
    root.itemExecute();
  }
  Keys.onPressed: event => {
    if (event.key === Qt.Key_K && event.modifiers & Qt.ControlModifier) {
      // Open the action panel for this result (actions[0] is primary)
      if (root.entry?.actions?.length > 0)
        LauncherSearch.actionPanelEntry = root.entry;
      event.accepted = true;
    } else if (event.key === Qt.Key_Delete && event.modifiers === Qt.ShiftModifier) {
      const deleteAction = root.entry.actions.find(action => action.name == Translation.tr("Delete"));

      if (deleteAction) {
        deleteAction.execute();
      }
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (event.modifiers & Qt.ControlModifier) {
        // Ctrl+Enter runs the secondary action (actions[1]) directly
        const secondary = root.entry?.actions?.[1];
        if (secondary) {
          UsageStore.record(secondary.key ?? "");
          GlobalStates.searchOpen = false;
          secondary.execute();
        }
      } else {
        root.keyboardDown = true;
        root.clicked();
      }
      event.accepted = true;
    }
  }
  Keys.onReleased: event => {
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.keyboardDown = false;
      event.accepted = true;
    }
  }

  RowLayout {
    id: rowLayout
    spacing: iconLoader.sourceComponent === null ? 0 : (10 + (Config.options.search.fontSize / 3))
    anchors.fill: parent
    anchors.leftMargin: root.horizontalMargin + root.buttonHorizontalPadding
    anchors.rightMargin: root.horizontalMargin + root.buttonHorizontalPadding

    // Icon
    Loader {
      id: iconLoader
      active: true
      sourceComponent: switch (root.iconType) {
      case LauncherSearchResult.IconType.Material:
        return materialSymbolComponent;
      case LauncherSearchResult.IconType.Text:
        return bigTextComponent;
      case LauncherSearchResult.IconType.System:
        return iconImageComponent;
      case LauncherSearchResult.IconType.None:
        return null;
      default:
        return null;
      }
    }

    Component {
      id: iconImageComponent
      IconImage {
        source: Quickshell.iconPath(root.iconName, "image-missing")
        implicitSize: 20
      }
    }

    Component {
      id: materialSymbolComponent
      MaterialSymbol {
        text: root.materialSymbol
        iconSize: 20
        color: Appearance.colors.colOnSurfaceVariant
      }
    }

    Component {
      id: bigTextComponent
      StyledText {
        style: Appearance.font.style.title1
        text: root.bigText
        color: Appearance.m3colors.m3onSurface
      }
    }

    // Main text
    ColumnLayout {
      id: contentColumn
      Layout.fillWidth: true
      Layout.alignment: Qt.AlignVCenter
      spacing: 0
      // StyledText {
      //   font.pixelSize: (Config.options.search.fontSize - 5) ?? Appearance.font.pixelSize.smaller
      //   color: Appearance.colors.colSubtext
      //   visible: root.itemType && root.itemType != Translation.tr("App")
      //   text: root.itemType
      // }
      RowLayout {
        Loader { // Checkmark for copied clipboard entry
          visible: itemName == Quickshell.clipboardText && root.cliphistRawString
          active: itemName == Quickshell.clipboardText && root.cliphistRawString
          sourceComponent: Rectangle {
            implicitWidth: activeText.implicitHeight
            implicitHeight: activeText.implicitHeight
            radius: Appearance.rounding.full
            color: Appearance.colors.colPrimary
            MaterialSymbol {
              id: activeText
              anchors.centerIn: parent
              text: "check"
              font.pixelSize: (Config.options.search.fontSize - 4) ?? Appearance.font.pixelSize.normal
              color: Appearance.m3colors.m3onPrimary
            }
          }
        }
        Repeater { // Favicons for links
          model: root.query == root.itemName ? [] : root.urls
          Favicon {
            required property var modelData
            // size: parent.height
            url: modelData
          }
        }
        ColumnLayout {
          Layout.fillWidth: true
          spacing: 0
          StyledText { // Item name/content
            id: nameText
            Layout.fillWidth: true
            textFormat: Text.StyledText // RichText also works, but StyledText ensures elide work
            style: Appearance.font.style.callout
            font.family: Appearance.font.family[root.fontType]
            color: Appearance.m3colors.m3onSurface
            horizontalAlignment: Text.AlignLeft
            elide: Text.ElideRight
            text: `${root.displayContent}`
          }
          StyledText { // Muted subtitle, one line
            Layout.fillWidth: true
            style: Appearance.font.style.caption1
            visible: text.length > 0
            color: Appearance.colors.colSubtext
            elide: Text.ElideRight
            text: root.entry?.comment ?? ""
          }
        }
      }
      Loader { // Clipboard image preview
        active: root.cliphistRawString && Cliphist.entryIsImage(root.cliphistRawString)
        sourceComponent: CliphistImage {
          Layout.fillWidth: true
          entry: root.cliphistRawString
          maxWidth: contentColumn.width
          maxHeight: 140
          blur: root.blurImage
        }
      }
    }

    // Action text
    // StyledText {
    //   id: clickAction
    //   Layout.fillWidth: false
    //   visible: (root.hovered || root.focus)
    //   font.pixelSize: (Config.options.search.fontSize - 4) ?? Appearance.font.pixelSize.normal
    //   color: Appearance.colors.colOnPrimaryContainer
    //   horizontalAlignment: Text.AlignRight
    //   text: root.itemClickActionName
    // }

    RowLayout { // Right side: alias chip, type label and action keycaps
      Layout.alignment: Qt.AlignVCenter
      spacing: 4

      Keycap { // Alias chip for this result's IPC alias
        visible: root.aliasChip.length > 0
        text: root.aliasChip
      }

      StyledText { // Type label aligned right, muted
        visible: root.showTypeLabel && root.itemType.length > 0 && root.itemType !== Translation.tr("App")
        style: Appearance.font.style.caption1
        color: Appearance.colors.colSubtext
        opacity: root.keyboardDown ? 0.9 : 0.55
        text: root.itemType
      }

      Repeater { // Action keycaps of the selected row
        model: root.keyboardDown && (root.entry.actions ?? []).length > 0 ? [{ name: Translation.tr("Open"), key: "\u21b5" }].concat(root.entry.actions.slice(0, 2).map(a => ({ name: a.name, key: "\u2303K" }))) : []
        delegate: Keycap {
          required property var modelData
          StyledToolTip {
            text: delegate.modelData.name
          }
          text: delegate.modelData.key
        }
      }
    }
  }
}
