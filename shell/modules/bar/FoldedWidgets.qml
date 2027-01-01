import QtQuick
import qs.config
import qs.services

// The widgets folded behind one arrow, as real bar widgets in rows: the tray's panel in the
// Mosaic look (parts/Tray). Loaded by its url, as MorePopup is: BarItem itself holds the tray.
Flow {
    id: root

    property Item bar: null

    spacing: Theme.u * 2
    Repeater {
        model: root.bar ? BarLayout.foldedIds : []
        BarItem {
            required property string modelData
            wid: modelData
            bar: root.bar
        }
    }
}
