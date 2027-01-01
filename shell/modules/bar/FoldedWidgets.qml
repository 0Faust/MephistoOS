pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The widgets folded behind one arrow, as tiles of one size with their names: the tray's panel in
// the Mosaic look (parts/Tray). Each is the real bar widget, its own panel and clicks with it.
// Loaded by its url, as MorePopup is: BarItem itself holds the tray.
Grid {
    id: root

    property Item bar: null
    readonly property real cell: (width - spacing * (columns - 1)) / columns
    readonly property var names: ({
            "wired": I18n.t("Сеть", "Network"),
            "peripherals": I18n.t("Устройства", "Devices"),
            "eq": I18n.t("Эквалайзер", "Equalizer"),
            "awake": I18n.t("Не спать", "Stay awake"),
            "wifi": "Wi-Fi",
            "bluetooth": "Bluetooth",
            "scratchpad": I18n.t("Карман", "Scratchpad"),
            "quick": I18n.t("Быстрое", "Quick"),
            "bell": I18n.t("Уведомления", "Alerts"),
            "layout": I18n.t("Язык", "Language")
        })
    function nameOf(id, item) {
        if (item && item.tileName)
            return item.tileName;
        if (names[id])
            return names[id];
        const p = id.startsWith("plugin:") ? Plugins.byId(id.slice(7)) : null;
        const m = BarLayout.meta[id];
        return p ? I18n.label(p.name) : m ? m.label : id;
    }

    columns: 4
    spacing: Theme.u * 3
    Repeater {
        model: root.bar ? BarLayout.foldedIds : []
        Rectangle {
            id: tile
            required property string modelData
            visible: widget.wanted
            width: root.cell
            height: Theme.u * 29
            radius: Theme.radius
            color: Theme.faceAlt
            BarItem {
                id: widget
                anchors.fill: parent
                wid: tile.modelData
                bar: root.bar
                lift: Theme.u * 5
            }
            PxText {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.u * 3
                x: Theme.u
                width: parent.width - Theme.u * 2
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                kind: "tiny"
                color: Theme.textDim
                text: root.nameOf(tile.modelData, widget.item)
            }
        }
    }
}
