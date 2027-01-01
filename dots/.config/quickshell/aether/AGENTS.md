# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

Aether is a desktop shell built with Quickshell, a QML-based framework for Wayland/Hyprland overlays. The entire UI is written in QML with JavaScript utilities. It uses Material Design 3 (M3) theming and Hyprland protocol (wlr-layer-shell) for window positioning.

## Architecture

### Entry Points

- `shell.qml` -- main Quickshell shell, renders all panels inside a `ShellRoot` via `PanelLoader` wrappers
- `ReloadPopup.qml`, `killDialog.qml` -- standalone panels (reload indicator, session kill dialog)
- `translations/` -- i18n string tables consumed by `services/Translation.qml`
- (`settings.qml`, the standalone settings app, was removed in commit 3fade4d; settings are edited via config.json and the in-shell sidebar)

### Module Organization (`modules/`)

Modules are mapped to the `qs.modules.*` import namespace by Quickshell's module resolution. Each top-level module directory corresponds to a UI component:

| Module               | Purpose                                                                                      |
| -------------------- | -------------------------------------------------------------------------------------------- |
| `bar`                | Top panel: active window, workspaces, clock, battery, status slots (tray/toggles/indicators) |
| `dock`               | Magnifying dock with app slots, file slots, trash                                            |
| `background`         | Desktop background widgets (clock, weather)                                                  |
| `search`             | Application/search launcher popup                                                            |
| `notificationCenter` | Notification center panel                                                                    |
| `notificationPopup`  | Individual notification popups                                                               |
| `mediaControls`      | MPRIS media controls widget                                                                  |
| `sidebarRight`       | Right-side quick settings panel (toggles, wifi, volume mixer, calendar)                      |
| `onScreenDisplay`    | OSD for brightness/volume                                                                    |
| `onScreenKeyboard`   | On-screen keyboard                                                                           |
| `regionSelector`     | Screenshot region selector                                                                   |
| `polkit`             | Polkit authentication dialogs                                                                |
| `sessionScreen`      | Session screen (lock, logout, etc.)                                                          |
| `lock`               | Lock screen with PAM integration                                                             |
| `cheatsheet`         | Keybind cheatsheet                                                                           |
| `wallpaperSelector`  | Wallpaper picker                                                                             |
| `screenCorners`      | Screen corner masks for Hyprland                                                             |
| `vignette`           | Gradient overlay behind the bar when it is transparent                                       |
| `dialog`             | `DialogPopup` -- confirm/cancel dialogs driven by `DialogService`                            |
| `drag`               | `DragOverlay` -- transparent overlay drawing the dragged-item snapshot above all windows     |
| `overview`           | Workspace overview window (currently commented out of `shell.qml`)                           |

Each module uses `Scope`, `PanelLoader`, or `Variants` to manage visibility. Visibility is controlled through `GlobalStates`.

### Shared Infrastructure (`modules/common/`)

- `Config.qml` -- singleton managing config.json reads/writes with debounce, file watching, and JSON adapter
- `Appearance.qml` -- singleton defining all M3 colors, typography, animation curves, sizes, rounding, layers. Uses wallpaper color quantization for dynamic theming
- `Directories.qml` -- singleton providing filesystem paths (XDG dirs, cache, scripts)
- `BarColors.qml` -- singleton picking the menu bar foreground, background and vignette colors (`bar.colors`, `bar.vignette.color`) from the wallpaper strip under the bar
- `Persistent.qml` -- persistent key-value storage
- `models/` -- shared data models (`IndexModel`, `NestableObject`, `QuickToggleModel`, etc.)
- `Typography.qml` -- singleton with the M3 typography scale (split out of `Appearance.qml`)
- `functions/` -- utility QML objects (`DateUtils`, `Fuzzy`, `ColorUtils`, `StringUtils`, `Session`, `NotificationUtils`, etc.) with embedded `.js` files for fuzzy sorting and Levenshtein distance
- `widgets/` -- reusable UI components (`StyledFlickable`, `StyledListView`, `StyledSlider`, `StyledTextInput`, `PopupMenu`, `CalendarView`, `WaveVisualizer`, `AddressBreadcrumb`, `GlobalDragArea`/`GlobalDropArea`, etc.)
- `utils/` -- process wrappers (`MultiTurnProcess`, `ScreenshotAction`, `TempScreenshotProcess`, `ImageDownloaderProcess`)

