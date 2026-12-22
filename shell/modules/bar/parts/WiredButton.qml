pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

// The wired connection on the bar (issue #19): cable in or not, internet or
// only a link, and the way to the connection settings.
PxButton {
    id: root

    // screen readers (widgets/A11y.js): what this icon is
    Accessible.name: I18n.t("Проводная сеть", "Wired network")

    property bool above: true
    readonly property var dev: Wifi.wiredDevice
    readonly property bool linked: !!dev && dev.hasLink
    readonly property bool up: !!dev && dev.connected

    compact: true
    flat: true
    icon: "ethernet"
    iconSource: Theme.mephisto && !barInk ? Qt.resolvedUrl("../../../assets/mephisto/tray/" + (up ? "ethernet.png" : "ethernet_off.png")) : ""
    opacity: Theme.mephisto && !barInk ? 1 : (up ? 1 : 0.55)
    checked: pop.visible
    onClicked: pop.toggle()

    // built when the pointer comes to the button, gone a while after it closed (LazyPopup)
    LazyPopup {
        id: pop
        panelId: "wired"
        anchorItem: root
        warm: root.hovered
        popup: classic
    }
    Component {
        id: classic
        BarPopup {
            id: panel
            panelId: "wired"
            anchorItem: root
            above: root.above
            title: I18n.exe("ethernet")
            icon: "ethernet"
            contentWidth: Theme.u * 130
            contentHeight: col.implicitHeight
            Column {
                id: col
                width: parent.width
                spacing: Theme.u * 3
                PxBox {
                    width: parent.width
                    height: ethRow.implicitHeight + Theme.u * 6
                    flat: true
                    outline: true
                    edgeColor: Theme.edge
                    color: Theme.mix(Theme.sunken, "#000000", 0.36)
                    Rectangle {
                        color: Qt.rgba(0, 0, 0, 0)
                        border.width: 1
                        border.color: Qt.alpha(Theme.text, 0.20)
                        anchors {
                            fill: parent
                            margins: 1
                        }
                    }
                    Row {
                        id: ethRow
                        spacing: Theme.u * 4
                        anchors {
                            left: parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: Theme.u * 3
                            rightMargin: Theme.u * 3
                        }
                        PxIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "ethernet"
                            pixel: Theme.u * 2
                            opacity: root.up ? 1 : 0.5
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            PxText {
                                font.bold: true
                                text: !root.dev ? I18n.t("нет сетевой карты", "no wired adapter") : !root.linked ? I18n.t("кабель не подключён", "cable unplugged") : root.up ? I18n.t("подключено", "connected") : I18n.t("кабель есть, соединения нет", "cable in, not connected")
                            }
                            PxText {
                                visible: root.up
                                text: Wifi.connectivityText
                                kind: "tiny"
                                color: Wifi.online ? Theme.accent : Theme.danger
                            }
                            PxText {
                                visible: !!root.dev
                                text: root.dev ? root.dev.name || "" : ""
                                kind: "tiny"
                                dim: true
                            }
                        }
                    }
                }
                PxButton {
                    width: parent.width
                    compact: true
                    icon: "gear"
                    text: I18n.t("Настройки сети", "Network settings")
                    onClicked: {
                        panel.visible = false;
                        Shell.openSettings("network");
                    }
                }
            }
        }
    }
}
