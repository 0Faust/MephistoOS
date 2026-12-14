import QtQuick
import qs.config

// Obsidian masonry taskbar background with a thin lava crack along the top edge.
// The lava crack uses pure Theme.mephistoFlame[0..4] so cold wallpapers produce
// pure cold blue/emerald flames with zero warm-red bleed.
Item {
    id: root

    readonly property real pxScale: Theme.artScale(Screen.devicePixelRatio)
    readonly property real unit: Theme.snapPx(pxScale, Screen.devicePixelRatio)
    readonly property bool animate: visible && Theme.mephisto && Config.appearance.mephistoAnim && !Motion.calm
    property int frameIdx: 0

    clip: true

    Rectangle {
        anchors.fill: parent
        color: Theme.face
    }

    // Obsidian masonry courses (starts at y=2*unit so the top lava crack is purely palette-driven)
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

    // Solid obsidian top border (y=0) + palette-pure lava crack (y=1) + shadow mortar (y=2)
    Rectangle {
        x: 0
        y: 0
        width: root.width
        height: root.unit
        color: Theme.edge
    }
    Rectangle {
        x: 0
        y: root.unit
        width: root.width
        height: root.unit
        color: Theme.mephistoFlame[1]
    }
    Rectangle {
        x: 0
        y: root.unit * 2
        width: root.width
        height: root.unit
        color: Theme.lo
    }

    // Stepped ember hotspots along the crack (4-frame gentle cycle, pure Theme.mephistoFlame)
    Row {
        x: (root.frameIdx % 4) * root.unit * 4
        y: root.unit
        spacing: root.unit * 20
        Repeater {
            model: Math.max(1, Math.ceil(root.width / (root.unit * 32)) + 1)
            Row {
                required property int index
                Rectangle { width: root.unit * 3; height: root.unit; color: Theme.mephistoFlame[2] }
                Rectangle { width: root.unit * 2; height: root.unit; color: Theme.mephistoFlame[3] }
                Rectangle { width: root.unit; height: root.unit; color: Theme.mephistoFlame[4] }
                Rectangle { width: root.unit * 2; height: root.unit; color: Theme.mephistoFlame[3] }
                Rectangle { width: root.unit * 4; height: root.unit; color: Theme.mephistoFlame[2] }
            }
        }
    }

    Timer {
        interval: 460
        repeat: true
        running: root.animate
        onTriggered: root.frameIdx = (root.frameIdx + 1) % 4
    }
}
