import QtQuick
import qs.config
import qs.services
import qs.widgets

// The panel button: a PxButton next to the tray.
Item {
    id: root

    property var plugin
    property string screenName
    property var barWindow
    // the pixel bar's hooks: its padding and the hell bar's ink go to the button
    property int hpad: -1
    property bool barInk: false
    readonly property string icon: btn.icon
    readonly property string text: btn.text

    readonly property int clicks: plugin ? plugin.get("clicks", 0) : 0
    readonly property string label: plugin ? plugin.get("label", "♡") : "♡"   // Settings.qml
    function click() {
        if (plugin)
            plugin.set("clicks", clicks + 1);
    }

    implicitWidth: btn.implicitWidth
    implicitHeight: btn.implicitHeight

    PxButton {
        id: btn
        anchors.fill: parent
        compact: true
        hpad: root.hpad
        barInk: root.barInk
        icon: "heart"
        text: root.label
        onClicked: root.click()
    }
}
