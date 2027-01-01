//@ pragma UseQApplication
//@ pragma Env QS_NO_RELOAD_POPUP=1
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
//@ pragma Env QT_QUICK_FLICKABLE_WHEEL_DECELERATION=10000
// qt.qpa.wayland.textinput: harmless Qt warnings about disabling text input on an unfocused surface
//@ pragma DefaultEnv QT_LOGGING_RULES=quickshell.dbus.properties=false;qt.qpa.wayland.textinput=false
//@ pragma DefaultEnv QS_DROP_EXPENSIVE_FONTS=false
//@ pragma Env QT_SCALE_FACTOR=1

import "modules/common"
import "services"

import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.modules.common
import qs.modules.background
import qs.modules.bar
import qs.modules.dock
import qs.modules.drag
import qs.modules.lock
// import qs.modules.search
import qs.modules.vignette
import qs.modules.notificationCenter
import qs.modules.mediaControls
import qs.modules.notificationPopup
import qs.modules.cheatsheet
import qs.modules.dialog
import qs.modules.onScreenDisplay
import qs.modules.onScreenKeyboard
// import qs.modules.overview
import qs.modules.polkit
import qs.modules.regionSelector
import qs.modules.screenCorners
import qs.modules.sessionScreen
import qs.modules.sidebarRight
import qs.modules.wallpaperSelector

ShellRoot {
  id: root

  ReloadPopup {}

  Component.onCompleted: {
    MaterialThemeLoader.reapplyTheme();
    Hyprsunset.load();
    ConflictKiller.load();
    Cliphist.refresh();
    Wallpapers.load();
  }
  Scope {
    PanelLoader {
      component: Lock {}
    }
    PanelLoader {
      extraCondition: Config.options.background.enable
      component: Background {}
    }
    PanelLoader {
      component: Vignette {}
    }
    PanelLoader {
      extraCondition: Config.options.bar.enable
      component: Bar {}
    }
    PanelLoader {
      extraCondition: Config.options.dock.enable
      component: Dock {}
    }
    PanelLoader {
      component: DragOverlay {}
    }
    PanelLoader {
      component: Polkit {}
    }
    PanelLoader {
      component: DialogPopup {}
    }
    // PanelLoader {
    //   extraCondition: Config.options.search.enable
    //   component: Search {}
    // }
    PanelLoader {
      component: SessionScreen {}
    }
    PanelLoader {
      component: ScreenCorners {}
    }
    PanelLoader {
      component: SidebarRight {}
    }
    PanelLoader {
      component: NotificationPopup {}
    }
    PanelLoader {
      component: OnScreenDisplay {}
    }
    // PanelLoader {
    //   component: Overview {}
    // }
    PanelLoader {
      component: OnScreenKeyboard {}
    }
    PanelLoader {
      component: Cheatsheet {}
    }
    PanelLoader {
      component: RegionSelector {}
    }
    PanelLoader {
      component: MediaControls {}
    }
    PanelLoader {
      extraCondition: Config.options.background.enable
      component: WallpaperSelector {}
    }
    PanelLoader {
      component: NotificationCenter {}
    }
  }
}
