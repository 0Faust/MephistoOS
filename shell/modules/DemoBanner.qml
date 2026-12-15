import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// A short message for a blocked system action (services/DemoGuard).
PanelWindow {
    id: win

    screen: Shell.primaryScreen
    visible: DemoGuard.message !== ""
    anchors.top: true
    implicitWidth: Theme.u * 220
    implicitHeight: label.implicitHeight + Theme.u * 8
    margins.top: Theme.u * 3
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.namespace: "mephisto-demo"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    RightClickGuard {}

    PxBox {
        anchors.fill: parent
        prominent: true

        PxText {
            id: label
            anchors.fill: parent
            anchors.margins: Theme.u * 4
            text: DemoGuard.message
            kind: "body"
            wrapMode: Text.WordWrap
            color: Theme.relic ? Theme.relicInk : Theme.text
        }
    }
}
