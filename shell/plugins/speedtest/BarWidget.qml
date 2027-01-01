import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar
import "."

// The panel button: a flat PxButton with the gauge icon.
Item {
    id: root

    property var plugin
    property string screenName
    property var barWindow
    // the pixel bar's hooks (BarItem): its padding and the hell bar's ink go to the button
    property int hpad: -1
    property bool barInk: false
    property real contentLift: 0
    readonly property string icon: btn.icon
    readonly property string text: btn.text
    readonly property bool barOpen: popup.visible

    implicitWidth: btn.implicitWidth
    implicitHeight: btn.implicitHeight

    PxButton {
        id: btn
        anchors.fill: parent
        compact: true
        flat: true
        hpad: root.hpad
        barInk: root.barInk
        barGrid: root.contentLift > 0
        contentLift: root.contentLift
        icon: "gauge"
        iconSource: Theme.mephisto && !root.barInk ? Qt.resolvedUrl(Quickshell.shellPath("assets/mephisto/tray/speedtest.png")) : ""
        text: Speed.running ? "…" : ""
        checked: popup.visible
        onClicked: popup.toggle()
    }

    BarPopup {
        id: popup
        panelId: "speedtest"
        anchorItem: root
        above: BarLayout.bottom
        title: Theme.mosaic ? I18n.t("Скорость интернета", "Internet speed") : Skin.title("speedtest")
        icon: "gauge"
        contentWidth: Skin.px(300)
        contentHeight: Theme.mosaic ? Math.min(Skin.px(410), panel.implicitHeight) : Skin.px(410)
        PxScroll {
            anchors.fill: parent
            contentHeight: panel.implicitHeight
            Panel {
                id: panel
                width: parent.width
                plugin: root.plugin
            }
        }
    }
}
