pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// The «more» key of the right side: the rarely used widgets (Config.bar.moreIds) are folded
// behind it and shown in a small popup on click — real widgets with their own panels, while
// the bar itself keeps its width. A second click or hiding the bar closes the popup.
PxButton {
    id: root

    property bool vertical: false
    property bool above: true
    property var barWindow: null
    // BarContent, for the widgets inside the popup (BarItem)
    property Item bar: null
    // BarItem: the bubble over the key (barTip) and the hell bar's plate (barOpen)
    readonly property bool barOpen: open
    readonly property bool open: !!pop.item && pop.item.visible
    readonly property string barTip: I18n.t("Ещё", "More") + " · " + BarLayout.moreCount
    property bool pending: false

    // BarItem shows the key only while two or more widgets are folded
    Accessible.name: I18n.t("Ещё", "More")
    Accessible.description: I18n.t("свёрнутых значков: ", "folded icons: ") + BarLayout.moreCount

    compact: true
    flat: !Theme.barKeyFrame
    quietChecked: true
    icon: vertical ? (open ? "arrowUp" : "arrowDown") : (open ? "arrowLeft" : "arrowRight")
    iconSource: Theme.mephisto && !barInk && !vertical ? Qt.resolvedUrl("../../../assets/mephisto/tray/" + (open ? "more_left.png" : "more_right.png")) : ""
    checked: open
    onClicked: {
        if (pop.item)
            pop.item.toggle();
        else {
            pending = true;
            pop.active = true;
        }
    }

    // the popup built on first use (or hover), anchored to this key
    Loader {
        id: pop
        source: "../MorePopup.qml"
        onLoaded: {
            item.anchor = root;
            item.aboveBar = Qt.binding(() => root.above);
            item.bar = Qt.binding(() => root.bar);
            item.warm = Qt.binding(() => root.hovered);
            if (root.pending) {
                root.pending = false;
                item.toggle();
            }
        }
    }

    // the taskbar hid itself: it comes back with the rare icons folded
    Connections {
        target: root.barWindow
        enabled: !!root.barWindow
        function onUpChanged() {
            if (root.barWindow && !root.barWindow.up && pop.item)
                pop.item.close();
        }
    }
}
