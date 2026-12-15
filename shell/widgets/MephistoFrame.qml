import QtQuick
import qs.config

// 9-slice forged-iron window/panel frame (v5 Level A, 64x64 source with 21px corners).
// Active windows use window_frame_active.png (smooth corner-to-mid ember heat);
// inactive windows use window_frame_idle.png (distinct charcoal-crimson iron rim).
Item {
    id: root

    property bool active: false
    readonly property real pxScale: Theme.artScaleV5(Screen.devicePixelRatio)
    readonly property int bodyInset: Theme.snapPx(10 * pxScale, Screen.devicePixelRatio)

    // Window interior: seamless dark obsidian ashlar stone texture + deep recessed frame shadow
    Item {
        anchors.fill: parent
        anchors.margins: root.bodyInset
        clip: true

        Rectangle {
            anchors.fill: parent
            color: Theme.face
        }

        Image {
            x: 0
            y: 0
            width: Math.ceil(parent.width / root.pxScale)
            height: Math.ceil(parent.height / root.pxScale)
            source: root.visible ? Qt.resolvedUrl(Theme.dark ? "../assets/mephisto/window_bg.png" : "../assets/mephisto/window_bg_day.png") : ""
            fillMode: Image.Tile
            smooth: false
            mipmap: false
            asynchronous: true
            transformOrigin: Item.TopLeft
            scale: root.pxScale
        }

        // Inner top/left crevice shadow so body sits deep behind forged iron frame
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 2
            color: "#090607"
        }
        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 2
            color: "#090607"
        }
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: "#2b1d1e"
        }
    }

    BorderImage {
        id: frameImg
        x: 0
        y: 0
        width: Math.max(64, Math.round(root.width / root.pxScale))
        height: Math.max(64, Math.round(root.height / root.pxScale))
        source: root.visible ? Qt.resolvedUrl("../assets/mephisto/" + (root.active ? "window_frame_active.png" : "window_frame_idle.png")) : ""
        border {
            left: 21
            top: 21
            right: 21
            bottom: 21
        }
        horizontalTileMode: BorderImage.Stretch
        verticalTileMode: BorderImage.Stretch
        smooth: false
        transformOrigin: Item.TopLeft
        scale: root.pxScale
    }
}
