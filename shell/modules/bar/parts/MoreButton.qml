pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The «more» key of the right side: the rarely used widgets (Config.bar.moreIds) are folded
// behind it and unfold in place — real widgets with their own panels, no popup in a popup.
// A click opens and closes them; the bar that slid away (auto-hide) folds them again.
PxButton {
    id: root

    property bool vertical: false
    property var barWindow: null
    // BarItem: the bubble over the key (barTip) and the hell bar's plate (barOpen)
    readonly property bool barOpen: BarLayout.moreOpen
    readonly property string barTip: I18n.t("Ещё", "More") + " · " + BarLayout.moreCount

    // BarItem shows the key only while two or more widgets are folded
    Accessible.name: I18n.t("Ещё", "More")
    Accessible.description: I18n.t("свёрнутых значков: ", "folded icons: ") + BarLayout.moreCount

    compact: true
    flat: Theme.hell || Theme.relic || Theme.mephisto || Theme.zine
    quietChecked: true
    // the folded ones stand after the key: closed, the arrow points that way; open, back at the key
    icon: vertical ? (BarLayout.moreOpen ? "arrowUp" : "arrowDown") : (BarLayout.moreOpen ? "arrowLeft" : "arrowRight")
    iconSource: Theme.mephisto && !barInk && !vertical ? Qt.resolvedUrl("../../../assets/mephisto/tray/" + (BarLayout.moreOpen ? "more_left.png" : "more_right.png")) : ""
    checked: BarLayout.moreOpen
    onClicked: BarLayout.moreOpen = !BarLayout.moreOpen

    // the taskbar hid itself: it comes back with the rare icons folded
    Connections {
        target: root.barWindow
        enabled: !!root.barWindow
        function onUpChanged() {
            if (root.barWindow && !root.barWindow.up)
                BarLayout.moreOpen = false;
        }
    }
}
