pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// Alt+Tab, MephistoOS style: a pixel "alt+tab.exe" window in the theme colours;
// the pick is framed in the accent with a heart (the desk sprite) on its corner.
Item {
    id: root

    required property var host
    readonly property int cell: Theme.u * 46
    readonly property int perRow: Math.max(1, Math.min(AltTab.items.length, Math.floor(((host.screen ? host.screen.width : 1920) * 0.8) / (cell + Theme.u * 3))))
    implicitWidth: frame.implicitWidth
    implicitHeight: frame.implicitHeight

    PxWindow {
        id: frame
        readonly property bool cozyLook: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine
        anchors.fill: parent
        title: Theme.relic ? "Alt+Tab" : I18n.exe("alt+tab")
        icon: "layers"
        active: true
        compact: true
        cozy: cozyLook
        popupChrome: true
        cornerStep: cozyLook ? Theme.u * 2 : (Config.windows.pixelCorners ? 2 : 0)
        closable: false
        translucent: true
        implicitWidth: grid.width + chrome * 2 + bodyPadding * 2
        implicitHeight: chrome * 2 + titleHeight + bodyPadding * 2 + grid.height + footer.height + Theme.u * 4

        Column {
            spacing: Theme.u * 4
            Grid {
                id: grid
                columns: root.perRow
                spacing: Theme.u * 3
                Repeater {
                    model: AltTab.items
                    Item {
                        id: card
                        required property var modelData
                        required property int index
                        readonly property bool picked: index === AltTab.index
                        width: root.cell
                        height: root.cell + (Config.alttab.titles ? Theme.u * 10 : 0)
                        BorderImage {
                            anchors.fill: parent
                            visible: Theme.mephisto
                            source: visible ? Qt.resolvedUrl("../../assets/mephisto/" + (card.picked ? "btn_active.png" : mouse.containsMouse ? "btn_hover.png" : "btn_idle.png")) : ""
                            border { left: 6; top: 6; right: 6; bottom: 6 }
                            horizontalTileMode: BorderImage.Stretch
                            verticalTileMode: BorderImage.Stretch
                            smooth: false
                        }
                        // Classic 16-bit Hybrid Aseprite 9-slice keycap cards in Alt+Tab
                        Rectangle {
                            visible: frame.cozyLook && Theme.dark && (card.picked || mouse.containsMouse)
                            color: card.picked ? Theme.mix(Theme.face, Theme.accent, 0.16) : Theme.pixelHover
                            anchors {
                                fill: parent
                                margins: 1
                            }
                        }
                        BorderImage {
                            anchors.fill: parent
                            visible: frame.cozyLook && Theme.dark && (card.picked || mouse.containsMouse)
                            source: visible ? Qt.resolvedUrl("../../assets/classic/" + (card.picked ? "keycap_hover.png" : "keycap_idle.png")) : ""
                            horizontalTileMode: BorderImage.Stretch
                            verticalTileMode: BorderImage.Stretch
                            smooth: false
                            asynchronous: true
                            border {
                                left: 5
                                top: 5
                                right: 5
                                bottom: 5
                            }
                            Rectangle {
                                visible: card.picked
                                height: Theme.u
                                color: Theme.accent
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    top: parent.top
                                    leftMargin: 2
                                    rightMargin: 2
                                    topMargin: 1
                                }
                            }
                        }
                        PxBox {
                            anchors.fill: parent
                            visible: !Theme.mephisto && !(frame.cozyLook && Theme.dark)
                            cornerStep: frame.cozyLook && (card.picked || mouse.containsMouse) ? Theme.u : 0
                            sunken: card.picked && !Theme.relic && !frame.cozyLook
                            prominent: Theme.relic && card.picked
                            flat: !card.picked || frame.cozyLook
                            outline: card.picked || mouse.containsMouse
                            color: card.picked ? (Theme.relic ? (Theme.relicDark ? Theme.mix(Theme.faceAlt, Theme.relicCrimson, 0.5) : Theme.mix(Theme.face, Theme.relicCrimson, 0.18)) : Theme.mix(Theme.faceAlt, Theme.accent, 0.24)) : mouse.containsMouse ? (Theme.relic ? Theme.mix(Theme.faceAlt, Theme.relicGold, Theme.relicDark ? 0.14 : 0.10) : Theme.mix(Theme.faceAlt, Theme.accent, 0.12)) : Qt.rgba(0, 0, 0, 0)
                            edgeColor: card.picked ? (Theme.relic ? Theme.relicGold : Theme.accent) : Theme.edge
                        }
                        AppIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: Theme.u * 7
                            appId: card.modelData.app_id || ""
                            size: Theme.u * 26
                            opacity: card.picked ? 1 : 0.8
                        }
                        PxText {
                            visible: Config.alttab.titles
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Theme.u * 3
                            width: parent.width - Theme.u * 4
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: root.host.appName(card.modelData)
                            kind: "tiny"
                            color: card.picked ? Theme.text : Theme.textDim
                        }
                        WsSprite {
                            visible: card.picked && !Theme.mephisto
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Theme.u * 2
                            lit: true
                            pixel: Theme.u
                        }
                        MouseArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                AltTab.select(card.index);
                                AltTab.commit();
                            }
                        }
                    }
                }
            }
            // the pick's full title and where it lives
            Column {
                id: footer
                width: grid.width
                spacing: Theme.u
                PxText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                    text: (Theme.mephisto ? "◆ " : "✦ ") + (AltTab.current ? (Niri.titleOf(AltTab.current) || root.host.appName(AltTab.current)) : "")
                    font.bold: true
                }
                PxText {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.host.place(AltTab.current)
                    kind: "tiny"
                    dim: true
                }
            }
        }
    }
}
