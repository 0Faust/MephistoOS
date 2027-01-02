import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// What is being looked for, and the clock
Row {
    id: root

    property bool always: false              // «just type» is said before anything is typed
    readonly property bool busy: GameLibrary.query !== "" || GameLibrary.layer === "keys"
    spacing: 14
    SystemClock {
        id: clock
        enabled: root.always
        precision: SystemClock.Minutes
    }
    PxBox {
        visible: root.always || root.busy
        width: 380
        height: 48
        corner: Theme.serp ? 24 : 8
        color: Theme.smooth ? Qt.alpha(Theme.face, 0.6) : Theme.face
        prominent: root.busy
        GameText {
            x: 18
            width: parent.width - 36
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideLeft
            dim: !root.busy
            text: root.busy ? GameLibrary.query + "▏" : I18n.t("Начни печатать", "Just type")
        }
        GameText {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            visible: GameLibrary.query !== ""
            dim: true
            text: GameLibrary.items.length
        }
    }
    GameText {
        anchors.verticalCenter: parent.verticalCenter
        visible: root.always
        role: "value"
        text: Qt.formatTime(clock.date, "HH:mm")
    }
}
