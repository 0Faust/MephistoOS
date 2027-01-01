pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Native modal dialog for Bluetooth pairing requests (PIN, passkey, confirm, authorize)
// so pairing works seamlessly even when the Bluetooth popup or Settings window is closed.
Scope {
    LazyLoader {
        active: !!Bt.request && !Shell.locked

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            readonly property var req: Bt.request || ({})
            readonly property bool needsInput: req.kind === "pin" || req.kind === "passkey"

            screen: Shell.focusedScreen
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-bt-auth"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: modal Bluetooth pairing confirmation / PIN prompt
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            Component.onCompleted: if (needsInput)
                Qt.callLater(() => pinInput.focusField())

            Rectangle {
                anchors.fill: parent
                color: Qt.alpha("#000000", 0.4)
            }
            Shortcut {
                sequence: "Escape"
                onActivated: Bt.answer(false)
            }

            PxBox {
                id: card
                readonly property bool cozyAuth: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.smooth && Theme.dark
                anchors.centerIn: parent
                width: Math.min(parent.width - win.u * 16, win.u * 180)
                height: dlgCol.implicitHeight + win.u * 10
                flat: cozyAuth
                outline: !cozyAuth
                prominent: Theme.relic
                shadow: true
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

                Column {
                    id: dlgCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: win.u * 5
                    spacing: win.u * 4

                    Row {
                        spacing: win.u * 3
                        Image {
                            visible: card.cozyAuth
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32
                            height: 32
                            source: visible ? Qt.resolvedUrl("../../assets/classic/auth_bt.png") : ""
                            sourceSize: Qt.size(48, 48)
                            smooth: false
                            mipmap: false
                        }
                        PxIcon {
                            visible: !card.cozyAuth
                            anchors.verticalCenter: parent.verticalCenter
                            name: "bluetooth"
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "title"
                            font.bold: true
                            text: I18n.t("Сопряжение Bluetooth", "Bluetooth pairing")
                        }
                    }

                    PxText {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: win.req.kind === "confirm" ? I18n.t("Совпадает код на устройстве «", "Does the code match on “") + (win.req.device || "?") + I18n.t("»?", "”?") : win.req.kind === "display" ? I18n.t("Введи этот код на «", "Type this code on “") + (win.req.device || "?") + "”:" : win.req.kind === "authorize" ? I18n.t("Разрешить подключение «", "Allow connection from “") + (win.req.device || "?") + I18n.t("»?", "”?") : I18n.t("Введи PIN-код для «", "Enter PIN for “") + (win.req.device || "?") + "”:"
                    }

                    PxText {
                        visible: !!win.req.passkey
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        kind: "big"
                        font.bold: true
                        color: Theme.relic ? Theme.relicGoldBright : Theme.accent
                        text: win.req.passkey || ""
                    }

                    PxField {
                        id: pinInput
                        visible: win.needsInput
                        width: parent.width
                        keepFocus: true
                        placeholder: I18n.t("PIN / код", "PIN / passkey")
                        onAccepted: confirmBtn.clicked()
                    }

                    Row {
                        anchors.right: parent.right
                        spacing: win.u * 2
                        PxButton {
                            compact: true
                            text: win.req.kind === "display" ? "OK" : I18n.t("Отклонить", "Reject")
                            onClicked: Bt.answer(false)
                        }
                        PxButton {
                            id: confirmBtn
                            visible: win.req.kind !== "display"
                            compact: true
                            accent: true
                            icon: "check"
                            text: I18n.t("Подтвердить", "Confirm")
                            onClicked: {
                                Bt.answer(true, pinInput.text);
                                pinInput.text = "";
                            }
                        }
                    }
                }
            }

            RightClickGuard {}
        }
    }
}
