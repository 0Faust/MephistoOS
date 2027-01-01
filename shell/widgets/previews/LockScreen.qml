pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.widgets

// Settings → Lock preview. It follows the active MephistoOS lock looks and their
// pixels/CRT unlock effects instead of showing the retired NGO lock artwork.
Scene {
    id: root

    readonly property bool mosaic: variant === "mosaic"
    readonly property bool gothic: variant === "gothic"
    readonly property bool retro: variant === "2004"
    readonly property string fx: variant.indexOf("fx:") === 0 ? variant.slice(3) : ""
    readonly property bool mistake: variant === "reactions" && t > 0.62 && t < 0.82
    readonly property int typed: variant === "reactions" ? Math.min(6, Math.floor(seg(0.08, 0.55) * 7)) : Math.floor(seg(0.2, 0.8) * 5)
    readonly property color coal: "#0b0809"
    readonly property color blood: "#9a1521"
    readonly property color ember: "#d45c2a"
    readonly property color gold: "#d8b36a"
    readonly property color bone: "#f2e6d0"

    Rectangle {
        anchors.fill: parent
        visible: root.fx !== ""
        color: "#171214"
        Rectangle {
            x: parent.width * 0.14
            y: parent.height * 0.2
            width: parent.width * 0.54
            height: parent.height * 0.58
            color: "#241a1d"
            border.width: Math.max(1, Theme.u / 2)
            border.color: root.gold
            Rectangle {
                width: parent.width
                height: Theme.u * 5
                color: "#9a1521"
            }
        }
    }

    Item {
        id: lockFace
        anchors.fill: parent

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: root.retro ? "#172538" : root.coal }
                GradientStop { position: 0.48; color: root.gothic ? "#171214" : "#291619" }
                GradientStop { position: 1.0; color: root.retro ? "#080d15" : "#090607" }
            }
        }

        Rectangle {
            visible: !root.retro
            width: Math.min(parent.width, parent.height) * 0.6
            height: width
            x: parent.width * 0.66 - width / 2
            y: parent.height * 0.1 - height / 2
            radius: width / 2
            color: root.gothic ? "#5b3b2d" : root.blood
            opacity: root.gothic ? 0.26 : 0.38
            border.width: Math.max(1, Theme.u)
            border.color: root.gothic ? root.gold : "#c5333b"
        }

        // A compact login card carries the charcoal, iron, parchment and ember palette.
        Rectangle {
            id: card
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.62, Theme.u * 230)
            height: Math.min(parent.height * 0.72, Theme.u * 154)
            color: root.retro ? "#1c2838" : "#171214"
            border.width: Math.max(1, Theme.u)
            border.color: root.mistake ? "#e0382e" : root.gothic ? "#9a7c52" : "#5a2427"
            radius: root.gothic ? Theme.u * 2 : 0

            Rectangle {
                width: parent.width
                height: Math.max(2, Theme.u * 4)
                color: root.retro ? "#7d422c" : root.gothic ? "#9a7c52" : root.blood
            }
            Column {
                anchors.centerIn: parent
                width: parent.width * 0.82
                spacing: Math.max(2, Theme.u * 3)

                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.gothic ? "12:00" : "MEPHISTOOS"
                    kind: root.gothic ? "title" : "tiny"
                    color: root.gothic ? root.gold : root.bone
                }
                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.gothic ? "12:00" : root.retro ? "MephistoOS 98" : "12:00"
                    kind: root.retro ? "body" : "title"
                    color: root.gothic ? root.bone : root.gold
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width * 0.88
                    height: Math.max(Theme.u * 10, 12)
                    color: root.gothic ? "#0e0a0b" : "#0b0809"
                    border.width: Math.max(1, Theme.u / 2)
                    border.color: root.mistake ? "#e0382e" : root.gothic ? "#4a372a" : "#342629"
                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.u * 2
                        Repeater {
                            model: root.typed
                            delegate: Rectangle {
                                required property int index
                                width: Theme.u * 2
                                height: width
                                radius: root.gothic ? width / 2 : 0
                                color: root.mistake ? "#e0382e" : root.gothic ? root.gold : root.ember
                            }
                        }
                    }
                }

                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Theme.u * 3
                    visible: root.variant === "indicators"
                    PxText { text: "CAPS"; kind: "tiny"; color: root.gold }
                    PxText { text: "RU"; kind: "tiny"; color: root.bone }
                    PxText { text: "87%"; kind: "tiny"; color: root.bone }
                }
                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.retro
                    text: "SAVE SLOT 01   ·   3 LIVES"
                    kind: "tiny"
                    color: root.gold
                }
            }
        }

        // The gothic look's signature: a bronze portrait medallion above the card.
        Rectangle {
            visible: root.gothic
            anchors.horizontalCenter: parent.horizontalCenter
            y: card.y - height * 0.55
            width: Math.min(parent.height * 0.22, Theme.u * 48)
            height: width
            radius: width / 2
            color: "#2b211d"
            border.width: Math.max(1, Theme.u * 2)
            border.color: root.mistake ? "#9a1521" : root.gold
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.62
                height: width
                radius: width / 2
                color: "#090607"
                border.width: Math.max(1, Theme.u)
                border.color: "#9a7c52"
                PxText {
                    anchors.centerIn: parent
                    text: "M"
                    kind: "title"
                    color: root.bone
                }
            }
        }
    }

    // Mosaic: a light clock in the corner, a round portrait and one rounded field
    Item {
        visible: root.mosaic
        anchors.fill: parent
        readonly property real k: height / 200
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.mix(Theme.accent, "#16171b", 0.55) }
                GradientStop { position: 1; color: "#16171b" }
            }
        }
        Column {
            x: 14 * parent.k
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10 * parent.k
            Text {
                text: "12:00"
                color: "#ffffff"
                font.family: "Noto Sans"
                font.weight: Font.Light
                font.pixelSize: Math.max(12, 30 * root.height / 200)
            }
        }
        Column {
            anchors.centerIn: parent
            spacing: 10 * parent.k
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: root.height * 0.24
                height: width
                radius: width / 2
                color: "#e8eaf0"
            }
            Rectangle {
                width: root.height * 0.66
                height: root.height * 0.11
                radius: 4
                color: Qt.rgba(0, 0, 0, 0.45)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.5)
                Row {
                    x: parent.height * 0.4
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Repeater {
                        model: root.typed
                        Rectangle {
                            width: 5
                            height: 5
                            radius: 2.5
                            color: "#ffffff"
                        }
                    }
                }
            }
        }
    }

    ShaderEffect {
        anchors.fill: parent
        visible: root.fx !== ""
        property var source: ShaderEffectSource {
            sourceItem: lockFace
            hideSource: true
        }
        property real progress: root.seg(0.12, 0.9)
        property real style: ["heart", "pixels", "crt", "gate", "glitch"].indexOf(root.fx)
        property real cell: Math.max(1, Theme.u / 2)
        property size resolution: Qt.size(width, height)
        property point origin: Qt.point(0.5, 0.55)
        property color accent: root.gothic ? root.gold : root.blood
        property color light: root.bone
        fragmentShader: Qt.resolvedUrl("../../shaders/unlock_reveal.frag.qsb")
    }
}
