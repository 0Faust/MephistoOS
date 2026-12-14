import QtQuick
import qs.config

// Obsidian masonry taskbar background with a thin lava crack along the top edge.
// Frame-by-frame crack animation runs only when visible, enabled, and not calm.
Item {
    id: root

    readonly property real pxScale: Theme.artScale(Screen.devicePixelRatio)
    readonly property bool animate: visible && Theme.mephisto && Config.appearance.mephistoAnim && !Motion.calm
    property int frameIdx: 0

    clip: true

    Rectangle {
        anchors.fill: parent
        color: Theme.face
    }

    Image {
        id: masonry
        x: 0
        y: 0
        width: Math.ceil(root.width / root.pxScale)
        height: 20
        source: root.visible ? Qt.resolvedUrl("../assets/mephisto/bar_obsidian.png") : ""
        fillMode: Image.TileHorizontally
        smooth: false
        mipmap: false
        asynchronous: true
        transformOrigin: Item.TopLeft
        scale: root.pxScale
    }

    // Subtle 4-frame pulsing ember crack along the top edge (zero cost when paused/disabled).
    Image {
        id: crackAnim
        visible: root.animate
        x: 0
        y: 0
        width: Math.ceil(root.width / root.pxScale)
        height: 3
        source: visible ? Qt.resolvedUrl("../assets/mephisto/flame_crack_" + root.frameIdx + ".png") : ""
        fillMode: Image.TileHorizontally
        smooth: false
        mipmap: false
        asynchronous: true
        transformOrigin: Item.TopLeft
        scale: root.pxScale
    }

    // Wallpaper-adapted flame accent strip along the lava crack (preserves cold hues on blue/green walls).
    Rectangle {
        x: 0
        y: Theme.snapPx(root.pxScale, Screen.devicePixelRatio)
        width: root.width
        height: Theme.snapPx(root.pxScale, Screen.devicePixelRatio)
        color: Theme.accent
        opacity: 0.48
    }

    Timer {
        interval: 420
        repeat: true
        running: root.animate
        onTriggered: root.frameIdx = (root.frameIdx + 1) % 4
    }
}
