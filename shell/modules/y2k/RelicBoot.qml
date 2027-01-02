import QtQuick
import qs.config
import qs.services

// Relic's boot screen: a rose window lights up petal by petal in a dark nave (shaders/relic_boot).
Item {
    id: root
    property real p: 0
    property string screenName: ""
    readonly property bool opensDesktop: true

    ShaderEffect {
        anchors.fill: parent
        property real p: root.p
        property real px: Math.max(2, Theme.u)
        property size resolution: Qt.size(width, height)
        property color accent: "#c0202f"
        property color accent2: Theme.relicGold
        property color base: "#3a1c20"
        fragmentShader: Qt.resolvedUrl("shaders/relic_boot.frag.qsb")
    }
    BootWords {
        width: parent.width * 0.8
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.79
        size: parent.height * 0.058
        p: root.p
        ink: Theme.relicGoldBright
        dim: Theme.relicInkDim
    }
}
