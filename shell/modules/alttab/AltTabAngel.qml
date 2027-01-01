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
        readonly property bool plated: Theme.plates !== ""
        anchors.fill: parent
        title: Theme.relic || serpLook ? "Alt+Tab" : I18n.exe("alt+tab")
        icon: "layers"
        active: true
        compact: true
        popupChrome: true
        cornerStep: Config.windows.pixelCorners ? 2 : 0
        closable: false
        translucent: true
        implicitWidth: gridHolder.width + chrome * 2 + bodyPadding * 2
        implicitHeight: chrome * 2 + titleHeight + bodyPadding * 2 + gridHolder.height + footerBox.height + Theme.u * 4

        Column {
            spacing: Theme.u * 4
            Item {
                id: gridHolder
                readonly property int pad: frame.plated ? 10 : 0
                width: grid.width + pad * 2
                height: grid.height + pad * 2
                SkinPlate {
                    visible: frame.plated
                    anchors.fill: parent
                    plate: "fieldRim"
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
                            // the theme's key: lit for the pick
                            SkinPlate {
                                visible: Theme.plates !== "" && (card.picked || mouse.containsMouse)
                                anchors.fill: parent
                                plate: card.picked ? "keyOn" : "keyHover"
                            }
                            // Serpantinum Liquid Glass selection card
                            GlassPlate {
                                lit: card.picked
                                visible: frame.serpLook && (card.picked || mouse.containsMouse)
                                radius: 14
                                fill: card.picked ? Qt.alpha(Theme.accent, Theme.mosaic ? 0.22 : 0.34) : Qt.alpha(Theme.text, 0.08)
                                rim: card.picked ? Qt.alpha(Theme.accent, 0.72) : Qt.alpha(Theme.text, 0.14)
                                anchors {
                                    fill: parent
                                    margins: 1
                                }
                            }
                            PxBox {
                                anchors.fill: parent
                                visible: Theme.plates === "" && !frame.serpLook
                                cornerStep: frame.plated && (card.picked || mouse.containsMouse) ? Theme.u : 0
                                sunken: card.picked && !Theme.relic && !frame.plated
                                prominent: Theme.relic && card.picked
                                flat: !card.picked || frame.plated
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
                                color: card.picked ? (frame.plated ? "#fff6e0" : Theme.text) : Theme.textDim
                                anchors {
                                    horizontalCenter: parent.horizontalCenter
                                    bottom: parent.bottom
                                    bottomMargin: Theme.u * 3
                                }
                            }
                            WsSprite {
                                visible: card.picked && Theme.plates === "" && !frame.serpLook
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
                height: footer.implicitHeight + (frame.plated ? 12 : 0)
                SkinPlate {
                    visible: frame.plated
                    anchors.fill: parent
                    plate: "fieldRim"
                }
                Column {
                    id: footer
                    width: parent.width - (frame.plated ? 16 : 0)
                    anchors.centerIn: parent
                    spacing: Theme.u
                    PxText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        text: (AltTab.current ? (Niri.titleOf(AltTab.current) || root.host.appName(AltTab.current)) : "")
                        font.bold: true
                        color: Theme.text
                    }
                    PxText {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: root.host.place(AltTab.current)
                        kind: "tiny"
                        dim: !frame.plated
                        color: frame.plated ? Theme.accent2 : Theme.textDim
                    }
                }
            }
        }
    }
}
