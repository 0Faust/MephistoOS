import QtQuick
import qs.config
import qs.services

// The themes a plugin draws, as a small badge
// (Plugins.themesOf: manifest "themes", a registry entry's "themes"; none declared — Classic).
// In the accent when it fits the look in use, red when it doesn't: a square outlined tag.
Item {
    id: root

    property var plugin: null
    readonly property bool fits: Plugins.supportsCurrent(plugin)
    visible: !Theme.mosaic || !fits || Plugins.themeKind(plugin) !== "both"
    readonly property color tint: fits ? Theme.accent : Theme.danger

    implicitWidth: label.implicitWidth + Theme.u * 6
    implicitHeight: label.implicitHeight + Theme.u * 2

    Rectangle {
        anchors.fill: parent
        radius: Theme.smooth ? Theme.u * 2 : 0
        color: Qt.alpha(root.tint, 0.12)
        border.width: Math.max(1, Theme.u / 2)
        border.color: root.tint
    }
    PxText {
        id: label
        anchors.centerIn: parent
        kind: "tiny"
        text: Plugins.themeLabel(root.plugin)
        color: root.tint
        font.bold: true
    }
}
