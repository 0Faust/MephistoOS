import QtQuick
import qs.config
import qs.services
import qs.widgets

Item {
    property color ink: Skin.text
    property bool mac: false
    implicitWidth: Theme.u * 11
    implicitHeight: implicitWidth
    PxIcon {
        anchors.centerIn: parent
        ink: parent.ink
        fill: parent.ink
        light: parent.ink
        bitmap: ["...........",".######....",".#....##...",".#....#.#..",
            ".#....###..",".#......#..",".#.####.#..",".#......#..",
            ".#.##...#..",".########..","..........."]
    }
}
