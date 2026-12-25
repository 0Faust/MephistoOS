import QtQuick
import Quickshell
import qs.config

// A tip in RetroUI's speech bubble: a cream plate, an ink outline, a hard shadow stepped
// down-right, a stepped tail pointing at what it is about. The bar's icons show it after the
// pointer rests on them a moment (BarItem).
//   anchorItem · text · above (the tail points down: the bubble stands over the item)
PopupWindow {
    id: root

    property Item anchorItem: null
    property string text: ""
    property bool above: true

    readonly property int u: Theme.u
    readonly property int tail: u * 3
    readonly property int shadow: u * 2
    readonly property bool cozyTip: !Theme.relic && !Theme.hell && !Theme.mephisto && !Theme.zine && Theme.dark
    readonly property color paper: cozyTip ? "#282336" : Theme.relic ? Theme.face : "#fff3c4"
    readonly property color ink: cozyTip ? "#14101e" : Theme.relic ? (Theme.relicDark ? Theme.relicGold : Theme.text) : "#141016"
    readonly property color shadowInk: cozyTip ? "#0d0a14" : Theme.relic ? (Theme.relicDark ? "#090406" : Theme.shadow) : ink

    anchor.item: anchorItem
    anchor.rect.x: 0
    anchor.rect.y: above ? -u : (anchorItem ? anchorItem.height : 0) + u
    anchor.rect.width: anchorItem ? anchorItem.width : 1
    anchor.rect.height: 1
    anchor.edges: above ? Edges.Top : Edges.Bottom
    anchor.gravity: above ? Edges.Top : Edges.Bottom
    anchor.adjustment: PopupAdjustment.Slide | PopupAdjustment.Flip
    color: "transparent"
    implicitWidth: Math.min(u * 160, label.implicitWidth + u * 10) + shadow
    implicitHeight: label.implicitHeight + u * 8 + tail + shadow

    // the plate's shadow, then the plate
    Rectangle {
        x: root.shadow
        y: (root.above ? 0 : root.tail) + root.shadow
        width: plate.width
        height: plate.height
        color: root.shadowInk
    }
    Rectangle {
        id: plate
        y: root.above ? 0 : root.tail
        width: parent.width - root.shadow
        height: parent.height - root.tail - root.shadow
        color: root.cozyTip ? Qt.rgba(0, 0, 0, 0) : root.paper
        border.width: root.cozyTip ? 0 : root.u
        border.color: root.ink
        BorderImage {
            visible: root.cozyTip
            anchors.fill: parent
            source: visible ? Qt.resolvedUrl("../assets/classic/window_frame.png") : ""
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: false
            asynchronous: true
            border {
                left: 8
                right: 8
                top: 8
                bottom: 8
            }
            Rectangle {
                height: 1
                color: Theme.accent
                opacity: 0.55
                anchors {
                    left: parent.left
                    right: parent.right
                    top: parent.top
                    leftMargin: 3
                    rightMargin: 3
                    topMargin: 2
                }
            }
        }
        PxText {
            id: label
            anchors.centerIn: parent
            width: Math.min(implicitWidth, root.u * 150)
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            text: root.text
            kind: "tiny"
            color: root.cozyTip || Theme.relic ? Theme.text : root.ink
        }
    }
    // the tail: three stepped rows at the middle of the item, ink edges, paper inside
    Repeater {
        model: 3
        Item {
            required property int index
            readonly property int half: (3 - index) * root.u
            x: Math.round(plate.width / 2 / root.u) * root.u - half
            y: root.above ? plate.height + index * root.u - root.u : root.tail - (index + 1) * root.u + root.u
            width: half * 2
            height: root.u
            Rectangle {
                anchors.fill: parent
                color: root.ink
            }
            Rectangle {
                visible: parent.half > root.u
                x: root.u
                width: parent.width - root.u * 2
                height: root.u
                color: root.paper
            }
        }
    }

    RightClickGuard {}
}
