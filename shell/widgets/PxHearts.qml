import QtQuick
import qs.config

// Meter made of hearts (value 0..1), or 5 glowing gothic ruby-gold crystals in Nocturne skin (Nano Banana + Pixelorama).
Row {
    id: root

    property real value: 0
    property int count: 10
    property int pixel: Theme.u
    property color fill: Theme.accent
    property string icon: "heart"

    spacing: Theme.nocturne ? Math.max(2, pixel) : pixel

    Repeater {
        model: root.count
        Item {
            id: cell
            required property int index
            readonly property real part: Math.max(0, Math.min(1, root.value * root.count - index))
            width: Theme.nocturne ? 14 : empty.width
            height: Theme.nocturne ? 19 : empty.height

            // Nocturne: faceted 16-bit ruby-and-gold crystal (empty obsidian socket + glowing full/half crystal)
            Image {
                visible: Theme.nocturne
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../assets/nocturne/charge_empty.png") : ""
                sourceSize: Qt.size(12, 16)
                smooth: false
                mipmap: false
            }
            Item {
                visible: Theme.nocturne && cell.part > 0
                width: Math.round(parent.width * (cell.part >= 1 ? 1 : 0.5))
                height: parent.height
                clip: cell.part > 0 && cell.part < 1
                Image {
                    width: cell.width
                    height: cell.height
                    source: visible ? Qt.resolvedUrl("../assets/nocturne/charge_full.png") : ""
                    sourceSize: Qt.size(12, 16)
                    smooth: false
                    mipmap: false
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
                clip: cell.part > 0 && cell.part < 1
                PxIcon {
                    name: root.icon
                    pixel: root.pixel
                    fill: root.fill
                }
            }
        }
    }
}
