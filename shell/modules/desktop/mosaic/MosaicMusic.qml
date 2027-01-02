pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

// The player in the Mosaic look (desktop/MusicPlayer, `src`): a rounded cover, the track, round
// buttons and one thin line for the time.
Item {
    id: root

    required property var src
    readonly property var p: src.p
    readonly property bool on: !!p && !!Lyrics.title

    component Round: Rectangle {
        id: btn
        property string icon: "play"
        property string tip: ""
        property bool main: false
        signal clicked
        width: Theme.u * (main ? 18 : 15)
        height: width
        radius: width / 2
        color: main ? (area.containsMouse ? Qt.lighter(MosaicGlass.a, 1.1) : MosaicGlass.a) : area.containsMouse ? Qt.alpha(Theme.text, 0.14) : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: tip
        Accessible.onPressAction: clicked()
        MosaicIcon {
            anchors.centerIn: parent
            name: btn.icon
            size: Theme.u * 9
            ink: btn.main ? Theme.selectText : Theme.text
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }

    Row {
        visible: !root.on
        anchors.centerIn: parent
        spacing: Theme.u * 6
        Rectangle {
            width: Theme.u * 24
            height: width
            radius: width / 2
            color: Theme.faceAlt
            MosaicIcon {
                anchors.centerIn: parent
                name: "music"
                size: Theme.u * 11
                ink: MosaicGlass.a
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            PxText {
                text: I18n.t("Ничего не играет", "Nothing is playing")
            }
            PxText {
                kind: "tiny"
                color: Theme.textDim
                text: I18n.t("Включи музыку, и она появится здесь", "Play something and it shows up here")
            }
        }
    }

    Item {
        visible: root.on
        anchors.fill: parent
        ClippingRectangle {
            id: cover
            width: height
            height: parent.height - times.height - Theme.u * 4
            radius: Theme.radius
            color: Theme.faceAlt
            MosaicIcon {
                anchors.centerIn: parent
                visible: art.status !== Image.Ready
                name: "music"
                size: parent.width * 0.4
                ink: MosaicGlass.a
            }
            Image {
                id: art
                anchors.fill: parent
                source: root.on ? Lyrics.artUrl : ""
                sourceSize: Qt.size(256, 256)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                mipmap: true
            }
        }
        Column {
            anchors.left: cover.right
            anchors.leftMargin: Theme.u * 6
            anchors.right: parent.right
            anchors.verticalCenter: cover.verticalCenter
            spacing: Theme.u
            PxText {
                width: parent.width
                text: Lyrics.title
                font.family: Theme.fontTitle
                font.pixelSize: Theme.fontPx(15, Theme.fontTitle)
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            PxText {
                width: parent.width
                text: Lyrics.artist
                color: Theme.textDim
                elide: Text.ElideRight
            }
            Row {
                x: -Theme.u * 2
                topPadding: Theme.u
                spacing: Theme.u * 2
                Round {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "prev"
                    tip: I18n.t("Предыдущий трек", "Previous track")
                    onClicked: root.p.previous()
                }
                Round {
                    main: true
                    icon: root.src.playing ? "pause" : "play"
                    tip: root.src.playing ? I18n.t("Пауза", "Pause") : I18n.t("Играть", "Play")
                    onClicked: root.p.togglePlaying()
                }
                Round {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "next"
                    tip: I18n.t("Следующий трек", "Next track")
                    onClicked: root.p.next()
                }
            }
        }
        Item {
            id: times
            anchors.bottom: parent.bottom
            width: parent.width
            height: now.implicitHeight
            readonly property real length: root.p && root.p.length > 0 ? root.p.length : 0
            PxText {
                id: now
                kind: "tiny"
                color: Theme.textDim
                text: root.src.fmtTime(root.src.pos)
            }
            MosaicLine {
                anchors.left: now.right
                anchors.right: end.left
                anchors.margins: Theme.u * 4
                anchors.verticalCenter: parent.verticalCenter
                fill: MosaicGlass.a
                value: times.length > 0 ? root.src.pos / times.length : 0
            }
            PxText {
                id: end
                anchors.right: parent.right
                kind: "tiny"
                color: Theme.textDim
                text: times.length > 0 ? root.src.fmtTime(times.length) : ""
            }
        }
    }
}
