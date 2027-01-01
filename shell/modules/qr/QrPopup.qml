pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// Lazy QR code viewer & quick screen scanner popup (uses qrencode + zbarimg).
PanelWindow {
    id: root

    visible: Shell.qrOpen
    screen: Shell.focusedScreen
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "mephistoos-qr"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: Shell.qrOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    RightClickGuard {}

    // takes input: modal QR overlay dismisses on backdrop click or Escape
    MouseArea {
        anchors.fill: parent
        onClicked: Shell.qrOpen = false
    }

    PxWindow {
        id: card
        anchors.centerIn: parent
        width: 380
        height: body.implicitHeight + 68
        title: I18n.t("QR-код", "QR Code")
        icon: "share"
        onCloseClicked: Shell.qrOpen = false

        ColumnLayout {
            id: body
            width: parent.width
            spacing: 12

            Rectangle {
                radius: Theme.smooth ? 14 : 6
                color: Qt.rgba(1, 1, 1, 1)
                border.width: 2
                border.color: Theme.accent
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 248
                Layout.preferredHeight: 248
                Image {
                    anchors.centerIn: parent
                    width: 224
                    height: 224
                    source: Shell.qrPath !== "" ? "file://" + Shell.qrPath : ""
                    sourceSize: Qt.size(224, 224)
                    cache: false
                    smooth: false
                    fillMode: Image.PreserveAspectFit
                }
            }

            PxBox {
                sunken: true
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(72, Math.max(36, payloadTxt.implicitHeight + 16))
                PxText {
                    id: payloadTxt
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideRight
                    maximumLineCount: 3
                    kind: "tiny"
                    text: Shell.qrText
                    anchors {
                        fill: parent
                        margins: 8
                    }
                }
            }

            RowLayout {
                spacing: 8
                Layout.alignment: Qt.AlignHCenter
                PxButton {
                    accent: true
                    text: I18n.t("Копировать", "Copy")
                    onClicked: {
                        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "_", Shell.qrText]);
                        Shell.qrOpen = false;
                    }
                }
                PxButton {
                    text: I18n.t("Скан с экрана", "Scan screen")
                    onClicked: {
                        Shell.qrOpen = false;
                        Quickshell.execDetached(["python3", Quickshell.shellDir + "/scripts/mephisto-qr.py", "scan"]);
                    }
                }
                PxButton {
                    text: I18n.t("Закрыть", "Close")
                    onClicked: Shell.qrOpen = false
                }
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: Shell.qrOpen
        onActivated: Shell.qrOpen = false
    }
}
