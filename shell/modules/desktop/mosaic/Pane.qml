import QtQuick
import qs.config
import qs.services

// One pane of a widget's glass. `at`: its place in parts of the sheet (PaneSheet); the seams between
// panes are left open, the plate under them shows.
//   tone   a b c  a full pane of the wallpaper's first, second, third colour
//          ta tb tc  the same colours clear, glass  the plain clear pane
//   level  0…1: filled from below, like water (-1: no level)
Rectangle {
    id: root

    property string tone: "glass"
    property rect at: Qt.rect(0, 0, 1, 1)
    property real level: -1
    property bool hot: false                  // the pointer on a pane that takes clicks
    readonly property var glass: MosaicGlass.of(tone)
    readonly property color ink: glass.ink
    readonly property color soft: glass.dim
    readonly property int pad: Theme.u * 6
    // the input copy lies over its face: the face has painted the glass already
    property bool bare: !!parent && parent.bare === true
    readonly property real half: 1            // half a seam
    default property alias content: inner.data

    readonly property real x0: Math.round(at.x * (parent ? parent.width : 0)) + (at.x > 0.001 ? half : 0)
    readonly property real y0: Math.round(at.y * (parent ? parent.height : 0)) + (at.y > 0.001 ? half : 0)
    x: x0
    y: y0
    width: Math.max(0, Math.round((at.x + at.width) * (parent ? parent.width : 0)) - (at.x + at.width < 0.999 ? half : 0) - x0)
    height: Math.max(0, Math.round((at.y + at.height) * (parent ? parent.height : 0)) - (at.y + at.height < 0.999 ? half : 0) - y0)

    property color upper: MosaicGlass.fill(tone, false)
    property color lower: MosaicGlass.fill(tone, true)
    Behavior on upper {
        enabled: MosaicGlass.flows
        ColorAnimation {
            duration: Motion.ms(900)
        }
    }
    Behavior on lower {
        enabled: MosaicGlass.flows
        ColorAnimation {
            duration: Motion.ms(900)
        }
    }
    color: "transparent"
    gradient: bare ? null : shade
    Gradient {
        id: shade
        GradientStop {
            position: 0
            color: root.upper
        }
        GradientStop {
            position: 1
            color: root.lower
        }
    }

    Rectangle {
        visible: root.level >= 0 && !root.bare
        anchors.bottom: parent.bottom
        width: parent.width
        height: Math.round(parent.height * Math.max(0, Math.min(1, root.level)))
        color: MosaicGlass.colours.level
        Rectangle {
            width: parent.width
            height: 2
            color: MosaicGlass.colours.marka
        }
    }
    Rectangle {
        anchors.fill: parent
        visible: root.hot
        color: root.ink
        opacity: 0.12
    }
    Item {
        id: inner
        anchors.fill: parent
        clip: true
    }
}
