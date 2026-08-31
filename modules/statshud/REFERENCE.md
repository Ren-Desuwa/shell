# Caelestia Stats HUD — Reference

Toggleable CPU/RAM overlay, top-right, per-screen, hides itself on
whichever monitor has a fullscreen window (so it follows you off your
gaming screen automatically regardless of which port you're gaming on).

## Files

### New files (self-contained, safe across upstream updates)

```
services/StatsHud.qml
modules/statshud/StatCard.qml
modules/statshud/Wrapper.qml
modules/statshud/SwapInfo.qml
```

### Touched files (small, marked edits only)

```
modules/drawers/Panels.qml
modules/drawers/ContentWindow.qml
```

Every edit in these two is wrapped in:
```qml
// >>> statshud custom start
...
// <<< statshud custom end
```
so they're easy to find and reapply if an upstream update conflicts.

---

## Design decisions

- **No custom polling** — CPU/RAM come straight from Caelestia's native
  `Cpu`/`Memory` services (`Caelestia.Services`), the same way
  `modules/dashboard/performance/*.qml` uses them. Activated via
  `ServiceRef`.
- **Swap is the one exception** — not exposed by the native `Memory`
  service (confirmed by `MemoryCard.qml` never referencing it), so
  `SwapInfo.qml` reads `/proc/meminfo` directly (`SwapTotal`/`SwapFree`),
  same plain-`FileView` pattern as `utils/SysInfo.qml`.
- **No new `PanelWindow`** — lives inside the existing per-screen window
  via `Panels.qml`, like every other drawer (`Toasts.Toasts`,
  `Notifications.Wrapper`, etc.).
- **Fullscreen-aware, not "focused monitor"-aware** — uses
  `ContentWindow.qml`'s existing per-screen `hasFullscreen`, threaded
  down through `Panels.qml`. Self-correcting regardless of which
  monitor/port you're gaming on — no monitor-name logic needed.
- **Toggle state via `PersistentProperties`**, not the compiled
  `Caelestia.Config`/`GlobalConfig` system (that's not a plain file we
  can safely extend — `services/GameMode.qml` uses this same pattern).
- **Border "melt" integration** — registered a `PanelBg` entry
  (`statsHudBg`) in `ContentWindow.qml` so the window's blob-deform
  border reacts to this panel's position, same as every real drawer.
  Toggling the master switch off sets the underlying `Item`'s
  width/height to `0` (via the `Loader`s' `active` also checking
  `StatsHud.enabled`, not just the per-stat toggles) — this was a real
  bug fix; earlier versions left "ghost" geometry behind that kept the
  border melted even while hidden.
- **Colors follow the dashboard's own Material You convention**: CPU →
  `m3primaryContainer`/`m3onPrimaryContainer` (matches
  `Performance.qml`'s `Colours.palette.m3primary` for the CPU hero
  card), RAM → `m3tertiaryContainer`/`m3onTertiaryContainer` (matches
  `MemoryCard.qml`'s tertiary accent). Card background is
  `Colours.tPalette.m3surfaceContainer` — same token
  `MemoryCard.qml`/`HeroCard.qml` use, so it inherits the same
  wallpaper-derived tint as the dashboard rather than a flatter,
  untinted tone.
- **Bounce-in entrance** via `Anim` on `opacity`/`scale` (0 → 1),
  mirroring `ToastItem`'s entrance animation.

---

## Final file contents

### `services/StatsHud.qml` (new)

```qml
pragma Singleton

import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property alias enabled: props.enabled
    property alias showCpu: props.showCpu
    property alias showRam: props.showRam

    PersistentProperties {
        id: props

        property bool enabled: false
        property bool showCpu: true
        property bool showRam: true

        reloadableId: "statsHud"
    }

    IpcHandler {
        function isEnabled(): bool {
            return props.enabled;
        }

        function toggle(): void {
            props.enabled = !props.enabled;
        }

        function enable(): void {
            props.enabled = true;
        }

        function disable(): void {
            props.enabled = false;
        }

        function toggleCpu(): void {
            props.showCpu = !props.showCpu;
        }

        function toggleRam(): void {
            props.showRam = !props.showRam;
        }

        target: "statsHud"
    }
}
```

### `modules/statshud/SwapInfo.qml` (new)

```qml
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    readonly property real total: parseKb(rawTotal)
    readonly property real free: parseKb(rawFree)
    readonly property real used: Math.max(0, total - free)
    readonly property real percentage: total > 0 ? used / total : 0

    property string rawTotal
    property string rawFree

    function parseKb(line: string): real {
        const match = line.match(/(\d+)/);
        return match ? parseInt(match[1]) : 0;
    }

    Timer {
        running: true
        repeat: true
        interval: 3000
        triggeredOnStart: true
        onTriggered: meminfo.reload()
    }

    FileView {
        id: meminfo

        path: "/proc/meminfo"
        onLoaded: {
            const lines = text().split("\n");
            root.rawTotal = lines.find(l => l.startsWith("SwapTotal:")) ?? "";
            root.rawFree = lines.find(l => l.startsWith("SwapFree:")) ?? "";
        }
    }
}
```

### `modules/statshud/StatCard.qml` (new)

```qml
import QtQuick
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services

StyledRect {
    id: root

    required property string icon
    required property string label
    required property string value
    required property color containerColor
    required property color onContainerColor

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.large

    border.width: 1
    border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.3)

    implicitWidth: Tokens.sizes.utilities.toastWidth
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

    opacity: 0
    scale: 0.7

    Anim {
        id: initAnim

        target: root
        properties: "opacity,scale"
        from: 0
        to: 1

        Component.onCompleted: running = true
    }

    Elevation {
        anchors.fill: parent
        radius: parent.radius
        opacity: parent.opacity
        z: -1
        level: 3
    }

    Row {
        id: layout

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.margins: Tokens.padding.large
        spacing: Tokens.spacing.small

        StyledRect {
            id: iconBadge

            radius: Tokens.rounding.large
            color: root.containerColor
            implicitWidth: implicitHeight
            implicitHeight: icon.implicitHeight + Tokens.padding.large

            MaterialIcon {
                id: icon

                anchors.centerIn: parent
                text: root.icon
                fill: 1
                color: root.onContainerColor
                fontStyle: Tokens.font.icon.medium
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 0

            StyledText {
                text: root.label
                color: Colours.palette.m3onSurfaceVariant
                font: Tokens.font.body.small
            }

            StyledText {
                text: root.value
                color: Colours.palette.m3onSurface
                font: Tokens.font.title.medium
            }
        }
    }
}
```

### `modules/statshud/Wrapper.qml` (new)

```qml
pragma ComponentBehavior: Bound

import QtQuick
import Caelestia.Config
import Caelestia.Services
import qs.components
import qs.services

Item {
    id: root

    required property bool hasFullscreen

    readonly property bool active: StatsHud.enabled && !root.hasFullscreen && (StatsHud.showCpu || StatsHud.showRam)

    implicitWidth: active ? outerBox.implicitWidth : 0
    implicitHeight: active ? outerBox.implicitHeight : 0
    clip: true

    Behavior on implicitWidth {
        Anim {}
    }

    Behavior on implicitHeight {
        Anim {}
    }

    StyledRect {
        id: outerBox

        anchors.top: parent.top
        anchors.right: parent.right
        visible: root.active

        color: "transparent"
        radius: Tokens.rounding.large

        implicitWidth: column.implicitWidth + Tokens.padding.large * 2
        implicitHeight: column.implicitHeight + Tokens.padding.large * 2

        Column {
            id: column

            anchors.centerIn: parent
            spacing: Tokens.spacing.small

            Loader {
                id: cpuLoader

                active: StatsHud.enabled && StatsHud.showCpu
                visible: active

                sourceComponent: StatCard {
                    icon: "memory"
                    label: qsTr("CPU")
                    value: `${Math.round(Cpu.percentage * 100)}% · ${Math.round(Cpu.temperature)}°C`
                    containerColor: Colours.palette.m3primaryContainer
                    onContainerColor: Colours.palette.m3onPrimaryContainer

                    ServiceRef {
                        service: Cpu
                    }
                }
            }

            Loader {
                id: ramLoader

                active: StatsHud.enabled && StatsHud.showRam
                visible: active

                sourceComponent: StatCard {
                    icon: "memory_alt"
                    label: qsTr("RAM")
                    value: {
                        const fmt = UsageFmt.formatKib(Memory.used, Memory.total);
                        const swapFmt = UsageFmt.formatKib(SwapInfo.used, SwapInfo.total);
                        return `${Math.round(Memory.percentage * 100)}% · ${+fmt.value.toFixed(1)}/${+fmt.total.toFixed(1)} ${fmt.unit} · swap ${+swapFmt.value.toFixed(1)}/${+swapFmt.total.toFixed(1)} ${swapFmt.unit}`;
                    }
                    containerColor: Colours.palette.m3tertiaryContainer
                    onContainerColor: Colours.palette.m3onTertiaryContainer

                    ServiceRef {
                        service: Memory
                    }
                }
            }
        }
    }
}
```

---

## Touched-file diffs

### `modules/drawers/Panels.qml`

Import, near the other module imports:
```qml
// >>> statshud custom start
import qs.modules.statshud as StatsHudModule
// <<< statshud custom end
```

New required property, alongside `borderThickness`:
```qml
// >>> statshud custom start
required property bool hasFullscreen
// <<< statshud custom end
```

New alias, alongside the other `readonly property alias` lines:
```qml
// >>> statshud custom start
readonly property alias statsHud: statsHud
// <<< statshud custom end
```

New block, placed after `Notifications.Wrapper { ... }`:
```qml
// >>> statshud custom start
StatsHudModule.Wrapper {
    id: statsHud

    hasFullscreen: root.hasFullscreen

    anchors.top: notifications.bottom
    anchors.right: parent.right
}
// <<< statshud custom end
```

### `modules/drawers/ContentWindow.qml`

New `PanelBg` entry, placed after `notifsBg`:
```qml
// >>> statshud custom start
PanelBg {
    id: statsHudBg

    panel: panels.statsHud
    deformAmount: 0.25
}
// <<< statshud custom end
```

Inside the `Panels { ... }` instantiation, pass `hasFullscreen` down:
```qml
// >>> statshud custom start
hasFullscreen: root.hasFullscreen
// <<< statshud custom end
```

And add the transform binding alongside the other `*.transform:` lines
in that same `Panels { ... }` block:
```qml
// >>> statshud custom start
statsHud.transform: Matrix4x4 {
    matrix: statsHudBg.deformMatrix
}
// <<< statshud custom end
```

---

## Hyprland keybind (Lua config)

```lua
hl.bind("SUPER + F9", hl.dsp.exec_cmd("qs ipc call statsHud toggle"))
```

Manual IPC testing:
```bash
qs ipc call statsHud toggle
qs ipc call statsHud toggleCpu
qs ipc call statsHud toggleRam
qs ipc call statsHud isEnabled
```

---

## Bugs fixed along the way (useful history if something regresses)

1. **`Anim is not a type`** — `Wrapper.qml` was missing `import
   qs.components` (that's where `Anim.qml` actually lives).
2. **Card looked flat/blended into wallpaper** — first version used
   `Colours.tPalette.m3surfaceContainer` with no border/shadow. Fixed
   by adding `border.width`/`border.color` + an `Elevation` block,
   matching `ToastItem.qml`'s real recipe. (Color was later switched
   *back* to `tPalette.m3surfaceContainer` once colors needed to match
   the dashboard's tint rather than the plainer notification tone —
   see the color section above.)
3. **Corner didn't revert after toggling off** — root cause was the
   `Loader`s only checking `StatsHud.showCpu`/`showRam`, never the
   master `StatsHud.enabled`. The underlying `Item` geometry never
   collapsed to zero when "hidden," so the border-melt `PanelBg`
   system (which reads real geometry, not `visible`) kept deforming
   around invisible-but-still-present cards.
4. **Swap showed total on both sides of the fraction** — typo,
   `swapFmt.total` used twice instead of `swapFmt.value` /
   `swapFmt.total`.

---

## Known unknowns / things to verify if something looks wrong

- `m3primaryContainer`/`m3onPrimaryContainer`/`m3tertiaryContainer`/
  `m3onTertiaryContainer` — inferred from standard Material 3 role
  naming + the confirmed `m3secondaryContainer` pattern, not directly
  confirmed to exist as token names. If Quickshell errors on these,
  they need real names substituted.
- `deformAmount: 0.25` on `statsHudBg` is a tuning guess (default
  `notifsBg` uses is `0.15`) — adjust up/down to taste, purely
  cosmetic, safe to change.
- `qs ipc call statsHud ...` (no `-c` flag) assumes the main Caelestia
  shell isn't launched with a named `-c` instance. If it is, the
  keybind needs `qs ipc -c <name> call statsHud ...` instead.

---

## Ideas for later (not built)

- FPS card — no native source found in this codebase; would need an
  external source (MangoHud log, etc.)
- Storage/Network/Battery cards — `StorageCard.qml`, `NetworkCard.qml`,
  `services/NetworkUsage.qml`, and `Quickshell.Services.UPower` all
  exist and are usable the same evidence-based way CPU/RAM were, but
  haven't been wired in
- A real settings-page toggle (in `modules/nexus/pages/`) instead of
  IPC/keybind-only control
- Per-stat keybinds (`toggleCpu`/`toggleRam` are already exposed via
  IPC, just not bound to keys yet)

## Git workflow reminder

Commit this on its own branch (e.g. `mine`) rebased on top of
upstream `main`, so `git pull`/`caelestia update` stays low-conflict.
New files won't conflict at all; the two marked touchpoints above are
the only spots a rebase could ever need manual resolution, and they're
small enough to redo by hand in under a minute if that happens.
