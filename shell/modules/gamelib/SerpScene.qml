pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

// Serpantinum: the covers lie along the serpent, the picked one in the middle; its own colours
// light the room behind, and a plate of glass below tells about it
LineScene {
    id: root

    slots: 15
    function px(d) {
        const a = Math.abs(d);
        return Math.sign(d) * (Math.min(a, 1) * 345 + Math.max(0, a - 1) * 262);
    }
    function py(d) {
        return Math.sin(d * 1.25) * 105;
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.desk
    }
    // a small picture, blurred and stretched: softer than a big one and next to free
    Item {
        id: small
        width: 320
        height: 180
        visible: false
        layer.enabled: true
        GameArt {
            anchors.fill: parent
            game: GameLibrary.current
            detail: Qt.size(96, 0)
            ms: 700
        }
    }
    MultiEffect {
        width: 320
        height: 180
        transform: Scale {
            xScale: root.width / 320
            yScale: root.height / 180
        }
        source: small
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: 48
        saturation: 0.35
        opacity: Theme.dark ? 0.58 : 0.5
    }
    Shape {
        id: ribbon
        x: root.width / 2
        y: 176 + 225
        preferredRendererType: Shape.CurveRenderer
        readonly property var line: {
            const out = [], end = Math.ceil(root.width / 524) + 2;
            for (let d = -end; d <= end; d += 0.1)
                out.push(Qt.point(root.px(d), root.py(d)));
            return out;
        }
        ShapePath {
            strokeWidth: 74
            strokeColor: Qt.alpha(Theme.text, 0.13)
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin
            PathPolyline {
                path: ribbon.line
            }
        }
    }
    Repeater {
        model: root.slots
        Item {
            id: card
            required property int index
            readonly property int at: root.at(index)
            readonly property var g: GameLibrary.items[at] || null
            readonly property real d: at - root.pos
            readonly property real a: Math.abs(d)
            readonly property real near: Math.max(0, 1 - a)
            visible: !!g && a < root.slots / 2
            width: 300
            height: 450
            x: root.width / 2 - 150 + root.px(d)
            y: 176 + root.py(d)
            z: 20 - a
            rotation: Math.min(a, 1) * Math.cos(d * 1.25) * 9
            scale: a < 1 ? 1.08 - a * 0.37 : Math.max(0.42, 0.8 - a * 0.09)
            opacity: Math.min(1, 7 - a)
            RectangularShadow {
                anchors.fill: parent
                radius: 30
                blur: 46
                offset: Qt.vector2d(0, 24)
                color: Qt.rgba(0, 0, 0, Theme.dark ? 0.5 : 0.28)
            }
            ClippingRectangle {
                anchors.fill: parent
                radius: 30
                color: Theme.faceAlt
                GameCover {
                    anchors.fill: parent
                    game: card.g
                }
                Rectangle {
                    // not installed: behind a mist
                    visible: !!card.g && !card.g.installed
                    anchors.fill: parent
                    color: Qt.alpha(Theme.desk, 0.5 * (1 - card.near))
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: 30
                color: "transparent"
                border.width: 1.5
                border.color: Qt.rgba(1, 1, 1, 0.24 + card.near * 0.3)
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => root.pick(card.at, m.button)
            }
        }
    }
    GlassPlate {
        id: plate
        visible: !!GameLibrary.current
        anchors.horizontalCenter: parent.horizontalCenter
        y: 728
        width: Math.max(820, info.width + 68)
        height: Math.max(words.height, buttons.height) + 52
        radius: 40
        fill: Qt.alpha(Theme.face, Theme.dark ? 0.62 : 0.72)
        sheen: 0.5
        Item {
            id: info
            x: 34
            y: 26
            width: Math.max(752, words.width + 40 + buttons.width)
            height: parent.height - 52
            Column {
                id: words
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14
                GameTitle {
                    room: 900
                    text: GameLibrary.current ? GameLibrary.current.name : ""
                }
                GameFacts {}
            }
            GameButtons {
                id: buttons
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                upright: true
            }
        }
    }
    GameHints {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 64
            rightMargin: 64
            bottomMargin: 20
        }
        dimInk: Theme.text
        onAct: w => GameLibrary.pressed(w)
    }
}
