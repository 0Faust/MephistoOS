pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.modules.serp

// serp-skin: Native Liquid Glass AI Hub panel (opened from SerpBar's sparkles icon)
Item {
    id: root

    property string screenName: ""
    property real progress: 1

    Rectangle {
        anchors.fill: parent
        radius: Math.min(Serp.radius * 1.4, 24)
        color: Serp.panelGround
        border.width: Serp.glassOn ? 1 : 0
        border.color: Qt.tint(Serp.base, Qt.alpha(Serp.text, 0.12))
    }
    MouseArea {
        anchors.fill: parent
    }

    Column {
        spacing: Serp.px(12)
        anchors {
            fill: parent
            margins: Serp.px(16)
        }

        // Header
        Item {
            width: parent.width
            height: Serp.px(26)
            Row {
                spacing: Serp.px(8)
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                }
                SIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "sparkles"
                    size: Serp.px(16)
                    color: Serp.accent
                }
                SText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.t("Центр ИИ", "AI Hub")
                    size: Serp.px(14)
                    bold: true
                }
            }
            Row {
                spacing: Serp.px(4)
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                SButton {
                    onClicked: {
                        Serp.closePanel();
                        AiHub.toggle();
                    }
                    SIcon {
                        name: "maximize-2"
                        size: Serp.px(13)
                        color: Serp.subtext0
                    }
                }
                SButton {
                    onClicked: Serp.closePanel()
                    SIcon {
                        name: "x"
                        size: Serp.px(13)
                        color: Serp.subtext0
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Serp.line
        }

        // Quick launch AI terminals
        SText {
            text: I18n.t("Быстрый запуск", "Quick launch")
            size: Serp.px(11)
            color: Serp.subtext0
        }

        Row {
            width: parent.width
            spacing: Serp.px(8)
            Repeater {
                model: 2
                Item {
                    id: launchBtn
                    required property int index
                    readonly property string titleText: index === 0 ? "Codex" : "OpenCode"
                    readonly property string cmdId: index === 0 ? "codex" : "opencode"
                    width: Math.floor((parent.width - Serp.px(8)) / 2)
                    height: Serp.px(44)
                    Rectangle {
                        radius: Serp.radiusSmall
                        color: lMa.pressed ? Serp.selected : lMa.containsMouse ? Serp.hover : Qt.alpha(Serp.surface0, Serp.glassOn ? 0.55 : 0.85)
                        border.width: 1
                        border.color: lMa.containsMouse ? Qt.alpha(Serp.accent, 0.55) : Qt.alpha(Serp.text, 0.08)
                        anchors.fill: parent
                    }
                    Row {
                        spacing: Serp.px(8)
                        anchors.centerIn: parent
                        SIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "terminal"
                            size: Serp.px(15)
                            color: lMa.containsMouse ? Serp.accent : Serp.text
                        }
                        SText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: launchBtn.titleText
                            size: Serp.px(12)
                            bold: true
                        }
                    }
                    MouseArea {
                        id: lMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Serp.closePanel();
                            AiHub.launchCli(launchBtn.cmdId);
                        }
                    }
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Serp.line
        }

        // Open full AI Hub window button
        Item {
            width: parent.width
            height: Serp.px(42)
            Rectangle {
                radius: Serp.radiusSmall
                color: fullMa.pressed ? Serp.selected : fullMa.containsMouse ? Qt.alpha(Serp.accent, 0.22) : Qt.alpha(Serp.accent, 0.14)
                border.width: 1
                border.color: Qt.alpha(Serp.accent, 0.50)
                anchors.fill: parent
            }
            Row {
                spacing: Serp.px(8)
                anchors.centerIn: parent
                SIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "sparkles"
                    size: Serp.px(14)
                    color: Serp.accent
                }
                SText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.t("Открыть полный Центр ИИ  ·  Mod+Ctrl+A", "Open full AI Hub  ·  Mod+Ctrl+A")
                    size: Serp.px(11.5)
                    bold: true
                }
            }
            MouseArea {
                id: fullMa
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Serp.closePanel();
                    AiHub.toggle();
                }
            }
        }
    }
}
