import QtQuick
import qs.config

// A recessed plate for one zone of the classic taskbar: a soft dark fill, a dark hairline along
// the top and a light one along the bottom, no frame on the sides.
Item {
    id: root

    property real alpha: 0.5
    readonly property int line: Math.max(1, Math.round(Theme.u / 2))

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.sunken, root.alpha)
    }
    Rectangle {
        height: root.line
        color: Qt.alpha(Theme.edge, 0.7)
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
    }
    Rectangle {
        height: root.line
        color: Qt.alpha(Theme.hi, 0.45)
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
    }
}
