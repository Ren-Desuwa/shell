pragma Singleton

import Quickshell
import Quickshell.Io

// Toggle state for the stats HUD, following the exact pattern used by
// services/GameMode.qml: PersistentProperties (Quickshell's own built-in
// state persistence) instead of the compiled Caelestia.Config system,
// since there's no user-editable Config.qml file to add new keys to.
// This keeps the whole feature self-contained — no core files touched
// to add state.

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

    // Bind a Hyprland keybind to these, e.g.:
    //   bind = $mainMod, F10, exec, qs ipc call statsHud toggle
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
