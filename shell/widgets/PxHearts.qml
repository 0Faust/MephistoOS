import QtQuick
import qs.config

// Meter made of hearts (value 0..1). In Mosaic one rounded line, as wide.
Row {
    id: root

    property real value: 0
    property int count: 10
    property int pixel: Theme.u
    property color fill: Theme.accent
    property string icon: "heart"

    spacing: pixel

    Rectangle {
        visible: Theme.mosaic
        width: root.count * root.pixel * 10
        height: Math.max(4, root.pixel * 3)
        radius: height / 2
        color: Qt.alpha(Theme.text, 0.18)
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, root.value))
            height: parent.height
            radius: parent.radius
            color: root.fill
        }
    }
    Repeater {
        model: Theme.mosaic ? 0 : root.count
        Item {
            id: cell
            required property int index
            readonly property real part: Math.max(0, Math.min(1, root.value * root.count - index))
            // a theme's painted icon has no outline twin: the spent part is the same icon, faint
            readonly property bool painted: !!full.painted
            width: full.width
            height: full.height
            PxIcon {
                visible: !cell.painted
                name: root.icon
                pixel: root.pixel
                hollow: true
            }
            PxIcon {
                visible: cell.painted && cell.part < 1
                name: root.icon
                pixel: root.pixel
                opacity: 0.22
            }
            Item {
                visible: cell.part > 0
                width: Math.round(parent.width * (cell.part >= 1 ? 1 : cell.painted ? 0.15 + 0.7 * cell.part : 0.5))
                height: parent.height
                clip: cell.part < 1
                PxIcon {
                    id: full
                    name: root.icon
                    pixel: root.pixel
                    fill: root.fill
                }
            }
        }
    }
}
