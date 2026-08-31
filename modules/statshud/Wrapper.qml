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
                    containerColor: Colours.palette.m3tertiaryContainer
                    onContainerColor: Colours.palette.m3onTertiaryContainer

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
                    containerColor: Colours.palette.m3tertiaryContainer
                    onContainerColor: Colours.palette.m3onTertiaryContainer
                    value: {
                        const fmt = UsageFmt.formatKib(Memory.used, Memory.total);
                        const swapFmt = UsageFmt.formatKib(SwapInfo.used, SwapInfo.total);
                        return `${Math.round(Memory.percentage * 100)}% · ${+fmt.value.toFixed(1)}/${+fmt.total.toFixed(1)} ${fmt.unit} · swap ${+swapFmt.value.toFixed(1)}/${+swapFmt.total.toFixed(1)} ${swapFmt.unit}`;
                    }

                    ServiceRef {
                        service: Memory
                    }
                }
            }
        }
    }
}