import QtQuick
import qs.config

// 9-slice parchment scroll background with a stamped wax seal for Mephisto menus.
Item {
    id: root

    property bool showSeal: true
    readonly property real pxScale: Theme.artScale(Screen.devicePixelRatio)

    BorderImage {
        x: 0
        y: 0
        width: Math.max(48, Math.round(root.width / root.pxScale))
        height: Math.max(48, Math.round(root.height / root.pxScale))
        source: root.visible ? Qt.resolvedUrl("../assets/mephisto/menu_scroll.png") : ""
        border {
            left: 16
            top: 16
            right: 16
            bottom: 16
        }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        transformOrigin: Item.TopLeft
        scale: root.pxScale
    }

    Image {
        visible: root.visible && root.showSeal && root.width >= 80 && root.height >= 80
        width: 16
        height: 16
        x: Theme.snapPx(root.width - 22 * root.pxScale, Screen.devicePixelRatio)
        y: Theme.snapPx(root.height - 22 * root.pxScale, Screen.devicePixelRatio)
        source: visible ? Qt.resolvedUrl("../assets/mephisto/wax_seal.png") : ""
        smooth: false
        transformOrigin: Item.TopLeft
        scale: root.pxScale
    }
}
