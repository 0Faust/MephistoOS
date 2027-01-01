pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Native modal Wi-Fi password dialog (WlrKeyboardFocus.Exclusive):
// works reliably from both the taskbar popup (where Wayland PopupWindow lacks keyboard grab)
// and Settings, and never resets or loses focus when background Wi-Fi scans discover stronger networks.
Scope {
    LazyLoader {
        active: !!Wifi.passwordPrompt && !Shell.locked

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            readonly property var req: Wifi.passwordPrompt || ({})
            property bool showPsk: false
            readonly property bool canJoin: pskInput.text.length >= 8 || req.security === WifiSecurityType.StaticWep

            screen: Shell.focusedScreen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-wifi-auth"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: modal Wi-Fi password prompt
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Component.onCompleted: Qt.callLater(() => pskInput.focusField())

            Rectangle {
                id: backdrop
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.45)
                MouseArea {
                    anchors.fill: parent
                    onClicked: Wifi.cancelPassword()
                }
            }
            ParallelAnimation {
                running: true
                NumberAnimation { target: backdrop; property: "opacity"; from: 0; to: 1; duration: Motion.ms(140) }
                NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: Motion.ms(150) }
                NumberAnimation { target: cardSlide; property: "y"; from: win.u * 10; to: 0; duration: Motion.ms(160); easing.type: Easing.OutCubic }
            }
            Shortcut {
                sequence: "Escape"
                onActivated: Wifi.cancelPassword()
            }

            PxBox {
                id: card
                readonly property bool cozyAuth: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && Theme.dark
                anchors.centerIn: parent
                width: Math.min(parent.width - win.u * 16, win.u * 190)
                height: dlgCol.implicitHeight + win.u * 10
                flat: cozyAuth
                outline: !cozyAuth
                prominent: Theme.relic
                shadow: true
                transform: Translate {
                    id: cardSlide
                }
                BorderImage {
                    visible: card.cozyAuth
                    anchors.fill: parent
                    source: visible ? Qt.resolvedUrl("../../assets/classic/window_frame.png") : ""
                    horizontalTileMode: BorderImage.Stretch
                    verticalTileMode: BorderImage.Stretch
                    smooth: false
                    asynchronous: true
                    border {
                        left: 8
                        right: 8
                        top: 8
                        bottom: 8
                    }
                    Image {
                        source: parent.visible ? Qt.resolvedUrl("../../assets/classic/surface_grain.png") : ""
                        sourceSize: Qt.size(16, 16)
                        fillMode: Image.Tile
                        smooth: false
                        mipmap: false
                        opacity: 0.72
                        anchors {
                            fill: parent
                            margins: 5
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                }

                Column {
                    id: dlgCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: win.u * 5
                    spacing: win.u * 4

                    Row {
                        width: parent.width
                        spacing: win.u * 3
                        Image {
                            visible: card.cozyAuth
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32
                            height: 32
                            source: visible ? Qt.resolvedUrl("../../assets/classic/auth_wifi.png") : ""
                            sourceSize: Qt.size(48, 48)
                            smooth: false
                            mipmap: false
                        }
                        PxIcon {
                            visible: !card.cozyAuth
                            anchors.verticalCenter: parent.verticalCenter
                            name: "wifi"
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - win.u * 16
                            PxText {
                                width: parent.width
                                elide: Text.ElideRight
                                kind: "title"
                                font.bold: true
                                text: win.req.ssid || "Wi-Fi"
                            }
                            PxText {
                                kind: "tiny"
                                dim: true
                                text: I18n.t("Введи пароль сети", "Enter network password") + (win.req.network ? " · " + Wifi.securityName(win.req.network) : "")
                            }
                        }
                    }

                    PxText {
                        visible: !!(win.req.error)
                        width: parent.width
                        wrapMode: Text.Wrap
                        kind: "tiny"
                        color: Theme.danger
                        text: win.req.error || ""
                    }

                    Row {
                        width: parent.width
                        spacing: win.u * 2
                        PxField {
                            id: pskInput
                            width: Math.max(win.u * 60, parent.width - eyeBtn.implicitWidth - win.u * 2)
                            password: !win.showPsk
                            keepFocus: true
                            icon: "lock"
                            placeholder: "••••••••"
                            onAccepted: if (win.canJoin)
                                joinBtn.clicked()
                        }
                        PxButton {
                            id: eyeBtn
                            compact: true
                            checked: win.showPsk
                            text: win.showPsk ? "abc" : "•••"
                            onClicked: {
                                win.showPsk = !win.showPsk;
                                Qt.callLater(() => pskInput.focusField());
                            }
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: win.u * 2
                        PxButton {
                            compact: true
                            text: I18n.t("Отмена", "Cancel")
                            onClicked: Wifi.cancelPassword()
                        }
                        PxButton {
                            id: joinBtn
                            compact: true
                            accent: true
                            icon: "check"
                            enabled: win.canJoin
                            text: I18n.t("Подключить", "Connect")
                            onClicked: {
                                const val = pskInput.text;
                                pskInput.text = "";
                                Wifi.submitPassword(val);
                            }
                        }
                    }
                }
            }

            RightClickGuard {}
        }
    }
}
