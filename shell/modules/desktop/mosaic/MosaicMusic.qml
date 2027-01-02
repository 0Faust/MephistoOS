pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.desktop

// The music as stained glass (widgets/MusicWidget, `src`):
//   S  the sound as a band, the buttons
//   M  the cover, the song and how far it is, the buttons, the band
//   L  the same with a band as wide as the widget
// In silence the last song (services/LastSong), dimmed, with «Играть», which opens its player.
PaneSheet {
    id: root

    readonly property string size: src.size
    readonly property bool small: size === "s"
    readonly property bool large: size === "l"
    readonly property var p: Lyrics.player
    readonly property bool on: !!p && !!Lyrics.title
    readonly property bool last: !on && LastSong.known
    readonly property string title: on ? Lyrics.title : last ? LastSong.title : I18n.t("Ничего не играет", "Nothing is playing")
    readonly property string artist: on ? Lyrics.artist : last ? LastSong.artist : I18n.t("Включи музыку, и она появится здесь", "Play something and it shows up here")
    readonly property string art: on ? Lyrics.artUrl : last ? LastSong.cover : ""
    readonly property real length: on && p.length > 0 ? p.length : 0
    property real pos: 0
    readonly property bool live: src.visible && src.face && !Shell.desktopCovered(src.screenName)
    cols: small ? 2 : 4
    rows: small ? 1 : large ? 3 : 2

    readonly property real coverH: large ? 0.66 : 1
    readonly property real coverW: large ? 0.495 : 0.495
    readonly property real low: large ? 0.44 : 0.64

    function fmt(sec) {
        const s = Math.max(0, Math.floor(Number(sec) || 0));
        return Math.floor(s / 60) + ":" + ("0" + s % 60).slice(-2);
    }
    Timer {
        interval: 1000
        running: root.live && !root.small && root.on
        // on pause one look is enough
        repeat: Lyrics.playing
        triggeredOnStart: true
        onTriggered: {
            root.p.positionChanged();
            root.pos = root.p.position;
        }
    }

    Pane {
        id: cover
        visible: !root.small
        tone: "tc"
        at: Qt.rect(0, 0, root.coverW, root.coverH)
        MosaicIcon {
            anchors.centerIn: parent
            visible: picture.status !== Image.Ready
            name: "music"
            size: Theme.u * 26
            ink: cover.soft
        }
        Image {
            id: picture
            anchors.fill: parent
            source: root.small ? "" : root.art
            sourceSize: Qt.size(512, 512)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            mipmap: true
            opacity: root.on ? 1 : 0.5
        }
    }

    Pane {
        id: song
        visible: !root.small
        tone: root.on ? "a" : "ta"
        at: Qt.rect(root.coverW, 0, 1 - root.coverW, root.low)
        Column {
            x: song.pad
            y: song.pad - Theme.u
            width: parent.width - song.pad * 2
            spacing: Theme.u
            PaneText {
                on: song
                width: parent.width
                px: 18
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: root.title
            }
            PaneText {
                on: song
                width: parent.width
                wrapMode: Text.Wrap
                maximumLineCount: root.on || root.last ? 1 : 2
                elide: Text.ElideRight
                text: root.artist
            }
        }
        PaneText {
            on: song
            soft: true
            kind: "tiny"
            x: song.pad
            anchors.bottom: parent.bottom
            anchors.bottomMargin: song.pad
            text: root.on ? root.fmt(root.pos) : root.last ? I18n.t("Играло последним", "Played last") : ""
        }
        PaneText {
            on: song
            soft: true
            kind: "tiny"
            anchors.right: parent.right
            anchors.rightMargin: song.pad
            anchors.bottom: parent.bottom
            anchors.bottomMargin: song.pad
            text: root.length > 0 ? root.fmt(root.length) : ""
        }
        Rectangle {
            visible: root.length > 0
            anchors.bottom: parent.bottom
            width: parent.width * Math.max(0, Math.min(1, root.pos / Math.max(1, root.length)))
            height: Theme.u * 2
            color: song.ink
        }
    }

    component Round: Rectangle {
        id: btn
        property string icon: "play"
        property string tip: ""
        property bool main: false
        signal clicked
        width: Theme.u * (main ? 21 : 17)
        height: width
        radius: width / 2
        color: Qt.alpha(keys.ink, (main ? 0.16 : 0) + (area.pressed ? 0.24 : area.containsMouse ? 0.14 : 0))
        opacity: enabled ? 1 : 0.4
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Accessible.onPressAction: clicked()
        MosaicIcon {
            anchors.centerIn: parent
            name: btn.icon
            size: Theme.u * (btn.main ? 11 : 9)
            ink: keys.ink
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
    Pane {
        id: keys
        tone: "tb"
        at: root.small ? Qt.rect(0, 0, 0.58, 1) : Qt.rect(root.coverW, root.low, root.large ? 1 - root.coverW : 0.32, root.coverH - root.low)
        Row {
            anchors.centerIn: parent
            spacing: Theme.u
            Round {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.on
                enabled: root.on && root.p.canGoPrevious
                icon: "prev"
                tip: I18n.t("Предыдущий трек", "Previous track")
                onClicked: root.p.previous()
            }
            Round {
                main: true
                enabled: root.on || LastSong.canPlay && !LastSong.waiting
                icon: root.on && Lyrics.playing ? "pause" : "play"
                tip: root.on && Lyrics.playing ? I18n.t("Пауза", "Pause") : I18n.t("Играть", "Play")
                onClicked: root.on ? root.p.togglePlaying() : LastSong.play()
            }
            Round {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.on
                enabled: root.on && root.p.canGoNext
                icon: "next"
                tip: I18n.t("Следующий трек", "Next track")
                onClicked: root.p.next()
            }
        }
    }

    Pane {
        id: band
        tone: "c"
        at: root.small ? Qt.rect(0.58, 0, 0.42, 1) : root.large ? Qt.rect(0, root.coverH, 1, 1 - root.coverH) : Qt.rect(root.coverW + 0.32, root.low, 1 - root.coverW - 0.32, 1 - root.low)
        MusicSpectrum {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: band.pad
            width: fitWidth
            height: parent.height - band.pad * 2
            screenName: root.src.screenName
            widget: root.src.widget
            face: root.src.face
            fitWidth: parent.width - band.pad * 2
            every: root.large ? 1 : Math.max(1, Math.round(bars * Theme.u * 4 / Math.max(1, fitWidth)))
            ink: band.ink
        }
    }
}
