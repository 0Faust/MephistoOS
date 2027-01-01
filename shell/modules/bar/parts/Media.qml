import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// ♪ title — artist + transport.
Row {
    id: root

    property int maxWidth: Theme.u * 160
    property bool showTitle: true
    // the hell bar (BarItem): its buttons and words in the circle's colours
    property bool barInk: false
    // full song name in the bar's tooltip; the bar itself keeps a short, elided title
    readonly property string trackText: player ? Lyrics.title + (Lyrics.artist ? " — " + Lyrics.artist : "") : ""
    readonly property string barTip: trackText
    readonly property var player: Lyrics.player
    // Classic dark: the same framed key as the rest of the bar's controls
    readonly property bool boxed: Theme.barKeyFrame && !root.barInk
    readonly property bool smooth: Theme.mosaic && !root.barInk
    // Mosaic: one button and the song; previous and next come up over the song under the pointer
    readonly property bool tight: smooth && root.showTitle && root.maxWidth > 0

    visible: !!player && Lyrics.title !== "" && Config.bar.showMedia
    spacing: smooth ? 0 : Theme.u * 2

    PxButton {
        visible: !root.tight
        compact: true
        flat: !root.boxed
        width: root.boxed ? root.height : implicitWidth
        height: root.boxed || root.smooth ? root.height : implicitHeight
        hpad: root.smooth ? Theme.u * 3 : -1
        barInk: root.barInk
        icon: "prev"
        iconPixel: Theme.u
        onClicked: root.player.previous()
    }
    PxButton {
        compact: true
        flat: !root.boxed
        width: root.boxed ? root.height : implicitWidth
        height: root.boxed || root.smooth ? root.height : implicitHeight
        hpad: root.smooth ? Theme.u * 3 : -1
        barInk: root.barInk
        icon: root.player && root.player.isPlaying ? "pause" : "play"
        iconPixel: Theme.u
        onClicked: root.player.togglePlaying()
    }
    PxButton {
        visible: !root.tight
        compact: true
        flat: !root.boxed
        width: root.boxed ? root.height : implicitWidth
        height: root.boxed || root.smooth ? root.height : implicitHeight
        hpad: root.smooth ? Theme.u * 3 : -1
        barInk: root.barInk
        icon: "next"
        iconPixel: Theme.u
        onClicked: root.player.next()
    }
    Item {
        visible: root.showTitle && root.maxWidth > 0
        width: root.tight ? Math.max(Theme.u * 34, Math.min(label.implicitWidth + Theme.u * 4, root.maxWidth)) : Math.min(label.implicitWidth + note.width + Theme.u * 4, root.maxWidth)
        height: parent.height
        PxIcon {
            id: note
            visible: !root.tight
            name: "music"
            pixel: Theme.u
            ink: root.barInk ? Theme.hellBarIcon : Theme.dark ? Theme.text : Theme.edge
            palette: root.barInk ? ({
                    "o": "none",
                    "w": "none"
                }) : ({})
            anchors.verticalCenter: parent.verticalCenter
        }
        PxText {
            id: label
            anchors.left: root.tight ? parent.left : note.right
            anchors.leftMargin: root.tight ? 0 : Theme.u * 3
            anchors.right: parent.right
            anchors.rightMargin: skipPlate.visible ? skipPlate.width + Theme.u * 2 : 0
            anchors.verticalCenter: parent.verticalCenter
            text: root.trackText
            elide: Text.ElideRight
            color: root.barInk ? Theme.hellText : Theme.text
        }
        // left: lyrics on/off, right: the song's menu, middle: pause / play
        MouseArea {
            id: titleArea
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: m => {
                if (m.button === Qt.MiddleButton)
                    root.player.togglePlaying();
                else if (m.button === Qt.RightButton) {
                    songMenu.active = true;
                    const p = titleArea.mapToItem(null, m.x, m.y);
                    if (songMenu.item)
                        songMenu.item.popup(Lyrics.playerMenu(), "", p.x, p.y);
                } else
                    Lyrics.visibleToggle = !Lyrics.visibleToggle;
            }
        }
        HoverHandler {
            id: over
            enabled: root.tight
        }
        Rectangle {
            id: skipPlate
            visible: root.tight && over.hovered
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: skip.implicitWidth + Theme.u * 2
            height: root.height - Theme.u * 2
            radius: 6
            color: "transparent"
            Row {
                id: skip
                anchors.centerIn: parent
                PxButton {
                    compact: true
                    flat: true
                    hpad: Theme.u * 3
                    icon: "prev"
                    iconPixel: Theme.u
                    onClicked: root.player.previous()
                }
                PxButton {
                    compact: true
                    flat: true
                    hpad: Theme.u * 3
                    icon: "next"
                    iconPixel: Theme.u
                    onClicked: root.player.next()
                }
            }
        }
    }
    LazyLoader {
        id: songMenu
        PxMenu {
            parentWindow: root.QsWindow.window
            kind: "panel"
        }
    }
}
