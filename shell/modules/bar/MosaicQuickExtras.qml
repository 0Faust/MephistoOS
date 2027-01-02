pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

// Mosaic's quick settings under the sliders: what is playing, then one row with «More» (the rest
// of the panel, QuickPanel.more) and the actions the other themes keep in the panel's header.
Column {
    id: root

    required property var panel
    readonly property int button: panel.btnH
    spacing: Theme.u * 3

    Rectangle {
        id: song
        visible: Lyrics.title !== ""
        width: parent.width
        height: Theme.u * 28
        radius: Theme.radius
        color: Theme.card
        ClippingRectangle {
            id: cover
            visible: Lyrics.artUrl !== ""
            x: Theme.u * 3
            width: visible ? parent.height - Theme.u * 6 : 0
            height: width
            radius: Theme.tileRadius
            color: Theme.softCard
            anchors.verticalCenter: parent.verticalCenter
            Image {
                anchors.fill: parent
                source: Lyrics.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(Math.ceil(cover.width * 2), Math.ceil(cover.width * 2))
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            x: cover.x + cover.width + (cover.visible ? Theme.u * 5 : Theme.u * 2)
            width: keys.x - x - Theme.u * 3
            PxText {
                width: parent.width
                text: Lyrics.title
                font.bold: true
                elide: Text.ElideRight
            }
            PxText {
                width: parent.width
                visible: text !== ""
                text: Lyrics.artist
                dim: true
                elide: Text.ElideRight
            }
        }
        Row {
            id: keys
            anchors.right: parent.right
            anchors.rightMargin: Theme.u * 3
            anchors.verticalCenter: parent.verticalCenter
            Repeater {
                model: [["prev", I18n.t("Предыдущая", "Previous")], [Lyrics.playing ? "pause" : "play", I18n.t("Играть или пауза", "Play or pause")], ["next", I18n.t("Следующая", "Next")]]
                PxButton {
                    required property var modelData
                    required property int index
                    width: root.button
                    height: width
                    hpad: 0
                    flat: true
                    icon: modelData[0]
                    Accessible.name: modelData[1]
                    onClicked: {
                        const p = Lyrics.player;
                        if (p)
                            index === 0 ? p.previous() : index === 1 ? p.togglePlaying() : p.next();
                    }
                }
            }
        }
    }

    Item {
        width: parent.width
        height: root.button
        PxButton {
            id: more
            height: root.button
            compact: true
            icon: root.panel.more ? "arrowUp" : "arrowDown"
            iconPixel: root.panel.smallIcon
            text: root.panel.more ? I18n.t("Свернуть", "Less") : I18n.t("Ещё", "More")
            onClicked: root.panel.more = !root.panel.more
        }
        // the charge and today's hours at the screen
        PxText {
            anchors.left: more.right
            anchors.leftMargin: Theme.u * 5
            anchors.right: actions.left
            anchors.rightMargin: Theme.u * 3
            anchors.verticalCenter: parent.verticalCenter
            dim: true
            elide: Text.ElideRight
            color: Power.hasBattery && Power.percent <= 20 && !Power.plugged ? Theme.danger : Theme.textDim
            text: [Power.hasBattery ? Power.percent + "%" : "", Wellbeing.todaySeconds ? Wellbeing.fmt(Wellbeing.todaySeconds) : ""].filter(t => t).join(" · ")
        }
        Row {
            id: actions
            anchors.right: parent.right
            spacing: root.panel.gap
            Repeater {
                model: [["camera", I18n.t("Снимок экрана", "Screenshot"), () => Capture.screenshot()], ["drop", I18n.t("Пипетка", "Pick a colour"), () => ColorPicker.pick()], ["lock", I18n.t("Заблокировать", "Lock"), () => Shell.lock()], ["gear", I18n.t("Настройки", "Settings"), () => Shell.openSettings("windows")]]
                PxButton {
                    required property var modelData
                    width: root.button
                    height: width
                    compact: true
                    hpad: 0
                    icon: modelData[0]
                    iconPixel: Theme.u
                    Accessible.name: modelData[1]
                    onClicked: {
                        PopupManager.close(root.panel);
                        modelData[2]();
                    }
                }
            }
        }
    }
}
