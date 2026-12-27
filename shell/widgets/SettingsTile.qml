import QtQuick
import qs.config

// The square a settings section wears in the sidebar and in link cards.
// Chrome stays neutral; the accent marks only the open section.
Rectangle {
    id: root

    property string icon: "gear"
    property color tint: Theme.accent
    property bool active: false
    property int size: Theme.u * 11
    // how much of the tile the icon takes (a big tile: a title plate's badge, less)
    property real iconFill: 1

    readonly property color inkColor: root.active ? Theme.accent : Theme.toneOf(Theme.settingsSkinFor(root.parent), "text")

    width: size
    height: size
    color: root.active ? Theme.mix(Theme.sunken, Theme.accent, 0.24) : Theme.mix(Theme.toneOf(Theme.settingsSkinFor(root.parent), "face"), Theme.toneOf(Theme.settingsSkinFor(root.parent), "faceAlt"), 0.55)
    radius: 0
    border.width: Math.max(1, Theme.u / 2)
    border.color: root.active ? Theme.accent : Qt.alpha(Theme.toneOf(Theme.settingsSkinFor(root.parent), "lo"), Theme.dark ? 0.9 : 0.5)
    PxIcon {
        anchors.centerIn: parent
        name: root.icon
        pixel: Math.max(1, Math.floor((root.size * root.iconFill - Theme.u * 2) / 9))
        ink: root.inkColor
        fill: root.active ? Theme.accent : Theme.accent2
        fill2: root.active ? Theme.accent2 : Theme.toneOf(Theme.settingsSkinFor(root.parent), "textDim")
        fill3: Theme.toneOf(Theme.settingsSkinFor(root.parent), "text")
        light: Theme.toneOf(Theme.settingsSkinFor(root.parent), "text")
        bad: Theme.toneOf(Theme.settingsSkinFor(root.parent), "danger")
        body: Theme.toneOf(Theme.settingsSkinFor(root.parent), "faceAlt")
    }
}
