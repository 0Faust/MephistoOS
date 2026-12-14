import QtQuick
import qs.config

// 9-slice forged-iron window/panel frame with corner rivets.
// Uses the neutral forged-iron base sprite so active heat seams render purely
// in Theme.mephistoFlame[0..4] (pure cold blue/teal on cold wallpapers, zero red bleed).
Item {
    id: root

    property bool active: false
    readonly property real pxScale: Theme.artScale(Screen.devicePixelRatio)
    readonly property real unit: Theme.snapPx(pxScale, Screen.devicePixelRatio)
    readonly property real grooveInset: Theme.snapPx(6 * pxScale, Screen.devicePixelRatio)
    readonly property real outerGlowInset: Theme.snapPx(5 * pxScale, Screen.devicePixelRatio)

    Rectangle {
        anchors.fill: parent
        anchors.margins: root.grooveInset
        color: Theme.face
    }

    BorderImage {
        id: frameImg
        x: 0
        y: 0
        width: Math.max(48, Math.round(root.width / root.pxScale))
        height: Math.max(48, Math.round(root.height / root.pxScale))
        source: root.visible ? Qt.resolvedUrl("../assets/mephisto/window_frame_idle.png") : ""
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

    // Active window heated seam: pure Theme.mephistoFlame ramp (zero color clash on cold walls).
    Item {
        visible: root.active
        anchors.fill: parent

        // Deep ember halo on the inner iron lip (5px inset)
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.outerGlowInset
            color: "transparent"
            border.width: root.unit
            border.color: Theme.mephistoFlame[0]
        }
        // Main glowing molten seam along the recessed groove (6px inset)
        Rectangle {
            anchors.fill: parent
            anchors.margins: root.grooveInset
            color: "transparent"
            border.width: root.unit
            border.color: Theme.mephistoFlame[2]
        }
        // Brighter top/left lit edge of the molten seam
        Rectangle {
            x: root.grooveInset
            y: root.grooveInset
            width: parent.width - root.grooveInset * 2
            height: root.unit
            color: Theme.mephistoFlame[3]
        }
        Rectangle {
            x: root.grooveInset
            y: root.grooveInset
            width: root.unit
            height: parent.height - root.grooveInset * 2
            color: Theme.mephistoFlame[3]
        }
        // White-hot corner gusset joints
        Rectangle { x: root.grooveInset; y: root.grooveInset; width: root.unit * 3; height: root.unit; color: Theme.mephistoFlame[4] }
        Rectangle { x: root.grooveInset; y: root.grooveInset; width: root.unit; height: root.unit * 3; color: Theme.mephistoFlame[4] }
        Rectangle { x: parent.width - root.grooveInset - root.unit * 3; y: root.grooveInset; width: root.unit * 3; height: root.unit; color: Theme.mephistoFlame[4] }
        Rectangle { x: parent.width - root.grooveInset - root.unit; y: root.grooveInset; width: root.unit; height: root.unit * 3; color: Theme.mephistoFlame[4] }
    }
}
