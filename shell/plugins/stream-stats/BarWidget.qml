import QtQuick
import qs.config
import qs.services
import qs.widgets
import "."

// Stress on the panel: a flat PxButton, heart and percent.
Item {
    id: root

    property var plugin
    property string screenName
    property var barWindow
    // the pixel bar's hooks (BarItem): padding and the hell bar's ink go to the button
    property int hpad: -1
    property bool barInk: false
    readonly property string icon: btn.icon
    readonly property string text: btn.text
    readonly property string value: Math.round(Stats.stress * 100) + "%"

    implicitWidth: btn.implicitWidth
    implicitHeight: btn.implicitHeight

    PxButton {
        id: btn
        anchors.fill: parent
        compact: true
        flat: true
        hpad: root.hpad
        barInk: root.barInk
        icon: "heart"
        text: root.value
    }
}
