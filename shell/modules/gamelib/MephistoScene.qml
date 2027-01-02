pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.config
import qs.services

// Mephisto: slabs of rock across the whole screen with lava between them. The picked one opens;
// what is not installed is nearly black
LineScene {
    id: root

    slots: 19
    readonly property int lean: 150          // how far a slab's top is to the right of its foot
    readonly property int shut: 128
    readonly property int shown: Math.min(9, count)
    readonly property real opened: width + lean * 2 - (shown - 1) * shut
    readonly property real first: Math.max(0, Math.min(count - shown, pos - 3))
    readonly property real slope: lean / Math.max(1, height)
    function slabX(i) {
        return -lean + (i - first) * shut + (opened - shut) * Math.max(0, Math.min(1, i - pos));
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: "#9c341a"
            }
            GradientStop {
                position: 0.45
                color: "#f0c472"
            }
            GradientStop {
                position: 1
                color: "#d45c2a"
            }
        }
        // the lava breathes
        SequentialAnimation on opacity {
            running: root.visible && !Motion.calm
            loops: Animation.Infinite
            NumberAnimation {
                to: 0.72
                duration: 1700
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                to: 1
                duration: 1700
                easing.type: Easing.InOutSine
            }
        }
    }
    Repeater {
        model: root.slots
        Item {
            id: slab
            required property int index
            readonly property int at: root.at(index)
            readonly property var g: GameLibrary.items[at] || null
            readonly property real open: Math.max(0, 1 - Math.abs(at - root.pos))
            readonly property bool free: !!g && !g.installed
            visible: !!g && x < root.width && x + width > -root.lean
            x: root.slabX(at)
            width: root.shut + (root.opened - root.shut) * open - 7
            height: root.height
            clip: true
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, -root.slope, 0, root.lean, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }
            Item {
                // straight again
                width: slab.width + root.lean
                height: slab.height
                transform: Matrix4x4 {
                    matrix: Qt.matrix4x4(1, root.slope, 0, -root.lean, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
                }
                GameCover {
                    id: art
                    anchors.fill: parent
                    color: "#140d0e"
                    game: slab.g
                    kind: slab.free ? "cover" : "hero"
                    fx: slab.free ? 0.5 : 0.72
                    layer.enabled: slab.open < 1
                    layer.effect: MultiEffect {
                        colorization: 0.9 * (1 - slab.open)
                        colorizationColor: "#d98a63"
                    }
                }
                Loader {
                    // the wide picture of what is not installed: only for the open one
                    anchors.fill: parent
                    active: slab.free && GameLibrary.cursor === slab.at
                    sourceComponent: GameArt {
                        game: slab.g
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    color: "#0a0506"
                    opacity: (slab.free ? 0.82 : 0.5) * (1 - slab.open)
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop {
                            position: 0.45
                            color: "#00070405"
                        }
                        GradientStop {
                            position: 0.88
                            color: "#f0070405"
                        }
                    }
                }
                GameText {
                    // along the slab's side
                    visible: !art.bare || slab.open > 0
                    x: 76
                    y: parent.height - 150
                    role: "head"
                    width: 800
                    elide: Text.ElideRight
                    opacity: 1 - Math.min(1, slab.open * 3)
                    color: slab.free ? Theme.textDim : Theme.text
                    transformOrigin: Item.TopLeft
                    rotation: -Math.atan(1 / root.slope) * 180 / Math.PI
                    text: slab.g ? slab.g.name : ""
                }
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => root.pick(slab.at, m.button)
            }
        }
    }
    Column {
        x: Math.max(70, root.slabX(GameLibrary.cursor) + 150)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 104
        opacity: Math.max(0, 1 - root.away * 4)
        visible: !!GameLibrary.current && opacity > 0
        spacing: 22
        GameTitle {
            steps: [126, 84, 63, 42]
            pair: 84
            room: Math.max(600, root.opened - 420)
            style: Text.Raised
            styleColor: "#0b0708"
            text: GameLibrary.current ? GameLibrary.current.name : ""
        }
        GameFacts {}
        GameButtons {}
    }
    Item {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        width: hints.width + 130
        height: 60
        clip: true
        Rectangle {
            x: 20
            width: parent.width
            height: parent.height
            color: "#070405"
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, -0.6, 0, 36, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }
        }
        GameHints {
            id: hints
            anchors.right: parent.right
            anchors.rightMargin: 40
            anchors.verticalCenter: parent.verticalCenter
            packed: true
            width: implicitWidth
            onAct: w => GameLibrary.pressed(w)
        }
    }
}
