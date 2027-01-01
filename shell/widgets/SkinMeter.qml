import QtQuick
import qs.config

// How much of something there is, as the theme draws it: a groove filled with Classic's lit
// segments, Relic's beads or Mephisto's lava. In the plain looks: a box and the accent in it.
Item {
    id: root

    property real value: 0                  // 0…1
    property color tint: Theme.accent       // Classic's light; the other two have their own matter
    property bool glide: false              // the end slides to a new value
    readonly property bool plated: Theme.plates !== ""
    readonly property int rim: plated ? 3 * Theme.plateScale : Theme.u

    implicitHeight: plated ? 14 * Theme.plateScale : Theme.u * 6

    Rectangle {
        visible: !root.plated
        anchors.fill: parent
        color: Theme.sunken
        border.width: Theme.u
        border.color: Theme.edge
    }
    SkinPlate {
        visible: root.plated
        anchors.fill: parent
        plate: "groove"
    }
    Item {
        x: root.rim
        y: root.rim
        width: Math.round(Math.max(0, root.width - x * 2) * Math.max(0, Math.min(1, root.value)))
        height: Math.max(0, root.height - y * 2)
        clip: true
        Behavior on width {
            enabled: root.glide && !Motion.still
            NumberAnimation {
                duration: Motion.ms(110)
                easing.type: Easing.OutCubic
            }
        }
        Rectangle {
            visible: !root.plated || Theme.plates === "classic"
            anchors.fill: parent
            color: root.tint
        }
        SkinPlate {
            visible: root.plated
            width: Math.max(0, root.width - root.rim * 2)
            height: parent.height
            plate: "level"
        }
    }
}
