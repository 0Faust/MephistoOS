import QtQuick
import QtQuick.Shapes
import qs.config

// A button of the library in the theme's own make. go: the main one; onArt: it stands on a
// game's picture, which the theme's colours know nothing of
Item {
    id: root

    property string text: ""
    property bool go: false
    property bool onArt: false
    property bool picked: false
    signal clicked

    readonly property color ink: Theme.mephisto && go ? "#0c0606" : Theme.relic && go ? "#fff8ef" : go ? Theme.selectText : onArt ? "#ffffff" : Theme.text
    readonly property bool hot: area.containsMouse || picked
    implicitWidth: label.implicitWidth + (Theme.mephisto ? 80 : Theme.smooth ? 48 : 40)
    implicitHeight: Theme.mosaic ? 46 : 52
    scale: area.pressed ? 0.97 : 1

    Loader {
        anchors.fill: parent
        sourceComponent: Theme.mephisto ? slanted : Theme.relic ? plaque : Theme.smooth ? soft : block
    }
    Component {
        id: soft
        Rectangle {
            radius: Theme.mosaic ? 8 : height / 2
            color: root.go ? Theme.accent : root.onArt ? Qt.rgba(1, 1, 1, root.hot ? 0.3 : 0.18) : Qt.alpha(Theme.text, root.hot ? 0.2 : 0.1)
            border.width: root.picked ? 2 : 1
            border.color: root.picked ? (root.onArt ? "#ffffff" : Theme.text) : root.go ? "transparent" : root.onArt ? Qt.rgba(1, 1, 1, 0.24) : Qt.alpha(Theme.text, 0.14)
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                visible: root.go && root.hot
                color: Qt.rgba(1, 1, 1, 0.14)
            }
        }
    }
    Component {
        id: block
        Rectangle {
            color: root.go ? Theme.accent : root.hot ? Theme.pixelHover : Theme.face
            border.width: 4
            border.color: root.picked ? Theme.text : "#0f0b14"
            Rectangle {
                x: 4
                y: 4
                width: parent.width - 8
                height: 4
                color: Qt.rgba(1, 1, 1, 0.2)
            }
            Rectangle {
                x: 4
                y: parent.height - 8
                width: parent.width - 8
                height: 4
                color: Qt.rgba(0, 0, 0, 0.35)
            }
        }
    }
    Component {
        id: plaque
        Rectangle {
            color: root.go ? Theme.relicCrimson : root.hot ? Theme.pixelHover : Theme.face
            border.width: 2
            border.color: root.go || root.hot ? Theme.relicGold : Theme.relicBronze
        }
    }
    Component {
        id: slanted
        Shape {
            id: shape
            ShapePath {
                fillColor: root.go ? (root.hot ? "#e87a3c" : "#d45c2a") : root.hot ? "#33221f" : "#1d1416"
                strokeColor: root.go || root.hot ? "#f0c472" : "#8a5a3c"
                strokeWidth: 2
                joinStyle: ShapePath.MiterJoin
                startX: 22
                startY: 1
                PathLine {
                    x: shape.width - 1
                    y: 1
                }
                PathLine {
                    x: shape.width - 22
                    y: shape.height - 1
                }
                PathLine {
                    x: 1
                    y: shape.height - 1
                }
                PathLine {
                    x: 22
                    y: 1
                }
            }
        }
    }
    GameText {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: root.ink
        font.weight: Theme.smooth && root.go ? Font.DemiBold : Font.Normal
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
