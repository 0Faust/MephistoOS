import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import "."

// Clean 1-click taskbar button for MephistoOS Typer: directly toggles the native
// TyperEditor FloatingWindow via IPC (no fragile xdg_popup / BarPopup dependency).
Item {
    id: root

    property var plugin
    property string screenName
    property var barWindow
    property int hpad: -1
    property bool barInk: false
    property bool hellBar: false

    readonly property string icon: "note"
    readonly property string text: ""
    readonly property bool barOpen: TyperNotes.editorOpen
    // Classic dark: one framed key of the bar's grid, like the rest of the controls
    readonly property bool boxed: Theme.barKeyFrame && !root.barInk

    implicitWidth: boxed ? Theme.fit(15) : Theme.u * 16
    implicitHeight: boxed ? Theme.fit(15) : Theme.u * 14

    PxButton {
        id: hot
        anchors.fill: parent
        flat: !root.boxed
        compact: true
        checked: TyperNotes.editorOpen
        icon: root.icon
        hell: Theme.hell
        barInk: root.barInk || root.hellBar
        hpad: root.hpad
        Accessible.name: "MephistoOS Typer"
        onClicked: Quickshell.execDetached(["qs", "-p", Quickshell.env("MEPHISTO_SHELL") || Quickshell.shellDir, "ipc", "call", "typer-notes", "toggle"])
    }

    Rectangle {
        visible: TyperNotes.papers.length > 0
        width: Theme.u
        height: width
        color: Theme.accent
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: Theme.u
        }
    }
}
