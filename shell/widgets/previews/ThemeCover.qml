import QtQuick
import qs.config
import qs.services

// Over a little window in the previews of the themes' own animations: what is still shut of it.
// Relic's wings and Mephisto's crack part sideways, Serpantinum's capsule grows tall.
Item {
    id: root

    property string look: ""
    property real open: 1                    // 0 shut .. 1 the whole window
    readonly property bool tall: look === "serp"
    readonly property color rim: look === "relic" ? "#e5b34b" : look === "mephisto" ? "#f4742a" : Theme.accent

    // the theme whose animation "As the theme" is now
    function own(variant) {
        return variant !== "theme" ? variant : Theme.relic ? "relic" : Theme.mephisto ? "mephisto" : Theme.mosaic ? "mosaic" : Serp.on ? "serp" : "classic";
    }

    visible: (tall || look === "relic" || look === "mephisto") && open < 1
    Repeater {
        model: 2
        Rectangle {
            id: half
            required property int index
            readonly property real shut: 0.5 * (1 - root.open)
            x: root.tall || index === 0 ? 0 : root.width - width
            y: !root.tall || index === 0 ? 0 : root.height - height
            width: root.tall ? root.width : root.width * shut
            height: root.tall ? root.height * shut : root.height
            // (shut from outside in: the window shows between the halves)
            color: Theme.desk
            Rectangle {
                width: root.tall ? parent.width : Math.max(2, Theme.u)
                height: root.tall ? Math.max(2, Theme.u) : parent.height
                x: root.tall || half.index === 1 ? 0 : parent.width - width
                y: !root.tall || half.index === 1 ? 0 : parent.height - height
                color: root.rim
            }
        }
    }
}
