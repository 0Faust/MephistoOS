import QtQuick
import qs.services
import qs.widgets

// serp-skin: a card on a panel — a lighter pane of the same glass
Rectangle {
    radius: Serp.radius
    color: Serp.pane
    GlassPlate {
        anchors.fill: parent
        radius: parent.radius
        fill: "transparent"
        rim: Qt.alpha(Serp.text, 0.10)
    }
}