### Services (`services/`)

Singletons that interface with system services via IPC, D-Bus, or shell commands:

| Service                                                                                                                | Purpose                                                                           |
| ---------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------- |
| `HyprlandData`                                                                                                         | Hyprland client/workspace state (IPC)                                             |
| `HyprlandKeybinds`                                                                                                     | Keybind management                                                                |
| `Audio`                                                                                                                | PulseAudio/PipeWire audio control                                                 |
| `Notifications`                                                                                                        | D-Bus notification handling                                                       |
| `Network` / `BluetoothStatus`                                                                                          | Network/bluetooth state                                                           |
| `Battery` / `Brightness`                                                                                               | Hardware sensors                                                                  |
| `MprisController`                                                                                                      | MPRIS DBus interface for media                                                    |
| `PolkitService`                                                                                                        | Polkit authentication                                                             |
| `LauncherApps` / `AppSearch` / `LauncherSearch` / `ActionSearch`                                                       | Application launching and search                                                  |
| `Weather` / `Updates` / `SystemInfo` / `ResourceUsage`                                                                 | System info services                                                              |
| `EasyEffects` / `Hyprsunset` / `Idle`                                                                                  | Audio effects, color temperature, idle management                                 |
| `TimerService`                                                                                                         | Domain-specific services                                                          |
| `DialogService`                                                                                                        | One-at-a-time confirm dialogs (rendered by `modules/dialog`)                      |
| `Cliphist`                                                                                                             | Clipboard history via `cliphist` binary                                           |
| `Translation` / `DateTime`                                                                                             | i18n strings; clock/date string wrappers                                          |
| `MaterialThemeLoader`                                                                                                  | Regenerates and hot-reloads generated M3 color themes                             |
| `Privacy`                                                                                                              | Screen-sharing / mic activity from PipeWire link groups                           |
| `Ydotool`                                                                                                              | Synthetic keyboard input (modifier shift modes)                                   |
| `DragService`                                                                                                          | Cross-window drag-and-drop state shared by all shell windows                      |
| `TrayService`                                                                                                          | System tray items from `SystemTray.items`, optional smart filter of passive icons |
| `SongRec` / `Wallpapers` / `ConflictKiller` / `GlobalFocusGrab` / `HyprlandXkb` / `KeyringStorage` / `SessionWarnings` | Misc helpers                                                                      |

### Search Engine (`services/search/`)

Raycast-style search architecture, ported from the Vicinae source in `~/Development/vicinae`:

- `SearchEngine.qml` -- singleton owning the provider list, merging and ranking results (`score = match + frecency bonus`)
- `providers/` -- `AppsProvider`, `ActionsProvider`, `ClipboardProvider`, `MathProvider` (qalc), `ShellProvider` (command-exists check), `WebProvider`; each has a stable `prefix` from `Config.options.search.prefix.*` that activates the mode
- `SearchNavigator.qml` -- view-stack of the search panel (list root, detail views; Backspace-on-empty / Esc pops)
- `UsageStore.qml` -- frecency store (`search-usage.json` in state dir, 7-day half-life)
- `LauncherSearch.qml` is the facade the UI talks to: query/mode state, result factory `makeResult()`, action panel state

QML JS gotcha: object-literal spread (`{...obj}`) fails to parse in Quickshell's QJSEngine; use `Object.assign({}, defaults, props)`.

### Global State (`GlobalStates.qml`)

Singleton tracking UI visibility state: bar open/closed, sidebar, search popup, lock screen, etc. Monitors Hyprland and exposes properties consumed by modules for conditional rendering.

## Key Patterns

