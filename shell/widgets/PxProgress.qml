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

    readonly property bool serpProgress: Theme.smooth && !Theme.hell
    readonly property bool cozyProgress: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && !Theme.smooth && Theme.dark

    // Serpantinum Liquid Glass smooth progress track
    Rectangle {
        visible: root.serpProgress
        height: 6
        radius: 3
        color: Qt.alpha(Theme.text, 0.14)
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
        }
        Rectangle {
            width: Math.max(0, Math.round(parent.width * root.shown))
            height: parent.height
            radius: 3
            color: root.fill
        }
    }

    // ---- the pixel bar ----
    PxBox {
        id: trough
        visible: !root.serpProgress
        anchors.fill: parent
        sunken: !root.cozyProgress
        flat: root.cozyProgress
        outline: !root.cozyProgress
        color: Theme.mephisto ? "#0e090b" : Theme.relic ? Theme.lo : Theme.sunken
        edgeColor: Theme.mephisto ? "#4e3d40" : Theme.edge
        hell: Theme.hell

        // Classic 16-bit Pixelorama 9-slice recessed progress trough
        BorderImage {
            visible: root.cozyProgress
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../assets/classic/progress_frame.png") : ""
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: false
            asynchronous: true
            border {
                left: 4
                right: 4
                top: 3
                bottom: 3
            }
        }

        Item {
            id: well
            anchors.fill: parent
            anchors.margins: root.cozyProgress ? Theme.u * 2 : trough.inset + Math.max(1, Math.round(Theme.u / 2))
            clip: true
            readonly property int block: Math.max(Theme.u * 2, Math.round(height * 0.62))
            readonly property int gap: Math.max(1, Math.round(Theme.u / 2))
            readonly property int blocks: Math.max(1, Math.floor((width + gap) / (block + gap)))
            readonly property int lit: Math.round(blocks * root.shown)

            // Relic: Cathedral Reliquary stained-glass leadwork meter
            Item {
                visible: Theme.relic && root.shown > 0
                width: Math.max(Theme.u, Math.round(well.width * root.shown))
                height: well.height
                clip: true
                Rectangle {
                    anchors.fill: parent
                    color: root.fill
                    antialiasing: false
                }
                Rectangle {
                    width: parent.width
                    height: Theme.u
                    color: "#f0c46c"
                    opacity: 0.65
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: Theme.u
                    color: "#1e060b"
                    opacity: 0.55
                }
                Row {
                    anchors.fill: parent
                    spacing: Theme.u * 7
                    Repeater {
                        model: Math.max(0, Math.floor(well.width / (Theme.u * 8)))
                        Item {
                            width: Theme.u
                            height: well.height
                            Rectangle {
                                x: 0
                                width: Theme.u
                                height: parent.height
                                color: "#0c0407"
                                opacity: 0.72
                            }
                        }
                    }
                }
                Rectangle {
                    visible: root.busy && !Motion.still
                    width: Theme.u * 8
                    height: parent.height
                    color: "#faecc8"
                    opacity: 0.35
                    NumberAnimation on x {
                        running: Theme.relic && root.busy && root.visible && !Motion.still
                        loops: Animation.Infinite
                        from: -Theme.u * 8
                        to: well.width
                        duration: 1200
                        easing.type: Easing.InOutQuad
                    }
                }
            }
            // Mephisto: forged obsidian trough with molten lava flow & iron ribs
            Item {
                visible: Theme.mephisto && root.shown > 0
                width: Math.max(Theme.u, Math.round(well.width * root.shown))
                height: well.height
                clip: true
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "#8f220e" }
                        GradientStop { position: 0.65; color: "#ff7a18" }
                        GradientStop { position: 1.0; color: "#ffd060" }
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#ffe49c"
                    opacity: 0.72
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: "#2b0a06"
                    opacity: 0.65
                }
                Row {
                    anchors.fill: parent
                    spacing: Theme.u * 7
                    Repeater {
                        model: Math.max(0, Math.floor(well.width / (Theme.u * 8)))
                        Rectangle {
                            width: Theme.u
                            height: well.height
                            color: "#12090b"
                            opacity: 0.62
                        }
                    }
                }
            }
            Row {
                visible: !Theme.relic && !Theme.mephisto
                spacing: well.gap
                height: parent.height
                Repeater {
                    model: well.lit
                    Rectangle {
                        required property int index
                        width: well.block
                        height: well.height
                        color: root.fill
                        // 16-bit beveled LED top highlight & bottom shade in Classic
                        Rectangle {
                            visible: root.cozyProgress
                            width: parent.width
                            height: Math.max(1, Math.round(Theme.u / 2))
                            color: "#ffffff"
                            opacity: 0.38
                        }
                        Rectangle {
                            visible: root.cozyProgress
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(1, Math.round(Theme.u / 2))
                            color: "#000000"
                            opacity: 0.25
                        }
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
                visible: !Theme.relic && !Theme.mephisto && root.busy && well.lit === 0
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
                running: !Theme.relic && root.busy && root.visible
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
            color: Theme.relic ? (Theme.relicDark ? "#faecc8" : (root.shown > 0.5 ? Theme.selectText : Theme.text)) : root.shown > 0.5 ? Theme.selectText : Theme.text
            style: Theme.relic && !Theme.relicDark ? Text.Normal : Text.Outline
            styleColor: Theme.relic ? "#090407" : root.shown > 0.5 ? Theme.mix(root.fill, "#000000", 0.35) : Theme.sunken
            text: root.text !== "" ? root.text : Math.floor(root.shown * 100) + "%"
        }
    }
}
