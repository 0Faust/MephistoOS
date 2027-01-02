import QtQuick
import qs.config
import qs.services

// Play, the launch options (Steam's games) and the menu of the picked game
Grid {
    id: root

    property var game: GameLibrary.current
    property bool onArt: false
    property bool upright: false
    columns: upright ? 1 : 3
    spacing: 12
    readonly property real wide: upright ? Math.max(play.implicitWidth, tune.visible ? tune.implicitWidth : 0) : 0

    GameButton {
        id: play
        width: Math.max(root.wide, implicitWidth)
        go: true
        onArt: root.onArt
        text: root.game && !root.game.installed ? I18n.t("Установить", "Install") : "▶ " + I18n.t("Играть", "Play")
        onClicked: GameLibrary.play(root.game)
    }
    GameButton {
        id: tune
        width: Math.max(root.wide, implicitWidth)
        visible: !!root.game && root.game.installed && !!root.game.steamId
        onArt: root.onArt
        text: I18n.t("Параметры", "Options")
        onClicked: GameLibrary.tune(root.game)
    }
    GameButton {
        width: Math.max(root.wide, implicitWidth)
        onArt: root.onArt
        text: "···"
        onClicked: GameLibrary.layer = "menu"
    }
}
