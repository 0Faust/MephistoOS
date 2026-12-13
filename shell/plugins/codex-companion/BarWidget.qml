import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar
import "."

// Codex on the panel: the pixel mascot and usage label.
Item {
    id: root

    property var plugin
    property string screenName
    property var barWindow

    readonly property string mode: plugin ? plugin.get("barLimit", "auto") : "auto"   // auto | five | week | today | off
    readonly property string label: {
        if (mode === "off" || CodexState.status !== "ok")
            return "";
        if (mode === "today" || (mode === "auto" && !CodexState.hasLimits))
            return CodexState.tokens(CodexState.today.total_tokens);
        if (mode === "week")
            return CodexState.weekLeft >= 0 ? CodexState.weekLeft + "%" : "—";
        return CodexState.fiveLeft >= 0 ? CodexState.fiveLeft + "%" : (CodexState.weekLeft >= 0 ? CodexState.weekLeft + "%" : "—");
    }
    visible: !plugin || plugin.get("barAlways", true) || CodexState.state !== "none"
    implicitWidth: visible ? row.implicitWidth + Theme.u * 4 : 0
    implicitHeight: Theme.u * 13

    Row {
        id: row
        anchors.centerIn: parent
        spacing: Skin.px(4)
        Mascot {
            anchors.verticalCenter: parent.verticalCenter
            pixel: Theme.u
        }
        PxText {
            visible: root.label !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: root.label
            readonly property real remaining: root.mode === "week" ? CodexState.weekLeft : CodexState.fiveLeft
            color: CodexState.hasLimits && root.mode !== "today" ? CodexState.colorFor(remaining, Theme) : Theme.text
            font.bold: true
        }
    }
    readonly property bool barOpen: popup.visible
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
                CodexState.refresh();
            popup.toggle();
            if (popup.item && popup.item.panelItem)
                popup.item.panelItem.tab = root.initialTab;
        }
    }

    LazyPopup {
        id: popup
        panelId: "codex"
        anchorItem: root
        warm: mouse.containsMouse
        BarPopup {
            panelId: "codex"
            anchorItem: root
            above: BarLayout.bottom
            title: Skin.title("codex")
            icon: "terminal"
            contentWidth: Skin.px(380)
            contentHeight: Skin.px(380)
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