1. **PanelLoader** -- wrapper in `shell.qml` that loads a component only when its condition is met. Condition can be based on config flags or always-on (`PanelLoader { component: Lock {} }`).
2. **Scope + Variants** -- modules typically use `Scope` for conditional rendering and `Variants { model: Quickshell.screens }` to create per-monitor instances (bar, dock).
3. **Config binding** -- all user-facing properties are read through `Config.options.*`. Writes go through the debounced JSON adapter. The `Appearance` singleton reads from config for colors/typography.
4. **Animation system** -- `Appearance.animation` provides pre-configured `NumberAnimation`/`ColorAnimation` components with M3-style easing curves. Use `Appearance.animation.elementMoveFast.numberAnimation.createObject(this)` to create instances.
5. **Material design tokens** -- colors are accessed as `Appearance.colors.col*`, primary as `Appearance.m3colors.*`. Wallpaper-derived vibrancy auto-adjusts transparency.
6. **Drag and drop** -- a layer surface cannot draw outside itself and a Qt `DropArea` only sees drags of its own window. `DragService` (singleton) owns drag state in compositor coordinates; `GlobalDragArea` (press/threshold/tap detection, hides original while the `DragOverlay` ghost follows the cursor) and `GlobalDropArea` (hit-tested against `keys`) wrap it. Drags may be handed off to other applications as native Wayland copy-only drags with mime type `application/x-aether-drag`. Windows hosting a `GlobalDragArea` take `WlrKeyboardFocus.OnDemand` so Hyprland keeps the pointer on the pressed window.
7. **Popup menus** -- `PopupMenu` can be anchored to an item or opened at explicit coordinates (`openAt(item, x, y)`, used by tray icons); `keepOpen` keeps it open behind dialogs.

### Bar Extras (`modules/bar/`)

- `MenuBarItems.qml` -- singleton model of the right-side extras (counterpart of DockApps). Keys are `tray:<id>`, `toggle:<type>`, `indicator:<name>` plus `arrow`; order and contents live in `Config.options.bar.statusItems`
- `MenuBarSlots.qml` -- the extras row: drag-to-reorder, drag-off-bar-to-remove (same drag protocol as the dock), collapse arrow hides slots left of it (`collapseStatusItems`)
- `MenuBarSlot.qml` -- one extra; lit state is a bloom halo around the icon, not a recolor
- Tray: `TrayMenu.qml` renders a `SystemTrayItem`'s `QsMenuOpener` tree as a `PopupMenu`, with submenus as a path stack + Back entry. A holding `QsMenuOpener` keeps the menu alive while a submenu is shown, otherwise Quickshell destroys it. The old hand-rolled `modules/bar/tray/SysTray*` files were removed in favor of this
- `TrayService.qml` -- filters `SystemTray.items` by status (`tray.filterPassive`); tooltip building
- Middle-click works on `BarButton` alongside left/right

## Styling

- Uses 2-space indentation (see `.qmlformat.ini`)
- Quickshell shell path resolution: `Quickshell.shellPath("modules/bar")` returns the directory containing this repo
- Module imports use the `qs.modules.*` convention mapped to module directories

## Configuration

User settings are stored in `~/.config/aether/config.json`, managed by `Config.qml`. Config is watched live and auto-reloaded. Changes debounce writes by 50ms.

### Adding a config option

- Declare it inside the matching section of the `options` JsonObject in `modules/common/Config.qml` (e.g. dock options under `property JsonObject dock`), grouped with related options -- put a sub-group (`property JsonObject hoverToReveal`) in the same spot as its siblings when it belongs to an existing feature block
- Give it a sensible default and a short trailing `//` comment explaining what it toggles
- Read it at the use site as `Config.options?.section?.key ?? <fallback>` (optional chaining + fallback is the house style in modules) and bind to it directly -- the live file watcher applies changes without restart
- Writes go through the debounced JSON adapter (`Config.options.x.y = ...`); never edit `config.json` from QML manually

## Testing

- `qs -c aether ipc call search open` (or toggle/close) opens the search panel; ensure it is focused, then `wtype "<query>"` and `wtype -k Return` to run the first result
- `qs log -c aether -t N` for logs; `grim` + `tesseract` to verify on-screen state
