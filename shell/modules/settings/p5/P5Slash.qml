import QtQuick

// The P5 window's cut: a slanted black slab with an accent edge sweeps over the window
// diagonally in a few hard steps while the card changes under it.
Item {
    id: root

    property color black: "#000000"
    property color accent: "#ff2d8a"
    property bool still: false

    property int dir: 1
    property real t: 0
    readonly property int steps: 7
    readonly property real q: Math.floor(t * steps) / steps
    visible: run.running && q > 0 && q < 1
    clip: true

    function cut(d) {
        if (still)
            return;
        dir = d || 1;
        t = 0;
        run.restart();
    }
    NumberAnimation {
        id: run
        target: root
        property: "t"
        from: 0
        to: 1
        duration: 380
    }

    Item {
        id: slab
        readonly property real from: -0.6 * root.width
        readonly property real to: 1.6 * root.width
        x: (root.dir > 0 ? from + (to - from) * root.q : to + (from - to) * root.q) - width / 2
        y: -root.height * 0.25
        width: root.width * 0.42
        height: root.height * 1.5
        rotation: -root.dir * 12
        Rectangle {
            x: -root.dir * slab.width * 0.07
            width: parent.width
            height: parent.height
            color: root.accent
        }
        Rectangle {
            anchors.fill: parent
            color: root.black
        }
    }
}
