import QtQuick
import qs.services
import qs.widgets

// serp-skin: the lit state of a plate — laid inside any rounded Rectangle it runs from the accent
// to the second accent; `on` fades it
GlassPlate {
    property bool on: true
    anchors.fill: parent
    radius: parent.radius
    lit: true
    toneA: Serp.accent
    toneB: Serp.accent2
    toneC: Serp.accent3
    scales: Math.min(width, height) >= 14 ? 0.8 : 0
    scaleSize: Math.max(7, Math.min(16, height * 0.42))
    fill: "#ffffff"
    rim: Qt.rgba(1, 1, 1, 0.14)
    opacity: on ? 1 : 0
    visible: opacity > 0
    Behavior on opacity {
        NumberAnimation {
            duration: Serp.normal
        }
    }
}
