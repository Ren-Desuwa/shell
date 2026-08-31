import QtQuick
import Caelestia.Config
import qs.components
import qs.components.effects
import qs.services

// Single stat "toast" card — CPU, RAM, etc.
//
// Mirrors the real StyledRect + Tokens + Colours conventions confirmed in
// modules/notifications/Notification.qml and
// modules/utilities/toasts/ToastItem.qml — including the border + Elevation
// (drop shadow) combo that gives the real toast cards their "boxed" look
// against the wallpaper. The first version of this file skipped both,
// which is why it looked flat/blended-in rather than boxed.
//
// Icon badge sizing follows the pattern from
// modules/dashboard/performance/HeroCard.qml's tempProg
// (implicitSize derived from the icon's own implicitWidth/Height + padding)
// rather than a hardcoded size token, since no dedicated one exists for
// this use case.

StyledRect {
    id: root

    required property string icon   // Material Symbols icon name, e.g. "memory"
    required property string label  // e.g. "CPU"
    required property string value  // e.g. "42%"
    required property color containerColor
    required property color onContainerColor

    color: Colours.tPalette.m3surfaceContainer
    radius: Tokens.rounding.large

    border.width: 1
    border.color: Qt.alpha(Colours.palette.m3outlineVariant, 0.3)

    implicitWidth: Tokens.sizes.utilities.toastWidth
    implicitHeight: layout.implicitHeight + Tokens.padding.large * 2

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
