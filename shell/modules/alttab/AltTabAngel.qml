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
        readonly property bool serpLook: Theme.smooth && !Theme.hell
        readonly property bool cozyLook: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth
        anchors.fill: parent
        title: Theme.relic || serpLook ? "Alt+Tab" : I18n.exe("alt+tab")
        icon: "layers"
        active: true
        compact: true
        cozy: cozyLook
        popupChrome: true
        cornerStep: cozyLook ? Theme.u * 2 : (Config.windows.pixelCorners ? 2 : 0)
        closable: false
        translucent: true
        implicitWidth: gridHolder.width + chrome * 2 + bodyPadding * 2
        implicitHeight: chrome * 2 + titleHeight + bodyPadding * 2 + gridHolder.height + footerBox.height + Theme.u * 4

        Column {
            spacing: Theme.u * 4
            Item {
                id: gridHolder
                readonly property int pad: frame.cozyLook && Theme.dark ? 10 : 0
                width: grid.width + pad * 2
                height: grid.height + pad * 2
                BorderImage {
                    visible: frame.cozyLook && Theme.dark
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                    horizontalTileMode: BorderImage.Stretch
                    verticalTileMode: BorderImage.Stretch
                    smooth: false
                    asynchronous: true
                    border {
                        left: 5
                        right: 5
                        top: 5
                        bottom: 5
                    }
                }
                Grid {
                    id: grid
                    anchors.centerIn: parent
                    columns: root.perRow
                    spacing: Theme.u * 3
                    Repeater {
                        model: AltTab.items.length
                        Item {
                            id: card
                            required property int index
                            readonly property bool picked: index === AltTab.index
                            readonly property string itemAppId: AltTab.items[index] && AltTab.items[index].app_id ? AltTab.items[index].app_id : ""
                            readonly property string itemAppName: AltTab.items[index] ? root.host.appName(AltTab.items[index]) : ""
                            width: root.cell
                            height: root.cell + (Config.alttab.titles ? Theme.u * 10 : 0)
                            BorderImage {
                                anchors.fill: parent
                                visible: Theme.mephisto
                                source: visible ? Qt.resolvedUrl("../../assets/mephisto/" + (card.picked ? "btn_active.png" : mouse.containsMouse ? "btn_hover.png" : "btn_idle.png")) : ""
                                horizontalTileMode: BorderImage.Stretch
                                verticalTileMode: BorderImage.Stretch
                                smooth: false
                                border { left: 6; top: 6; right: 6; bottom: 6 }
                            }
                            // Classic Studio CRT recessed tile highlight + bottom LED bar (zero hearts)
                            Rectangle {
                                visible: frame.cozyLook && Theme.dark && (card.picked || mouse.containsMouse)
                                color: card.picked ? Qt.alpha(Theme.accent, 0.15) : Qt.rgba(1, 1, 1, 0.05)
                                border.width: 1
                                border.color: card.picked ? Qt.alpha(Theme.accent, 0.85) : Qt.rgba(1, 1, 1, 0.12)
                                anchors {
                                    fill: parent
                                    margins: 1
                                }
                                Rectangle {
                                    visible: card.picked
                                    height: 2
                                    color: Theme.accent
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        bottom: parent.bottom
                                    }
                                }
                            }
                            // Serpantinum Liquid Glass selection card
                            Rectangle {
                                visible: frame.serpLook && (card.picked || mouse.containsMouse)
                                radius: 14
                                color: card.picked ? Qt.alpha(Theme.accent, 0.22) : Qt.alpha(Theme.text, 0.08)
                                border.width: 1
                                border.color: card.picked ? Qt.alpha(Theme.accent, 0.72) : Qt.alpha(Theme.text, 0.14)
                                anchors {
                                    fill: parent
                                    margins: 1
                                }
                            }
                            PxBox {
                                anchors.fill: parent
                                visible: !Theme.mephisto && !frame.serpLook && !(frame.cozyLook && Theme.dark)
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
                                appId: card.itemAppId
                                size: Theme.u * 26
                                opacity: card.picked ? 1 : 0.78
                            }
                            PxText {
                                visible: Config.alttab.titles
                                width: parent.width - Theme.u * 4
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: card.itemAppName
                                kind: "tiny"
                                color: card.picked ? Theme.text : Theme.textDim
                                anchors {
                                    horizontalCenter: parent.horizontalCenter
                                    bottom: parent.bottom
                                    bottomMargin: Theme.u * 3
                                }
                            }
                            WsSprite {
                                visible: card.picked && !Theme.mephisto && !frame.cozyLook && !frame.serpLook
                                lit: true
                                pixel: Theme.u
                                anchors {
                                    right: parent.right
                                    top: parent.top
                                    margins: Theme.u * 2
                                }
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
            }
            // the pick's full title and where it lives (recessed CRT status strip in Classic)
            Item {
                id: footerBox
                width: gridHolder.width
                height: footer.implicitHeight + (frame.cozyLook && Theme.dark ? 12 : 0)
                BorderImage {
                    visible: frame.cozyLook && Theme.dark
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                    horizontalTileMode: BorderImage.Stretch
                    verticalTileMode: BorderImage.Stretch
                    smooth: false
                    asynchronous: true
                    border {
                        left: 5
                        right: 5
                        top: 5
                        bottom: 5
                    }
                }
                Column {
                    id: footer
                    width: parent.width - (frame.cozyLook && Theme.dark ? 16 : 0)
                    anchors.centerIn: parent
                    spacing: Theme.u
                    PxText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        text: (Theme.mephisto ? "◆ " : "✦ ") + (AltTab.current ? (Niri.titleOf(AltTab.current) || root.host.appName(AltTab.current)) : "")
                        font.bold: true
                        color: frame.cozyLook ? Theme.text : Theme.text
                    }
                    PxText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.host.place(AltTab.current)
                        kind: "tiny"
                        dim: !frame.cozyLook
                        color: frame.cozyLook ? Theme.accent2 : Theme.textDim
                    }
                }
            }
        }
    }
}
