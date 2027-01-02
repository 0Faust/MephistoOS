import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.gametune

// «Launch options»: the game tuner's own card (services/GameTune) over the scene
Item {
    id: root

    readonly property var game: GameLibrary.current && GameLibrary.current.steamId ? GameTune.game(GameLibrary.current.steamId) : null
    Keys.onEscapePressed: GameLibrary.layer = ""     // from a field of the card
    function press(what) {
        if (what === "back" || what === "x")
            GameLibrary.layer = "";
        else if (what === "up" || what === "down")
            page.contentY = Math.max(0, Math.min(page.contentHeight - page.height, page.contentY + (what === "up" ? -120 : 120)));
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Theme.smooth ? Theme.desk : "#050304", 0.82)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: GameLibrary.layer = ""
        }
    }
    PxWindow {
        anchors.centerIn: parent
        width: Math.min(root.width - 200, Theme.u * 300)
        height: Math.min(root.height - 120, titleHeight + card.implicitHeight + Theme.pad * 2 + Theme.u * 4)
        title: GameLibrary.current ? GameLibrary.current.name : ""
        icon: "gamepad"
        translucent: false
        onCloseClicked: GameLibrary.layer = ""
        Flickable {
            id: page
            anchors.fill: parent
            contentHeight: card.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            GameTuneCard {
                id: card
                visible: !!root.game
                width: page.width
                game: root.game
            }
            PxText {
                visible: !root.game
                text: GameTune.data ? I18n.t("Об этой игре пока ничего не известно.", "Nothing is known about this game yet.") : I18n.t("Смотрю…", "Looking…")
            }
        }
    }
}
