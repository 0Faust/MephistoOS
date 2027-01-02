pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services

// Classic: the desk in the room, by the theme's hour. The picked game plays on the monitor, the
// boxes stand in front; the picked one is lifted
LineScene {
    id: root

    slots: 27
    ms: 260
    readonly property real side: Math.round((width - 1920) / 2)     // a wider screen has the desk in its middle
    readonly property int pitch: 150
    function boxAt(i) {
        return 70 + i * pitch + (i >= GameLibrary.ready && GameLibrary.ready > 0 ? 56 : 0);
    }
    // whole pixels of the boxes' own art
    readonly property real scroll: {
        const all = boxAt(count - 1) + 128 + 70, want = 70 + pos * pitch - (width / 2 - 200);
        return 4 * Math.round(Math.max(0, Math.min(Math.max(0, all - width), want)) / 4);
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.night ? "#170f17" : "#5a3829"
    }
    Image {
        readonly property real k: Math.max(1, root.width / 1972)
        width: 1972 * k
        height: 760 * k
        anchors.horizontalCenter: parent.horizontalCenter
        source: Qt.resolvedUrl("../../assets/classic/settings_studio_bg" + (Theme.night ? ".png" : "_day.png"))
        smooth: false
    }
    Item {
        x: root.side + 516
        y: 112
        width: 728
        height: 420
        Rectangle {
            anchors.fill: parent
            color: "#0c0a12"
        }
        GameArt {
            anchors.fill: parent
            game: GameLibrary.current
            ms: 200
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop {
                    position: 0.3
                    color: "#000c0a12"
                }
                GradientStop {
                    position: 0.78
                    color: "#f20c0a12"
                }
            }
        }
        Image {
            anchors.fill: parent
            source: Qt.resolvedUrl("../../assets/classic/scanlines.png")
            fillMode: Image.Tile
            smooth: false
        }
        Column {
            x: 26
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 22
            spacing: 12
            GameTitle {
                room: 676
                color: "#ffffff"
                text: GameLibrary.current ? GameLibrary.current.name : ""
            }
            GameFacts {
                ink: "#f3ecf7"
                dimInk: "#bcb0c8"
                spacing: 24
            }
            GameButtons {
                visible: !!GameLibrary.current
            }
        }
    }
    Image {
        x: root.side + 40
        y: -42
        width: 1680
        height: 952
        source: Qt.resolvedUrl("../../assets/classic/" + (Theme.night ? "desk_scene.png" : "desk_scene_day.png"))
        smooth: false
    }
    Repeater {
        model: root.slots
        Item {
            id: box
            required property int index
            readonly property int at: root.at(index)
            readonly property var g: GameLibrary.items[at] || null
            readonly property real near: Math.max(0, 1 - Math.abs(at - root.pos))
            visible: !!g && x > -150 && x < root.width
            x: root.boxAt(at) - root.scroll
            y: root.height - 66 - 192 - 4 * Math.round(near * 13)
            width: 128
            height: 192
            Rectangle {
                x: 8
                y: 6
                width: 132
                height: 186
                color: "#0f0b14"
            }
            Rectangle {
                x: 128
                width: 8
                height: 188
                color: "#1f1826"
            }
            Rectangle {
                anchors.fill: parent
                color: GameLibrary.cursor === box.at ? Theme.accent : "#0f0b14"
            }
            GameCover {
                x: 4
                y: 4
                width: 120
                height: 184
                game: box.g
            }
            Rectangle {
                // the spine catches the light
                x: 4
                y: 4
                width: 6
                height: 184
                color: "#38ffffff"
            }
            Rectangle {
                visible: !!box.g && !box.g.installed
                x: 4
                y: 4
                width: 120
                height: 184
                color: Qt.rgba(0.06, 0.04, 0.08, 0.55 * (1 - box.near))
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: m => root.pick(box.at, m.button)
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
            bottomMargin: 16
        }
        ink: "#ffffff"
        dimInk: Theme.night ? "#bcb0c8" : "#f4e3d2"
        onAct: w => GameLibrary.pressed(w)
    }
}
