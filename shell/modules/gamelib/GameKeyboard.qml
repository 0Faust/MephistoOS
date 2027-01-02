pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// Letters for the gamepad: the way keys walk, `ok` types, `x` takes the last one back
PxBox {
    id: root

    property bool latin: true          // most games' names are
    property int row: 1
    property int col: 0
    signal typed(string text)
    signal erased
    signal closed

    readonly property var letters: ["1234567890"].concat(latin ? ["qwertyuiop", "asdfghjkl", "zxcvbnm"] : ["йцукенгшщзх", "фывапролджэ", "ячсмитьбюъё"])
    readonly property var rows: letters.map(l => l.split("")).concat([[latin ? "РУС" : "ENG", I18n.t("Пробел", "Space"), "⌫", I18n.t("Готово", "Done")]])
    readonly property real key: 64

    function press(what) {
        const across = way => {
            // the same place of a longer or a shorter row
            const from = rows[row].length;
            row = (row + way + rows.length) % rows.length;
            col = Math.round((col + 0.5) / from * rows[row].length - 0.5);
        };
        if (what === "left" || what === "right")
            col = (col + (what === "left" ? -1 : 1) + rows[row].length) % rows[row].length;
        else if (what === "up")
            across(-1);
        else if (what === "down")
            across(1);
        else if (what === "ok")
            hit(row, col);
        else if (what === "x")
            erased();
        else
            closed();
    }
    function hit(r, c) {
        if (r < rows.length - 1)
            typed(rows[r][c]);
        else if (c === 0)
            latin = !latin;
        else if (c === 1)
            typed(" ");
        else if (c === 2)
            erased();
        else
            closed();
    }

    width: 11 * (key + 8) + 40
    height: 5 * (key + 8) + 32
    corner: 20
    solid: true
    shadow: true
    color: Theme.face
    MouseArea {
        anchors.fill: parent
    }
    Column {
        anchors.centerIn: parent
        spacing: 8
        Repeater {
            model: root.rows.length
            Row {
                id: line
                required property int index
                readonly property var keys: root.rows[index] || []
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                Repeater {
                    model: line.keys.length
                    Rectangle {
                        id: cap
                        required property int index
                        readonly property bool on: root.row === line.index && root.col === index
                        width: line.index < root.rows.length - 1 ? root.key : index === 1 ? 300 : 150
                        height: root.key
                        radius: Theme.mosaic ? 8 : Theme.serp ? 18 : 0
                        color: on ? Theme.accent : Theme.faceAlt
                        GameText {
                            anchors.centerIn: parent
                            role: Theme.relic || Theme.mephisto ? "body" : "value"
                            color: cap.on ? Theme.selectText : Theme.text
                            text: line.keys[cap.index] || ""
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                root.row = line.index;
                                root.col = cap.index;
                                root.hit(line.index, cap.index);
                            }
                        }
                    }
                }
            }
        }
    }
}
