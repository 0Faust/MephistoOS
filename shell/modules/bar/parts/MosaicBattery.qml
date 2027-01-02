pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.desktop.mosaic

// The battery's panel in the Mosaic look (parts/BatteryButton): a large battery with the charge,
// its figures, the power profile as one switch of three, and the rest as rows with a switch.
Column {
    id: root

    property bool low: false
    signal settingsAsked

    readonly property color charge: low ? Theme.danger : Power.plugged ? Theme.ok : Theme.accent
    spacing: Theme.u * 5

    Row {
        x: Theme.u * 2
        spacing: Theme.u * 8
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.u * 42
            height: Theme.u * 21
            Rectangle {
                id: shellBox
                width: parent.width - Theme.u * 3
                height: parent.height
                radius: Theme.u * 5
                color: "transparent"
                border.width: 2
                border.color: Qt.alpha(Theme.text, 0.55)
                Rectangle {
                    x: Theme.u * 2
                    y: x
                    width: Math.max(Theme.u * 2, (parent.width - x * 2) * Power.percent / 100)
                    height: parent.height - y * 2
                    radius: Theme.u * 3
                    color: root.charge
                }
                MosaicIcon {
                    visible: Power.charging || Power.full || Power.holding
                    anchors.centerIn: parent
                    name: Power.charging ? "bolt" : "plug-zap"
                    size: Theme.u * 11
                    stroke: 2.2
                    ink: Power.percent > 45 ? Theme.panel : Theme.text
                }
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.u * 2
                height: Theme.u * 8
                radius: Theme.u
                color: Qt.alpha(Theme.text, 0.55)
            }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            PxText {
                text: Power.percent + "%"
                font.family: Theme.fontTitle
                font.pixelSize: Theme.fontPx(28, Theme.fontTitle)
                font.weight: Font.Light
                color: root.low ? Theme.danger : Theme.text
            }
            PxText {
                width: root.width - Theme.u * 54
                wrapMode: Text.Wrap
                color: Theme.textDim
                // "заряжается · до полной 1 ч 20 мин": the time on a line of its own, never torn
                text: (Power.statusText.charAt(0).toUpperCase() + Power.statusText.slice(1)).replace(" · ", "\n").replace(/(\d) /g, "$1\u00a0").replace(/ (\d)/g, "\u00a0$1")
            }
        }
    }

    Row {
        id: facts
        readonly property var list: [
            [I18n.t("ёмкость", "capacity"), Power.health > 0 ? Power.health + "%" : ""],
            [I18n.t("циклы", "cycles"), Power.cycles > 0 ? String(Power.cycles) : ""],
            [I18n.t("мощность", "power"), Power.watts > 0.5 ? Power.watts.toFixed(1) + I18n.t(" Вт", " W") : ""]
        ].filter(f => f[1] !== "")
        visible: list.length > 0
        spacing: Theme.u * 3
        Repeater {
            model: facts.list.length
            MosaicCard {
                id: fact
                required property int index
                readonly property var f: facts.list[index] || ["", ""]
                width: (root.width - facts.spacing * (facts.list.length - 1)) / Math.max(1, facts.list.length)
                height: factCol.implicitHeight + Theme.u * 6
                Column {
                    id: factCol
                    anchors.centerIn: parent
                    PxText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        kind: "tiny"
                        color: Theme.textDim
                        text: fact.f[0]
                    }
                    PxText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: fact.f[1]
                    }
                }
            }
        }
    }

    Column {
        visible: Power.profilesAvailable
        width: parent.width
        spacing: Theme.u * 3
        PxText {
            kind: "tiny"
            color: Theme.textDim
            text: I18n.t("Режим питания", "Power mode")
        }
        MosaicCard {
            width: parent.width
            height: Theme.u * 26
            Row {
                anchors.fill: parent
                anchors.margins: Theme.u * 1.5
                Repeater {
                    model: 3
                    Rectangle {
                        id: seg
                        required property int index
                        readonly property string value: ["power-saver", "balanced", "performance"][index]
                        readonly property bool on: Power.profile === value
                        width: parent.width / 3
                        height: parent.height
                        radius: Theme.radius - 2
                        color: on ? Theme.accent : segHit.containsMouse ? Qt.alpha(Theme.text, 0.1) : "transparent"
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: label.text
                        Accessible.checked: on
                        Accessible.onPressAction: Power.setProfile(value)
                        Column {
                            anchors.centerIn: parent
                            MosaicIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: ["leaf", "gauge", "bolt"][seg.index]
                                size: Theme.u * 8
                                ink: seg.on ? Theme.selectText : Theme.text
                            }
                            PxText {
                                id: label
                                anchors.horizontalCenter: parent.horizontalCenter
                                kind: "tiny"
                                color: seg.on ? Theme.selectText : Theme.text
                                text: [I18n.t("Экономный", "Saver"), I18n.t("Баланс", "Balanced"), I18n.t("Мощный", "Performance")][seg.index]
                            }
                        }
                        MouseArea {
                            id: segHit
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Power.setProfile(seg.value)
                        }
                    }
                }
            }
        }
    }

    component SwitchRow: Item {
        id: line
        property string icon: ""
        property string text: ""
        property string note: ""
        property alias on: toggle.checked
        signal flipped(bool on)
        width: root.width
        height: Math.max(Theme.u * 17, words.implicitHeight + Theme.u * 4)
        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: lineHit.containsMouse ? Qt.alpha(Theme.text, 0.06) : "transparent"
        }
        MouseArea {
            id: lineHit
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: toggle.flip()
        }
        MosaicIcon {
            id: lineIcon
            x: Theme.u * 3
            anchors.verticalCenter: parent.verticalCenter
            name: line.icon
            size: Theme.u * 9
        }
        Column {
            id: words
            anchors.left: lineIcon.right
            anchors.leftMargin: Theme.u * 5
            anchors.right: toggle.left
            anchors.rightMargin: Theme.u * 4
            anchors.verticalCenter: parent.verticalCenter
            PxText {
                width: parent.width
                wrapMode: Text.Wrap
                text: line.text
            }
            PxText {
                visible: line.note !== ""
                width: parent.width
                wrapMode: Text.Wrap
                kind: "tiny"
                color: Theme.textDim
                text: line.note
            }
        }
        PxToggle {
            id: toggle
            anchors.right: parent.right
            anchors.rightMargin: Theme.u * 3
            anchors.verticalCenter: parent.verticalCenter
            Accessible.name: line.text
            onToggled: c => line.flipped(c)
        }
    }

    Column {
        width: parent.width
        SwitchRow {
            icon: "leaf"
            text: I18n.t("Режим экономии", "Eco mode")
            note: Power.eco && Config.power.eco === "auto" ? Power.ecoWhy : Power.profilesAvailable && Power.profile === "power-saver" ? I18n.t("процессор работает медленнее", "the processor runs slower") : ""
            on: Power.eco
            onFlipped: Power.toggleEco()
        }
        SwitchRow {
            visible: BatteryRate.available
            icon: "monitor"
            text: I18n.t("60 Гц от батареи", "60 Hz on battery")
            on: Config.laptop.batteryRate
            onFlipped: c => Config.laptop.batteryRate = c
        }
        SwitchRow {
            visible: Power.profilesAvailable
            icon: "plug-zap"
            text: I18n.t("Баланс от сети", "Balanced on AC")
            on: Config.power.acBalanced
            onFlipped: c => Config.power.acBalanced = c
        }
        SwitchRow {
            visible: Laptop.limitSupported
            icon: "battery-full"
            text: I18n.t("Заряжать до 80%", "Charge to 80%")
            note: Laptop.limitStatus === "nohelper" ? I18n.t("нужен помощник лимита: Настройки → Батарея", "the limit's helper is missing: Settings → Battery") : Laptop.limitStatus
            on: Config.power.chargeLimit < 100
            onFlipped: c => Config.power.chargeLimit = c ? 80 : 100
        }
    }

    PxButton {
        width: parent.width
        compact: true
        icon: "gear"
        iconPixel: Theme.u
        text: I18n.t("Настройки батареи", "Battery settings")
        onClicked: root.settingsAsked()
    }
}
