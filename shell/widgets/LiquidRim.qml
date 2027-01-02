import QtQuick
import qs.config

// The edge of Mosaic's liquid glass (Theme.liquid): a thin light along the rim, strongest where it
// faces the lamp at the top left and once more, weaker, across from it, and the brighter band of the
// curve inside (shaders/liquid_glass). Lay it over a plate, under the content. Nothing in it moves.
Item {
    id: root

    property real radius: Theme.radius
    property real bevel: 10
    property real strength: 1

    anchors.fill: parent
    Loader {
        anchors.fill: parent
        active: Theme.liquid && root.width > 0 && root.height > 0
        sourceComponent: ShaderEffect {
            readonly property vector2d size: Qt.vector2d(width, height)
            readonly property real radius: root.radius
            readonly property real bevel: root.bevel
            readonly property real strength: root.strength
            readonly property real refraction: Theme.dark ? 0.32 : 1
            readonly property real dark: Theme.dark ? 1 : 0
            // straight alpha: a colour comes to a shader premultiplied
            readonly property vector4d highlight: Qt.vector4d(1, 1, 1, Theme.dark ? 0.5 : 0.95)
            readonly property vector4d edge: Theme.dark ? Qt.vector4d(1, 1, 1, 0.14) : Qt.vector4d(0, 0, 0, 0.10)
            fragmentShader: Qt.resolvedUrl("../shaders/liquid_glass.frag.qsb")
        }
    }
}
