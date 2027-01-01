import QtQuick
import qs.config
import qs.services

// Seamless Gothic Basalt Carving taskbar (36px tall, extracted from Blasphemous-style stonework)
// Calm, dark, high-craft stonework without distracting lava slashes behind icons.
Item {
    id: root

    readonly property real pxScale: Theme.artScaleV5(Screen.devicePixelRatio)

    clip: true

    Rectangle {
        anchors.fill: parent
        color: Theme.face
    }

    Image {
        id: masonry
        x: 0
        y: Math.round((root.height - 36 * root.pxScale) / 2)
        width: Math.ceil(root.width / root.pxScale)
        height: 36
        source: root.visible ? Qt.resolvedUrl("../assets/mephisto/bar_obsidian.png") : ""
        fillMode: Image.TileHorizontally
        smooth: false
        mipmap: false
        asynchronous: true
        transformOrigin: Item.TopLeft
        scale: root.pxScale
    }
}
