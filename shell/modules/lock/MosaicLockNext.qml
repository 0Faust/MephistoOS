pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The Mosaic lock's lower right corner: the nearest reminder and what is playing. Under the same
// switches as the notifications here (Settings → Lock): off with them, the reminder's words only
// where their text is allowed, and nothing of either on air.
Column {
    id: root

    required property date now
    required property real s               // the lock's step
    required property color accent
    property int cardWidth: Math.round(380 * s)
    readonly property var event: {
        CalendarEvents.revision;
        now.getMinutes();
        return CalendarEvents.upcoming()[0] || null;
    }
    spacing: Math.round(10 * s)

    component Card: Rectangle {
        width: root.cardWidth
        height: Math.round(72 * root.s)
        radius: 10
        color: Qt.rgba(0.07, 0.075, 0.09, 0.58)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.14)
    }
    component Words: Column {
        id: words
        property string head: ""
        property string sub: ""
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width
            text: words.head
            textFormat: Text.PlainText
            color: "#ffffff"
            elide: Text.ElideRight
            font.family: "Noto Sans"
            font.weight: Font.DemiBold
            font.pixelSize: Math.round(17 * root.s)
        }
        Text {
            width: parent.width
            visible: text !== ""
            text: words.sub
            textFormat: Text.PlainText
            color: Qt.rgba(1, 1, 1, 0.74)
            elide: Text.ElideRight
            font.family: "Noto Sans"
            font.pixelSize: Math.round(15 * root.s)
        }
    }

    Card {
        visible: !!root.event
        Rectangle {
            id: bar
            x: Math.round(18 * root.s)
            width: 3
            height: parent.height - Math.round(32 * root.s)
            radius: 1.5
            color: root.accent
            anchors.verticalCenter: parent.verticalCenter
        }
        Words {
            x: bar.x + Math.round(18 * root.s)
            width: parent.width - x - bar.x
            head: !root.event ? "" : Config.lock.notifsText ? root.event.text : I18n.t("Напоминание", "Reminder")
            sub: root.event ? CalendarEvents.dayText(root.event.at, root.now) : ""
        }
    }
    Card {
        visible: Lyrics.title !== ""
        MosaicIcon {
            id: note
            x: Math.round(16 * root.s)
            name: "music"
            ink: root.accent
            size: 24 * root.s
            anchors.verticalCenter: parent.verticalCenter
        }
        Words {
            x: note.x + note.width + Math.round(14 * root.s)
            width: play.x - x - Math.round(10 * root.s)
            head: Lyrics.title
            sub: Lyrics.artist
        }
        Rectangle {
            id: play
            anchors.right: parent.right
            anchors.rightMargin: Math.round(14 * root.s)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(42 * root.s)
            height: width
            radius: 8
            color: Qt.rgba(1, 1, 1, tap.containsMouse ? 0.2 : 0.1)
            MosaicIcon {
                anchors.centerIn: parent
                name: Lyrics.playing ? "pause" : "play"
                ink: "#ffffff"
                size: 20 * root.s
            }
            MouseArea {
                id: tap
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (Lyrics.player)
                    Lyrics.player.togglePlaying()
            }
        }
    }
}
