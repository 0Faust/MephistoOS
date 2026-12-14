import QtQuick
import qs.config

// 9-slice forged-iron window/panel frame with corner rivets.
// Switches to the heated ember seam when `active` is true; scales in integer physical pixels.
Item {
    id: root

    property bool active: false
    readonly property real pxScale: Theme.artScale(Screen.devicePixelRatio)

    Rectangle {
        anchors.fill: parent
        anchors.margins: Theme.snapPx(6 * root.pxScale, Screen.devicePixelRatio)
        color: Theme.face
    }

    BorderImage {
        id: frameImg
        x: 0
        y: 0
        width: Math.max(48, Math.round(root.width / root.pxScale))
        height: Math.max(48, Math.round(root.height / root.pxScale))
        source: root.visible
            ? Qt.resolvedUrl(root.active ? "../assets/mephisto/window_frame_active.png" : "../assets/mephisto/window_frame_idle.png")
            : ""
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

    // Wallpaper-adapted heated seam tint when active (allows cold blue/green/violet flames).
    Rectangle {
        visible: root.active
        anchors.fill: parent
        anchors.margins: Theme.snapPx(6 * root.pxScale, Screen.devicePixelRatio)
        color: "transparent"
        border.width: Math.max(1, Math.round(root.pxScale))
        border.color: Theme.accent
        opacity: 0.65
    }
}
