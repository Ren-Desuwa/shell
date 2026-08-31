pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Swap isn't exposed by Caelestia.Services' Memory singleton (confirmed by
// modules/dashboard/performance/MemoryCard.qml never referencing it), so
// this reads /proc/meminfo directly for SwapTotal/SwapFree — same plain
// FileView pattern utils/SysInfo.qml uses for /proc/uptime etc.
//
// All values in KiB, matching Memory.used/Memory.total's units so
// UsageFmt.formatKib works on these the same way.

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
