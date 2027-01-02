import QtQuick
import qs.config
import qs.services

// What the keys do, or the gamepad's buttons by its own make's letters once it is used; each
// can be clicked too
Item {
    id: root

    property color ink: Theme.text
    property color dimInk: Theme.textDim
    property bool packed: false              // everything side by side, as narrow as it is
    signal act(string what)

    readonly property var letters: GameLibrary.byPad && GameLibrary.pad !== "none" ? ({
            "sony": ["✚", "✕", "□", "△", "○"],
            "nintendo": ["✚", "B", "Y", "X", "A"]
        })[GameLibrary.pad] || ["✚", "A", "X", "Y", "B"] : null
    readonly property var game: GameLibrary.current
    readonly property var list: [
        [letters ? letters[0] : "←→", I18n.t("Выбрать", "Choose"), ""]
    ].concat(game ? [[letters ? letters[1] : "Enter", game.installed ? I18n.t("Играть", "Play") : I18n.t("Установить", "Install"), "ok"]] : [], game && game.steamId && game.installed ? [[letters ? letters[2] : "Tab", I18n.t("Параметры", "Options"), "x"]] : [], [
        [letters ? letters[3] : I18n.t("Буквы", "Letters"), I18n.t("Поиск", "Search"), "y"],
        [letters ? (GameLibrary.pad === "nintendo" ? "+" : "≡") : "F2", I18n.t("Меню", "Menu"), "menu"],
        [letters ? letters[4] : "Esc", GameLibrary.query ? I18n.t("Сбросить поиск", "Clear the search") : I18n.t("Закрыть", "Close"), "back"]
    ])
    implicitWidth: row.implicitWidth + (packed ? 28 + add.implicitWidth : 0)
    implicitHeight: Math.max(row.implicitHeight, 30)

    component Hint: Item {
        id: hint
        property var what: ["", "", ""]
        implicitWidth: line.implicitWidth
        implicitHeight: line.implicitHeight
        Row {
            id: line
            spacing: 9
            Rectangle {
                width: Math.max(height, key.implicitWidth + 14)
                height: Math.max(28, key.implicitHeight + 2)
                color: Theme.smooth ? Qt.alpha(Theme.face, 0.6) : Theme.face
                radius: Theme.mosaic ? 6 : Theme.serp ? 14 : 0
                border.width: Theme.smooth ? 1 : 2
                border.color: Theme.smooth ? Qt.alpha(Theme.text, 0.16) : Theme.relic ? Theme.relicBronze : Theme.mix(Theme.face, Theme.text, 0.3)
                GameText {
                    id: key
                    anchors.centerIn: parent
                    text: hint.what[0]
                }
            }
            GameText {
                anchors.verticalCenter: parent.verticalCenter
                color: area.containsMouse && hint.what[2] ? root.ink : root.dimInk
                text: hint.what[1]
            }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            enabled: hint.what[2] !== ""
            onClicked: root.act(hint.what[2])
        }
    }
    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 28
        Repeater {
            model: root.list
            Hint {
                required property var modelData
                what: modelData
            }
        }
    }
    Hint {
        id: add
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: !root.letters
        what: ["+", I18n.t("Добавить свою", "Add your own"), "own"]
    }
}
