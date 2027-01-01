pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.modules.serp

// serp-skin: Liquid Glass Scratchpad panel (opened from SerpBar's layers icon)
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
                    name: "layers"
                    size: Serp.px(16)
                    color: Serp.accent
                }
                SText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.t("Карман окон", "Scratchpad")
                    size: Serp.px(14)
                    bold: true
                }
            }
            SButton {
                onClicked: Serp.closePanel()
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                SIcon {
                    name: "x"
                    size: Serp.px(13)
                    color: Serp.subtext0
                }
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Serp.line
        }

        // Actions
        Column {
            width: parent.width
            spacing: Serp.px(8)

            Repeater {
                model: 5
                Item {
                    id: rowItem
                    required property int index
                    readonly property string iconName: index === 0 ? "layers" : index === 1 ? "app-window" : index === 2 ? "chevron-right" : index === 3 ? "chevron-left" : "terminal"
                    readonly property string titleText: index === 0 ? I18n.t("Показать / скрыть карман", "Toggle scratchpad")
                        : index === 1 ? I18n.t("Спрятать текущее окно", "Stash focused window")
                        : index === 2 ? I18n.t("Следующее окно", "Next window")
                        : index === 3 ? I18n.t("Предыдущее окно", "Previous window")
                        : I18n.t("Терминальный карман", "Terminal scratchpad")
                    readonly property string keyHint: index === 0 ? "Super+~" : index === 1 ? "Super+Shift+~" : index === 2 ? "Super+Ctrl+~" : index === 3 ? "" : "Super+Alt+~"
                    width: parent.width
                    height: Serp.px(42)

                    Rectangle {
                        radius: Serp.radiusSmall
                        color: rowMa.pressed ? Serp.selected : rowMa.containsMouse ? Serp.hover : Qt.alpha(Serp.surface0, Serp.glassOn ? 0.55 : 0.85)
                        border.width: 1
                        border.color: rowMa.containsMouse ? Qt.alpha(Serp.accent, 0.55) : Qt.alpha(Serp.text, 0.08)
                        anchors.fill: parent
                        Behavior on color {
                            ColorAnimation {
                                duration: Serp.quick
                            }
                        }
                        Behavior on border.color {
                            ColorAnimation {
                                duration: Serp.quick
                            }
                        }
                    }

                    Row {
                        spacing: Serp.px(10)
                        anchors {
                            left: parent.left
                            leftMargin: Serp.px(12)
                            right: keyBadge.visible ? keyBadge.left : parent.right
                            rightMargin: Serp.px(8)
                            verticalCenter: parent.verticalCenter
                        }
                        SIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: rowItem.iconName
                            size: Serp.px(15)
                            color: rowMa.containsMouse ? Serp.accent : Serp.text
                        }
                        SText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: rowItem.titleText
                            size: Serp.px(12)
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        id: keyBadge
                        visible: rowItem.keyHint !== ""
                        width: keyTxt.implicitWidth + Serp.px(12)
                        height: Serp.px(22)
                        radius: Serp.px(6)
                        color: Qt.alpha(Serp.base, 0.55)
                        border.width: 1
                        border.color: Qt.alpha(Serp.text, 0.14)
                        anchors {
                            right: parent.right
                            rightMargin: Serp.px(10)
                            verticalCenter: parent.verticalCenter
                        }
                        SText {
                            id: keyTxt
                            anchors.centerIn: parent
                            text: rowItem.keyHint
                            size: Serp.px(10)
                            color: Serp.subtext0
                        }
                    }

                    MouseArea {
                        id: rowMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Serp.closePanel();
                            if (rowItem.index === 0)
                                Niri.toggleScratchpad("main");
                            else if (rowItem.index === 1)
                                Niri.toggleWindowScratchpad("main");
                            else if (rowItem.index === 2)
                                Niri.cycleScratchpad(false, "main");
                            else if (rowItem.index === 3)
                                Niri.cycleScratchpad(true, "main");
                            else
                                Niri.toggleScratchpad("terminal");
                        }
                    }
                }
            }
        }
    }
}
