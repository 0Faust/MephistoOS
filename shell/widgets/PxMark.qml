import QtQuick
import qs.config
import "MosaicIcons.js" as Lines

// One sign by itself: «×», «★», «▾»… In the looks without pixel art a line icon of the same meaning
// (MosaicIcons: marks), in the others the letter, as their pixel fonts draw it.
Item {
    id: root

    property string text: "×"
    property color color: Theme.text
    property string kind: "body"
    property bool bold: false
    property real size: kind === "tiny" ? Theme.u * 6 : Theme.u * 7
    readonly property string mark: Theme.smooth ? Lines.marked(text).lead : ""

    implicitWidth: mark ? Math.round(size) : letter.implicitWidth
    implicitHeight: mark ? Math.round(size) : letter.implicitHeight
    PxText {
        id: letter
        visible: !root.mark
        anchors.centerIn: parent
        text: root.text
        kind: root.kind
        color: root.color
        font.bold: root.bold
    }
    Loader {
        anchors.centerIn: parent
        active: !!root.mark
        sourceComponent: MosaicIcon {
            name: root.mark
            ink: root.color
            size: root.size
        }
    }
}
