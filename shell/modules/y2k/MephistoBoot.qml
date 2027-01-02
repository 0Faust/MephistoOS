import QtQuick
import qs.config
import qs.services

// Mephisto's boot screen: lava fills the cracks of a black stone, the mask wakes, the stone breaks
// (shaders/mephisto_boot).
Item {
    id: root
    property real p: 0
    property string screenName: ""
    readonly property bool opensDesktop: true
    readonly property real wake: Math.max(0, Math.min(1, (p - 0.24) / 0.3))

    ShaderEffect {
        anchors.fill: parent
        property real p: root.p
        property real px: Math.max(2, Theme.u)
        property size resolution: Qt.size(width, height)
        property color accent: "#ff5a1f"
        property color accent2: "#ffc24a"
        property color base: "#2a2026"
        fragmentShader: Qt.resolvedUrl("shaders/mephisto_boot.frag.qsb")
    }
    Image {
        id: mask
        readonly property int k: Math.max(4, Math.round(root.height * 0.36 / 36))
        width: 36 * k
        height: 36 * k
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.40 - height / 2)
        source: Qt.resolvedUrl("../../assets/mephisto/start_mask.png")
        sourceSize: Qt.size(36, 36)
        smooth: false
        // in steps, as everything drawn by pixels; gone with the first pieces
        opacity: Math.floor(root.wake * 6) / 6 * (root.p > 0.86 ? 0 : 1)
    }
    BootWords {
        width: parent.width * 0.8
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height * 0.68
        size: parent.height * 0.058
        p: root.p
        until: 0.76
        ink: "#ffe2b0"
        dim: "#e8b48a"
    }
}
