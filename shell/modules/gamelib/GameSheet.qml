pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// A list over the scene: the game's menu, or the programs to add a game from. rows: [{text, sub?,
// icon?, run}]. The keys and the gamepad come through press()
Item {
    id: root

    property string title: ""
    property string note: ""
    property var rows: []
    property bool stays: false               // a pick does not close it by itself
    property int cursor: 0
    property real wide: 420
    readonly property real line: Theme.smooth ? 46 : 48
    signal closed

    onRowsChanged: cursor = Math.max(0, Math.min(cursor, rows.length - 1))
    function press(what) {
        if (what === "up")
            cursor = (cursor + rows.length - 1) % Math.max(1, rows.length);
        else if (what === "down")
            cursor = (cursor + 1) % Math.max(1, rows.length);
        else if (what === "ok")
            pick(cursor);
        else if (what === "back" || what === "menu")
            closed();
    }
    function pick(i) {
        const r = rows[i];
        if (!r)
            return;
        if (!stays)
            closed();
        r.run();
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.smooth ? Theme.desk : "#050304", 0.55)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: root.closed()
            onWheel: w => root.press(w.angleDelta.y > 0 ? "up" : "down")
        }
    }
    PxBox {
        id: box
        anchors.centerIn: parent
        width: root.wide
        height: head.height + list.height + 40
        corner: 16
        solid: true
        color: Theme.face
        MouseArea {
            anchors.fill: parent
        }
        Column {
            id: head
            x: 24
            y: 20
            width: box.width - 48
            spacing: 4
            bottomPadding: 12
            GameText {
                width: parent.width
                role: "head"
                elide: Text.ElideRight
                text: root.title
            }
            GameText {
                width: parent.width
                visible: text !== ""
                dim: true
                wrapMode: Text.Wrap
                text: root.note
            }
        }
        ListView {
            id: list
            x: 12
            y: head.y + head.height
            width: box.width - 24
            height: Math.min(root.rows.length, 11) * root.line
            clip: true
            model: root.rows.length
            currentIndex: root.cursor
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            delegate: Rectangle {
                id: row
                required property int index
                readonly property var r: root.rows[index] || ({})
                width: list.width
                height: root.line
                radius: Theme.mosaic ? 8 : Theme.serp ? 14 : 0
                color: root.cursor === index ? Theme.accent : "transparent"
                AppIcon {
                    id: icon
                    visible: row.r.icon !== undefined
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    size: 32
                    iconName: row.r.icon || ""
                }
                GameText {
                    anchors.left: parent.left
                    anchors.leftMargin: icon.visible ? 56 : 14
                    anchors.right: sub.left
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    color: root.cursor === row.index ? Theme.selectText : Theme.text
                    text: row.r.text || ""
                }
                GameText {
                    id: sub
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.cursor === row.index ? Theme.selectText : Theme.textDim
                    text: row.r.sub || ""
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onPositionChanged: root.cursor = row.index
                    onClicked: root.pick(row.index)
                }
            }
        }
    }
}
