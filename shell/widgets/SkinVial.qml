import QtQuick
import qs.config
import qs.services

// A glass tube between two caps with something lit in it (art/chrome: `vial`, `vialFill`):
// Classic's amber lamp, Relic's blood, Mephisto's lava. The battery wears it.
//   value 0…1 · flowing: what is in it runs (charging)
Item {
    id: root

    property real value: 0
    property bool flowing: false
    property int k: Theme.plateScale

    implicitWidth: 48 * k
    implicitHeight: 18 * k

    SkinPlate {
        plate: "vial"
        k: root.k
        anchors.fill: parent
    }
    Item {
        x: 9 * root.k
        y: 4 * root.k
        clip: true
        width: Math.round((root.width - 18 * root.k) * Math.max(0, Math.min(1, root.value)))
        height: 10 * root.k
        SkinPlate {
            id: run
            plate: "vialFill"
            k: root.k
            x: -24 * root.k
            width: root.width + 24 * root.k
            height: parent.height
            NumberAnimation on x {
                running: root.flowing && root.visible && !Motion.still
                loops: Animation.Infinite
                from: -24 * root.k
                to: 0
                duration: 1600
            }
        }
        // where it ends
        Rectangle {
            anchors.right: parent.right
            width: root.k
            height: parent.height
            color: "#ffffff"
            opacity: root.value < 1 ? 0.6 : 0
        }
    }
}
