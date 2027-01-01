import QtQuick
import qs.config
import qs.services

// A Win98 progress bar: a sunken trough filled with the accent's blocks, the percent over it.
// `busy` while a step runs: a light sweeps along the filled part (it moves even when the number
// waits for a long download), and with nothing filled yet it walks the empty trough.
//   value 0…1 · busy · text (shown instead of the percent; "" = the percent)
Item {
    id: root

    property real value: 0
    property bool busy: false
    property string text: ""
    property bool showText: true
    property color fill: Theme.accent
    // what the bar shows: the value, eased (a readonly one can't carry a Behavior)
    property real shown: Math.max(0, Math.min(1, value))

    implicitWidth: Theme.u * 120
    implicitHeight: Theme.u * 9

    Accessible.role: Accessible.ProgressBar
    Accessible.name: label.text

    Behavior on shown {
        NumberAnimation {
            duration: Motion.ms(450)
            easing.type: Easing.OutCubic
        }
    }

    readonly property bool plated: Theme.plates !== ""
    readonly property bool serpProgress: Theme.smooth && !Theme.hell

    // Serpantinum Liquid Glass smooth progress track
    GlassPlate {
        visible: root.serpProgress
        sunken: true
        height: 6
        radius: 3
        fill: Qt.alpha(Theme.text, 0.14)
        rim: "transparent"
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        GlassPlate {
            width: Math.max(0, Math.round(parent.width * root.shown))
            height: parent.height
            radius: 3
            rim: "transparent"
            lit: Qt.colorEqual(root.fill, Theme.accent)
            fill: root.fill
        }
    }

    // ---- the pixel bar ----
    PxBox {
        id: trough
        visible: !root.serpProgress
        anchors.fill: parent
        sunken: true
        color: Theme.sunken
        hell: Theme.hell


        Item {
            id: well
            anchors.fill: parent
            anchors.margins: root.plated ? 0 : trough.inset + Math.max(1, Math.round(Theme.u / 2))
            clip: true
            readonly property int block: Math.max(Theme.u * 2, Math.round(height * 0.62))
            readonly property int gap: Math.max(1, Math.round(Theme.u / 2))
            readonly property int blocks: Math.max(1, Math.floor((width + gap) / (block + gap)))
            readonly property int lit: Math.round(blocks * root.shown)

            // the theme's lit level: lamps, ruby beads, lava
            Item {
                visible: root.plated && root.shown > 0
                width: Math.max(Theme.u, Math.round(well.width * root.shown))
                height: well.height
                clip: true
                Rectangle {
                    visible: Theme.plates === "classic"
                    anchors.fill: parent
                    color: root.fill
                }
                SkinPlate {
                    plate: "level"
                    width: well.width
                    height: parent.height
                }
                Rectangle {
                    visible: root.busy && !Motion.still
                    width: Theme.u * 8
                    height: parent.height
                    color: "#fff0d0"
                    opacity: 0.3
                    NumberAnimation on x {
                        running: root.plated && root.busy && root.visible && !Motion.still
                        loops: Animation.Infinite
                        from: -Theme.u * 8
                        to: well.width
                        duration: 1200
                        easing.type: Easing.InOutQuad
                    }
                }
            }
            Row {
                visible: !root.plated
                spacing: well.gap
                height: parent.height
                Repeater {
                    model: well.lit
                    Rectangle {
                        required property int index
                        width: well.block
                        height: well.height
                        color: root.fill
                        // the sweep: one brighter block runs over the filled part
                        Rectangle {
                            anchors.fill: parent
                            color: "#ffffff"
                            opacity: root.busy && sweep.at === parent.index ? 0.45 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: 160
                                }
                            }
                        }
                    }
                }
            }
            // nothing filled yet but working: three blocks walk the trough
            Row {
                visible: !root.plated && root.busy && well.lit === 0
                spacing: well.gap
                height: parent.height
                x: (sweep.at - 3) * (well.block + well.gap)
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: well.block
                        height: well.height
                        color: root.fill
                        opacity: 0.35 + index * 0.25
                    }
                }
            }
            Timer {
                id: sweep
                property int at: 0
                running: !root.plated && root.busy && root.visible
                repeat: true
                interval: 90
                onTriggered: at = (at + 1) % ((well.lit > 0 ? well.lit : well.blocks + 3) + 4)
            }
        }
        PxText {
            id: label
            visible: root.showText
            anchors.centerIn: parent
            kind: "tiny"
            font.bold: true
            color: root.plated ? "#fff6e6" : root.shown > 0.5 ? Theme.selectText : Theme.text
            style: Text.Outline
            styleColor: root.plated ? "#14080c" : root.shown > 0.5 ? Theme.mix(root.fill, "#000000", 0.35) : Theme.sunken
            text: root.text !== "" ? root.text : Math.floor(root.shown * 100) + "%"
        }
    }
}
