import QtQuick
import qs.config

// Meter made of hearts (value 0..1), or crimson-to-amber pixel segments in Nocturne skin (no hearts).
Row {
    id: root

    property real value: 0
    property int count: 10
    property int pixel: Theme.u
    property color fill: Theme.accent
    property string icon: "heart"

    spacing: Theme.nocturne ? Math.max(1, Math.round(pixel * 0.75)) : pixel

    Repeater {
        model: root.count
        Item {
            id: cell
            required property int index
            readonly property real part: Math.max(0, Math.min(1, root.value * root.count - index))
            readonly property real ratio: root.count > 1 ? index / (root.count - 1) : 0
            width: Theme.nocturne ? Math.max(3, root.pixel * 2) : empty.width
            height: Theme.nocturne ? Math.max(8, root.pixel * 5) : empty.height

            // Nocturne: crisp pixel battery/meter segment (crimson -> amber, zero hearts)
            Rectangle {
                visible: Theme.nocturne
                anchors.fill: parent
                color: cell.part > 0.1 ? Theme.mix("#c94555", "#e8b66c", cell.ratio) : "#140e12"
                border.width: 1
                border.color: cell.part > 0.1 ? "#0b070a" : "#3a262c"
                Rectangle {
                    visible: cell.part > 0.1
                    x: 1
                    y: 1
                    width: Math.max(1, parent.width - 2)
                    height: 1
                    color: "#fff0cc"
                    opacity: 0.45
                }
            }

            PxIcon {
                id: empty
                visible: !Theme.nocturne
                name: root.icon
                pixel: root.pixel
                hollow: true
            }
            Item {
                visible: !Theme.nocturne
                width: Math.round(parent.width * (cell.part >= 1 ? 1 : cell.part > 0 ? 0.5 : 0))
                height: parent.height
                clip: true
                PxIcon {
                    name: root.icon
                    pixel: root.pixel
                    fill: root.fill
                }
            }
        }
    }
}
