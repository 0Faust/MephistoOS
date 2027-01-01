pragma ComponentBehavior: Bound

import QtQuick
import Quickshell.Bluetooth
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

// Bluetooth on the bar (issue #19): on/off, connected devices at a glance, and
// a panel to connect or disconnect paired ones, look for new ones and pair
// (the pairing agent and discovery run only while the panel is open).
PxButton {
    id: root

    // screen readers (widgets/A11y.js): what this icon is
    Accessible.name: "Bluetooth"
    Accessible.description: !Bt.enabled ? I18n.t("выключен", "off") : I18n.t("подключено устройств: ", "devices connected: ") + Bt.connectedDevices.length

    property bool above: true

    readonly property bool mephistoIcon: Theme.mephisto && !barInk
    compact: true
    flat: !Theme.barKeyFrame
    icon: mephistoIcon ? "" : (Bt.enabled ? "bluetooth" : "bluetoothOff")
    text: Bt.enabled && Bt.connectedDevices.length > 0 ? String(Bt.connectedDevices.length) : ""
    checked: pop.visible
    onClicked: pop.toggle()
    onRightClicked: Bt.setEnabled(!Bt.enabled)

    Image {
        visible: root.mephistoIcon
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.text !== "" ? -Theme.u * 4 : 0
        readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
        width: Math.round(26 * ps)
        height: Math.round(26 * ps)
        source: visible ? Qt.resolvedUrl("../../../assets/mephisto/tray/" + (Bt.enabled ? "bluetooth.png" : "bluetooth_off.png")) : ""
        sourceSize: Qt.size(26, 26)
        smooth: false
        mipmap: false
    }

    // built when the pointer comes to the button, gone a while after it closed (LazyPopup)
    LazyPopup {
        id: pop
        panelId: "bluetooth"
        anchorItem: root
        warm: root.hovered
        BarPopup {
            id: panel
            panelId: "bluetooth"
            anchorItem: root
            above: root.above
            title: I18n.exe("bluetooth")
            icon: "bluetooth"
            contentWidth: Theme.u * 164
            contentHeight: Math.min(Theme.u * 196, col.implicitHeight)
            property bool looking: false
            onVisibleChanged: {
                if (visible) {
                    Bt.users++;
                } else {
                    Bt.users = Math.max(0, Bt.users - 1);
                    looking = false;
                }
            }
            onLookingChanged: Bt.scan(looking)
            Connections {
                target: Bt
                enabled: panel.visible
                function onRequestChanged() {
                    if (Bt.request && (Bt.request.kind === "pin" || Bt.request.kind === "passkey"))
                        Qt.callLater(() => pin.focusField());
                }
            }

            Flickable {
                anchors.fill: parent
                contentHeight: col.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: col
                    width: parent.width
                    spacing: Theme.u * 4

                    // Framed cozy header card
                    PxBox {
                        id: btHdrCard
                        readonly property bool cozyCard: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark
                        width: parent.width
                        height: btHdr.implicitHeight + Theme.u * 6
                        flat: true
                        outline: !cozyCard
                        edgeColor: Theme.edge
                        color: Theme.well
                        BorderImage {
                            visible: btHdrCard.cozyCard
                            anchors.fill: parent
                            source: visible ? Qt.resolvedUrl("../../../assets/classic/input_frame.png") : ""
                            horizontalTileMode: BorderImage.Stretch
                            verticalTileMode: BorderImage.Stretch
                            smooth: false
                            asynchronous: true
                            border {
                                left: 6
                                right: 6
                                top: 6
                                bottom: 6
                            }
                        }
                        Rectangle {
                            visible: !btHdrCard.cozyCard
                            color: Qt.rgba(0, 0, 0, 0)
                            border.width: 1
                            border.color: Qt.alpha(Theme.text, 0.20)
                            anchors {
                                fill: parent
                                margins: 1
                            }
                        }
                        Row {
                            id: btHdr
                            spacing: Theme.u * 3
                            anchors {
                                left: parent.left
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: Theme.u * 3
                                rightMargin: Theme.u * 3
                            }
                            Image {
                                visible: btHdrCard.cozyCard
                                width: 48
                                height: 48
                                anchors.verticalCenter: parent.verticalCenter
                                source: visible ? Qt.resolvedUrl("../../../assets/classic/set_bluetooth.png") : ""
                                sourceSize: Qt.size(48, 48)
                                smooth: false
                                mipmap: false
                                asynchronous: true
                            }
                            PxToggle {
                                anchors.verticalCenter: parent.verticalCenter
                                enabled: Bt.available
                                checked: Bt.enabled
                                onToggled: c => Bt.setEnabled(c)
                            }
                            PxText {
                                anchors.verticalCenter: parent.verticalCenter
                                width: btHdr.width - x
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.bold: true
                                text: !Bt.available ? I18n.t("нет адаптера или службы bluetooth", "no adapter or bluetooth service") : !Bt.enabled ? I18n.t("Bluetooth выключен", "Bluetooth is off") : Bt.connectedDevices.length ? I18n.t("подключено: ", "connected: ") + Bt.connectedDevices.length : I18n.t("ничего не подключено", "nothing connected")
                            }
                        }
                    }
                    PxText {
                        visible: Bt.lastError !== ""
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: Bt.lastError
                        kind: "tiny"
                        color: Theme.danger
                    }

                    // the pairing question from the agent
                    PxBox {
                        visible: !!Bt.request
                        width: parent.width
                        height: reqCol.implicitHeight + Theme.u * 4
                        sunken: true
                        edgeColor: Theme.relic ? Theme.relicGold : Theme.accent
                        Column {
                            id: reqCol
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Theme.u * 2
                            spacing: Theme.u * 2
                            readonly property var r: Bt.request || ({})
                            PxText {
                                width: parent.width
                                wrapMode: Text.Wrap
                                font.bold: true
                                text: parent.r.kind === "confirm" ? I18n.t("Совпадает код на «", "Does the code on “") + parent.r.device + I18n.t("»?", "” match?") : parent.r.kind === "display" ? I18n.t("Введи код на «", "Type this code on “") + parent.r.device + "”" : parent.r.kind === "authorize" ? I18n.t("Пустить «", "Allow “") + parent.r.device + I18n.t("»?", "”?") : I18n.t("PIN для «", "PIN for “") + parent.r.device + "”"
                            }
                            PxText {
                                visible: !!parent.r.passkey
                                text: parent.r.passkey || ""
                                kind: "big"
                                color: Theme.accent
                            }
                            Row {
                                spacing: Theme.u * 2
                                PxField {
                                    id: pin
                                    visible: !!Bt.request && (Bt.request.kind === "pin" || Bt.request.kind === "passkey")
                                    width: Theme.u * 60
                                    keepFocus: true
                                    placeholder: "PIN"
                                    onAccepted: yes.clicked()
                                }
                                PxButton {
                                    id: yes
                                    visible: !!Bt.request && Bt.request.kind !== "display"
                                    compact: true
                                    accent: true
                                    text: I18n.t("Да", "Yes")
                                    onClicked: {
                                        Bt.answer(true, pin.text);
                                        pin.text = "";
                                    }
                                }
                                PxButton {
                                    compact: true
                                    text: !!Bt.request && Bt.request.kind === "display" ? "OK" : I18n.t("Нет", "No")
                                    onClicked: Bt.answer(false)
                                }
                            }
                        }
                    }

                    // Sheet 2: framed sunken dark device list card
                    PxBox {
                        id: btListCard
                        readonly property bool cozyCard: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark
                        visible: Bt.enabled
                        width: parent.width
                        height: Math.max(Theme.u * 18, btDevCol.implicitHeight + Theme.u * 4)
                        flat: true
                        outline: !cozyCard
                        edgeColor: Theme.edge
                        color: Theme.well
                        BorderImage {
                            visible: btListCard.cozyCard
                            anchors.fill: parent
                            source: visible ? Qt.resolvedUrl("../../../assets/classic/input_frame.png") : ""
                            horizontalTileMode: BorderImage.Stretch
                            verticalTileMode: BorderImage.Stretch
                            smooth: false
                            asynchronous: true
                            border {
                                left: 6
                                right: 6
                                top: 6
                                bottom: 6
                            }
                        }
                        Rectangle {
                            visible: !btListCard.cozyCard
                            color: Qt.rgba(0, 0, 0, 0)
                            border.width: 1
                            border.color: Qt.alpha(Theme.text, 0.20)
                            anchors {
                                fill: parent
                                margins: 1
                            }
                        }
                        Column {
                            id: btDevCol
                            spacing: Theme.u
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                margins: Theme.u * 2
                            }
                            // paired: click connects or disconnects
                            Repeater {
                                model: Bt.enabled ? Bt.paired : []
                                PxButton {
                                    id: dev
                                    required property QtObject modelData
                                    width: btDevCol.width
                                    flat: true
                                    quietChecked: true
                                    checked: modelData.connected
                                    onClicked: Bt.toggleConnect(dev.modelData)
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Theme.u * 3
                                        spacing: Theme.u * 3
                                        Rectangle {
                                            width: Theme.u * 3
                                            height: Theme.u * 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: dev.modelData.connected ? Theme.accent : Qt.rgba(0, 0, 0, 0)
                                            border.width: 1
                                            border.color: dev.modelData.connected ? Theme.edge : Theme.textDim
                                        }
                                        PxIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: Bt.iconFor(dev.modelData)
                                        }
                                        PxText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: btDevCol.width - Theme.u * 32
                                            elide: Text.ElideRight
                                            font.bold: dev.modelData.connected
                                            text: (dev.modelData.name || dev.modelData.deviceName || dev.modelData.address) + (dev.modelData.connected ? (dev.modelData.batteryAvailable ? "  · " + Math.round(dev.modelData.battery * 100) + "%" : "") : dev.modelData.state === BluetoothDeviceState.Connecting ? I18n.t("  · подключаю…", "  · connecting…") : "")
                                        }
                                    }
                                }
                            }
                            Repeater {
                                model: Bt.enabled && panel.looking ? Bt.nearby.slice(0, 10) : []
                                PxButton {
                                    id: fresh
                                    required property QtObject modelData
                                    width: btDevCol.width
                                    flat: true
                                    onClicked: Bt.pair(fresh.modelData)
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Theme.u * 3
                                        spacing: Theme.u * 3
                                        PxIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: Bt.iconFor(fresh.modelData)
                                        }
                                        PxText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: btDevCol.width - Theme.u * 26
                                            elide: Text.ElideRight
                                            text: (fresh.modelData.name || fresh.modelData.deviceName) + (fresh.modelData.pairing ? I18n.t("  · сопрягаю…", "  · pairing…") : I18n.t("  · сопрячь", "  · pair"))
                                        }
                                    }
                                }
                            }
                            PxText {
                                visible: Bt.enabled && Bt.paired.length === 0 && !panel.looking
                                text: I18n.t("пока ничего не сопряжено", "nothing paired yet")
                                dim: true
                            }
                        }
                    }

                    // Sheet 2: side-by-side action buttons at bottom
                    Row {
                        width: parent.width
                        spacing: Theme.u * 2
                        PxButton {
                            visible: Bt.enabled
                            width: Math.floor((parent.width - parent.spacing) * 0.45)
                            compact: true
                            icon: "search"
                            checked: panel.looking
                            text: panel.looking ? I18n.t("Стоп", "Stop") : I18n.t("Найти", "Scan")
                            onClicked: panel.looking = !panel.looking
                        }
                        PxButton {
                            width: Bt.enabled ? parent.width - Math.floor((parent.width - parent.spacing) * 0.45) - parent.spacing : parent.width
                            compact: true
                            icon: "gear"
                            text: I18n.t("Настройки Bluetooth", "Bluetooth settings")
                            onClicked: {
                                PopupManager.close(panel);
                                Shell.openSettings("bluetooth");
                            }
                        }
                    }
                }
            }
        }
    }
}
