import QtQuick
import qs.config

// Meter made of hearts (value 0..1), or 5 wallpaper-adaptive faceted pixel crystals in Nocturne skin.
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
            width: Theme.nocturne ? Math.max(11, root.pixel * 6) : empty.width
            height: Theme.nocturne ? Math.max(13, root.pixel * 7) : empty.height

            // Nocturne: crisp Pixelorama grayscale crystal tinted live to Theme.accent (wallpaper-adaptive!)
            TintedImage {
                visible: Theme.nocturne
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../assets/nocturne/crystal_mask.png") : ""
                mode: "mono"
                size: cell.height
                opacity: 0.28
            }
            Item {
                visible: Theme.nocturne && cell.part > 0
                width: Math.round(parent.width * (cell.part >= 1 ? 1 : 0.5))
                height: parent.height
                clip: cell.part > 0 && cell.part < 1
                TintedImage {
                    width: cell.width
                    height: cell.height
                    source: visible ? Qt.resolvedUrl("../assets/nocturne/crystal_mask.png") : ""
                    mode: "accent"
                    size: cell.height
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
