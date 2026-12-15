import QtQuick
import qs.config

// 9-slice parchment scroll background (v5 Level A, 64x64) with stamped 32x32 wax seal.
Item {
    id: root

    property bool showSeal: true
    readonly property real pxScale: Theme.artScaleV5(Screen.devicePixelRatio)

    BorderImage {
        x: 0
        y: 0
        width: Math.max(64, Math.round(root.width / root.pxScale))
        height: Math.max(64, Math.round(root.height / root.pxScale))
        source: root.visible ? Qt.resolvedUrl("../assets/mephisto/menu_scroll.png") : ""
        border {
            left: 16
            top: 18
            right: 16
            bottom: 18
        }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        transformOrigin: Item.TopLeft
        scale: root.pxScale
    }

    Image {
        visible: root.visible && root.showSeal && root.width >= 96 && root.height >= 96
        width: 28
        height: 28
        x: Theme.snapPx(root.width - 38 * root.pxScale, Screen.devicePixelRatio)
        y: Theme.snapPx(root.height - 44 * root.pxScale, Screen.devicePixelRatio)
        source: visible ? Qt.resolvedUrl("../assets/mephisto/wax_seal.png") : ""
        smooth: false
        mipmap: false
        transformOrigin: Item.TopLeft
        scale: root.pxScale
    }
}
