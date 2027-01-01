import QtQuick
import qs.config

// A level (0…1) as one rounded line.
Rectangle {
    id: root

    property real value: 0
    property color fill: Theme.accent

    implicitHeight: Theme.u * 2
    radius: height / 2
    color: Qt.alpha(Theme.text, 0.14)
    Rectangle {
        width: Math.round(parent.width * Math.max(0, Math.min(1, root.value)))
        height: parent.height
        radius: parent.radius
        color: root.fill
    }
}
