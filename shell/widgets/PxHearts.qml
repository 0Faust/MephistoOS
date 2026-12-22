import QtQuick
import qs.config

// Meter made of hearts (value 0..1), or handcrafted Pixelorama pixel-art battery in Nocturne skin (no hearts).
Item {
    id: root

    property real value: 0
    property int count: 10
    property int pixel: Theme.u
    property color fill: Theme.accent
    property string icon: "heart"

    implicitWidth: Theme.nocturne ? nocBattery.width : heartsRow.implicitWidth
    implicitHeight: Theme.nocturne ? nocBattery.height : heartsRow.implicitHeight

    // Nocturne: real Pixelorama pixel-art battery shell with glowing crimson -> amber pixel cells
    Item {
        id: nocBattery
        visible: Theme.nocturne
        width: 44
        height: 22
        anchors.verticalCenter: parent.verticalCenter

        Image {
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../assets/nocturne/battery_shell.png") : ""
            sourceSize: Qt.size(44, 22)
            smooth: false
            mipmap: false
        }
        Row {
            x: 5
            y: 5
            width: 30
            height: 12
            spacing: 2
            readonly property int cells: 5
            readonly property int litCells: Math.max(root.value > 0.02 ? 1 : 0, Math.round(root.value * cells))
            Repeater {
                model: 5
                Rectangle {
                    required property int index
                    readonly property bool lit: index < parent.litCells
                    width: 4
                    height: 12
                    color: lit ? Theme.mix("#c94555", "#e8b66c", index / 4) : "#21161e"
                    Rectangle {
                        visible: parent.lit
                        width: parent.width
                        height: 2
                        color: "#fff0cc"
                        opacity: 0.55
                    }
                }
            }
        }
    }

    Row {
        id: heartsRow
        visible: !Theme.nocturne
        spacing: root.pixel
        anchors.verticalCenter: parent.verticalCenter

        Repeater {
            model: root.count
            Item {
                id: cell
                required property int index
                readonly property real part: Math.max(0, Math.min(1, root.value * root.count - index))
                width: empty.width
                height: empty.height
                PxIcon {
                    id: empty
                    name: root.icon
                    pixel: root.pixel
                    hollow: true
                }
                Item {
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
}
