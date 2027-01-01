pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar

// Wi-Fi on the bar (issue #19): signal bars, and a panel to switch Wi-Fi,
// pick a network (password right there), disconnect. Scans only while open.
PxButton {
    id: root

    // screen readers (widgets/A11y.js): what this icon is
    Accessible.name: "Wi-Fi"
    Accessible.description: !Wifi.enabled ? I18n.t("выключен", "off") : !Wifi.connected ? I18n.t("не подключён", "not connected") : I18n.t("подключён", "connected")

    property bool above: true

    readonly property bool mephistoIcon: Theme.mephisto && !barInk
    compact: true
    flat: !Theme.barKeyFrame
    icon: mephistoIcon ? "" : (!Wifi.enabled ? "wifiOff" : !Wifi.connected ? "wifiOff" : ["wifi1", "wifi1", "wifi2", "wifi", "wifi"][Wifi.bars(Wifi.strength)])
    checked: pop.visible
    onClicked: pop.toggle()
    onRightClicked: Wifi.setEnabled(!Wifi.enabled)

    Image {
        visible: root.mephistoIcon
        anchors.centerIn: parent
        readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
        width: Math.round(26 * ps)
        height: Math.round(26 * ps)
        source: visible ? Qt.resolvedUrl("../../../assets/mephisto/tray/" + (Wifi.enabled && Wifi.connected ? "wifi.png" : "wifi_off.png")) : ""
        sourceSize: Qt.size(26, 26)
        smooth: false
        mipmap: false
    }

    // built when the pointer comes to the button, gone a while after it closed (LazyPopup)
    LazyPopup {
        id: pop
        panelId: "wifi"
        anchorItem: root
        warm: root.hovered
        BarPopup {
            id: panel
            panelId: "wifi"
            anchorItem: root
            above: root.above
            title: I18n.exe("wi-fi")
            icon: "wifi"
            contentWidth: Theme.u * 164
            contentHeight: Math.min(Theme.u * 196, col.implicitHeight)
            onVisibleChanged: {
                if (visible) {
                    Wifi.scanners++;
                    Wifi.refreshVpns();
                    settle.stop();
                    panel.sync();
                } else {
                    Wifi.scanners = Math.max(0, Wifi.scanners - 1);
                }
            }
            // The reports come in bursts: a scan drops the access points one by one and adds them
            // back (19 → 1 → 18 in a few hundred milliseconds). Fed straight to a Repeater that
            // rebuilt every row on every step — the 100 % stalls and the list blinking. The list
            // is a ListModel that is synced 400 ms after the last report: rows whose network did
            // not change stay, a network that appeared or left costs its own row, not twelve.
            // A level that moved repaints the icon of the row it belongs to (`netMap`).
            property var netMap: ({})
            property double goodAt: 0
            ListModel {
                id: netList
            }
            function sync() {
                // Wi-Fi off: nothing to keep
                if (!Wifi.enabled) {
                    netMap = ({});
                    netList.clear();
                    return;
                }
                const list = Wifi.networks;
                // a scan takes the access points away (all but the one in use stay for a moment)
                // and brings them back: that empty list is a moment of the scan, not the networks
                // gone — keep the rows we have
                if (list.length <= 1 && netList.count > 1 && Date.now() - goodAt < 6000) {
                    settle.restart();
                    return;
                }
                const names = [], map = ({});
                for (const n of list) {
                    if (!n || !n.name || map[n.name])
                        continue;
                    if (names.length >= 12)
                        break;
                    names.push(n.name);
                    map[n.name] = n;
                }
                if (list.length > 1)
                    goodAt = Date.now();
                netMap = map;
                for (let i = netList.count - 1; i >= 0; i--)
                    if (!names.includes(netList.get(i).ssid))
                        netList.remove(i);
                for (let i = 0; i < names.length; i++) {
                    if (i < netList.count && netList.get(i).ssid === names[i])
                        continue;
                    let at = -1;
                    for (let k = i + 1; k < netList.count; k++)
                        if (netList.get(k).ssid === names[i]) {
                            at = k;
                            break;
                        }
                    if (at >= 0)
                        netList.move(at, i, 1);
                    else
                        netList.insert(i, {
                            "ssid": names[i]
                        });
                }
                while (netList.count > names.length)
                    netList.remove(netList.count - 1);
            }
            function joinNet(entry) {
                if (!entry || entry.connected)
                    return;
                if (Wifi.needsPassword(entry)) {
                    PopupManager.close(panel);
                    Wifi.askPassword(entry);
                } else {
                    Wifi.connect(entry);
                }
            }
            Timer {
                id: settle
                interval: 400
                onTriggered: panel.sync()
            }
            Connections {
                target: Wifi
                enabled: panel.visible
                function onNetworksChanged() {
                    settle.restart();
                }
            }
            // the popup is built on hover before the click: it opens with its list, at its height
            Component.onCompleted: panel.sync()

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
                        id: wifiHdrCard
                        readonly property bool cozyCard: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark
                        width: parent.width
                        height: wifiHdr.implicitHeight + Theme.u * 6
                        flat: true
                        outline: !cozyCard
                        edgeColor: Theme.edge
                        color: Theme.mix(Theme.sunken, "#000000", 0.36)
                        BorderImage {
                            visible: wifiHdrCard.cozyCard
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
                            visible: !wifiHdrCard.cozyCard
                            color: Qt.rgba(0, 0, 0, 0)
                            border.width: 1
                            border.color: Qt.alpha(Theme.text, 0.20)
                            anchors {
                                fill: parent
                                margins: 1
                            }
                        }
                        Row {
                            id: wifiHdr
                            spacing: Theme.u * 3
                            anchors {
                                left: parent.left
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                leftMargin: Theme.u * 3
                                rightMargin: Theme.u * 3
                            }
                            Image {
                                visible: wifiHdrCard.cozyCard
                                width: 48
                                height: 48
                                anchors.verticalCenter: parent.verticalCenter
                                source: visible ? Qt.resolvedUrl("../../../assets/classic/set_network.png") : ""
                                sourceSize: Qt.size(48, 48)
                                smooth: false
                                mipmap: false
                                asynchronous: true
                            }
                            PxToggle {
                                anchors.verticalCenter: parent.verticalCenter
                                checked: Wifi.enabled
                                onToggled: c => Wifi.setEnabled(c)
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(0, parent.width - Theme.u * (wifiHdrCard.cozyCard ? 64 : 36))
                                PxText {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    font.bold: true
                                    text: !Wifi.hardwareEnabled ? I18n.t("выключен кнопкой / в BIOS", "switched off in hardware") : !Wifi.enabled ? I18n.t("Wi-Fi выключен", "Wi-Fi is off") : Wifi.connected ? Wifi.connected.name : I18n.t("не подключено", "not connected")
                                }
                                PxText {
                                    visible: Wifi.enabled && !!Wifi.connected
                                    text: Wifi.connectivityText + " · " + Math.round(Wifi.strength * 100) + "%"
                                    kind: "tiny"
                                    color: Theme.accent
                                }
                            }
                        }
                    }
                    PxText {
                        visible: Wifi.lastError !== ""
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: Wifi.lastError
                        kind: "tiny"
                        color: Theme.danger
                    }

                    // Optional VPN card (only shown when NetworkManager has VPN/WireGuard profiles)
                    PxBox {
                        visible: Wifi.vpns.length > 0
                        width: parent.width
                        height: vpnCol.implicitHeight + Theme.u * 4
                        flat: true
                        outline: true
                        edgeColor: Wifi.vpnActive ? Theme.accent : Theme.edge
                        color: Theme.mix(Theme.sunken, Theme.face, 0.35)
                        Column {
                            id: vpnCol
                            spacing: Theme.u * 2
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                margins: Theme.u * 2
                            }
                            PxText {
                                kind: "tiny"
                                color: Wifi.vpnActive ? Theme.accent : Theme.textDim
                                text: "VPN" + (Wifi.activeVpn ? " · " + Wifi.activeVpn.name : "")
                            }
                            Repeater {
                                model: Wifi.vpns.length
                                Row {
                                    id: vpnRow
                                    required property int index
                                    readonly property var item: Wifi.vpns[index]
                                    width: vpnCol.width
                                    spacing: Theme.u * 2
                                    PxText {
                                        width: parent.width - Theme.u * 28
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideRight
                                        text: vpnRow.item ? (vpnRow.item.name + " (" + vpnRow.item.type + ")") : ""
                                        color: vpnRow.item && vpnRow.item.active ? Theme.accent : Theme.text
                                    }
                                    PxButton {
                                        compact: true
                                        width: Theme.u * 24
                                        accent: !!(vpnRow.item && vpnRow.item.active)
                                        enabled: !!vpnRow.item && Wifi.vpnBusy !== vpnRow.item.name
                                        text: !vpnRow.item ? "" : Wifi.vpnBusy === vpnRow.item.name ? "…" : vpnRow.item.active ? I18n.t("Откл", "Off") : I18n.t("Вкл", "On")
                                        onClicked: if (vpnRow.item)
                                            Wifi.toggleVpn(vpnRow.item.name)
                                    }
                                }
                            }
                        }
                    }

                    // Sheet 2: framed sunken dark network list card
                    PxBox {
                        id: wifiListCard
                        readonly property bool cozyCard: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic && Theme.dark
                        visible: Wifi.enabled
                        width: parent.width
                        height: Math.max(Theme.u * 18, netCol.implicitHeight + Theme.u * 4)
                        flat: true
                        outline: !cozyCard
                        edgeColor: Theme.edge
                        color: Theme.mix(Theme.sunken, "#000000", 0.36)
                        BorderImage {
                            visible: wifiListCard.cozyCard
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
                            visible: !wifiListCard.cozyCard
                            color: Qt.rgba(0, 0, 0, 0)
                            border.width: 1
                            border.color: Qt.alpha(Theme.text, 0.20)
                            anchors {
                                fill: parent
                                margins: 1
                            }
                        }
                        Column {
                            id: netCol
                            spacing: Theme.u
                            anchors {
                                left: parent.left
                                right: parent.right
                                top: parent.top
                                margins: Theme.u * 2
                            }
                            Repeater {
                                model: netList
                                PxButton {
                                    id: net
                                    required property string ssid
                                    readonly property var entry: panel.netMap[net.ssid] || null
                                    readonly property bool isConn: !!entry && entry.connected
                                    width: netCol.width
                                    flat: true
                                    quietChecked: true
                                    checked: isConn
                                    onClicked: panel.joinNet(entry)
                                    Row {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: Theme.u * 3
                                        spacing: Theme.u * 3
                                        // Glowing active connection dot (matching approved reference)
                                        Rectangle {
                                            width: Theme.u * 3
                                            height: Theme.u * 3
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: net.isConn ? Theme.accent : Qt.rgba(0, 0, 0, 0)
                                            border.width: 1
                                            border.color: net.isConn ? Theme.edge : Theme.textDim
                                        }
                                        PxIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: net.entry ? ["wifi1", "wifi1", "wifi2", "wifi", "wifi"][Wifi.bars(net.entry.signalStrength)] : "wifi1"
                                        }
                                        PxText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: netCol.width - Theme.u * 64
                                            elide: Text.ElideRight
                                            text: (net.entry ? net.entry.name : net.ssid) + (net.entry && Wifi.pending === net.entry.name ? I18n.t("  · подключаю…", "  · connecting…") : "")
                                            font.bold: net.isConn
                                        }
                                        PxIcon {
                                            visible: !!net.entry && Wifi.secured(net.entry)
                                            anchors.verticalCenter: parent.verticalCenter
                                            name: "lock"
                                            pixel: Math.max(1, Theme.u - 1)
                                        }
                                    }
                                    // the connected one: disconnect
                                    PxButton {
                                        visible: net.isConn
                                        compact: true
                                        icon: "close"
                                        onClicked: Wifi.disconnect(net.entry)
                                        anchors {
                                            right: parent.right
                                            rightMargin: Theme.u * 2
                                            verticalCenter: parent.verticalCenter
                                        }
                                    }
                                }
                            }
                            PxText {
                                visible: Wifi.enabled && netList.count === 0
                                text: I18n.t("ищу сети…", "looking for networks…")
                                dim: true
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
}
