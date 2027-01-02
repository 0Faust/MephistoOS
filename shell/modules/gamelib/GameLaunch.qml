import QtQuick
import qs.config
import qs.services

// «Starting…» with the game's picture, till its window is there; after two minutes, what to do
Item {
    id: root

    readonly property var game: GameLibrary.launching
    readonly property string store: game ? ({ "steam": "Steam", "faugus": "Faugus", "lutris": "Lutris" })[game.source] || "Heroic" : ""
    readonly property bool canOpen: !!game && game.source !== "own"
    property int cursor: 0
    readonly property color shade: Theme.smooth ? Theme.desk : "#0b0708"

    function press(what) {
        if (what === "back")
            GameLibrary.late || (game && !game.installed) ? GameLibrary.stopWaiting() : GameLibrary.close();
        else if (GameLibrary.late && (what === "left" || what === "right"))
            cursor = canOpen ? 1 - cursor : 0;
        else if (GameLibrary.late && what === "ok")
            canOpen && cursor === 0 ? GameLibrary.openStore(game) : GameLibrary.stopWaiting();
    }

    Rectangle {
        anchors.fill: parent
        color: root.shade
        MouseArea {
            anchors.fill: parent
        }
    }
    GameArt {
        width: parent.width
        height: parent.height * 0.86
        game: root.game
        ms: 0
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0.25
                color: Qt.alpha(root.shade, 0)
            }
            GradientStop {
                position: 0.84
                color: root.shade
            }
        }
    }
    Column {
        x: 90
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 90
        spacing: 22
        GameTitle {
            room: root.width - 180
            text: root.game ? root.game.name : ""
        }
        GameText {
            role: "value"
            width: Math.min(implicitWidth, root.width - 180)
            wrapMode: Text.Wrap
            text: !root.game ? "" : !root.game.installed ? I18n.t("Открываю ", "Opening ") + root.store + "…"
                : GameLibrary.late ? I18n.t("Прошло две минуты, а окна игры всё нет.", "Two minutes have passed and there is still no window of the game.") + (root.canOpen ? I18n.t(" Возможно, ", " Maybe ") + root.store + I18n.t(" ждёт ответа или обновляет игру.", " waits for an answer or updates the game.") : "")
                : I18n.t("Запускаю…", "Starting…")
        }
        Row {
            visible: GameLibrary.late
            spacing: 12
            GameButton {
                visible: root.canOpen
                go: true
                picked: root.cursor === 0
                text: I18n.t("Открыть ", "Open ") + root.store
                onClicked: GameLibrary.openStore(root.game)
            }
            GameButton {
                picked: !root.canOpen || root.cursor === 1
                text: I18n.t("Вернуться к играм", "Back to the games")
                onClicked: GameLibrary.stopWaiting()
            }
        }
        // something moves: it is not stuck
        Rectangle {
            visible: !GameLibrary.late
            width: root.width - 180
            height: 4
            color: Qt.alpha(Theme.text, 0.16)
            clip: true
            Rectangle {
                id: runner
                width: parent.width * 0.22
                height: parent.height
                color: Theme.accent
                NumberAnimation on x {
                    running: root.visible && !GameLibrary.late && !Motion.still
                    loops: Animation.Infinite
                    from: -runner.width
                    to: root.width - 180
                    duration: 1900
                    easing.type: Easing.InOutSine
                }
            }
        }
    }
}
