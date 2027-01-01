pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.modules.serp

// serp-skin: Liquid Glass Peripherals battery panel (replaces pixelated BarPopup in SerpBar)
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
                    name: "battery"
                    size: Serp.px(16)
                    color: Serp.accent
                }
                SText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.t("Заряд устройств", "Device charge")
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
                    onClicked: Peripherals.refresh()
                    SIcon {
                        name: "refresh-cw"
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

        SText {
            visible: Peripherals.shown.length === 0
            text: I18n.t("Беспроводные устройства не найдены", "No wireless peripherals found")
            size: Serp.px(12)
            color: Serp.subtext0
        }

        Column {
            width: parent.width
            spacing: Serp.px(10)
            Repeater {
                model: Peripherals.shown.length
                Rectangle {
                    id: devCard
                    required property int index
                    readonly property string devKind: Peripherals.shown[index] ? String(Peripherals.shown[index].kind || "") : ""
                    readonly property string devName: Peripherals.shown[index] ? String(Peripherals.shown[index].name || "") : ""
                    readonly property int devPct: Peripherals.shown[index] ? Number(Peripherals.shown[index].percent || 0) : 0
                    readonly property string devLevel: Peripherals.shown[index] ? String(Peripherals.shown[index].level || "ok") : "ok"
                    readonly property bool devCharging: Peripherals.shown[index] ? !!Peripherals.shown[index].charging : false
                    readonly property bool devAsleep: Peripherals.shown[index] ? !!Peripherals.shown[index].asleep : false
                    width: parent.width
                    height: Serp.px(54)
                    radius: Serp.radiusSmall
                    color: Qt.alpha(Serp.surface0, Serp.glassOn ? 0.55 : 0.85)
                    border.width: 1
                    border.color: Qt.alpha(Serp.text, 0.08)

                    Row {
                        spacing: Serp.px(12)
                        anchors {
                            fill: parent
                            leftMargin: Serp.px(12)
                            rightMargin: Serp.px(12)
                        }
                        Rectangle {
                            width: Serp.px(36)
                            height: width
                            radius: width / 2
                            color: Qt.alpha(Serp.text, 0.08)
                            anchors.verticalCenter: parent.verticalCenter
                            SerpDeviceGlyph {
                                anchors.centerIn: parent
                                kind: devCard.devKind
                                size: Serp.px(18)
                                color: Serp.text
                            }
                        }
                        Column {
                            width: parent.width - Serp.px(48)
                            spacing: Serp.px(5)
                            anchors.verticalCenter: parent.verticalCenter
                            Item {
                                width: parent.width
                                height: nameTxt.implicitHeight
                                SText {
                                    id: nameTxt
                                    width: parent.width - pctTxt.implicitWidth - Serp.px(8)
                                    text: devCard.devName
                                    size: Serp.px(12)
                                    bold: true
                                    elide: Text.ElideRight
                                }
                                SText {
                                    id: pctTxt
                                    anchors.right: parent.right
                                    text: devCard.devPct + "%"
                                    size: Serp.px(12)
                                    bold: true
                                    color: devCard.devLevel === "veryLow" && !devCard.devCharging ? Serp.red : Serp.accent
                                }
                            }
                            SerpCharge {
                                percent: devCard.devPct
                                level: devCard.devLevel
                                charging: devCard.devCharging
                                asleep: devCard.devAsleep
                            }
                        }
                    }
                }
            }
        }
    }
}
