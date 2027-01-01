import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.bar
import "."

// The cat on the panel: the pixel cat (the Cerberus while the demon rules).
// Sizes and colours: the Theme API (Skin).
Item {
    id: root

    property var plugin
    property string screenName
    property var barWindow
    readonly property bool showPercent: plugin ? plugin.get("showPercent", false) : false
    // the hell bar draws the Cerberus as he is (his colours are made for the dark plates)
    // instead of tinting him; the popup open is the state the bar shows
    property bool hellBar: false
    property real contentLift: 0
    readonly property bool barOpen: pop.visible

    Component.onCompleted: if (plugin)
        Cpu.intervalMs = plugin.get("poll", 2) * 1000
    implicitWidth: row.implicitWidth + Theme.u * 4
    implicitHeight: Theme.mephisto ? Math.max(Theme.u * 13, Math.round(28 * Theme.artScaleV5(Screen.devicePixelRatio))) : Theme.u * 13

    Row {
        id: row
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -root.contentLift
        spacing: Skin.px(4)
        CatSprite {
            id: barCat
            anchors.verticalCenter: parent.verticalCenter
            plugin: root.plugin
            pixel: Math.max(1, Math.round(Theme.u * (root.plugin ? root.plugin.get("size", 1) : 1)))
        }
        PxText {
            visible: root.showPercent
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(Cpu.percent) + "%"
            kind: "tiny"
            color: root.hellBar ? Theme.hellText : Theme.text
        }
    }
    MouseArea {
        id: hot
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: pop.toggle()
    }

    // built when the pointer comes to the cat, gone a while after it closed (LazyPopup)
    LazyPopup {
        id: pop
        panelId: "cat"
        anchorItem: root
        warm: hot.containsMouse
        BarPopup {
            id: popup
            panelId: "cat"
            anchorItem: root
            above: BarLayout.bottom
            title: Skin.title(Angel.demon ? I18n.t("цербер", "cerberus") : I18n.t("котик", "cat"))
            icon: "heart"
            contentWidth: Skin.px(240)
            contentHeight: Theme.mephisto ? Skin.px(164) : Skin.px(140)

            Column {
                anchors.centerIn: parent
                spacing: Skin.px(8)
                CatSprite {
                    anchors.horizontalCenter: parent.horizontalCenter
                    plugin: root.plugin
                    master: barCat
                    pixel: Theme.u * 4
                }
                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    kind: "title"
                    text: "CPU " + Math.round(Cpu.percent) + "%"
                }
                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    dim: true
                    readonly property int pace: Cpu.percent < (root.plugin ? root.plugin.get("walk", 15) : 15) ? 0 : Cpu.percent < (root.plugin ? root.plugin.get("run", 60) : 60) ? 1 : 2
                    text: Angel.demon ? [I18n.t("дремлет… zzz ×3", "Dozing… zzz ×3"), I18n.t("рыщет по процессам", "Prowling the processes"), I18n.t("ГОНИТСЯ ЗА ДУШАМИ!!", "CHASING SOULS!!")][pace] : [I18n.t("спит… zzz", "Sleeping… zzz"), I18n.t("гуляет ♡", "Walking ♡"), I18n.t("БЕЖИТ!!", "RUNNING!!")][pace]
                }
            }
        }
    }
}
