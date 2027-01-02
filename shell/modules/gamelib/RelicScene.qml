pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.config
import qs.services

// Relic: the cathedral, and the games are its stained glass. The picked window is lit and its
// light falls on the floor; what is not installed has no light behind it
LineScene {
    id: root

    slots: 7
    ms: 520
    readonly property real k: Math.max(width / 1920, height / 1080)
    readonly property real middle: width / 2 + 240
    // the arch in parts of the window
    readonly property var arch: [[0, 100], [0, 25], [2, 20], [6, 15], [12, 11], [20, 7.5], [30, 4.5], [41, 2], [50, 0], [59, 2], [70, 4.5], [80, 7.5], [88, 11], [94, 15], [98, 20], [100, 25], [100, 100], [0, 100]]

    component Arch: Shape {
        id: shape
        property color color: "#000000"
        ShapePath {
            strokeWidth: -1
            fillColor: shape.color
            PathPolyline {
                path: root.arch.map(p => Qt.point(p[0] / 100 * shape.width, p[1] / 100 * shape.height))
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "#0d0608"
    }
    Image {
        width: 1922 * root.k
        height: 1082 * root.k
        anchors.horizontalCenter: parent.horizontalCenter
        source: Qt.resolvedUrl("../../assets/relic/sanctum-cathedral.png")
        smooth: false
    }
    // one mask for every window
    Arch {
        id: mask
        width: 336
        height: 616
        visible: false
        layer.enabled: true
        layer.samples: 4
    }
    Item {
        id: light
        width: 180
        height: 120
        visible: false
        layer.enabled: true
        GameArt {
            x: 40
            y: 30
            width: 100
            height: 60
            kind: "cover"
            game: GameLibrary.current
            detail: Qt.size(48, 0)
            ms: 500
        }
    }
    component Glow: MultiEffect {
        width: 180
        height: 120
        source: light
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: 40
        saturation: 0.6
    }
    Glow {
        x: root.middle - 540
        y: 30
        transform: Scale {
            xScale: 6
            yScale: 6.4
        }
        opacity: 0.5 * Math.max(0, 1 - root.away)
    }
    Glow {
        x: root.middle - 720
        y: 560
        transform: Scale {
            xScale: 8
            yScale: 5
        }
        opacity: 0.55 * Math.max(0, 1 - root.away)
    }
    Repeater {
        model: root.slots
        Item {
            id: pane
            required property int index
            readonly property int at: root.at(index)
            readonly property var g: GameLibrary.items[at] || null
            readonly property real d: at - root.pos
            readonly property real a: Math.abs(d)
            visible: !!g && a < 3
            width: 360
            height: 640
            x: root.middle - 180 + Math.sign(d) * (Math.min(a, 1) * 300 + Math.max(0, a - 1) * 190)
            y: 60 + Math.min(a, 1) * 70 + a * 26
            z: 9 - a
            scale: a < 1 ? 1 - a * 0.44 : Math.max(0.34, 0.68 - a * 0.12)
            opacity: Math.min(1, 3 - a)
            Arch {
                anchors.fill: parent
                color: "#2b1a14"
            }
            Arch {
                anchors.fill: parent
                anchors.margins: 6
                color: pane.a < 0.5 ? Theme.relicGold : "#8d6233"
            }
            Item {
                id: glass
                x: 12
                y: 12
                width: 336
                height: 616
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: mask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                    saturation: !pane.g || pane.g.installed ? 0.35 : 0.35 - Math.min(1, pane.a) * 1.1
                    contrast: 0.1
                }
                GameCover {
                    anchors.fill: parent
                    color: "#32171e"
                    game: pane.g
                }
                // the lead
                Shape {
                    anchors.fill: parent
                    ShapePath {
                        strokeColor: "#12080b"
                        strokeWidth: 5
                        fillColor: "transparent"
                        PathSvg {
                            path: "M168 0V616M0 154H336M0 308H336M0 462H336M0 154L168 20L336 154M84 154L168 231L252 154M0 308L84 385L0 462M336 308L252 385L336 462M84 385L168 308L252 385L168 462ZM84 616L168 539L252 616M118 118A50 50 0 1 0 218 118A50 50 0 1 0 118 118"
                        }
                    }
                }
            }
            Arch {
                anchors.fill: parent
                color: "#080305"
                opacity: Math.min(1, pane.a) * (pane.g && pane.g.installed ? 0.5 : 0.72)
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => root.pick(pane.at, m.button)
            }
        }
    }
    Rectangle {
        visible: !!GameLibrary.current
        z: 10
        anchors.horizontalCenter: parent.left
        anchors.horizontalCenterOffset: root.middle
        y: 724
        width: 840
        height: words.height + 44
        color: "#ee1a0b0f"
        border.width: 2
        border.color: Theme.relicBronze
        Rectangle {
            anchors.fill: parent
            anchors.margins: 5
            color: "transparent"
            border.width: 2
            border.color: Qt.alpha(Theme.relicGold, 0.4)
        }
        Column {
            id: words
            anchors.centerIn: parent
            spacing: 14
            GameTitle {
                anchors.horizontalCenter: parent.horizontalCenter
                room: 770
                pair: 63
                horizontalAlignment: Text.AlignHCenter
                color: "#ffdf9a"
                text: GameLibrary.current ? GameLibrary.current.name : ""
            }
            GameFacts {
                anchors.horizontalCenter: parent.horizontalCenter
            }
            GameButtons {
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }
    }
    Rectangle {
        z: 9
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 110
        gradient: Gradient {
            GradientStop {
                position: 0
                color: "#000d0608"
            }
            GradientStop {
                position: 0.6
                color: "#f20d0608"
            }
        }
    }
    GameHints {
        z: 11
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 64
            rightMargin: 64
            bottomMargin: 18
        }
        dimInk: "#e8cfae"
        onAct: w => GameLibrary.pressed(w)
    }
}
