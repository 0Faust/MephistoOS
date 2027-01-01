import QtQuick
import qs.config

// The sun with the cross in the middle of the Relic's Halo (art/halo): one sheet on the GPU,
// the first frame at rest, the others a glint that crosses the gold now and then.
Item {
    id: root

    property real ps: 1         // one pixel of the art
    property bool lively: false // the glint comes more often (music)
    readonly property int side: 72
    readonly property int frames: 13
    property int frame: 0

    implicitWidth: Math.round(side * ps)
    implicitHeight: implicitWidth
    width: implicitWidth
    height: implicitHeight
    clip: true

    Image {
        x: -root.frame * root.width
        width: root.width * root.frames
        height: root.height
        source: root.visible ? Qt.resolvedUrl("../assets/relic/halo_sun.png") : ""
        fillMode: Image.Stretch
        smooth: false
        mipmap: false
        Accessible.ignored: true
    }
    Timer {
        id: rest
        interval: root.lively ? 2600 : 7000
        repeat: true
        running: root.visible && !Motion.still && !Motion.calm
        onTriggered: glint.start()
        onRunningChanged: if (!running) {
            glint.stop();
            root.frame = 0;
        }
    }
    Timer {
        id: glint
        interval: 55
        repeat: true
        onTriggered: {
            root.frame = (root.frame + 1) % root.frames;
            if (root.frame === 0)
                stop();
        }
    }
}
