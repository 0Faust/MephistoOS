import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar
import "."

// Claude on the panel: the pixel mascot, and the limit left when asked.
Item {
    id: root

    property var plugin
    property string screenName
    property var barWindow

    readonly property string limitMode: plugin ? plugin.get("barLimit", "off") : "off"   // five | week | both | off
    // the hell bar draws the mask itself (Breath.barLook) instead of tinting it; the popup
    // open is the state the bar shows
    property bool hellBar: false
    readonly property bool barOpen: popup.visible
    visible: !plugin || plugin.get("barAlways", true) || Pulse.state !== "none"
    implicitWidth: visible ? Theme.u * (limitMode === "off" ? 14 : limitMode === "both" ? 50 : 32) : 0
    implicitHeight: Theme.u * 13

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Skin.px(4)
        Breath {
            anchors.verticalCenter: parent.verticalCenter
            plugin: root.plugin
            barLook: root.hellBar
            pixel: Theme.u
        }
        PxText {
            visible: root.limitMode !== "off"
            width: Theme.u * (root.limitMode === "both" ? 36 : 18)
            horizontalAlignment: Text.AlignHCenter
            anchors.verticalCenter: parent.verticalCenter
            text: !Usage.ok ? "—" : root.limitMode === "week" ? Usage.weekLeft + "%" : root.limitMode === "both" ? Usage.fiveLeft + "% · " + Usage.weekLeft + "%" : Usage.fiveLeft + "%"
            readonly property real remaining: root.limitMode === "week" ? Usage.weekLeft : Math.min(Usage.fiveLeft, root.limitMode === "both" ? Usage.weekLeft : 100)
            // the hell bar: the text colour, the accent once the limit runs low (a state)
            color: root.hellBar ? (Usage.ok && remaining < 20 ? Theme.hellAccent : Theme.hellText) : Usage.colorFor(remaining, Theme)
            font.bold: true
        }
        PxText {
            visible: root.limitMode !== "off" && (Pulse.state === "needs_attention" || Pulse.state === "error")
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.u * 5
            text: "!"
            kind: "tiny"
            color: root.hellBar ? Theme.hellAccent : Pulse.colorFor(Pulse.state, Theme)
        }
    }
    property string initialTab: "limits"
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: m => {
            root.initialTab = m.button === Qt.RightButton ? "sessions" : m.button === Qt.MiddleButton ? "ask" : "limits";
            if (!popup.visible)
                Usage.refresh(true);
            popup.toggle();
            if (popup.item && popup.item.panelItem)
                popup.item.panelItem.tab = root.initialTab;
        }
    }

    LazyPopup {
        id: popup
        panelId: "claude"
        anchorItem: root
        warm: mouse.containsMouse
        BarPopup {
            panelId: "claude"
            anchorItem: root
            above: BarLayout.bottom
            title: Skin.title("claude")
            icon: "bot"
            contentWidth: Skin.px(380)
            contentHeight: Skin.px(410)
            property alias panelItem: panel
            PxScroll {
                anchors.fill: parent
                contentHeight: panel.implicitHeight
                Panel {
                    id: panel
                    width: parent.width
                    plugin: root.plugin
                    tab: root.initialTab
                }
            }
        }
    }
}
