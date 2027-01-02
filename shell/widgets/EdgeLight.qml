import QtQuick
import qs.config
import qs.services

// Mosaic: the edge of a plate glows in the wallpaper's colour where the pointer is near
// (services/Light, shaders/edge_light). Lay it over the plate; the other themes have none.
Item {
    id: root

    property real radius: 6
    property color tone: Theme.accent
    property real face: 0.10
    // set by the lamp
    property bool lit: false
    property vector2d spot: Qt.vector2d(0, 0)

    readonly property bool wanted: Theme.mosaic && !Theme.highContrast
    readonly property Item ground: Window.contentItem
    property Item lamp: null
    anchors.fill: parent

    function settle() {
        if (lamp)
            lamp.drop(root);
        lamp = wanted && ground ? Light.lampOf(ground) : null;
        if (lamp)
            lamp.add(root);
        else
            lit = false;
    }
    onWantedChanged: settle()
    onGroundChanged: settle()
    Component.onCompleted: settle()
    Component.onDestruction: if (lamp)
        lamp.drop(root)

    property real glow: lit ? 1 : 0
    Behavior on glow {
        NumberAnimation {
            duration: Motion.ms(root.lit ? 90 : 220)
        }
    }
    Loader {
        anchors.fill: parent
        active: root.wanted && root.glow > 0
        sourceComponent: ShaderEffect {
            readonly property real radius: root.radius
            readonly property real reach: Light.reach
            readonly property real line: 1.25
            readonly property real face: root.face
            readonly property vector2d itemSize: Qt.vector2d(width, height)
            readonly property vector2d spot: root.spot
            readonly property color tone: Qt.rgba(root.tone.r, root.tone.g, root.tone.b, 1)
            opacity: root.glow
            fragmentShader: Qt.resolvedUrl("../shaders/edge_light.frag.qsb")
        }
    }
}
